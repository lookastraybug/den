import SwiftUI

struct HealthIssuesView: View {
    @Environment(CareStore.self) private var store
    let cat: Cat
    var body: some View {
        List {
            Section {
                Text("A place for what you’re noticing.").font(.denTitle).foregroundStyle(DenTheme.accent)
                Text("Follow each concern from the first sign to the last update. Uncertain dates stay uncertain.").font(.subheadline).foregroundStyle(.secondary)
                NavigationLink { IssueEditor(issue: HealthIssue(catID: cat.id, title: "")) } label: { Label("Follow a new concern", systemImage: "plus") }
            }.listRowBackground(Color.clear)
            ForEach([IssueState.following, .resolved, .stopped], id: \.self) { state in
                let issues = store.issues(for: cat.id).filter { $0.state == state }
                if !issues.isEmpty {
                    Section(state.rawValue) {
                        ForEach(issues) { issue in
                            NavigationLink { IssueDetailView(issueID: issue.id) } label: {
                                VStack(alignment: .leading, spacing: DenRhythm.detail) {
                                    Text(issue.title).font(.headline)
                                    Text(issue.onsetLabel).font(.caption).foregroundStyle(.secondary)
                                }.padding(.vertical, DenRhythm.detail)
                            }
                        }
                    }
                }
            }
        }.scrollContentBackground(.hidden).background(DenTheme.background).navigationTitle("\(cat.name)’s health").navigationBarTitleDisplayMode(.inline)
    }
}

struct IssueEditor: View {
    @Environment(CareStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var issue: HealthIssue
    @State private var discard = false
    var body: some View {
        Form {
            Section("What are you noticing?") {
                TextField("e.g. Loose stool", text: $issue.title)
                Text("Use your own words. This is a concern you’re following, not a diagnosis.").font(.caption).foregroundStyle(.secondary)
            }
            Section("When did it start?") {
                Picker("How sure are you?", selection: $issue.timing) { ForEach(IssueTiming.allCases) { Text($0.rawValue).tag($0) } }
                if issue.timing != .unknown { DatePicker("First noticed", selection: $issue.onset, in: ...Date.now, displayedComponents: .date) }
            }
            Section("Keep the context") {
                TextField("What changed? Any vet advice?", text: $issue.notes, axis: .vertical).lineLimit(4...8)
                Toggle("Bring a daily check-in to Today", isOn: $issue.followUp)
                if store.data.healthIssues.contains(where: { $0.id == issue.id }) {
                    Picker("Following", selection: $issue.state) { ForEach(IssueState.allCases) { Text($0.rawValue).tag($0) } }
                    Text("Only choose Resolved when that reflects what you know. Stopping follow-up keeps the entire timeline.").font(.caption).foregroundStyle(.secondary)
                }
            }
        }.scrollContentBackground(.hidden).background(DenTheme.background).navigationTitle("Health concern").navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden(true).interactiveDismissDisabled()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { discard = true } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") {
                    issue.title = issue.title.trimmingCharacters(in: .whitespacesAndNewlines)
                    issue.endedAt = issue.state == .following ? nil : (issue.endedAt ?? .now)
                    if store.saveIssue(issue) { dismiss() }
                }.disabled(issue.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) }
            }
            .confirmationDialog("Discard these changes?", isPresented: $discard, titleVisibility: .visible) { Button("Discard", role: .destructive) { dismiss() }; Button("Keep editing", role: .cancel) {} }
    }
}

struct IssueDetailView: View {
    @Environment(CareStore.self) private var store
    let issueID: UUID
    private var issue: HealthIssue? { store.data.healthIssues.first { $0.id == issueID } }
    var body: some View {
        if let issue, let cat = store.data.cats.first(where: { $0.id == issue.catID }) {
            List {
                Section {
                    HStack(spacing: 14) { CatAvatar(cat: cat, size: 52); VStack(alignment: .leading, spacing: DenRhythm.detail) { Text(issue.title).font(.denTitle).foregroundStyle(DenTheme.accent); Text("\(cat.name) · \(issue.state.rawValue)").font(.subheadline).foregroundStyle(.secondary) } }
                    LabeledContent("First noticed", value: issue.onsetLabel)
                    if let ended = issue.endedAt { LabeledContent("Follow-up ended", value: ended.formatted(date: .abbreviated, time: .omitted)) }
                    if !issue.notes.isEmpty { Text(issue.notes).font(.subheadline) }
                }
                Section {
                    NavigationLink { CheckInView(cat: cat, issueID: issue.id) } label: { Label("Check in on \(cat.name)", systemImage: "heart") }
                    NavigationLink { QuickLogView(kind: .observation, issueID: issue.id) } label: { Label("Add an observation", systemImage: "text.bubble") }
                    NavigationLink { MedicationEditor(course: MedicationCourse(catID: cat.id, name: "", issueID: issue.id)) } label: { Label("Add prescribed care", systemImage: "pills") }
                    NavigationLink { DocumentsView(catID: cat.id, issueID: issue.id) } label: { Label("Documents & photos", systemImage: "doc.text") }
                    NavigationLink { VetPreparationView(initialCatID: cat.id) } label: { Label("Prepare for the vet", systemImage: "doc.text.magnifyingglass") }
                }
                let courses = store.data.medications.filter { $0.issueID == issue.id && !$0.archived }
                if !courses.isEmpty {
                    Section("Care for this concern") { ForEach(courses) { course in NavigationLink { MedicationDetailView(courseID: course.id) } label: { Label(course.name, systemImage: "pills") } } }
                }
                Section("Timeline") {
                    let records = store.issueRecords(issue)
                    ForEach(records) { record in NavigationLink { RecordDetailView(recordID: record.id) } label: { RecordRow(record: record) } }
                    if records.isEmpty { Text("Your observations will gather here.").foregroundStyle(.secondary) }
                }
                Section { Text("Only updates explicitly linked to this concern appear here. Other notes remain in \(cat.name)’s history.").font(.caption).foregroundStyle(.secondary) }
            }.scrollContentBackground(.hidden).background(DenTheme.background).navigationTitle("Health timeline").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .topBarTrailing) { NavigationLink("Edit") { IssueEditor(issue: issue) } } }
        } else { EmptyCareView(title: "Concern unavailable", detail: "Return to the cat’s health page.") }
    }
}
