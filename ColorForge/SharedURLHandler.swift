import UIKit

@MainActor
final class SharedURLHandler: ObservableObject {
    @Published var pendingURL: URL?

    static let shared = SharedURLHandler()

    func handle(_ url: URL) {
        pendingURL = url
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ app: UIApplication, open url: URL, options: [UIApplication.OpenURLOptionsKey: Any] = [:]) -> Bool {
        Task { @MainActor in
            SharedURLHandler.shared.handle(url)
        }
        return true
    }
}
