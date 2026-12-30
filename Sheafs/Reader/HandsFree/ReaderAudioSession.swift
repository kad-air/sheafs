import AVFoundation

/// The one audio session, shared by the reader's two users of it: the volume buttons (which need an
/// active session to see the volume) and voice page turning (which needs one that records).
/// Either can start or stop while the other is running, so neither sets the category or
/// deactivates the session by itself.
enum ReaderAudioSession {
    enum Use { case volumeButtons, voice }

    private(set) static var uses: Set<Use> = []
    /// The volume buttons': a new category can come with another volume, which is not a press.
    static var onCategoryChange: (() -> Void)?

    static func begin(_ use: Use) throws {
        uses.insert(use)
        do {
            try apply()
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            uses.remove(use)
            throw error
        }
    }

    static func end(_ use: Use) {
        guard uses.remove(use) != nil else { return }
        if uses.isEmpty {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        } else {
            try? apply()
        }
    }

    /// Other apps' audio keeps playing in both, over AirPods in full quality (A2DP) while the
    /// device's own microphone listens.
    private static func apply() throws {
        let session = AVAudioSession.sharedInstance()
        let records = uses.contains(.voice)
        let category: AVAudioSession.Category = records ? .playAndRecord : .playback
        guard session.category != category || !session.categoryOptions.contains(.mixWithOthers) else { return }
        try session.setCategory(category, mode: .default,
                                options: records ? [.mixWithOthers, .defaultToSpeaker, .allowBluetoothA2DP] : [.mixWithOthers])
        // Recording silences the app's haptics otherwise.
        if records { try? session.setAllowHapticsAndSystemSoundsDuringRecording(true) }
        onCategoryChange?()
    }
}
