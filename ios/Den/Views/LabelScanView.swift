import SwiftUI
import PhotosUI
import VisionKit
import UniformTypeIdentifiers
import AVFoundation

struct LabelScanView: View {
    @Environment(\.dismiss) private var dismiss
    let source: LabelSource
    let apply: (LabelProduct, String) -> Void
    @State private var photo: PhotosPickerItem?
    @State private var importing = false
    @State private var camera = false
    @State private var processing = false
    @State private var message: String?
    @State private var text = ""
    @State private var products: [LabelProduct] = []
    @State private var selected = 0
    @State private var draft = LabelProduct(name: "", detail: "", form: "", directions: "")
    @State private var confirmed = false
    @State private var task: Task<Void, Never>?
    var body: some View {
        NavigationStack {
            Form {
                if text.isEmpty { Section {
                    Text(source == .food ? "A little less typing." : "Start with what’s on the label.").font(.denTitle).foregroundStyle(DenTheme.accent)
                    Text(source == .prescription ? "Upload a prescription, then choose a medicine to review. Add each medicine as its own course." : "Photograph the name and details on the box, bottle, strip or label.").font(.denBody).foregroundStyle(.secondary)
                    Button("Scan with camera", systemImage: "camera") {
                        Task {
                            guard VNDocumentCameraViewController.isSupported else { message = "Camera scanning isn’t available here. Choose a photo or file."; return }
                            guard await AVCaptureDevice.requestAccess(for: .video) else { message = "Camera access is off. Enable it in Settings or choose a photo or file."; return }
                            camera = true
                        }
                    }
                    PhotosPicker(selection: $photo, matching: .images) { Label("Choose a photo", systemImage: "photo") }
                    Button(source == .prescription ? "Upload prescription · PDF or image" : "Upload label · PDF or image", systemImage: "doc.badge.plus") { importing = true }
                }.disabled(processing) }
                if processing { Section { ProgressView("Reading on your device…") } }
                if let message { Section { Text(message).font(.denBody).foregroundStyle(.secondary) } }
                if !text.isEmpty && !processing {
                    if products.count > 1 {
                        Section("Medicines found") {
                            Picker("Choose one to add", selection: $selected) {
                                ForEach(products.indices, id: \.self) { index in Text(products[index].name).tag(index) }
                            }
                        }
                    }
                    Section("Review details") {
                        TextField(source == .food ? "Food name / brand" : "Medicine name", text: $draft.name)
                        TextField(source == .food ? "Variety / life stage" : "Strength / concentration", text: $draft.detail)
                        TextField(source == .food ? "Food type" : "Form · tablet, liquid…", text: $draft.form)
                        if source == .prescription {
                            TextField("Prescribed amount per dose", text: $draft.amount)
                            TextField("Prescribed unit", text: $draft.unit)
                            TextField("Directions exactly as prescribed", text: $draft.directions, axis: .vertical).lineLimit(3...6)
                            Text("Only explicit prescription directions are prefilled. Check the patient, medicine, decimal points and units against the original.").font(.denCaption).foregroundStyle(.secondary)
                        }
                        Toggle("I checked these details against the source", isOn: $confirmed)
                    }
                    Section { Button("Scan again") { text = ""; products = []; confirmed = false } }
                    Section { DisclosureGroup("Recognized text") { Text(text).font(.denBody).textSelection(.enabled) } }
                }
                if text.isEmpty { Section { Text("Scans stay on your device.").font(.denCaption).foregroundStyle(.secondary) } }
            }.scrollContentBackground(.hidden).background(DenTheme.background)
                .navigationTitle(source.title).navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { task?.cancel(); dismiss() } } }
                .safeAreaInset(edge: .bottom) {
                    if !text.isEmpty && !processing { SheetActionBar { DenButton(title: "Use reviewed details", size: .large, expands: true, disabled: !confirmed || draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) { apply(draft, text); dismiss() } } }
                }
                .onChange(of: selected) { _, index in if products.indices.contains(index) { draft = products[index]; confirmed = false } }
                .onChange(of: draft.name) { _, _ in confirmed = false }
                .onChange(of: draft.detail) { _, _ in confirmed = false }
                .onChange(of: draft.form) { _, _ in confirmed = false }
                .onChange(of: draft.amount) { _, _ in confirmed = false }
                .onChange(of: draft.unit) { _, _ in confirmed = false }
                .onChange(of: draft.directions) { _, _ in confirmed = false }
                .onChange(of: photo) { _, item in
                    guard let item else { return }
                    task?.cancel()
                    task = Task {
                        processing = true; message = nil
                        do {
                            guard let bytes = try await item.loadTransferable(type: Data.self) else { throw LabelScanError.unreadable }
                            await read(bytes, isPDF: false)
                        } catch { processing = false; message = error.localizedDescription }
                        photo = nil
                    }
                }
                .fileImporter(isPresented: $importing, allowedContentTypes: [.pdf, .image]) { result in
                    do {
                        let url = try result.get()
                        let access = url.startAccessingSecurityScopedResource()
                        defer { if access { url.stopAccessingSecurityScopedResource() } }
                        guard (try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0) <= 25_000_000 else { throw LabelScanError.tooLarge }
                        let bytes = try Data(contentsOf: url)
                        start(bytes, isPDF: url.pathExtension.lowercased() == "pdf")
                    } catch { message = error.localizedDescription }
                }
                .sheet(isPresented: $camera) { LabelCamera { result in
                    camera = false
                    switch result {
                    case .success(let data): start(data, isPDF: true)
                    case .failure(let error): message = error.localizedDescription
                    }
                } }
                .onDisappear { task?.cancel() }
        }
    }
    private func start(_ bytes: Data, isPDF: Bool) {
        task?.cancel()
        task = Task { await read(bytes, isPDF: isPDF) }
    }
    private func read(_ bytes: Data, isPDF: Bool) async {
        processing = true; message = nil; confirmed = false; text = ""; products = []
        defer { processing = false }
        do {
            let result = try await LabelAnalysisService().analyze(data: bytes, isPDF: isPDF, source: source)
            try Task.checkCancellation()
            text = result.text; products = result.products; selected = 0
            draft = products.first ?? LabelProduct(name: "", detail: "", form: "", directions: "")
            message = result.message
        } catch is CancellationError {} catch { message = error.localizedDescription }
    }
}

private struct LabelCamera: UIViewControllerRepresentable {
    @Environment(\.dismiss) private var dismiss
    let finish: (Result<Data, Error>) -> Void
    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }
    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let controller = VNDocumentCameraViewController(); controller.delegate = context.coordinator; return controller
    }
    func updateUIViewController(_ controller: VNDocumentCameraViewController, context: Context) {}
    @MainActor final class Coordinator: NSObject, @preconcurrency VNDocumentCameraViewControllerDelegate {
        let parent: LabelCamera
        init(parent: LabelCamera) { self.parent = parent }
        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) { parent.dismiss() }
        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: Error) { parent.finish(.failure(error)) }
        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            guard scan.pageCount <= 6 else { parent.finish(.failure(LabelScanError.tooManyPages)); return }
            let data = NSMutableData()
            UIGraphicsBeginPDFContextToData(data, .zero, nil)
            for index in 0..<scan.pageCount {
                let image = scan.imageOfPage(at: index)
                let rect = CGRect(origin: .zero, size: image.size)
                UIGraphicsBeginPDFPageWithInfo(rect, nil); image.draw(in: rect)
            }
            UIGraphicsEndPDFContext()
            parent.finish(.success(data as Data))
        }
    }
}
