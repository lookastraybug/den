import SwiftUI
import Charts
import QuickLook
import UniformTypeIdentifiers

struct HistoryView: View {
    @Environment(CareStore.self) private var store
    @Binding var sheet: CareSheet?
    @State private var query = ""
    @State private var catID: UUID?
    @State private var kind: CareKind?
    private var filtered: [CareRecord] {
        store.records.filter { record in
            (catID == nil || record.catIDs.contains(catID!)) && (kind == nil || record.kind == kind) && (query.isEmpty || "\(record.title) \(record.details) \(record.observations.values.joined(separator: " "))".localizedCaseInsensitiveContains(query))
        }
    }
    private var days: [Date] { Array(Set(filtered.map { Calendar.current.startOfDay(for: $0.occurredAt) })).sorted(by: >) }
    var body: some View {
        List {
            Section {
                HStack {
                    Picker("Cat", selection: $catID) { Text("Everyone").tag(UUID?.none); ForEach(store.data.cats) { Text($0.name).tag(Optional($0.id)) } }.labelsHidden()
                    Spacer()
                    Picker("Type of update", selection: $kind) { Text("All updates").tag(CareKind?.none); ForEach(CareKind.allCases) { Text($0.label).tag(Optional($0)) } }.labelsHidden()
                }
                if catID != nil { Text("Household observations with an unknown cat appear under Everyone.").font(.caption).foregroundStyle(.secondary) }
            }.listRowBackground(Color.clear)
            if filtered.isEmpty {
                Section {
                    EmptyCareView(title: query.isEmpty ? "Nothing recorded here yet." : "No matching updates", detail: query.isEmpty ? "Meals and little observations will gather here, ready when you need them." : "Try another word, cat, or type of update.", symbol: "text.book.closed")
                    if store.records.isEmpty { Button("Add an observation") { sheet = .quick(.observation) }.frame(minHeight: 44) }
                }.listRowBackground(Color.clear)
            }
            ForEach(days, id: \.self) { day in
                Section(day.formatted(.dateTime.weekday(.wide).day().month())) {
                    ForEach(filtered.filter { Calendar.current.isDate($0.occurredAt, inSameDayAs: day) }) { record in
                        Button { sheet = .record(record) } label: {
                            VStack(alignment: .leading, spacing: DenRhythm.related) {
                                RecordRow(record: record)
                                if !record.details.isEmpty { Text(record.details).font(.subheadline).foregroundStyle(.secondary).lineLimit(2).padding(.leading, 60) }
                            }.padding(.vertical, DenRhythm.detail)
                        }.buttonStyle(.plain)
                    }
                }
            }
        }.listStyle(.insetGrouped).scrollContentBackground(.hidden).background(DenTheme.background)
            .navigationTitle("History").searchable(text: $query, prompt: "A meal, a symptom, a detail")
            .toolbar { ToolbarItem(placement: .topBarTrailing) { NavigationLink { VetPreparationView(initialCatID: catID) } label: { Label("Prepare for vet", systemImage: "doc.text.magnifyingglass") } } }
    }
}

struct CatsView: View {
    @Environment(CareStore.self) private var store
    @Binding var sheet: CareSheet?
    var body: some View {
        ScrollView {
            LazyVStack(spacing: DenRhythm.group) {
                ForEach(store.data.cats) { cat in
                    Button { sheet = .cat(cat) } label: {
                        HStack(spacing: 18) {
                            CatAvatar(cat: cat, size: 76)
                            VStack(alignment: .leading, spacing: DenRhythm.related) {
                                Text(cat.name).font(.title2.bold())
                                Text(cat.issue.isEmpty ? "Their care & health story" : "Following \(cat.issue.lowercased())").font(.subheadline).foregroundStyle(.secondary)
                                if let record = store.records.first(where: { $0.catIDs.contains(cat.id) && $0.weightKg != nil }), let kg = record.weightKg {
                                    Text("\(store.data.unit.display(kg).formatted(.number.precision(.fractionLength(2)))) \(store.data.unit.rawValue)").font(.headline)
                                }
                                if let latest = store.records.first(where: { $0.kind == .checkIn && $0.catIDs.contains(cat.id) }) { Text("Check-in · \(latest.occurredAt.formatted(date: .abbreviated, time: .omitted))").font(.caption).foregroundStyle(.secondary) }
                            }
                            Spacer(); DenGlyph(icon: .forward, style: .navigation, color: .secondary.opacity(0.7))
                        }.padding(.horizontal, DenSpacing.lg).padding(.vertical, DenRhythm.group).frame(maxWidth: .infinity, alignment: .leading).background(DenTheme.care.opacity(0.6), in: RoundedRectangle(cornerRadius: 28))
                    }.buttonStyle(.plain)
                }
            }.denScreenInsets()
        }.background(DenTheme.background).navigationTitle("Your cats")
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Settings", systemImage: "gearshape") { sheet = .settings }.labelStyle(.iconOnly) } }
    }
}

struct CatDetailView: View {
    @Environment(CareStore.self) private var store
    let catID: UUID
    @State private var importing = false
    @State private var attachment: URL?
    private var cat: Cat? { store.data.cats.first { $0.id == catID } }
    private var weights: [CareRecord] { store.records.filter { $0.catIDs.contains(catID) && $0.weightKg != nil }.reversed() }
    var body: some View {
        if let cat {
            List {
                Section {
                    HStack(spacing: 20) { CatAvatar(cat: cat, size: 78); VStack(alignment: .leading, spacing: DenRhythm.detail) { Text(cat.name).font(.title.bold()); Text(cat.birthday, format: .dateTime.day().month().year()).foregroundStyle(.secondary) } }.padding(.vertical, DenRhythm.group)
                }
                Section("Health") {
                    NavigationLink("Health concerns & check-ins") { HealthIssuesView(cat: cat) }
                    NavigationLink("Medication") { MedicationsView(catID: catID) }
                    NavigationLink("Food & diet history") { FoodHistoryView(catID: catID) }
                    NavigationLink("Vet visits & vaccinations") { VisitsView(catID: catID) }
                    NavigationLink("Prepare for a vet visit") { VetPreparationView(initialCatID: catID) }
                    NavigationLink("Edit profile") { CatEditor(cat: cat) }
                }
                Section("Weight") {
                    if weights.isEmpty { Text("Log a weight to start following changes over time.").foregroundStyle(.secondary) }
                    else {
                        if let latest = weights.last, let kg = latest.weightKg { Text("\(store.data.unit.display(kg).formatted(.number.precision(.fractionLength(2)))) \(store.data.unit.rawValue)").font(.title.bold()); Text(latest.occurredAt, style: .date).font(.caption).foregroundStyle(.secondary) }
                        Chart(weights) { record in
                            if let kg = record.weightKg {
                                LineMark(x: .value("Date", record.occurredAt), y: .value(store.data.unit.rawValue, store.data.unit.display(kg))).foregroundStyle(DenTheme.accent)
                                PointMark(x: .value("Date", record.occurredAt), y: .value(store.data.unit.rawValue, store.data.unit.display(kg))).foregroundStyle(DenTheme.accent)
                            }
                        }.frame(height: 155).accessibilityLabel("Recorded weight over time, in \(store.data.unit.label)")
                    }
                }
                Section("Documents") {
                    NavigationLink("Reports, prescriptions & photos") { DocumentsView(catID: catID) }
                }
                Section("Recent observations") {
                    ForEach(store.records.filter { $0.catIDs.contains(catID) }.prefix(10)) { record in NavigationLink { RecordDetailView(recordID: record.id) } label: { RecordRow(record: record) } }
                }
            }.scrollContentBackground(.hidden).background(DenTheme.background).navigationTitle(cat.name).navigationBarTitleDisplayMode(.inline).quickLookPreview($attachment)
                .fileImporter(isPresented: $importing, allowedContentTypes: [.pdf, .image]) { result in
                    do {
                        let url = try result.get(); let access = url.startAccessingSecurityScopedResource(); defer { if access { url.stopAccessingSecurityScopedResource() } }
                        let name = try store.saveAttachment(Data(contentsOf: url), ext: url.pathExtension.isEmpty ? "pdf" : url.pathExtension)
                        _ = store.add(CareRecord(kind: .observation, title: url.deletingPathExtension().lastPathComponent, details: "Vet document", catIDs: [catID], attachments: [name]))
                    } catch { store.errorMessage = "The document wasn’t added. \(error.localizedDescription)" }
                }
        }
    }
}

struct RecordDetailView: View {
    @Environment(CareStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let recordID: UUID
    @State private var note = ""
    @State private var eventDate = Date()
    @State private var weight = ""
    @State private var attachment: URL?
    @State private var confirmDelete = false
    @State private var editing = false
    @State private var discard = false
    private var record: CareRecord? { store.data.records.first { $0.id == recordID } }
    var body: some View {
        Group {
            if let record {
                Form {
                    Section {
                        CareSymbol(kind: record.kind)
                        Text(record.title).font(.denTitle).foregroundStyle(DenTheme.accent)
                        Text(record.catIDs.isEmpty ? (record.kind == .litter ? "Household care" : "Household · cat unknown") : store.names(record.catIDs)).font(.subheadline).foregroundStyle(.secondary)
                        if editing { DatePicker("Happened", selection: $eventDate, in: ...Date.now) }
                        else { LabeledContent("Happened", value: record.occurredAt.formatted(date: .abbreviated, time: .shortened)) }
                        LabeledContent("Recorded by", value: record.author)
                        if record.recordedAt.timeIntervalSince(record.occurredAt) > 60 { LabeledContent("Logged", value: record.recordedAt.formatted(date: .abbreviated, time: .shortened)) }
                        if editing && record.occurrence != nil { Text("This changes the event time, while keeping its link to the original planned care.").font(.caption).foregroundStyle(.secondary) }
                    }
                    if let kg = record.weightKg {
                        Section("Weight") {
                            if editing { HStack { TextField("Weight", text: $weight).keyboardType(.decimalPad); Text(store.data.unit.rawValue).foregroundStyle(.secondary) } }
                            else { Text("\(store.data.unit.display(kg).formatted()) \(store.data.unit.rawValue)").font(.title2.bold()) }
                        }
                    }
                    if !record.observations.isEmpty {
                        Section("What you noticed") { ForEach(record.observations.keys.sorted(), id: \.self) { key in LabeledContent(key, value: record.observations[key] ?? "") } }
                    }
                    if editing || !record.details.isEmpty {
                        Section("Details") {
                            if editing { TextField("Add a detail", text: $note, axis: .vertical).lineLimit(4...12) }
                            else { Text(record.details).font(.subheadline).textSelection(.enabled) }
                        }
                    }
                    if let original = record.originalText { Section("Your original words") { Text(original).font(.subheadline).textSelection(.enabled) } }
                    if !record.attachments.isEmpty { Section("Attachments") { ForEach(Array(record.attachments.enumerated()), id: \.element) { index, name in Button("View attachment \(index + 1)", systemImage: "doc") { attachment = store.attachmentURL(name) } } } }
                    if editing {
                        Section {
                            Text("Cat identity and recorded care steps are kept with this event. To correct those, remove this record and log the correct care.").font(.caption).foregroundStyle(.secondary)
                            Button("Remove this record", role: .destructive) { confirmDelete = true }
                        }
                    }
                }.scrollContentBackground(.hidden).background(DenTheme.background)
            } else { EmptyCareView(title: "Record removed", detail: "This update is no longer in your history.") }
        }.navigationTitle(editing ? "Edit update" : "Care update").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if editing { Button("Save", action: save).disabled(!validWeight) }
                    else { Button("Edit") { beginEditing() }.disabled(record == nil) }
                }
                if editing { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { discard = true } } }
            }
            .interactiveDismissDisabled(editing)
            .quickLookPreview($attachment)
            .confirmationDialog("Discard your changes?", isPresented: $discard, titleVisibility: .visible) { Button("Discard changes", role: .destructive) { editing = false }; Button("Keep editing", role: .cancel) {} }
            .confirmationDialog("Remove this care record? Any linked care steps will become unrecorded.", isPresented: $confirmDelete, titleVisibility: .visible) { Button("Remove record", role: .destructive) { store.undo(recordID); dismiss() } }
    }
    private var parsedWeight: Double? { Double(weight.replacingOccurrences(of: ",", with: ".")) }
    private var validWeight: Bool { record?.weightKg == nil || parsedWeight.map { $0.isFinite && $0 > 0 } == true }
    private func beginEditing() {
        guard let record else { return }
        note = record.details; eventDate = record.occurredAt
        weight = record.weightKg.map { String(store.data.unit.display($0)) } ?? ""
        editing = true
    }
    private func save() {
        guard validWeight else { return }
        if store.update({ data in
            if let i = data.records.firstIndex(where: { $0.id == recordID }) {
                data.records[i].details = note; data.records[i].occurredAt = eventDate
                if data.records[i].weightKg != nil, let number = parsedWeight {
                    data.records[i].weightKg = store.data.unit.kilograms(number)
                    data.records[i].title = "\(store.names(data.records[i].catIDs)) weighed \(number.formatted()) \(store.data.unit.rawValue)"
                }
            }
        }) { editing = false }
    }
}

struct VetPreparationView: View {
    @Environment(CareStore.self) private var store
    let initialCatID: UUID?
    @State private var selectedCatID: UUID?
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DenRhythm.section) {
                Text("One less thing to remember at the vet.").font(.denTitle).foregroundStyle(DenTheme.accent)
                Text("Review the recorded history below. Unknown-cat observations stay clearly labeled, and photos or documents must be shared separately.").font(.subheadline).foregroundStyle(.secondary)
                Picker("Prepare for", selection: $selectedCatID) { Text("All cats").tag(UUID?.none); ForEach(store.data.cats) { Text($0.name).tag(Optional($0.id)) } }
                Text(VetSummary.text(store: store, catID: selectedCatID)).font(.subheadline).lineSpacing(5).textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, DenSpacing.lg).padding(.vertical, DenRhythm.group).background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22))
            }.denScreenInsets()
        }.background(DenTheme.background).navigationTitle("Vet visit").navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) { SheetActionBar { ShareLink(item: VetSummary.text(store: store, catID: selectedCatID)) { Label("Share these care notes", systemImage: "square.and.arrow.up").foregroundStyle(DenTheme.onAccent).font(.headline).frame(maxWidth: .infinity, minHeight: 50) }.buttonStyle(.glassProminent) } }
            .onAppear { selectedCatID = initialCatID }
    }
}

enum VetSummary {
    @MainActor static func text(store: CareStore, catID: UUID? = nil) -> String {
        let cats = store.data.cats.filter { catID == nil || $0.id == catID }
        let records = store.records.filter { catID == nil || $0.catIDs.contains(catID!) || $0.catIDs.isEmpty }
        let profiles = cats.map { "\($0.name) — born \($0.birthday.formatted(date: .abbreviated, time: .omitted))\($0.issue.isEmpty ? "" : "\nFollowing: \($0.issue), first noticed \($0.issueOnsetDescription)")" }.joined(separator: "\n\n")
        let entries = records.map { record in
            let obs = record.observations.keys.sorted().map { "\($0): \(record.observations[$0]!)" }.joined(separator: "; ")
            return "\(record.occurredAt.formatted(date: .abbreviated, time: .shortened)) — \(record.title)\n\(store.names(record.catIDs))\n\(record.details)\n\(obs)\(record.attachments.isEmpty ? "" : "\n\(record.attachments.count) attachment(s) stored in den; share separately.")"
        }.joined(separator: "\n\n")
        return "Care notes from den\nPrepared \(Date.now.formatted(date: .abbreviated, time: .shortened))\n\n\(profiles)\n\nRecorded observations\n\(entries.isEmpty ? "No observations recorded." : entries)\n\nThese are caregiver records, not diagnoses. Missing entries mean not recorded. Household observations may not identify a cat."
    }
}
