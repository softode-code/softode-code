import Foundation
import UserNotifications

/// Gentle, non-spammy sync feedback: one soft notification per meaningful run.
enum NotificationService {

    static func notify(outcome: SyncOutcome) {
        // Silent when nothing changed — a background citizen shouldn't nag.
        guard !outcome.isNoop else { return }

        var body: [String] = []
        if outcome.notesWritten > 0 {
            body.append("\(outcome.notesWritten) Obsidian note\(outcome.notesWritten == 1 ? "" : "s") updated")
        }
        if outcome.ankiAdded > 0 {
            body.append("\(outcome.ankiAdded) card\(outcome.ankiAdded == 1 ? "" : "s") sent to Anki")
        }
        if !outcome.errors.isEmpty {
            body.append(outcome.errors.first!)
        }
        post(title: outcome.summary, body: body.joined(separator: " · "))
    }

    private static func post(title: String, body: String) {
        // UNUserNotificationCenter requires a real app bundle; guard so the
        // pipeline stays usable from tests.
        guard Bundle.main.bundleIdentifier != nil else { return }
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .badge]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = title
            if !body.isEmpty { content.body = body }
            center.add(UNNotificationRequest(
                identifier: UUID().uuidString, content: content, trigger: nil))
        }
    }
}
