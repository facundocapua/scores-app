import AVFoundation
import ImageIO
import Observation
import os
import SwiftUI
import VideoToolbox

/// Whether the camera can be used at all (not on the simulator).
enum TileCameraAvailability {
    static var hasCamera: Bool {
        AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) != nil
    }
}

/// Receives frames on the capture queue, keeps only the latest and analyzes at most a few per
/// second. Frames stay in memory.
private final class FrameSink: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    private let lock = NSLock()
    private var latest: CVPixelBuffer?
    private var lastAnalysis = Date.distantPast
    private var busy = false
    private var previewHandler: (@Sendable ([TileFrame], Double) -> Void)?

    /// Set from the main thread, read from the capture queue: always under the lock.
    var onPreview: (@Sendable ([TileFrame], Double) -> Void)? {
        get { lock.lock(); defer { lock.unlock() }; return previewHandler }
        set { lock.lock(); previewHandler = newValue; lock.unlock() }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        lock.lock()
        latest = buffer
        let due = !busy && Date().timeIntervalSince(lastAnalysis) > 0.35
        if due { busy = true; lastAnalysis = Date() }
        lock.unlock()
        guard due, let image = Self.image(from: buffer) else { return }
        let result = TileRecognizer.preview(image)
        lock.lock(); busy = false; lock.unlock()
        onPreview?(result.frames, result.meanLuma)
    }

    func freeze() -> FrozenFrame? {
        lock.lock()
        let buffer = latest
        lock.unlock()
        guard let buffer, let image = Self.image(from: buffer) else { return nil }
        return FrozenFrame(image: image)
    }

    fileprivate static func image(from buffer: CVPixelBuffer) -> CGImage? {
        var image: CGImage?
        VTCreateCGImageFromCVPixelBuffer(buffer, options: nil, imageOut: &image)
        return image
    }
}

/// Takes one still and hands back its pixels, upright, as a CGImage.
private final class StillCapture: NSObject, AVCapturePhotoCaptureDelegate, @unchecked Sendable {
    private let continuation: CheckedContinuation<CGImage?, Never>

    init(_ continuation: CheckedContinuation<CGImage?, Never>) { self.continuation = continuation }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        var image: CGImage?
        if error == nil, let data = photo.fileDataRepresentation(),
           let source = CGImageSourceCreateWithData(data as CFData, nil) {
            // The thumbnail path applies the EXIF orientation, so the pixels come out upright.
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 4032,
            ]
            image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        }
        continuation.resume(returning: image)
    }
}

/// The live camera: preview, torch and a light analysis of the frames for the markers, the
/// running count and the low-light hint.
@MainActor @Observable
final class CameraController {
    private(set) var liveFrames: [TileFrame] = []
    private(set) var isLowLight = false
    private(set) var torchOn = false
    private(set) var hasTorch = false
    private(set) var failed = false
    /// Why the last `freeze()` returned nil (nil when it worked).
    private(set) var lastFailure: String?
    private static let logger = Logger(subsystem: "app.porotos", category: "TileCamera")

    @ObservationIgnored nonisolated(unsafe) let session = AVCaptureSession()
    @ObservationIgnored private nonisolated(unsafe) let sink = FrameSink()
    @ObservationIgnored private nonisolated let queue = DispatchQueue(label: "porotos.camera")
    @ObservationIgnored private var device: AVCaptureDevice?
    @ObservationIgnored private nonisolated(unsafe) let photoOutput = AVCapturePhotoOutput()
    /// Only touched on `queue`.
    @ObservationIgnored private nonisolated(unsafe) var configured = false

    /// Mean brightness under which the hint suggests the torch.
    static let lowLightLuma = 0.3

    func start() {
        let sink = sink
        sink.onPreview = { [weak self] frames, luma in
            Task { @MainActor in
                guard let self else { return }
                self.liveFrames = frames
                self.isLowLight = luma < Self.lowLightLuma && !self.torchOn
            }
        }
        let session = self.session
        queue.async { [weak self] in
            guard let self else { return }
            // A restart just resumes: the session keeps its input and outputs.
            if !self.configured {
                guard Self.configure(session, sink: sink, photo: self.photoOutput, owner: self) else {
                    Task { @MainActor in self.failed = true }
                    return
                }
                self.configured = true
            }
            Task { @MainActor in self.failed = false }
            if !session.isRunning { session.startRunning() }
        }
    }

    func stop() {
        setTorch(false)
        let session = self.session
        queue.async { session.stopRunning() }
        sink.onPreview = nil
    }

    /// Freezes the picture for "Contar": a full-resolution still, or the latest preview frame
    /// if the still fails.
    func freeze() async -> FrozenFrame? {
        if let image = await captureStill() {
            lastFailure = nil
            return FrozenFrame(image: image)
        }
        if let preview = sink.freeze() {
            Self.logger.notice("Still capture failed; using the latest preview frame")
            lastFailure = nil
            return preview
        }
        let reason = session.isRunning
            ? "still capture failed and there is no preview frame yet"
            : "the camera session is not running"
        Self.logger.error("Could not freeze a frame: \(reason)")
        lastFailure = reason
        return nil
    }

    private func captureStill() async -> CGImage? {
        let output = photoOutput
        guard session.isRunning, output.connection(with: .video) != nil else { return nil }
        return await withCheckedContinuation { continuation in
            queue.async {
                let settings = AVCapturePhotoSettings()
                let largest = output.maxPhotoDimensions
                if largest.width > 0 { settings.maxPhotoDimensions = largest }
                output.capturePhoto(with: settings, delegate: StillCapture(continuation))
            }
        }
    }

    func toggleTorch() { setTorch(!torchOn) }

    private func setTorch(_ on: Bool) {
        guard let found = device, found.hasTorch else { return }
        nonisolated(unsafe) let device = found
        queue.async {
            guard (try? device.lockForConfiguration()) != nil else { return }
            device.torchMode = on ? .on : .off
            device.unlockForConfiguration()
        }
        torchOn = on
        if on { isLowLight = false }
    }

    private nonisolated static func configure(_ session: AVCaptureSession, sink: FrameSink, photo: AVCapturePhotoOutput, owner: CameraController?) -> Bool {
        guard let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
              let input = try? AVCaptureDeviceInput(device: camera) else { return false }
        session.beginConfiguration()
        // A light preset for the live preview and markers; the still for "Contar" is captured
        // separately at the camera's full photo resolution.
        session.sessionPreset = .hd1280x720
        guard session.canAddInput(input) else { session.commitConfiguration(); return false }
        session.addInput(input)
        let output = AVCaptureVideoDataOutput()
        output.alwaysDiscardsLateVideoFrames = true
        output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        output.setSampleBufferDelegate(sink, queue: DispatchQueue(label: "porotos.camera.frames"))
        guard session.canAddOutput(output) else { session.commitConfiguration(); return false }
        session.addOutput(output)
        if let connection = output.connection(with: .video), connection.isVideoRotationAngleSupported(90) {
            connection.videoRotationAngle = 90
        }
        if session.canAddOutput(photo) {
            session.addOutput(photo)
            if let largest = camera.activeFormat.supportedMaxPhotoDimensions.max(by: { $0.width * $0.height < $1.width * $1.height }) {
                photo.maxPhotoDimensions = largest
            }
        }
        session.commitConfiguration()
        let hasTorch = camera.hasTorch
        nonisolated(unsafe) let found = camera
        Task { @MainActor in
            owner?.device = found
            owner?.hasTorch = hasTorch
        }
        return true
    }
}

/// The camera picture, filling its (3:4) frame so normalized tile frames line up with it.
struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        view.isAccessibilityElement = false
        return view
    }

    func updateUIView(_ view: PreviewView, context: Context) {}
}
