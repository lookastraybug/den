import Foundation
import UserNotifications

@MainActor
final class ReminderService: NSObject, UNUserNotificationCenterDelegate {
    static let shared = ReminderService()
    weak var store: CareStore?
    private var generation = 0
    func configure(store: CareStore) {
        self.store = store
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        center.setNotificationCategories([
            UNNotificationCategory(identifier: "CARE", actions: [
                UNNotificationAction(identifier: "DONE", title: "All steps done", options: .foreground),
                UNNotificationAction(identifier: "LATER", title: "Not yet", options: []),
                UNNotificationAction(identifier: "SKIP", title: "Skip this time", options: .foreground)
            ], intentIdentifiers: []),
            UNNotificationCategory(identifier: "MEDICATION", actions: [UNNotificationAction(identifier: "REVIEW", title: "Review care", options: .foreground)], intentIdentifiers: [])
        ])
    }
    func requestAndSchedule(store: CareStore) async {
        do {
            let granted = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
            if granted { await schedule(store: store) }
            else { store.errorMessage = "Notifications are off. You can enable them in iPhone Settings → den → Notifications." }
        } catch { store.errorMessage = error.localizedDescription }
    }
    func schedule(store: CareStore) async {
        generation += 1; let token = generation
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }
        let old = await center.pendingNotificationRequests()
        guard generation == token else { return }
        center.removePendingNotificationRequests(withIdentifiers: old.filter { $0.identifier.hasPrefix("den/") }.map(\.identifier))
        var requests: [(Date, UNNotificationRequest)] = []
        for offset in 0..<7 {
            guard let day = Calendar.current.date(byAdding: .day, value: offset, to: .now) else { continue }
            for routine in store.data.routines where routine.reminders {
                guard let scheduled = routine.scheduled(on: day), !store.isComplete(routine, on: day) else { continue }
                for nudge in 0..<3 {
                    let time = scheduled.addingTimeInterval(Double(nudge) * 15 * 60)
                    guard time > .now else { continue }
                    let content = UNMutableNotificationContent()
                    content.title = routine.title
                    content.body = "\(routine.catIDs.isEmpty ? "Household" : store.names(routine.catIDs)): \(routine.steps.map(\.title).joined(separator: ", ")). Nudge \(nudge + 1) of 3."
                    content.sound = .default
                    content.categoryIdentifier = routine.kind == .medication || routine.steps.contains { $0.effectiveCategory == .medication } ? "MEDICATION" : "CARE"
                    content.userInfo = ["routine": routine.id.uuidString, "day": scheduled.timeIntervalSince1970]
                    let trigger = UNCalendarNotificationTrigger(dateMatching: Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: time), repeats: false)
                    requests.append((time, UNNotificationRequest(identifier: "den/\(routine.occurrence(on: day))/\(nudge)", content: content, trigger: trigger)))
                }
            }
        }
        func appendReminder(id: String, title: String, body: String, time: Date, route: String, target: UUID) {
            guard time > .now else { return }
            let content = UNMutableNotificationContent()
            content.title = title; content.body = body; content.sound = .default
            content.categoryIdentifier = "MEDICATION"
            content.userInfo = ["route": route, "target": target.uuidString]
            let trigger = UNCalendarNotificationTrigger(dateMatching: Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: time), repeats: false)
            requests.append((time, UNNotificationRequest(identifier: "den/" + id, content: content, trigger: trigger)))
        }
        for offset in 0..<7 {
            guard let day = Calendar.current.date(byAdding: .day, value: offset, to: .now) else { continue }
            for course in store.data.medications where course.reminders && !course.asNeeded && course.scheduled(on: day) {
                for slot in course.times where store.doseRecord(course, slot: slot, on: day) == nil {
                    for nudge in 0..<3 {
                        appendReminder(id: "\(course.occurrence(slot: slot, on: day))/\(nudge)", title: course.name, body: "\(store.names([course.catID])) · Review the prescribed care and what’s already recorded. Nudge \(nudge + 1) of 3.", time: slot.date(on: day).addingTimeInterval(Double(nudge) * 900), route: "medication", target: course.id)
                    }
                }
            }
            if store.data.followUpReminders {
                for issue in store.pendingIssues(on: day) {
                    let time = Calendar.current.date(bySettingHour: store.data.followUpHour, minute: store.data.followUpMinute, second: 0, of: day) ?? day
                    appendReminder(id: "issue/\(issue.id)/\(offset)", title: "How is \(store.names([issue.catID]))?", body: "A small check-in for \(issue.title.lowercased()). It’s okay if you didn’t see everything.", time: time, route: "issue", target: issue.id)
                }
            }
        }
        for visit in store.data.visits where visit.reminders && !visit.completed && !visit.cancelled {
            for (nudge, seconds) in [-86400.0, -7200.0, 0.0].enumerated() {
                appendReminder(id: "visit/\(visit.id)/\(nudge)", title: visit.title, body: "\(store.names(visit.catIDs)) · \(visit.date.formatted(date: .abbreviated, time: .shortened)). Your questions and care notes are ready in den.", time: visit.date.addingTimeInterval(seconds), route: "visit", target: visit.id)
            }
        }
        for (_, request) in requests.sorted(by: { $0.0 < $1.0 }).prefix(60) {
            guard generation == token else { return }
            do { try await center.add(request) } catch { store.errorMessage = "A reminder couldn’t be scheduled: \(error.localizedDescription)"; return }
        }
    }
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let info = response.notification.request.content.userInfo
        let routineID = (info["routine"] as? String).flatMap(UUID.init(uuidString:))
        let day = Date(timeIntervalSince1970: info["day"] as? Double ?? Date.now.timeIntervalSince1970)
        let route = info["route"] as? String
        let target = info["target"] as? String
        let action = response.actionIdentifier
        await MainActor.run {
            if let route, let target {
                UserDefaults.standard.set(route, forKey: "pendingCareRoute")
                UserDefaults.standard.set(target, forKey: "pendingCareTarget")
                NotificationCenter.default.post(name: .denCapture, object: nil)
                return
            }
            guard let store = self.store, let routine = store.data.routines.first(where: { $0.id == routineID }) else { return }
            if action == "DONE" {
                if routine.kind == .medication || routine.steps.contains(where: { $0.effectiveCategory == .medication }) { NotificationCenter.default.post(name: .denReviewRoutine, object: routine.id) }
                else { _ = store.complete(routine, on: day, occurredAt: .now) }
            }
            if action == "SKIP", !store.isComplete(routine, on: day) { _ = store.add(CareRecord(occurredAt: day, kind: routine.kind, title: "Skipped: \(routine.title)", details: "Skipped this occurrence", catIDs: routine.catIDs, occurrence: routine.occurrence(on: day), skipped: true)) }
            if action == "REVIEW" { NotificationCenter.default.post(name: .denReviewRoutine, object: routine.id) }
            Task { await self.schedule(store: store) }
        }
    }
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions { [.banner, .sound] }
}
extension Notification.Name { static let denReviewRoutine = Notification.Name("den.reviewRoutine"); static let denCapture = Notification.Name("den.capture") }
