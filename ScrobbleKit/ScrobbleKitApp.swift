import SwiftUI

@main
struct ScrobbleKitApp: App {
    @StateObject private var scrobbler = ScrobbleManager()

    var body: some Scene {
        // TODO: gray(?) the icon when no playback is detected
        MenuBarExtra("ScrobbleKit", systemImage: "music.note") {
            if scrobbler.isAuthenticated {
                Text("Signed in as \(scrobbler.username!)")
            } else if scrobbler.pendingToken != nil {
                Button("Authorise") {
                    scrobbler.finishConnecting()
                }
            } else {
                Button("Connect to Last.fm...") {
                    scrobbler.connect()
                }
            }

            Divider()

            if let title = scrobbler.nowPlayingTitle, let artist = scrobbler.nowPlayingArtist {
                Text(scrobbler.isPlaying ? "Playing \(title) - \(artist)" : "Playback paused")
            } else {
                Text("No playback detected")
            }

            Divider()

            SettingsLink {
                Text("Preferences...")
            }

            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
        }

        Settings {
            SettingsView()
                .environmentObject(scrobbler)
                .frame(width: 420)
        }
    }
}
