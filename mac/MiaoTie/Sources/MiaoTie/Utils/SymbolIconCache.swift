import AppKit

// MARK: - SF Symbol Icon Cache

/// Thread-safe cache for pre-configured SF Symbol images.
/// Creating `NSImage(systemSymbolName:accessibilityDescription:)` is not free —
/// doing it every time a card cell reuses causes micro-stutter during scrolling.
final class SymbolIconCache {
    static let shared = SymbolIconCache()

    private var store: [String: NSImage] = [:]
    private let lock = NSLock()

    func icon(named symbolName: String, pointSize: CGFloat, weight: NSFont.Weight) -> NSImage? {
        let key = "\(symbolName)|\(pointSize)|\(Int(weight.rawValue * 1000))"
        lock.lock()
        if let cached = store[key] {
            lock.unlock()
            return cached
        }
        lock.unlock()

        let config = NSImage.SymbolConfiguration(pointSize: pointSize, weight: weight)
        guard let img = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil)?
            .withSymbolConfiguration(config) else { return nil }

        lock.lock()
        store[key] = img
        lock.unlock()
        return img
    }

    func clear() {
        lock.lock()
        store.removeAll()
        lock.unlock()
    }
}
