import AVFoundation
import SwiftUI
import UIKit

/// One picture from the camera, handed from its queue to the recogniser.
nonisolated struct CameraFrame: @unchecked Sendable {
    let buffer: CVPixelBuffer
}

/// The back camera, for pointing at a printed page: a preview and the newest frame, taken when the
/// recogniser is ready for one. Nothing is recorded or kept.
///
/// `@unchecked Sendable`: the session and its connections are only configured on `queue`; `newest`
/// is guarded by `lock`.
nonisolated final class PageCamera: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    let session = AVCaptureSession()
    let device: AVCaptureDevice
    private let output = AVCaptureVideoDataOutput()
    private let queue = DispatchQueue(label: "io.sheafs.reader.page-camera")
    private let lock = NSLock()
    private var newest: CameraFrame?

    /// The camera with the closest focus: the triple and dual wide ones switch to the ultra-wide
    /// lens up close by themselves.
    static var backCamera: AVCaptureDevice? {
        AVCaptureDevice.DiscoverySession(deviceTypes: [.builtInTripleCamera, .builtInDualWideCamera, .builtInWideAngleCamera],
                                         mediaType: .video, position: .back).devices.first
            ?? AVCaptureDevice.default(for: .video)
    }

    init(device: AVCaptureDevice) {
        self.device = device
        super.init()
    }

    func start() {
        queue.async { [self] in
            if session.inputs.isEmpty { configure() }
            if !session.isRunning { session.startRunning() }
        }
    }

    func stop() {
        queue.async { [self] in
            if session.isRunning { session.stopRunning() }
        }
        lock.withLock { newest = nil }
    }

    private func configure() {
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        session.sessionPreset = .hd1920x1080
        guard let input = try? AVCaptureDeviceInput(device: device), session.canAddInput(input), session.canAddOutput(output) else { return }
        session.addInput(input)
        output.alwaysDiscardsLateVideoFrames = true
        output.setSampleBufferDelegate(self, queue: queue)
        session.addOutput(output)
        guard (try? device.lockForConfiguration()) != nil else { return }
        defer { device.unlockForConfiguration() }
        // A camera of several lenses counts zoom from its widest: 1× is where the wide lens takes over.
        if let wide = device.virtualDeviceSwitchOverVideoZoomFactors.first {
            device.videoZoomFactor = min(CGFloat(truncating: wide), device.maxAvailableVideoZoomFactor)
        }
        if device.isFocusModeSupported(.continuousAutoFocus) { device.focusMode = .continuousAutoFocus }
        if device.isAutoFocusRangeRestrictionSupported { device.autoFocusRangeRestriction = .near }
    }

    /// Turns the frames the way the preview is turned, so the recogniser gets what the reader sees.
    func turn(to angle: CGFloat) {
        queue.async { [self] in
            guard let connection = output.connection(with: .video), connection.videoRotationAngle != angle,
                  connection.isVideoRotationAngleSupported(angle) else { return }
            connection.videoRotationAngle = angle
        }
    }

    /// The newest frame, once: nil until the camera has another.
    func takeFrame() -> CameraFrame? {
        lock.withLock {
            defer { newest = nil }
            return newest
        }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        lock.withLock { newest = CameraFrame(buffer: buffer) }
    }
}

/// The camera's picture, whole (never cropped: the page found must be one the reader can see),
/// upright however the device is held.
struct CameraPreview: UIViewRepresentable {
    let camera: PageCamera

    func makeUIView(context: Context) -> PreviewView { PreviewView(camera: camera) }
    func updateUIView(_ view: PreviewView, context: Context) {}

    final class PreviewView: UIView {
        private let camera: PageCamera
        private let rotation: AVCaptureDevice.RotationCoordinator
        private let preview: AVCaptureVideoPreviewLayer
        private var watching: NSKeyValueObservation?

        init(camera: PageCamera) {
            self.camera = camera
            preview = AVCaptureVideoPreviewLayer(session: camera.session)
            rotation = AVCaptureDevice.RotationCoordinator(device: camera.device, previewLayer: preview)
            super.init(frame: .zero)
            backgroundColor = .black
            preview.videoGravity = .resizeAspect
            layer.addSublayer(preview)
            watching = rotation.observe(\.videoRotationAngleForHorizonLevelPreview, options: [.initial, .new]) { [weak self] _, _ in
                DispatchQueue.main.async { self?.turn() }
            }
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("not used") }

        override func layoutSubviews() {
            super.layoutSubviews()
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            preview.frame = bounds
            CATransaction.commit()
            turn()
        }

        private func turn() {
            let angle = rotation.videoRotationAngleForHorizonLevelPreview
            if let connection = preview.connection, connection.isVideoRotationAngleSupported(angle) {
                connection.videoRotationAngle = angle
            }
            camera.turn(to: angle)
        }
    }
}
