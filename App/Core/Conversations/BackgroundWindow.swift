import UIKit

// Each request owns its assertion across profile switches. iOS can decline or expire it.
@MainActor final class BackgroundWindow {
    private var id: UIBackgroundTaskIdentifier = .invalid
    private(set) var expired = false

    init(onExpire: @escaping @MainActor () -> Void) {
        id = UIApplication.shared.beginBackgroundTask(withName: "Tact request") { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.id != .invalid else { return }
                self.expired = true
                onExpire()
                self.end()
            }
        }
    }

    func end() {
        guard id != .invalid else { return }
        let current = id
        id = .invalid
        UIApplication.shared.endBackgroundTask(current)
    }
}
