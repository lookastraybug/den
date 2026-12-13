import XCTest
@testable import Den

@MainActor
final class DayOverviewTests: XCTestCase {
    private var now: Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: 9, day: 18, hour: 20, minute: 15))!
    }

    private func store() -> CareStore {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        let store = CareStore(fileURL: folder.appending(path: "care.json"))
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        return store
    }

    func testCatStatusKeepsConcernsIndependentAndIgnoresFutureOrSkippedCheckIns() throws {
        let store = store()
        let cat = store.data.cats[0]
        let first = HealthIssue(catID: cat.id, title: "Appetite")
        let second = HealthIssue(catID: cat.id, title: "Stool")
        var resolved = HealthIssue(catID: cat.id, title: "Resolved concern")
        resolved.state = .resolved
        var paused = HealthIssue(catID: cat.id, title: "Watching")
        paused.followUp = false
        XCTAssertTrue(store.update { data in
            data.healthIssues = [first, second, resolved, paused]
            data.records = [
                CareRecord(occurredAt: now.addingTimeInterval(-60), kind: .checkIn, title: "Checked in", details: "", catIDs: [cat.id], issueID: first.id),
                CareRecord(occurredAt: now.addingTimeInterval(3600), kind: .checkIn, title: "Future", details: "", catIDs: [cat.id], issueID: second.id),
                CareRecord(occurredAt: now, kind: .checkIn, title: "Skipped", details: "", catIDs: [cat.id], skipped: true, issueID: second.id)
            ]
        })
        let snapshot = try XCTUnwrap(DayOverview(store: store, at: now).meals.first)
        XCTAssertEqual(snapshot.pendingIssueIDs, [second.id])
        XCTAssertEqual(snapshot.issues.first?.id, second.id)
        XCTAssertEqual(Set(snapshot.issues.map(\.id)), [first.id, second.id, paused.id])
        XCTAssertEqual(snapshot.lastCheckIn, now.addingTimeInterval(-60))
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: now)!
        XCTAssertEqual(DayOverview(store: store, at: tomorrow).meals.first?.pendingIssueIDs, [first.id, second.id])
    }

    func testCatStatusSupportsEmptyAndLargerHouseholdsWithoutInventingEvidence() {
        let store = store()
        for count in [0, 1, 3, 8] {
            XCTAssertTrue(store.update { data in
                data.cats = (0..<count).map { Cat(name: "Cat \($0)", birthday: now) }
                data.records = []
                data.healthIssues = []
            })
            let snapshots = DayOverview(store: store, at: now).meals
            XCTAssertEqual(snapshots.count, count)
            XCTAssertTrue(snapshots.allSatisfy { $0.date == nil && $0.lastCheckIn == nil && $0.issues.isEmpty })
        }
    }

    func testSummarySeparatesTodayFromYesterdayFutureAndSkippedMeals() throws {
        let store = store()
        let first = store.data.cats[0], second = store.data.cats[1]
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: now)!
        XCTAssertTrue(store.addBatch([
            CareRecord(occurredAt: yesterday, kind: .food, title: "Meal", details: "", catIDs: [second.id], mealCatIDs: [second.id]),
            CareRecord(occurredAt: now.addingTimeInterval(-60), kind: .food, title: "Meal", details: "", catIDs: [first.id], mealCatIDs: [first.id]),
            CareRecord(occurredAt: now, kind: .food, title: "Skipped", details: "", catIDs: [second.id], skipped: true, mealCatIDs: [second.id]),
            CareRecord(occurredAt: now.addingTimeInterval(3600), kind: .food, title: "Future", details: "", catIDs: [second.id], mealCatIDs: [second.id])
        ]))
        let overview = DayOverview(store: store, at: now)
        XCTAssertTrue(overview.text.hasPrefix("Kaddu has eaten."))
        let meal = try XCTUnwrap(overview.meals.first { $0.id == second.id })
        XCTAssertEqual(meal.date, yesterday)
        XCTAssertTrue(meal.label(relativeTo: now).hasPrefix("Yesterday,"))
    }

    func testSupplementOnlyPartialCompletionAndUndo() throws {
        let store = store()
        let cat = store.data.cats[0]
        let food = CareStep(title: "Wet food eaten", category: .food)
        let supplement = CareStep(title: "Probiotic given", category: .medication)
        let routine = Routine(title: "Morning", catIDs: [cat.id], steps: [food, supplement], startDate: now)
        XCTAssertTrue(store.update { $0.routines = [routine] })
        XCTAssertTrue(store.complete(routine, keys: ["\(cat.id)/\(supplement.id)"], on: now))
        var overview = DayOverview(store: store, at: now)
        XCTAssertFalse(overview.text.contains("has eaten"))
        XCTAssertFalse(overview.text.contains("have eaten"))
        XCTAssertTrue(overview.text.contains("All that’s left on today’s plan is Kaddu’s wet food"))
        XCTAssertTrue(store.complete(routine, on: now))
        overview = DayOverview(store: store, at: now)
        XCTAssertTrue(overview.text.contains("Kaddu has eaten"))
        XCTAssertTrue(overview.text.localizedCaseInsensitiveContains("today’s planned care is complete"))
        store.undoReceipt()
        overview = DayOverview(store: store, at: now)
        XCTAssertFalse(overview.text.contains("has eaten"))
        XCTAssertFalse(overview.text.contains("have eaten"))
        XCTAssertTrue(overview.text.contains("All that’s left on today’s plan is Kaddu’s wet food"))
    }

    func testIncludesScheduledDosesVisitsAndEachPendingConcern() {
        let store = store()
        let cat = store.data.cats[0]
        let course = MedicationCourse(catID: cat.id, name: "Medicine", startDate: now, times: [DoseTime(hour: 8), DoseTime(hour: 20)])
        let asNeeded = MedicationCourse(catID: cat.id, name: "As needed", startDate: now, asNeeded: true)
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: now)!
        XCTAssertTrue(store.update {
            $0.medications = [course, asNeeded]
            $0.visits = [VetVisit(catIDs: [cat.id], date: now), VetVisit(catIDs: [cat.id], date: tomorrow), VetVisit(catIDs: [cat.id], date: now, cancelled: true)]
            $0.healthIssues = [HealthIssue(catID: cat.id, title: "First"), HealthIssue(catID: cat.id, title: "Second"), HealthIssue(catID: cat.id, title: "Resolved", state: .resolved)]
        })
        XCTAssertTrue(store.add(CareRecord(occurredAt: now, kind: .medication, title: "Dose skipped", details: "", occurrence: course.occurrence(slot: course.times[0], on: now), skipped: true)))
        let overview = DayOverview(store: store, at: now)
        XCTAssertTrue(overview.text.contains("Kaddu’s Medicine dose at"))
        XCTAssertTrue(overview.text.contains("Kaddu’s vet visit at"))
        XCTAssertTrue(overview.text.contains("a check-in on Kaddu’s First"))
        XCTAssertTrue(overview.hasMoreCare)
        XCTAssertFalse(overview.text.contains("All that’s left"))
        XCTAssertFalse(overview.text.contains("As needed"))
        XCTAssertFalse(overview.text.contains("planned care is recorded"))
    }

    func testSkippedPlanDoesNotClaimCareWasDone() {
        let store = store()
        let routine = Routine(title: "Food", catIDs: [store.data.cats[0].id], steps: [CareStep(title: "Wet food eaten")], startDate: now)
        XCTAssertTrue(store.update { $0.routines = [routine] })
        XCTAssertTrue(store.add(CareRecord(occurredAt: now, kind: .food, title: "Skipped", details: "", occurrence: routine.occurrence(on: now), skipped: true)))
        let overview = DayOverview(store: store, at: now)
        XCTAssertFalse(overview.text.contains("has eaten"))
        XCTAssertFalse(overview.text.contains("have eaten"))
        XCTAssertTrue(overview.text.contains("“Food” was marked as skipped today."))
    }

    func testMidnightStartsANewDayAndPreservesLastMealDate() {
        let store = store()
        let cat = store.data.cats[0]
        let routine = Routine(title: "Food", catIDs: [cat.id], steps: [CareStep(title: "Wet food eaten")], startDate: now)
        XCTAssertTrue(store.update { $0.routines = [routine] })
        XCTAssertTrue(store.complete(routine, on: now))
        let tomorrow = Calendar.current.startOfDay(for: Calendar.current.date(byAdding: .day, value: 1, to: now)!)
        let overview = DayOverview(store: store, at: tomorrow)
        XCTAssertFalse(overview.text.contains("has eaten"))
        XCTAssertFalse(overview.text.contains("have eaten"))
        XCTAssertTrue(overview.text.contains("Coming up, you have Kaddu’s wet food at"))
        XCTAssertTrue(overview.meals[0].label(relativeTo: tomorrow).hasPrefix("Yesterday,"))
    }

    func testCheckInIsConcernSpecificAndDoesNotClaimRecovery() {
        let store = store()
        let cat = store.data.cats[0]
        let first = HealthIssue(catID: cat.id, title: "First")
        let second = HealthIssue(catID: cat.id, title: "Second")
        XCTAssertTrue(store.update { $0.healthIssues = [first, second] })
        XCTAssertTrue(store.add(CareRecord(occurredAt: now, kind: .checkIn, title: "Check-in", details: "", catIDs: [cat.id], issueID: first.id)))
        XCTAssertTrue(DayOverview(store: store, at: now).text.contains("a check-in on Kaddu’s Second"))
        XCTAssertFalse(DayOverview(store: store, at: now).text.contains("check-in on Kaddu’s First"))
        XCTAssertTrue(store.add(CareRecord(occurredAt: now, kind: .checkIn, title: "Check-in", details: "", catIDs: [cat.id], issueID: second.id)))
        XCTAssertTrue(DayOverview(store: store, at: now).text.localizedCaseInsensitiveContains("today’s planned care is complete"))
        XCTAssertEqual(store.data.healthIssues.filter { $0.state == .following }.count, 2)
    }

    func testEmptyPlanAndGreeting() {
        let store = store()
        XCTAssertEqual(DayOverview(store: store, at: now).greeting, "Good evening.")
        XCTAssertTrue(DayOverview(store: store, at: now).text.contains("There’s no care scheduled today"))
        XCTAssertTrue(store.update { $0.caregiverName = " Arya " })
        let morning = Calendar.current.date(bySettingHour: 8, minute: 0, second: 0, of: now)!
        XCTAssertEqual(DayOverview(store: store, at: morning).greeting, "Good morning, Arya.")
    }

    func testOnlyNamesTheCatsAndStepsStillUnrecorded() {
        let store = store()
        let kaddu = store.data.cats[0], imli = store.data.cats[1]
        let food = CareStep(title: "Wet food eaten", category: .food)
        let probiotic = CareStep(title: "Probiotic given", category: .medication)
        let routine = Routine(title: "Morning bowls", catIDs: [kaddu.id, imli.id], steps: [food, probiotic], startDate: now)
        XCTAssertTrue(store.update { $0.routines = [routine] })
        XCTAssertTrue(store.complete(routine, keys: ["\(kaddu.id)/\(food.id)", "\(imli.id)/\(food.id)", "\(imli.id)/\(probiotic.id)"], on: now))
        let overview = DayOverview(store: store, at: now)
        XCTAssertEqual(overview.text, "Kaddu and Imli have both eaten. All that’s left on today’s plan is Kaddu’s probiotic.")
        XCTAssertFalse(overview.hasMoreCare)
        store.undoReceipt()
        XCTAssertTrue(DayOverview(store: store, at: now).text.contains("wet food and probiotic"))
    }

    func testNamesThreeKindsOfCareInsteadOfCounts() {
        let store = store()
        let cats = store.data.cats.map(\.id)
        XCTAssertTrue(store.update {
            $0.routines = [
                Routine(title: "Morning bowls", catIDs: cats, steps: [CareStep(title: "Probiotic given"), CareStep(title: "Immunity supplement given")], startDate: now),
                Routine(title: "Litter cleaning", kind: .litter, catIDs: [], steps: [CareStep(title: "Box 1 cleaned"), CareStep(title: "Box 2 cleaned")], hour: 9, startDate: now)
            ]
            $0.healthIssues = [HealthIssue(catID: cats[0], title: "loose stool")]
        })
        let overview = DayOverview(store: store, at: now)
        XCTAssertTrue(overview.text.contains("Today’s plan still includes probiotic and immunity supplements, litter cleaning and a check-in on Kaddu’s loose stool."))
        XCTAssertFalse(overview.text.contains("routines"))
        XCTAssertFalse(overview.hasMoreCare)
    }

    func testFutureCareIsNamedWithTimeAndChangesWhenDue() {
        let store = store()
        let cat = store.data.cats[0]
        let routine = Routine(title: "Evening", catIDs: [cat.id], steps: [CareStep(title: "Wet food eaten")], hour: 22, startDate: now)
        XCTAssertTrue(store.update { $0.routines = [routine] })
        let time = routine.scheduled(on: now)!.formatted(date: .omitted, time: .shortened)
        XCTAssertTrue(DayOverview(store: store, at: now).text.contains("Coming up, you have Kaddu’s wet food at \(time)."))
        XCTAssertFalse(DayOverview(store: store, at: now).text.contains("Still to log"))
        let later = Calendar.current.date(bySettingHour: 23, minute: 0, second: 0, of: now)!
        XCTAssertTrue(DayOverview(store: store, at: later).text.contains("All that’s left on today’s plan is Kaddu’s wet food."))
    }

    func testBusyDayStaysCompactAndPrioritizesScheduledMedication() {
        let store = store()
        let cat = store.data.cats[0]
        XCTAssertTrue(store.update {
            $0.routines = (1...4).map { index in
                Routine(title: "Custom \(index)", catIDs: [cat.id], steps: [CareStep(title: "Custom task \(index)")], hour: index, startDate: now)
            }
            $0.medications = [MedicationCourse(catID: cat.id, name: "Prescribed medicine", startDate: now, times: [DoseTime(hour: 20)])]
        })
        let overview = DayOverview(store: store, at: now)
        XCTAssertTrue(overview.text.contains("Kaddu’s Prescribed medicine dose at"))
        XCTAssertTrue(overview.text.contains("Custom task 1"))
        XCTAssertTrue(overview.text.contains("Custom task 2"))
        XCTAssertFalse(overview.text.contains("Custom task 3"))
        XCTAssertTrue(overview.hasMoreCare)
    }

    func testPartialLitterCompletionNamesTheRemainingBox() {
        let store = store()
        let first = CareStep(title: "Box 1 cleaned"), second = CareStep(title: "Box 2 cleaned")
        let routine = Routine(title: "Litter cleaning", kind: .litter, catIDs: [], steps: [first, second], startDate: now)
        XCTAssertTrue(store.update { $0.routines = [routine] })
        XCTAssertTrue(store.complete(routine, keys: ["household/\(first.id)"], on: now))
        let overview = DayOverview(store: store, at: now)
        XCTAssertTrue(overview.text.contains("All that’s left on today’s plan is cleaning litter box 2."))
        XCTAssertFalse(overview.text.contains("litter box 1"))
    }

    func testCheckInTimeIsOnlyShownWhenReminderIsEnabled() {
        let store = store()
        let morning = Calendar.current.date(bySettingHour: 8, minute: 0, second: 0, of: now)!
        XCTAssertTrue(store.update {
            $0.healthIssues = [HealthIssue(catID: $0.cats[0].id, title: "loose stool")]
            $0.followUpReminders = false
        })
        XCTAssertTrue(DayOverview(store: store, at: morning).text.contains("All that’s left on today’s plan is a check-in on Kaddu’s loose stool."))
        XCTAssertTrue(store.update { $0.followUpReminders = true })
        XCTAssertTrue(DayOverview(store: store, at: morning).text.contains("Coming up, you have a check-in on Kaddu’s loose stool at"))
    }

    func testCompletedDayReadsAsOneSentenceWithMealEvidence() {
        let store = store()
        let routine = Routine(title: "Dinner", catIDs: store.data.cats.map(\.id), steps: [CareStep(title: "Wet food eaten")], startDate: now)
        XCTAssertTrue(store.update { $0.routines = [routine] })
        XCTAssertTrue(store.complete(routine, on: now))
        XCTAssertEqual(DayOverview(store: store, at: now).text, "Kaddu and Imli have both eaten, and today’s planned care is complete.")
    }

    func testMixedNowAndLaterUsesFullConnectedSentences() {
        let store = store()
        let cat = store.data.cats[0]
        let dinner = Routine(title: "Dinner", catIDs: [cat.id], steps: [CareStep(title: "Wet food eaten")], hour: 22, startDate: now)
        XCTAssertTrue(store.update {
            $0.routines = [
                Routine(title: "Litter cleaning", kind: .litter, catIDs: [], steps: [CareStep(title: "Box 1 cleaned"), CareStep(title: "Box 2 cleaned")], startDate: now),
                dinner
            ]
        })
        XCTAssertTrue(store.add(CareRecord(occurredAt: now, kind: .food, title: "Meal", details: "", catIDs: [cat.id], mealCatIDs: [cat.id])))
        let time = dinner.scheduled(on: now)!.formatted(date: .omitted, time: .shortened)
        XCTAssertEqual(DayOverview(store: store, at: now).text, "Kaddu has eaten. Today’s plan still includes litter cleaning. Later, you have Kaddu’s wet food at \(time).")
    }

    func testUpcomingSequenceDoesNotStartWithMissingRecords() {
        let store = store()
        let morning = Calendar.current.date(bySettingHour: 6, minute: 0, second: 0, of: now)!
        XCTAssertTrue(store.update {
            $0.routines = [
                Routine(title: "Food", catIDs: [$0.cats[0].id], steps: [CareStep(title: "Wet food eaten")], hour: 8, startDate: now),
                Routine(title: "Litter", kind: .litter, catIDs: [], steps: [CareStep(title: "Box 1 cleaned")], hour: 9, startDate: now)
            ]
        })
        let text = DayOverview(store: store, at: morning).text
        XCTAssertTrue(text.hasPrefix("Coming up, you have Kaddu’s wet food at"))
        XCTAssertTrue(text.contains(", followed by cleaning litter box 1 at"))
        XCTAssertFalse(text.contains("No meal"))
        XCTAssertFalse(text.contains("Up next:"))
        XCTAssertFalse(text.contains("Still to log:"))
    }

    func testSkippedAndCompletedCareAreNotConflated() {
        let store = store()
        let food = Routine(title: "Dinner", catIDs: store.data.cats.map(\.id), steps: [CareStep(title: "Wet food eaten")], startDate: now)
        let litter = Routine(title: "Litter cleaning", kind: .litter, catIDs: [], steps: [CareStep(title: "Box 1 cleaned")], startDate: now)
        XCTAssertTrue(store.update { $0.routines = [food, litter] })
        XCTAssertTrue(store.complete(food, on: now))
        XCTAssertTrue(store.add(CareRecord(occurredAt: now, kind: .litter, title: "Skipped", details: "", occurrence: litter.occurrence(on: now), skipped: true)))
        XCTAssertEqual(DayOverview(store: store, at: now).text, "Kaddu and Imli have both eaten. “Litter cleaning” was marked as skipped today. The rest of today’s planned care is complete.")
    }

    func testPastMedicationStatesMissingConfirmationWithoutDosingInstruction() {
        let store = store()
        let course = MedicationCourse(catID: store.data.cats[0].id, name: "Medicine", startDate: now, times: [DoseTime(hour: 8)])
        XCTAssertTrue(store.update { $0.medications = [course] })
        let time = course.times[0].date(on: now).formatted(date: .omitted, time: .shortened)
        XCTAssertEqual(DayOverview(store: store, at: now).text, "Kaddu’s Medicine dose at \(time) hasn’t been confirmed yet.")
    }

    func testLongCustomRoutineOmitsWholeThoughtsAndKeepsMoreCue() {
        let store = store()
        let steps = ["Brush coat", "Clean water fountain", "Trim nails", "Wash bedding"].map { CareStep(title: $0) }
        XCTAssertTrue(store.update { $0.routines = [Routine(title: "Care", catIDs: [$0.cats[0].id], steps: steps, startDate: now)] })
        let overview = DayOverview(store: store, at: now)
        XCTAssertEqual(overview.text, "Today’s plan still includes Kaddu’s “Brush coat” and “Clean water fountain”.")
        XCTAssertTrue(overview.hasMoreCare)
    }

    func testRepeatedFoodOccurrencesKeepTheirScheduledTimes() {
        let store = store()
        let cat = store.data.cats[0]
        let breakfast = Routine(title: "Breakfast", catIDs: [cat.id], steps: [CareStep(title: "Wet food eaten")], hour: 8, startDate: now)
        let dinner = Routine(title: "Dinner", catIDs: [cat.id], steps: [CareStep(title: "Wet food eaten")], hour: 19, startDate: now)
        XCTAssertTrue(store.update { $0.routines = [breakfast, dinner] })
        let text = DayOverview(store: store, at: now).text
        for routine in [breakfast, dinner] {
            let time = routine.scheduled(on: now)!.formatted(date: .omitted, time: .shortened)
            XCTAssertTrue(text.contains("Kaddu’s wet food at \(time)"))
        }
    }

    func testEmptyHouseholdHasUsefulSetupCopy() {
        let store = store()
        XCTAssertTrue(store.update { $0.cats = [] })
        XCTAssertEqual(DayOverview(store: store, at: now).text, "Add a cat to start planning their care.")
    }
}
