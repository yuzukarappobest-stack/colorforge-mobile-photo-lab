import SwiftUI

@main
struct ColorForgeApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var viewModel = EditorViewModel()
    @StateObject private var sharedURLHandler = SharedURLHandler.shared

    var body: some Scene {
        WindowGroup {
            ContentView(viewModel: viewModel)
                .onOpenURL { url in
                    viewModel.loadSharedImage(from: url)
                }
                .onChange(of: sharedURLHandler.pendingURL) { _, url in
                    guard let url else { return }
                    viewModel.loadSharedImage(from: url)
                    sharedURLHandler.pendingURL = nil
                }
        }
    }
}
