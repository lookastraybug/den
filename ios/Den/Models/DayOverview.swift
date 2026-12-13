import Foundation

/// A read-only briefing derived from recorded evidence. Missing logs never imply
/// a missed meal, recovery, or that medication should be given.
struct DayOverview {
    struct Phrase {
        let text: String
        var emphasized = false
        var scrollTarget: String? = nil
    }

    struct MealSnapshot: Identifiable {
        let cat: Cat
        let date: Date?
        var issues: [HealthIssue] = []
        var pendingIssueIDs: Set<UUID> = []
        var lastCheckIn: Date? = nil
        var id: UUID { cat.id }

        func label(relativeTo today: Date) -> String {
            guard let date else { return "No meal logged" }
            let time = date.formatted(date: .omitted, time: .shortened)
            if Calendar.current.isDate(date, inSameDayAs: today) { return "Ate \(time)" }
            if let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: today),
               Calendar.current.isDate(date, inSameDayAs: yesterday) {
                return "Yesterday, \(time)"
            }
            return date.formatted(date: .abbreviated, time: .shortened)
        }
    }

    let greeting: String
    let phrases: [Phrase]
    let meals: [MealSnapshot]
    var hasMoreCare = false
    var text: String { phrases.map(\.text).joined() }
}

extension DayOverview {
    @MainActor
    init(store: CareStore, at date: Date) {
        let hour = Calendar.current.component(.hour, from: date)
        let salutation = switch hour {
        case 5..<12: "Good morning"
        case 12..<17: "Good afternoon"
        default: "Good evening"
        }
        let name = store.data.caregiverName.trimmingCharacters(in: .whitespacesAndNewlines)
        greeting = name.isEmpty || name.lowercased() == "you" ? "\(salutation)." : "\(salutation), \(name)."

        meals = store.data.cats.map { cat in
            let issues = store.issues(for: cat.id).filter { $0.state == .following }
            let checkIns = store.records.filter {
                $0.kind == .checkIn && !$0.skipped && $0.catIDs.contains(cat.id) && $0.occurredAt <= date
            }
            let pending = Set(issues.filter { issue in
                issue.followUp && !checkIns.contains {
                    $0.issueID == issue.id && Calendar.current.isDate($0.occurredAt, inSameDayAs: date)
                }
            }.map(\.id))
            return MealSnapshot(
                cat: cat, date: store.lastMeal(for: cat.id, through: date)?.occurredAt,
                issues: issues.sorted { pending.contains($0.id) && !pending.contains($1.id) },
                pendingIssueIDs: pending, lastCheckIn: checkIns.first?.occurredAt
            )
        }
        let fed = meals.filter { meal in meal.date.map { Calendar.current.isDate($0, inSameDayAs: date) } ?? false }
        let meal = Self.mealPhrases(fed, total: meals.count)
        var result: [Phrase]

        let routines = store.todayRoutines(on: date).filter { !$0.expectedKeys.isEmpty }
        var pending = routines.filter { !store.isComplete($0, on: date) }.flatMap {
            Self.pendingCare(for: $0, store: store, on: date)
        }
        let courses = store.data.medications.filter { $0.scheduled(on: date) && !$0.asNeeded }
        var skipped = routines.filter { store.isSkipped($0, on: date) }.map { "“\($0.title)”" }
        for course in courses {
            for slot in course.times {
                let dose = PendingCare(
                    title: Self.owner([course.catID], cats: store.data.cats) + course.name + " dose",
                    scheduled: slot.date(on: date), priority: 0, needsConfirmation: true, alwaysShowTime: true, scrollTarget: "medication-\(course.id)"
                )
                if let record = store.doseRecord(course, slot: slot, on: date) {
                    if record.skipped { skipped.append(dose.label(at: date)) }
                } else {
                    pending.append(dose)
                }
            }
        }
        let visits = store.data.visits.filter { !$0.cancelled && Calendar.current.isDate($0.date, inSameDayAs: date) }
        for visit in visits where !visit.completed {
            let title = visit.title == "Vet visit" ? visit.kind.rawValue.lowercased() : visit.title
            pending.append(PendingCare(
                title: Self.owner(visit.catIDs, cats: store.data.cats) + title,
                scheduled: visit.date, priority: 0, needsConfirmation: true, alwaysShowTime: true, scrollTarget: "visit-\(visit.id)"
            ))
        }
        let checkInTime = store.data.followUpReminders
            ? Calendar.current.date(bySettingHour: store.data.followUpHour, minute: store.data.followUpMinute, second: 0, of: date) ?? date
            : Calendar.current.startOfDay(for: date)
        for issue in store.pendingIssues(on: date) {
            pending.append(PendingCare(
                title: "a check-in on " + Self.owner([issue.catID], cats: store.data.cats) + issue.title,
                scheduled: checkInTime, priority: 2, scrollTarget: "issue-\(issue.id)"
            ))
        }

        let trackedIssues = store.data.healthIssues.filter { $0.state == .following && $0.followUp }
        let plannedCount = routines.count + courses.reduce(0) { $0 + $1.times.count } + visits.count + trackedIssues.count

        if !pending.isEmpty {
            // Two occurrences of the same care need their times to distinguish
            // them; never merge breakfast and dinner because both are wet food.
            let duplicates = Dictionary(grouping: pending, by: \.title)
            for index in pending.indices where (duplicates[pending[index].title]?.count ?? 0) > 1 {
                pending[index].alwaysShowTime = true
            }
            // Surface missing records first, with medications/visits ahead of
            // routine care. Future items stay in time order. Preserve tie order.
            let ordered = pending.enumerated().sorted { lhs, rhs in
                let left = lhs.element, right = rhs.element
                let leftDue = left.scheduled <= date, rightDue = right.scheduled <= date
                if leftDue != rightDue { return leftDue }
                if leftDue, left.priority != right.priority { return left.priority < right.priority }
                if left.scheduled != right.scheduled { return left.scheduled < right.scheduled }
                return lhs.offset < rhs.offset
            }.map(\.element)
            var selected: [PendingCare] = []
            var length = 0
            for item in ordered.prefix(3) {
                let labelLength = item.label(at: date).count
                if !selected.isEmpty && length + labelLength > 150 { break }
                selected.append(item)
                length += labelLength + 6
            }
            result = Self.pendingParagraph(selected, meal: meal, at: date, hasOtherCare: selected.count < pending.count)
            // Remove a lower-priority thought as a whole, never cut a sentence
            // or a medicine/custom title midway to hit a character limit.
            while selected.count > 1 && Self.wordCount(result) > 44 {
                selected.removeLast()
                result = Self.pendingParagraph(selected, meal: meal, at: date, hasOtherCare: selected.count < pending.count)
            }
            hasMoreCare = selected.count < pending.count || selected.contains { $0.hasMoreDetails }
        } else if !skipped.isEmpty {
            let named = Array(skipped.prefix(2))
            var sentences: [[Phrase]] = []
            if !meal.isEmpty { sentences.append(meal + [Phrase(text: ".")]) }
            sentences.append(Self.list(named) + [Phrase(text: named.count == 1 ? " was marked as skipped today." : " were marked as skipped today.")])
            if plannedCount > skipped.count {
                sentences.append([Phrase(text: "The rest of today’s planned care is complete.")])
            }
            result = Self.joinSentences(sentences)
            hasMoreCare = skipped.count > named.count
        } else if plannedCount > 0 {
            result = meal.isEmpty
                ? [Phrase(text: "Today’s planned care is complete.", emphasized: true)]
                : meal + [Phrase(text: ", and today’s planned care is complete.")]
        } else if meals.isEmpty {
            result = [Phrase(text: "Add a cat to start planning their care.")]
        } else {
            result = Self.joinSentences([
                meal.isEmpty ? [] : meal + [Phrase(text: ".")],
                [Phrase(text: "There’s no care scheduled today.")]
            ])
        }
        phrases = result
    }

    private static func mealPhrases(_ meals: [MealSnapshot], total: Int) -> [Phrase] {
        guard !meals.isEmpty else { return [] }
        if meals.count > 2 {
            return [Phrase(text: meals.count == total ? "All your cats" : "Some of your cats", emphasized: true), Phrase(text: " have eaten")]
        }
        let names = meals.map(\.cat.name).joined(separator: " and ")
        let verb = meals.count == 1 ? " has eaten" : meals.count == total ? " have both eaten" : " have eaten"
        return [Phrase(text: names, emphasized: true), Phrase(text: verb)]
    }

    private struct PendingCare {
        let title: String
        let scheduled: Date
        let priority: Int
        var needsConfirmation = false
        var alwaysShowTime = false
        var hasMoreDetails = false
        var scrollTarget: String? = nil

        func label(at date: Date) -> String {
            let time = scheduled.formatted(date: .omitted, time: .shortened)
            return scheduled > date || alwaysShowTime ? "\(title) at \(time)" : title
        }
    }

    /// Copy follows a fixed narrative grammar, not random synonym swapping.
    /// See Design/Daily-briefing-copy.md for the editorial rules and examples.
    private static func pendingParagraph(_ items: [PendingCare], meal: [Phrase], at date: Date, hasOtherCare: Bool) -> [Phrase] {
        let confirmations = items.filter { $0.scheduled <= date && $0.needsConfirmation }
        let planned = items.filter { $0.scheduled <= date && !$0.needsConfirmation }
        let upcoming = items.filter { $0.scheduled > date }
        var sentences: [[Phrase]] = []

        if !confirmations.isEmpty {
            sentences.append(linkedList(confirmations, at: date) + [
                Phrase(text: confirmations.count == 1 ? " hasn’t been confirmed yet." : " haven’t been confirmed yet.")
            ])
        }
        if !planned.isEmpty {
            let lastCare = items.count == 1 && !hasOtherCare && !planned[0].hasMoreDetails
            let opening = lastCare ? "All that’s left on today’s plan is " : "Today’s plan still includes "
            sentences.append([Phrase(text: opening)] + linkedList(planned, at: date) + [Phrase(text: ".")])
        }
        if !upcoming.isEmpty {
            var sentence = [Phrase(text: sentences.isEmpty ? "Coming up, you have " : "Later, you have ")]
            for (index, item) in upcoming.enumerated() {
                if index > 0 { sentence.append(Phrase(text: index == 1 ? ", followed by " : ", then ")) }
                sentence.append(Phrase(text: item.label(at: date), emphasized: true, scrollTarget: item.scrollTarget))
            }
            sentence.append(Phrase(text: "."))
            sentences.append(sentence)
        }
        // A confirmed meal is a warm opening, but urgent specifics get the
        // space on a busy day. Exact meal times remain in the cat shortcuts.
        if !meal.isEmpty && sentences.count < 3 {
            sentences.insert(meal + [Phrase(text: ".")], at: 0)
        }
        return joinSentences(sentences)
    }

    private static func joinSentences(_ sentences: [[Phrase]]) -> [Phrase] {
        sentences.filter { !$0.isEmpty }.enumerated().flatMap { index, sentence in
            (index == 0 ? [] : [Phrase(text: " ")]) + sentence
        }
    }

    private static func wordCount(_ phrases: [Phrase]) -> Int {
        phrases.map(\.text).joined().split(whereSeparator: \.isWhitespace).count
    }

    @MainActor
    private static func pendingCare(for routine: Routine, store: CareStore, on date: Date) -> [PendingCare] {
        let completed = store.completedKeys(routine, on: date)
        // Group only steps still unrecorded for exactly the same cats. This
        // avoids asking for Imli's supplement again after it was logged.
        var groups: [(catIDs: [UUID], steps: [CareStep])] = []
        for step in routine.steps {
            let cats = routine.catIDs.filter { !completed.contains("\($0)/\(step.id)") }
            if routine.catIDs.isEmpty {
                if completed.contains("household/\(step.id)") { continue }
            } else if cats.isEmpty { continue }
            if let index = groups.firstIndex(where: { $0.catIDs == cats }) {
                groups[index].steps.append(step)
            } else {
                groups.append((cats, [step]))
            }
        }
        return groups.map { group in
            var titles = group.steps.map { step in
                switch step.title {
                case "Wet food eaten": "wet food"
                case "Dry food eaten": "dry food"
                case "Treat eaten": "treats"
                case "Probiotic given": "probiotic"
                case "Immunity supplement given": "immunity supplement"
                case "Box 1 cleaned": "cleaning litter box 1"
                case "Box 2 cleaned": "cleaning litter box 2"
                default: "“\(step.title)”"
                }
            }
            if titles.contains("cleaning litter box 1"), titles.contains("cleaning litter box 2") {
                titles.removeAll { $0 == "cleaning litter box 1" || $0 == "cleaning litter box 2" }
                titles.append("litter cleaning")
            }
            if titles.contains("probiotic"), titles.contains("immunity supplement") {
                let label = titles.count > 2 ? "supplements" : "probiotic and immunity supplements"
                titles.removeAll { $0 == "probiotic" || $0 == "immunity supplement" }
                titles.append(label)
            }
            return PendingCare(
                title: owner(group.catIDs, cats: store.data.cats) + titles.prefix(2).joined(separator: " and "),
                scheduled: routine.scheduled(on: date) ?? date, priority: 1, hasMoreDetails: titles.count > 2, scrollTarget: "routine-\(routine.id)"
            )
        }
    }

    private static func owner(_ ids: [UUID], cats: [Cat]) -> String {
        if ids.isEmpty || (ids.count > 1 && Set(ids) == Set(cats.map(\.id))) { return "" }
        let names = cats.filter { ids.contains($0.id) }.map(\.name).joined(separator: " and ")
        return names.isEmpty ? "" : names + "’s "
    }

    private static func linkedList(_ items: [PendingCare], at date: Date) -> [Phrase] {
        items.enumerated().flatMap { index, item -> [Phrase] in
            let separator = index == 0 ? "" : index == items.count - 1 ? " and " : ", "
            return [Phrase(text: separator), Phrase(text: item.label(at: date), emphasized: true, scrollTarget: item.scrollTarget)]
        }
    }

    private static func list(_ labels: [String]) -> [Phrase] {
        labels.enumerated().flatMap { index, label -> [Phrase] in
            let separator = index == 0 ? "" : index == labels.count - 1 ? " and " : ", "
            return [Phrase(text: separator), Phrase(text: label, emphasized: true)]
        }
    }
}
