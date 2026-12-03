import AVFoundation
import Observation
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
    var onPreview: (@Sendable ([TileFrame], Double) -> Void)?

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

    private static func image(from buffer: CVPixelBuffer) -> CGImage? {
        var image: CGImage?
        VTCreateCGImageFromCVPixelBuffer(buffer, options: nil, imageOut: &image)
        return image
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

    @ObservationIgnored nonisolated(unsafe) let session = AVCaptureSession()
    @ObservationIgnored private nonisolated(unsafe) let sink = FrameSink()
    @ObservationIgnored private nonisolated let queue = DispatchQueue(label: "porotos.camera")
    @ObservationIgnored private var device: AVCaptureDevice?
    @ObservationIgnored private var configured = false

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
            if !Self.configure(session, sink: sink, owner: self) {
                Task { @MainActor in self?.failed = true }
                return
            }
            session.startRunning()
        }
    }

    func stop() {
        setTorch(false)
        let session = self.session
        queue.async { session.stopRunning() }
        sink.onPreview = nil
    }

    func freeze() -> FrozenFrame? { sink.freeze() }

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

    private nonisolated static func configure(_ session: AVCaptureSession, sink: FrameSink, owner: CameraController?) -> Bool {
        guard let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
              let input = try? AVCaptureDeviceInput(device: camera) else { return false }
        session.beginConfiguration()
        session.sessionPreset = .photo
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
