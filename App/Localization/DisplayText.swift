import Foundation

enum DisplayText {
    // Localize Tact's stored state labels at the display boundary. Never pass
    // a prompt, model reply, provider ID, file name or custom name here.
    static func label(_ key: String) -> String {
        guard !key.isEmpty else { return "" }
        return Bundle.main.localizedString(forKey: key, value: key, table: nil)
    }
}
