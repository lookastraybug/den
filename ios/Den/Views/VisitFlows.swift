import SwiftUI

struct VisitsView: View {
    @Environment(CareStore.self) private var store
    var catID: UUID? = nil
    private var visits: [VetVisit] { store.data.visits.filter { catID == nil || $0.catIDs.contains(catID!) }.sorted { $0.date < $1.date } }
    var body: some View {
        List {
            Section {
                Text("Arrive with the story, not just the worry.").font(.denTitle).foregroundStyle(DenTheme.accent)
                NavigationLink { VisitEditor(visit: VetVisit(catIDs: catID.map { [$0] } ?? store.data.cats.map(\.id))) } label: { Label("Plan a visit or vaccination", systemImage: "plus") }
            }.listRowBackground(Color.clear)
            ForEach([false, true], id: \.self) { past in
                let items = visits.filter { ($0.completed || $0.cancelled) == past }
                if !items.isEmpty {
                    Section(past ? "Past & cancelled" : "Planned visits") {
                        ForEach(items) { visit in NavigationLink { VisitDetailView(visitID: visit.id) } label: {
                            VStack(alignment: .leading, spacing: DenRhythm.detail) {
                                Text(visit.title).font(.headline)
                                Text("\(visit.date.formatted(date: .abbreviated, time: .shortened)) · \(store.names(visit.catIDs))").font(.caption).foregroundStyle(.secondary)
                                if visit.completed || visit.cancelled { Text(visit.cancelled ? "Cancelled" : "Attended").font(.caption) }
                            }.padding(.vertical, DenRhythm.detail)
                        } }
                    }
                }
            }
        }.scrollContentBackground(.hidden).background(DenTheme.background).navigationTitle("Vet & vaccinations").navigationBarTitleDisplayMode(.inline)
    }
}
struct VisitEditor: View {
    @Environment(CareStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var visit: VetVisit
    @State private var discard = false
    var body: some View {
        Form {
            Section("The visit") {
                Picker("Type", selection: $visit.kind) { ForEach(VisitKind.allCases) { Text($0.rawValue).tag($0) } }
                TextField("Visit title", text: $visit.title)
                DatePicker("When", selection: $visit.date)
                TextField("Clinic or vet", text: $visit.clinic)
                ForEach(store.data.cats) { cat in Toggle(cat.name, isOn: Binding(get: { visit.catIDs.contains(cat.id) }, set: { on in if on { visit.catIDs.append(cat.id) } else { visit.catIDs.removeAll { $0 == cat.id } } })) }
            }
            Section("Before you go") {
                TextField("Questions, symptoms, things to bring…", text: $visit.questions, axis: .vertical).lineLimit(4...8)
                Toggle("Remind me", isOn: $visit.reminders)
                Text("Up to three reminders: one day before, two hours before, and at the visit time.").font(.caption).foregroundStyle(.secondary)
            }
            if store.data.visits.contains(where: { $0.id == visit.id }) {
                Section("After the visit") {
                    Toggle("Attended", isOn: $visit.completed).disabled(visit.date > .now || visit.cancelled)
                    TextField("Vet advice, findings & next steps", text: $visit.outcome, axis: .vertical).lineLimit(4...8)
                    Toggle("Cancelled", isOn: $visit.cancelled).disabled(visit.completed)
                }
            }
        }.scrollContentBackground(.hidden).background(DenTheme.background).navigationTitle("Visit details").navigationBarTitleDisplayMode(.inline).navigationBarBackButtonHidden(true).interactiveDismissDisabled()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { discard = true } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { if store.saveVisit(visit) { Task { if visit.reminders { await ReminderService.shared.requestAndSchedule(store: store) } else { await ReminderService.shared.schedule(store: store) } }; dismiss() } }.disabled(visit.catIDs.isEmpty || visit.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) }
            }
            .onChange(of: visit.kind) { old, new in if visit.title == old.rawValue { visit.title = new.rawValue } }
            .confirmationDialog("Discard visit changes?", isPresented: $discard, titleVisibility: .visible) { Button("Discard", role: .destructive) { dismiss() }; Button("Keep editing", role: .cancel) {} }
    }
}
struct VisitDetailView: View {
    @Environment(CareStore.self) private var store
    let visitID: UUID
    private var visit: VetVisit? { store.data.visits.first { $0.id == visitID } }
    var body: some View {
        if let visit {
            List {
                Section {
                    Label(visit.kind.rawValue, systemImage: "cross.case").font(.caption).foregroundStyle(.secondary)
                    Text(visit.title).font(.denTitle).foregroundStyle(DenTheme.accent)
                    Text(visit.date, format: .dateTime.weekday().day().month().hour().minute()).font(.headline)
                    Text(store.names(visit.catIDs)).foregroundStyle(.secondary)
                    if !visit.clinic.isEmpty { Label(visit.clinic, systemImage: "mappin.and.ellipse") }
                    if visit.completed || visit.cancelled { Label(visit.cancelled ? "Cancelled" : "Attended", systemImage: visit.cancelled ? "minus.circle" : "checkmark.circle") }
                }
                Section("Your questions") { Text(visit.questions.isEmpty ? "Add questions in Edit so they’re here when you need them." : visit.questions) }
                Section {
                    NavigationLink { VetPreparationView(initialCatID: visit.catIDs.count == 1 ? visit.catIDs.first : nil) } label: { Label("Prepare care notes", systemImage: "doc.text.magnifyingglass") }
                    NavigationLink { DocumentsView(catID: visit.catIDs.count == 1 ? visit.catIDs.first : nil, visitID: visit.id) } label: { Label("Visit documents", systemImage: "doc.text") }
                    NavigationLink(visit.completed ? "Edit visit outcome" : "Record what the vet said") { VisitEditor(visit: visit) }
                }
                if !visit.outcome.isEmpty { Section("What the vet said") { Text(visit.outcome).textSelection(.enabled) } }
                if visit.completed {
                    Section { NavigationLink("Plan the next visit") { VisitEditor(visit: VetVisit(catIDs: visit.catIDs, kind: .followup, title: "Follow-up", clinic: visit.clinic)) } }
                }
            }.scrollContentBackground(.hidden).background(DenTheme.background).navigationTitle("Vet visit").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .topBarTrailing) { NavigationLink("Edit") { VisitEditor(visit: visit) } } }
        }
    }
}
