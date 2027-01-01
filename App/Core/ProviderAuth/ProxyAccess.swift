import Foundation
import Observation

// Each profile owns its transaction. Administrative credentials never enter the chat provider.
@MainActor @Observable final class ProxyAccess {
    private(set) var client: ProxyClient?
    private(set) var challenge: ProxyChallenge?
    private(set) var provider = ""
    private(set) var accounts: [ProxyAccount] = []
    private(set) var readings: [ProxyAccount.Identity: ProxyQuota.Reading] = [:]
    private(set) var refreshed: Date?
    private(set) var deadline: Date?
    private(set) var retryAt: Date?
    private(set) var awaitingAdoption = false
    private(set) var quotaBlocked = false
    private(set) var completed = false
    private(set) var busy = false
    private(set) var submitted = false
    private(set) var generation = UUID()
    var message: String?
    var minimized = false
    private var expiry: Task<Void, Never>?
    private var polling: Task<Void, Never>?

    var available: Bool { !busy && (retryAt ?? .distantPast) <= Date.now }

    func connect(address: String, key: String) async {
        guard client == nil, !busy else { return }
        do {
            client = try ProxyClient(address: address, key: key)
            let id = generation
            expiry = Task { [weak self] in
                do { try await Task.sleep(for: .seconds(900)) } catch { return }
                if self?.generation == id { self?.close() }
            }
            await refresh()
        } catch { message = String(localized: "Enter a trusted HTTPS origin and management key.") }
    }

    func refresh() async {
        guard let client, available, challenge == nil else { return }
        let id = generation
        busy = true
        defer { if generation == id { busy = false } }
        do {
            let report = try await client.read(.accounts, as: ProxyAccounts.self)
            guard generation == id else { return }
            accounts = report.files
            let active = Set(accounts.filter { $0.supports_quota == true }.map(\.identity))
            readings = readings.filter { active.contains($0.key) }
            refreshed = .now
            message = nil
            retryAt = nil
        } catch { if generation == id { report(error) } }
    }

    func fetchQuota(_ account: ProxyAccount) async {
        guard let client, available, challenge == nil, account.supports_quota == true,
              let index = account.auth_index, let plugin = account.quota_plugin_id,
              accounts.contains(where: { $0.identity == account.identity && $0.supports_quota == true }) else { return }
        let id = generation
        busy = true
        defer { if generation == id { busy = false } }
        do {
            let quota = try await client.read(.quota(plugin, index), as: ProxyQuota.self)
            guard id == generation else { return }
            readings[account.identity] = ProxyQuota.Reading(quota: quota)
            message = nil
        } catch { if id == generation { report(error) } }
    }

    func renew(name: String, index: String) async {
        struct Result: Decodable { let ok: Bool }
        guard let client, available, challenge == nil,
              accounts.contains(where: { $0.name == name && $0.auth_index == index }) else { return }
        let id = generation
        busy = true
        do {
            let result = try await client.read(.renew(name, index), as: Result.self)
            guard id == generation else { return }
            readings = readings.filter { $0.key.index != index }
            guard result.ok else { throw Provider.Failure.incomplete }
            busy = false
            await refresh()
        } catch {
            guard id == generation else { return }
            busy = false
            report(error)
        }
    }

    func start(_ name: String, target: String? = nil) async {
        guard let client, available, challenge == nil else { return }
        let id = generation
        busy = true
        completed = false
        quotaBlocked = false
        submitted = false
        message = nil
        defer { if generation == id { busy = false } }
        do {
            let challenge = try await client.read(.start(name, target: target), as: ProxyChallenge.self)
            guard challenge.valid else { throw Provider.Failure.configuration }
            guard id == generation else {
                _ = try? await client.send(.cancel(challenge.state))
                return
            }
            provider = name
            self.challenge = challenge
            deadline = Date.now.addingTimeInterval(Double(challenge.expires_in ?? 600))
            polling = Task { [weak self] in
                while !Task.isCancelled {
                    do { try await Task.sleep(for: .seconds(4)) } catch { return }
                    guard let self, self.generation == id, self.challenge?.state == challenge.state else { return }
                    await self.poll(client, state: challenge.state)
                }
            }
        } catch { if id == generation { report(error) } }
    }

    func submit(_ input: String) async {
        guard let client, let challenge, available, !submitted, let deadline, deadline > Date.now else { return }
        guard let code = challenge.code(from: input.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            message = String(localized: "The callback address or sign-in state doesn’t match.")
            return
        }
        let id = generation
        busy = true
        defer { if generation == id { busy = false } }
        do {
            _ = try await client.send(.submit(provider, challenge.state, code))
            guard generation == id, self.challenge?.state == challenge.state else { return }
            submitted = true
            message = nil
        } catch { if generation == id, self.challenge?.state == challenge.state { report(error) } }
    }

    private func poll(_ client: ProxyClient, state: String) async {
        guard let deadline, deadline > Date.now else {
            cancel()
            message = String(localized: "Sign-in expired. Start again.")
            return
        }
        guard available else { return }
        let id = generation
        do {
            let status = try await client.read(.status(state), as: ProxyStatus.self)
            guard generation == id, challenge?.state == state else { return }
            if status.status == "wait" { return }
            if status.awaitingAdoption {
                submitted = true
                awaitingAdoption = true
                return
            }
            guard let end = self.deadline, end > .now else {
                cancel()
                message = String(localized: "Sign-in expired. Start again.")
                return
            }
            challenge = nil
            self.deadline = nil
            awaitingAdoption = false
            completed = status.ready
            quotaBlocked = completed && status.quota_blocked == true
            if completed { readings.removeAll(); await refresh() }
            else { message = String(localized: "The proxy did not confirm an active account.") }
        } catch {
            guard generation == id, challenge?.state == state else { return }
            report(error)
            if let failure = error as? HTTPFailure, [401, 403, 404].contains(failure.code) { cancel() }
        }
    }

    private func report(_ error: Error) {
        if let http = error as? HTTPFailure {
            if let delay = http.retryAfter ?? (http.code == 429 ? 60 : nil), delay.isFinite, delay > 0 {
                let until = Date.now.addingTimeInterval(delay)
                retryAt = until
                Task { [weak self] in
                    try? await Task.sleep(for: .seconds(min(delay, 900)))
                    if self?.retryAt == until && Date.now >= until { self?.retryAt = nil }
                }
            }
            message = http.localizedDescription
        } else { message = String(localized: "Couldn’t confirm the proxy response. Check the connection.") }
    }

    func cancel() {
        let state = challenge?.state
        awaitingAdoption = false
        polling?.cancel()
        polling = nil
        challenge = nil
        deadline = nil
        submitted = false
        if let state, let client { Task { _ = try? await client.send(.cancel(state)) } }
    }

    func close() {
        cancel()
        expiry?.cancel()
        expiry = nil
        generation = UUID()
        client = nil
        readings.removeAll()
        accounts = []
        refreshed = nil
        retryAt = nil
        message = nil
        minimized = false
        completed = false
        busy = false
        quotaBlocked = false
        provider = ""
    }
}
