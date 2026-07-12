import SwiftUI
import UniformTypeIdentifiers

enum SidebarItem: String, CaseIterable, Identifiable {
    case library, vocabulary, history, settings

    var id: String { rawValue }

    var label: String {
        switch self {
        case .library: return "Library"
        case .vocabulary: return "Vocabulary"
        case .history: return "Sync History"
        case .settings: return "Settings"
        }
    }

    var systemImage: String {
        switch self {
        case .library: return "books.vertical"
        case .vocabulary: return "character.book.closed"
        case .history: return "clock.arrow.circlepath"
        case .settings: return "gearshape"
        }
    }
}

struct MainWindowView: View {
    @EnvironmentObject private var app: AppState
    @State private var selection: SidebarItem? = .library

    var body: some View {
        NavigationSplitView {
            List(SidebarItem.allCases, selection: $selection) { item in
                Label(item.label, systemImage: item.systemImage)
                    .tag(item)
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 180, ideal: 200)
            .safeAreaInset(edge: .bottom) {
                DeviceStatusPill(connected: app.deviceConnected)
                    .padding(.bottom, 10)
            }
        } detail: {
            switch selection ?? .library {
            case .library: LibraryView()
            case .vocabulary: VocabularyView()
            case .history: HistoryView()
            case .settings: SettingsView()
            }
        }
        .navigationTitle("KoboSync")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    app.syncNow(trigger: .manual)
                } label: {
                    if app.isSyncing {
                        ProgressView().controlSize(.small)
                    } else {
                        Label("Sync Now", systemImage: "arrow.triangle.2.circlepath")
                    }
                }
                .disabled(!app.deviceConnected || app.isSyncing)
                .help(app.deviceConnected
                    ? "Sync highlights and vocabulary from your Kobo"
                    : "Plug in your Kobo to sync")
            }
        }
        .fileImporter(
            isPresented: $app.isPickingDebugDatabase,
            allowedContentTypes: [.data, .item]
        ) { result in
            if case .success(let url) = result {
                app.syncFromFile(url)
            }
        }
    }
}
