#!/usr/bin/env python3
"""Generate KoboSyncTests/Fixtures/sample.sqlite — a miniature KoboReader.sqlite
with the tables/columns the app reads (Bookmark, content, WordList), covering:
  - store-bought and sideloaded books
  - a sideloaded book with no `content` row (title fallback path)
  - highlights with and without notes, varied colors
  - a dogear row that must be filtered out
  - chapter-level content rows that must not duplicate joins
Deterministic output so the fixture is stable in git.
"""
import os
import sqlite3

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "KoboSyncTests", "Fixtures", "sample.sqlite")

DDL = """
CREATE TABLE content (
    ContentID TEXT NOT NULL PRIMARY KEY,
    ContentType TEXT,
    MimeType TEXT,
    BookID TEXT,
    BookTitle TEXT,
    Title TEXT,
    Attribution TEXT
);
CREATE TABLE Bookmark (
    BookmarkID TEXT NOT NULL PRIMARY KEY,
    VolumeID TEXT NOT NULL,
    ContentID TEXT,
    Text TEXT,
    Annotation TEXT,
    Type TEXT,
    ChapterProgress REAL,
    Color INTEGER,
    DateCreated TEXT,
    DateModified TEXT,
    Hidden TEXT
);
CREATE TABLE WordList (
    Text TEXT NOT NULL PRIMARY KEY,
    VolumeId TEXT,
    DictSuffix TEXT,
    DateCreated TEXT
);
"""

WIND = "file:///mnt/onboard/Rothfuss, Patrick - The Name of the Wind.epub"
MEDS = "8e0447b8-8e3d-4035-9a41-cc0e2dd0e2a1"  # Kobo-store style volume id
DEEP = "file:///mnt/onboard/Newport, Cal - Deep Work.epub"
GHOST = "file:///mnt/onboard/Unknown%20Author%20-%20Forgotten_Essays.epub"  # no content row

CONTENT = [
    (WIND, "6", "application/epub+zip", None, None, "The Name of the Wind", "Patrick Rothfuss"),
    (WIND + "#chapter7", "9", None, WIND, "The Name of the Wind", "Chapter 7: Of Beginnings", None),
    (MEDS, "6", "application/x-kobo-epub+zip", None, None, "Meditations", "Marcus Aurelius"),
    (MEDS + "!!chapter2", "9", None, MEDS, "Meditations", "Book Two", None),
    (DEEP, "6", "application/epub+zip", None, None, "Deep Work", "Cal Newport"),
]

BOOKMARKS = [
    # (id, volume, text, annotation, type, progress, color, created)
    ("bm-wind-1", WIND,
     "Words are pale shadows of forgotten names. As names have power, words have power.",
     None, "highlight", 0.12, 0, "2026-06-20T21:14:05.000"),
    ("bm-wind-2", WIND,
     "It's the questions we can't answer that teach us the most.",
     "Theme: curiosity as engine of the whole book.", "annotation", 0.34, 2,
     "2026-06-21T08:02:41.000"),
    ("bm-wind-3", WIND,
     "We understand how dangerous a mask can be. We all become what we pretend to be.",
     None, "highlight", 0.58, 1, "2026-06-23T22:47:19.000"),
    ("bm-meds-1", MEDS,
     "You have power over your mind - not outside events. Realize this, and you will find strength.",
     None, "highlight", 0.08, 0, "2026-07-01T07:15:00.000"),
    ("bm-meds-2", MEDS,
     "Waste no more time arguing about what a good man should be. Be one.",
     "Read this every Monday.", "annotation", 0.61, 3, "2026-07-02T07:20:30.000"),
    ("bm-deep-1", DEEP,
     "Clarity about what matters provides clarity about what does not.",
     None, "highlight", 0.22, 0, "2026-07-05T19:33:12.000"),
    ("bm-ghost-1", GHOST,
     "An essay is a mirror the writer holds up at an angle.",
     None, "highlight", 0.44, 2, "2026-07-08T23:01:55.000"),
    # Must be filtered out: a dogear with no text.
    ("bm-dogear-1", WIND, None, None, "dogear", 0.77, 0, "2026-06-24T10:00:00.000"),
]

WORDS = [
    ("serendipity", WIND, "-en", "2026-06-20T21:20:11.000"),
    ("halcyon", WIND, "-en", "2026-06-22T20:05:43.000"),
    ("obdurate", MEDS, "-en", "2026-07-01T07:18:09.000"),
    ("susurrus", GHOST, "-en", "2026-07-08T23:05:21.000"),
    ("laconic", DEEP, "-en", "2026-07-06T18:40:02.000"),
]


def main():
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    if os.path.exists(OUT):
        os.remove(OUT)
    db = sqlite3.connect(OUT)
    db.executescript(DDL)
    db.executemany("INSERT INTO content VALUES (?,?,?,?,?,?,?)", CONTENT)
    db.executemany(
        "INSERT INTO Bookmark VALUES (?,?,?,?,?,?,?,?,?,NULL,'false')",
        [(i, v, v, t, a, ty, p, c, d) for (i, v, t, a, ty, p, c, d) in BOOKMARKS],
    )
    db.executemany("INSERT INTO WordList VALUES (?,?,?,?)", WORDS)
    db.commit()
    db.close()
    print(f"wrote {os.path.normpath(OUT)}")


if __name__ == "__main__":
    main()
