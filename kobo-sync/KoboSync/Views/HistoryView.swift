import SwiftUI

/// Per-run sync log: what happened, when, and any errors.
struct HistoryView: View {
    @EnvironmentObject private var app: AppState

    var body: some View {
        if app.runs.isEmpty {
            EmptyState(
                systemImage: "clock.arrow.circlepath",
                title: "No syncs yet",
                message: "Every sync run — automatic or manual — is recorded here.")
        } else {
            List(app.runs) { run in
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: run.error == nil
                        ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .foregroundStyle(run.error == nil ? Color.green : Color.orange)
                        .font(.system(size: 14))
                        .padding(.top, 2)

                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Text(run.trigger.label)
                                .font(Type.chrome(13, weight: .semibold))
                                .foregroundStyle(Color.ink)
                            Spacer()
                            Text(run.startedAt.formatted(
                                date: .abbreviated, time: .shortened))
                                .font(Type.chrome(11))
                                .foregroundStyle(Color.inkFaint)
                        }
                        Text(summary(for: run))
                            .font(Type.chrome(12))
                            .foregroundStyle(Color.inkSecondary)
                        if let error = run.error {
                            Text(error)
                                .font(Type.chrome(11))
                                .foregroundStyle(Color.orange)
                                .textSelection(.enabled)
                        }
                    }
                }
                .padding(.vertical, 6)
            }
            .listStyle(.inset)
            .scrollContentBackground(.hidden)
            .background(Color.paper)
        }
    }

    private func summary(for run: SyncRun) -> String {
        var parts: [String] = []
        if run.highlightsAdded > 0 { parts.append("\(run.highlightsAdded) new highlights") }
        if run.notesWritten > 0 { parts.append("\(run.notesWritten) notes updated") }
        if run.wordsAdded > 0 { parts.append("\(run.wordsAdded) new words") }
        if run.ankiAdded > 0 { parts.append("\(run.ankiAdded) cards to Anki") }
        return parts.isEmpty ? "Everything already up to date" : parts.joined(separator: " · ")
    }
}
