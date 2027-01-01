import SwiftUI

struct ProxyAccountsSection: View {
    let access: ProxyAccess
    @Environment(\.scenePhase) private var phase
    @State private var automatic = false

    var body: some View {
        Section {
            Button("Refresh accounts and quota", systemImage: "arrow.clockwise") {
                Task { await access.refresh() }
            }
            .disabled(!access.available)
            Toggle("Refresh every minute while visible", isOn: $automatic)
            if let date = access.refreshed {
                LabeledContent("Last refresh") { Text(date, style: .relative) }
                if access.accounts.isEmpty { Text("No accounts returned.") }
                ForEach(access.accounts, id: \.identity) { account in
                    ProxyAccountRow(access: access, account: account, received: date)
                }
            }
        } header: {
            Text("Proxy accounts")
        } footer: {
            Text("Shows the proxy’s last observations. Refreshing does not run inference, reset a cooldown or renew a credential.")
        }
        .task(id: automatic && phase == .active) {
            guard automatic, phase == .active else { return }
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(60)) } catch { return }
                if access.available { await access.refresh() }
            }
        }
    }
}

private struct ProxyAccountRow: View {
    let access: ProxyAccess
    @State private var renewing = false
    let account: ProxyAccount
    let received: Date

    var body: some View {
        DisclosureGroup {
            if let name = account.name, let index = account.auth_index, !name.isEmpty, !index.isEmpty {
                Button("Renew credential") { renewing = true }
                    .disabled(!access.available)
                    .confirmationDialog("Renew this credential?", isPresented: $renewing, titleVisibility: .visible) {
                        Button("Renew credential") { Task { await access.renew(name: name, index: index) } }
                    } message: { Text(verbatim: name) }
                if let provider = account.provider, !provider.isEmpty {
                    Button("Sign in again", systemImage: "person.badge.key") {
                        Task { await access.start(provider, target: index) }
                    }
                    .disabled(!access.available)
                }
            }
            if account.supports_quota == true, account.quota_plugin_id != nil, account.auth_index != nil {
                Button("Check live quota", systemImage: "gauge.with.dots.needle.50percent") {
                    Task { await access.fetchQuota(account) }
                }
                .disabled(!access.available)
                if let reading = access.readings[account.identity] { ProxyQuotaView(reading: reading) }
            }
            if let date = account.next_refresh_after.flatMap(ProxyAccount.date) {
                LabeledContent("Next refresh check") { Text(date, style: .relative) }
            }
            if let cooldowns = account.cooldowns {
                ForEach(Array(cooldowns.enumerated()), id: \.offset) { _, item in
                    if let end = item.deadline(received: received) {
                        LabeledContent(item.model_key ?? String(localized: "Account cooldown")) {
                            CooldownTimer(deadline: end)
                        }
                        if let reason = item.reason { Text(verbatim: reason).font(.caption) }
                    }
                }
            } else { Text("Cooldown unknown") }
            if let quota = account.quota { signals(quota) }
            if let models = account.model_quotas {
                ForEach(models.keys.sorted(), id: \.self) { name in
                    if let quota = models[name] {
                        DisclosureGroup(name) { signals(quota) }
                    }
                }
            }
            if account.quota?.signals?.isEmpty != false && account.model_quotas?.isEmpty != false {
                Text("No reported quota")
            }
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: account.label?.isEmpty == false ? account.label ?? "" : account.name ?? "—")
                Text(verbatim: account.provider ?? "—").font(.caption).foregroundStyle(.secondary)
                if account.disabled == true { Text("Disabled") }
                else if account.requires_sign_in == true { Text("Sign in again") }
                else if account.recovery_stage == "quota_blocked" { Text("Connected with a quota limit") }
                else if account.unavailable == true { Text("Unavailable") }
            }
        }
        .privacySensitive()
    }

    @ViewBuilder private func signals(_ quota: ProxyAccount.Quota) -> some View {
        if let date = quota.observed_at.flatMap(ProxyAccount.date) {
            LabeledContent("Observed") { Text(date, style: .relative) }
        }
        if let values = quota.signals {
            ForEach(values.keys.sorted(), id: \.self) { key in
                LabeledContent(key, value: values[key] ?? "—").font(.subheadline.monospacedDigit())
            }
        }
    }
}

private struct CooldownTimer: View {
    let deadline: Date
    @State private var elapsed: Date?

    var body: some View {
        Group {
            if elapsed == deadline || deadline <= .now { Text("Refresh to check") }
            else { Text(deadline, style: .timer).monospacedDigit() }
        }
        .task(id: deadline) {
            let delay = deadline.timeIntervalSinceNow
            guard delay > 0 else { return }
            do { try await Task.sleep(for: .seconds(delay)) } catch { return }
            elapsed = deadline
        }
    }
}
