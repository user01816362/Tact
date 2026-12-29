import WebKit

@MainActor
enum BrowserStore {
    static func store(for owner: UUID) -> WKWebsiteDataStore {
        WKWebsiteDataStore(forIdentifier: BrowserStoreID.resolve(owner))
    }
}
