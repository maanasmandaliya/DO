import Foundation
import UserNotifications

/// Schedules local notifications for task reminders.
enum NotificationService {
    static func requestAuthorizationIfNeeded() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        default:
            return false
        }
    }

    /// UNUserNotificationCenter's remove calls block on a reply from the system's
    /// notification service. Running them here keeps a slow or stuck service from
    /// freezing the app; the serial queue keeps cancel-then-schedule in order.
    private static let queue = DispatchQueue(label: "do.notifications", qos: .utility)

    @MainActor
    static func sync(_ task: TaskItem) {
        let id = task.id.uuidString
        guard !task.isCompleted, let date = task.reminderDate, date > .now else {
            queue.async { remove(id) }
            return
        }

        let content = UNMutableNotificationContent()
        content.title = task.title
        content.body = task.dueLabel.map { "Due \($0)" } ?? "Reminder from DO"
        content.sound = .default
        content.threadIdentifier = "do.tasks"
        content.userInfo = ["taskID": id]

        let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        queue.async {
            remove(id)
            UNUserNotificationCenter.current().add(request)
        }
    }

    static func cancel(taskID: UUID) {
        let id = taskID.uuidString
        queue.async { remove(id) }
    }

    private static func remove(_ id: String) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
    }
}
