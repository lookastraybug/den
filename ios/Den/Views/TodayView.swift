import SwiftUI

private enum SummaryDragHapticPhase: Equatable {
    case idle
    case engaged
    case committed
}

private struct SummaryDragHapticFeedback: ViewModifier {
    let phase: SummaryDragHapticPhase

    func body(content: Content) -> some View {
        content
            .sensoryFeedback(trigger: phase) {
                switch phase {
                case .idle: nil
                case .engaged: .impact(weight: .light, intensity: 0.65)
                case .committed: .impact(weight: .medium, intensity: 0.9)
                }
            }
    }
}

private struct CareSelectionHapticFeedback: ViewModifier {
    let trigger: Int

    func body(content: Content) -> some View {
        content.sensoryFeedback(.selection, trigger: trigger)
    }
}

struct TodayView: View {
    @Environment(CareStore.self) private var store
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var sheet: CareSheet?
    @State private var expandedUpcomingID: UUID?
    @State private var upcomingSelections: [UUID: Set<String>] = [:]
    @State private var upcomingCardWidth: CGFloat = 0
    @State private var summaryExpanded = false
    @State private var summaryPull: CGFloat = 0
    @State private var summaryClosingDrag: CGFloat = 0
    @State private var pageScrollOffset: CGFloat = 0
    @State private var summaryDragStartedAtTop: Bool?
    @State private var summaryDragHapticPhase = SummaryDragHapticPhase.idle
    @State private var careSelectionFeedbackTrigger = 0

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            GeometryReader { viewport in
                let topInset = viewport.safeAreaInsets.top
                let bottomInset = viewport.safeAreaInsets.bottom
                let fullHeight = viewport.size.height + topInset + bottomInset
                // Keep the moving page concentric with the inset status card,
                // while never exceeding the hardware's own corner curve.
                let alignedPageRadius = DenRadius.lg + DenSpacing.lg
                let screenCorners = viewport.concentricCornerRadii(in: CGRect(
                    x: 0, y: -topInset, width: viewport.size.width, height: fullHeight
                ))
                let pageTopLeadingRadius = min(
                    screenCorners?.topLeading ?? alignedPageRadius,
                    alignedPageRadius
                )
                let pageTopTrailingRadius = min(
                    screenCorners?.topTrailing ?? alignedPageRadius,
                    alignedPageRadius
                )
                let revealHeight = fullHeight * 0.60
                let pageOffset = summaryExpanded
                    ? max(0, revealHeight - summaryClosingDrag)
                    : min(summaryPull, revealHeight)
                ScrollViewReader { proxy in
                    ZStack(alignment: .top) {
                        DenTheme.briefingBackground.ignoresSafeArea()

                        ScrollView {
                            DayBriefingView(
                                overview: DayOverview(store: store, at: context.date),
                                date: context.date,
                                close: { setSummaryExpanded(false) },
                                scrollToCare: { target in
                                    setSummaryExpanded(false)
                                    if target.hasPrefix("issue-"),
                                       let id = UUID(uuidString: String(target.dropFirst("issue-".count))) {
                                        sheet = .issue(id)
                                    } else {
                                        withAnimation(reduceMotion ? nil : DenMotion.standard) {
                                            proxy.scrollTo(target, anchor: .top)
                                        }
                                    }
                                }
                            )
                        }
                        .padding(.top, topInset)
                        .frame(height: max(0, revealHeight - DenRhythm.related))
                        .opacity(reduceMotion ? (pageOffset > 0 ? 1 : 0) : min(pageOffset / max(revealHeight * 0.4, 1), 1))
                        .allowsHitTesting(summaryExpanded)
                        .accessibilityHidden(!summaryExpanded)

                        ScrollView {
                            VStack(alignment: .leading, spacing: DenRhythm.section) {
                                catStatus(at: context.date)
                                let routines = store.todayRoutines(on: context.date)
                                if routines.isEmpty { emptyCarePlan }
                                else { todayCare(routines, now: context.date) }
                                quickActions
                                medicalCare
                                Label("Saved on this iPhone · sharing isn’t connected yet", systemImage: "iphone")
                                    .font(.caption).foregroundStyle(.secondary).padding(.top, DenRhythm.detail)
                            }
                            .padding(.horizontal, DenSpacing.lg)
                            .padding(.top, DenRhythm.section + max(0, topInset - pageOffset))
                            .padding(.bottom, DenRhythm.section + bottomInset)
                            // Move the page as a single surface, cancelling the
                            // native rubber-band displacement inside that surface.
                            .offset(y: summaryExpanded ? 0 : min(pageScrollOffset, 0))
                            .allowsHitTesting(!summaryExpanded)
                            .accessibilityHidden(summaryExpanded)
                        }
                        .frame(height: fullHeight)
                        .scrollBounceBehavior(.always)
                        .scrollDisabled(summaryExpanded)
                        .onScrollGeometryChange(for: CGFloat.self) { geometry in
                            geometry.contentOffset.y + geometry.contentInsets.top
                        } action: { _, offset in
                            pageScrollOffset = offset
                        }
                        .background(DenTheme.background)
                        .clipShape(UnevenRoundedRectangle(
                            topLeadingRadius: pageTopLeadingRadius,
                            topTrailingRadius: pageTopTrailingRadius
                        ))
                        .contentShape(Rectangle())
                        .offset(y: pageOffset)
                        .simultaneousGesture(
                            DragGesture(minimumDistance: 12, coordinateSpace: .global)
                                .onChanged { value in
                                    if summaryDragStartedAtTop == nil {
                                        summaryDragStartedAtTop = pageScrollOffset <= 1
                                    }
                                    guard abs(value.translation.height) > abs(value.translation.width) else { return }
                                    if summaryExpanded {
                                        summaryClosingDrag = max(0, -value.translation.height)
                                        updateSummaryDragHaptics(
                                            distance: summaryClosingDrag,
                                            commitment: 64
                                        )
                                    } else if summaryDragStartedAtTop == true {
                                        summaryPull = max(0, value.translation.height)
                                        updateSummaryDragHaptics(
                                            distance: summaryPull,
                                            commitment: min(120, revealHeight * 0.3)
                                        )
                                    }
                                }
                                .onEnded { value in
                                    defer { summaryDragStartedAtTop = nil }
                                    if summaryExpanded {
                                        let closes = summaryClosingDrag > 64 || value.predictedEndTranslation.height < -120
                                        setSummaryExpanded(!closes)
                                    } else {
                                        setSummaryExpanded(summaryPull >= min(120, revealHeight * 0.3))
                                    }
                                }
                        )
                    }
                    .frame(width: viewport.size.width, height: fullHeight, alignment: .top)
                    .clipped()
                }
                .offset(y: -topInset)
            }
        }
        .background(DenTheme.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .toolbarColorScheme(summaryExpanded ? .dark : nil, for: .navigationBar)
        .onChange(of: store.data.records) { _, _ in upcomingSelections = [:] }
        .onDisappear { setSummaryExpanded(false) }
        .modifier(SummaryDragHapticFeedback(phase: summaryDragHapticPhase))
        .modifier(CareSelectionHapticFeedback(trigger: careSelectionFeedbackTrigger))
    }

    private func setSummaryExpanded(_ expanded: Bool) {
        withAnimation(reduceMotion ? nil : DenMotion.standard) {
            summaryExpanded = expanded
            summaryPull = 0
            summaryClosingDrag = 0
            summaryDragHapticPhase = .idle
        }
    }

    private func catStatus(at date: Date) -> some View {
        DayOverviewCard(
            overview: DayOverview(store: store, at: date),
            date: date,
            openCat: { sheet = .cat($0) },
            checkIn: { sheet = .contextCheckIn($0, $1) },
            openIssue: { sheet = .issue($0) },
            addCat: { sheet = .addCat }
        )
        .accessibilityAction(named: "Show daily summary") { setSummaryExpanded(true) }
        .id("day-overview")
    }

    private func updateSummaryDragHaptics(distance: CGFloat, commitment: CGFloat) {
        guard summaryDragHapticPhase != .committed else { return }
        if distance >= commitment {
            summaryDragHapticPhase = .committed
        } else if distance >= 18, summaryDragHapticPhase == .idle {
            summaryDragHapticPhase = .engaged
        }
    }

    private var quickActions: some View {
        VStack(alignment: .leading, spacing: DenRhythm.related) {
            Text("Log a care update").font(.denSection)
            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: DenSpacing.xs), count: 2),
                spacing: DenRhythm.related
            ) {
                quick(.food, label: "Meal", color: DenTheme.peach)
                quick(.litter, label: "Litter", color: DenTheme.care)
                quick(.weight, label: "Weight", color: DenTheme.lavender)
                quick(.observation, label: "Health concern", icon: .healthConcern, color: DenTheme.accentSoft)
            }
        }
    }
    private func quick(_ kind: CareKind, label: String, icon: DenIcon? = nil, color: Color) -> some View {
        DenActionTile(title: label, icon: icon ?? kind.denIcon, color: color, foreground: kind.denColors.ink) { sheet = .quick(kind) }
            .accessibilityIdentifier("quick-\(kind.rawValue)")
    }

    private func todayCare(_ routines: [Routine], now: Date) -> some View {
        let pending = routines.filter { !store.isComplete($0, on: now) }
        let completed = routines.filter { store.isComplete($0, on: now) }
        let remainingPending = Array(pending.dropFirst())

        return VStack(alignment: .leading, spacing: DenRhythm.related) {
            HStack {
                SectionHeading(title: "Today’s care")
                Spacer()
                Button("Edit plan") { sheet = .plan }
                    .font(.denBody)
                    .frame(minHeight: 44)
            }

            if let next = pending.first {
                upcomingCard(next, now: now)
                    .id("routine-\(next.id)")
            }

            if !remainingPending.isEmpty {
                remainingCareRows(remainingPending, now: now)
                    .padding(.top, DenSpacing.xs)
            }

            if !completed.isEmpty {
                completedCareRows(completed, now: now)
                    .padding(.top, pending.isEmpty ? 0 : DenSpacing.xs)
            }
        }
        .onChange(of: pending.first?.id) {
            expandedUpcomingID = nil
        }
    }

    private func remainingCareRows(_ routines: [Routine], now: Date) -> some View {
        VStack(spacing: DenSpacing.xs) {
            ForEach(routines) { routine in
                Button {
                    sheet = .completion(routine)
                } label: {
                    HStack(spacing: DenSpacing.sm) {
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: DenSpacing.sm) {
                                Text(routine.taskHeading)
                                    .font(.denBodyStrong)
                                    .foregroundStyle(.primary)
                                    .fixedSize(horizontal: true, vertical: false)
                                Spacer(minLength: DenSpacing.sm)
                                Text(routine.scheduled(on: now) ?? now, style: .time)
                                    .font(.denBody)
                                    .foregroundStyle(.secondary)
                                    .monospacedDigit()
                                    .fixedSize()
                            }
                            VStack(alignment: .leading, spacing: DenRhythm.detail) {
                                Text(routine.taskHeading)
                                    .font(.denBodyStrong)
                                    .foregroundStyle(.primary)
                                Text(routine.scheduled(on: now) ?? now, style: .time)
                                    .font(.denBody)
                                    .foregroundStyle(.secondary)
                                    .monospacedDigit()
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        DenGlyph(icon: .forward, style: .navigation, color: .secondary)
                    }
                    .frame(minHeight: 44)
                    .padding(.horizontal, DenSpacing.lg)
                    .padding(.vertical, DenSpacing.xs)
                    .denCard(DenTheme.surface, radius: DenRadius.lg)
                    .contentShape(RoundedRectangle(cornerRadius: DenRadius.lg))
                }
                .buttonStyle(.plain)
                .id("routine-\(routine.id)")
                .accessibilityIdentifier("upcoming-row-\(routine.id.uuidString)")
                .accessibilityHint("Opens care details")
            }
        }
    }

    private func completedCareRows(_ routines: [Routine], now: Date) -> some View {
        VStack(spacing: DenSpacing.xs) {
            ForEach(routines) { routine in
                let skipped = store.isSkipped(routine, on: now)
                Button {
                    sheet = .completion(routine)
                } label: {
                    HStack(spacing: DenSpacing.sm) {
                        DenGlyph(
                            icon: skipped ? .incomplete : .complete,
                            style: .utility,
                            color: skipped ? .secondary : DenTheme.accent
                        )
                        Text(routine.taskHeading)
                            .font(.denBodyStrong)
                            .foregroundStyle(.primary)
                        Spacer(minLength: DenSpacing.sm)
                        DenStatusBadge(
                            title: skipped ? "Skipped" : "Done",
                            color: skipped ? DenTheme.surface : DenTheme.accentSoft,
                            foreground: skipped ? .secondary : DenTheme.accent
                        )
                        DenGlyph(icon: .forward, style: .navigation, color: .secondary)
                    }
                    .frame(minHeight: 44)
                    .padding(.horizontal, DenSpacing.lg)
                    .padding(.vertical, DenSpacing.xs)
                    .denCard(DenTheme.surface, radius: DenRadius.lg)
                    .contentShape(RoundedRectangle(cornerRadius: DenRadius.lg))
                }
                .buttonStyle(.plain)
                .opacity(skipped ? 1 : 0.82)
                .id("routine-\(routine.id)")
                .accessibilityIdentifier("completed-care-row-\(routine.id.uuidString)")
                .accessibilityHint("Opens recorded care details")
                .contextMenu {
                    Button("Edit completion") { sheet = .completion(routine) }
                }
            }
        }
    }

    private func upcomingCard(_ routine: Routine, now: Date) -> some View {
        upcomingCardContent(routine, now: now)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { upcomingCardWidth = $0 }
            .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: DenRadius.lg))
            .contextMenu {
                Button("Edit routine") { sheet = .routine(routine) }
            } preview: {
                upcomingCardContent(routine, now: now)
                    .frame(width: upcomingCardWidth > 0 ? upcomingCardWidth : nil)
                    .allowsHitTesting(false)
            }
            .accessibilityAction(named: "Edit routine") { sheet = .routine(routine) }
    }

    private func upcomingCardContent(_ routine: Routine, now: Date) -> some View {
        let scheduled = routine.scheduled(on: now) ?? now
        let nearOrDue = scheduled.timeIntervalSince(now) <= 60 * 60
        let tasks = taskPreviews(for: routine, on: now)
        let isExpanded = expandedUpcomingID == routine.id
        let defaultKeys = remainingKeys(for: routine, on: now)
        let selectedKeys = upcomingSelections[routine.id] ?? defaultKeys

        return DenTray {
            VStack(alignment: .leading, spacing: DenRhythm.group) {
                HStack(alignment: .top, spacing: DenSpacing.xs) {
                    CareSymbol(kind: routine.kind, size: 56)
                    VStack(alignment: .leading, spacing: DenRhythm.detail) {
                        Text(routine.taskHeading)
                            .font(.denTitle)
                            .foregroundStyle(.primary)
                        HStack(spacing: DenSpacing.xs) {
                            RoutineCatPortraits(cats: store.data.cats.filter { routine.catIDs.contains($0.id) })
                            Text(dayLabel(for: scheduled, relativeTo: now))
                            Text(scheduled, style: .time)
                                .monospacedDigit()
                        }
                        .font(.denCaption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }

                VStack(spacing: 0) {
                    DenDisclosureButton(
                        title: isExpanded ? "Hide items" : "Review \(tasks.count) \(tasks.count == 1 ? "item" : "items")",
                        isExpanded: Binding(
                            get: { expandedUpcomingID == routine.id },
                            set: { isExpanded in
                                if isExpanded, upcomingSelections[routine.id] == nil {
                                    upcomingSelections[routine.id] = defaultKeys
                                }
                                expandedUpcomingID = isExpanded ? routine.id : nil
                            }
                        )
                    )

                    if isExpanded {
                        routineItemChoices(routine, tasks: tasks, on: now)
                        .padding(.bottom, DenRhythm.related)
                        .transition(
                            .asymmetric(
                                insertion: .opacity.combined(with: .scale(scale: 0.98, anchor: .top)),
                                removal: .opacity
                            )
                        )
                    }
                }
                .clipped()

                if !store.completedKeys(routine, on: now).isEmpty {
                    DenButton(title: "\(store.completedKeys(routine, on: now).count) done · Edit completion", hierarchy: .quiet, size: .compact) {
                        sheet = .completion(routine)
                    }
                }

                HStack(spacing: DenSpacing.xs) {
                    DenButton(title: "Mark as done", size: .compact, expands: true, disabled: selectedKeys.isEmpty) {
                        let currentSelection = upcomingSelections[routine.id] ?? remainingKeys(for: routine, on: now)
                        if store.complete(routine, keys: currentSelection, on: now) {
                            upcomingSelections[routine.id] = nil
                            expandedUpcomingID = nil
                        }
                    }
                    .accessibilityIdentifier("upcoming-\(routine.id.uuidString)")
                    .overlay(alignment: .topTrailing) {
                        if nearOrDue {
                            CareDueBadge()
                                .offset(x: DenSpacing.xxs, y: -DenSpacing.xxs)
                                .transition(.scale.combined(with: .opacity))
                        }
                    }

                    DenIconButton(title: "Skip today", icon: .skip, hierarchy: .secondary, size: .compact) {
                        guard !store.isComplete(routine, on: now) else { return }
                        if store.add(CareRecord(occurredAt: now, kind: routine.kind, title: "Skipped: \(routine.title)", details: "Skipped this occurrence", catIDs: routine.catIDs, occurrence: routine.occurrence(on: now), skipped: true)) {
                            upcomingSelections[routine.id] = nil
                            expandedUpcomingID = nil
                        }
                    }
                    .accessibilityIdentifier("skip-routine-\(routine.id)")
                    .accessibilityHint("Skips only today. You can undo or reopen it.")
                }
            }
        }
        .frame(minHeight: 224, alignment: .top)
    }

    @ViewBuilder
    private func routineItemChoices(_ routine: Routine, tasks: [RoutineTaskPreview], on date: Date) -> some View {
        VStack(alignment: .leading, spacing: DenRhythm.group) {
            ForEach(tasks) { task in
                if routine.catIDs.isEmpty {
                    let key = "household/\(task.id)"
                    SelectionRow(
                        title: task.title,
                        selected: isUpcomingKeySelected(key, for: routine, on: date)
                    ) {
                        toggleUpcomingKey(key, for: routine, on: date)
                    }
                } else {
                    VStack(alignment: .leading, spacing: DenRhythm.related) {
                        HStack(spacing: DenSpacing.xs) {
                            DenGlyph(icon: task.kind.denIcon, style: .utility, color: task.kind.denColors.ink)
                            Text(task.title).font(.denBodyStrong)
                        }
                        LazyVGrid(
                            columns: Array(repeating: GridItem(.flexible(), spacing: DenSpacing.xs), count: typeSize.isAccessibilitySize ? 1 : 2),
                            spacing: DenRhythm.related
                        ) {
                            ForEach(task.cats) { cat in
                                let key = "\(cat.id.uuidString)/\(task.id)"
                                DenCatChoice(
                                    cat: cat,
                                    selected: isUpcomingKeySelected(key, for: routine, on: date),
                                    context: task.title
                                ) {
                                    toggleUpcomingKey(key, for: routine, on: date)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func remainingKeys(for routine: Routine, on date: Date) -> Set<String> {
        routine.expectedKeys.subtracting(store.completedKeys(routine, on: date))
    }

    private func isUpcomingKeySelected(_ key: String, for routine: Routine, on date: Date) -> Bool {
        (upcomingSelections[routine.id] ?? remainingKeys(for: routine, on: date)).contains(key)
    }

    private func toggleUpcomingKey(_ key: String, for routine: Routine, on date: Date) {
        var selected = upcomingSelections[routine.id] ?? remainingKeys(for: routine, on: date)
        if selected.contains(key) { selected.remove(key) }
        else { selected.insert(key) }
        upcomingSelections[routine.id] = selected
        careSelectionFeedbackTrigger += 1
    }

    private func taskPreviews(for routine: Routine, on date: Date) -> [RoutineTaskPreview] {
        let completed = store.completedKeys(routine, on: date)

        let cats = store.data.cats.filter { routine.catIDs.contains($0.id) }
        return routine.steps.compactMap { step in
            let pendingCats = cats.filter {
                !completed.contains("\($0.id.uuidString)/\(step.id.uuidString)")
            }
            if routine.catIDs.isEmpty {
                guard !completed.contains("household/\(step.id.uuidString)") else { return nil }
            } else if pendingCats.isEmpty {
                return nil
            }
            let title: String
            switch step.title {
            case "Wet food eaten": title = "Wet food"
            case "Probiotic given": title = "Probiotic"
            case "Immunity supplement given": title = "Immunity supplement"
            default: title = step.title
            }
            return RoutineTaskPreview(
                id: step.id.uuidString,
                title: title,
                kind: step.effectiveCategory ?? routine.kind,
                cats: pendingCats
            )
        }
    }
    private var emptyCarePlan: some View {
        HStack(alignment: .top, spacing: DenSpacing.sm) {
            DenGlyph(icon: .calm, style: .category, color: DenTheme.everydayCareInk)
            VStack(alignment: .leading, spacing: DenRhythm.detail) {
                Text("No care planned today.").font(.denBodyStrong)
                Text("Add a routine whenever you need one.").font(.denBody).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Button("Edit plan") { sheet = .plan }
                .font(.denBody)
                .frame(minHeight: 44)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, DenSpacing.lg)
        .padding(.vertical, DenRhythm.group)
        .denCard(DenTheme.care, radius: DenRadius.lg)
    }
    @ViewBuilder private var medicalCare: some View {
        let courses = store.data.medications.filter { $0.scheduled(on: .now) }
        let visits = store.data.visits.filter { !$0.completed && !$0.cancelled }.sorted { $0.date < $1.date }
        if !courses.isEmpty || !visits.isEmpty {
            VStack(alignment: .leading, spacing: DenRhythm.group) {
                SectionHeading(title: "Health & care")
                ForEach(courses) { course in
                    Button { sheet = .medication(course.id) } label: {
                        HStack(spacing: 12) {
                            CareSymbol(kind: .medication)
                            VStack(alignment: .leading, spacing: DenRhythm.detail) {
                                Text(course.name).font(.headline)
                                let remaining = course.times.filter { store.doseRecord(course, slot: $0, on: .now) == nil }.count
                                Text("\(store.names([course.catID])) · \(course.asNeeded ? "As prescribed, when needed" : remaining == 0 ? "Today’s doses recorded" : "\(remaining) doses not recorded")").font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer(); DenGlyph(icon: .forward, style: .navigation, color: .secondary)
                        }
                    }.buttonStyle(.plain)
                    .id("medication-\(course.id)")
                }
                ForEach(visits) { visit in
                    Button { sheet = .visit(visit.id) } label: {
                        HStack(spacing: 12) { CareSymbol(kind: .appointment); VStack(alignment: .leading, spacing: DenRhythm.detail) { Text(visit.title).font(.headline); Text(visit.date.formatted(date: .abbreviated, time: .shortened)).font(.caption).foregroundStyle(.secondary) }; Spacer(); DenGlyph(icon: .forward, style: .navigation, color: .secondary) }
                    }.buttonStyle(.plain)
                    .id("visit-\(visit.id)")
                }
            }
        }
    }
}

private func dayLabel(for date: Date, relativeTo reference: Date = .now) -> String {
    let calendar = Calendar.current
    if calendar.isDate(date, inSameDayAs: reference) {
        return "Today"
    }
    if let yesterday = calendar.date(byAdding: .day, value: -1, to: reference),
       calendar.isDate(date, inSameDayAs: yesterday) {
        return "Yesterday"
    }
    return date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
}

private struct CareDueBadge: View {
    var body: some View {
        ZStack {
            Circle()
                .fill(DenTheme.accent)
            DenGlyph(icon: .careDue, style: .navigation, color: DenTheme.surfaceRaised)
        }
        .frame(width: 26, height: 26)
        .overlay {
            Circle()
                .strokeBorder(DenTheme.surfaceRaised, lineWidth: 2)
        }
        .shadow(color: .black.opacity(0.12), radius: 5, y: 2)
    }
}

private struct RoutineTaskPreview: Identifiable {
    let id: String
    let title: String
    let kind: CareKind
    let cats: [Cat]
}

private struct RoutineCatPortraits: View {
    let cats: [Cat]

    var body: some View {
        HStack(spacing: -6) {
            ForEach(cats.prefix(3)) { cat in
                CatAvatar(cat: cat, size: 24)
                    .overlay { Circle().strokeBorder(DenTheme.surfaceRaised, lineWidth: 2) }
            }
            if cats.count > 3 {
                Text("+\(cats.count - 3)")
                    .font(.denCaption)
                    .frame(width: 24, height: 24)
                    .background(DenTheme.accentSoft, in: Circle())
            }
        }
        .fixedSize()
    }
}
