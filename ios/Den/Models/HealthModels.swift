import Foundation

enum IssueState: String, Codable, CaseIterable, Identifiable {
    case following = "Following", resolved = "Resolved", stopped = "Follow-up stopped"
    var id: Self { self }
}
struct HealthIssue: Codable, Identifiable, Hashable {
    var id = UUID()
    var catID: UUID
    var title: String
    var onset = Date()
    var timing: IssueTiming = .unknown
    var notes = ""
    var state: IssueState = .following
    var followUp = true
    var endedAt: Date?
    var createdAt = Date()
    var onsetLabel: String {
        switch timing {
        case .exact: onset.formatted(date: .abbreviated, time: .omitted)
        case .approximate: "Around " + onset.formatted(date: .abbreviated, time: .omitted)
        case .unknown: "Onset unknown"
        }
    }
}
struct DoseTime: Codable, Identifiable, Hashable {
    var id = UUID()
    var hour = 8
    var minute = 0
    func date(on day: Date) -> Date { Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day }
}
struct MedicationCourse: Codable, Identifiable, Hashable {
    var id = UUID()
    var catID: UUID
    var name: String
    var instructions = ""
    var prescribedBy = ""
    var doseAmount: String?
    var doseUnit: String?
    var labelDetail: String?
    var form: String?
    var sourceText: String?
    var issueID: UUID?
    var startDate = Date()
    var endDate: Date?
    var times: [DoseTime] = [DoseTime()]
    var asNeeded = false
    var archived = false
    var reminders = false
    var doseSummary: String { [doseAmount, doseUnit].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " ") }
    func scheduled(on date: Date) -> Bool {
        let day = Calendar.current.startOfDay(for: date)
        return !archived && day >= Calendar.current.startOfDay(for: startDate) && (endDate == nil || day <= Calendar.current.startOfDay(for: endDate!))
    }
    func occurrence(slot: DoseTime, on date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return "med/\(id)/\(slot.id)/\(c.year!)-\(c.month!)-\(c.day!)"
    }
}
enum VisitKind: String, Codable, CaseIterable, Identifiable {
    case checkup = "Vet visit", vaccination = "Vaccination", followup = "Follow-up"
    var id: Self { self }
}
struct VetVisit: Codable, Identifiable, Hashable {
    var id = UUID()
    var catIDs: [UUID]
    var kind: VisitKind = .checkup
    var title = "Vet visit"
    var date = Date()
    var clinic = ""
    var questions = ""
    var outcome = ""
    var completed = false
    var cancelled = false
    var reminders = false
}
enum DocumentCategory: String, Codable, CaseIterable, Identifiable {
    case report = "Vet report", prescription = "Prescription", vaccination = "Vaccination record", invoice = "Invoice", other = "Other"
    var id: Self { self }
}
struct CareDocument: Codable, Identifiable, Hashable {
    var id = UUID()
    var title: String
    var catIDs: [UUID]
    var category: DocumentCategory = .report
    var date = Date()
    var filename: String
    var originalFilename: String
    var issueID: UUID?
    var visitID: UUID?
    var note = ""
}
