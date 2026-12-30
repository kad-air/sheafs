import AVFoundation
import Observation
import SheafsKit
import Speech
import os

/// Turns pages by voice: listens while a book is on screen and gives a turn for "next", "page",
/// "back"… (`SpokenPageTurns` decides what is a command and what is talk).
///
/// The recogniser is the system's dictation model through `SpeechAnalyzer`, which runs only on the
/// device and has no time limit. (`DictationTranscriber` and not `SpeechTranscriber`: it takes a
/// vocabulary to lean towards, and one-word commands need it.) Audio is neither kept nor sent, and
/// words that aren't commands are never logged.
@Observable
final class VoicePageTurner {
    enum Status: Equatable {
        case off, starting
        /// The system is fetching its speech model for the language, once.
        case downloading
        case listening
        case failed(String)
    }

    private(set) var status = Status.off

    @ObservationIgnored private var onTurn: ((PageTurnDirection) -> Void)?
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var pause: Task<Void, Never>?
    @ObservationIgnored private var observers: [any NSObjectProtocol] = []
    @ObservationIgnored private var spoken = SpokenPageTurns()
    @ObservationIgnored private var heardText = ""
    @ObservationIgnored private let log = Logger(subsystem: "io.sheafs.reader", category: "voice")

    /// How long after the last word an utterance is closed, so talk before a command doesn't make
    /// the command part of a sentence.
    private static let closesAfter: TimeInterval = 1.0

    struct Problem: LocalizedError {
        var errorDescription: String?
        static let microphone = Problem(errorDescription: "Sheafs can’t use the microphone. You can allow it in the Settings app.")
        static let noInput = Problem(errorDescription: "There’s no microphone to listen with.")
        static let unsupported = Problem(errorDescription: "This device can’t recognize speech on its own, so voice page turning isn’t available.")
        static let ended = Problem(errorDescription: "Listening stopped unexpectedly.")
    }

    static var microphoneIsDenied: Bool { AVAudioApplication.shared.recordPermission == .denied }
    static func askForMicrophone() async -> Bool { await AVAudioApplication.requestRecordPermission() }

    func start(onTurn: @escaping (PageTurnDirection) -> Void) {
        guard task == nil else { return }
        self.onTurn = onTurn
        status = .starting
        observe()
        task = Task { [weak self] in await self?.keepListening() }
    }

    func stop() {
        guard task != nil || status != .off else { return }
        task?.cancel()
        task = nil
        finish(.off)
    }

    private func finish(_ status: Status) {
        pause?.cancel()
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        ReaderAudioSession.end(.voice)
        self.status = status
        note("\(status)")
    }

    /// Listens until stopped; an analysis that breaks off is started again, a few times at most.
    private func keepListening() async {
        var failures = 0
        while !Task.isCancelled {
            let began = Date.now
            do {
                try await listen()
                throw Problem.ended
            } catch {
                // Stopped: `stop` has already tidied up, and a new start may own everything by now.
                guard !Task.isCancelled else { return }
                note("broke off: \(error)")
                failures = Date.now.timeIntervalSince(began) > 60 ? 1 : failures + 1
                let isFinal = error is Problem && (error as? Problem)?.errorDescription != Problem.ended.errorDescription
                if isFinal || failures > 3 {
                    task = nil
                    finish(.failed(error.localizedDescription))
                    return
                }
            }
            try? await Task.sleep(for: .seconds(failures))
        }
    }

    private func listen() async throws {
        let file = UserDefaults.standard.string(forKey: "SheafsVoiceFile")
        if file == nil {
            guard await Self.askForMicrophone() else { throw Problem.microphone }
            try Task.checkCancellation()
        }
        guard let locale = await Self.locale() else { throw Problem.unsupported }
        let transcriber = DictationTranscriber(locale: locale, contentHints: [], transcriptionOptions: [],
                                               reportingOptions: [.volatileResults, .frequentFinalization], attributeOptions: [])
        guard await AssetInventory.status(forModules: [transcriber]) != .unsupported else { throw Problem.unsupported }
        if let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
            try Task.checkCancellation()
            status = .downloading
            note("downloading the speech model for \(locale.identifier)")
            try await request.downloadAndInstall()
        }
        let converter = try await AnalyzerInputConverter.converter(compatibleWith: [transcriber])
        let analyzer = SpeechAnalyzer(modules: [transcriber],
                                      options: .init(priority: .userInitiated, modelRetention: .lingering))
        let context = AnalysisContext()
        context.contextualStrings[.general] = SpokenPageTurns.vocabulary
        try await analyzer.setContext(context)
        try Task.checkCancellation()

        try ReaderAudioSession.begin(.voice)
        let (inputs, continuation) = AsyncStream.makeStream(of: AnalyzerInput.self)
        let feed = MicrophoneFeed(converter: converter, continuation: continuation)
        let engine = AVAudioEngine()
        defer {
            engine.stop()
            continuation.finish()
            Task { await analyzer.cancelAndFinishNow() }
        }
        if let file {
            feed.play(file: URL(filePath: file))
        } else {
            let format = engine.inputNode.outputFormat(forBus: 0)
            // A tap on a node without a format is an exception, not an error.
            guard format.sampleRate > 0, format.channelCount > 0 else { throw Problem.noInput }
            feed.listen(to: engine.inputNode)
            engine.prepare()
            try engine.start()
        }
        spoken = SpokenPageTurns()
        heardText = ""
        try await analyzer.start(inputSequence: inputs)
        try Task.checkCancellation()
        status = .listening
        note("listening in \(locale.identifier)\(file == nil ? "" : " to a file")")
        for try await result in transcriber.results {
            try Task.checkCancellation()
            heard(result, by: analyzer)
        }
    }

    /// The commands are English words, so: the user's own English, else American.
    private static func locale() async -> Locale? {
        if Locale.current.language.languageCode == .english,
           let own = await DictationTranscriber.supportedLocale(equivalentTo: .current) { return own }
        return await DictationTranscriber.supportedLocale(equivalentTo: Locale(identifier: "en_US"))
    }

    private func heard(_ result: DictationTranscriber.Result, by analyzer: SpeechAnalyzer) {
        let text = String(result.text.characters)
#if DEBUG
        print("[voice] \(result.isFinal ? "final" : "so far") \(result.range.start.seconds)…\(result.range.end.seconds): \(text)")
#endif
        give(spoken.hear(text, from: result.range.start.seconds, to: result.range.end.seconds, isFinal: result.isFinal, at: Self.now))
        if result.isFinal {
            pause?.cancel()
            heardText = ""
            return
        }
        // The same words again don't put off acting on them.
        guard text != heardText else { return }
        heardText = text
        let end = result.range.end
        pause?.cancel()
        pause = Task { [weak self] in
            try? await Task.sleep(for: .seconds(SpokenPageTurns.settle))
            guard !Task.isCancelled, let self else { return }
            give(spoken.settled(at: Self.now))
            try? await Task.sleep(for: .seconds(Self.closesAfter - SpokenPageTurns.settle))
            guard !Task.isCancelled else { return }
            try? await analyzer.finalize(through: end)
        }
    }

    private static var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

    private func give(_ turns: [PageTurnDirection]) {
        for turn in turns {
            note("heard: \(turn)")
            onTurn?(turn)
        }
    }

    // MARK: The audio going away

    /// A call or Siri takes the microphone; a new route (headphones, the category changing) stops
    /// the engine. Both need a new engine: the input's format may be another one.
    private func observe() {
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { @Sendable [weak self] note in
            let type = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            guard type == AVAudioSession.InterruptionType.ended.rawValue else { return }
            MainActor.assumeIsolated { self?.restart("the interruption ended") }
        })
        observers.append(center.addObserver(forName: .AVAudioEngineConfigurationChange, object: nil, queue: .main) { @Sendable [weak self] _ in
            MainActor.assumeIsolated { self?.restart("the audio route changed") }
        })
    }

    private func restart(_ reason: String) {
        // While starting, the engine being built takes the new route anyway.
        guard let onTurn, status == .listening else { return }
        note("restarting: \(reason)")
        stop()
        start(onTurn: onTurn)
    }

    private func note(_ line: String) {
        print("[voice] \(line)")
        log.notice("\(line, privacy: .public)")
    }
}

/// Carries audio from the engine's own thread to the analyzer. `@unchecked`: the converter is used
/// by one producer at a time (the tap, or the file), and by nothing else.
nonisolated private final class MicrophoneFeed: @unchecked Sendable {
    private let converter: AnalyzerInputConverter
    private let continuation: AsyncStream<AnalyzerInput>.Continuation

    init(converter: AnalyzerInputConverter, continuation: AsyncStream<AnalyzerInput>.Continuation) {
        self.converter = converter
        self.continuation = continuation
    }

    /// In a nonisolated function, so the block isn't the main actor's: the engine calls it on a
    /// thread of its own and a main-actor closure would trap there.
    func listen(to input: AVAudioInputNode) {
        input.installTap(onBus: 0, bufferSize: 2048, format: input.outputFormat(forBus: 0)) { @Sendable [self] buffer, _ in
            // The converter may hold on to a buffer; the engine's own is reused.
            guard let copy = buffer.copy() as? AVAudioPCMBuffer else { return }
            take(copy)
        }
    }

    private func take(_ buffer: AVAudioPCMBuffer) {
        guard let inputs = try? converter.convert(buffer, at: nil) else { return }
        for input in inputs { continuation.yield(input) }
    }

    /// `-SheafsVoiceFile <audio file>`: the file at the speed it was spoken, then silence, in
    /// place of the microphone (a simulator run has nobody talking to it).
    func play(file url: URL) {
        Task.detached { [self] in
            guard let file = try? AVAudioFile(forReading: url) else {
                print("[voice] can't read \(url.path)")
                return
            }
            let format = file.processingFormat
            let tenth = AVAudioFrameCount(format.sampleRate / 10)
            var silences = 0
            while silences < 50 {
                guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: tenth) else { return }
                if file.framePosition < file.length {
                    guard (try? file.read(into: buffer, frameCount: tenth)) != nil else { return }
                } else {
                    // A new buffer's samples are zero.
                    buffer.frameLength = tenth
                    silences += 1
                }
                take(buffer)
                try? await Task.sleep(for: .milliseconds(100))
            }
        }
    }
}
