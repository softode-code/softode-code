import AppKit
import SwiftUI

@main
struct KoboSyncApp: App {
    @StateObject private var app = AppState()

    var body: some Scene {
        WindowGroup("KoboSync", id: "main") {
            MainWindowView()
                .environmentObject(app)
                .frame(minWidth: 940, minHeight: 580)
        }
        .commands {
            CommandGroup(after: .newItem) {
                Button("Sync Now") { app.syncNow(trigger: .manual) }
                    .keyboardShortcut("r", modifiers: .command)
                    .disabled(!app.deviceConnected || app.isSyncing)
                Button("Sync from Database File…") {
                    app.isPickingDebugDatabase = true
                }
            }
        }

        MenuBarExtra {
            MenuBarView()
                .environmentObject(app)
        } label: {
            Image(systemName: app.isSyncing
                ? "arrow.triangle.2.circlepath.circle.fill"
                : "book.closed.circle")
        }
        .menuBarExtraStyle(.window)
    }
}
