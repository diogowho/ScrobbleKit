import SwiftUI

#if os(macOS)
class AppDelegate: NSObject, NSApplicationDelegate {
    @AppStorage("showInDock") private var showInDock = false

    func applicationDidFinishLaunching(_: Notification) {
        if showInDock {
            NSApp.setActivationPolicy(.regular)
        } else {
            NSApp.setActivationPolicy(.accessory)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_: NSApplication) -> Bool {
        return false
    }

    func applicationWillTerminate(_: Notification) {}
}
#endif
