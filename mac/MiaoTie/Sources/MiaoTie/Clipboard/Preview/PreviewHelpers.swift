import AppKit
import SwiftUI

// MARK: - Preview Helpers

/// Shared utility functions for preview content views.
enum PreviewHelpers {

    /// Format a character count for display (e.g., "1.2K").
    static func formattedCount(_ n: Int) -> String {
        if n < 1000 { return "\(n)" }
        return String(format: "%.1fK", Double(n) / 1000.0)
    }

    /// Format text statistics (lines + characters).
    static func previewTextStats(for text: String) -> String {
        let lines = text.components(separatedBy: "\n")
        let chars = text.count
        var parts: [String] = []
        parts.append("\(lines.count) 行")
        if chars < 1000 { parts.append("\(chars) 字符") }
        else { parts.append(String(format: "%.1fK 字符", Double(chars) / 1000.0)) }
        return parts.joined(separator: " · ")
    }

    /// Relative time string for preview timestamps.
    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日"
        return f
    }()

    static func previewTimeString(from date: Date) -> String {
        let now = Date()
        let diff = Int(now.timeIntervalSince(date))
        if diff < 0 { return "刚刚" }
        if diff < 60 { return "刚刚" }
        if diff < 3600 { return "\(diff / 60)分钟前" }
        if diff < 86400 { return "\(diff / 3600)小时前" }
        let days = diff / 86400
        if days < 30 { return "\(days)天前" }
        return dateFormatter.string(from: date)
    }

    /// Check if a file extension is a 3D model format.
    static func is3DModelFile(ext: String) -> Bool {
        let exts: Set<String> = ["usdz", "usda", "usdc", "obj", "gltf", "glb", "stl", "dae", "abc", "fbx"]
        return exts.contains(ext)
    }

    /// Check if a file extension is text-readable.
    static func isTextReadableFile(ext: String) -> Bool {
        PreviewContentLoader.textReadableExts.contains(ext)
    }

    /// Check if a file extension is a Markdown format.
    static func isMarkdownFile(ext: String) -> Bool {
        let mdExts: Set<String> = ["md", "markdown"]
        return mdExts.contains(ext)
    }

    /// Check if a file extension is a playable video format.
    static func isVideoFile(ext: String) -> Bool {
        let videoExts: Set<String> = ["mp4", "mov", "m4v", "avi", "mkv", "webm", "wmv", "flv", "3gp", "ogv"]
        return videoExts.contains(ext)
    }

    /// Resolve a file path string (supports ~/ expansion).
    static func resolvedFilePath(for content: String) -> String? {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("/") || trimmed.hasPrefix("~/") else { return nil }
        let expanded = trimmed.hasPrefix("~/")
            ? (trimmed as NSString).expandingTildeInPath
            : trimmed
        guard FileManager.default.fileExists(atPath: expanded) else { return nil }
        return expanded
    }

    /// Get file attributes for a path.
    static func fileAttributes(for path: String) -> [FileAttributeKey: Any]? {
        try? FileManager.default.attributesOfItem(atPath: path)
    }
}
