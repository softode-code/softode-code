# KoboSync

A native macOS menu-bar app that brings your Kobo eReader's **highlights** and
**"My Words" vocabulary** home — automatically.

Plug in your Kobo → KoboSync notices → new highlights become beautifully
formatted **Obsidian** notes (one per book), and newly saved words become
**Anki** flashcards with definitions. Browse everything in a warm,
reading-room style window; tune everything in Settings.

## How it works

Everything lives in one SQLite file on the device, exposed over USB:
`/Volumes/<Kobo>/.kobo/KoboReader.sqlite`.

| On the Kobo | Table | Destination |
| --- | --- | --- |
| Highlights + your notes | `Bookmark` (joined to `content`) | Obsidian — one Markdown note per book |
| "Add to My Words" | `WordList` | Anki — `Kobo::My Words` deck |

Both Kobo-store *and* sideloaded books keep their highlights in this local
database, so a single USB sync covers your whole library — no cloud service
required.

**Safety:** KoboSync never opens the live database on the device (Kobo keeps
it in WAL mode; touching it in place risks corrupting the reader's library).
Every sync copies the database + WAL sidecars to a temp folder and reads only
the copy.

## Features

- **Auto-sync on connect** — a `NSWorkspace` volume watcher fires the moment
  the Kobo mounts (toggleable; independent highlight/vocabulary switches).
- **Menu-bar presence** — glanceable status, last-sync summary, Sync Now,
  quick toggles.
- **Library browser** — cover-forward bookshelf; each book opens a
  reading-surface view: serif typography, ~65-character measure,
  marker-tinted highlights, your notes as annotations.
- **Vocabulary browser** — dictionary-headword styling, definition, source
  book, "In Anki" status.
- **Obsidian export** — Mustache-style template, editable in Settings with a
  live preview. Only the block between `<!-- kobo-sync:start/end -->` markers
  is rewritten on re-sync, so your own prose in a note **survives**.
- **Anki export** — pushes live via [AnkiConnect](https://foosoft.net/projects/anki-connect/)
  (deck/note type auto-created, duplicate-safe), with a CSV fallback when
  Anki isn't running. Definitions fetched from the free
  [dictionaryapi.dev](https://dictionaryapi.dev/).
- **Idempotent** — a local library store (Application Support) dedupes by
  Kobo's stable IDs; syncing twice adds nothing twice. It also powers offline
  browsing and the Sync History view.

## Getting started

Requirements: macOS 14+, Xcode 15+, [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
brew install xcodegen
cd kobo-sync
xcodegen generate
open KoboSync.xcodeproj   # then ⌘R
```

First-run setup (once):

1. **Settings → Obsidian** — choose your vault (and optionally the subfolder,
   default `Kobo Highlights`).
2. **Settings → Anki** — install the AnkiConnect add-on in Anki
   (Tools → Add-ons → Get Add-ons → code `2055492159`), then hit **Test**.
3. Plug in your Kobo. That's it — from now on, plugging in the cable *is* the
   workflow.

No device handy? **File → Sync from Database File…** runs the whole pipeline
against any `KoboReader.sqlite` copy (try `KoboSyncTests/Fixtures/sample.sqlite`).

## Template variables

The Obsidian note template (Settings → Obsidian → Note template) is a
Mustache-like subset — `{{var}}`, `{{#section}}…{{/section}}`,
`{{^inverted}}…{{/inverted}}` — with **no HTML escaping** (output is Markdown).

| Variable | Meaning |
| --- | --- |
| `{{book.title}}` / `{{book.titleYaml}}` | Title (raw / quote-escaped for frontmatter) |
| `{{book.author}}`, `{{book.highlightCount}}` | Author, count |
| `{{syncDate}}` | Today, `yyyy-MM-dd` |
| `{{#highlights}}…{{/highlights}}` | One iteration per highlight |
| `{{text}}`, `{{note}}` | The passage; your note (if any) |
| `{{location}}`, `{{date}}`, `{{meta}}` | "42%", "Jun 21, 2026", both joined |
| `{{colorName}}` | `yellow` / `coral` / `green` / `blue` |

Keep the `<!-- kobo-sync:start -->` / `<!-- kobo-sync:end -->` markers in the
template: they delimit the managed region that re-syncs replace.

## Project layout

```
KoboSync/
  App/        AppState, SyncCoordinator, SyncSettings
  Kobo/       VolumeWatcher, KoboDatabase (safe staging), repositories
  Library/    LibraryStore (GRDB, Application Support) + models
  Outputs/    TemplateEngine, ObsidianExporter, AnkiExporter, DictionaryService
  Views/      DesignSystem + menu bar, shelf, reading surface, vocab, history, settings
KoboSyncTests/  Unit tests + Fixtures/sample.sqlite (see scripts/make_fixture.py)
```

Tests: `⌘U` in Xcode, or `xcodebuild test -scheme KoboSync`.

## Roadmap

- Real cover art from the device's `.kobo-images` cache
- Per-highlight exclude/edit before export
- `.apkg` generation (no AnkiConnect needed) via genanki
- Reading-font choice (Literata, Atkinson Hyperlegible, OpenDyslexic)
- Custom app icon; notarized DMG for sharing

## Acknowledgements

Built on the community's knowledge of the Kobo database:
[export-kobo](https://github.com/pettarin/export-kobo),
[kobo-wordlist-exporter](https://github.com/Evrience/kobo-wordlist-exporter),
[kobo-to-anki](https://github.com/WhoKanICan/kobo-to-anki).
Powered by [GRDB.swift](https://github.com/groue/GRDB.swift).
