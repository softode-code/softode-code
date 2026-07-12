import Foundation

/// UserDefaults keys — the single source of truth shared by the SwiftUI views
/// (via @AppStorage) and the sync pipeline (via `SyncSettings.current()`).
enum SettingsKeys {
    static let autoSyncOnConnect = "autoSyncOnConnect"
    static let syncHighlights = "syncHighlights"
    static let syncVocabulary = "syncVocabulary"
    static let vaultPath = "obsidianVaultPath"
    static let vaultSubfolder = "obsidianSubfolder"
    static let obsidianTemplate = "obsidianTemplate"
    static let ankiMode = "ankiMode"
    static let ankiDeck = "ankiDeck"
    static let ankiModel = "ankiModel"
    static let defineWords = "defineWords"
    static let csvExportPath = "csvExportPath"
}

enum AnkiMode: String, CaseIterable, Identifiable {
    case ankiConnect
    case csv

    var id: String { rawValue }
    var label: String {
        switch self {
        case .ankiConnect: return "AnkiConnect (live push)"
        case .csv: return "CSV export"
        }
    }
}

/// Immutable snapshot of settings taken at the start of a sync run.
struct SyncSettings {
    var syncHighlights: Bool
    var syncVocabulary: Bool
    var vaultPath: String
    var vaultSubfolder: String
    var template: String
    var ankiMode: AnkiMode
    var ankiDeck: String
    var ankiModel: String
    var defineWords: Bool
    var csvExportPath: String

    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            SettingsKeys.autoSyncOnConnect: true,
            SettingsKeys.syncHighlights: true,
            SettingsKeys.syncVocabulary: true,
            SettingsKeys.vaultPath: "",
            SettingsKeys.vaultSubfolder: "Kobo Highlights",
            SettingsKeys.ankiMode: AnkiMode.ankiConnect.rawValue,
            SettingsKeys.ankiDeck: "Kobo::My Words",
            SettingsKeys.ankiModel: "Kobo Vocabulary",
            SettingsKeys.defineWords: true,
            SettingsKeys.csvExportPath: "",
        ])
    }

    static func current() -> SyncSettings {
        let d = UserDefaults.standard
        let storedTemplate = d.string(forKey: SettingsKeys.obsidianTemplate)
        return SyncSettings(
            syncHighlights: d.bool(forKey: SettingsKeys.syncHighlights),
            syncVocabulary: d.bool(forKey: SettingsKeys.syncVocabulary),
            vaultPath: d.string(forKey: SettingsKeys.vaultPath) ?? "",
            vaultSubfolder: d.string(forKey: SettingsKeys.vaultSubfolder) ?? "Kobo Highlights",
            template: (storedTemplate?.isEmpty == false) ? storedTemplate! : DefaultTemplate.text,
            ankiMode: AnkiMode(rawValue: d.string(forKey: SettingsKeys.ankiMode) ?? "")
                ?? .ankiConnect,
            ankiDeck: d.string(forKey: SettingsKeys.ankiDeck) ?? "Kobo::My Words",
            ankiModel: d.string(forKey: SettingsKeys.ankiModel) ?? "Kobo Vocabulary",
            defineWords: d.bool(forKey: SettingsKeys.defineWords),
            csvExportPath: d.string(forKey: SettingsKeys.csvExportPath) ?? "")
    }
}
