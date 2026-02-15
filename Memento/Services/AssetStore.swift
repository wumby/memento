import Foundation
import SwiftUI

struct AssetRecord {
    let id: String
    let originalURL: URL
    let thumbnailURL: URL
}

final class AssetStore: ObservableObject {
    static let shared = AssetStore()

    private let fileManager = FileManager.default
    private let baseURL: URL
    private let originalsURL: URL
    private let thumbnailsURL: URL
    private let cache = NSCache<NSString, UIImage>()

    init() {
        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        baseURL = appSupport.appendingPathComponent("MementoAssets", isDirectory: true)
        originalsURL = baseURL.appendingPathComponent("Originals", isDirectory: true)
        thumbnailsURL = baseURL.appendingPathComponent("Thumbnails", isDirectory: true)
        ensureDirectories()
    }

    private func ensureDirectories() {
        [baseURL, originalsURL, thumbnailsURL].forEach { url in
            if !fileManager.fileExists(atPath: url.path) {
                try? fileManager.createDirectory(at: url, withIntermediateDirectories: true)
            }
        }
    }

    func saveImageData(_ data: Data) async throws -> AssetRecord {
        ensureDirectories()
        let id = UUID().uuidString
        let originalURL = originalsURL.appendingPathComponent("\(id).jpg")
        let thumbnailURL = thumbnailsURL.appendingPathComponent("\(id).jpg")

        try data.write(to: originalURL, options: [.atomic])
        Task.detached(priority: .utility) { [thumbnailURL] in
            guard let image = UIImage(data: data),
                  let thumb = image.scaled(toMaxDimension: 600),
                  let thumbData = thumb.jpegData(compressionQuality: 0.82) else { return }
            try? thumbData.write(to: thumbnailURL, options: [.atomic])
        }

        return AssetRecord(id: id, originalURL: originalURL, thumbnailURL: thumbnailURL)
    }

    func originalURL(for id: String) -> URL {
        originalsURL.appendingPathComponent("\(id).jpg")
    }

    func thumbnailURL(for id: String) -> URL {
        thumbnailsURL.appendingPathComponent("\(id).jpg")
    }

    func thumbnailImage(for id: String) -> UIImage? {
        if let cached = cache.object(forKey: id as NSString) {
            return cached
        }
        let url = thumbnailURL(for: id)
        guard let image = UIImage(contentsOfFile: url.path) else { return nil }
        cache.setObject(image, forKey: id as NSString)
        return image
    }

    func deleteAsset(id: String) {
        let original = originalURL(for: id)
        let thumb = thumbnailURL(for: id)
        try? fileManager.removeItem(at: original)
        try? fileManager.removeItem(at: thumb)
        cache.removeObject(forKey: id as NSString)
    }

    func cleanupOrphanedAssets(usedAssetIds: Set<String>) {
        ensureDirectories()
        let originals = (try? fileManager.contentsOfDirectory(at: originalsURL, includingPropertiesForKeys: nil)) ?? []
        let thumbnails = (try? fileManager.contentsOfDirectory(at: thumbnailsURL, includingPropertiesForKeys: nil)) ?? []

        for url in originals {
            let id = url.deletingPathExtension().lastPathComponent
            if !usedAssetIds.contains(id) {
                try? fileManager.removeItem(at: url)
            }
        }
        for url in thumbnails {
            let id = url.deletingPathExtension().lastPathComponent
            if !usedAssetIds.contains(id) {
                try? fileManager.removeItem(at: url)
            }
        }
    }
}

extension AssetStore {
    func collectUsedAssetIds(from elements: [Element]) -> Set<String> {
        Set(elements.compactMap { $0.assetId })
    }
}

private extension UIImage {
    func scaled(toMaxDimension maxDimension: CGFloat) -> UIImage? {
        let maxSide = max(size.width, size.height)
        let scale = maxDimension / maxSide
        let newSize = CGSize(width: size.width * scale, height: size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: newSize)
        return renderer.image { _ in
            draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}
