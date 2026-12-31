import SwiftUI
import UserNotifications
import WebKit

@MainActor @Observable final class Profiles {
    struct Entry: Identifiable, Codable {
        let id: UUID
        var name: String
    }

    static let original = BrowserStoreID.originalProfile
    private(set) var entries: [Entry]
    private(set) var current: UUID
    @ObservationIgnored private var notifications: NotificationRouter?
    private var sessions: [UUID: Workspace] = [:]

    init() {
        let defaults = UserDefaults.standard
        let saved = defaults.data(forKey: "profiles").flatMap { try? JSONDecoder().decode([Entry].self, from: $0) }
        var ids = Set<UUID>()
        var list = (saved ?? []).filter { ids.insert($0.id).inserted }
        if list.isEmpty { list = [Entry(id: Self.original, name: String(localized: "Personal"))] }
        entries = list
        current = list.first { $0.id.uuidString == defaults.string(forKey: "activeProfile") }?.id ?? list[0].id
        for entry in list {
            let session = Workspace(profile: entry.id)
            session.noticeName = entry.name
            sessions[entry.id] = session
            if session.data.clearCache == true { session.clearBrowserCache() }
        }
        notifications = NotificationRouter { [weak self] route in self?.open(route) }
        UNUserNotificationCenter.current().delegate = notifications
    }

    var workspaces: [Workspace] { entries.compactMap { sessions[$0.id] } }
    var active: Workspace { sessions[current]! }
    var name: String { entries.first { $0.id == current }?.name ?? String(localized: "Personal") }

    func status(_ id: UUID) -> String {
        guard let session = sessions[id] else { return "" }
        if session.review != nil { return "Approval needed" }
        if session.retry != nil { return "Retrying" }
        if session.running != nil || !session.parallelReplies.isEmpty { return "Running" }
        return session.lastResult ?? ""
    }

    func select(_ id: UUID) {
        guard let session = sessions[id] else { return }
        guard id != current else { return }
        active.presentation = nil
        current = id
        session.lastResult = nil
        UserDefaults.standard.set(id.uuidString, forKey: "activeProfile")
    }

    func create(_ name: String) {
        let entry = Entry(id: UUID(), name: name)
        sessions[entry.id] = Workspace(profile: entry.id)
        sessions[entry.id]?.noticeName = name
        entries.append(entry)
        persist()
        select(entry.id)
    }

    func restore(_ source: URL, workspace: Workspace, revision: Int, original: Data) async throws {
        let profile = workspace.profile
        guard active === workspace, source.deletingLastPathComponent().standardizedFileURL.path == ProfileSnapshot.directory(profile).path,
              Double(source.lastPathComponent) != nil else { throw Provider.Failure.changed }
        let metadata = try JSONDecoder().decode(ProfileSnapshot.Metadata.self, from: Data(contentsOf: source.appending(path: "Profile.json")))
        guard metadata.profile == profile, !metadata.name.isEmpty else { throw Provider.Failure.storage }
        var restored = try JSONDecoder().decode(Archive.self, from: Data(contentsOf: source.appending(path: "Workspace.json")))
        try restored.validateIdentities()
        guard !restored.agents.isEmpty else { throw Provider.Failure.storage }
        for i in restored.agents.indices { restored.agents[i].access = Access.off }
        for i in (restored.bots ?? []).indices {
            restored.bots?[i].identity.access = Access.off
            restored.bots?[i].paused = true
        }
        for i in (restored.savedPages ?? []).indices { restored.savedPages?[i].watch = nil }
        for i in (restored.schedules ?? []).indices { restored.schedules?[i].blocked = true }
        for i in (restored.watches ?? []).indices { restored.watches?[i].followUp = nil }
        for i in restored.chats.indices { restored.chats[i].followUps = nil }
        let id = UUID()
        let target = ProfileSnapshot.generation(profile, id)
        try await ProfileSnapshot.copy(root: source, documents: source.appending(path: "Library"),
                                       archive: JSONEncoder().encode(restored), destination: target, metadata: metadata)
        guard active === workspace, workspace.filesRevision == revision, (try? workspace.snapshotData()) == original else {
            try? FileManager.default.removeItem(at: target)
            throw Provider.Failure.changed
        }
        // Switch only after the entire replacement is present. Never overwrite a live folder.
        let defaults = UserDefaults.standard
        let key = ProfileSnapshot.key(profile)
        let prior = defaults.string(forKey: key)
        defaults.set(id.uuidString, forKey: key)
        let next = Workspace(profile: profile)
        guard next.issue == nil, next.root.standardizedFileURL.path == target.standardizedFileURL.path else {
            defaults.set(prior, forKey: key)
            try? FileManager.default.removeItem(at: target)
            throw Provider.Failure.storage
        }
        next.noticeName = metadata.name
        workspace.speech.stop()
        workspace.presentation = nil
        sessions[profile] = next
        rename(metadata.name)
        for item in workspace.data.schedules ?? [] { next.updateReminder(item) }
        next.refreshReminders()
        BackgroundPrompts.refresh()
    }

    func rename(_ name: String) {
        guard let i = entries.firstIndex(where: { $0.id == current }) else { return }
        entries[i].name = name
        active.noticeName = name
        active.refreshReminders()
        persist()
    }

    private func persist() {
        UserDefaults.standard.set(try? JSONEncoder().encode(entries), forKey: "profiles")
    }
}

extension Workspace {
    func clearBrowserCache() {
        let types: Set<String> = [WKWebsiteDataTypeDiskCache, WKWebsiteDataTypeMemoryCache]
        for id in [profile] + data.participants.map(\.id) {
            BrowserStore.store(for: id).removeData(ofTypes: types, modifiedSince: .distantPast) {}
        }
    }

    func notify(_ status: String, approval: UUID? = nil, route: ActivityRoute? = nil) {
        lastResult = status
        guard data.notifications == true else { return }
        let approvalNeeded = route?.approval != nil || approval != nil
        let success = status == "Task completed" || status == "Host task completed" || status == "Channel reply sent"
        let enabled: Bool?
        if status == "New group delivery" { enabled = data.inboxAlerts == true }
        else { enabled = approvalNeeded ? data.approvalAlerts : (success ? data.resultAlerts : data.failureAlerts) }
        guard enabled != false else { return }
        let content = UNMutableNotificationContent()
        content.title = data.privateAlerts == true ? "Tact" : noticeName
        content.body = DisplayText.label(status)
        content.threadIdentifier = profile.uuidString
        content.userInfo = ["foreground": data.foregroundAlerts == true]
        if data.alertSound != false { content.sound = .default }
        let identifier = route?.identifier ?? notificationRoute(approval: approval)?.identifier ?? profile.uuidString
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
    }
}
