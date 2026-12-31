import Observation
import SheafsKit
import SwiftUI

/// The reader's hands-free page turning: by voice, by a movement of the head with AirPods in, and on a
/// timer. Each has its own switch; all of them turn the page a tap on its edge would. Anything else
/// that should turn pages without a hand plugs in here: start and stop it in `apply`, and send its
/// turns to `turn`.
@Observable
final class HandsFree {
    /// What should be running now: the switches, while the reader can turn pages.
    struct Wanted: Equatable {
        var voice = false
        var tilt = false
        var headGesture = HeadGesture.chinRaise
        var tiltIsReversed = false
        var timer = false
        var wordsPerMinute = PagePace.standard
    }

    let voice = VoicePageTurner()
    let tilt = HeadTiltPageTurner()
    let timer = AutoPageTurner()

    /// The timer is for this reading only: a book opened next week shouldn't start turning by itself.
    var timerIsOn = false {
        didSet { if timerIsOn != oldValue { presence() } }
    }
    /// A line shown over the page for a few seconds.
    private(set) var hint: String?

    @ObservationIgnored private weak var proxy: PagerProxy?
    @ObservationIgnored private var wanted = Wanted()
    @ObservationIgnored private var hintTask: Task<Void, Never>?
    @ObservationIgnored private var pageTask: Task<Void, Never>?
    @ObservationIgnored private var tiltTask: Task<Void, Never>?
    @ObservationIgnored private var hasExplainedVoice = false
    @ObservationIgnored private var hasExplainedTilt = false
    @ObservationIgnored private var hasExplainedTimer = false
    @ObservationIgnored private var lastPresence = Date.now

    /// The timer gives up after this long with no touch, word or tilt: somebody asleep shouldn't
    /// wake at the end of the book with the screen still on.
    static let fallsAsleep: TimeInterval = 30 * 60
    /// With anything hands-free on, the screen stays on at least this long after a turn ("Keep
    /// screen awake" can be Off or 2 minutes, and nobody is touching the screen).
    static let awake: TimeInterval = 10 * 60

    func apply(_ new: Wanted, proxy: PagerProxy) {
        self.proxy = proxy
        let old = wanted
        wanted = new
        if new.voice != old.voice {
            if new.voice { voice.start { [weak self] in self?.turn($0) } } else { voice.stop() }
        }
        if new.tilt != old.tilt || (new.tilt && new.headGesture != old.headGesture) {
            tiltTask?.cancel()
            tilt.stop()
            if new.headGesture != old.headGesture { hasExplainedTilt = false }
            if new.tilt { startTilt() }
        }
        if new.timer != old.timer || (new.timer && new.wordsPerMinute != old.wordsPerMinute) {
            pageTask?.cancel()
            if new.timer {
                runTimer()
                if !hasExplainedTimer {
                    hasExplainedTimer = true
                    say("Pages turn by themselves. Tap the middle to pause.")
                }
            } else {
                timer.pause()
            }
        }
    }

    func stop() {
        if let proxy { apply(Wanted(), proxy: proxy) }
        hintTask?.cancel()
        hint = nil
    }

    /// The reader is there: a touch, a word, a tilt.
    func presence() { lastPresence = .now }

    /// The position moved, by whatever means. The pager may still be putting the page up.
    func pageChanged() {
        timer.newPage()
        pageTask?.cancel()
        guard wanted.timer else { return }
        pageTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(100))
            guard !Task.isCancelled else { return }
            self?.runTimer()
        }
    }

    private func turn(_ direction: PageTurnDirection) {
        presence()
        proxy?.turn(forward: direction == .next)
    }

    // MARK: Timer

    private func runTimer() {
        guard let content = proxy?.pageContent else {
            // The pager comes up a little after the book is ready.
            pageTask = Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(300))
                guard !Task.isCancelled else { return }
                self?.runTimer()
            }
            return
        }
        timer.run(content, wordsPerMinute: wanted.wordsPerMinute) { [weak self] in self?.timeIsUp() }
    }

    private func timeIsUp() {
        guard wanted.timer, let proxy else { return }
        guard Date.now.timeIntervalSince(lastPresence) < Self.fallsAsleep else {
            timerIsOn = false
            say("Still reading? The page timer has stopped.")
            return
        }
        // Text is selected: turning would throw the selection away.
        let isBusy = proxy.hasSelection
        if !isBusy { proxy.turn(forward: true) }
        // The new page calls `pageChanged`, which cancels this. If none comes, the book is over.
        pageTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled, let self else { return }
            if isBusy {
                timeIsUp()
            } else {
                timerIsOn = false
                say("That’s the last page. The page timer has stopped.")
            }
        }
    }

    // MARK: Hints

    private func startTilt() {
        tilt.start(wanted.headGesture) { [weak self] direction in
            guard let self else { return }
            turn(wanted.headGesture == .sidewaysTilt && wanted.tiltIsReversed ? direction.reversed : direction)
        }
        tiltTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled, let self, tilt.status == .waiting else { return }
            say("No head movement from AirPods yet. Are they in and connected?")
        }
    }

    func voiceChanged(_ status: VoicePageTurner.Status) {
        switch status {
        case .off, .starting: break
        case .downloading: say("Getting the speech model. This happens once.")
        case .listening:
            guard !hasExplainedVoice else { return }
            hasExplainedVoice = true
            say("Listening. Say “next” or “back”.")
        case .failed(let message): say(message)
        }
    }

    func tiltChanged(_ status: HeadTiltPageTurner.Status) {
        switch status {
        case .off, .waiting: break
        case .reading:
            guard !hasExplainedTilt else { return }
            hasExplainedTilt = true
            guard wanted.headGesture == .sidewaysTilt else {
                say("Raise your chin for next, tilt to a side for back.")
                return
            }
            say(wanted.tiltIsReversed ? "Tilt your head left for next, right for back." : "Tilt your head right for next, left for back.")
        case .failed(let message): say(message)
        }
    }

    private func say(_ text: String) {
        hintTask?.cancel()
        withAnimation { hint = text }
        AccessibilityNotification.Announcement(text).post()
        hintTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            withAnimation { self?.hint = nil }
        }
    }
}

/// Everything `ReaderView` needs of `HandsFree`, in one modifier.
struct HandsFreeReader: ViewModifier {
    let handsFree: HandsFree
    let wanted: HandsFree.Wanted
    let proxy: PagerProxy
    let location: ReadingLocation?
    let ink: Color
    @Binding var isPresented: Bool

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) { AutoTurnLine(timer: handsFree.timer, ink: ink) }
            .overlay(alignment: .top) {
                if let hint = handsFree.hint {
                    Text(hint)
                        .font(.footnote.weight(.medium))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .glassEffect(in: .capsule)
                        .padding(.horizontal, 24)
                        .padding(.top, 12)
                        .allowsHitTesting(false)
                        .transition(.opacity)
                }
            }
            .sheet(isPresented: $isPresented) {
                NavigationStack {
                    HandsFreeView(handsFree: handsFree, page: proxy.pageContent)
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) { Button("Done") { isPresented = false } }
                        }
                }
                .presentationDetents(Self.detents)
            }
            .onChange(of: wanted, initial: true) { _, new in handsFree.apply(new, proxy: proxy) }
            .onChange(of: location) { handsFree.pageChanged() }
            .onChange(of: handsFree.voice.status) { _, new in handsFree.voiceChanged(new) }
            .onChange(of: handsFree.tilt.status) { _, new in handsFree.tiltChanged(new) }
            .onDisappear { handsFree.stop() }
    }

    /// Half height first; the App Store shot (`-SheafsHandsFree demo`, DEBUG) shows all three switches.
    private static var detents: Set<PresentationDetent> {
#if DEBUG
        if UserDefaults.standard.string(forKey: "SheafsHandsFree") == "demo" { return [.large] }
#endif
        return [.medium, .large]
    }
}

/// A hairline along the foot of the screen that runs out as the page's time does.
private struct AutoTurnLine: View {
    let timer: AutoPageTurner
    let ink: Color

    var body: some View {
        if let countdown = timer.countdown {
            TimelineView(.periodic(from: .now, by: 0.25)) { context in
                GeometryReader { proxy in
                    ink.opacity(0.35)
                        .frame(width: proxy.size.width * countdown.left(at: context.date))
                }
            }
            .frame(height: 2)
            // Fills the screen first: a 2 pt view that ignores the safe area stays at its edge, above
            // the page number.
            .frame(maxHeight: .infinity, alignment: .bottom)
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}
