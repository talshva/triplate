import UIKit

/// Photos of rare plates: a crop of the plate with a little of the car around it, kept on the
/// phone for the album and the personal profile. Later, for players on the online board, these
/// are the proof photos. Nothing here leaves the phone.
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

    static func deleteAll() {
        try? FileManager.default.removeItem(at: folder)
    }
}
