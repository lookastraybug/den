import SwiftUI

struct FoodHistoryView: View {
    @Environment(CareStore.self) private var store
    var catID: UUID? = nil
    private var changes: [CareRecord] { store.records.filter { $0.kind == .dietChange && (catID == nil || $0.catIDs.contains(catID!)) } }
    var body: some View {
        List {
            Section {
                Text("Their food story.").font(.denTitle).foregroundStyle(DenTheme.accent)
                Text("Keep track of new foods, switches and transitions alongside care observations.").font(.denBody).foregroundStyle(.secondary)
                NavigationLink { FoodChangeEditor(catID: catID) } label: { Label("Add food / record a change", systemImage: "plus") }
            }
            Section("Food change history") {
                if changes.isEmpty { Text("No food changes recorded yet.").foregroundStyle(.secondary) }
                ForEach(changes) { record in
                    NavigationLink { RecordDetailView(recordID: record.id) } label: {
                        VStack(alignment: .leading, spacing: DenRhythm.related) {
                            RecordRow(record: record)
                            Text(record.details).font(.denCaption).foregroundStyle(.secondary).lineLimit(3)
                        }
                    }
                }
            }
        }.scrollContentBackground(.hidden).background(DenTheme.background).navigationTitle("Food & diet").navigationBarTitleDisplayMode(.inline)
    }
}

struct FoodChangeEditor: View {
    @Environment(CareStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    var catID: UUID? = nil
    @State private var cats: Set<UUID> = []
    @State private var name = ""
    @State private var detail = ""
    @State private var form = ""
    @State private var previous = ""
    @State private var change = "Introducing"
    @State private var date = Date()
    @State private var note = ""
    @State private var sourceText = ""
    @State private var scan: LabelSource?
    @State private var initialized = false
    @State private var discard = false
    @State private var reviewing = false
    @State private var more = false
    var body: some View {
        Group {
            if !reviewing {
                CareAddStart(kind: .food, title: "Something new on the menu?", subtitle: "Scan the packaging. We’ll fill in the little details.", scan: { scan = .food }, manual: { reviewing = true })
            } else {
                Form {
                    Section {
                        Text("What’s on the menu?").font(.denTitle).foregroundStyle(DenTheme.accent)
                        TextField("Food name", text: $name)
                    }
                    Section("For") {
                        ForEach(store.data.cats) { cat in
                            HStack(spacing: DenRhythm.related) {
                                CatAvatar(cat: cat, size: 36)
                                SelectionRow(title: cat.name, selected: cats.contains(cat.id)) {
                                    if cats.contains(cat.id) { cats.remove(cat.id) } else { cats.insert(cat.id) }
                                }
                            }
                        }
                    }
                    Section {
                        DisclosureGroup(isExpanded: $more) {
                            TextField("Variety / flavour", text: $detail)
                            TextField("Food type", text: $form)
                            Picker("Change", selection: $change) { ForEach(["Introducing", "Switching", "Transitioning", "Stopping"], id: \.self) { Text($0).tag($0) } }
                            if change == "Switching" || change == "Transitioning" { TextField("Previous food (if known)", text: $previous) }
                            DatePicker("Started", selection: $date, in: ...Date.now, displayedComponents: .date)
                            TextField("Anything to remember?", text: $note, axis: .vertical).lineLimit(2...4)
                            if !sourceText.isEmpty { DisclosureGroup("Scanned text") { Text(sourceText).font(.denBody).textSelection(.enabled) } }
                        } label: {
                            VStack(alignment: .leading, spacing: DenRhythm.detail) {
                                Text("A few more details").font(.denBody)
                                Text("\(change) · \(date.formatted(date: .abbreviated, time: .omitted))").font(.denCaption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }.scrollContentBackground(.hidden)
            }
        }.background(DenTheme.background).navigationTitle("Add food").navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden(true).interactiveDismissDisabled(reviewing)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { if name.isEmpty && note.isEmpty && sourceText.isEmpty { dismiss() } else { discard = true } } }
                if reviewing { ToolbarItem(placement: .topBarTrailing) { Button("Back") { reviewing = false } } }
            }
            .confirmationDialog("Discard this food change?", isPresented: $discard, titleVisibility: .visible) { Button("Discard", role: .destructive) { dismiss() }; Button("Keep editing", role: .cancel) {} }
            .safeAreaInset(edge: .bottom) { if reviewing { SheetActionBar { DenButton(title: "Add food", size: .large, expands: true, disabled: cats.isEmpty || name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) {
                let details = [detail, form, (change == "Switching" || change == "Transitioning") && !previous.isEmpty ? "From: \(previous)" : "", note].filter { !$0.isEmpty }.joined(separator: "\n")
                if store.add(CareRecord(occurredAt: date, kind: .dietChange, title: "\(change): \(name.trimmingCharacters(in: .whitespacesAndNewlines))", details: details, catIDs: Array(cats), originalText: sourceText.isEmpty ? nil : sourceText)) { dismiss() }
            } } } }
            .onAppear { guard !initialized else { return }; initialized = true; if let catID { cats = [catID] } }
            .sheet(item: $scan) { source in LabelScanView(source: source) { product, text in name = product.name; detail = product.detail; form = product.form; sourceText = text; reviewing = true } }
    }
}

/// Shared, focused entry for new food and medicine. Details follow the first choice.
struct CareAddStart: View {
    let kind: CareKind
    let title: String
    let subtitle: String
    let scan: () -> Void
    let manual: () -> Void
    var prescription: (() -> Void)? = nil
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DenRhythm.section) {
                CareSymbol(kind: kind).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: DenRhythm.related) {
                    Text(title).font(.denDisplay).foregroundStyle(DenTheme.accent)
                    Text(subtitle).font(.denBody).foregroundStyle(.secondary)
                }
                VStack(spacing: DenRhythm.related) {
                    DenButton(title: "Scan a label", icon: .scan, size: .large, expands: true, action: scan)
                    if let prescription { DenButton(title: "Use a prescription", hierarchy: .secondary, expands: true, action: prescription) }
                    DenButton(title: "Type a name instead", hierarchy: .quiet, action: manual)
                }
            }.denScreenInsets().padding(.top, DenRhythm.section)
        }
    }
}
