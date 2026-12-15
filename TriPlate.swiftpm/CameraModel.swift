import AVFoundation
import CoreImage
import SwiftUI
import UIKit
import Vision

/// What the flat-scene (parallax) check concluded about one frame.
enum FlatVerdict: Equatable { case real, screen, unknown }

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
    /// Copy of the zoom for the video thread, which shouldn't read the published value.
    private var zoomNow: CGFloat = 1
    private var lastSample = Date.distantPast  // TEMP (testing)
    private var sampled: [String: (count: Int, last: Date)] = [:]  // TEMP (testing)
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
    /// Recent readings, each with what the screen checks said about that frame.
    private var votes: [(digits: String, time: Date, ai: Double?, flat: FlatVerdict)] = []
    private var frameCount = 0
    private let ciContext = CIContext()
    /// Small copies of the last second of frames, for the flat-scene check. Video queue only.
    private var history: [(time: Date, image: CGImage)] = []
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
        zoomNow = clamped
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
            self.zoomNow = 1
        }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        if paused { return }
        let now = Date()
        if now.timeIntervalSince(lastRun) < 0.1 { return }
        lastRun = now
        guard let pixels = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        remember(pixels, at: now)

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
        var lines = pieces
        for anchor in pieces {
            let line = pieces
                .filter { abs($0.1.midY - anchor.1.midY) < max($0.1.height, anchor.1.height) * 0.6 }
                .sorted { $0.1.minX < $1.1.minX }
            if line.count > 1 {
                let text = line.map { $0.0 }.joined(separator: " ")
                let box = line.dropFirst().reduce(line[0].1) { $0.union($1.1) }
                candidates.append((text, box))
                lines.append((text, box))
            }
        }
        // Motorcycle plates have two rows (721-19 over 302): join a line with the one right
        // below it when they overlap sideways. Boxes have the origin at the bottom-left.
        for top in lines {
            for bottom in lines where bottom.1.midY < top.1.midY {
                let h = max(top.1.height, bottom.1.height)
                let gap = top.1.minY - bottom.1.maxY
                let overlap = min(top.1.maxX, bottom.1.maxX) - max(top.1.minX, bottom.1.minX)
                guard gap > -h * 0.3, gap < h * 0.9,
                      overlap > min(top.1.width, bottom.1.width) * 0.4 else { continue }
                candidates.append((top.0 + " " + bottom.0, top.1.union(bottom.1)))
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
        var aiChance: Double?
        var flat = FlatVerdict.unknown
        if accepted != nil {
            // The trained model's guess, shown first in the test line so it isn't cut off.
            aiChance = ScreenCheck.screenChance(pixels, rect: acceptedBox)
            if let chance = aiChance {
                seen += String(format: "  AI screen %.0f%%", chance * 100)
            }
            let check = flatness(now: now)
            flat = check.verdict
            seen += "  " + check.label
            // TEMP (testing): save a labelled sample for training, at most twice a second.
            let label = UserDefaults.standard.string(forKey: SampleStore.labelKey) ?? "off"
            // At most 2 per plate, 2 s apart; the same plate is ignored for a minute after that.
            let key = accepted ?? ""
            sampled = sampled.filter { now.timeIntervalSince($0.value.last) < 60 }
            let before = sampled[key]
            if SampleStore.labels.contains(label), now.timeIntervalSince(lastSample) > 0.5,
               (before?.count ?? 0) < 2, now.timeIntervalSince(before?.last ?? .distantPast) > 2 {
                lastSample = now
                sampled[key] = ((before?.count ?? 0) + 1, now)
                SampleStore.save(pixels, rect: acceptedBox, label: label,
                                 info: seen + String(format: "  zoom %.1f", zoomNow), context: ciContext)
            }
        }

        let count = frameCount
        DispatchQueue.main.async {
            self.framesRead = count
            if !seen.isEmpty { self.lastText = seen }
        }
        guard let digits = accepted else { return }

        // Confirm only when two readings within a short time agree.
        votes.append((digits, now, aiChance, flat))
        votes.removeAll { now.timeIntervalSince($0.time) > 2.5 }
        recent = recent.filter { now.timeIntervalSince($0.value) < 6 }
        if recent[digits] != nil { return }
        let agreeing = votes.filter { $0.digits == digits }
        if agreeing.count >= 2 {
            let screen = CameraModel.screenVerdict(agreeing.map { (ai: $0.ai, flat: $0.flat) })
            recent[digits] = now
            paused = true
            votes.removeAll()
            DispatchQueue.main.async {
                self.found = PlateRead(digits: digits, screen: screen)
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            }
        }
    }

    // MARK: Screen-photo rule

    /// The AI score at or above which a frame counts as "the model thinks it's a screen".
    static let aiScreenBar = 0.9

    /// Combines the two screen checks over the frames that confirmed a plate.
    /// The flat check is trusted most: a moving phone at about 1x that sees depth means a real
    /// street, whatever the AI says (it called a soft, zoomed real car 100% screen in the field).
    /// - flat says real: ok.
    /// - flat says screen and the AI agrees: block. Flat alone: retake.
    /// - flat can't judge (zoomed or phone still) and the AI says screen: retake at 1x. Never block.
    static func screenVerdict(_ frames: [(ai: Double?, flat: FlatVerdict)]) -> ScreenVerdict {
        let ai = frames.compactMap { $0.ai }.max() ?? 0
        let real = frames.contains { $0.flat == .real }
        let screen = frames.contains { $0.flat == .screen }
        if real && !screen { return .ok }
        if screen && !real { return ai >= aiScreenBar ? .block : .retakeMove }
        return ai >= aiScreenBar ? .retakeZoomOut : .ok
    }

    // MARK: Flat-scene check

    /// Keeps a small greyscale-sized copy of each frame from the last second.
    private func remember(_ pixels: CVPixelBuffer, at time: Date) {
        let image = CIImage(cvPixelBuffer: pixels)
        let scale = 320 / max(image.extent.width, 1)
        let small = image.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        guard let cg = ciContext.createCGImage(small, from: small.extent) else { return }
        history.append((time, cg))
        history.removeAll { time.timeIntervalSince($0.time) > 1.2 }
    }

    /// Compares the newest frame with one from about 0.4 s earlier. A real street has depth,
    /// so its parts move by different amounts; a screen moves as one flat sheet. Shows how far
    /// the motion is from a single flat (homography) movement, and how much the phone moved.
    private func flatness(now: Date) -> (label: String, verdict: FlatVerdict) {
        guard let current = history.last,
              let earlier = history.min(by: { abs(now.timeIntervalSince($0.time) - 0.4) < abs(now.timeIntervalSince($1.time) - 0.4) }),
              earlier.image !== current.image else { return ("flat ?", .unknown) }
        let request = VNGenerateOpticalFlowRequest(targetedCGImage: earlier.image, options: [:])
        request.computationAccuracy = .medium
        let handler = VNImageRequestHandler(cgImage: current.image, options: [:])
        do { try handler.perform([request]) } catch { return ("flat err", .unknown) }
        guard let flow = request.results?.first?.pixelBuffer else { return ("flat ?", .unknown) }

        CVPixelBufferLockBaseAddress(flow, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(flow, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(flow) else { return ("flat ?", .unknown) }
        let width = CVPixelBufferGetWidth(flow)
        let height = CVPixelBufferGetHeight(flow)
        let rowBytes = CVPixelBufferGetBytesPerRow(flow)
        var from: [(Double, Double)] = []
        var to: [(Double, Double)] = []
        for gy in 1..<16 {
            for gx in 1..<12 {
                let x = width * gx / 12
                let y = height * gy / 16
                let pixel = base.advanced(by: y * rowBytes + x * 8).assumingMemoryBound(to: Float32.self)
                let dx = Double(pixel[0])
                let dy = Double(pixel[1])
                guard dx.isFinite, dy.isFinite else { continue }
                from.append((Double(x), Double(y)))
                to.append((Double(x) + dx, Double(y) + dy))
            }
        }
        guard from.count >= 20 else { return ("flat ?", .unknown) }
        let motions = zip(from, to).map { hypot($1.0 - $0.0, $1.1 - $0.1) }.sorted()
        let motion = motions[motions.count / 2]
        guard let h = CameraModel.fitHomography(from, to) else { return (String(format: "flat ? move %.1f", motion), .unknown) }
        let residuals = zip(from, to).map { p, q -> Double in
            let w = h[6] * p.0 + h[7] * p.1 + 1
            let x = (h[0] * p.0 + h[1] * p.1 + h[2]) / w
            let y = (h[3] * p.0 + h[4] * p.1 + h[5]) / w
            return hypot(x - q.0, y - q.1)
        }.sorted()
        let residual = residuals[residuals.count / 2]
        let numbers = String(format: "flat %.2f move %.1f", residual, motion)
        // A real street leaves depth (parallax) behind when the phone moves; a screen doesn't.
        // Only judged near 1x (zoom removes parallax from real cars too) and with enough motion.
        if zoomNow >= 1.5 { return ("zoom  " + numbers, .unknown) }
        if motion < 1.0 { return ("? still  " + numbers, .unknown) }
        let ratio = residual / motion
        let isScreen = ratio < 0.06
        return (String(format: "%@ r%.3f  ", isScreen ? "SCREEN?" : "real", ratio) + numbers,
                isScreen ? .screen : .real)
    }

    /// Least-squares homography (h33 = 1) from point pairs, solved with Gaussian elimination.
    private static func fitHomography(_ from: [(Double, Double)], _ to: [(Double, Double)]) -> [Double]? {
        var ata = [[Double]](repeating: [Double](repeating: 0, count: 8), count: 8)
        var atb = [Double](repeating: 0, count: 8)
        for (p, q) in zip(from, to) {
            let rows: [([Double], Double)] = [
                ([p.0, p.1, 1, 0, 0, 0, -p.0 * q.0, -p.1 * q.0], q.0),
                ([0, 0, 0, p.0, p.1, 1, -p.0 * q.1, -p.1 * q.1], q.1)
            ]
            for (row, value) in rows {
                for i in 0..<8 {
                    atb[i] += row[i] * value
                    for j in 0..<8 { ata[i][j] += row[i] * row[j] }
                }
            }
        }
        // Solve ata * h = atb.
        var m = ata
        var v = atb
        for col in 0..<8 {
            guard let pivot = (col..<8).max(by: { abs(m[$0][col]) < abs(m[$1][col]) }), abs(m[pivot][col]) > 1e-9 else { return nil }
            m.swapAt(col, pivot)
            v.swapAt(col, pivot)
            for row in 0..<8 where row != col {
                let factor = m[row][col] / m[col][col]
                if factor == 0 { continue }
                for k in col..<8 { m[row][k] -= factor * m[col][k] }
                v[row] -= factor * v[col]
            }
        }
        return (0..<8).map { v[$0] / m[$0][$0] }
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
        // Up to about square, for two-row motorcycle plates.
        shapes.maximumAspectRatio = 1.0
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
            // Top row first, so a two-row motorcycle plate reads in order.
            let lines = (text.results ?? [])
                .sorted { $0.boundingBox.midY > $1.boundingBox.midY }
                .compactMap { $0.topCandidates(1).first?.string }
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
                if r > 12, g > 10, g * 100 > r * 40, b * 100 < min(r, g) * 65, warm - b > max(6, warm / 5) { yellow += 1 }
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
