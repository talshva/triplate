import Accelerate
import AVFoundation
import CoreImage
import SwiftUI
import UIKit
import Vision

/// Runs the back camera and reads plates from the live picture, on the phone.
/// Frames are analysed in memory and then dropped; nothing is saved or uploaded.
final class CameraModel: NSObject, ObservableObject, AVCaptureVideoDataOutputSampleBufferDelegate, AVCaptureDepthDataOutputDelegate {
    @Published var denied = false
    @Published var found: PlateRead?
    @Published var lastText = ""
    @Published var framesRead = 0
    @Published var torchOn = false
    @Published var hasTorch = false
    @Published var zoom: CGFloat = 1
    @Published var maxZoom: CGFloat = 5

    let session = AVCaptureSession()

    /// The band of the picture that is searched, in Vision's coordinates (origin bottom-left).
    /// The on-screen guide box is drawn to match it.
    static let searchArea = CGRect(x: 0.04, y: 0.36, width: 0.92, height: 0.28)

    private let sessionQueue = DispatchQueue(label: "triplate.session")
    private let videoQueue = DispatchQueue(label: "triplate.video")
    private var device: AVCaptureDevice?
    private var baseZoom: CGFloat = 1
    private var configured = false

    // Touched only on videoQueue.
    private var paused = false
    private var lastRun = Date.distantPast
    /// Plates reported in the last few seconds, so the same plate isn't reported again
    /// while it is still in front of the camera.
    private var recent: [String: Date] = [:]
    private var votes: [(digits: String, time: Date)] = []
    private var frameCount = 0
    private let ciContext = CIContext()
    /// The latest depth map, on phones with two or more back lenses. Used on the video queue only.
    private var latestDepth: AVDepthData?
    /// TEMP (testing): why there is no depth, when there isn't.
    private var depthStatus = "no depth output"

    func start() {
        AVCaptureDevice.requestAccess(for: .video) { granted in
            DispatchQueue.main.async { self.denied = !granted }
            guard granted else { return }
            self.sessionQueue.async {
                if !self.configured { self.configure() }
                if !self.session.isRunning { self.session.startRunning() }
            }
        }
    }

    func stop() {
        DispatchQueue.main.async { self.torchOn = false }
        sessionQueue.async {
            if self.session.isRunning { self.session.stopRunning() }
        }
    }

    func resume() {
        found = nil
        videoQueue.async {
            self.votes.removeAll()
            self.paused = false
        }
    }

    /// `value` is what the player sees: 1 is the normal lens.
    func setTorch(_ on: Bool) {
        guard let device = device, device.hasTorch else { return }
        torchOn = on
        sessionQueue.async {
            do {
                try device.lockForConfiguration()
                if on {
                    try device.setTorchModeOn(level: AVCaptureDevice.maxAvailableTorchLevel)
                } else {
                    device.torchMode = .off
                }
                device.unlockForConfiguration()
            } catch {}
        }
    }

    /// Focus and expose on a point of the picture (device coordinates, 0 to 1).
    func focus(at point: CGPoint) {
        guard let device = device else { return }
        sessionQueue.async {
            do {
                try device.lockForConfiguration()
                if device.isFocusPointOfInterestSupported, device.isFocusModeSupported(.continuousAutoFocus) {
                    device.focusPointOfInterest = point
                    device.focusMode = .continuousAutoFocus
                }
                if device.isExposurePointOfInterestSupported, device.isExposureModeSupported(.continuousAutoExposure) {
                    device.exposurePointOfInterest = point
                    device.exposureMode = .continuousAutoExposure
                }
                device.unlockForConfiguration()
            } catch {}
        }
    }

    func setZoom(_ value: CGFloat) {
        let clamped = min(max(value, 1), maxZoom)
        zoom = clamped
        guard let device = device else { return }
        let base = baseZoom
        sessionQueue.async {
            do {
                try device.lockForConfiguration()
                device.videoZoomFactor = min(clamped * base, device.activeFormat.videoMaxZoomFactor)
                device.unlockForConfiguration()
            } catch {}
        }
    }

    private func configure() {
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        session.sessionPreset = .hd1920x1080

        // Prefer a multi-lens camera so zooming in can switch to the telephoto lens.
        let types: [AVCaptureDevice.DeviceType] = [.builtInTripleCamera, .builtInDualCamera, .builtInDualWideCamera, .builtInWideAngleCamera]
        let discovery = AVCaptureDevice.DiscoverySession(deviceTypes: types, mediaType: .video, position: .back)
        guard let camera = discovery.devices.first,
              let input = try? AVCaptureDeviceInput(device: camera),
              session.canAddInput(input) else { return }
        session.addInput(input)

        let output = AVCaptureVideoDataOutput()
        output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        output.alwaysDiscardsLateVideoFrames = true
        output.setSampleBufferDelegate(self, queue: videoQueue)
        guard session.canAddOutput(output) else { return }
        session.addOutput(output)
        if let connection = output.connection(with: .video), connection.isVideoOrientationSupported {
            connection.videoOrientation = .portrait
        }

        // Depth, to tell how far away a plate is (a screen in the hand is very close).
        // The 1080p preset's format has no depth, so pick the largest video format (up to 1920 wide) that has.
        let withDepth = camera.formats.filter {
            !$0.supportedDepthDataFormats.isEmpty &&
                CMVideoFormatDescriptionGetDimensions($0.formatDescription).width <= 1920
        }
        if let format = withDepth.max(by: {
            CMVideoFormatDescriptionGetDimensions($0.formatDescription).width <
                CMVideoFormatDescriptionGetDimensions($1.formatDescription).width
        }), (try? camera.lockForConfiguration()) != nil {
            camera.activeFormat = format
            camera.unlockForConfiguration()
        }
        let depthOutput = AVCaptureDepthDataOutput()
        if session.canAddOutput(depthOutput) {
            session.addOutput(depthOutput)
            depthOutput.isFilteringEnabled = true
            depthOutput.alwaysDiscardsLateDepthData = true
            depthOutput.setDelegate(self, callbackQueue: videoQueue)
            if let connection = depthOutput.connection(with: .depthData) {
                connection.isEnabled = true
                if connection.isVideoOrientationSupported { connection.videoOrientation = .portrait }
            }
            let formats = camera.activeFormat.supportedDepthDataFormats.filter {
                let type = CMFormatDescriptionGetMediaSubType($0.formatDescription)
                return type == kCVPixelFormatType_DepthFloat32 || type == kCVPixelFormatType_DepthFloat16
            }
            depthStatus = formats.isEmpty ? "no depth formats (\(withDepth.count) with depth)" : "waiting for depth"
            if let best = formats.max(by: {
                CMVideoFormatDescriptionGetDimensions($0.formatDescription).width <
                    CMVideoFormatDescriptionGetDimensions($1.formatDescription).width
            }), (try? camera.lockForConfiguration()) != nil {
                camera.activeDepthDataFormat = best
                camera.unlockForConfiguration()
            }
        }

        // Cameras that include the ultra-wide lens start zoomed out; find the factor of the normal lens.
        var base: CGFloat = 1
        if camera.deviceType == .builtInTripleCamera || camera.deviceType == .builtInDualWideCamera,
           let first = camera.virtualDeviceSwitchOverVideoZoomFactors.first {
            base = CGFloat(truncating: first)
        }
        let limit = max(2, min(10, camera.activeFormat.videoMaxZoomFactor / base))
        do {
            try camera.lockForConfiguration()
            camera.videoZoomFactor = min(base, camera.activeFormat.videoMaxZoomFactor)
            if camera.isFocusModeSupported(.continuousAutoFocus) { camera.focusMode = .continuousAutoFocus }
            camera.unlockForConfiguration()
        } catch {}

        device = camera

        let torch = camera.hasTorch

        DispatchQueue.main.async { self.hasTorch = torch }
        baseZoom = base
        configured = true
        DispatchQueue.main.async {
            self.maxZoom = limit
            self.zoom = 1
        }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        if paused { return }
        let now = Date()
        if now.timeIntervalSince(lastRun) < 0.1 { return }
        lastRun = now
        guard let pixels = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }

        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        request.recognitionLanguages = ["en-US"]
        request.regionOfInterest = CameraModel.searchArea
        let handler = VNImageRequestHandler(cvPixelBuffer: pixels, orientation: .up, options: [:])
        do { try handler.perform([request]) } catch { return }
        frameCount += 1

        var seen = ""
        var accepted: String?
        var acceptedBox = CameraModel.searchArea
        let area = CameraModel.searchArea
        /// Converts a box relative to the search area into the whole picture.
        func whole(_ box: CGRect) -> CGRect {
            CGRect(x: area.minX + box.minX * area.width,
                   y: area.minY + box.minY * area.height,
                   width: box.width * area.width,
                   height: box.height * area.height)
        }

        // Candidates: each piece of text on its own, then pieces on the same line joined
        // left to right (at an angle a plate is often read as two or three pieces).
        let pieces = (request.results ?? []).compactMap { obs -> (String, CGRect)? in
            guard let text = obs.topCandidates(1).first?.string else { return nil }
            return (text, obs.boundingBox)
        }
        var candidates = pieces
        for anchor in pieces {
            let line = pieces
                .filter { abs($0.1.midY - anchor.1.midY) < max($0.1.height, anchor.1.height) * 0.6 }
                .sorted { $0.1.minX < $1.1.minX }
            if line.count > 1 {
                let text = line.map { $0.0 }.joined(separator: " ")
                let box = line.dropFirst().reduce(line[0].1) { $0.union($1.1) }
                candidates.append((text, box))
            }
        }

        for (text, box) in candidates {
            guard let digits = PlateLogic.digits(from: text) else { continue }
            let yellow = CameraModel.yellowShare(in: pixels, rect: whole(box))
            seen = text + String(format: "  (yellow %.0f%%)", yellow * 100)
            // Private Israeli plates are yellow; this rejects phone numbers on signs and vans.
            // At an angle the text box takes in some of the car, so the bar is a little lower.
            if yellow >= 0.22 {
                accepted = digits
                acceptedBox = whole(box)
                break
            }
        }

        // Plates seen from the side: find the plate's outline, straighten it, and read it again.
        if accepted == nil, let found = readStraightened(pixels) {
            accepted = found.digits
            acceptedBox = whole(found.box)
            seen = found.digits + "  (straightened)"
        }
        if accepted != nil {
            let score = CameraModel.screenScore(in: pixels, rect: acceptedBox)
            seen += score < 0 ? "  screen ?" : String(format: "  screen %.1f", score)
        }

        let count = frameCount
        DispatchQueue.main.async {
            self.framesRead = count
            if !seen.isEmpty { self.lastText = seen }
        }
        guard let digits = accepted else { return }

        // Confirm only when two readings within a short time agree.
        votes.append((digits, now))
        votes.removeAll { now.timeIntervalSince($0.time) > 2.5 }
        recent = recent.filter { now.timeIntervalSince($0.value) < 6 }
        if recent[digits] != nil { return }
        if votes.filter({ $0.digits == digits }).count >= 2 {
            recent[digits] = now
            paused = true
            votes.removeAll()
            DispatchQueue.main.async {
                self.found = PlateRead(digits: digits)
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            }
        }
    }

    func depthDataOutput(_ output: AVCaptureDepthDataOutput, didOutput depthData: AVDepthData,
                         timestamp: CMTime, connection: AVCaptureConnection) {
        latestDepth = depthData
    }

    /// The distance to the middle of `rect` (normalised, origin bottom-left), for the test line.
    private func distanceLabel(in rect: CGRect) -> String {
        guard let raw = latestDepth else { return "dist ? (\(depthStatus))" }
        let depth = raw.depthDataType == kCVPixelFormatType_DepthFloat32
            ? raw : raw.converting(toDepthDataType: kCVPixelFormatType_DepthFloat32)
        let map = depth.depthDataMap
        CVPixelBufferLockBaseAddress(map, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(map, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(map) else { return "dist ?" }
        let width = CVPixelBufferGetWidth(map)
        let height = CVPixelBufferGetHeight(map)
        let rowBytes = CVPixelBufferGetBytesPerRow(map)
        let inner = rect.insetBy(dx: rect.width * 0.2, dy: rect.height * 0.2)
        let x0 = max(0, Int(inner.minX * CGFloat(width)))
        let x1 = min(width - 1, Int(inner.maxX * CGFloat(width)))
        let y0 = max(0, Int((1 - inner.maxY) * CGFloat(height)))
        let y1 = min(height - 1, Int((1 - inner.minY) * CGFloat(height)))
        guard x1 >= x0, y1 >= y0 else { return "dist ?" }
        var values: [Float] = []
        for y in stride(from: y0, through: y1, by: max(1, (y1 - y0) / 10)) {
            let row = base.advanced(by: y * rowBytes).assumingMemoryBound(to: Float32.self)
            for x in stride(from: x0, through: x1, by: max(1, (x1 - x0) / 20)) {
                let v = row[x]
                if v.isFinite, v > 0 { values.append(v) }
            }
        }
        guard !values.isEmpty else { return "dist ?" }
        values.sort()
        let kind = raw.depthDataAccuracy == .absolute ? "abs" : "rel"
        return String(format: "dist %.2fm %@", values[values.count / 2], kind)
    }

    /// Looks for plate-shaped outlines in the search area, flattens each one as if seen
    /// from the front, and reads the digits on it.
    private func readStraightened(_ pixels: CVPixelBuffer) -> (digits: String, box: CGRect)? {
        let shapes = VNDetectRectanglesRequest()
        // An Israeli plate is about 52 by 11 cm; allow for it being squashed by the angle.
        shapes.minimumAspectRatio = 0.12
        shapes.maximumAspectRatio = 0.5
        shapes.minimumSize = 0.08
        shapes.quadratureTolerance = 40
        shapes.minimumConfidence = 0.4
        shapes.maximumObservations = 4
        shapes.regionOfInterest = CameraModel.searchArea
        let handler = VNImageRequestHandler(cvPixelBuffer: pixels, orientation: .up, options: [:])
        do { try handler.perform([shapes]) } catch { return nil }

        let image = CIImage(cvPixelBuffer: pixels)
        let w = image.extent.width
        let h = image.extent.height
        let area = CameraModel.searchArea
        func corner(_ p: CGPoint) -> CIVector {
            CIVector(x: (area.minX + p.x * area.width) * w, y: (area.minY + p.y * area.height) * h)
        }

        for shape in shapes.results ?? [] {
            let flat = image.applyingFilter("CIPerspectiveCorrection", parameters: [
                "inputTopLeft": corner(shape.topLeft),
                "inputTopRight": corner(shape.topRight),
                "inputBottomLeft": corner(shape.bottomLeft),
                "inputBottomRight": corner(shape.bottomRight)
            ])
            guard isMostlyYellow(flat) else { continue }
            let text = VNRecognizeTextRequest()
            text.recognitionLevel = .accurate
            text.usesLanguageCorrection = false
            text.recognitionLanguages = ["en-US"]
            let reader = VNImageRequestHandler(ciImage: flat, options: [:])
            do { try reader.perform([text]) } catch { continue }
            let lines = (text.results ?? []).compactMap { $0.topCandidates(1).first?.string }
            if let digits = PlateLogic.digits(from: lines.joined(separator: " ")) { return (digits, shape.boundingBox) }
            for line in lines {
                if let digits = PlateLogic.digits(from: line) { return (digits, shape.boundingBox) }
            }
        }
        return nil
    }

    /// Whether the average colour of a straightened plate is yellow (digits included, so a darker yellow).
    private func isMostlyYellow(_ image: CIImage) -> Bool {
        let average = image.applyingFilter("CIAreaAverage", parameters: [kCIInputExtentKey: CIVector(cgRect: image.extent)])
        var pixel = [UInt8](repeating: 0, count: 4)
        ciContext.render(average, toBitmap: &pixel, rowBytes: 4,
                         bounds: CGRect(x: average.extent.minX, y: average.extent.minY, width: 1, height: 1),
                         format: .RGBA8, colorSpace: nil)
        let r = Int(pixel[0])
        let g = Int(pixel[1])
        let b = Int(pixel[2])
        return r > 90 && g > 70 && b * 100 < min(r, g) * 65
    }

    private static let dft256 = vDSP.DFT(count: 256, direction: .forward, transformType: .complexComplex, ofType: Float.self)
    private static let dft128 = vDSP.DFT(count: 128, direction: .forward, transformType: .complexComplex, ofType: Float.self)

    /// How strongly the plate area shows a fine, regular stripe pattern (moiré), which a
    /// photo of a screen has and a real plate doesn't. It averages the frequency spectrum of
    /// rows across the plate and compares the strongest fine-detail peak with the typical level.
    /// Higher means more screen-like; -1 when the plate is too small to judge.
    static func screenScore(in buffer: CVPixelBuffer, rect: CGRect) -> Double {
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(buffer) else { return -1 }
        let width = CVPixelBufferGetWidth(buffer)
        let height = CVPixelBufferGetHeight(buffer)
        let rowBytes = CVPixelBufferGetBytesPerRow(buffer)
        let inner = rect.insetBy(dx: rect.width * 0.08, dy: rect.height * 0.2)
        let x0 = max(0, Int(inner.minX * CGFloat(width)))
        let x1 = min(width - 1, Int(inner.maxX * CGFloat(width)))
        let y0 = max(0, Int((1 - inner.maxY) * CGFloat(height)))
        let y1 = min(height - 1, Int((1 - inner.minY) * CGFloat(height)))
        let span = x1 - x0
        let n: Int
        let dft: vDSP.DFT<Float>?
        if span >= 256 { n = 256; dft = dft256 } else if span >= 128 { n = 128; dft = dft128 } else { return -1 }
        guard let transform = dft, y1 > y0 else { return -1 }

        let bytes = base.assumingMemoryBound(to: UInt8.self)
        let start = x0 + (span - n) / 2
        let window = (0..<n).map { 0.5 - 0.5 * cos(2 * Float.pi * Float($0) / Float(n - 1)) }
        var spectrum = [Float](repeating: 0, count: n / 2)
        var real = [Float](repeating: 0, count: n)
        let zero = [Float](repeating: 0, count: n)
        var outReal = [Float](repeating: 0, count: n)
        var outImag = [Float](repeating: 0, count: n)
        let rows = 16
        for r in 0..<rows {
            let y = y0 + (y1 - y0) * r / max(1, rows - 1)
            var sum: Float = 0
            for i in 0..<n {
                let offset = y * rowBytes + (start + i) * 4
                let lum = 0.114 * Float(bytes[offset]) + 0.587 * Float(bytes[offset + 1]) + 0.299 * Float(bytes[offset + 2])
                real[i] = lum
                sum += lum
            }
            let mean = sum / Float(n)
            for i in 0..<n { real[i] = (real[i] - mean) * window[i] }
            transform.transform(inputReal: real, inputImaginary: zero, outputReal: &outReal, outputImaginary: &outImag)
            for k in 0..<(n / 2) {
                spectrum[k] += (outReal[k] * outReal[k] + outImag[k] * outImag[k]).squareRoot()
            }
        }
        // Fine detail: periods shorter than about 6 pixels, finer than the strokes of the digits.
        let band = Array(spectrum[(n / 6)..<(n / 2)])
        guard let peak = band.max() else { return -1 }
        let median = band.sorted()[band.count / 2]
        return median > 0 ? Double(peak / median) : -1
    }

    /// Share of sampled pixels inside `rect` that are plate yellow. `rect` is normalised with the origin at the bottom-left.
    private static func yellowShare(in buffer: CVPixelBuffer, rect: CGRect) -> Double {
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(buffer) else { return 0 }
        let width = CVPixelBufferGetWidth(buffer)
        let height = CVPixelBufferGetHeight(buffer)
        let rowBytes = CVPixelBufferGetBytesPerRow(buffer)
        let x0 = max(0, Int(rect.minX * CGFloat(width)))
        let x1 = min(width - 1, Int(rect.maxX * CGFloat(width)))
        let y0 = max(0, Int((1 - rect.maxY) * CGFloat(height)))
        let y1 = min(height - 1, Int((1 - rect.minY) * CGFloat(height)))
        if x1 <= x0 || y1 <= y0 { return 0 }
        let bytes = base.assumingMemoryBound(to: UInt8.self)
        let stepX = max(1, (x1 - x0) / 40)
        let stepY = max(1, (y1 - y0) / 12)
        var total = 0
        var yellow = 0
        var y = y0
        while y <= y1 {
            var x = x0
            while x <= x1 {
                let offset = y * rowBytes + x * 4
                let b = Int(bytes[offset])
                let g = Int(bytes[offset + 1])
                let r = Int(bytes[offset + 2])
                total += 1
                // Judged by proportions, so a plate in shade or at night still counts as yellow.
                let warm = (r + g) / 2
                if r > 35, g > 28, g * 100 > r * 55, b * 100 < min(r, g) * 62, warm - b > max(12, warm / 4) { yellow += 1 }
                x += stepX
            }
            y += stepY
        }
        return total == 0 ? 0 : Double(yellow) / Double(total)
    }
}

/// Shows the live camera picture.
struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession
    /// Called on a tap with the point in the view and the matching point of the picture (0 to 1).
    var onTap: ((CGPoint, CGPoint) -> Void)?

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }

    final class Coordinator: NSObject {
        var onTap: ((CGPoint, CGPoint) -> Void)?

        @objc func tapped(_ gesture: UITapGestureRecognizer) {
            guard let view = gesture.view as? PreviewView else { return }
            let point = gesture.location(in: view)
            onTap?(point, view.previewLayer.captureDevicePointConverted(fromLayerPoint: point))
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        view.addGestureRecognizer(UITapGestureRecognizer(target: context.coordinator,
                                                         action: #selector(Coordinator.tapped(_:))))
        return view
    }

    func updateUIView(_ uiView: PreviewView, context: Context) {
        context.coordinator.onTap = onTap
    }
}
