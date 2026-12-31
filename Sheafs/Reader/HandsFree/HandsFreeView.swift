import SheafsKit
import SwiftUI

/// The hands-free switches: a sheet over the reader (with the timer's own switch, which is for
/// this reading only), and a screen in Settings.
struct HandsFreeView: View {
    @Environment(ReaderSettings.self) private var settings
    /// The reader's; nil in Settings.
    var handsFree: HandsFree?
    /// What is on the page behind the sheet.
    var page: PageContent?
    @State private var microphoneIsDenied = VoicePageTurner.microphoneIsDenied
    @State private var motionIsDenied = HeadTiltPageTurner.isDenied

    var body: some View {
        @Bindable var settings = settings
        Form {
            Section {
                Toggle("Voice", systemImage: "waveform", isOn: $settings.voiceTurns)
            } footer: {
                if microphoneIsDenied {
                    Text("Sheafs can’t use the microphone. You can allow it in the Settings app, under Apps, Sheafs.")
                } else {
                    Text("Say “next” or “page” for the next page and “back” for the one before, in English. "
                        + "The microphone is on while a book is on screen. What it hears stays on this device and isn’t kept.")
                }
            }
            Section {
                Toggle("AirPods Head Movement", systemImage: "airpods.pro", isOn: $settings.tiltTurns)
                if settings.tiltTurns {
                    Picker("Next page", selection: $settings.headGesture) {
                        Text("Raise Chin").tag(HeadGesture.chinRaise)
                        Text("Tilt Sideways").tag(HeadGesture.sidewaysTilt)
                    }
                    if settings.headGesture == .sidewaysTilt {
                        Toggle("Swap left and right", isOn: $settings.tiltIsReversed)
                    }
                }
            } footer: {
                if motionIsDenied {
                    Text(HeadTiltPageTurner.denied)
                } else if settings.headGesture == .chinRaise {
                    Text("Raise your chin a little and bring it straight back for the next page. For the one before, tilt your head "
                        + "quickly to either side and back. Needs AirPods with motion sensors.")
                } else {
                    Text("Tilt your head quickly to the \(settings.tiltIsReversed ? "left" : "right") and back for the next page, "
                        + "to the \(settings.tiltIsReversed ? "right" : "left") for the one before. Needs AirPods with motion sensors.")
                }
            }
            Section {
                if let handsFree {
                    @Bindable var handsFree = handsFree
                    Toggle("Page Timer", systemImage: "timer", isOn: $handsFree.timerIsOn)
                }
                VStack(alignment: .leading) {
                    LabeledContent("Reading speed", value: "\(Int(settings.autoTurnWordsPerMinute)) words a minute")
                    Slider(value: $settings.autoTurnWordsPerMinute, in: PagePace.range, step: PagePace.step) {
                        Text("Reading speed")
                    } minimumValueLabel: {
                        Image(systemName: "tortoise")
                    } maximumValueLabel: {
                        Image(systemName: "hare")
                    }
                }
            } header: {
                if handsFree == nil { Text("Page Timer") }
            } footer: {
                Text(timerNote)
            }
        }
        .navigationTitle("Hands-Free")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: settings.voiceTurns) { _, isOn in
            guard isOn else { return }
            // Asked here, where the switch is, not later over the page.
            Task { microphoneIsDenied = await !VoicePageTurner.askForMicrophone() }
        }
    }

    private var timerNote: String {
        guard handsFree != nil else {
            return "Pages turn by themselves, each after the time its words take at this speed. Start the timer from Hands-Free in the reader’s menu."
        }
        let pages = "Pages turn by themselves, each after the time its words take. A tap in the middle pauses. The timer stops when you close the book."
        guard let page else { return pages }
        let seconds = PagePace.seconds(words: page.words, pictures: page.pictures, wordsPerMinute: settings.autoTurnWordsPerMinute)
        return "At this speed, what’s on screen now stays for \(Int(seconds.rounded())) seconds. " + pages
    }
}
