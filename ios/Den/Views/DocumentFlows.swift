import SwiftUI
import QuickLook
import UniformTypeIdentifiers

struct DocumentsView: View {
    @Environment(CareStore.self) private var store
    var catID: UUID? = nil
    var issueID: UUID? = nil
    var visitID: UUID? = nil
    @State private var query = ""
    @State private var preview: URL?
    private var documents: [CareDocument] {
        store.data.documents.filter { doc in
            (catID == nil || doc.catIDs.contains(catID!)) && (issueID == nil || doc.issueID == issueID) && (visitID == nil || doc.visitID == visitID) && (query.isEmpty || "\(doc.title) \(doc.note)".localizedCaseInsensitiveContains(query))
        }.sorted { $0.date > $1.date }
    }
    var body: some View {
        List {
            Section {
                NavigationLink { DocumentImportView(catID: catID, issueID: issueID, visitID: visitID) } label: { Label("Add a document", systemImage: "doc.badge.plus") }
                Text("Reports, prescriptions, vaccination records and photos, with the context that makes them useful.").font(.subheadline).foregroundStyle(.secondary)
            }
            if documents.isEmpty { EmptyCareView(title: "Keep it all together.", detail: "Import a PDF or image from Files. Photos attached to observations stay with those updates.", symbol: "folder") }
            ForEach(documents) { doc in NavigationLink { DocumentDetailView(documentID: doc.id) } label: {
                VStack(alignment: .leading, spacing: DenRhythm.detail) { Text(doc.title).font(.headline); Text("\(doc.category.rawValue) · \(doc.date.formatted(date: .abbreviated, time: .omitted))").font(.caption).foregroundStyle(.secondary) }.padding(.vertical, DenRhythm.detail)
            } }
            let legacy = store.records.filter { !$0.attachments.isEmpty && (catID == nil || $0.catIDs.contains(catID!)) && (issueID == nil || $0.issueID == issueID) && (visitID == nil || $0.visitID == visitID) }
            if !legacy.isEmpty {
                Section("Attachments on care updates") {
                    ForEach(legacy) { record in NavigationLink { RecordDetailView(recordID: record.id) } label: { RecordRow(record: record) } }
                }
            }
        }.scrollContentBackground(.hidden).background(DenTheme.background).navigationTitle("Documents").navigationBarTitleDisplayMode(.inline).searchable(text: $query, prompt: "Find a document")
    }
}
struct DocumentImportView: View {
    @Environment(CareStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let catID: UUID?
    let issueID: UUID?
    let visitID: UUID?
    @State private var title = ""
    @State private var cats: Set<UUID> = []
    @State private var category: DocumentCategory = .report
    @State private var date = Date()
    @State private var note = ""
    @State private var importing = false
    @State private var filename: String?
    @State private var originalFilename = ""
    var body: some View {
        Form {
            Section {
                Button(filename == nil ? "Choose PDF or image" : "Choose a different file", systemImage: "folder") { importing = true }
                if filename != nil { Label(originalFilename, systemImage: "checkmark.circle").font(.subheadline) }
            }
            Section("Make it easy to find") {
                TextField("Document name", text: $title)
                Picker("Type", selection: $category) { ForEach(DocumentCategory.allCases) { Text($0.rawValue).tag($0) } }
                DatePicker("Document date", selection: $date, in: ...Date.now, displayedComponents: .date)
                ForEach(store.data.cats) { cat in Toggle(cat.name, isOn: Binding(get: { cats.contains(cat.id) }, set: { on in if on { cats.insert(cat.id) } else { cats.remove(cat.id) } })) }
                if cats.isEmpty { Text("Saved as a household document.").font(.caption).foregroundStyle(.secondary) }
                TextField("A note for later (optional)", text: $note, axis: .vertical).lineLimit(3...6)
            }
        }.scrollContentBackground(.hidden).background(DenTheme.background).navigationTitle("Add document").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Save") {
                guard let filename else { return }
                let doc = CareDocument(title: title, catIDs: Array(cats), category: category, date: date, filename: filename, originalFilename: originalFilename, issueID: issueID, visitID: visitID, note: note)
                if store.saveDocument(doc) { dismiss() }
            }.disabled(filename == nil || title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) } }
            .onAppear { if let catID { cats = [catID] } }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.pdf, .image]) { result in
                do {
                    let url = try result.get(); let access = url.startAccessingSecurityScopedResource(); defer { if access { url.stopAccessingSecurityScopedResource() } }
                    let values = try url.resourceValues(forKeys: [.fileSizeKey])
                    guard (values.fileSize ?? 0) <= 25_000_000 else { store.errorMessage = "Choose a file smaller than 25 MB."; return }
                    filename = try store.saveAttachment(Data(contentsOf: url), ext: url.pathExtension.isEmpty ? "pdf" : url.pathExtension)
                    originalFilename = url.lastPathComponent
                    if title.isEmpty { title = url.deletingPathExtension().lastPathComponent }
                } catch { store.errorMessage = "The file wasn’t added. \(error.localizedDescription)" }
            }
    }
}
struct DocumentDetailView: View {
    @Environment(CareStore.self) private var store
    let documentID: UUID
    @State private var preview: URL?
    var body: some View {
        if let doc = store.data.documents.first(where: { $0.id == documentID }) {
            List {
                Section {
                    Text(doc.title).font(.denTitle).foregroundStyle(DenTheme.accent)
                    LabeledContent("Type", value: doc.category.rawValue)
                    LabeledContent("Date", value: doc.date.formatted(date: .abbreviated, time: .omitted))
                    Text(doc.catIDs.isEmpty ? "Household document" : store.names(doc.catIDs)).foregroundStyle(.secondary)
                    if !doc.note.isEmpty { Text(doc.note) }
                }
                Section {
                    Button("Open document", systemImage: "doc.text.magnifyingglass") { preview = store.attachmentURL(doc.filename) }
                    ShareLink(item: store.attachmentURL(doc.filename)) { Label("Share file", systemImage: "square.and.arrow.up") }
                }
                if let id = doc.issueID { NavigationLink("Related concern") { IssueDetailView(issueID: id) } }
                if let id = doc.visitID { NavigationLink("Related visit") { VisitDetailView(visitID: id) } }
            }.scrollContentBackground(.hidden).background(DenTheme.background).navigationTitle("Document").navigationBarTitleDisplayMode(.inline).quickLookPreview($preview)
        }
    }
}
