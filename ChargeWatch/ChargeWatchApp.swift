import SwiftUI

@main
struct ChargeWatchApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        // No windows — menu bar only app (LSUIElement = YES in Info.plist)
        Settings { EmptyView() }
    }
}
