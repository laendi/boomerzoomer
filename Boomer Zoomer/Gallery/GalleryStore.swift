import UIKit
import Photos

// MARK: - StoredPhoto

nonisolated struct StoredPhoto: Identifiable, Codable, Equatable {
    let id: UUID
    let date: Date
    let filter: FilterType
    /// Whether this entry is a video. Optional-with-default so the index files
    /// written by v1 (which had no such key) still decode as photos.
    var isVideo: Bool

    init(id: UUID, date: Date, filter: FilterType, isVideo: Bool = false) {
        self.id = id
        self.date = date
        self.filter = filter
        self.isVideo = isVideo
    }

    enum CodingKeys: String, CodingKey { case id, date, filter, isVideo }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        date = try c.decode(Date.self, forKey: .date)
        filter = try c.decode(FilterType.self, forKey: .filter)
        isVideo = try c.decodeIfPresent(Bool.self, forKey: .isVideo) ?? false
    }
}

// MARK: - GalleryStore
// Single source of truth for the in-app gallery. Photos live in the app's
// Documents directory (full-res JPEG + small thumbnail + JSON index).
// No Photos-library read permission needed; exporting to Photos is add-only.

@Observable
@MainActor
final class GalleryStore {

    private(set) var photos: [StoredPhoto] = []
    private(set) var isLoaded = false

    private let thumbnailCache = NSCache<NSString, UIImage>()

    nonisolated private static var baseDir: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("BoomerZoomer", isDirectory: true)
    }
    nonisolated private static var photosDir: URL { baseDir.appendingPathComponent("Photos", isDirectory: true) }
    nonisolated private static var thumbsDir: URL { baseDir.appendingPathComponent("Thumbs", isDirectory: true) }
    nonisolated private static var indexURL: URL { baseDir.appendingPathComponent("index.json") }

    init() {
        Task { await load() }
    }

    // MARK: - URLs

    nonisolated static func photoURL(_ id: UUID) -> URL {
        photosDir.appendingPathComponent("\(id.uuidString).jpg")
    }

    nonisolated static func thumbURL(_ id: UUID) -> URL {
        thumbsDir.appendingPathComponent("\(id.uuidString).jpg")
    }

    nonisolated static func videoURL(_ id: UUID) -> URL {
        photosDir.appendingPathComponent("\(id.uuidString).mov")
    }

    /// The on-disk media file for an entry (video or photo).
    nonisolated static func mediaURL(for photo: StoredPhoto) -> URL {
        photo.isVideo ? videoURL(photo.id) : photoURL(photo.id)
    }

    // MARK: - Loading

    func load() async {
        let loaded: [StoredPhoto] = await Task.detached(priority: .utility) {
            Self.ensureDirectories()
            guard let data = try? Data(contentsOf: Self.indexURL),
                  let list = try? JSONDecoder().decode([StoredPhoto].self, from: data) else {
                return []
            }
            // Drop index entries whose media file vanished.
            return list.filter {
                FileManager.default.fileExists(atPath: Self.mediaURL(for: $0).path)
            }
        }.value
        photos = loaded
        isLoaded = true
    }

    // MARK: - Saving

    /// Writes the image + thumbnail to disk and prepends it to the gallery.
    @discardableResult
    func save(image: UIImage, filter: FilterType) async -> StoredPhoto? {
        let record = StoredPhoto(id: UUID(), date: Date(), filter: filter)
        let ok: Bool = await Task.detached(priority: .userInitiated) {
            Self.ensureDirectories()
            guard let jpeg = image.jpegData(compressionQuality: 0.9) else { return false }
            let thumb = FilterRenderer.normalized(image, maxDimension: 400)
            guard let thumbJpeg = thumb.jpegData(compressionQuality: 0.7) else { return false }
            do {
                try jpeg.write(to: Self.photoURL(record.id), options: .atomic)
                try thumbJpeg.write(to: Self.thumbURL(record.id), options: .atomic)
                return true
            } catch {
                return false
            }
        }.value

        guard ok else { return nil }
        photos.insert(record, at: 0)
        persistIndex()
        return record
    }

    /// Moves an already-exported video file into the gallery and makes a
    /// thumbnail from its first frame.
    @discardableResult
    func saveVideo(from tempURL: URL, filter: FilterType) async -> StoredPhoto? {
        let record = StoredPhoto(id: UUID(), date: Date(), filter: filter, isVideo: true)
        let ok: Bool = await Task.detached(priority: .userInitiated) {
            Self.ensureDirectories()
            let dest = Self.videoURL(record.id)
            do {
                try? FileManager.default.removeItem(at: dest)
                try FileManager.default.moveItem(at: tempURL, to: dest)
            } catch {
                // Fall back to copy if move across volumes fails.
                guard (try? FileManager.default.copyItem(at: tempURL, to: dest)) != nil
                else { return false }
            }
            if let thumb = VideoTools.thumbnail(for: dest, maxDimension: 400),
               let jpeg = thumb.jpegData(compressionQuality: 0.7) {
                try? jpeg.write(to: Self.thumbURL(record.id), options: .atomic)
            }
            return true
        }.value

        guard ok else { return nil }
        photos.insert(record, at: 0)
        persistIndex()
        return record
    }

    // MARK: - Deleting

    func delete(_ photo: StoredPhoto) {
        photos.removeAll { $0.id == photo.id }
        thumbnailCache.removeObject(forKey: photo.id.uuidString as NSString)
        persistIndex()
        Task.detached(priority: .utility) {
            try? FileManager.default.removeItem(at: Self.mediaURL(for: photo))
            try? FileManager.default.removeItem(at: Self.thumbURL(photo.id))
        }
    }

    // MARK: - Reading images

    func thumbnail(for photo: StoredPhoto) async -> UIImage? {
        let key = photo.id.uuidString as NSString
        if let cached = thumbnailCache.object(forKey: key) { return cached }
        let id = photo.id
        let image: UIImage? = await Task.detached(priority: .userInitiated) {
            guard let data = try? Data(contentsOf: Self.thumbURL(id)) else { return nil }
            return UIImage(data: data)
        }.value
        if let image { thumbnailCache.setObject(image, forKey: key) }
        return image
    }

    nonisolated func fullImage(for photo: StoredPhoto) async -> UIImage? {
        let id = photo.id
        return await Task.detached(priority: .userInitiated) {
            guard let data = try? Data(contentsOf: Self.photoURL(id)) else { return nil }
            return UIImage(data: data)
        }.value
    }

    // MARK: - Export to the system Photos library (add-only)

    static func exportToPhotosLibrary(_ image: UIImage) async -> Bool {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { return false }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.creationRequestForAsset(from: image)
            }
            return true
        } catch {
            return false
        }
    }

    static func exportVideoToPhotosLibrary(_ url: URL) async -> Bool {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { return false }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
            }
            return true
        } catch {
            return false
        }
    }

    // MARK: - Private

    private func persistIndex() {
        let snapshot = photos
        Task.detached(priority: .utility) {
            Self.ensureDirectories()
            if let data = try? JSONEncoder().encode(snapshot) {
                try? data.write(to: Self.indexURL, options: .atomic)
            }
        }
    }

    nonisolated private static func ensureDirectories() {
        let fm = FileManager.default
        for dir in [baseDir, photosDir, thumbsDir] {
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        }
    }
}
