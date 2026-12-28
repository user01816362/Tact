import SwiftUI
import UserNotifications
import WebKit

@MainActor @Observable final class Profiles {
    struct Entry: Identifiable, Codable {
        let id: UUID
        var name: String
    }

    static let original = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
    private(set) var entries: [Entry]
    private(set) var current: UUID
    private var sessions: [UUID: Workspace] = [:]

    init() {
        let defaults = UserDefaults.standard
        let saved = defaults.data(forKey: "profiles").flatMap { try? JSONDecoder().decode([Entry].self, from: $0) }
        let list = saved ?? [Entry(id: Self.original, name: String(localized: "Personal"))]
        entries = list
        current = list.first { $0.id.uuidString == defaults.string(forKey: "activeProfile") }?.id ?? Self.original
        for entry in list {
            let session = Workspace(profile: entry.id)
            session.noticeName = entry.name
            sessions[entry.id] = session
            if session.data.clearCache == true { session.clearBrowserCache() }
        }
    }

    var active: Workspace { sessions[current]! }
    var name: String { entries.first { $0.id == current }?.name ?? String(localized: "Personal") }

    func status(_ id: UUID) -> String {
        guard let session = sessions[id] else { return "" }
        if session.review != nil { return "Approval needed" }
        if session.retry != nil { return "Retrying" }
        if session.running != nil { return "Running" }
        return session.lastResult ?? ""
    }

    func select(_ id: UUID) {
        guard let session = sessions[id] else { return }
        guard id != current else { return }
        if active.review == nil { active.presentation = nil }
        if let pending = session.review { session.presentation = .toolReview(pending) }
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

    func rename(_ name: String) {
        guard let i = entries.firstIndex(where: { $0.id == current }) else { return }
        entries[i].name = name
        active.noticeName = name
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
            WKWebsiteDataStore(forIdentifier: id).removeData(ofTypes: types, modifiedSince: .distantPast) {}
        }
    }

    func notify(_ status: String) {
        lastResult = status
        guard data.notifications == true else { return }
        let content = UNMutableNotificationContent()
        content.title = noticeName
        content.body = DisplayText.label(status)
        content.sound = .default
        let request = UNNotificationRequest(identifier: profile.uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
    }
}
