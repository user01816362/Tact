import Foundation

enum BrowserStoreID {
    static let originalProfile = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
    // WebKit rejects the original profile's sentinel. Its archive and Keychain keys must stay stable.
    private static let personal = UUID(uuidString: "636CA72A-9338-4E56-904D-D044B5C5C30E")!

    static func resolve(_ owner: UUID) -> UUID {
        owner == originalProfile ? personal : owner
    }
}
