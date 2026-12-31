import AVFoundation
import Foundation
import SheafsKit
import Testing
@testable import Sheafs

/// The app's side of hands-free page turning; what counts as a command, a tilt or a page's time is
/// SheafsKit's (`HandsFreeRulesTests`).
@MainActor
struct HandsFreeTests {
    private let t0 = Date(timeIntervalSinceReferenceDate: 800_000_000)

    /// Settings from before the keys existed decode, with everything hands-free off.
    @Test func olderSettingsDecodeWithEverythingOff() throws {
        let saved = #"""
        {"theme":"sepia","font":"newYork","fontSize":23,"lineHeight":1.5,"margin":28,"justified":true,
         "hyphenate":false,"paragraphStyle":"indented","keepScreenAwake":false,"tapToTurn":false}
        """#
        let stored = try JSONDecoder().decode(ReaderSettings.Stored.self, from: Data(saved.utf8))
        #expect(stored.fontSize == 23)
        #expect(stored.voiceTurns == nil && stored.tiltTurns == nil && stored.tiltIsReversed == nil && stored.headGesture == nil)
        #expect(stored.autoTurnWordsPerMinute == nil)
    }

    /// Without these the app is killed the moment it listens or reads the AirPods.
    @Test func theAppSaysWhyItNeedsTheMicrophoneAndMotion() {
        for key in ["NSMicrophoneUsageDescription", "NSMotionUsageDescription"] {
            #expect((Bundle.main.object(forInfoDictionaryKey: key) as? String)?.isEmpty == false, "\(key)")
        }
    }

    /// Paused half way, half the page is left, at whatever pace it goes on.
    @Test func thePageTimerGoesOnWhereItPaused() throws {
        let timer = AutoPageTurner()
        let page = PageContent(words: 200)
        timer.run(page, wordsPerMinute: 200, at: t0) {}
        #expect(try #require(timer.countdown).ends == t0.addingTimeInterval(60))
        timer.pause(at: t0.addingTimeInterval(30))
        #expect(timer.countdown == nil)
        #expect(timer.left == 0.5)
        timer.run(page, wordsPerMinute: 100, at: t0.addingTimeInterval(500)) {}
        #expect(try #require(timer.countdown).ends == t0.addingTimeInterval(560), "half of two minutes")
        timer.newPage()
        #expect(timer.left == 1)
    }

    @Test func aPageNearlyDoneStillStaysAMoment() throws {
        let timer = AutoPageTurner()
        let page = PageContent(words: 200)
        timer.run(page, wordsPerMinute: 200, at: t0) {}
        timer.pause(at: t0.addingTimeInterval(59.5))
        timer.run(page, wordsPerMinute: 200, at: t0.addingTimeInterval(100)) {}
        #expect(try #require(timer.countdown).ends == t0.addingTimeInterval(100 + AutoPageTurner.least))
        timer.pause()
    }

    /// The volume buttons leaving must not take the session from the voice, nor its microphone.
    @Test func theAudioSessionKeepsRecordingWhileTheVoiceNeedsIt() throws {
        defer {
            ReaderAudioSession.end(.voice)
            ReaderAudioSession.end(.volumeButtons)
        }
        let session = AVAudioSession.sharedInstance()
        try ReaderAudioSession.begin(.volumeButtons)
        #expect(session.category == .playback)
        try ReaderAudioSession.begin(.voice)
        #expect(session.category == .playAndRecord)
        ReaderAudioSession.end(.volumeButtons)
        #expect(session.category == .playAndRecord)
        #expect(ReaderAudioSession.uses == [.voice])
        try ReaderAudioSession.begin(.volumeButtons)
        ReaderAudioSession.end(.voice)
        #expect(session.category == .playback, "the buttons alone don't hold the microphone")
    }
}
