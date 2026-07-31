import MusicKit
import SwiftUI

#if os(iOS)
    struct MobileScrobblerView: View {
        @EnvironmentObject private var scrobbler: ScrobbleManager
        @AppStorage("scrobblePercentage") private var scrobblePercentage = 70

        var body: some View {
            NavigationStack {
                Form {
                    Section("Apple Music") {
                        if scrobbler.musicAuthorization == .authorized {
                            LabeledContent("Status", value: scrobbler.isPlaying ? "Playing" : "Waiting for playback")
                            LabeledContent("Now playing", value: nowPlaying)
                        } else {
                            Button("Allow Apple Music Access") {
                                scrobbler.requestAppleMusicAccess()
                            }
                        }
                    }

                    Section("Last.fm") {
                        if let username = scrobbler.username {
                            LabeledContent("Signed in as", value: username)
                            Button("Sign Out", role: .destructive) {
                                scrobbler.disconnect()
                            }
                        } else if scrobbler.pendingToken != nil {
                            Button("Finish Linking Last.fm") {
                                scrobbler.finishConnecting()
                            }
                            Text("Approve access in Safari, then return here.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        } else {
                            Button("Connect Last.fm") {
                                scrobbler.connect()
                            }
                        }
                    }

                    Section("Scrobbling") {
                        Slider(
                            value: Binding(
                                get: { Double(scrobblePercentage) },
                                set: { scrobblePercentage = Int($0) }
                            ),
                            in: 0 ... 100,
                            step: 5
                        ) {
                            Text("Scrobble at \(scrobblePercentage)%")
                        }
                        Text("Scrobbles after \(scrobblePercentage)% of a track, with a 30-second minimum.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }

                    if let error = scrobbler.lastError {
                        Section("Error") {
                            Text(error)
                                .foregroundStyle(.red)
                        }
                    }
                }
                .navigationTitle("ScrobbleKit")
            }
        }

        private var nowPlaying: String {
            guard let title = scrobbler.nowPlayingTitle, let artist = scrobbler.nowPlayingArtist else {
                return "Nothing detected"
            }
            return "\(title) — \(artist)"
        }
    }
#endif
