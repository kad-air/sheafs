import AVFoundation
import PhotosUI
import SheafsKit
import SwiftUI
import os

/// Find My Page for one open book: reads the text of a camera frame or a photo of the printed book
/// (`PhotoText`) and looks it up in this one (`PageFinder`, whose index is built once, off the main
/// actor, when the sheet first opens). Lives as long as the reader. Everything stays on the device.
@Observable
final class FindPageModel: Identifiable {
    enum Status: Equatable {
        /// Pointing the camera; what the last frames held.
        case looking(Sight)
        case readingPhoto
        /// Several places fit: the reader picks.
        case choices([PageMatch])
        case photoFailed(String)
    }

    enum Sight: Equatable {
        case nothing, notInBook, unclear
    }

    enum CameraState: Equatable {
        case starting, on, denied, missing
    }

    let session: BookSession
    private(set) var status = Status.looking(.nothing)
    private(set) var cameraState = CameraState.starting
    private(set) var camera: PageCamera?
    /// The place, once settled; the reader goes there and closes the sheet.
    private(set) var found: PageMatch?
    /// The photo picker is up: the camera behind it must not find anything.
    var isPickingPhoto = false

    @ObservationIgnored private var finder: Task<PageFinder, Never>?
    @ObservationIgnored private var photo: Task<Void, Never>?
    private let log = Logger(subsystem: "io.sheafs.reader", category: "find-page")

    init(session: BookSession) {
        self.session = session
    }

    /// A fresh start, each time the sheet opens.
    func begin() {
        photo?.cancel()
        found = nil
        isPickingPhoto = false
        status = .looking(.nothing)
        if finder == nil {
            let chapters = session.chapters
            finder = Task.detached(priority: .userInitiated) { PageFinder(chapters: chapters) }
        }
    }

    func end() {
        photo?.cancel()
    }

    // MARK: Camera

    /// Runs the camera and reads its frames until the page is found or the sheet closes (which
    /// cancels it).
    func scan() async {
        guard let device = PageCamera.backCamera else {
            cameraState = .missing
            return
        }
        guard await AVCaptureDevice.requestAccess(for: .video) else {
            cameraState = .denied
            return
        }
        guard !Task.isCancelled, let finder else { return }
        let camera = self.camera ?? PageCamera(device: device)
        self.camera = camera
        cameraState = .on
        camera.start()
        defer { camera.stop() }
        let index = await finder.value

        // A page lying flat on a table can come out sideways: with hardly a word read, try the next turn.
        let turns: [CGImagePropertyOrientation] = [.up, .right, .left, .down]
        var turn = 0
        var last: PageMatch?
        var misses = 0
        while !Task.isCancelled, found == nil {
            guard isLooking, !isPickingPhoto, let frame = camera.takeFrame() else {
                try? await Task.sleep(for: .milliseconds(60))
                continue
            }
            let lines = (try? await PhotoText.lines(in: frame, orientation: turns[turn], language: session.book.language)) ?? []
            let result = await Self.find(lines, in: index)
            guard !Task.isCancelled, isLooking, !isPickingPhoto else { continue }
            switch result {
            case .found(let match):
                misses = 0
                // Two frames running must agree: the first may have caught only the foot of the page
                // as the camera came over it.
                if let last, last.spineIndex == match.spineIndex, abs(last.opening.lowerBound - match.opening.lowerBound) < 60 {
                    settle(match, from: "camera")
                }
                last = match
            case .tooLittleText:
                last = nil
                turn = (turn + 1) % turns.count
                miss(.nothing, &misses)
            case .notFound:
                last = nil
                miss(.notInBook, &misses)
            case .unsure:
                last = nil
                miss(.unclear, &misses)
            }
        }
    }

    private var isLooking: Bool {
        if case .looking = status { true } else { false }
    }

    /// One blurred frame says nothing; several running do.
    private func miss(_ sight: Sight, _ misses: inout Int) {
        misses += 1
        if misses >= 5, status != .looking(sight) { status = .looking(sight) }
    }

    // MARK: Photo

    /// Reads a photo the reader chose.
    func read(photo load: @escaping @Sendable () async throws -> Data?) {
        photo?.cancel()
        status = .readingPhoto
        photo = Task {
            guard let finder else { return }
            let image = await Task.detached(priority: .userInitiated) { () -> CGImage? in
                guard let data = try? await load() else { return nil }
                return ImageUtilities.downsampled(data, maxPixelSize: 3600)?.cgImage
            }.value
            guard !Task.isCancelled else { return }
            guard let image else {
                status = .photoFailed("The photo couldn’t be opened.")
                return
            }
            let index = await finder.value
            var best = PageFindResult.tooLittleText
            // Upright first; a photo taken over a table may be stored sideways.
            for orientation in [CGImagePropertyOrientation.up, .right, .left, .down] {
                let lines = (try? await PhotoText.lines(in: image, orientation: orientation, language: session.book.language)) ?? []
                let result = await Self.find(lines, in: index)
                guard !Task.isCancelled else { return }
                print("[find-page] photo \(image.width)x\(image.height) orientation \(orientation.rawValue): \(lines.count) lines, \(result)")
                if case .found(let match) = result {
                    settle(match, from: "photo")
                    return
                }
                if Self.rank(result) > Self.rank(best) { best = result }
            }
            switch best {
            case .unsure(let matches): status = .choices(matches)
            case .tooLittleText: status = .photoFailed("There’s too little text in the photo to look for. Try one that shows a whole page.")
            case .notFound, .found: status = .photoFailed("The text in the photo wasn’t found in this book. Try a sharper photo, or another page.")
            }
        }
    }

    func choose(_ match: PageMatch) { settle(match, from: "choice") }

    func lookAgain() { status = .looking(.nothing) }

    private static func rank(_ result: PageFindResult) -> Int {
        switch result {
        case .tooLittleText: 0
        case .notFound: 1
        case .unsure: 2
        case .found: 3
        }
    }

    // MARK: Looking up

    @concurrent
    nonisolated static func find(_ lines: [PhotoLine], in finder: PageFinder) async -> PageFindResult {
        finder.find(columns: PageColumns.columns(of: lines))
    }

    private func settle(_ match: PageMatch, from source: String) {
        guard found == nil else { return }
        let note = "[find-page] \(source): \(match.spineIndex):\(match.opening.lowerBound), \(match.evidence) runs"
        print(note)
        log.info("\(note, privacy: .public)")
        found = match
    }

    /// What a choice shows: where it is, and its first words.
    func description(of match: PageMatch) -> (place: String, words: String) {
        let location = ReadingLocation(spineIndex: match.spineIndex, textOffset: match.opening.lowerBound)
        let place = [session.chapterTitle(for: match.spineIndex), session.folio(at: location).map { "Page \($0)" }]
            .compactMap(\.self).joined(separator: " · ")
        return (place, session.chapters[match.spineIndex].displayText(in: match.opening) + "…")
    }
}

/// The Find My Page sheet: the camera over a page of the printed book, or a photo of one.
struct FindPageView: View {
    @Bindable var model: FindPageModel
    var onFind: (PageMatch) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var picked: PhotosPickerItem?

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Find My Page")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                    }
                    ToolbarItem(placement: .primaryAction) {
                        Button("Choose Photo", systemImage: "photo.on.rectangle") { model.isPickingPhoto = true }
                    }
                }
        }
        .photosPicker(isPresented: $model.isPickingPhoto, selection: $picked, matching: .images)
        .onChange(of: picked) { _, item in
            guard let item else { return }
            picked = nil
            model.read { try await item.loadTransferable(type: Data.self) }
        }
        .onChange(of: model.found, initial: true) { _, match in
            if let match { onFind(match) }
        }
        .task { await model.scan() }
        .onDisappear { model.end() }
    }

    @ViewBuilder
    private var content: some View {
        switch model.status {
        case .looking(let sight):
            looking(sight)
        case .readingPhoto:
            ProgressView("Looking for the page…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .choices(let matches):
            choices(matches)
        case .photoFailed(let reason):
            ContentUnavailableView {
                Label("Page Not Found", systemImage: "text.page.badge.magnifyingglass")
            } description: {
                Text(reason)
            } actions: {
                Button("Choose Another Photo") { model.isPickingPhoto = true }
                    .buttonStyle(.borderedProminent)
                if model.cameraState == .on {
                    Button("Use the Camera") { model.lookAgain() }
                }
            }
        }
    }

    @ViewBuilder
    private func looking(_ sight: FindPageModel.Sight) -> some View {
        switch model.cameraState {
        case .starting:
            Color.black.ignoresSafeArea(edges: .bottom)
        case .on:
            if let camera = model.camera {
                CameraPreview(camera: camera)
                    .ignoresSafeArea(edges: .bottom)
                    .accessibilityLabel("Camera")
                    .overlay(alignment: .bottom) {
                        Text(hint(sight))
                            .font(.subheadline)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 12)
                            .glassEffect(in: .rect(cornerRadius: 20))
                            .padding(20)
                    }
            }
        case .denied:
            ContentUnavailableView {
                Label("Camera Access Is Off", systemImage: "camera")
            } description: {
                Text("Turn it on in Settings to point it at your printed book, or choose a photo of the page.")
            } actions: {
                Button("Choose Photo") { model.isPickingPhoto = true }
                    .buttonStyle(.borderedProminent)
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
            }
        case .missing:
            ContentUnavailableView {
                Label("Find My Page", systemImage: "text.viewfinder")
            } description: {
                Text("Choose a photo of a page of your printed book, and this one opens there.")
            } actions: {
                Button("Choose Photo") { model.isPickingPhoto = true }
                    .buttonStyle(.borderedProminent)
            }
        }
    }

    private func hint(_ sight: FindPageModel.Sight) -> String {
        switch sight {
        case .nothing: "Point the camera at the page you’re on in your printed book."
        case .notInBook: "This text isn’t in this book. Hold steady, or try the next page."
        case .unclear: "Show more of the page."
        }
    }

    private func choices(_ matches: [PageMatch]) -> some View {
        List {
            Section("Which of these is your page?") {
                ForEach(matches, id: \.self) { match in
                    let place = model.description(of: match)
                    Button {
                        model.choose(match)
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(place.words)
                                .lineLimit(2)
                            Text(place.place)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
