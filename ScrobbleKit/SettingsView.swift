import ServiceManagement
import SwiftUI

struct SettingsView: View {
    @AppStorage("openAtLogin") private var openAtLogin = false
    // FIXME: showInDock is ignored when app is relaunched
    @AppStorage("showInDock") private var showInDock = true
    @AppStorage("scrobblePercentage") private var scrobblePercentage = 70

    var body: some View {
        Form {
            Section {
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
                        if newValue {
                            NSApp.setActivationPolicy(.regular)
                        } else {
                            NSApp.setActivationPolicy(.accessory)
                        }
                    }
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
        .frame(width: 420, height: 200)
    }
}

#Preview {
    SettingsView()
}
