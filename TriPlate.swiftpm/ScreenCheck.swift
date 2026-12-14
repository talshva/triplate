import CoreImage
import CoreML
import Vision

/// TEMP (testing): the image model trained in Create ML that guesses whether a plate is on a
/// screen. Shown in the grey test line only; nothing is blocked on it yet.
enum ScreenCheck {
    private static let request: VNCoreMLRequest? = {
        let bundle = Bundle.module
        var url = bundle.url(forResource: "TriPlateScreenCheck", withExtension: "mlmodelc")
        if url == nil, let raw = bundle.url(forResource: "TriPlateScreenCheck", withExtension: "mlmodel") {
            url = try? MLModel.compileModel(at: raw)
        }
        guard let url, let model = try? MLModel(contentsOf: url),
              let vision = try? VNCoreMLModel(for: model) else { return nil }
        let request = VNCoreMLRequest(model: vision)
        request.imageCropAndScaleOption = .scaleFit
        return request
    }()

    /// Chance (0 to 1) that the plate in `rect` is a photo of a screen, using the same crop as
    /// the training samples; nil if the model couldn't run. `rect` is normalised, origin bottom-left.
    static func screenChance(_ pixels: CVPixelBuffer, rect: CGRect) -> Double? {
        guard let request else { return nil }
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
