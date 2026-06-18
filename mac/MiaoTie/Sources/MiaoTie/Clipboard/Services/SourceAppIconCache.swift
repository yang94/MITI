import AppKit

// MARK: - Source App Icon Cache

/// Thread-safe cache that resolves a bundle identifier to its application icon.
/// Avoids repeated file-system lookups for the same app across card cells.
final class SourceAppIconCache {
    static let shared = SourceAppIconCache()

    private var store: [String: NSImage] = [:]
    private let lock = NSLock()

    private init() {}

    /// Returns a cached app icon for the given bundle identifier,
    /// or resolves it from the application bundle on disk.
    func icon(for bundleID: String) -> NSImage? {
        lock.lock()
        if let cached = store[bundleID] {
            lock.unlock()
            return cached
        }
        lock.unlock()

        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else {
            return nil
        }
        let icon = NSWorkspace.shared.icon(forFile: url.path)

        lock.lock()
        store[bundleID] = icon
        lock.unlock()
        return icon
    }

    /// Remove all cached icons (call on memory-pressure).
    func clear() {
        lock.lock()
        store.removeAll()
        lock.unlock()
    }
}
