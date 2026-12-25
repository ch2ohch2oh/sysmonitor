import SwiftUI
import ServiceManagement

enum DisplayMode: String, CaseIterable, Identifiable {
    case text = "Text"
    case miniChart = "Mini Chart"
    
    var id: String { self.rawValue }
}

struct SettingsView: View {
    @AppStorage("statusBarDisplayMode") private var displayMode: DisplayMode = .miniChart
    @ObservedObject var preferences = MenuBarPreferences.shared
    @StateObject private var autostart = Autostart.shared

    var body: some View {
        Form {
            Section("Menu Bar") {
                Picker("Style", selection: $displayMode) {
                    ForEach(DisplayMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                MenuBarReadingRows(preferences: preferences)
            }
            Section("General") {
                Toggle("Start at Login", isOn: Binding(
                    get: { autostart.isEnabled },
                    set: { autostart.toggle(enabled: $0) }
                ))
                if autostart.needsApproval {
                    Text("Approve SysMonitor in System Settings → General → Login Items.")
                        .font(.caption).foregroundColor(.secondary)
                    Button("Open Login Items") { SMAppService.openSystemSettingsLoginItems() }
                }
                if let error = autostart.errorMessage {
                    Text(error).font(.caption).foregroundColor(.red).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .formStyle(.grouped)
        .toggleStyle(.switch)
        .controlSize(.small)
        .scrollDisabled(true)
        .frame(width: 360)
        .fixedSize()
        .onAppear { autostart.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in autostart.refresh() }
    }
}

struct SettingsView_Previews: PreviewProvider {
    static var previews: some View {
        SettingsView()
    }
}
