import AppKit
import SwiftUI

// MARK: - Bookshelf

/// The cover-forward bookshelf grid.
struct LibraryView: View {
    @EnvironmentObject private var app: AppState

    var body: some View {
        NavigationStack {
            Group {
                if app.books.isEmpty {
                    EmptyState(
                        systemImage: "books.vertical",
                        title: "Your shelf is waiting",
                        message: "Plug in your Kobo to bring your highlights home. "
                            + "They'll appear here, one note per book.")
                } else {
                    shelf
                }
            }
            .background(Color.paper)
            .navigationDestination(for: Book.self) { book in
                BookDetailView(book: book)
            }
        }
    }

    private var shelf: some View {
        ScrollView {
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 150, maximum: 185), spacing: 24)],
                alignment: .leading, spacing: 28
            ) {
                ForEach(app.books) { book in
                    NavigationLink(value: book) {
                        BookCard(book: book)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(28)
        }
    }
}

struct BookCard: View {
    let book: Book

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            GeneratedCover(title: book.title, author: book.author)
            VStack(alignment: .leading, spacing: 2) {
                Text(book.title)
                    .font(Type.reading(13, weight: .semibold))
                    .foregroundStyle(Color.ink)
                    .lineLimit(2)
                if let author = book.author {
                    Text(author)
                        .font(Type.chrome(11))
                        .foregroundStyle(Color.inkSecondary)
                        .lineLimit(1)
                }
                Text("\(book.highlightCount) highlight\(book.highlightCount == 1 ? "" : "s")")
                    .font(Type.chrome(10))
                    .foregroundStyle(Color.inkFaint)
            }
        }
    }
}

// MARK: - The reading surface

/// One book's highlights, set like a well-typeset page: serif, ~65-character
/// measure, generous margins, marker-tinted blockquotes.
struct BookDetailView: View {
    @EnvironmentObject private var app: AppState
    let book: Book
    @State private var highlights: [Highlight] = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                header
                ForEach(highlights) { highlight in
                    HighlightCard(highlight: highlight)
                }
            }
            .frame(maxWidth: 660, alignment: .leading)
            .padding(.horizontal, 44)
            .padding(.vertical, 36)
            .frame(maxWidth: .infinity)
        }
        .background(Color.paper)
        .navigationTitle(book.title)
        .onAppear { highlights = app.highlights(for: book) }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(book.title)
                .font(Type.reading(28, weight: .bold))
                .foregroundStyle(Color.ink)
            if let author = book.author {
                Text(author)
                    .font(Type.reading(16))
                    .italic()
                    .foregroundStyle(Color.inkSecondary)
            }
            Text("\(highlights.count) highlight\(highlights.count == 1 ? "" : "s")")
                .font(Type.chrome(11))
                .foregroundStyle(Color.inkFaint)
                .padding(.top, 2)
        }
        .padding(.bottom, 8)
    }
}

struct HighlightCard: View {
    let highlight: Highlight
    @State private var hovering = false

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            RoundedRectangle(cornerRadius: 2)
                .fill(Color.marker(highlight.color))
                .frame(width: 4)

            VStack(alignment: .leading, spacing: 8) {
                Text(highlight.text)
                    .font(Type.reading(16))
                    .foregroundStyle(Color.ink)
                    .lineSpacing(5)
                    .textSelection(.enabled)

                if let note = highlight.note {
                    (Text("Note  ").font(Type.chrome(10, weight: .bold))
                        .foregroundStyle(Color.spine)
                        + Text(note).font(Type.reading(13)).italic()
                        .foregroundStyle(Color.inkSecondary))
                        .textSelection(.enabled)
                }

                HStack(spacing: 6) {
                    if let location = highlight.location {
                        Text(location)
                    }
                    if let date = highlight.dateCreated {
                        Text("·")
                        Text(date.formatted(date: .abbreviated, time: .omitted))
                    }
                }
                .font(Type.chrome(10))
                .foregroundStyle(Color.inkFaint)
            }

            Spacer(minLength: 0)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.paperRaised)
                .shadow(color: .black.opacity(hovering ? 0.10 : 0.05),
                        radius: hovering ? 5 : 3, y: 2))
        .overlay(alignment: .topTrailing) {
            if hovering {
                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(highlight.text, forType: .string)
                } label: {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 11))
                        .foregroundStyle(Color.inkSecondary)
                }
                .buttonStyle(.plain)
                .padding(10)
                .help("Copy highlight")
            }
        }
        .onHover { hovering = $0 }
    }
}
