import SwiftUI
import PhotosUI

struct QuickLogView: View {
    @Environment(CareStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    let kind: CareKind
    var issueID: UUID? = nil
    @State private var selected: Set<UUID> = []
    @State private var meal = "Wet food"
    @State private var boxes: Set<Int> = [1, 2]
    @State private var weights: [UUID: String] = [:]
    @State private var note = ""
    @State private var date = Date()
    @State private var routineID: UUID?
    @State private var detailsOpen = false
    @State private var attachments: [String] = []
    @State private var photo: PhotosPickerItem?
    @State private var savingPhoto = false
    @State private var discard = false
    @State private var labelScan: LabelSource?
    @State private var foodLabel = ""
    @State private var labelText = ""
    private var routines: [Routine] {
        if kind == .food && meal == "Wet food" { return store.mealRoutines(on: date) }
        if kind == .litter { return store.todayRoutines(on: date).filter { $0.kind == .litter && !store.isComplete($0, on: date) } }
        return []
    }
    private var routine: Routine? { routines.first { $0.id == routineID } }
    private var dirty: Bool { !foodLabel.isEmpty || !note.isEmpty || !weights.values.allSatisfy(\.isEmpty) || !attachments.isEmpty }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DenRhythm.section) {
                heading
                if kind == .food || kind == .observation { catChoices.disabled(issueID != nil) }
                if kind == .food {
                    Picker("What did they eat?", selection: $meal) {
                        ForEach(["Wet food", "Dry food", "Treat"], id: \.self) { Text($0) }
                    }.pickerStyle(.segmented)
                }
                if kind == .litter {
                    VStack(spacing: DenRhythm.related) {
                        ForEach(1...2, id: \.self) { box in
                            SelectionRow(title: "Box \(box)", selected: boxes.contains(box)) { if boxes.contains(box) { boxes.remove(box) } else { boxes.insert(box) } }
                        }
                    }
                    if let record = store.records.first(where: { $0.kind == .litter && !$0.skipped }) {
                        Label("Last cleaning recorded \(record.occurredAt.formatted(date: .abbreviated, time: .shortened)) · \(record.author)", systemImage: "clock").font(.caption).foregroundStyle(.secondary)
                    }
                }
                if kind == .weight { weightFields }
                if !routines.isEmpty {
                    VStack(alignment: .leading, spacing: DenRhythm.related) {
                        Picker("Add to", selection: $routineID) {
                            Text(kind == .food ? "An extra meal" : "An extra cleaning").tag(UUID?.none)
                            ForEach(routines) { r in Text("\(r.title) · \((r.scheduled(on: date) ?? date).formatted(date: .omitted, time: .shortened))").tag(Optional(r.id)) }
                        }
                        Text(routine == nil ? "Extra care, outside the plan." : kind == .food ? "Meal only · supplements stay separate" : "Updates the selected boxes")
                            .font(.caption).foregroundStyle(.secondary)
                    }.denPanelInsets().denCard(DenTheme.care, radius: DenRadius.lg)
                }
                if kind == .observation {
                    TextField("What did you notice?", text: $note, axis: .vertical).lineLimit(5...10).denPanelInsets()
                        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20))
                }
                DisclosureGroup(isExpanded: $detailsOpen) {
                    VStack(alignment: .leading, spacing: DenRhythm.group) {
                        if kind == .food {
                            Button("Scan food label", systemImage: "camera") { labelScan = .food }
                            if !foodLabel.isEmpty { TextField("Food details", text: $foodLabel) }
                            NavigationLink("New food? Record a diet change") { FoodChangeEditor() }
                        }
                        DatePicker("Happened", selection: $date, in: ...Date.now)
                        if kind != .observation { TextField(kind == .litter ? "Noticed anything in the litter?" : "Anything worth remembering?", text: $note, axis: .vertical).lineLimit(3...6) }
                        PhotosPicker(selection: $photo, matching: .images) { Label("Attach a photo", systemImage: "photo.badge.plus") }.disabled(savingPhoto)
                        if savingPhoto { ProgressView("Attaching photo…") }
                        if !attachments.isEmpty { Label("\(attachments.count) photo attached", systemImage: "checkmark.circle.fill").font(.caption) }
                        if kind == .litter { Text("Observations here stay with the household. We won’t assume which cat used the box.").font(.caption).foregroundStyle(.secondary) }
                    }.padding(.top, DenRhythm.group)
                } label: {
                    HStack { Text("Details").font(.subheadline.weight(.medium)); Spacer(); Text(date, style: .time).font(.caption).foregroundStyle(.secondary) }
                }.denPanelInsets().denCard(DenTheme.surface, radius: DenRadius.lg)
            }.denScreenInsets()
        }.background(DenTheme.background)
            .navigationTitle(kind == .food ? "Log a meal" : "Log \(kind.label.lowercased())").navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) { SheetActionBar { DenButton(title: saveTitle, size: .large, expands: true, disabled: !valid || savingPhoto, action: save) } }
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { if dirty { discard = true } else { dismiss() } } } }
            .interactiveDismissDisabled(dirty || savingPhoto)
            .confirmationDialog("Discard this update?", isPresented: $discard, titleVisibility: .visible) { Button("Discard", role: .destructive) { dismiss() }; Button("Keep editing", role: .cancel) {} }
            .onAppear {
                if kind == .food { selected = Set(store.data.cats.map(\.id)) }
                if let issueID, let issue = store.data.healthIssues.first(where: { $0.id == issueID }) { selected = [issue.catID] }
                let close = routines.filter { abs(($0.scheduled(on: date) ?? date).timeIntervalSince(date)) < 4 * 3600 }
                if close.count == 1 { routineID = close[0].id }
            }
            .sheet(item: $labelScan) { source in LabelScanView(source: source) { product, text in
                foodLabel = [product.name, product.detail, product.form].filter { !$0.isEmpty }.joined(separator: " · ")
                labelText = text
            } }
            .onChange(of: meal) { _, _ in if meal != "Wet food" { routineID = nil } }
            .onChange(of: date) { _, _ in routineID = nil }
            .onChange(of: photo) { _, item in
                Task {
                    savingPhoto = true; defer { savingPhoto = false }
                    do { if let bytes = try await item?.loadTransferable(type: Data.self) { attachments.append(try store.saveAttachment(bytes)) } }
                    catch { store.errorMessage = "The photo wasn’t attached. \(error.localizedDescription)" }
                }
            }
    }
    private var heading: some View {
        VStack(alignment: .leading, spacing: DenRhythm.related) {
            Text(kind == .food ? "Who ate?" : kind == .litter ? "Which boxes did you clean?" : kind == .weight ? "Who had a weigh-in?" : "What did you notice?")
                .font(.denTitle)
                .foregroundStyle(DenTheme.accent)
            if kind == .food {
                Text("Only log eating you saw.").font(.denBody).foregroundStyle(.secondary)
            }
        }
    }
    private var catChoices: some View {
        VStack(spacing: DenRhythm.related) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: DenSpacing.xs), count: typeSize.isAccessibilitySize ? 1 : 2), spacing: DenRhythm.related) {
                ForEach(store.data.cats) { cat in
                    DenCatChoice(cat: cat, selected: selected.contains(cat.id)) {
                        if selected.contains(cat.id) { selected.remove(cat.id) } else { selected.insert(cat.id) }
                    }
                }
            }
            if kind == .observation {
                SelectionRow(title: "Not sure which cat", selected: selected.isEmpty) { selected.removeAll() }
            }
        }
    }
    private var weightFields: some View {
        VStack(spacing: DenRhythm.group) {
            ForEach(store.data.cats) { cat in
                VStack(alignment: .leading, spacing: DenRhythm.group) {
                    HStack { CatAvatar(cat: cat, size: 42); Text(cat.name).font(.headline); Spacer() }
                    HStack(alignment: .firstTextBaseline) {
                        TextField("0.00", text: Binding(get: { weights[cat.id] ?? "" }, set: { weights[cat.id] = $0 }))
                            .keyboardType(.decimalPad).font(.system(.largeTitle, design: .rounded, weight: .semibold)).accessibilityLabel("\(cat.name)’s weight in \(store.data.unit.label)")
                        Text(store.data.unit.rawValue).foregroundStyle(.secondary)
                    }
                    if let previous = store.records.first(where: { $0.catIDs.contains(cat.id) && $0.weightKg != nil }), let kg = previous.weightKg {
                        Text("Previously \(store.data.unit.display(kg).formatted()) \(store.data.unit.rawValue) · \(previous.occurredAt.formatted(date: .abbreviated, time: .omitted))").font(.caption).foregroundStyle(.secondary)
                    }
                }.denPanelInsets().background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22))
            }
        }
    }
    private var parsedWeights: [(UUID, Double)] { weights.compactMap { id, text in guard let value = Double(text.replacingOccurrences(of: ",", with: ".")), value.isFinite, value > 0 else { return nil }; return (id, value) } }
    private var valid: Bool {
        switch kind {
        case .food: !selected.isEmpty
        case .litter: !boxes.isEmpty
        case .weight: !parsedWeights.isEmpty && weights.values.filter { !$0.isEmpty }.count == parsedWeights.count
        default: !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }
    private var saveTitle: String {
        if kind == .food { return "Record meal · \(selected.count == store.data.cats.count && selected.count == 2 ? "both cats" : "\(selected.count) selected")" }
        if kind == .litter { return "Record cleaning · \(boxes.count) \(boxes.count == 1 ? "box" : "boxes")" }
        return kind == .weight ? "Save \(parsedWeights.count == 2 ? "both weights" : "weight")" : "Save observation"
    }
    private func save() {
        if kind == .weight {
            let records = parsedWeights.sorted { $0.0.uuidString < $1.0.uuidString }.map { id, value in CareRecord(occurredAt: date, kind: .weight, title: "\(store.names([id])) weighed \(value.formatted()) \(store.data.unit.rawValue)", details: note, catIDs: [id], weightKg: store.data.unit.kilograms(value), attachments: attachments) }
            if store.addBatch(records) { dismiss() }; return
        }
        if kind == .food {
            if store.logMeal(catIDs: Array(selected), meal: meal, date: date, note: [foodLabel, note].filter { !$0.isEmpty }.joined(separator: "\n"), attachments: attachments, routine: routine, originalText: labelText.isEmpty ? nil : labelText) { dismiss() }; return
        }
        var keys: Set<String> = []
        if let routine, kind == .litter {
            keys = Set(routine.steps.filter { step in step.effectiveCategory == .litter && boxes.contains { step.title == "Box \($0) cleaned" } }.map { "household/\($0.id.uuidString)" }).subtracting(store.completedKeys(routine, on: date))
            if keys.isEmpty { store.errorMessage = "Those boxes are already recorded, or this routine uses different steps. Choose an extra cleaning or record its steps from the care plan."; return }
        }
        let title = kind == .litter ? "\(boxes.count == 2 ? "Both litter boxes" : "Box \(boxes.first!)") cleaned" : "Observation"
        if store.add(CareRecord(occurredAt: date, kind: kind, title: title, details: note, catIDs: kind == .litter ? [] : Array(selected), occurrence: keys.isEmpty ? nil : routine?.occurrence(on: date), completionKeys: keys, attachments: attachments, issueID: issueID)) { dismiss() }
    }
}
