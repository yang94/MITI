import AppKit
import SwiftUI

final class ClipboardManager: ObservableObject {
    static let shared = ClipboardManager()

    @Published var items: [ClipboardItem] = []
    /// number of items (not @Published — derived from items by consumers)
    private(set) var clipCount: Int = 0

    /// Fired on main thread when a new (or moved-to-top) clipboard item is detected.
    var onNewItemDetected: ((ClipboardItem) -> Void)?

    private var lastChangeCount: Int = 0
    private var timer: Timer?
    private var isEnabled = false

    /// Bundle ID of the last frontmost application that is NOT MiaoTie itself.
    /// Updated via `NSWorkspace.didActivateApplicationNotification`, so it always
    /// reflects the app the user was *just* using before MiaoTie activated.
    private var lastActiveAppBundleID: String?

    private let storageKey = "MiaoTie_ClipboardHistory"

    private var maxItems: Int {
        SettingsManager.shared.maxHistoryCount
    }

    private init() {
        loadFromDisk()
        lastChangeCount = NSPasteboard.general.changeCount

        // Track the last non-MiaoTie app for accurate source attribution
        let selfBundleID = Bundle.main.bundleIdentifier
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let self else { return }
            if let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
               let bundleID = app.bundleIdentifier,
               bundleID != selfBundleID {
                self.lastActiveAppBundleID = bundleID
            }
        }
    }

    func startMonitoring() {
        guard !isEnabled else { return }
        isEnabled = true
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.checkPasteboard()
        }
    }

    func stopMonitoring() {
        isEnabled = false
        timer?.invalidate()
        timer = nil
    }

    /// Convert NSImage to PNG data
    private func pngFromImage(_ image: NSImage) -> Data? {
        guard let tiffRep = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiffRep),
              let png = bitmap.representation(using: .png, properties: [:]) else { return nil }
        return png
    }

    /// Resolve file URLs (especially file-reference URLs like `file:///.file/id=...`) to real paths.
    private func resolveFileURL(_ url: URL) -> URL? {
        // If already a real path URL, return as-is
        if url.isFileURL && !url.path.isEmpty {
            let path = url.path
            if path.hasPrefix("/") && FileManager.default.isReadableFile(atPath: path) {
                return url
            }
        }
        // Try filePathURL (converts file-reference URLs to path-based URLs)
        if let pathURL = (url as NSURL).filePathURL {
            let path = pathURL.path
            if path.hasPrefix("/") && FileManager.default.isReadableFile(atPath: path) {
                return pathURL
            }
        }
        // Try getting the standard path from NSURL
        let nsPath = (url as NSURL).path
        if let nsPath = nsPath, nsPath.hasPrefix("/"),
           FileManager.default.isReadableFile(atPath: nsPath) {
            return URL(fileURLWithPath: nsPath)
        }
        return nil
    }

    /// Extract ALL real file paths from the pasteboard (Finder ⌘C, etc.)
    /// Returns deduplicated list — supports multi-file copy.
    private func extractFilePaths(from pasteboard: NSPasteboard) -> [String] {
        let pb = pasteboard
        var found: [String] = []

        // -- Path 1: readObjects(forClasses: [NSURL.self]) --
        if let urls = pb.readObjects(forClasses: [NSURL.self], options: nil) as? [NSURL] {
            for nsurl in urls {
                let url = nsurl as URL
                print("[妙贴] path1 readObjects(NSURL): \(url.absoluteString)")
                if let resolved = resolveFileURL(url) {
                    let path = resolved.path
                    if !found.contains(path) { found.append(path) }
                }
            }
            if !found.isEmpty { return found }
        }

        // -- Path 2: NSFilenamesPboardType (Finder's native multi-file list) --
        let filenamesType = NSPasteboard.PasteboardType("NSFilenamesPboardType")
        if let plist = pb.propertyList(forType: filenamesType) {
            print("[妙贴] path2 propertyList: \(type(of: plist)) = \(plist)")
            let paths: [String]
            if let arr = plist as? [String] { paths = arr }
            else if let str = plist as? String { paths = [str] }
            else { paths = [] }
            for path in paths where !path.isEmpty {
                if FileManager.default.isReadableFile(atPath: path), !found.contains(path) {
                    found.append(path)
                }
            }
            if !found.isEmpty { return found }
        }
        if let data = pb.data(forType: filenamesType) {
            let plistObj = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil)
            print("[妙贴] path2 data plist: \(type(of: plistObj ?? "nil" as AnyObject))")
            let paths: [String]
            if let arr = plistObj as? [String] { paths = arr }
            else if let str = plistObj as? String { paths = [str] }
            else { paths = [] }
            for path in paths where !path.isEmpty {
                if FileManager.default.isReadableFile(atPath: path), !found.contains(path) {
                    found.append(path)
                }
            }
            if !found.isEmpty { return found }
        }

        // -- Path 3: public.file-url --
        let fileURLType = NSPasteboard.PasteboardType.fileURL
        if let data = pb.data(forType: fileURLType),
           let urlStr = String(data: data, encoding: .utf8),
           let url = URL(string: urlStr) {
            print("[妙贴] path3 public.file-url: \(urlStr)")
            if let resolved = resolveFileURL(url) {
                let path = resolved.path
                if !found.contains(path) { found.append(path) }
                return found
            }
        }

        // -- Path 4: iterate pasteboardItems --
        if let items = pb.pasteboardItems {
            for pbitem in items {
                if let data = pbitem.data(forType: filenamesType) {
                    let plistObj = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil)
                    let paths: [String]
                    if let arr = plistObj as? [String] { paths = arr }
                    else if let str = plistObj as? String { paths = [str] }
                    else { paths = [] }
                    for path in paths where !path.isEmpty {
                        if FileManager.default.isReadableFile(atPath: path), !found.contains(path) {
                            found.append(path)
                        }
                    }
                }
                if let data = pbitem.data(forType: fileURLType),
                   let urlStr = String(data: data, encoding: .utf8),
                   let url = URL(string: urlStr) {
                    if let resolved = resolveFileURL(url) {
                        let path = resolved.path
                        if !found.contains(path) { found.append(path) }
                    }
                }
            }
        }

        print("[妙贴] file paths found: \(found.count)")
        return found
    }

    // Image file extensions
    private let imageExtensions: Set<String> = [
        "png", "jpg", "jpeg", "gif", "bmp", "webp", "tiff",
        "tif", "heic", "heif", "svg", "ico", "raw", "psd", "cr2", "nef"
    ]

    private func checkPasteboard() {
        let pb = NSPasteboard.general
        guard pb.changeCount != lastChangeCount else { return }
        lastChangeCount = pb.changeCount

        // Use the last active non-MiaoTie app (tracked via didActivateApplication),
        // NOT the current frontmost app (which may be MiaoTie itself by now).
        // Fall back to frontmostApplication when lastActiveAppBundleID is nil
        // (e.g. on first launch, before any didActivate notification has fired).
        let sourceBundleID: String? = {
            if let cached = lastActiveAppBundleID { return cached }
            let fm = NSWorkspace.shared.frontmostApplication
            if fm?.bundleIdentifier != Bundle.main.bundleIdentifier {
                return fm?.bundleIdentifier
            }
            return nil
        }()

        let textContent = pb.string(forType: .string)?.trimmingCharacters(in: .whitespacesAndNewlines)

        // --- Step 1: Extract ALL file paths (multi-file support) ---
        let resolvedFilePaths = extractFilePaths(from: pb)
        if !resolvedFilePaths.isEmpty {
            print("[妙贴] resolvedFilePaths = \(resolvedFilePaths)")
        }

        // --- Step 2: Build items per path, with image detection ---
        var newItems: [ClipboardItem] = []

        if !resolvedFilePaths.isEmpty {
            for filePath in resolvedFilePaths {
                let ext = URL(fileURLWithPath: filePath).pathExtension.lowercased()
                var imgData: Data? = nil
                if imageExtensions.contains(ext),
                   let img = NSImage(contentsOfFile: filePath) {
                    imgData = pngFromImage(img)
                }
                // Check if it's a directory
                var isDir: ObjCBool = false
                let exists = FileManager.default.fileExists(atPath: filePath, isDirectory: &isDir)
                let detectedType: ClipboardContentType? = (exists && isDir.boolValue) ? .folder : nil

                newItems.append(ClipboardItem(
                    id: UUID(),
                    content: filePath,
                    timestamp: Date(),
                    type: detectedType,
                    imageData: imgData,
                    sourceBundleID: sourceBundleID
                ))
            }
        } else if let image = pb.readObjects(forClasses: [NSImage.self], options: nil)?.first as? NSImage,
                  let imgData = pngFromImage(image) {
            // Direct image from pasteboard (browser "copy image", screenshot, etc.)
            newItems.append(ClipboardItem(
                id: UUID(),
                content: "[图片]",
                timestamp: Date(),
                type: .image,
                imageData: imgData,
                sourceBundleID: sourceBundleID
            ))
        } else if let text = textContent, !text.isEmpty {
            newItems.append(ClipboardItem(
                id: UUID(),
                content: text,
                timestamp: Date(),
                type: nil,
                imageData: nil,
                sourceBundleID: sourceBundleID
            ))
        } else {
            return
        }

        // --- Step 3: Smart dedup — move existing items to top, add new ones ---
        DispatchQueue.main.async {
            for newItem in newItems.reversed() {
                self.upsertItem(newItem)
            }
            if self.items.count > self.maxItems {
                self.items = Array(self.items.prefix(self.maxItems))
            }
            self.clipCount = self.items.count
            self.saveToDisk()

            // Notify the copy pill to appear
            if let firstItem = self.items.first {
                self.onNewItemDetected?(firstItem)
            }
        }
    }

    /// Insert item at top, or move existing item with same content to top.
    private func upsertItem(_ item: ClipboardItem) {
        if let existingIdx = items.firstIndex(where: { $0.content == item.content }) {
            // Same content already exists → move to top, update timestamp
            var moved = items.remove(at: existingIdx)
            moved.timestamp = Date()
            items.insert(moved, at: 0)
        } else {
            items.insert(item, at: 0)
        }
    }

    func copyToClipboard(_ item: ClipboardItem) {
        let pb = NSPasteboard.general
        pb.clearContents()

        let isFilePath = item.content.hasPrefix("/")
            && FileManager.default.fileExists(atPath: item.content)

        if isFilePath {
            // File / folder: write as file URL so Finder can paste/move it
            let url = URL(fileURLWithPath: item.content)
            pb.writeObjects([url as NSURL])
            pb.setString(item.content, forType: .string)
        }

        if let imageData = item.imageData, let image = NSImage(data: imageData) {
            // Image: write actual image so apps get the picture, not a path string
            pb.writeObjects([image])
            if let tiff = image.tiffRepresentation {
                pb.setData(tiff, forType: .tiff)
            }
            pb.setData(imageData, forType: .png)
        }

        // Always include plain text as a fallback
        if !isFilePath {
            pb.setString(item.content, forType: .string)
        }
    }

    func deleteItem(_ item: ClipboardItem) {
        items.removeAll { $0.id == item.id }
        clipCount = items.count
        saveToDisk()
    }

    func clearAll() {
        items.removeAll()
        clipCount = 0
        saveToDisk()
    }

    // MARK: - Persistence

    private func saveToDisk() {
        guard let data = try? JSONEncoder().encode(items) else { return }
        UserDefaults.standard.set(data, forKey: storageKey)
    }

    private func loadFromDisk() {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let saved = try? JSONDecoder().decode([ClipboardItem].self, from: data) else { return }
        items = saved
        clipCount = saved.count
    }
}
