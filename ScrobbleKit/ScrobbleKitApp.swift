import SwiftUI
#if os(macOS)
    import AppKit
#endif

@main
struct ScrobbleKitApp: App {
    #if os(macOS)
        @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    #endif
    @StateObject private var scrobbler = ScrobbleManager()

    var body: some Scene {
        #if os(macOS)
            // TODO: gray(?) the icon when no playback is detected
            MenuBarExtra("ScrobbleKit", systemImage: "music.note") {
                if scrobbler.isAuthenticated {
                    Text("Signed in as \(scrobbler.username!)")
                } else {
                    Button("Connect to Last.fm...") {
                        scrobbler.connect()
                    }
                }

                if let error = scrobbler.lastError {
                    Text(error)
                        .foregroundStyle(.red)
                        .lineLimit(2)
                }

                Divider()
                    .onAppear {
                        appDelegate.onOpenURL = { url in
                            scrobbler.completeLastFMAuthentication(url)
                        }
                    }

                if let title = scrobbler.nowPlayingTitle, let artist = scrobbler.nowPlayingArtist {
                    Text(scrobbler.isPlaying ? "Playing \(title) - \(artist)" : "Playback paused")
                } else {
                    Text("No playback detected")
                }

                Divider()

                SettingsMenuItem()

                Button("Quit") {
                    NSApplication.shared.terminate(nil)
                }
            }
        #endif

        #if os(iOS)
            WindowGroup {
                MobileScrobblerView()
                    .environmentObject(scrobbler)
            }
        #endif

        #if os(macOS)
            Settings {
                SettingsView()
                    .environmentObject(scrobbler)
            }
            .windowResizability(.contentSize)
        #endif
    }

    #if os(macOS)
        private struct SettingsMenuItem: View {
            @Environment(\.openSettings) private var openSettings

            var body: some View {
                Button("Preferences…") {
                    let app = NSApplication.shared
                    app.activate(ignoringOtherApps: true)
                    openSettings()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        guard let window = app.windows.first(where: { $0.canBecomeKey }) else { return }
                        window.deminiaturize(nil)
                        window.makeKeyAndOrderFront(nil)
                    }
                }
                .keyboardShortcut(",", modifiers: .command)
            }
        }
    #endif
}
