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
        Form {
            if let username = scrobbler.username {
                Section("Last.fm") {
                    LabeledContent("Signed in as", value: username)
                    Button("Sign Out", role: .destructive) {
                        scrobbler.disconnect()
                    }
                }
            }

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

                #endif

                #if os(macOS)
                    Toggle("Show in dock", isOn: $showInDock)
                        .onChange(of: showInDock) { _, newValue in
                            NSApp.setActivationPolicy(newValue ? .regular : .accessory)
                        }
                #endif
            } header: {
                Text("General")
            }

            Section {
                HStack {
                    Text("Scrobble at")
                    Slider(
                        value: Binding(
                            get: { Double(scrobblePercentage) },
                            set: { scrobblePercentage = Int($0) }
                        ),
                        in: 0 ... 100,
                        step: 5
                    )
                    .frame(width: 200)
                    Text("\(Int(scrobblePercentage))%")
                        .frame(width: 50, alignment: .trailing)
                }

                Text("Track will be scrobbled when \(Int(scrobblePercentage))% has been played")
                    .font(.caption)
                    .foregroundColor(.secondary)
            } header: {
                Text("Scrobbling")
            }
        }
        .padding()
        #if os(macOS)
            .frame(width: 420, height: 260)
            .onAppear {
                NSApp.activate(ignoringOtherApps: true)
            }
        #endif
    }
}

#Preview {
    SettingsView()
}
