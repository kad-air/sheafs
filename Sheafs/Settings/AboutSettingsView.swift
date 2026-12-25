import SwiftUI

/// App name, version, and the open standards Sheafs speaks.
struct AboutSettingsView: View {
    /// Tapping the version row 5 times reveals Input Debug, for good (UserDefaults).
    @AppStorage(InputDebugLog.revealedKey) private var inputDebugRevealed = false
    @State private var versionTaps = 0
    @State private var inputDebugShown = false

    private var appName: String {
        info("CFBundleDisplayName") ?? info("CFBundleName") ?? "Sheafs"
    }

    private var versionString: String {
        let version = info("CFBundleShortVersionString") ?? "?"
        let build = info("CFBundleVersion") ?? "?"
        return "\(version) (\(build))"
    }

    var body: some View {
        Form {
            Section {
                LabeledContent("App", value: appName)
                LabeledContent("Version", value: versionString)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        versionTaps += 1
                        if versionTaps >= 5, !inputDebugRevealed {
                            withAnimation { inputDebugRevealed = true }
                        }
                    }
            }
            Section {
                Label("Sheafs is open source", systemImage: "chevron.left.forwardslash.chevron.right")
                VStack(alignment: .leading, spacing: 2) {
                    Text("Open Standards")
                    Text("EPUB, OPDS 1.2, KOReader sync")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }
            Section {
                NavigationLink("Font Licenses") { FontLicensesView() }
            }
            Section {
                NavigationLink("Volume Button Log") { VolumeLogView() }
            } footer: {
                Text("What the volume-button page turner saw since the app started.")
            }
            if inputDebugRevealed {
                Section {
                    Button {
                        inputDebugShown = true
                    } label: {
                        LabeledContent("Input Debug") {
                            Image(systemName: "chevron.forward")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.tertiary)
                                .accessibilityHidden(true)
                        }
                    }
                    .foregroundStyle(.primary)
                } footer: {
                    Text("Everything a remote, keyboard or mouse sends: keys, media commands, volume, touches.")
                }
            }
        }
        .fullScreenCover(isPresented: $inputDebugShown) { InputDebugScreen() }
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func info(_ key: String) -> String? {
        Bundle.main.object(forInfoDictionaryKey: key) as? String
    }
}

/// The licences of the fonts the app carries, which the SIL Open Font License asks to go with them.
struct FontLicensesView: View {
    var body: some View {
        List(ReaderFont.bundled) { font in
            Section(font.title) {
                Text(Self.license(of: font) ?? "The license file is missing from this build.")
                    .font(.footnote)
                    .textSelection(.enabled)
            }
        }
        .navigationTitle("Font Licenses")
        .navigationBarTitleDisplayMode(.inline)
    }

    static func license(of font: ReaderFont) -> String? {
        font.licenseFile
            .flatMap { Bundle.main.url(forResource: $0, withExtension: "txt") }
            .flatMap { try? String(contentsOf: $0, encoding: .utf8) }
    }
}

/// `VolumeLog`'s lines, newest last, with Copy and Clear, so a device run can be read without a Mac.
struct VolumeLogView: View {
    private let log = VolumeLog.shared

    var body: some View {
        ScrollView {
            Text(log.lines.isEmpty ? "Nothing yet. Turn on Volume buttons turn pages, open a book, press the buttons, then come back here." : log.lines.joined(separator: "\n"))
                .font(.caption.monospaced())
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
        }
        .navigationTitle("Volume Button Log")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Copy", systemImage: "doc.on.doc") {
                    UIPasteboard.general.string = log.lines.joined(separator: "\n")
                }
                .disabled(log.lines.isEmpty)
            }
            ToolbarItem(placement: .secondaryAction) {
                Button("Clear", systemImage: "trash", role: .destructive) { log.clear() }
            }
        }
    }
}
