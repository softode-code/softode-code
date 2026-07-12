import SwiftUI

/// The vocabulary browser: word list on the left, dictionary-headword detail
/// on the right.
struct VocabularyView: View {
    @EnvironmentObject private var app: AppState
    @State private var selected: SavedWord?

    var body: some View {
        if app.words.isEmpty {
            EmptyState(
                systemImage: "character.book.closed",
                title: "No words yet",
                message: "Words you save with “Add to My Words” on your Kobo "
                    + "will gather here — and become Anki cards.")
        } else {
            HSplitView {
                wordList
                    .frame(minWidth: 220, idealWidth: 260, maxWidth: 340)
                detail
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private var wordList: some View {
        List(app.words, selection: $selected) { word in
            VStack(alignment: .leading, spacing: 2) {
                Text(word.word)
                    .font(Type.reading(15, weight: .medium))
                    .foregroundStyle(Color.ink)
                if let book = word.bookTitle {
                    Text(book)
                        .font(Type.chrome(10))
                        .foregroundStyle(Color.inkFaint)
                        .lineLimit(1)
                }
            }
            .padding(.vertical, 3)
            .tag(word)
        }
        .listStyle(.inset)
        .scrollContentBackground(.hidden)
        .background(Color.paperRaised)
    }

    @ViewBuilder
    private var detail: some View {
        if let word = selected {
            WordDetailView(word: word)
        } else {
            EmptyState(
                systemImage: "text.magnifyingglass",
                title: "Pick a word",
                message: "Select a word to see its definition and Anki status.")
        }
    }
}

/// A word set like a dictionary headword.
struct WordDetailView: View {
    let word: SavedWord

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(word.word)
                    .font(Type.reading(36, weight: .bold))
                    .foregroundStyle(Color.ink)
                    .textSelection(.enabled)

                if let definition = word.definition, !definition.isEmpty {
                    Text(definition)
                        .font(Type.reading(15))
                        .foregroundStyle(Color.ink)
                        .lineSpacing(5)
                        .textSelection(.enabled)
                } else {
                    Text("No definition fetched yet.")
                        .font(Type.chrome(13))
                        .italic()
                        .foregroundStyle(Color.inkFaint)
                }

                HStack(spacing: 8) {
                    if let book = word.bookTitle {
                        chip(icon: "book.closed", text: book)
                    }
                    if let date = word.dateCreated {
                        chip(icon: "calendar",
                             text: date.formatted(date: .abbreviated, time: .omitted))
                    }
                    chip(icon: word.inAnki ? "checkmark.circle.fill" : "circle.dashed",
                         text: word.inAnki ? "In Anki" : "Not in Anki yet",
                         tint: word.inAnki ? .green : Color.inkSecondary)
                }
                .padding(.top, 4)
            }
            .frame(maxWidth: 560, alignment: .leading)
            .padding(36)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Color.paper)
    }

    private func chip(icon: String, text: String, tint: Color = Color.inkSecondary) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon).font(.system(size: 10))
            Text(text).font(Type.chrome(11, weight: .medium))
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(Capsule().fill(Color.paperInset))
    }
}
