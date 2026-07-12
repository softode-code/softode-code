import Foundation

/// Orchestrates one sync run: stage a safe copy of the Kobo database, extract,
/// dedupe into the library store, export to Obsidian/Anki per the user's
/// toggles, and record the run. Errors in one stage are collected and the
/// remaining stages still run.
enum SyncCoordinator {

    static func run(
        koboDatabaseURL: URL,
        store: LibraryStore,
        settings: SyncSettings,
        trigger: SyncTrigger
    ) async -> SyncOutcome {
        var outcome = SyncOutcome(trigger: trigger)

        let stagedURL: URL
        do {
            stagedURL = try KoboDatabase.stageCopy(of: koboDatabaseURL)
        } catch {
            outcome.errors.append("Could not read the Kobo database: \(error.localizedDescription)")
            try? store.record(outcome)
            return outcome
        }
        defer { KoboDatabase.removeStagedCopy(stagedURL) }

        // MARK: Highlights → library → Obsidian
        if settings.syncHighlights {
            do {
                let kobo = try KoboDatabase.open(stagedCopy: stagedURL)
                let rows = try HighlightRepository.fetchAll(kobo)
                let (newCount, changedVolumeIds) = try store.ingest(highlights: rows)
                outcome.highlightsAdded = newCount

                if !changedVolumeIds.isEmpty {
                    if settings.vaultPath.isEmpty {
                        outcome.errors.append(
                            "New highlights saved, but no Obsidian vault is set — choose one in Settings.")
                    } else {
                        let exporter = ObsidianExporter(
                            vaultURL: URL(fileURLWithPath: (settings.vaultPath as NSString)
                                .expandingTildeInPath),
                            subfolder: settings.vaultSubfolder,
                            template: settings.template)
                        for volumeId in changedVolumeIds.sorted() {
                            guard let book = try store.book(volumeId: volumeId) else { continue }
                            let highlights = try store.fetchHighlights(volumeId: volumeId)
                            do {
                                _ = try exporter.export(book: book, highlights: highlights)
                                outcome.notesWritten += 1
                            } catch {
                                outcome.errors.append(
                                    "Obsidian note for “\(book.title)” failed: \(error.localizedDescription)")
                            }
                        }
                    }
                }
            } catch {
                outcome.errors.append("Highlight extraction failed: \(error.localizedDescription)")
            }
        }

        // MARK: Vocabulary → library → definitions → Anki
        if settings.syncVocabulary {
            do {
                let kobo = try KoboDatabase.open(stagedCopy: stagedURL)
                let rows = try WordRepository.fetchAll(kobo)
                let newWords = try store.ingest(words: rows)
                outcome.wordsAdded = newWords.count

                if settings.defineWords {
                    for word in newWords {
                        if let definition = await DictionaryService.define(word) {
                            try? store.saveDefinition(definition, for: word)
                        }
                    }
                }

                let pending = try store.wordsPendingAnki()
                if !pending.isEmpty {
                    let exporter = AnkiExporter(settings: settings)
                    let result = await exporter.deliver(words: pending)
                    outcome.ankiAdded = result.delivered.count
                    try store.markInAnki(result.delivered)
                    if let error = result.error { outcome.errors.append(error) }
                }
            } catch {
                outcome.errors.append("Vocabulary sync failed: \(error.localizedDescription)")
            }
        }

        do {
            try store.record(outcome)
        } catch {
            outcome.errors.append("Could not record sync history: \(error.localizedDescription)")
        }
        return outcome
    }
}
