import Foundation

enum WeightUnit: String, Codable, CaseIterable, Identifiable {
    case kg, lb
    var id: Self { self }
    var label: String { self == .kg ? "Kilograms" : "Pounds" }
    func display(_ kg: Double) -> Double { self == .kg ? kg : kg * 2.2046226218 }
    func kilograms(_ value: Double) -> Double { self == .kg ? value : value / 2.2046226218 }
}

struct Cat: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var birthday: Date
    var colorIndex = 0
    var avatarPreset: Int?
    var avatarPhoto: Data?
    var avatarShape: CatAvatarShape?
    var issue = ""
    var issueStarted = Date()
    var issueTiming: IssueTiming?
    var issueOnsetDescription: String {
        switch issueTiming ?? .exact {
        case .exact: issueStarted.formatted(date: .abbreviated, time: .omitted)
        case .approximate: "Around " + issueStarted.formatted(date: .abbreviated, time: .omitted)
        case .unknown: "Not sure when it began"
        }
    }
}
enum CatAvatarShape: String, Codable, CaseIterable, Identifiable {
    case circle, catFace, den, roundedSquare
    var id: Self { self }
    var label: String {
        switch self {
        case .circle: "Circle"
        case .catFace: "Cat face"
        case .den: "Den"
        case .roundedSquare: "Rounded"
        }
    }
}
enum IssueTiming: String, Codable, CaseIterable, Identifiable {
    case exact = "I know the day", approximate = "Approximately", unknown = "I’m not sure"
    var id: Self { self }
}

enum CareKind: String, Codable, CaseIterable, Identifiable {
    case food, litter, medication, grooming, appointment, weight, observation, checkIn, dietChange
    var id: Self { self }
    var label: String {
        switch self {
        case .food: "Food"
        case .dietChange: "Food change"
        case .litter: "Litter"
        case .medication: "Medication"
        case .grooming: "Grooming"
        case .appointment: "Vet & vaccination"
        case .weight: "Weight"
        case .observation: "Observation"
        case .checkIn: "Check-in"
        }
    }
    var symbol: String {
        switch self {
        case .food, .dietChange: "fork.knife"
        case .litter: "tray.full.fill"
        case .medication: "pills.fill"
        case .grooming: "scissors"
        case .appointment: "calendar.badge.clock"
        case .weight: "scalemass.fill"
        case .observation: "text.bubble.fill"
        case .checkIn: "heart.fill"
        }
    }
}

struct CareStep: Codable, Identifiable, Hashable {
    var id = UUID()
    var title: String
    var category: CareKind?
    // Compatibility for the explicit labels shipped with the original setup.
    // Unrecognized custom steps are never inferred to be feeding or medication.
    var effectiveCategory: CareKind? {
        if let category { return category }
        switch title {
        case "Wet food eaten": return .food
        case "Probiotic given", "Immunity supplement given": return .medication
        case "Box 1 cleaned", "Box 2 cleaned": return .litter
        default: return nil
        }
    }
    var mealName: String? {
        switch title {
        case "Wet food eaten": "Wet food"
        case "Dry food eaten": "Dry food"
        case "Treat eaten": "Treat"
        default: nil
        }
    }
}

enum RepeatRule: String, Codable, CaseIterable, Identifiable {
    case daily, weekly, once
    var id: Self { self }
}

struct Routine: Codable, Identifiable, Hashable {
    var id = UUID()
    var title: String
    var kind: CareKind = .food
    var catIDs: [UUID]
    var steps: [CareStep]
    var hour = 8
    var minute = 0
    var repeatRule: RepeatRule = .daily
    var startDate = Date()
    var reminders = false

    /// A stable summary of the whole routine, independent of today's progress.
    var taskHeading: String {
        var topics: [String] = []
        for step in steps {
            let topic: String
            switch step.title {
            case "Probiotic given", "Immunity supplement given":
                topic = "Supplements"
            default:
                switch step.effectiveCategory {
                case .food: topic = "Food"
                case .dietChange: topic = "Food change"
                case .litter: topic = "Litter"
                case .medication: topic = "Medication"
                case .grooming: topic = "Grooming"
                case .appointment: topic = "Vet care"
                case .weight: topic = "Weight"
                case .observation: topic = "Notes"
                case .checkIn: topic = "Check-in"
                case nil: topic = "Care"
                }
            }
            if !topics.contains(topic) { topics.append(topic) }
        }
        switch topics.count {
        case 0: return "Care routine"
        case 1: return topics[0] == "Litter" ? "Litter cleaning" : topics[0]
        case 2: return "\(topics[0]) & \(topics[1].lowercased())"
        default: return "Daily care"
        }
    }

    func scheduled(on date: Date, calendar: Calendar = .current) -> Date? {
        guard calendar.startOfDay(for: date) >= calendar.startOfDay(for: startDate) else { return nil }
        switch repeatRule {
        case .daily: break
        case .weekly:
            guard calendar.component(.weekday, from: date) == calendar.component(.weekday, from: startDate) else { return nil }
        case .once:
            guard calendar.isDate(date, inSameDayAs: startDate) else { return nil }
        }
        return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: date)
    }
    func occurrence(on date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return "\(id.uuidString)/\(c.year!)-\(c.month!)-\(c.day!)"
    }
    var expectedKeys: Set<String> {
        let targets = catIDs.isEmpty ? ["household"] : catIDs.map(\.uuidString)
        return Set(targets.flatMap { target in steps.map { "\(target)/\($0.id.uuidString)" } })
    }
}

struct CareRecord: Codable, Identifiable, Hashable {
    var id = UUID()
    var occurredAt = Date()
    var recordedAt = Date()
    var kind: CareKind
    var title: String
    var details: String
    var catIDs: [UUID] = []
    var author = "You"
    var occurrence: String?
    var completionKeys: Set<String> = []
    var skipped = false
    var weightKg: Double?
    var observations: [String: String] = [:]
    var attachments: [String] = []
    var originalText: String?
    var mealCatIDs: [UUID]?
    var issueID: UUID?
    var medicationID: UUID?
    var visitID: UUID?
}

struct Household: Codable {
    var schemaVersion = 1
    var onboarded = false
    var unit: WeightUnit = .kg
    var cats: [Cat] = []
    var routines: [Routine] = []
    var records: [CareRecord] = []
    var healthIssues: [HealthIssue] = []
    var medications: [MedicationCourse] = []
    var visits: [VetVisit] = []
    var documents: [CareDocument] = []
    var caregiverName = "You"
    var followUpHour = 20
    var followUpMinute = 0
    var followUpReminders = false

    init() {}
    enum CodingKeys: String, CodingKey {
        case schemaVersion, onboarded, unit, cats, routines, records, healthIssues, medications, visits, documents, caregiverName, followUpHour, followUpMinute, followUpReminders
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try c.decode(Int.self, forKey: .schemaVersion)
        onboarded = try c.decode(Bool.self, forKey: .onboarded)
        unit = try c.decode(WeightUnit.self, forKey: .unit)
        cats = try c.decode([Cat].self, forKey: .cats)
        routines = try c.decode([Routine].self, forKey: .routines)
        records = try c.decode([CareRecord].self, forKey: .records)
        healthIssues = try c.decodeIfPresent([HealthIssue].self, forKey: .healthIssues) ?? []
        medications = try c.decodeIfPresent([MedicationCourse].self, forKey: .medications) ?? []
        visits = try c.decodeIfPresent([VetVisit].self, forKey: .visits) ?? []
        documents = try c.decodeIfPresent([CareDocument].self, forKey: .documents) ?? []
        caregiverName = try c.decodeIfPresent(String.self, forKey: .caregiverName) ?? "You"
        followUpHour = try c.decodeIfPresent(Int.self, forKey: .followUpHour) ?? 20
        followUpMinute = try c.decodeIfPresent(Int.self, forKey: .followUpMinute) ?? 0
        followUpReminders = try c.decodeIfPresent(Bool.self, forKey: .followUpReminders) ?? false
        // Import an existing tracked concern once, without guessing its onset.
        if !c.contains(.healthIssues) {
            healthIssues = cats.filter { !$0.issue.isEmpty }.map { HealthIssue(catID: $0.id, title: $0.issue, onset: $0.issueStarted, timing: $0.issueTiming ?? .exact) }
        }
    }
}

extension Household {
    static func starter() -> Household {
        var data = Household()
        let calendar = Calendar.current
        data.cats = [
            Cat(name: "Kaddu", birthday: calendar.date(from: DateComponents(year: 2026, month: 6, day: 3))!, colorIndex: 0),
            Cat(name: "Imli", birthday: calendar.date(from: DateComponents(year: 2026, month: 7, day: 3))!, colorIndex: 1)
        ]
        return data
    }
}
