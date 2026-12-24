import CoreImage
import CoreML
import Vision

/// TEMP (testing): the image model trained in Create ML that guesses whether a plate is on a
/// screen. Shown in the grey test line only; nothing is blocked on it yet.
enum ScreenCheck {
    private static let request: VNCoreMLRequest? = {
        // Write the model out and let Core ML compile it on the phone (about a second, once).
        guard let data = Data(base64Encoded: ScreenCheckModel.base64) else { return nil }
        let raw = FileManager.default.temporaryDirectory.appendingPathComponent("TriPlateScreenCheck.mlmodel")
        guard (try? data.write(to: raw, options: .atomic)) != nil,
              let url = try? MLModel.compileModel(at: raw),
              let model = try? MLModel(contentsOf: url),
              let vision = try? VNCoreMLModel(for: model) else { return nil }
        let request = VNCoreMLRequest(model: vision)
        request.imageCropAndScaleOption = .scaleFit
        return request
    }()

    private static let lock = NSLock()
    private static var started = false
    private static var ready = false

    /// Compiling the model takes about a second, once per launch. Done in the background, so the
    /// first plate doesn't wait for it; until then nothing is judged to be a screen.
    static func warmUp() {
        lock.lock()
        defer { lock.unlock() }
        guard !started else { return }
        started = true
        DispatchQueue.global(qos: .userInitiated).async {
            _ = request
            lock.lock()
            ready = true
            lock.unlock()
        }
    }

    private static var isReady: Bool {
        lock.lock()
        defer { lock.unlock() }
        return ready
    }

    /// Chance (0 to 1) that the plate in `rect` is a photo of a screen, using the same crop as
    /// the training samples; nil if the model couldn't run. `rect` is normalised, origin bottom-left.
    static func screenChance(_ pixels: CVPixelBuffer, rect: CGRect) -> Double? {
        guard isReady, let request else { return nil }
        let image = CIImage(cvPixelBuffer: pixels)
        let size = image.extent.size
        var box = CGRect(x: rect.minX * size.width, y: rect.minY * size.height,
                         width: rect.width * size.width, height: rect.height * size.height)
        box = box.insetBy(dx: -box.width * 0.6, dy: -box.height * 2.0).intersection(image.extent)
        guard box.width > 16, box.height > 16 else { return nil }
        let crop = image.cropped(to: box).transformed(by: CGAffineTransform(translationX: -box.minX, y: -box.minY))
        let handler = VNImageRequestHandler(ciImage: crop, options: [:])
        guard (try? handler.perform([request])) != nil,
              let results = request.results as? [VNClassificationObservation] else { return nil }
        return results.first(where: { $0.identifier == "screen" }).map { Double($0.confidence) }
    }
}
