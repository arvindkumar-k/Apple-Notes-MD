import EventKit
import Foundation

/// Creates Apple Reminders for "[] task @tomorrow 3pm" lines.
@MainActor
final class ReminderService {
    static let shared = ReminderService()
    private let store = EKEventStore()

    struct Due { let date: Date; let hasTime: Bool }

    /// Understands natural phrases such as "tomorrow", "fri 3pm", "dec 20 at 9".
    static func date(from phrase: String) -> Due? {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue) else { return nil }
        let ns = phrase as NSString
        guard let m = detector.firstMatch(in: phrase, range: NSRange(location: 0, length: ns.length)),
              let date = m.date,
              m.range.length >= ns.length - 2 else { return nil } // the phrase must be (almost) all date
        let lower = phrase.lowercased()
        let hasTime = lower.range(of: #"\d\s*(am|pm)|\d:\d|noon|midnight|\bat\s+\d"#, options: .regularExpression) != nil
        return Due(date: date, hasTime: hasTime)
    }

    static func label(for date: Date, hasTime: Bool) -> String {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate(hasTime ? "EEEdMMMjmm" : "EEEdMMM")
        return f.string(from: date)
    }

    func add(title: String, due: Date, hasTime: Bool, noteTitle: String) async -> Bool {
        do {
            let granted = try await store.requestFullAccessToReminders()
            guard granted else {
                Log.write("reminders: access denied")
                return false
            }
            let reminder = EKReminder(eventStore: store)
            reminder.title = title
            let wanted = Prefs.reminderList
            reminder.calendar = store.calendars(for: .reminder).first { !wanted.isEmpty && $0.title == wanted }
                ?? store.defaultCalendarForNewReminders()
            let units: Set<Calendar.Component> = hasTime ? [.year, .month, .day, .hour, .minute] : [.year, .month, .day]
            reminder.dueDateComponents = Calendar.current.dateComponents(units, from: due)
            if hasTime { reminder.addAlarm(EKAlarm(absoluteDate: due)) }
            if !noteTitle.isEmpty { reminder.notes = "From the note “\(noteTitle)”" }
            try store.save(reminder, commit: true)
            Log.write("reminders: added “\(title)”")
            return true
        } catch {
            Log.write("reminders: \(error.localizedDescription)")
            return false
        }
    }
}
