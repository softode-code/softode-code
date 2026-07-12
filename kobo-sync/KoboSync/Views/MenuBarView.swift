import AppKit
import SwiftUI

/// The glanceable menu-bar popover: status, last sync, Sync Now, and the two
/// quick per-type toggles.
struct MenuBarView: View {
    @EnvironmentObject private var app: AppState
    @Environment(\.openWindow) private var openWindow

    @AppStorage(SettingsKeys.syncHighlights) private var syncHighlights = true
    @AppStorage(SettingsKeys.syncVocabulary) private var syncVocabulary = true

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                DeviceStatusPill(connected: app.deviceConnected)
                Spacer()
            }

            Text(app.isSyncing ? "Syncing…" : app.lastSyncLine)
                .font(Type.chrome(11))
                .foregroundStyle(Color.inkSecondary)
                .lineLimit(2)

            Button {
                app.syncNow(trigger: .manual)
            } label: {
                Label(app.isSyncing ? "Syncing…" : "Sync Now",
                      systemImage: "arrow.triangle.2.circlepath")
                    .frame(maxWidth: .infinity)
            }
            .controlSize(.large)
            .buttonStyle(.borderedProminent)
            .tint(Color.spine)
            .disabled(!app.deviceConnected || app.isSyncing)

            VStack(alignment: .leading, spacing: 8) {
                Toggle("Sync highlights", isOn: $syncHighlights)
                Toggle("Sync vocabulary", isOn: $syncVocabulary)
            }
            .toggleStyle(.switch)
            .controlSize(.mini)
            .font(Type.chrome(12))

            Divider()

            HStack {
                Button("Open KoboSync") {
                    openWindow(id: "main")
                    NSApp.activate(ignoringOtherApps: true)
                }
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }
            }
            .buttonStyle(.plain)
            .font(Type.chrome(12))
            .foregroundStyle(Color.inkSecondary)
        }
        .padding(14)
        .frame(width: 270)
    }
}
