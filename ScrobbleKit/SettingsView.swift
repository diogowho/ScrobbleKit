import SwiftUI
#if os(macOS)
    import ServiceManagement
#endif

struct SettingsView: View {
    @EnvironmentObject private var scrobbler: ScrobbleManager
    @AppStorage("openAtLogin") private var openAtLogin = false
    @AppStorage("showInDock") private var showInDock = true
    @AppStorage("scrobblePercentage") private var scrobblePercentage = 70

    var body: some View {
        TabView {
            GeneralSettings
                .tabItem {
                    Label("General", systemImage: "gearshape")
                }

            ScrobblingSettings
                .tabItem {
                    Label("Scrobbling", systemImage: "music.note")
                }
        }
        .navigationTitle("Settings")
        #if os(macOS)
            .frame(width: 380, height: 260)
            .onAppear {
                NSApp.activate(ignoringOtherApps: true)
            }
        #endif
    }

    private var GeneralSettings: some View {
        Form {
            Section {
                #if os(macOS)
                    Toggle("Open at login", isOn: $openAtLogin)
                        .onChange(of: openAtLogin) { _, isOn in
                            if isOn {
                                try? SMAppService.mainApp.register()
                            } else {
                                try? SMAppService.mainApp.unregister()
                            }
                        }

                    Toggle("Show in dock", isOn: $showInDock)
                        .onChange(of: showInDock) { _, newValue in
                            NSApp.setActivationPolicy(newValue ? .regular : .accessory)
                            NSApp.activate(ignoringOtherApps: true)
                            NSApp.windows.first(where: { $0.canBecomeKey })?.makeKeyAndOrderFront(nil)
                        }
                #endif
            }

            Section("Last.fm") {
                if let username = scrobbler.username {
                    LabeledContent("Account", value: username)
                    Button("Sign Out", role: .destructive) {
                        scrobbler.disconnect()
                    }
                } else {
                    Text("Connect your account to scrobble your listening history.")
                        .foregroundStyle(.secondary)
                    Button("Connect to Last.fm…") {
                        scrobbler.connect()
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private var ScrobblingSettings: some View {
        Form {
            Section("Scrobbling") {
                LabeledContent("Scrobble after") {
                    HStack(spacing: 12) {
                        Slider(
                            value: Binding(
                                get: { Double(scrobblePercentage) },
                                set: { scrobblePercentage = Int($0) }
                            ),
                            in: 0 ... 100,
                            step: 5
                        )
                        .frame(width: 150)
                        Text("\(Int(scrobblePercentage))%")
                            .monospacedDigit()
                            .frame(width: 36, alignment: .trailing)
                    }
                }

                Text("A track is scrobbled after \(Int(scrobblePercentage))% has played.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

#Preview {
    SettingsView()
}
