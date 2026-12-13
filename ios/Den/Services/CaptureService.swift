import Foundation
import FoundationModels
import Speech
import AVFoundation
import Observation
import AppIntents

@Generable
enum SuggestedKind { case food, litter, weight, observation, dietChange, medication }

@Generable
struct SuggestedRecord {
    @Guide(description: "Type of explicitly stated event; concerns and symptoms are observations, never diagnoses.")
    var kind: SuggestedKind
    @Guide(description: "Exact known cat names. Empty when cat is unknown. Never guess identity from pronouns.")
    var catNames: [String]
    var title: String
    @Guide(description: "Faithful factual detail, uncertainties and stated timing. Preserve the user's concern as a concern. Never invent doses, quantities, dates, or normal findings.")
    var detail: String
    @Guide(description: "A explicitly spoken numeric weight, or nil if no weight was stated.")
    var weight: Double?
}

@Generable
struct CaptureInterpretation {
    var records: [SuggestedRecord]
    @Guide(description: "A targeted question if important details are ambiguous, otherwise empty. Do not fill missing facts.")
    var clarification: String
}

@MainActor @Observable
final class VoiceRecorder {
    var transcript = ""
    var recording = false
    var error: String?
    private let engine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var tapInstalled = false
    private var recordingID = UUID()

    private nonisolated static func speechAuthorization() async -> SFSpeechRecognizerAuthorizationStatus {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { @Sendable status in
                continuation.resume(returning: status)
            }
        }
    }

    func start() async {
        guard !recording else { return }
        error = nil
        // Speech invokes this callback on an arbitrary queue. Keeping the callback
        // outside MainActor prevents Swift 6's executor check from aborting the app.
        let speech = await Self.speechAuthorization()
        guard speech == .authorized else { error = "Speech access is off. You can type an update instead, or enable Speech Recognition for den in Settings."; return }
        let microphone = await AVAudioApplication.requestRecordPermission()
        guard microphone else { error = "Microphone access is off. You can type instead or enable the microphone for den in Settings."; return }
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-IN")), recognizer.isAvailable, recognizer.supportsOnDeviceRecognition else {
            error = "On-device speech isn’t available here yet. Type your update instead."; return
        }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true, options: .notifyOthersOnDeactivation)
            let request = SFSpeechAudioBufferRecognitionRequest()
            request.requiresOnDeviceRecognition = true
            request.shouldReportPartialResults = true
            self.request = request
            let node = engine.inputNode
            let format = node.outputFormat(forBus: 0)
            guard format.sampleRate > 0 else { throw CocoaError(.featureUnsupported) }
            let sessionID = UUID()
            recordingID = sessionID
            try node.installAudioTap(onBus: 0, bufferSize: 1024, format: format) { @Sendable [weak self] buffer, _ in
                Task { @MainActor [weak self] in
                    guard let self, self.recordingID == sessionID, self.recording else { return }
                    self.request?.append(AVAudioPCMBuffer(copying: buffer))
                }
            }
            tapInstalled = true
            transcript = ""
            task = recognizer.recognitionTask(with: request) { @Sendable [weak self] result, error in
                let text = result?.bestTranscription.formattedString
                let finished = result?.isFinal ?? false
                let message = error?.localizedDescription
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    guard self.recordingID == sessionID else { return }
                    if let text { self.transcript = text }
                    if finished || message != nil { self.stop(); if let message, self.transcript.isEmpty { self.error = message } }
                }
            }
            engine.prepare(); try engine.start(); recording = true
        } catch { stop(); self.error = "Couldn’t start recording. \(error.localizedDescription)" }
    }
    func stop() {
        recordingID = UUID()
        engine.stop()
        if tapInstalled { engine.inputNode.removeTap(onBus: 0); tapInstalled = false }
        request?.endAudio(); task?.cancel(); task = nil; request = nil; recording = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}

struct CaptureCareIntent: AppIntent {
    static let title: LocalizedStringResource = "Capture a cat care update"
    static let description = IntentDescription("Open den to speak or type a care update.")
    static let openAppWhenRun = true
    func perform() async throws -> some IntentResult {
        await MainActor.run {
            UserDefaults.standard.set(true, forKey: "pendingCareCapture")
            NotificationCenter.default.post(name: .denCapture, object: nil)
        }
        return .result()
    }
}
struct DenShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: CaptureCareIntent(), phrases: ["Record care in \(.applicationName)", "Open capture in \(.applicationName)"], shortTitle: "Log cat care", systemImageName: "mic.fill")
    }
}
