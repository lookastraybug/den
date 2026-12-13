import XCTest
@testable import Den

@MainActor
final class CareStoreTests: XCTestCase {
    private func store() -> (CareStore, URL) {
        let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString).appending(path: "care.json")
        let store = CareStore(fileURL: file)
        _ = store.finishOnboarding(cats: store.data.cats, unit: .kg)
        return (store, file)
    }
    func testRoutineCompletionIsIdempotentAndSurvivesReload() throws {
        let (store, url) = store()
        let routine = try XCTUnwrap(store.data.routines.first)
        XCTAssertTrue(store.complete(routine))
        XCTAssertFalse(store.complete(routine))
        XCTAssertEqual(store.records.count, 1)
        let reloaded = CareStore(fileURL: url)
        XCTAssertTrue(reloaded.isComplete(routine))
        XCTAssertEqual(reloaded.records.count, 1)
    }
    func testAvatarSurvivesReloadAndCanReturnToPreset() throws {
        let (store, url) = store()
        let photo = Data([0xFF, 0xD8, 0xFF, 0xD9])
        XCTAssertTrue(store.update { data in
            data.cats[0].avatarPreset = 4
            data.cats[0].avatarPhoto = photo
            data.cats[0].avatarShape = .catFace
        })
        let reloaded = CareStore(fileURL: url)
        XCTAssertEqual(reloaded.data.cats[0].avatarPhoto, photo)
        XCTAssertEqual(reloaded.data.cats[0].avatarPreset, 4)
        XCTAssertEqual(reloaded.data.cats[0].avatarShape, .catFace)
        XCTAssertTrue(reloaded.update { $0.cats[0].avatarPhoto = nil })
        let preset = CareStore(fileURL: url)
        XCTAssertNil(preset.data.cats[0].avatarPhoto)
        XCTAssertEqual(preset.data.cats[0].avatarPreset, 4)
        XCTAssertEqual(preset.data.cats[0].avatarShape, .catFace)
    }
    func testLegacyCatDecodesWithoutAvatarFields() throws {
        let cat = Cat(name: "Original", birthday: .now, colorIndex: 1)
        let encoded = try JSONEncoder().encode(cat)
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        object.removeValue(forKey: "avatarPreset")
        object.removeValue(forKey: "avatarPhoto")
        object.removeValue(forKey: "avatarShape")
        let decoded = try JSONDecoder().decode(Cat.self, from: JSONSerialization.data(withJSONObject: object))
        XCTAssertEqual(decoded.id, cat.id)
        XCTAssertEqual(decoded.colorIndex, 1)
        XCTAssertNil(decoded.avatarPreset)
        XCTAssertNil(decoded.avatarPhoto)
        XCTAssertNil(decoded.avatarShape)
    }
    func testPartialCompletionAndUndoPreserveOtherSteps() throws {
        let (store, _) = store()
        let routine = try XCTUnwrap(store.data.routines.first)
        let first = try XCTUnwrap(routine.expectedKeys.first)
        XCTAssertTrue(store.complete(routine, keys: [first]))
        XCTAssertFalse(store.isComplete(routine))
        XCTAssertTrue(store.complete(routine))
        let lastID = try XCTUnwrap(store.receiptID)
        XCTAssertTrue(store.isComplete(routine))
        store.undo(lastID)
        XCTAssertEqual(store.completedKeys(routine), [first])
        XCTAssertFalse(store.isComplete(routine))
    }
    func testUnmarkingOneCompletedItemPreservesOtherCareAndSurvivesReload() throws {
        let (store, url) = store()
        let routine = try XCTUnwrap(store.data.routines.first)
        let removed = try XCTUnwrap(routine.expectedKeys.first)
        XCTAssertTrue(store.complete(routine))

        XCTAssertTrue(store.uncomplete(routine, keys: [removed]))
        XCTAssertFalse(store.isComplete(routine))
        XCTAssertFalse(store.completedKeys(routine).contains(removed))
        XCTAssertEqual(store.completedKeys(routine), routine.expectedKeys.subtracting([removed]))

        let reloaded = CareStore(fileURL: url)
        XCTAssertEqual(reloaded.completedKeys(routine), routine.expectedKeys.subtracting([removed]))
    }
    func testCompletionEditCanSwapCatsAndClearEverything() throws {
        let (store, url) = store()
        let routine = try XCTUnwrap(store.data.routines.first)
        let step = try XCTUnwrap(routine.steps.first { $0.effectiveCategory == .food })
        let first = "\(routine.catIDs[0])/\(step.id)"
        let second = "\(routine.catIDs[1])/\(step.id)"
        XCTAssertTrue(store.complete(routine, keys: [first]))
        XCTAssertTrue(store.updateCompletion(routine, selected: [second], initial: [first], on: .now))
        XCTAssertNil(store.lastMeal(for: routine.catIDs[0]))
        XCTAssertNotNil(store.lastMeal(for: routine.catIDs[1]))
        XCTAssertEqual(CareStore(fileURL: url).completedKeys(routine), [second])
        XCTAssertTrue(store.updateCompletion(routine, selected: [], initial: [second], on: .now))
        XCTAssertTrue(store.completedKeys(routine).isEmpty)
        XCTAssertTrue(store.records.isEmpty)
    }
    func testCompletionEditPreservesUnchangedTimestampsAndRejectsStaleDraft() throws {
        let (store, _) = store()
        let routine = try XCTUnwrap(store.data.routines.first)
        let keys = Array(routine.expectedKeys)
        let earlier = Date.now.addingTimeInterval(-3600)
        XCTAssertTrue(store.complete(routine, keys: [keys[0]], occurredAt: earlier))
        XCTAssertTrue(store.updateCompletion(routine, selected: [keys[0], keys[1]], initial: [keys[0]], on: .now))
        XCTAssertEqual(store.records.first { $0.completionKeys.contains(keys[0]) }?.occurredAt, earlier)
        XCTAssertFalse(store.updateCompletion(routine, selected: [], initial: [keys[0]], on: .now))
        XCTAssertEqual(store.completedKeys(routine), [keys[0], keys[1]])
    }
    func testReopeningSkippedRoutinePreservesPartialCompletion() throws {
        let (store, _) = store()
        let routine = try XCTUnwrap(store.data.routines.first)
        let key = try XCTUnwrap(routine.expectedKeys.first)
        XCTAssertTrue(store.complete(routine, keys: [key]))
        XCTAssertTrue(store.add(CareRecord(kind: routine.kind, title: "Skipped", details: "", occurrence: routine.occurrence(on: .now), skipped: true)))
        XCTAssertTrue(store.updateCompletion(routine, selected: [key], initial: [key], on: .now, reopenSkipped: true))
        XCTAssertFalse(store.isSkipped(routine))
        XCTAssertEqual(store.completedKeys(routine), [key])
    }
    func testTomorrowIsANewOccurrence() throws {
        let (store, _) = store()
        let routine = try XCTUnwrap(store.data.routines.first)
        XCTAssertTrue(store.complete(routine))
        let tomorrow = try XCTUnwrap(Calendar.current.date(byAdding: .day, value: 1, to: .now))
        XCTAssertFalse(store.isComplete(routine, on: tomorrow))
    }
    func testLateNotificationRecordsActualTimeWithoutChangingOccurrence() throws {
        let (store, _) = store()
        let routine = try XCTUnwrap(store.data.routines.first)
        let yesterday = try XCTUnwrap(Calendar.current.date(byAdding: .day, value: -1, to: .now))
        let now = Date.now
        XCTAssertTrue(store.complete(routine, on: yesterday, occurredAt: now))
        XCTAssertEqual(store.records.first?.occurredAt, now)
        XCTAssertTrue(store.isComplete(routine, on: yesterday))
        XCTAssertFalse(store.isComplete(routine, on: now))
    }
    func testUnknownCatObservationDoesNotAffectRoutine() throws {
        let (store, _) = store()
        let routine = try XCTUnwrap(store.data.routines.first)
        XCTAssertTrue(store.add(CareRecord(kind: .observation, title: "Loose stool", details: "Cat unknown")))
        XCTAssertTrue(store.records[0].catIDs.isEmpty)
        XCTAssertFalse(store.isComplete(routine))
    }
    func testInvalidStorageIsNotOverwritten() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appending(path: "care.json")
        let original = Data("corrupted but recoverable".utf8)
        try original.write(to: url)
        let store = CareStore(fileURL: url)
        XCTAssertNotNil(store.errorMessage)
        XCTAssertFalse(store.add(CareRecord(kind: .food, title: "Food", details: "")))
        XCTAssertEqual(try Data(contentsOf: url), original)
    }
    func testWeightUnitRoundTrip() {
        XCTAssertEqual(WeightUnit.lb.kilograms(WeightUnit.lb.display(2.02)), 2.02, accuracy: 0.000001)
    }
    func testMissingCheckInDoesNotMeanRecovery() throws {
        let (store, _) = store()
        _ = store.update { $0.cats[0].issue = "Loose stool" }
        let cat = try XCTUnwrap(store.pendingCheckIn())
        XCTAssertTrue(store.saveCheckIn(cat: cat, answers: ["Stool": "Didn’t observe"], note: "", attachments: []))
        XCTAssertNil(store.pendingCheckIn())
        XCTAssertEqual(store.data.cats[0].issue, "Loose stool")
        let tomorrow = try XCTUnwrap(Calendar.current.date(byAdding: .day, value: 1, to: .now))
        XCTAssertEqual(store.pendingCheckIn(on: tomorrow)?.id, cat.id)
    }
    func testMealLogCompletesEatingButNeverSupplements() throws {
        let (store, _) = store()
        let routine = try XCTUnwrap(store.data.routines.first)
        let cat = store.data.cats[0]
        XCTAssertTrue(store.logMeal(catIDs: [cat.id], meal: "Wet food", date: .now, note: "", attachments: [], routine: routine))
        XCTAssertEqual(store.completedKeys(routine).count, 1)
        XCTAssertFalse(store.isComplete(routine))
        XCTAssertNotNil(store.lastMeal(for: cat.id))
        XCTAssertNil(store.lastMeal(for: store.data.cats[1].id))
        XCTAssertFalse(store.logMeal(catIDs: [cat.id], meal: "Wet food", date: .now, note: "", attachments: [], routine: routine))
        XCTAssertEqual(store.records.count, 1)
    }
    func testSupplementOnlyCompletionDoesNotClaimEating() throws {
        let (store, _) = store()
        let routine = try XCTUnwrap(store.data.routines.first)
        let cat = store.data.cats[0]
        let step = try XCTUnwrap(routine.steps.first { $0.effectiveCategory == .medication })
        XCTAssertTrue(store.complete(routine, keys: ["\(cat.id)/\(step.id)"]))
        XCTAssertNil(store.lastMeal(for: cat.id))
        XCTAssertEqual(store.records.first?.catIDs, [cat.id])
    }
    func testUndoBatchRemovesEntireSaveAndKeepsPriorCare() throws {
        let (store, _) = store()
        let original = CareRecord(kind: .observation, title: "Original", details: "")
        XCTAssertTrue(store.add(original))
        XCTAssertTrue(store.addBatch(store.data.cats.map { CareRecord(kind: .weight, title: $0.name, details: "", catIDs: [$0.id], weightKg: 2) }))
        XCTAssertEqual(store.receiptRecords.count, 2)
        store.undoReceipt()
        XCTAssertEqual(store.records.map(\.id), [original.id])
        XCTAssertTrue(store.receiptRecords.isEmpty)
    }
    func testMealUndoReopensOnlyItsEatingSteps() throws {
        let (store, _) = store()
        let routine = try XCTUnwrap(store.data.routines.first)
        let cat = store.data.cats[0]
        let step = try XCTUnwrap(routine.steps.first { $0.effectiveCategory == .medication })
        let key = "\(cat.id)/\(step.id)"
        XCTAssertTrue(store.complete(routine, keys: [key]))
        XCTAssertTrue(store.logMeal(catIDs: [cat.id], meal: "Wet food", date: .now, note: "", attachments: [], routine: routine))
        store.undoReceipt()
        XCTAssertEqual(store.completedKeys(routine), [key])
        XCTAssertNil(store.lastMeal(for: cat.id))
    }
    func testOnceAndWeeklyScheduling() throws {
        let (store, _) = store()
        var routine = try XCTUnwrap(store.data.routines.first)
        routine.repeatRule = .once
        let tomorrow = try XCTUnwrap(Calendar.current.date(byAdding: .day, value: 1, to: .now))
        XCTAssertNotNil(routine.scheduled(on: .now))
        XCTAssertNil(routine.scheduled(on: tomorrow))
        routine.repeatRule = .weekly
        let nextWeek = try XCTUnwrap(Calendar.current.date(byAdding: .day, value: 7, to: .now))
        XCTAssertNotNil(routine.scheduled(on: nextWeek))
        XCTAssertNil(routine.scheduled(on: tomorrow))
    }
    func testScheduledDoseCannotBeRecordedTwiceAndUndoReopensIt() throws {
        let (store, url) = store()
        let cat = try XCTUnwrap(store.data.cats.first)
        let course = MedicationCourse(catID: cat.id, name: "Prescribed medication", instructions: "Vet instructions")
        XCTAssertTrue(store.saveMedication(course))
        let slot = try XCTUnwrap(course.times.first)
        XCTAssertTrue(store.recordDose(course, slot: slot, scheduledDay: .now, happenedAt: .now, skipped: true, note: "Not given"))
        XCTAssertFalse(store.recordDose(course, slot: slot, scheduledDay: .now, happenedAt: .now, skipped: false, note: ""))
        XCTAssertEqual(CareStore(fileURL: url).doseRecord(course, slot: slot, on: .now)?.skipped, true)
        store.undoReceipt()
        XCTAssertNil(store.doseRecord(course, slot: slot, on: .now))
        XCTAssertTrue(store.recordDose(course, slot: slot, scheduledDay: .now, happenedAt: .now, skipped: false, note: ""))
    }
    func testClosingConcernPreservesTimelineAndOtherFollowUps() throws {
        let (store, url) = store()
        let cat = try XCTUnwrap(store.data.cats.first)
        var first = HealthIssue(catID: cat.id, title: "Stool changes")
        let second = HealthIssue(catID: cat.id, title: "Appetite")
        XCTAssertTrue(store.saveIssue(first)); XCTAssertTrue(store.saveIssue(second))
        XCTAssertTrue(store.add(CareRecord(kind: .checkIn, title: "Check-in", details: "", catIDs: [cat.id], issueID: first.id)))
        XCTAssertFalse(store.pendingIssues().contains { $0.id == first.id })
        XCTAssertTrue(store.pendingIssues().contains { $0.id == second.id })
        first.state = .stopped
        XCTAssertTrue(store.saveIssue(first))
        let reloaded = CareStore(fileURL: url)
        XCTAssertEqual(reloaded.issueRecords(first).count, 3)
        XCTAssertEqual(reloaded.data.healthIssues.first { $0.id == first.id }?.state, .stopped)
        XCTAssertEqual(reloaded.data.cats.first?.issue, second.title)
    }
    func testLegacyHouseholdMigratesConcernWithoutInventingCertainty() throws {
        let (store, _) = store()
        var household = store.data
        household.cats[0].issue = "Loose stool"
        household.cats[0].issueTiming = .unknown
        let encoded = try JSONEncoder().encode(household)
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        for key in ["healthIssues", "medications", "visits", "documents", "caregiverName", "followUpHour", "followUpMinute", "followUpReminders"] { object.removeValue(forKey: key) }
        let migrated = try JSONDecoder().decode(Household.self, from: JSONSerialization.data(withJSONObject: object))
        XCTAssertEqual(migrated.healthIssues.first?.title, "Loose stool")
        XCTAssertEqual(migrated.healthIssues.first?.timing, .unknown)
        XCTAssertTrue(migrated.medications.isEmpty)
        XCTAssertEqual(migrated.records.count, household.records.count)
    }
}
