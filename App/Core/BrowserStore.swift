import WebKit

@MainActor
enum BrowserStore {
    // WebKit reserves UUID 1. Keep the original profile's archive and Keychain IDs unchanged.
    static let personal = UUID(uuidString: "636CA72A-9338-4E56-904D-D044B5C5C30E")!

    static func store(for owner: UUID) -> WKWebsiteDataStore {
        WKWebsiteDataStore(forIdentifier: owner == Profiles.original ? personal : owner)
    }
}
