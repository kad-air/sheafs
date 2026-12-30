import Foundation
import Observation
import SheafsKit

/// What there is to read on the page (or spread) on screen.
struct PageContent: Equatable {
    var words = 0
    var pictures = 0
}

/// Turns the page when its time is up: as long as its words take at the reader's pace
/// (`PagePace`). Paused, it keeps how much of the page is still to read, whatever the pace, text
/// size or fold is when it goes on.
@Observable
final class AutoPageTurner {
    /// The page's time while it runs: for the line at the foot of the page.
    struct Countdown: Equatable {
        var ends: Date
        var total: TimeInterval
        func left(at now: Date) -> Double { min(max(ends.timeIntervalSince(now) / total, 0), 1) }
    }

    private(set) var countdown: Countdown?
    /// How much of the page is still to read, 0…1, while paused.
    @ObservationIgnored private(set) var left = 1.0
    @ObservationIgnored private var task: Task<Void, Never>?
    /// Coming back to a page nearly done, a moment to find the place.
    static let least: TimeInterval = 3

    /// Runs what is left of the page; `onTime` when it is up.
    func run(_ content: PageContent, wordsPerMinute: Double, at now: Date = .now, onTime: @escaping () -> Void) {
        pause(at: now)
        let total = PagePace.seconds(words: content.words, pictures: content.pictures, wordsPerMinute: wordsPerMinute)
        let rest = max(total * left, Self.least)
        countdown = Countdown(ends: now.addingTimeInterval(rest), total: total)
        print("[auto-turn] \(content.words) words, \(content.pictures) pictures: \(Int(rest.rounded())) of \(Int(total.rounded())) s")
        task = Task { [weak self] in
            try? await Task.sleep(for: .seconds(rest))
            guard !Task.isCancelled, let self else { return }
            newPage()
            onTime()
        }
    }

    func pause(at now: Date = .now) {
        task?.cancel()
        task = nil
        if let countdown { left = countdown.left(at: now) }
        countdown = nil
    }

    /// Another page: all of it is still to read.
    func newPage() {
        pause()
        left = 1
    }
}
