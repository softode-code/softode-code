import AppKit
import Foundation
import SwiftUI

/// Root observable state: device presence, library data for the views, and
/// the entry point for sync runs.
@MainActor
final class AppState: ObservableObject {

    @Published var deviceVolume: URL?
    @Published var isSyncing = false
    @Published var lastOutcome: SyncOutcome?
    @Published var books: [Book] = []
    @Published var words: [SavedWord] = []
    @Published var runs: [SyncRun] = []
    @Published var isPickingDebugDatabase = false

    let store: LibraryStore
    private let watcher = VolumeWatcher()

    var deviceConnected: Bool { deviceVolume != nil }

    init() {
        SyncSettings.registerDefaults()

        let supportDir = FileManager.default.urls(
            for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("KoboSync", isDirectory: true)
        try? FileManager.default.createDirectory(
            at: supportDir, withIntermediateDirectories: true)

        do {
            store = try LibraryStore(
                databaseURL: supportDir.appendingPathComponent("library.sqlite"))
        } catch {
            fatalError("Could not open the KoboSync library database: \(error)")
        }

        reloadFromStore()

        watcher.onDeviceChange = { [weak self] volume in
            Task { @MainActor in self?.deviceDidChange(volume) }
        }
        watcher.start()
    }

    // MARK: - Device

    private func deviceDidChange(_ volume: URL?) {
        let wasConnected = deviceVolume != nil
        deviceVolume = volume
        // Auto-sync only on the nil → connected transition, and only if the
        // user has the toggle on.
        if !wasConnected, volume != nil,
           UserDefaults.standard.bool(forKey: SettingsKeys.autoSyncOnConnect) {
            syncNow(trigger: .deviceConnected)
        }
    }

    // MARK: - Sync entry points

    func syncNow(trigger: SyncTrigger) {
        guard let volume = deviceVolume,
              let databaseURL = KoboDatabase.findDatabase(onVolume: volume) else { return }
        runSync(databaseURL: databaseURL, trigger: trigger)
    }

    /// Debug path: run the full pipeline against any KoboReader.sqlite file —
    /// develop and demo without a device plugged in.
    func syncFromFile(_ url: URL) {
        runSync(databaseURL: url, trigger: .debugFile)
    }

    private func runSync(databaseURL: URL, trigger: SyncTrigger) {
        guard !isSyncing else { return }
        isSyncing = true
        let store = self.store
        Task {
            let outcome = await SyncCoordinator.run(
                koboDatabaseURL: databaseURL,
                store: store,
                settings: SyncSettings.current(),
                trigger: trigger)
            await MainActor.run {
                self.isSyncing = false
                self.lastOutcome = outcome
                self.reloadFromStore()
                NotificationService.notify(outcome: outcome)
            }
        }
    }

    // MARK: - Library access for views

    func reloadFromStore() {
        books = (try? store.fetchBooks()) ?? []
        words = (try? store.fetchWords()) ?? []
        runs = (try? store.fetchRuns()) ?? []
    }

    func highlights(for book: Book) -> [Highlight] {
        (try? store.fetchHighlights(volumeId: book.volumeId)) ?? []
    }

    var lastSyncLine: String {
        guard let run = runs.first else { return "Not synced yet" }
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        let when = formatter.localizedString(for: run.startedAt, relativeTo: Date())
        var counts: [String] = []
        if run.highlightsAdded > 0 { counts.append("\(run.highlightsAdded) highlights") }
        if run.wordsAdded > 0 { counts.append("\(run.wordsAdded) words") }
        let suffix = counts.isEmpty ? "up to date" : counts.joined(separator: ", ")
        return "Synced \(when) · \(suffix)"
    }
}
