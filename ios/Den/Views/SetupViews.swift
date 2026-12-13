import SwiftUI
import UserNotifications
import PhotosUI
import ImageIO

struct OnboardingView: View {
    @Environment(CareStore.self) private var store
    @State private var cats: [Cat] = []
    @State private var unit: WeightUnit = .kg
    @State private var step = 0
    @State private var routines: [Routine] = []
    @State private var enabled: Set<UUID> = []
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: DenRhythm.group) {
                        Text(step == 0 ? "First, your little family." : "Make care fit your day.").font(.denDisplay).foregroundStyle(DenTheme.accent)
                        Text(step == 0 ? "Names help keep every meal and little observation with the right cat." : "These are suggestions based on your household. Adjust the times and keep only what you need.").font(.subheadline).foregroundStyle(.secondary)
                    }.padding(.vertical, DenRhythm.related)
                }.listRowBackground(Color.clear)
                if step == 0 {
                    ForEach($cats) { $cat in
                        Section {
                            HStack(spacing: 14) { CatAvatar(cat: cat, size: 48); TextField("Cat’s name", text: $cat.name).textInputAutocapitalization(.words) }
                            DatePicker("Birthday", selection: $cat.birthday, in: ...Date.now, displayedComponents: .date)
                            if cats.count > 1 { Button("Remove cat", role: .destructive) { cats.removeAll { $0.id == cat.id } } }
                        }
                    }
                    Section {
                        Button("Add another cat", systemImage: "plus") { cats.append(Cat(name: "", birthday: .now, colorIndex: cats.count)) }
                        Picker("Weight unit", selection: $unit) { ForEach(WeightUnit.allCases) { Text($0.label).tag($0) } }
                    }
                } else {
                    ForEach($routines) { $routine in
                        Section {
                            Toggle(routine.title, isOn: Binding(get: { enabled.contains(routine.id) }, set: { on in if on { enabled.insert(routine.id) } else { enabled.remove(routine.id) } }))
                            if enabled.contains(routine.id) {
                                DatePicker("Time", selection: Binding(get: { Calendar.current.date(bySettingHour: routine.hour, minute: routine.minute, second: 0, of: .now) ?? .now }, set: { time in routine.hour = Calendar.current.component(.hour, from: time); routine.minute = Calendar.current.component(.minute, from: time) }), displayedComponents: .hourAndMinute)
                                ForEach(routine.steps) { care in Text(care.title).font(.subheadline).foregroundStyle(.secondary) }
                                    .onDelete { routine.steps.remove(atOffsets: $0) }
                            }
                        } footer: { if enabled.contains(routine.id) { Text("Swipe a step to remove it. Eating and supplements are always recorded separately.") } }
                    }
                    Section { Text("You can change this plan any time. Reminders are off until you choose to enable them.").font(.footnote).foregroundStyle(.secondary) }.listRowBackground(Color.clear)
                }
            }.scrollContentBackground(.hidden).background(DenTheme.background).navigationTitle("Welcome to den").navigationBarTitleDisplayMode(.inline)
                .safeAreaInset(edge: .bottom) { SheetActionBar {
                    Text("\(step + 1) of 2 · \(step == 0 ? "Your cats" : "Your care plan")").font(.caption).foregroundStyle(.secondary)
                    DenButton(title: step == 0 ? "Continue" : "Make yourselves at home", size: .large, expands: true, disabled: cats.isEmpty || cats.contains { $0.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } || (step == 1 && routines.contains { enabled.contains($0.id) && $0.steps.isEmpty })) {
                        if step == 0 {
                            cats = cats.map { cat in var copy = cat; copy.name = copy.name.trimmingCharacters(in: .whitespacesAndNewlines); return copy }
                            if routines.isEmpty { routines = CareStore.suggestedRoutines(cats: cats); enabled = Set(routines.map(\.id)) }
                            else { for i in routines.indices where routines[i].kind != .litter { routines[i].catIDs = cats.map(\.id) } }
                            step = 1
                        } else { _ = store.finishOnboarding(cats: cats, unit: unit, routines: routines.filter { enabled.contains($0.id) }) }
                    }.accessibilityIdentifier("finish-onboarding")
                } }
                .toolbar { if step == 1 { ToolbarItem(placement: .cancellationAction) { Button("Back") { step = 0 } } } }
        }.onAppear { if cats.isEmpty { cats = store.data.cats } }
    }
}

struct SettingsView: View {
    @Environment(CareStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @State private var notificationStatus: UNAuthorizationStatus?
    @State private var requestingNotifications = false
    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: DenRhythm.related) {
                    Text("At home in den.").font(.denDisplay).foregroundStyle(DenTheme.accent)
                    Text("Your cats, your rhythm, your preferences.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }.padding(.vertical, DenRhythm.related)
            }.listRowBackground(Color.clear).listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
            Section {
                ForEach(store.data.cats) { cat in
                    NavigationLink { CatEditor(cat: cat) } label: {
                        HStack(spacing: DenSpacing.sm) {
                            CatAvatar(cat: cat, size: 44)
                            VStack(alignment: .leading, spacing: DenRhythm.detail) {
                                Text(cat.name).font(.body.weight(.semibold))
                                Text("Edit name & birthday").font(.caption).foregroundStyle(.secondary)
                            }
                        }.padding(.vertical, 4)
                    }
                }
                NavigationLink { CatEditor(cat: Cat(name: "", birthday: .now, colorIndex: store.data.cats.count)) } label: { Label("Add a cat", systemImage: "plus.circle.fill").foregroundStyle(DenTheme.accent) }
            } header: { Text("Your cats") }
            .listRowBackground(DenTheme.surface)
            Section {
                Picker("Weight unit", selection: Binding(get: { store.data.unit }, set: { unit in _ = store.update { $0.unit = unit } })) {
                    ForEach(WeightUnit.allCases) { Text("\($0.label) (\($0.rawValue))").tag($0) }
                }
            } header: { Text("Preferences") } footer: { Text("Changes how weights are displayed. Your saved measurements stay the same.") }
            .listRowBackground(DenTheme.surface)
            Section {
                ForEach(store.data.routines) { routine in
                    NavigationLink { RoutineEditor(routine: routine) } label: {
                        HStack(spacing: DenSpacing.sm) {
                            CareSymbol(kind: routine.kind)
                            VStack(alignment: .leading, spacing: DenRhythm.detail) {
                                Text(routine.title).font(.body.weight(.medium))
                                Text("\(routine.repeatRule.rawValue.capitalized) · \(routineTime(routine))")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                            if routine.reminders { Image(systemName: "bell.fill").font(.caption).foregroundStyle(DenTheme.accent).accessibilityLabel("Reminders on") }
                        }.padding(.vertical, 4)
                    }
                }
                NavigationLink { RoutineEditor(routine: Routine(title: "", catIDs: store.data.cats.map(\.id), steps: [CareStep(title: "")])) } label: { Label("Create a routine", systemImage: "plus.circle.fill").foregroundStyle(DenTheme.accent) }
            } header: { Text("Care routines") } footer: { Text("Set times, care steps, and reminders for each routine.") }
            .listRowBackground(DenTheme.surface)
            Section {
                HStack(spacing: DenSpacing.sm) {
                    Image(systemName: notificationStatus == .denied ? "bell.slash" : "bell.badge")
                        .foregroundStyle(DenTheme.accent)
                    VStack(alignment: .leading, spacing: DenRhythm.detail) {
                        Text("Notifications").font(.body.weight(.medium))
                        Text(notificationDescription).font(.caption).foregroundStyle(.secondary)
                    }
                }.padding(.vertical, 4)
                if let notificationStatus {
                    if notificationStatus == .notDetermined {
                        Button(requestingNotifications ? "Enabling…" : "Enable notifications") {
                            requestingNotifications = true
                            Task {
                                await ReminderService.shared.requestAndSchedule(store: store)
                                await refreshNotificationStatus()
                                requestingNotifications = false
                            }
                        }.disabled(requestingNotifications)
                    } else {
                        Button("Open notification settings", systemImage: "arrow.up.right") {
                            if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                        }
                    }
                }
                Toggle(isOn: Binding(get: { store.data.followUpReminders }, set: { value in
                    guard store.update({ $0.followUpReminders = value }) else { return }
                    Task {
                        if value && notificationStatus == .notDetermined { await ReminderService.shared.requestAndSchedule(store: store) }
                        else { await ReminderService.shared.schedule(store: store) }
                        await refreshNotificationStatus()
                    }
                })) {
                    VStack(alignment: .leading, spacing: DenRhythm.detail) {
                        Text("Daily check-in")
                        Text("For health concerns you’re following").font(.caption).foregroundStyle(.secondary)
                    }
                }
                if store.data.followUpReminders {
                    DatePicker("Check-in time", selection: Binding(get: { Calendar.current.date(bySettingHour: store.data.followUpHour, minute: store.data.followUpMinute, second: 0, of: .now) ?? .now }, set: { date in
                        _ = store.update { $0.followUpHour = Calendar.current.component(.hour, from: date); $0.followUpMinute = Calendar.current.component(.minute, from: date) }
                        Task { await ReminderService.shared.schedule(store: store) }
                    }), displayedComponents: .hourAndMinute)
                }
            } header: { Text("Reminders") } footer: { Text("Routine reminders nudge you at the scheduled time, then 15 and 30 minutes later if care is still unrecorded.") }
            .listRowBackground(DenTheme.surface)
            Section {
                Label {
                    VStack(alignment: .leading, spacing: DenRhythm.detail) {
                        Text("Saved on this iPhone").font(.body.weight(.medium))
                        Text("Household sharing isn’t available yet.").font(.caption).foregroundStyle(.secondary)
                    }
                } icon: { Image(systemName: "iphone").foregroundStyle(DenTheme.accent) }
                ShareLink(item: VetSummary.text(store: store)) { Label("Export care summary", systemImage: "square.and.arrow.up") }
            } header: { Text("Your data") } footer: { Text("Share a text summary of care records. This is not a full backup of your photos and documents.") }
            .listRowBackground(DenTheme.surface)
        }.scrollContentBackground(.hidden).background(DenTheme.background)
            .navigationTitle("Settings").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .task { await refreshNotificationStatus() }
            .onChange(of: scenePhase) { _, phase in if phase == .active { Task { await refreshNotificationStatus() } } }
    }
    private var notificationDescription: String {
        switch notificationStatus {
        case .authorized: "Allowed on this iPhone"
        case .provisional: "Delivered quietly"
        case .ephemeral: "Temporarily allowed"
        case .denied: "Off in iPhone Settings. Reminders won’t arrive."
        case .notDetermined: "Enable to receive care reminders"
        case nil: "Checking permission…"
        @unknown default: "Manage in iPhone Settings"
        }
    }
    private func refreshNotificationStatus() async {
        notificationStatus = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }
    private func routineTime(_ routine: Routine) -> String {
        let date = Calendar.current.date(bySettingHour: routine.hour, minute: routine.minute, second: 0, of: .now) ?? .now
        return date.formatted(date: .omitted, time: .shortened)
    }
}

struct CatEditor: View {
    @Environment(CareStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var cat: Cat
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var loadingPhoto = false
    @State private var photoError: String?
    var body: some View {
        let photoLabel = loadingPhoto ? "Loading photo…" : cat.avatarPhoto == nil ? "Choose your own photo" : "Change photo"
        Form {
            Section {
                VStack(spacing: DenRhythm.group) {
                    CatAvatar(cat: cat, size: 104)
                    Text("Make their profile their own.").font(.subheadline).foregroundStyle(.secondary)
                }.frame(maxWidth: .infinity).padding(.vertical, DenRhythm.group)
                VStack(alignment: .leading, spacing: DenRhythm.related) {
                    Text("Picture shape").font(.subheadline.weight(.semibold))
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 64))], spacing: DenRhythm.related) {
                        ForEach(CatAvatarShape.allCases) { shape in
                            let selected = (cat.avatarShape ?? .circle) == shape
                            Button { cat.avatarShape = shape } label: {
                                VStack(spacing: 6) {
                                    CatAvatar(cat: shapePreview(shape), size: 48)
                                        .padding(6)
                                        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(selected ? DenTheme.accent : .clear, lineWidth: 2))
                                    Text(shape.label).font(.caption).foregroundStyle(.primary)
                                }.frame(maxWidth: .infinity)
                            }.buttonStyle(.plain)
                                .accessibilityLabel("\(shape.label) picture shape")
                                .accessibilityAddTraits(selected ? .isSelected : [])
                        }
                    }
                }.padding(.vertical, DenRhythm.related)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 64))], spacing: DenRhythm.group) {
                    ForEach(CatAvatar.presetNames.indices, id: \.self) { index in
                        let selected = cat.avatarPhoto == nil && (cat.avatarPreset ?? (cat.colorIndex.isMultiple(of: 2) ? 0 : 1)) == index
                        Button {
                            cat.avatarPreset = index
                            cat.avatarPhoto = nil
                            selectedPhoto = nil
                            photoError = nil
                        } label: {
                            VStack(spacing: 6) {
                                CatAvatar(cat: presetCat(index), size: 48)
                                    .padding(5)
                                    .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(selected ? DenTheme.accent : .clear, lineWidth: 2))
                                Text(CatAvatar.presetNames[index]).font(.caption).foregroundStyle(.primary)
                            }
                        }.buttonStyle(.plain).disabled(loadingPhoto)
                            .accessibilityLabel("\(CatAvatar.presetNames[index]) avatar")
                            .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }.padding(.vertical, DenRhythm.related)
                PhotosPicker(selection: $selectedPhoto, matching: .images) {
                    Label(photoLabel, systemImage: "photo.badge.plus")
                }.disabled(loadingPhoto)
                if cat.avatarPhoto != nil {
                    Button("Remove photo", role: .destructive) { cat.avatarPhoto = nil; selectedPhoto = nil }
                        .disabled(loadingPhoto)
                }
                if let photoError { Text(photoError).font(.footnote).foregroundStyle(.red) }
            } header: { Text("Avatar") } footer: { Text("Choose a shape, then a color or your own photo. Photos are centered inside your chosen shape. Changes apply when you save.") }
            .listRowBackground(DenTheme.surface)
            Section("Profile") {
                TextField("Name", text: $cat.name)
                DatePicker("Birthday", selection: $cat.birthday, in: ...Date.now, displayedComponents: .date)
            }
        }.scrollContentBackground(.hidden).background(DenTheme.background).navigationTitle(cat.name.isEmpty ? "New cat" : cat.name).navigationBarTitleDisplayMode(.inline)
            .task(id: selectedPhoto) {
                guard let selectedPhoto else { return }
                loadingPhoto = true
                photoError = nil
                defer { loadingPhoto = false }
                do {
                    guard let bytes = try await selectedPhoto.loadTransferable(type: Data.self),
                          let source = CGImageSourceCreateWithData(bytes as CFData, nil),
                          let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                            kCGImageSourceCreateThumbnailFromImageAlways: true,
                            kCGImageSourceCreateThumbnailWithTransform: true,
                            kCGImageSourceThumbnailMaxPixelSize: 512
                          ] as CFDictionary),
                          let jpeg = UIImage(cgImage: thumbnail).jpegData(compressionQuality: 0.85) else {
                        photoError = "This photo couldn’t be opened. Please choose another."
                        return
                    }
                    guard !Task.isCancelled else { return }
                    cat.avatarPhoto = jpeg
                } catch {
                    if !Task.isCancelled { photoError = "The photo couldn’t be loaded. Please try again." }
                }
            }
            .onAppear { if cat.issue.isEmpty && cat.issueTiming == nil { cat.issueTiming = .unknown } }
            .toolbar { ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    cat.name = cat.name.trimmingCharacters(in: .whitespacesAndNewlines)
                    if store.update({ data in
                        if let i = data.cats.firstIndex(where: { $0.id == cat.id }) {
                            let prior = data.cats[i]
                            if prior.issue != cat.issue {
                                if !prior.issue.isEmpty { data.records.append(CareRecord(kind: .observation, title: "Stopped following: \(prior.issue)", details: "First noticed: \(prior.issueOnsetDescription). Daily follow-up stopped; this does not confirm recovery.", catIDs: [cat.id])) }
                                if !cat.issue.isEmpty { data.records.append(CareRecord(kind: .observation, title: "Started following: \(cat.issue)", details: "First noticed: \(cat.issueOnsetDescription)", catIDs: [cat.id])) }
                            }
                            data.cats[i] = cat
                        } else { data.cats.append(cat) }
                    }) { dismiss() }
                }.disabled(cat.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || loadingPhoto)
            } }
    }
    private func presetCat(_ index: Int) -> Cat {
        var preview = cat
        preview.avatarPreset = index
        preview.avatarPhoto = nil
        return preview
    }
    private func shapePreview(_ shape: CatAvatarShape) -> Cat {
        var preview = cat
        preview.avatarShape = shape
        return preview
    }
}

struct RoutineEditor: View {
    @Environment(CareStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var routine: Routine
    @State private var time = Date()
    var body: some View {
        Form {
            Section("Routine") {
                TextField("Name", text: $routine.title)
                Picker("Care type", selection: $routine.kind) { ForEach([CareKind.food, .litter, .medication, .grooming, .appointment]) { Label($0.label, systemImage: $0.symbol).tag($0) } }
            }
            Section("For") {
                ForEach(store.data.cats) { cat in Toggle(cat.name, isOn: Binding(get: { routine.catIDs.contains(cat.id) }, set: { selected in if selected { routine.catIDs.append(cat.id) } else { routine.catIDs.removeAll { $0 == cat.id } } })) }
                if routine.catIDs.isEmpty { Text("Household task, such as cleaning litter boxes.").font(.caption).foregroundStyle(.secondary) }
            }
            Section("What happens") {
                ForEach($routine.steps) { $step in
                    VStack(alignment: .leading, spacing: DenRhythm.related) {
                        TextField("Care step", text: $step.title)
                        Picker("Records", selection: $step.category) {
                            Text("Unspecified").tag(CareKind?.none)
                            Text("Eating observed").tag(Optional(CareKind.food))
                            Text("Medication or supplement").tag(Optional(CareKind.medication))
                            Text("Litter cleaning").tag(Optional(CareKind.litter))
                            Text("Other care").tag(Optional(CareKind.grooming))
                        }.font(.caption)
                    }
                }
                    .onDelete { routine.steps.remove(atOffsets: $0) }
                Button("Add a step", systemImage: "plus") { routine.steps.append(CareStep(title: "")) }
            }
            Section("When") {
                DatePicker("Time", selection: $time, displayedComponents: .hourAndMinute)
                Picker("Repeat", selection: $routine.repeatRule) { ForEach(RepeatRule.allCases) { Text($0.rawValue.capitalized).tag($0) } }
                DatePicker("Starts", selection: $routine.startDate, displayedComponents: .date)
                Toggle("Remind me", isOn: $routine.reminders)
            }
            Section { Text("Records already saved keep their original details. New steps are added to the remaining care for the current occurrence.").font(.footnote).foregroundStyle(.secondary) }
        }.scrollContentBackground(.hidden).background(DenTheme.background).navigationTitle(routine.title.isEmpty ? "New care" : "Edit care").navigationBarTitleDisplayMode(.inline)
            .onAppear { time = Calendar.current.date(bySettingHour: routine.hour, minute: routine.minute, second: 0, of: .now) ?? .now }
            .toolbar { ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    routine.hour = Calendar.current.component(.hour, from: time); routine.minute = Calendar.current.component(.minute, from: time)
                    routine.title = routine.title.trimmingCharacters(in: .whitespacesAndNewlines)
                    if store.saveRoutine(routine) { Task { await ReminderService.shared.schedule(store: store) }; dismiss() }
                }.disabled(routine.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || routine.steps.isEmpty || routine.steps.contains { $0.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })
            } }
    }
}

struct RoutineCompletionView: View {
    @Environment(CareStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    let routine: Routine
    @State private var selected: Set<String> = []
    @State private var initial: Set<String> = []
    @State private var startingSelection: Set<String> = []
    @State private var editingCompletion = false
    @State private var wasSkipped = false
    @State private var occurrenceDate = Date()
    @State private var initialized = false
    @State private var discard = false
    private var hasEditedSelection: Bool { selected != startingSelection }
    private var added: Int { selected.subtracting(initial).count }
    private var removed: Int { initial.subtracting(selected).count }
    private var cats: [Cat] { store.data.cats.filter { routine.catIDs.contains($0.id) } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DenRhythm.group) {
                VStack(alignment: .leading, spacing: DenRhythm.related) {
                    if editingCompletion {
                        Text("\(routine.title) · \(occurrenceDate.formatted(date: .abbreviated, time: .omitted))")
                            .font(.denCaption).foregroundStyle(.secondary)
                    }
                    Text(wasSkipped ? "Skipped this time" : editingCompletion ? "What’s done?" : "Ready to mark as done")
                        .font(.denTitle).foregroundStyle(DenTheme.accent)
                    Text(wasSkipped ? "Reopen this routine to record care or change its completed items." : editingCompletion ? "Uncheck anything marked by mistake. Check anything you’ve completed." : "Uncheck anything you didn’t do.")
                        .font(.denBody).foregroundStyle(.secondary)
                    if editingCompletion && !wasSkipped {
                        HStack {
                            Text("\(selected.count) of \(routine.expectedKeys.count) done").font(.denCaption).foregroundStyle(.secondary)
                            Spacer()
                            DenButton(title: selected.isEmpty ? "Select all" : "Clear all", hierarchy: .quiet, size: .compact) {
                                selected = selected.isEmpty ? routine.expectedKeys : []
                            }
                        }
                    }
                }
                if !wasSkipped {
                ForEach(routine.steps) { step in
                    if routine.catIDs.isEmpty {
                        let key = "household/\(step.id.uuidString)"
                        SelectionRow(title: step.title,
                                     selected: selected.contains(key)) {
                            toggle(key)
                        }
                    } else {
                        VStack(alignment: .leading, spacing: DenRhythm.related) {
                            HStack(spacing: DenSpacing.xs) {
                                DenGlyph(icon: (step.effectiveCategory ?? routine.kind).denIcon,
                                         style: .utility, color: (step.effectiveCategory ?? routine.kind).denColors.ink)
                                Text(step.title).font(.denBodyStrong)
                            }
                            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: DenSpacing.xs), count: typeSize.isAccessibilitySize ? 1 : 2), spacing: DenRhythm.related) {
                                ForEach(cats) { cat in
                                    let key = "\(cat.id.uuidString)/\(step.id.uuidString)"
                                    DenCatChoice(cat: cat, selected: selected.contains(key),
                                                 context: step.title) {
                                        toggle(key)
                                    }
                                    .accessibilityIdentifier("care-choice-\(key)")
                                }
                            }
                        }
                        .denPanelInsets()
                        .denCard(DenTheme.surface, radius: DenRadius.lg)
                    }
                }
                }
            }.denScreenInsets()
        }
        .denPage().navigationTitle(editingCompletion ? "Edit completion" : routine.title).navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            SheetActionBar {
                if wasSkipped {
                    DenButton(title: "Reopen routine", size: .large, expands: true) {
                        if store.updateCompletion(routine, selected: initial, initial: initial, on: occurrenceDate, reopenSkipped: true) { dismiss() }
                    }
                } else {
                    if editingCompletion && hasEditedSelection {
                        Text([added > 0 ? "\(added) to mark done" : nil, removed > 0 ? "\(removed) to unmark" : nil].compactMap { $0 }.joined(separator: " · "))
                            .font(.denCaption).foregroundStyle(.secondary)
                    }
                    DenButton(title: editingCompletion ? "Save changes" : "Mark as done", size: .large, expands: true, disabled: editingCompletion ? !hasEditedSelection : selected.isEmpty) {
                        if store.updateCompletion(routine, selected: selected, initial: initial, on: occurrenceDate) { dismiss() }
                    }
                }
            }
        }
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { if hasEditedSelection { discard = true } else { dismiss() } } } }
        .interactiveDismissDisabled(hasEditedSelection)
        .confirmationDialog("Discard these selections?", isPresented: $discard, titleVisibility: .visible) {
            Button("Discard", role: .destructive) { dismiss() }
            Button("Keep editing", role: .cancel) {}
        }
        .sensoryFeedback(.selection, trigger: selected)
        .onAppear {
            guard !initialized else { return }
            initialized = true
            initial = store.completedKeys(routine, on: occurrenceDate)
            wasSkipped = store.isSkipped(routine, on: occurrenceDate)
            editingCompletion = !initial.isEmpty || wasSkipped
            selected = editingCompletion ? initial : routine.expectedKeys
            startingSelection = selected
        }
    }

    private func toggle(_ key: String) {
        if selected.contains(key) { selected.remove(key) } else { selected.insert(key) }
    }
}
