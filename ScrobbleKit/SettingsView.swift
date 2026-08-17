import SwiftUI
#if os(macOS)
    import AppKit
    import ServiceManagement
    import UniformTypeIdentifiers
#endif

struct SettingsView: View {
    @EnvironmentObject private var scrobbler: ScrobbleManager
    @AppStorage("openAtLogin") private var openAtLogin = false
    @AppStorage("showInDock") private var showInDock = true
    @AppStorage("scrobblePercentage") private var scrobblePercentage = 70
    #if os(macOS)
        @AppStorage("restrictScrobblingToSelectedApps") private var restrictScrobblingToSelectedApps = false
        @AppStorage("selectedScrobbleSources") private var selectedScrobbleSources = Data()
        @State private var selectedApps: [ScrobbleSource] = []
    #endif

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
            .frame(width: 430, height: 360)
            .onAppear {
                NSApp.activate(ignoringOtherApps: true)
                selectedApps = ScrobbleSource.load(from: selectedScrobbleSources)
            }
            .onChange(of: selectedApps) { _, apps in
                selectedScrobbleSources = ScrobbleSource.save(apps)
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

            #if os(macOS)
                Section("Apps") {
                    Toggle("Only scrobble selected apps", isOn: $restrictScrobblingToSelectedApps)

                    if restrictScrobblingToSelectedApps {
                        if selectedApps.isEmpty {
                            Text("Add an app to start scrobbling. Playback from all other apps is ignored.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(selectedApps) { app in
                                HStack {
                                    Text(app.name)
                                    Spacer()
                                    Button("Remove", role: .destructive) {
                                        selectedApps.removeAll { $0.id == app.id }
                                    }
                                    .buttonStyle(.borderless)
                                }
                            }
                        }

                        Button("Add App…") {
                            chooseApp()
                        }
                    }
                }
            #endif
        }
        .formStyle(.grouped)
    }

    #if os(macOS)
        private func chooseApp() {
            let panel = NSOpenPanel()
            panel.title = "Choose an App to Scrobble"
            panel.prompt = "Add App"
            panel.canChooseFiles = true
            panel.canChooseDirectories = false
            panel.allowsMultipleSelection = false
            panel.allowedContentTypes = [.applicationBundle]

            panel.begin { response in
                guard response == .OK,
                      let url = panel.url,
                      let bundle = Bundle(url: url),
                      let bundleIdentifier = bundle.bundleIdentifier
                else { return }

                let name = (bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
                    ?? (bundle.object(forInfoDictionaryKey: "CFBundleName") as? String)
                    ?? url.deletingPathExtension().lastPathComponent
                let source = ScrobbleSource(bundleIdentifier: bundleIdentifier, name: name)
                guard !selectedApps.contains(source) else { return }
                selectedApps.append(source)
            }
        }
    #endif
}

#Preview {
    SettingsView()
}
