import AppKit

// MARK: - Image Decode Cache

/// Thread-safe cache for decoded NSImages. Avoids re-decoding the same image data
/// on the main thread, which is the primary cause of UI stutter when many image
/// clipboard items are displayed.
final class ImageDecodeCache {
    static let shared = ImageDecodeCache()

    private var store: [UUID: NSImage] = [:]
    private let lock = NSLock()

    /// Returns a cached image synchronously, decoding on the calling thread if not cached.
    func image(for id: UUID, data: Data) -> NSImage? {
        if let cached = lock.withLock({ store[id] }) {
            return cached
        }

        guard let img = NSImage(data: data) else { return nil }

        lock.withLock { store[id] = img }
        return img
    }

    /// Decodes an image on a background thread and caches the result.
    func loadImage(for id: UUID, data: Data) async -> NSImage? {
        if let cached = lock.withLock({ store[id] }) {
            return cached
        }

        let decoded = await Task.detached(priority: .userInitiated) {
            NSImage(data: data)
        }.value

        guard let img = decoded else { return nil }

        lock.withLock { store[id] = img }
        return img
    }

    /// Evict a single entry.
    func remove(id: UUID) {
        _ = lock.withLock {
            store.removeValue(forKey: id)
        }
    }

    /// Drop all cached images (call on memory-pressure).
    func clear() {
        lock.withLock {
            store.removeAll()
        }
    }
}

// MARK: - Clipboard Item

struct ClipboardItem: Identifiable, Codable, Equatable {
    let id: UUID
    let content: String
    var timestamp: Date
    let type: ClipboardContentType
    let imageData: Data?
    /// Bundle identifier of the source application (e.g. "com.apple.Safari").
    let sourceBundleID: String?

    init(id: UUID = UUID(), content: String, timestamp: Date = Date(),
         type: ClipboardContentType? = nil, imageData: Data? = nil,
         sourceBundleID: String? = nil) {
        self.id = id
        self.content = content
        self.timestamp = timestamp
        self.imageData = imageData
        self.sourceBundleID = sourceBundleID
        if imageData != nil {
            self.type = .image
        } else if let explicitType = type {
            self.type = explicitType
        } else {
            let detected = ClipboardContentType.detect(from: content)
            // Refine generic .code based on source app
            if detected == .code {
                self.type = Self.refineCodeType(detected, sourceBundleID: sourceBundleID, content: content)
            } else {
                self.type = detected
            }
        }
    }

    /// Refine a generic `.code` type using source app context and file extension.
    private static func refineCodeType(_ base: ClipboardContentType,
                                        sourceBundleID: String?,
                                        content: String) -> ClipboardContentType {
        // Xcode → Swift (most Xcode code is Swift nowadays)
        if let bundleID = sourceBundleID, bundleID == "com.apple.dt.Xcode" {
            // Check if content looks more like Obj-C than Swift
            let lower = content.lowercased()
            let hasObjCSig = lower.contains("@interface") || lower.contains("@implementation")
                || lower.contains("@synthesize") || lower.contains("#import <")
            if hasObjCSig {
                return .ios
            }
            return .swift
        }
        // Android Studio
        if let bundleID = sourceBundleID, bundleID == "com.google.android.studio" {
            return .android
        }
        // Check file extension as fallback (e.g. pasted from Finder)
        let lower = content.lowercased()
        if lower.hasSuffix(".swift") {
            return .swift
        }
        if lower.hasSuffix(".m") || lower.hasSuffix(".mm") {
            return .ios
        }
        if lower.hasSuffix(".kt") || lower.hasSuffix(".kts") || lower.hasSuffix(".java") {
            return .android
        }
        return base
    }

    /// Convenience: reconstruct NSImage from stored data (thread-safe, cached).
    var previewImage: NSImage? {
        guard let data = imageData else { return nil }
        return ImageDecodeCache.shared.image(for: id, data: data)
    }

    /// Display label — for file paths show the extension; for code/snippets show type.
    var displayLabel: String {
        // File path → always show file extension (SWIFT, KT, TXT, MD, etc.)
        if content.hasPrefix("/") || content.hasPrefix("~/") {
            var isDir: ObjCBool = false
            let expanded = (content as NSString).expandingTildeInPath
            if FileManager.default.fileExists(atPath: expanded, isDirectory: &isDir),
               isDir.boolValue {
                return "文件夹"  // directory has no extension
            }
            let ext = (content as NSString).pathExtension.uppercased()
            if !ext.isEmpty { return ext }
        }
        return type.label
    }

    /// Display content — for file paths, show only filename + extension
    var displayContent: String {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("/") || trimmed.hasPrefix("~/") {
            return (trimmed as NSString).lastPathComponent
        }
        return trimmed
    }

    static func == (lhs: ClipboardItem, rhs: ClipboardItem) -> Bool {
        lhs.id == rhs.id
    }

    // MARK: Codable — backward compatible with old data missing fields

    enum CodingKeys: String, CodingKey {
        case id, content, timestamp, type, imageData, sourceBundleID
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        content = try container.decode(String.self, forKey: .content)
        timestamp = try container.decode(Date.self, forKey: .timestamp)
        imageData = try container.decodeIfPresent(Data.self, forKey: .imageData)
        sourceBundleID = try container.decodeIfPresent(String.self, forKey: .sourceBundleID)

        let storedType = try container.decodeIfPresent(ClipboardContentType.self, forKey: .type)

        // Re-detect on decode to pick up detection improvements.
        // Upgrade .code → .swift/.ios/.android, and .ios → .swift (old data).
        if let stored = storedType {
            let reDetected = ClipboardContentType.detect(from: content)
            if stored == .code && (reDetected == .swift || reDetected == .ios || reDetected == .android) {
                type = reDetected
            } else if stored == .code {
                type = ClipboardItem.refineCodeType(stored, sourceBundleID: sourceBundleID, content: content)
            } else if stored == .ios, reDetected == .swift {
                type = .swift
            } else {
                type = stored
            }
        } else {
            type = ClipboardContentType.detect(from: content)
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(content, forKey: .content)
        try container.encode(timestamp, forKey: .timestamp)
        try container.encode(type, forKey: .type)
        try container.encodeIfPresent(imageData, forKey: .imageData)
        try container.encodeIfPresent(sourceBundleID, forKey: .sourceBundleID)
    }
}
