import SwiftUI

extension View {
    func browserLauncher(storeID: UUID) -> some View {
        modifier(BrowserLauncher(storeID: storeID))
    }
}

private struct BrowserLauncher: ViewModifier {
    let storeID: UUID
    @State private var browsing = false

    func body(content: Content) -> some View {
        content
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Browser", systemImage: "safari") { browsing = true }
                }
                .visibilityPriority(.high)
            }
            .navigationDestination(isPresented: $browsing) { ProfileBrowser(id: storeID) }
    }
}

extension URL {
    var isBrowserPage: Bool {
        scheme?.lowercased() == "https" && host?.isEmpty == false && user == nil && password == nil
    }
}
