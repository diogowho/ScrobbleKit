import SwiftUI

#if os(macOS)
    class AppDelegate: NSObject, NSApplicationDelegate {
        @AppStorage("showInDock") private var showInDock = false
        var onOpenURL: ((URL) -> Void)?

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

        func application(_: NSApplication, open urls: [URL]) {
            urls.forEach { onOpenURL?($0) }
        }
    }
#endif
