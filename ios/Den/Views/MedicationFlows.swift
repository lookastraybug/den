import SwiftUI

struct MedicationsView: View {
    @Environment(CareStore.self) private var store
    let catID: UUID?
    private var courses: [MedicationCourse] { store.data.medications.filter { catID == nil || $0.catID == catID } }
    var body: some View {
        List {
            Section {
                Text("Know what was given, and when.").font(.denTitle).foregroundStyle(DenTheme.accent)
                Text("Keep prescribed instructions with each course. Supplements already in a routine can stay there.").font(.subheadline).foregroundStyle(.secondary)
                if let first = catID ?? store.data.cats.first?.id { NavigationLink { MedicationEditor(course: MedicationCourse(catID: first, name: "")) } label: { Label("Add medication", systemImage: "plus") } }
            }.listRowBackground(Color.clear)
            ForEach([false, true], id: \.self) { archived in
                let list = courses.filter { $0.archived == archived }
                if !list.isEmpty {
                    Section(archived ? "Past courses" : "Courses") {
                        ForEach(list) { course in NavigationLink { MedicationDetailView(courseID: course.id) } label: {
                            VStack(alignment: .leading, spacing: DenRhythm.detail) {
                                Text(course.name).font(.headline)
                                Text("\(store.names([course.catID])) · \(course.asNeeded ? "As prescribed, when needed" : "\(course.times.count) scheduled times")").font(.caption).foregroundStyle(.secondary)
                                if let end = course.endDate { Text("Through \(end.formatted(date: .abbreviated, time: .omitted))").font(.caption).foregroundStyle(.secondary) }
                            }.padding(.vertical, DenRhythm.detail)
                        } }
                    }
                }
            }
        }.scrollContentBackground(.hidden).background(DenTheme.background).navigationTitle("Medication").navigationBarTitleDisplayMode(.inline)
    }
}
struct MedicationEditor: View {
    @Environment(CareStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var course: MedicationCourse
    @State private var hasEnd = false
    @State private var end = Date()
    @State private var discard = false
    @State private var scan: LabelSource?
    @State private var initialized = false
    @State private var step = 0
    private var existing: Bool { store.data.medications.contains { $0.id == course.id } }
    private var doseValid: Bool { (course.doseAmount ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == (course.doseUnit ?? "").isEmpty }
    private var doseUnits: [String] {
        let form = (course.form ?? "").lowercased()
        let units = form.contains("tablet") ? ["tablet", "mg"] : form.contains("capsule") ? ["capsule", "mg"] : ["mL", "mg", "drop", "tablet", "capsule", "g"]
        let current = course.doseUnit ?? ""
        return current.isEmpty || units.contains(current) ? units : [current] + units
    }
    private var doseReady: Bool { doseValid && !course.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !course.instructions.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    private var scheduleReady: Bool { course.asNeeded || (!course.times.isEmpty && Set(course.times.map { $0.hour * 60 + $0.minute }).count == course.times.count) }
    var body: some View {
        Group {
            if step == 0 {
                CareAddStart(kind: .medication, title: "A little help with their care.", subtitle: "Start with the label or your vet’s prescription.", scan: { scan = .medication }, manual: { step = 1 }, prescription: { scan = .prescription })
            } else if step == 1 {
                Form {
                    Section {
                        Text("What are they taking?").font(.denTitle).foregroundStyle(DenTheme.accent)
                        TextField("Medicine name", text: $course.name)
                        Picker("For", selection: $course.catID) { ForEach(store.data.cats) { Text($0.name).tag($0.id) } }
                    }
                    Section("As prescribed") {
                        TextField("Dose & instructions from your vet", text: $course.instructions, axis: .vertical).lineLimit(3...6)
                        Text("Use the prescribed dose, not the strength printed on the pack.").font(.denCaption).foregroundStyle(.secondary)
                    }
                    Section {
                        DisclosureGroup("Medicine details") {
                            TextField("Strength / concentration", text: Binding(get: { course.labelDetail ?? "" }, set: { course.labelDetail = $0 }))
                            TextField("Form · tablet, liquid…", text: Binding(get: { course.form ?? "" }, set: { course.form = $0 }))
                            TextField("Amount per dose (optional)", text: Binding(get: { course.doseAmount ?? "" }, set: { course.doseAmount = $0 })).keyboardType(.numbersAndPunctuation)
                            Picker("Dose unit", selection: Binding(get: { course.doseUnit ?? "" }, set: { course.doseUnit = $0 })) {
                                Text("In instructions").tag("")
                                ForEach(doseUnits, id: \.self) { Text($0).tag($0) }
                            }
                            if !doseValid { Text("Enter both an amount and its unit, or leave both empty.").font(.denCaption) }
                            TextField("Prescribed by (optional)", text: $course.prescribedBy)
                            if let text = course.sourceText, !text.isEmpty { DisclosureGroup("Scanned text") { Text(text).textSelection(.enabled) } }
                        }
                        if !course.doseSummary.isEmpty { LabeledContent("Dose", value: course.doseSummary) }
                    }
                }.scrollContentBackground(.hidden)
            } else {
                Form {
                    Section {
                        Text("When do they need it?").font(.denTitle).foregroundStyle(DenTheme.accent)
                        Text("\(course.name) · \(store.names([course.catID]))").font(.denBody).foregroundStyle(.secondary)
                        Text(course.instructions).font(.denBody)
                    }
                    Section {
                        Toggle("Only when needed", isOn: $course.asNeeded)
                        if !course.asNeeded {
                            ForEach($course.times) { $slot in
                                DatePicker("Dose time", selection: Binding(get: { slot.date(on: .now) }, set: { slot.hour = Calendar.current.component(.hour, from: $0); slot.minute = Calendar.current.component(.minute, from: $0) }), displayedComponents: .hourAndMinute)
                            }.onDelete { course.times.remove(atOffsets: $0) }
                            Button("Add a time", systemImage: "plus") { course.times.append(DoseTime(hour: 20)) }
                            Toggle("Remind me", isOn: $course.reminders)
                        }
                    }
                    Section {
                        DisclosureGroup("Dates & other details") {
                            DatePicker("Starts", selection: $course.startDate, displayedComponents: .date)
                            Toggle("Has an end date", isOn: $hasEnd)
                            if hasEnd { DatePicker("Through", selection: $end, in: course.startDate..., displayedComponents: .date) }
                            Picker("Related concern", selection: $course.issueID) {
                                Text("None").tag(UUID?.none)
                                ForEach(store.issues(for: course.catID)) { Text($0.title).tag(Optional($0.id)) }
                            }
                            if existing { Toggle("Course ended · keep history", isOn: $course.archived) }
                        }
                        Text(hasEnd ? "\(course.startDate.formatted(date: .abbreviated, time: .omitted)) – \(end.formatted(date: .abbreviated, time: .omitted))" : "Starts \(course.startDate.formatted(date: .abbreviated, time: .omitted)) · no end date").font(.denCaption).foregroundStyle(.secondary)
                    }
                }.scrollContentBackground(.hidden)
            }
        }.background(DenTheme.background)
            .navigationTitle(step == 0 ? "Add medication" : step == 1 ? "Medicine & dose" : "Schedule")
            .navigationBarTitleDisplayMode(.inline).navigationBarBackButtonHidden(true).interactiveDismissDisabled(step > 0)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { if step == 0 { dismiss() } else { discard = true } } }
                if step > 1 || (step == 1 && !existing) { ToolbarItem(placement: .topBarTrailing) { Button("Back") { step -= 1 } } }
            }
            .safeAreaInset(edge: .bottom) {
                if step > 0 { SheetActionBar { DenButton(title: step == 1 ? "Continue" : existing ? "Save changes" : "Add medication", size: .large, expands: true, disabled: !doseReady || (step == 2 && !scheduleReady)) {
                    if step == 1 { step = 2 } else { save() }
                } } }
            }
            .onAppear { guard !initialized else { return }; initialized = true; hasEnd = course.endDate != nil; end = course.endDate ?? max(.now, course.startDate); if existing { step = 1 } }
            .sheet(item: $scan) { source in LabelScanView(source: source) { product, text in
                course.name = product.name; course.labelDetail = product.detail; course.form = product.form
                course.sourceText = text; course.doseAmount = product.amount; course.doseUnit = product.unit
                course.instructions = source == .prescription ? product.directions : ""
                step = 1
            } }
            .onChange(of: course.catID) { _, _ in course.issueID = nil }
            .onChange(of: course.startDate) { _, start in if end < start { end = start } }
            .confirmationDialog("Discard this medication setup?", isPresented: $discard, titleVisibility: .visible) { Button("Discard", role: .destructive) { dismiss() }; Button("Keep editing", role: .cancel) {} }
    }
    private func save() {
        course.name = course.name.trimmingCharacters(in: .whitespacesAndNewlines)
        course.endDate = hasEnd ? end : nil
        if store.saveMedication(course) {
            Task { if course.reminders { await ReminderService.shared.requestAndSchedule(store: store) } else { await ReminderService.shared.schedule(store: store) } }
            dismiss()
        }
    }
}
struct MedicationDetailView: View {
    @Environment(CareStore.self) private var store
    let courseID: UUID
    @State private var day = Date()
    private var course: MedicationCourse? { store.data.medications.first { $0.id == courseID } }
    var body: some View {
        if let course {
            List {
                Section {
                    Text(course.name).font(.denTitle).foregroundStyle(DenTheme.accent)
                    Text(store.names([course.catID])).foregroundStyle(.secondary)
                    if let detail = course.labelDetail, !detail.isEmpty { Text(detail).font(.subheadline) }
                    if let form = course.form, !form.isEmpty { Text(form).font(.caption).foregroundStyle(.secondary) }
                    if !course.doseSummary.isEmpty { LabeledContent("Dose", value: course.doseSummary) }
                    Text(course.instructions).font(.body)
                    if !course.prescribedBy.isEmpty { Text("Prescribed by \(course.prescribedBy)").font(.caption).foregroundStyle(.secondary) }
                    if course.archived { Label("Course ended · history kept", systemImage: "archivebox").font(.subheadline) }
                }
                Section("Record care") {
                    DatePicker("Care day", selection: $day, in: ...Date.now, displayedComponents: .date)
                    if course.scheduled(on: day) {
                        if course.asNeeded { NavigationLink("Record a dose given as prescribed") { DoseLogView(course: course, slot: nil, scheduledDay: day) } }
                        else {
                            ForEach(course.times.sorted { ($0.hour, $0.minute) < ($1.hour, $1.minute) }) { slot in
                                if let record = store.doseRecord(course, slot: slot, on: day) {
                                    NavigationLink { RecordDetailView(recordID: record.id) } label: { HStack { Text(slot.date(on: day), style: .time); Spacer(); Label(record.skipped ? "Skipped" : "Recorded", systemImage: record.skipped ? "minus.circle" : "checkmark.circle.fill") } }
                                } else {
                                    NavigationLink { DoseLogView(course: course, slot: slot, scheduledDay: day) } label: { HStack { Text(slot.date(on: day), style: .time); Spacer(); Text("Not recorded").foregroundStyle(.secondary) } }
                                }
                            }
                        }
                    } else { Text("This course is not active on this day.").foregroundStyle(.secondary) }
                }
                Section("Dose history") {
                    let records = store.records.filter { $0.medicationID == course.id }
                    if records.isEmpty { Text("No doses recorded yet.").foregroundStyle(.secondary) }
                    ForEach(records) { record in NavigationLink { RecordDetailView(recordID: record.id) } label: { RecordRow(record: record) } }
                }
            }.scrollContentBackground(.hidden).background(DenTheme.background).navigationTitle("Medication").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .topBarTrailing) { NavigationLink("Edit") { MedicationEditor(course: course) } } }
        }
    }
}
struct DoseLogView: View {
    @Environment(CareStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let course: MedicationCourse
    let slot: DoseTime?
    let scheduledDay: Date
    @State private var happened = Date()
    @State private var skipped = false
    @State private var confirmed = false
    @State private var note = ""
    var body: some View {
        Form {
            Section {
                Text(course.name).font(.denTitle).foregroundStyle(DenTheme.accent)
                Text("For \(store.names([course.catID]))").font(.headline)
                if !course.doseSummary.isEmpty { LabeledContent("Dose", value: course.doseSummary) }
                Text(course.instructions)
                if let slot { LabeledContent("Scheduled", value: slot.date(on: scheduledDay).formatted(date: .abbreviated, time: .shortened)) }
                if let last = store.records.first(where: { $0.medicationID == course.id && !$0.skipped }) { Label("Last given \(last.occurredAt.formatted(date: .abbreviated, time: .shortened)) · \(last.author)", systemImage: "clock").font(.subheadline).foregroundStyle(.secondary) }
            }
            Section {
                Picker("What happened?", selection: $skipped) { Text("Given").tag(false); if slot != nil { Text("Skipped").tag(true) } }.pickerStyle(.segmented)
                DatePicker(skipped ? "Recorded at" : "Given at", selection: $happened, in: ...Date.now)
                TextField(skipped ? "Reason (optional)" : "Anything to note?", text: $note, axis: .vertical).lineLimit(3...5)
                Toggle(skipped ? "I’m recording that this dose was skipped" : "I gave this medication as instructed", isOn: $confirmed)
            }
            Section { Text("If you’re unsure whether a dose was already given, check the history before recording. den will not suggest a catch-up dose.").font(.caption).foregroundStyle(.secondary) }
        }.scrollContentBackground(.hidden).background(DenTheme.background).navigationTitle("Record medication").navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) { SheetActionBar { DenButton(title: skipped ? "Record skipped dose" : "Record dose given", size: .large, expands: true, disabled: !confirmed) { if store.recordDose(course, slot: slot, scheduledDay: scheduledDay, happenedAt: happened, skipped: skipped, note: note) { dismiss() } } } }
            .onChange(of: skipped) { _, _ in confirmed = false }
    }
}
