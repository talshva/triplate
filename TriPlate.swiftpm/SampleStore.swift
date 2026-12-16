import CoreImage
import Foundation

/// TEMP (testing): collects plate pictures, labelled "real" or "screen", to train a model
/// that tells a real plate from a photo of a screen. Off by default; pictures stay in this
/// app's folder on the phone until shared or deleted. Remove before release.
enum SampleStore {
    static let labelKey = "sampleLabel"  // "off", "real" or "screen"
    static let labels = ["real", "screen"]

    static var folder: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("TriPlateSamples", isDirectory: true)
    }

    private static let stamp: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyyMMdd-HHmmss-SSS"
        return f
    }()

    /// Saves the plate area with some of its surroundings (the frame, bezel and glare around
    /// a screen help the model) at most 768 px on the long side, wide enough to show what is around the plate. `rect` is normalised, origin bottom-left.
    static func save(_ pixels: CVPixelBuffer, rect: CGRect, label: String, info: String, context: CIContext) {
        let image = CIImage(cvPixelBuffer: pixels)
        let size = image.extent.size
        var box = CGRect(x: rect.minX * size.width, y: rect.minY * size.height,
                         width: rect.width * size.width, height: rect.height * size.height)
        box = box.insetBy(dx: -box.width * 0.6, dy: -box.height * 2.0).intersection(image.extent)
        guard box.width > 16, box.height > 16 else { return }
        let scale = min(1, 768 / max(box.width, box.height))
        let crop = image.cropped(to: box)
            .transformed(by: CGAffineTransform(translationX: -box.minX, y: -box.minY))
            .transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        guard let jpeg = context.jpegRepresentation(of: crop, colorSpace: CGColorSpaceCreateDeviceRGB(),
                                                    options: [kCGImageDestinationLossyCompressionQuality as CIImageRepresentationOption: 0.9])
        else { return }

        let dir = folder.appendingPathComponent(label, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let name = stamp.string(from: Date()) + ".jpg"
        try? jpeg.write(to: dir.appendingPathComponent(name))

        // One line per picture with the numbers the app saw, for comparing later.
        let line = "\(label)/\(name),\(info.replacingOccurrences(of: ",", with: " "))\n"
        let log = folder.appendingPathComponent("log.csv")
        if let handle = try? FileHandle(forWritingTo: log) {
            handle.seekToEndOfFile()
            handle.write(Data(line.utf8))
            try? handle.close()
        } else {
            try? Data(("file,seen\n" + line).utf8).write(to: log)
        }
    }

    /// TEMP (testing): a log line with no picture, for each confirmed find.
    static func note(label: String, info: String) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let line = "\(label)/find-\(stamp.string(from: Date())),\(info.replacingOccurrences(of: ",", with: " "))\n"
        let log = folder.appendingPathComponent("log.csv")
        if let handle = try? FileHandle(forWritingTo: log) {
            handle.seekToEndOfFile()
            handle.write(Data(line.utf8))
            try? handle.close()
        } else {
            try? Data(("file,seen\n" + line).utf8).write(to: log)
        }
    }

    static func count(_ label: String) -> Int {
        let dir = folder.appendingPathComponent(label, isDirectory: true)
        return (try? FileManager.default.contentsOfDirectory(atPath: dir.path).count) ?? 0
    }

    /// Zips the whole folder (the system does the zipping) into a file ready to share.
    static func zip() -> URL? {
        guard FileManager.default.fileExists(atPath: folder.path) else { return nil }
        var result: URL?
        var error: NSError?
        NSFileCoordinator().coordinate(readingItemAt: folder, options: .forUploading, error: &error) { zipped in
            let target = FileManager.default.temporaryDirectory.appendingPathComponent("TriPlateSamples.zip")
            try? FileManager.default.removeItem(at: target)
            if (try? FileManager.default.copyItem(at: zipped, to: target)) != nil { result = target }
        }
        return result
    }

    static func deleteAll() {
        try? FileManager.default.removeItem(at: folder)
    }
}
