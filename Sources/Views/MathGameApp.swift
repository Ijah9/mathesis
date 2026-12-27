import SwiftUI

// App entry for the macOS build (no Xcode project).

@main
struct MathGameApp: App {
    @StateObject private var controller = MathGameController()

    var body: some Scene {
        WindowGroup {
            ContentView(controller: controller)
                .omniThemeRoot()
        }
    }
}
