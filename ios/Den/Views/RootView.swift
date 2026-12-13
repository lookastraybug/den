import SwiftUI

enum CareSheet: Identifiable {
    case contextCheckIn(Cat, UUID?), addCat
    case quick(CareKind), routine(Routine), completion(Routine), checkIn(Cat), record(CareRecord), cat(Cat), settings, capture, plan, receipt, issue(UUID), medication(UUID), visit(UUID)
    var id: String {
        switch self {
        case .contextCheckIn(let cat, let issue): "checkin-\(cat.id)-\(issue?.uuidString ?? "general")"
        case .addCat: "add-cat"
        case .quick(let kind): "quick-\(kind.rawValue)"
        case .routine(let r): "routine-\(r.id)"
        case .completion(let r): "completion-\(r.id)"
        case .checkIn(let c): "checkin-\(c.id)"
        case .record(let r): "record-\(r.id)"
        case .cat(let c): "cat-\(c.id)"
        case .settings: "settings"
        case .capture: "capture"
        case .plan: "plan"
        case .receipt: "receipt"
        case .issue(let id): "issue-\(id)"
        case .medication(let id): "medication-\(id)"
        case .visit(let id): "visit-\(id)"
        }
    }
}

struct RootView: View {
    @Environment(CareStore.self) private var store
    @Environment(\.scenePhase) private var phase
    private enum Destination: Hashable { case today, cats, history, capture }
    @State private var selectedTab: Destination = .today
    @State private var sheet: CareSheet?
    var body: some View {
        Group {
            if store.data.onboarded {
                TabView(selection: $selectedTab) {
                    Tab("Today", systemImage: "calendar", value: Destination.today) {
                        NavigationStack { TodayView(sheet: $sheet) }
                    }
                    Tab("Cats", systemImage: "cat.fill", value: Destination.cats) { NavigationStack { CatsView(sheet: $sheet) } }
                    Tab("History", systemImage: "clock", value: Destination.history) { NavigationStack { HistoryView(sheet: $sheet) } }
                    Tab("Voice", systemImage: "mic.fill", value: Destination.capture, role: .prominent) {
                        NavigationStack { CaptureView(isPresentedModally: false) }
                    }.accessibilityIdentifier("voice-tab")
                }
                .background(TabBarPresentation())
                .tabViewBottomAccessory(
                    isEnabled: !store.receiptRecords.isEmpty
                ) {
                    if !store.receiptRecords.isEmpty {
                        HStack(spacing: 10) {
                            Button { sheet = .receipt } label: {
                                Label(store.receiptRecords.count == 1 ? "Saved · review" : "Saved \(store.receiptRecords.count) updates · review", systemImage: "checkmark.circle.fill")
                                    .font(.subheadline.weight(.medium)).lineLimit(1)
                            }.buttonStyle(.plain).accessibilityIdentifier("review-receipt")
                            Spacer(minLength: 0)
                            Button("Undo") { store.undoReceipt() }.font(.subheadline.weight(.semibold)).accessibilityIdentifier("undo-record")
                            Button("Dismiss receipt", systemImage: "xmark") { store.dismissReceipt() }.labelStyle(.iconOnly).font(.caption).frame(minWidth: 36, minHeight: 44)
                        }.padding(.horizontal, 16).dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    }
                }
            } else { OnboardingView() }
        }
        .sheet(item: $sheet) { item in
            NavigationStack {
                switch item {
                case .contextCheckIn(let cat, let issue): CheckInView(cat: cat, issueID: issue)
                case .addCat: CatEditor(cat: Cat(name: "", birthday: .now))
                case .quick(let kind): QuickLogView(kind: kind)
                case .routine(let routine): RoutineEditor(routine: routine)
                case .completion(let routine): RoutineCompletionView(routine: routine)
                case .checkIn(let cat): CheckInView(cat: cat)
                case .record(let record): RecordDetailView(recordID: record.id)
                case .cat(let cat): CatDetailView(catID: cat.id)
                case .settings: SettingsView()
                case .capture: CaptureView()
                case .plan: CarePlanView()
                case .receipt: ReceiptView()
                case .issue(let id): IssueDetailView(issueID: id)
                case .medication(let id): MedicationDetailView(courseID: id)
                case .visit(let id): VisitDetailView(visitID: id)
                }
            }.tint(DenTheme.accent).presentationDragIndicator(.visible)
        }
        .onOpenURL { url in
            guard store.data.onboarded else { return }
            switch url.host {
            case "food": sheet = .quick(.food)
            case "litter": sheet = .quick(.litter)
            case "checkin": if let issue = store.pendingIssues().first { sheet = .issue(issue.id) } else if let cat = store.data.cats.first { sheet = .checkIn(cat) }
            default: sheet = .capture
            }
        }
        .task { openPendingCapture(); ReminderService.shared.configure(store: store); await ReminderService.shared.schedule(store: store) }
        .onChange(of: store.data.records) { _, _ in Task { await ReminderService.shared.schedule(store: store) } }
        .onChange(of: store.data.healthIssues) { _, _ in Task { await ReminderService.shared.schedule(store: store) } }
        .onChange(of: store.receiptID) { _, id in if id != nil { sheet = nil } }
        .onChange(of: phase) { _, phase in if phase == .active { openPendingCapture(); Task { await ReminderService.shared.schedule(store: store) } } }
        .onChange(of: store.data.onboarded) { _, _ in openPendingCapture() }
        .onReceive(NotificationCenter.default.publisher(for: .denCapture)) { _ in openPendingCapture() }
        .onReceive(NotificationCenter.default.publisher(for: .denReviewRoutine)) { notification in
            if let id = notification.object as? UUID, let routine = store.data.routines.first(where: { $0.id == id }) { sheet = .completion(routine) }
        }
        .sensoryFeedback(.selection, trigger: selectedTab)
        .sensoryFeedback(.success, trigger: store.receiptID)
    }
    private func openPendingCapture() {
        guard store.data.onboarded else { return }
        if let route = UserDefaults.standard.string(forKey: "pendingCareRoute"), let raw = UserDefaults.standard.string(forKey: "pendingCareTarget"), let id = UUID(uuidString: raw) {
            UserDefaults.standard.removeObject(forKey: "pendingCareRoute")
            UserDefaults.standard.removeObject(forKey: "pendingCareTarget")
            switch route {
            case "medication": sheet = .medication(id)
            case "visit": sheet = .visit(id)
            case "issue": sheet = .issue(id)
            default: break
            }
            return
        }
        guard UserDefaults.standard.bool(forKey: "pendingCareCapture") else { return }
        UserDefaults.standard.removeObject(forKey: "pendingCareCapture")
        sheet = .capture
    }
}

/// SwiftUI does not expose a per-tab background color. Follow the native
/// Voice control's bounds so its tint stays aligned with the system tab layout.
private struct TabBarPresentation: UIViewRepresentable {
    func makeUIView(context: Context) -> TintAnchor { TintAnchor() }
    func updateUIView(_ uiView: TintAnchor, context: Context) { uiView.scheduleTint() }
    static func dismantleUIView(_ uiView: TintAnchor, coordinator: ()) { uiView.tintOverlay.removeFromSuperview() }

    final class TintAnchor: UIView {
        let tintOverlay = UIView()
        private var hasEntered = false
        private var pendingUpdate = false
        private var layoutAttempts = 0
        override func didMoveToWindow() { super.didMoveToWindow(); scheduleTint() }
        override func layoutSubviews() { super.layoutSubviews(); scheduleTint() }

        func scheduleTint() {
            guard !pendingUpdate, window != nil else { return }
            pendingUpdate = true
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.pendingUpdate = false
                self.applyTint()
            }
        }
        // The anchor lives with the root TabView: one entrance per launch,
        // including first arrival after onboarding, never on tab/sheet changes.
        private func animateEntrance(in bar: UITabBar) {
            guard !hasEntered else { return }
            func itemControls(in view: UIView) -> [UIControl] {
                let children = view.subviews.flatMap { itemControls(in: $0) }
                if !children.isEmpty { return children }
                guard let control = view as? UIControl,
                      !control.isHidden, control.bounds.width > 0,
                      control.bounds.height > 0 else { return [] }
                return [control]
            }
            let controls = itemControls(in: bar).sorted {
                $0.convert($0.bounds, to: bar).midX < $1.convert($1.bounds, to: bar).midX
            }
            // Liquid Glass keeps selected/unselected copies of each item.
            // Animate both copies together, grouping by their layout position.
            var positions: [CGFloat] = []
            for control in controls {
                let x = control.convert(control.bounds, to: bar).midX
                if !positions.contains(where: { abs($0 - x) < 1 }) { positions.append(x) }
            }
            guard positions.count == bar.items?.count, !positions.isEmpty else {
                retryAfterLayout()
                return
            }
            hasEntered = true
            guard !UIAccessibility.isReduceMotionEnabled else { return }
            let start = CACurrentMediaTime()
            for control in controls {
                let x = control.convert(control.bounds, to: bar).midX
                let index = positions.firstIndex(where: { abs($0 - x) < 1 }) ?? 0
                // Presentation-only animation preserves native layout and hit targets.
                let slide = CABasicAnimation(keyPath: "transform.translation.x")
                slide.fromValue = 44.0
                slide.toValue = 0.0
                slide.duration = 0.52
                slide.timingFunction = CAMediaTimingFunction(controlPoints: 0.22, 1, 0.36, 1)
                let fade = CABasicAnimation(keyPath: "opacity")
                fade.fromValue = 0.0
                fade.toValue = 1.0
                fade.duration = 0.24
                fade.timingFunction = CAMediaTimingFunction(name: .easeOut)
                let entrance = CAAnimationGroup()
                entrance.animations = [slide, fade]
                entrance.duration = slide.duration
                entrance.beginTime = control.layer.convertTime(start, from: nil) + Double(index) * 0.055
                entrance.fillMode = .backwards
                control.layer.add(entrance, forKey: "den.navigationEntrance")
            }
        }

        private func retryAfterLayout() {
            guard !hasEntered, layoutAttempts < 30, window != nil else { return }
            layoutAttempts += 1
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0 / 60) { [weak self] in
                self?.scheduleTint()
            }
        }

        private func applyTint() {
            guard let window else { return }
            func descendants(_ view: UIView) -> [UIView] {
                view.subviews.flatMap { [$0] + descendants($0) }
            }
            guard let bar = descendants(window).compactMap({ $0 as? UITabBar }).first else {
                retryAfterLayout()
                return
            }
            animateEntrance(in: bar)
            guard let control = descendants(bar).compactMap({ $0 as? UIControl }).first(where: { control in
                      control.accessibilityIdentifier == "voice-tab" || control.accessibilityLabel == "Voice" ||
                      descendants(control).contains(where: { $0.accessibilityIdentifier == "voice-tab" || ($0 as? UILabel)?.text == "Voice" })
                  }) else { tintOverlay.removeFromSuperview(); return }
            tintOverlay.isUserInteractionEnabled = false
            tintOverlay.accessibilityElementsHidden = true
            tintOverlay.backgroundColor = UIColor(DenTheme.babyPink).withAlphaComponent(0.24)
            tintOverlay.frame = control.bounds
            tintOverlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            tintOverlay.layer.cornerRadius = min(control.bounds.width, control.bounds.height) / 2
            tintOverlay.layer.cornerCurve = .continuous
            if tintOverlay.superview !== control { control.addSubview(tintOverlay) }
        }
    }
}

struct ReceiptView: View {
    @Environment(CareStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DenRhythm.section) {
                Label("Recorded, with the details.", systemImage: "checkmark.circle.fill").font(.denTitle).foregroundStyle(DenTheme.accent)
                Text("These are the updates from your last save.").foregroundStyle(.secondary)
                ForEach(store.receiptRecords) { record in
                    NavigationLink { RecordDetailView(recordID: record.id) } label: {
                        VStack(alignment: .leading, spacing: DenRhythm.related) {
                            RecordRow(record: record)
                            if !record.details.isEmpty { Text(record.details).font(.subheadline).foregroundStyle(.secondary) }
                            ForEach(record.observations.keys.sorted(), id: \.self) { key in
                                LabeledContent(key, value: record.observations[key] ?? "").font(.subheadline)
                            }
                        }.denPanelInsets().background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22))
                    }.buttonStyle(.plain)
                }
                Button("Undo this save") { store.undoReceipt(); dismiss() }.frame(minHeight: 44)
            }.denScreenInsets()
        }.background(DenTheme.background).navigationTitle("Saved").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
    }
}

struct CarePlanView: View {
    @Environment(CareStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        List {
            Section {
                Text("The care you want to remember.").font(.denTitle).foregroundStyle(DenTheme.accent)
                Text("Shape each routine around what you actually do. Eating and supplements are recorded separately.").font(.subheadline).foregroundStyle(.secondary)
            }.listRowBackground(Color.clear)
            Section("Health & appointments") {
                NavigationLink { FoodHistoryView() } label: { Label("Food & diet", systemImage: "fork.knife") }
                NavigationLink { MedicationsView(catID: nil) } label: { Label("Medication", systemImage: "pills") }
                NavigationLink { VisitsView(catID: nil) } label: { Label("Vet visits & vaccinations", systemImage: "calendar") }
                NavigationLink { DocumentsView() } label: { Label("Documents", systemImage: "folder") }
                ForEach(store.data.cats) { cat in NavigationLink("\(cat.name)’s health concerns") { HealthIssuesView(cat: cat) } }
            }
            Section("Everyday routines") {
            ForEach(store.data.routines) { routine in
                NavigationLink { RoutineEditor(routine: routine) } label: {
                    HStack(spacing: 12) {
                        CareSymbol(kind: routine.kind)
                        VStack(alignment: .leading, spacing: DenRhythm.detail) {
                            Text(routine.title).font(.headline)
                            Text("\(routine.repeatRule.rawValue.capitalized) · \(routine.steps.count) steps").font(.caption).foregroundStyle(.secondary)
                        }
                    }.padding(.vertical, DenRhythm.related)
                }
            }
            NavigationLink { RoutineEditor(routine: Routine(title: "", catIDs: store.data.cats.map(\.id), steps: [CareStep(title: "")])) } label: { Label("Add care", systemImage: "plus") }
        }
        }.scrollContentBackground(.hidden).background(DenTheme.background).navigationTitle("Care plan").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
    }
}
