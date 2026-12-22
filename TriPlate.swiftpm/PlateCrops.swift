import UIKit

/// Photos of rare plates: a crop of the plate with a little of the car around it, kept on the
/// phone for the album and the personal profile. For players who joined the online board, a
/// smaller copy (`shared`) goes to their public page; otherwise nothing here leaves the phone.
enum PlateCrops {
    static var folder: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("PlateCrops", isDirectory: true)
    }

    private static func file(_ id: UUID) -> URL {
        folder.appendingPathComponent(id.uuidString + ".jpg")
    }

    static func save(_ jpeg: Data, for id: UUID) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? jpeg.write(to: file(id))
    }

    static func image(for id: UUID) -> UIImage? {
        UIImage(contentsOfFile: file(id).path)
    }

    /// A small copy for the public page: about 30 KB, with no location, time or camera details.
    static func shared(for id: UUID) -> Data? {
        guard let photo = image(for: id) else { return nil }
        let scale = min(1, 480 / max(photo.size.width, photo.size.height, 1))
        let size = CGSize(width: photo.size.width * scale, height: photo.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format)
            .image { _ in photo.draw(in: CGRect(origin: .zero, size: size)) }
            .jpegData(compressionQuality: 0.6)
    }

    /// Removes photos of cards that are no longer in the game.
    static func keep(only ids: Set<UUID>) {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        for file in files {
            guard let id = UUID(uuidString: file.deletingPathExtension().lastPathComponent), !ids.contains(id) else { continue }
            try? FileManager.default.removeItem(at: file)
        }
    }

    static func deleteAll() {
        try? FileManager.default.removeItem(at: folder)
    }
}
