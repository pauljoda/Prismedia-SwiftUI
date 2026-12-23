import CoreGraphics
import Foundation

final class RemoteArtworkCache: @unchecked Sendable {
    private struct DecodedKey: Hashable {
        let url: URL
        let maxPixelSize: Int
    }

    private struct DecodedImage {
        let image: CGImage
        let byteCost: Int
        var lastUse: Int
    }

    private let dataStorage = NSCache<NSURL, NSData>()
    private let decodedLock = NSLock()
    private let compressedByteCostLimit: Int
    private let decodedByteCostLimit: Int
    private var decodedImages: [DecodedKey: DecodedImage] = [:]
    /// Counts uses, so that the image used longest ago has the lowest number.
    private var decodedUses = 0
    private var decodedByteCost = 0

    init(countLimit: Int, compressedByteCostLimit: Int, decodedByteCostLimit: Int) {
        dataStorage.countLimit = countLimit
        self.compressedByteCostLimit = max(0, compressedByteCostLimit)
        dataStorage.totalCostLimit = self.compressedByteCostLimit
        self.decodedByteCostLimit = max(0, decodedByteCostLimit)
    }

    func data(for url: URL) -> Data? {
        dataStorage.object(forKey: url as NSURL).map { $0 as Data }
    }

    func store(_ data: Data, for url: URL) {
        guard data.count <= compressedByteCostLimit else { return }
        dataStorage.setObject(data as NSData, forKey: url as NSURL, cost: data.count)
    }

    func image(for url: URL, maxPixelSize: Int) -> CGImage? {
        let key = DecodedKey(url: url, maxPixelSize: maxPixelSize)
        return decodedLock.withLock {
            guard let index = decodedImages.index(forKey: key) else { return nil }
            decodedUses += 1
            decodedImages.values[index].lastUse = decodedUses
            return decodedImages.values[index].image
        }
    }

    func store(_ image: CGImage, for url: URL, maxPixelSize: Int) {
        let key = DecodedKey(url: url, maxPixelSize: maxPixelSize)
        let byteCost = image.bytesPerRow.multipliedReportingOverflow(by: image.height)
        guard !byteCost.overflow else { return }
        decodedLock.withLock {
            removeDecodedImage(for: key)
            guard byteCost.partialValue <= decodedByteCostLimit else { return }
            decodedUses += 1
            decodedImages[key] = DecodedImage(image: image, byteCost: byteCost.partialValue, lastUse: decodedUses)
            decodedByteCost += byteCost.partialValue
            evictDecodedImagesToBudget()
        }
    }

    func removeAll() {
        dataStorage.removeAllObjects()
        decodedLock.withLock {
            decodedImages.removeAll()
            decodedByteCost = 0
        }
    }

    private func evictDecodedImagesToBudget() {
        guard decodedByteCost > decodedByteCostLimit else { return }
        for (key, _) in decodedImages.sorted(by: { $0.value.lastUse < $1.value.lastUse }) {
            removeDecodedImage(for: key)
            if decodedByteCost <= decodedByteCostLimit { return }
        }
    }

    private func removeDecodedImage(for key: DecodedKey) {
        decodedByteCost -= decodedImages.removeValue(forKey: key)?.byteCost ?? 0
    }
}
