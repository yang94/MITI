import Foundation

// MARK: - Cached File Info

/// All file-system metadata for the preview pane, pre-computed off the main thread
/// so that `body` evaluation never blocks on `FileManager` calls.
struct CachedFileInfo: Equatable {
    let itemId: UUID
    let isPath: Bool
    let resolvedPath: String?
    let fileName: String?
    let ext: String?
    let fileSizeStr: String?
    let metadataStr: String
    let isDir: Bool
    let modDate: Date?
    let modDateStr: String?

    static let empty = CachedFileInfo(
        itemId: UUID(),
        isPath: false, resolvedPath: nil, fileName: nil, ext: nil,
        fileSizeStr: nil, metadataStr: "",
        isDir: false, modDate: nil, modDateStr: nil
    )

    static func compute(for item: ClipboardItem) async -> CachedFileInfo {
        await Task.detached(priority: .userInitiated) {
            let trimmed = item.content.trimmingCharacters(in: .whitespacesAndNewlines)
            let isPath = trimmed.hasPrefix("/") || trimmed.hasPrefix("~/")

            // --- File path branch ---
            if isPath {
                let expanded = trimmed.hasPrefix("~/")
                    ? (trimmed as NSString).expandingTildeInPath
                    : trimmed
                guard FileManager.default.fileExists(atPath: expanded) else {
                    return CachedFileInfo(
                        itemId: item.id, isPath: true, resolvedPath: nil,
                        fileName: (trimmed as NSString).lastPathComponent, ext: nil,
                        fileSizeStr: nil, metadataStr: "文件",
                        isDir: false, modDate: nil, modDateStr: nil
                    )
                }

                let attrs = (try? FileManager.default.attributesOfItem(atPath: expanded))
                let size = attrs?[.size] as? Int64
                let sizeStr = size.map { ByteCountFormatter.string(fromByteCount: $0, countStyle: .file) }
                let modDate = attrs?[.modificationDate] as? Date
                let isDir = (attrs?[.type] as? FileAttributeType) == .typeDirectory

                let modStr: String? = {
                    guard let d = modDate else { return nil }
                    let df = DateFormatter()
                    df.locale = Locale(identifier: "zh_CN")
                    df.dateFormat = "yyyy/M/d HH:mm"
                    return "修改于 \(df.string(from: d))"
                }()

                let metaStr = sizeStr ?? (isDir ? "文件夹" : "文件")
                let ext = URL(fileURLWithPath: expanded).pathExtension.lowercased()

                return CachedFileInfo(
                    itemId: item.id, isPath: true, resolvedPath: expanded,
                    fileName: (expanded as NSString).lastPathComponent, ext: ext.isEmpty ? nil : ext,
                    fileSizeStr: sizeStr, metadataStr: metaStr,
                    isDir: isDir, modDate: modDate, modDateStr: modStr
                )
            }

            // --- Text/content branch ---
            let charCount = trimmed.count
            let metaStr: String = {
                if charCount == 0 { return "" }
                if item.type == .image { return "" }
                if charCount < 1000 { return "\(charCount) 字符" }
                let k = Double(charCount) / 1000.0
                return String(format: "%.1fK 字符", k)
            }()

            return CachedFileInfo(
                itemId: item.id, isPath: false, resolvedPath: nil,
                fileName: nil, ext: nil,
                fileSizeStr: nil, metadataStr: metaStr,
                isDir: false, modDate: nil, modDateStr: nil
            )
        }.value
    }
}
