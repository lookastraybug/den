import SwiftUI
import PhotosUI

private struct CheckInDraft: Codable, Equatable {
    var step = 0
    var answers: [String: String] = [:]
    var note = ""
    var date = Date()
    var attachments: [String] = []
}

struct CheckInView: View {
    @Environment(CareStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    let cat: Cat
    let issueID: UUID?
    @AppStorage private var savedDraft: String
    @State private var draft = CheckInDraft()
    @State private var discard = false
    @State private var photo: PhotosPickerItem?
    @State private var loadingPhoto = false
    init(cat: Cat, issueID: UUID? = nil) {
        self.cat = cat
        self.issueID = issueID
        _savedDraft = AppStorage(wrappedValue: "", "den.checkInDraft.\(cat.id.uuidString).\(issueID?.uuidString ?? "general")")
    }
    private let questions: [(key: String, title: String, subtitle: String, options: [(String, String)])] = [
        ("Appetite", "How did %@ eat?", "Think about the meals you saw.", [("As usual", "fork.knife.circle"), ("Less than usual", "minus.circle"), ("Not at all", "xmark.circle")]),
        ("Energy", "How was %@’s energy?", "Compared with their usual self.", [("As usual", "sun.max"), ("Quieter", "moon.zzz"), ("More playful", "tennisball")]),
        ("Stool", "What did you notice?", "Only choose a stool type if you saw which cat it came from.", [("Solid", "circle.fill"), ("Soft", "circle.dotted"), ("Watery", "drop"), ("Mixed", "circle.lefthalf.filled")])
    ]
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DenRhythm.section) {
                identity
                if draft.step < 3 { question } else { review }
            }.denScreenInsets()
        }.id(draft.step).denPage().navigationTitle(draft.step == 3 ? "Review check-in" : "Daily check-in").navigationBarTitleDisplayMode(.inline).navigationBarBackButtonHidden(true)
            .safeAreaInset(edge: .bottom) { SheetActionBar {
                DenButton(title: draft.step == 3 ? "Save \(cat.name)’s check-in" : "Continue", size: .large, expands: true, disabled: loadingPhoto || (draft.step < 3 && draft.answers[questions[draft.step].key] == nil)) {
                    if draft.step < 3 { withAnimation(reduceMotion ? nil : .snappy) { draft.step += 1 } }
                    else {
                        let record = CareRecord(occurredAt: draft.date, kind: .checkIn, title: "\(cat.name)’s check-in", details: draft.note, catIDs: [cat.id], observations: draft.answers, attachments: draft.attachments, issueID: issueID)
                        if store.add(record) { savedDraft = ""; dismiss() }
                    }
                }
            } }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { if draft.answers.isEmpty { dismiss() } else { discard = true } } }
                if draft.step > 0 { ToolbarItem(placement: .topBarTrailing) { Button("Back") { withAnimation(reduceMotion ? nil : .snappy) { draft.step -= 1 } } } }
            }
            .interactiveDismissDisabled(!draft.answers.isEmpty)
            .confirmationDialog("Keep this check-in for later?", isPresented: $discard, titleVisibility: .visible) {
                Button("Keep draft & close") { persist(); dismiss() }
                Button("Discard check-in", role: .destructive) { savedDraft = ""; dismiss() }
                Button("Continue check-in", role: .cancel) {}
            }
            .onAppear { if let data = savedDraft.data(using: .utf8), let prior = try? JSONDecoder().decode(CheckInDraft.self, from: data) { draft = prior; draft.step = min(3, max(0, prior.step)) } }
            .onChange(of: draft) { _, _ in persist() }
            .sensoryFeedback(.selection, trigger: draft.answers)
            .onChange(of: photo) { _, item in
                Task { loadingPhoto = true; defer { loadingPhoto = false }; do { if let bytes = try await item?.loadTransferable(type: Data.self) { draft.attachments.append(try store.saveAttachment(bytes)) } } catch { store.errorMessage = "The photo wasn’t attached. \(error.localizedDescription)" } }
            }
    }
    private var identity: some View {
        VStack(alignment: .leading, spacing: DenRhythm.group) {
            HStack(spacing: 12) {
                CatAvatar(cat: cat, size: 48)
                VStack(alignment: .leading, spacing: DenRhythm.detail) {
                    Text(cat.name).font(.denBodyStrong)
                    Text(issueID.flatMap { id in store.data.healthIssues.first { $0.id == id } }.map { "Following \($0.title.lowercased())" } ?? "\(draft.date.formatted(date: .abbreviated, time: .omitted)) · how they’ve been").font(.denCaption).foregroundStyle(.secondary)
                }
                Spacer()
                Text(draft.step == 3 ? "Review" : "\(draft.step + 1) of 3").font(.denCaption).foregroundStyle(.secondary)
            }
            HStack(spacing: 5) { ForEach(0..<3) { index in Capsule().fill(index <= draft.step ? DenTheme.babyPink : DenTheme.care).frame(height: 3) } }.accessibilityLabel(draft.step == 3 ? "Review answers" : "Question \(draft.step + 1) of 3")
        }
    }
    private var question: some View {
        let q = questions[draft.step]
        return VStack(alignment: .leading, spacing: DenRhythm.group) {
            VStack(alignment: .leading, spacing: DenRhythm.related) {
                Text(q.key.uppercased()).font(.denCaption).tracking(1.2).foregroundStyle(.secondary)
                Text(String(format: q.title, cat.name)).font(.denDisplay).foregroundStyle(DenTheme.accent).tracking(-0.35)
                Text(q.subtitle).font(.denBody).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: DenSpacing.sm), count: typeSize.isAccessibilitySize ? 1 : 2), spacing: DenRhythm.group) {
                ForEach(Array(q.options.enumerated()), id: \.offset) { index, option in
                    let selected = draft.answers[q.key] == option.0
                    DenChoiceCard(title: option.0, symbol: option.1, color: [DenTheme.care, DenTheme.gold, DenTheme.lavender, DenTheme.peach][index], selected: selected) {
                        draft.answers[q.key] = option.0
                    }
                }
            }
            SelectionRow(title: "Didn’t observe", detail: "It’s okay not to know.", selected: draft.answers[q.key] == "Didn’t observe") { draft.answers[q.key] = "Didn’t observe" }
        }
    }
    private var review: some View {
        VStack(alignment: .leading, spacing: DenRhythm.group) {
            Text("Here’s what you noticed.").font(.denTitle).foregroundStyle(DenTheme.accent)
            VStack(spacing: 0) {
                ForEach(Array(questions.enumerated()), id: \.offset) { index, q in
                    Button { draft.step = index } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: DenRhythm.detail) { Text(q.key).font(.caption).foregroundStyle(.secondary); Text(draft.answers[q.key] ?? "Not observed").font(.headline) }
                            Spacer(); Image(systemName: "pencil").foregroundStyle(.secondary)
                        }.padding(.horizontal, DenSpacing.md).padding(.vertical, DenRhythm.related).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                    if index < 2 { Divider().padding(.horizontal, 17) }
                }
            }.denCard(DenTheme.surface, radius: DenRadius.lg)
            DatePicker("Observed", selection: $draft.date, in: ...Date.now).font(.denBody)
            TextField("Anything else? (optional)", text: $draft.note, axis: .vertical).lineLimit(3...6).padding(DenSpacing.md).denCard(DenTheme.surface, radius: DenRadius.md)
            PhotosPicker(selection: $photo, matching: .images) { Label("Add a photo", systemImage: "photo.badge.plus") }.disabled(loadingPhoto).frame(minHeight: 44)
            if loadingPhoto { ProgressView("Attaching…") }
            if !draft.attachments.isEmpty { Label("\(draft.attachments.count) photo attached", systemImage: "checkmark.circle.fill").font(.caption) }
            Text("Saved as observations, including what you didn’t see. This doesn’t mark a health issue as resolved.").font(.caption).foregroundStyle(.secondary)
        }
    }
    private func persist() {
        if let data = try? JSONEncoder().encode(draft), let text = String(data: data, encoding: .utf8) { savedDraft = text }
    }
}
