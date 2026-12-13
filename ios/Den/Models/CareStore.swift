import Foundation
import Observation

@MainActor @Observable
final class CareStore {
    private(set) var data: Household
    var errorMessage: String?
    var receiptID: UUID?
    private(set) var receiptIDs: [UUID] = []
    private let fileURL: URL
    private var writable = true

    init(fileURL: URL? = nil) {
        let folder = URL.applicationSupportDirectory.appending(path: "den", directoryHint: .isDirectory)
        self.fileURL = fileURL ?? folder.appending(path: "household.json")
        do {
            if FileManager.default.fileExists(atPath: self.fileURL.path) {
                let loaded = try JSONDecoder().decode(Household.self, from: Data(contentsOf: self.fileURL))
                guard loaded.schemaVersion == 1 else { throw CocoaError(.fileReadCorruptFile) }
                data = loaded
            } else { data = .starter() }
        } catch {
            data = Household(); writable = false
            errorMessage = "Your care records could not be opened. They have been left untouched. \(error.localizedDescription)"
        }
    }

    @discardableResult
    func update(_ change: (inout Household) -> Void) -> Bool {
        guard writable else { errorMessage = "Storage needs recovery before new records can be saved."; return false }
        var next = data
        change(&next)
        do {
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            let encoded = try JSONEncoder().encode(next)
            try encoded.write(to: fileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            data = next
            return true
        } catch {
            errorMessage = "This change wasn’t saved. Please try again. \(error.localizedDescription)"
            return false
        }
    }
    var records: [CareRecord] { data.records.sorted { $0.occurredAt > $1.occurredAt } }
    var receipt: CareRecord? { data.records.first { $0.id == receiptID } }
    var receiptRecords: [CareRecord] { receiptIDs.compactMap { id in data.records.first { $0.id == id } } }
    func names(_ ids: [UUID]) -> String {
        if ids.isEmpty { return "Household · cat unknown" }
        return data.cats.filter { ids.contains($0.id) }.map(\.name).joined(separator: " & ")
    }
    func completedKeys(_ routine: Routine, on date: Date = Date()) -> Set<String> {
        data.records.filter { $0.occurrence == routine.occurrence(on: date) }.reduce(into: Set<String>()) { $0.formUnion($1.completionKeys) }
    }
    func isComplete(_ routine: Routine, on date: Date = Date()) -> Bool {
        data.records.contains { $0.occurrence == routine.occurrence(on: date) && $0.skipped } || routine.expectedKeys.isSubset(of: completedKeys(routine, on: date))
    }
    func isSkipped(_ routine: Routine, on date: Date = Date()) -> Bool {
        data.records.contains { $0.occurrence == routine.occurrence(on: date) && $0.skipped }
    }
    func todayRoutines(on date: Date = Date()) -> [Routine] {
        data.routines.filter { $0.scheduled(on: date) != nil }.sorted { ($0.hour, $0.minute) < ($1.hour, $1.minute) }
    }
    func pendingRoutine(on date: Date = Date()) -> Routine? { todayRoutines(on: date).first { !isComplete($0, on: date) } }
    @discardableResult
    func add(_ record: CareRecord) -> Bool {
        addBatch([record])
    }
    @discardableResult
    func addBatch(_ records: [CareRecord]) -> Bool {
        let attributed = records.map { record in var value = record; if value.author == "You" { value.author = data.caregiverName }; return value }
        guard !records.isEmpty, update({ $0.records.append(contentsOf: attributed) }) else { return false }
        receiptIDs = records.map(\.id)
        receiptID = records.last?.id
        return true
    }
    func dismissReceipt() { receiptIDs = []; receiptID = nil }
    func undoReceipt() {
        let ids = Set(receiptIDs)
        if update({ $0.records.removeAll { ids.contains($0.id) } }) { receiptIDs = []; receiptID = nil }
    }
    func lastMeal(for catID: UUID, through date: Date = .now) -> CareRecord? {
        records.first { record in
            guard !record.skipped, record.occurredAt <= date else { return false }
            if let ids = record.mealCatIDs { return ids.contains(catID) }
            guard record.kind == .food, record.catIDs.contains(catID), !record.skipped else { return false }
            if record.occurrence == nil { return true }
            return data.routines.contains { routine in
                routine.steps.contains { $0.effectiveCategory == .food && record.completionKeys.contains("\(catID)/\($0.id.uuidString)") }
            }
        }
    }
    func mealRoutines(on date: Date) -> [Routine] {
        todayRoutines(on: date).filter { $0.steps.contains { $0.effectiveCategory == .food && $0.mealName == "Wet food" } && !isComplete($0, on: date) }
    }
    /// The caller explicitly chooses which occurrence this eating event belongs to.
    /// A food observation can never complete a supplement step.
    @discardableResult
    func logMeal(catIDs: [UUID], meal: String, date: Date, note: String, attachments: [String], routine: Routine?, originalText: String? = nil) -> Bool {
        guard !catIDs.isEmpty else { return false }
        let steps = routine?.steps.filter { $0.effectiveCategory == .food && $0.mealName == meal } ?? []
        if let routine, steps.isEmpty || !Set(catIDs).isSubset(of: Set(routine.catIDs)) {
            errorMessage = "This routine doesn’t include that meal for these cats. Record it as an extra meal instead."
            return false
        }
        let keys = Set(catIDs.flatMap { id in steps.map { "\(id)/\($0.id.uuidString)" } })
        let validKeys = routine.map { keys.intersection($0.expectedKeys).subtracting(completedKeys($0, on: date)) } ?? []
        if let routine, keys.intersection(completedKeys(routine, on: date)).count > 0 {
            errorMessage = "This meal is already recorded for the selected cats. Choose an extra meal if they ate again."
            return false
        }
        return add(CareRecord(occurredAt: date, kind: .food, title: "\(names(catIDs)) ate \(meal.lowercased())", details: note, catIDs: catIDs, occurrence: routine?.occurrence(on: date), completionKeys: validKeys, attachments: attachments, originalText: originalText, mealCatIDs: catIDs))
    }
    @discardableResult
    func complete(_ routine: Routine, keys: Set<String>? = nil, on date: Date = Date(), occurredAt: Date? = nil) -> Bool {
        let newKeys = (keys ?? routine.expectedKeys).intersection(routine.expectedKeys).subtracting(completedKeys(routine, on: date))
        guard !newKeys.isEmpty else { return false }
        let targets: [(String, String)] = routine.catIDs.isEmpty ? [("household", "Household")] : data.cats.filter { routine.catIDs.contains($0.id) }.map { ($0.id.uuidString, $0.name) }
        let details = targets.compactMap { id, name -> String? in
            let steps = routine.steps.filter { newKeys.contains("\(id)/\($0.id.uuidString)") }.map(\.title)
            return steps.isEmpty ? nil : "\(name): \(steps.joined(separator: ", "))"
        }.joined(separator: "\n")
        let recordedCats = routine.catIDs.filter { id in newKeys.contains { $0.hasPrefix(id.uuidString + "/") } }
        let eatingCats = recordedCats.filter { id in routine.steps.contains { $0.effectiveCategory == .food && newKeys.contains("\(id)/\($0.id.uuidString)") } }
        return add(CareRecord(occurredAt: occurredAt ?? date, kind: routine.kind, title: routine.title, details: details, catIDs: recordedCats, occurrence: routine.occurrence(on: date), completionKeys: newKeys, mealCatIDs: eatingCats))
    }
    /// Removes only the selected confirmations from one scheduled occurrence.
    /// Other cats, steps, and unrelated records remain intact.
    @discardableResult
    func uncomplete(_ routine: Routine, keys: Set<String>, on date: Date = Date()) -> Bool {
        let recorded = completedKeys(routine, on: date)
        return updateCompletion(routine, selected: recorded.subtracting(keys), initial: recorded, on: date)
    }

    /// Saves additions and removals together, preserving the timestamps of unchanged care.
    @discardableResult
    func updateCompletion(_ routine: Routine, selected: Set<String>, initial: Set<String>, on date: Date, reopenSkipped: Bool = false) -> Bool {
        guard completedKeys(routine, on: date) == initial else {
            errorMessage = "This routine changed while you were editing. Reopen it to review the latest items."
            return false
        }
        let keysToRemove = initial.subtracting(selected).intersection(routine.expectedKeys)
        let keysToAdd = selected.intersection(routine.expectedKeys).subtracting(initial)
        guard !keysToRemove.isEmpty || !keysToAdd.isEmpty || reopenSkipped else { return false }
        let occurrence = routine.occurrence(on: date)
        var changedRecordIDs: Set<UUID> = []
        let saved = update { data in
            if reopenSkipped { data.records.removeAll { $0.occurrence == occurrence && $0.skipped } }
            for index in data.records.indices.reversed() where data.records[index].occurrence == occurrence && !data.records[index].skipped {
                let removed = data.records[index].completionKeys.intersection(keysToRemove)
                guard !removed.isEmpty else { continue }
                changedRecordIDs.insert(data.records[index].id)
                data.records[index].completionKeys.subtract(removed)
                let remainingKeys = data.records[index].completionKeys
                if remainingKeys.isEmpty {
                    data.records.remove(at: index)
                    continue
                }

                let oldNames = data.cats.filter { data.records[index].catIDs.contains($0.id) }.map(\.name).joined(separator: " & ")
                data.records[index].catIDs = data.records[index].catIDs.filter { catID in
                    remainingKeys.contains { $0.hasPrefix(catID.uuidString + "/") }
                }
                if !oldNames.isEmpty && data.records[index].title.hasPrefix(oldNames + " ate ") {
                    let newNames = data.cats.filter { data.records[index].catIDs.contains($0.id) }.map(\.name).joined(separator: " & ")
                    data.records[index].title = newNames + data.records[index].title.dropFirst(oldNames.count)
                }
                if let mealCatIDs = data.records[index].mealCatIDs {
                    data.records[index].mealCatIDs = mealCatIDs.filter { catID in
                        routine.steps.contains { step in
                            step.effectiveCategory == .food && remainingKeys.contains("\(catID.uuidString)/\(step.id.uuidString)")
                        }
                    }
                }
                if data.records[index].title == routine.title {
                    let targets: [(String, String)] = routine.catIDs.isEmpty
                        ? [("household", "Household")]
                        : data.cats.filter { routine.catIDs.contains($0.id) }.map { ($0.id.uuidString, $0.name) }
                    data.records[index].details = targets.compactMap { id, name -> String? in
                        let steps = routine.steps.filter { remainingKeys.contains("\(id)/\($0.id.uuidString)") }.map(\.title)
                        return steps.isEmpty ? nil : "\(name): \(steps.joined(separator: ", "))"
                    }.joined(separator: "\n")
                }
            }
            if !keysToAdd.isEmpty {
                let cats = routine.catIDs.filter { id in keysToAdd.contains { $0.hasPrefix(id.uuidString + "/") } }
                let eatingCats = cats.filter { id in routine.steps.contains { $0.effectiveCategory == .food && keysToAdd.contains("\(id)/\($0.id)") } }
                let targets: [(String, String)] = routine.catIDs.isEmpty ? [("household", "Household")] : data.cats.filter { cats.contains($0.id) }.map { ($0.id.uuidString, $0.name) }
                let details = targets.compactMap { id, name -> String? in
                    let steps = routine.steps.filter { keysToAdd.contains("\(id)/\($0.id)") }.map(\.title)
                    return steps.isEmpty ? nil : "\(name): \(steps.joined(separator: ", "))"
                }.joined(separator: "\n")
                data.records.append(CareRecord(kind: routine.kind, title: routine.title, details: details, catIDs: cats, author: data.caregiverName, occurrence: occurrence, completionKeys: keysToAdd, mealCatIDs: eatingCats))
            }
        }
        if saved, !changedRecordIDs.isDisjoint(with: Set(receiptIDs)) { dismissReceipt() }
        return saved
    }
    func undo(_ id: UUID) {
        if update({ $0.records.removeAll { $0.id == id } }) { receiptIDs.removeAll { $0 == id }; if receiptID == id { receiptID = receiptIDs.last } }
    }
    func saveRoutine(_ routine: Routine) -> Bool {
        update { data in
            if let i = data.routines.firstIndex(where: { $0.id == routine.id }) { data.routines[i] = routine }
            else { data.routines.append(routine) }
        }
    }
    func pendingCheckIn(on date: Date = Date()) -> Cat? {
        data.cats.first { cat in
            !cat.issue.isEmpty && !data.records.contains { $0.kind == .checkIn && $0.catIDs.contains(cat.id) && Calendar.current.isDate($0.occurredAt, inSameDayAs: date) }
        }
    }
    func saveCheckIn(cat: Cat, answers: [String: String], note: String, attachments: [String]) -> Bool {
        // Each update is an observation. Earlier observations are retained, not silently replaced.
        add(CareRecord(kind: .checkIn, title: "\(cat.name)’s check-in", details: note, catIDs: [cat.id], observations: answers, attachments: attachments))
    }
    func finishOnboarding(cats: [Cat], unit: WeightUnit, routines: [Routine]? = nil) -> Bool {
        update { data in
            data.cats = cats; data.unit = unit; data.onboarded = true
            if data.routines.isEmpty {
                data.routines = routines ?? Self.suggestedRoutines(cats: cats)
            }
        }
    }
    static func suggestedRoutines(cats: [Cat]) -> [Routine] {
        let steps = [CareStep(title: "Wet food eaten", category: .food), CareStep(title: "Probiotic given", category: .medication), CareStep(title: "Immunity supplement given", category: .medication)]
        return [Routine(title: "Morning bowls", catIDs: cats.map(\.id), steps: steps), Routine(title: "Evening bowls", catIDs: cats.map(\.id), steps: [CareStep(title: "Wet food eaten", category: .food)], hour: 19, minute: 30), Routine(title: "Litter cleaning", kind: .litter, catIDs: [], steps: [CareStep(title: "Box 1 cleaned", category: .litter), CareStep(title: "Box 2 cleaned", category: .litter)], hour: 9)]
    }
    func saveAttachment(_ bytes: Data, ext: String = "jpg") throws -> String {
        let name = "\(UUID().uuidString).\(ext)"
        let folder = fileURL.deletingLastPathComponent().appending(path: "attachments", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try bytes.write(to: folder.appending(path: name), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        return name
    }
    func attachmentURL(_ name: String) -> URL { fileURL.deletingLastPathComponent().appending(path: "attachments/\(URL(fileURLWithPath: name).lastPathComponent)") }
}

extension CareStore {
    func issues(for catID: UUID) -> [HealthIssue] {
        data.healthIssues.filter { $0.catID == catID }.sorted { ($0.state == .following ? 0 : 1, -$0.createdAt.timeIntervalSince1970) < ($1.state == .following ? 0 : 1, -$1.createdAt.timeIntervalSince1970) }
    }
    func issueRecords(_ issue: HealthIssue) -> [CareRecord] { records.filter { $0.issueID == issue.id } }
    func pendingIssues(on date: Date = .now) -> [HealthIssue] {
        data.healthIssues.filter { issue in issue.state == .following && issue.followUp && !data.records.contains { $0.kind == .checkIn && $0.issueID == issue.id && Calendar.current.isDate($0.occurredAt, inSameDayAs: date) } }
    }
    @discardableResult func saveIssue(_ issue: HealthIssue) -> Bool {
        update { data in
            if let i = data.healthIssues.firstIndex(where: { $0.id == issue.id }) {
                let prior = data.healthIssues[i]
                if prior.state != issue.state {
                    data.records.append(CareRecord(kind: .observation, title: "\(issue.title): \(issue.state.rawValue.lowercased())", details: issue.notes, catIDs: [issue.catID], author: data.caregiverName, issueID: issue.id))
                }
                data.healthIssues[i] = issue
            } else {
                data.healthIssues.append(issue)
                data.records.append(CareRecord(kind: .observation, title: "Started following \(issue.title)", details: "First noticed: \(issue.onsetLabel)\n\(issue.notes)", catIDs: [issue.catID], author: data.caregiverName, issueID: issue.id))
            }
            if let i = data.cats.firstIndex(where: { $0.id == issue.catID }) {
                let first = data.healthIssues.first { $0.catID == issue.catID && $0.state == .following && $0.followUp }
                data.cats[i].issue = first?.title ?? ""
                if let first { data.cats[i].issueStarted = first.onset; data.cats[i].issueTiming = first.timing }
            }
        }
    }
    @discardableResult func saveMedication(_ course: MedicationCourse) -> Bool {
        update { data in
            if let i = data.medications.firstIndex(where: { $0.id == course.id }) { data.medications[i] = course }
            else { data.medications.append(course) }
        }
    }
    func doseRecord(_ course: MedicationCourse, slot: DoseTime, on day: Date) -> CareRecord? {
        data.records.first { $0.occurrence == course.occurrence(slot: slot, on: day) }
    }
    @discardableResult func recordDose(_ course: MedicationCourse, slot: DoseTime?, scheduledDay: Date, happenedAt: Date, skipped: Bool, note: String) -> Bool {
        guard let current = data.medications.first(where: { $0.id == course.id }), current == course,
              happenedAt <= Date().addingTimeInterval(1),
              slot.map({ course.times.contains($0) && !course.asNeeded }) ?? course.asNeeded else {
            errorMessage = "The medication plan changed. Reopen it before recording this dose."; return false
        }
        guard course.scheduled(on: scheduledDay) else { errorMessage = "This course isn’t active on the selected day."; return false }
        if let slot, doseRecord(course, slot: slot, on: scheduledDay) != nil { errorMessage = "This scheduled dose already has a record. Review it before recording another."; return false }
        guard course.asNeeded || slot != nil else { return false }
        return add(CareRecord(occurredAt: happenedAt, kind: .medication, title: "\(course.name) · \(skipped ? "skipped" : "given")", details: "\(course.doseSummary.isEmpty ? "" : "Dose: " + course.doseSummary + "\n")Instructions: \(course.instructions)\n\(note)", catIDs: [course.catID], occurrence: slot.map { course.occurrence(slot: $0, on: scheduledDay) }, skipped: skipped, issueID: course.issueID, medicationID: course.id))
    }
    @discardableResult func saveVisit(_ visit: VetVisit) -> Bool {
        update { data in
            if let i = data.visits.firstIndex(where: { $0.id == visit.id }) {
                if !data.visits[i].completed && visit.completed {
                    data.records.append(CareRecord(occurredAt: visit.date, kind: .appointment, title: visit.title, details: "\(visit.clinic)\n\(visit.outcome)", catIDs: visit.catIDs, author: data.caregiverName, visitID: visit.id))
                }
                data.visits[i] = visit
            } else { data.visits.append(visit) }
        }
    }
    @discardableResult func saveDocument(_ document: CareDocument) -> Bool {
        update { data in
            if let i = data.documents.firstIndex(where: { $0.id == document.id }) { data.documents[i] = document }
            else { data.documents.append(document) }
        }
    }
}
