import AppKit
import Combine

// MARK: - Search History Entry

/// A single entry in the user's search history.
struct SearchHistoryEntry: Codable, Identifiable, Equatable {
    let id: UUID
    let query: String
    let timestamp: Date

    init(id: UUID = UUID(), query: String, timestamp: Date = Date()) {
        self.id = id
        self.query = query
        self.timestamp = timestamp
    }
}

// MARK: - Search Service

/// Centralised search engine for the clipboard panel.
/// Provides tokenised full-text search, source-app resolution,
/// date-range filtering and persistent search history.
final class SearchService: ObservableObject {

    static let shared = SearchService()

    // MARK: - Published State

    @Published private(set) var searchHistory: [SearchHistoryEntry] = []
    @Published private(set) var sourceApps: [SourceAppInfo] = []

    // MARK: - Constants

    private let maxHistoryCount = 20
    private let storageKey = "MiaoTie_SearchHistory"

    // MARK: - Init

    private init() {
        loadFromDisk()
    }

    // MARK: - Full-Text Search

    /// Filter clipboard items using tokenised full-text search + filter state.
    ///
    /// Search modes:
    /// - **Plain text** (default): query is split on whitespace; every token must
    ///   match at least one searchable field (AND logic). Case-insensitive,
    ///   diacritic-insensitive.
    /// - **Regex**: when the query is wrapped in `/…/`, e.g. `/\d{3}-\d{4}/`,
    ///   the content between the slashes is used as a regular expression.
    ///   Invalid regex falls back to plain-text search.
    func filterItems(
        _ items: [ClipboardItem],
        query: String,
        filter: SearchFilterState
    ) -> [ClipboardItem] {
        var result = items

        // 1. Date range
        if filter.dateRange != .all {
            result = result.filter { filter.dateRange.contains($0.timestamp) }
        }

        // 2. Source app
        if let bundleID = filter.sourceBundleID {
            result = result.filter { $0.sourceBundleID == bundleID }
        }

        // 3. Text search (regex or tokenised)
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            if let regex = parseRegexQuery(trimmed) {
                // Regex mode
                result = result.filter { item in
                    let fields = searchableFields(for: item)
                    return fields.contains { regex.firstMatch(in: $0, range: NSRange($0.startIndex..., in: $0)) != nil }
                }
            } else {
                // Plain tokenised search
                let tokens = tokenize(trimmed)
                if !tokens.isEmpty {
                    result = result.filter { item in
                        let fields = searchableFields(for: item)
                        return tokens.allSatisfy { token in
                            fields.contains { $0.localizedCaseInsensitiveContains(token) }
                        }
                    }
                }
            }
        }

        return result
    }

    /// Parse a `/pattern/` query into a cached NSRegularExpression.
    /// Returns `nil` if the query is not in regex form or the pattern is invalid.
    private func parseRegexQuery(_ query: String) -> NSRegularExpression? {
        guard query.hasPrefix("/") && query.hasSuffix("/") && query.count > 2 else { return nil }
        let pattern = String(query.dropFirst().dropLast())
        return try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
    }

    // MARK: - Source App Resolution

    /// Metadata for a source application, used in the filter UI.
    struct SourceAppInfo: Identifiable, Equatable {
        let bundleID: String
        let name: String
        let count: Int

        var id: String { bundleID }
    }

    /// Build a sorted list of unique source apps from the given items.
    func updateSourceApps(from items: [ClipboardItem]) {
        var counts: [String: Int] = [:]
        for item in items {
            guard let bundleID = item.sourceBundleID else { continue }
            counts[bundleID, default: 0] += 1
        }
        sourceApps = counts.map { bundleID, count in
            SourceAppInfo(
                bundleID: bundleID,
                name: resolveAppName(for: bundleID),
                count: count
            )
        }.sorted { $0.count > $1.count }
    }

    /// Resolve a bundle identifier to a human-readable app name.
    func resolveAppName(for bundleID: String) -> String {
        if let name = Self.knownApps[bundleID] { return name }

        if let url = NSWorkspace.shared.urlForApplication(
            withBundleIdentifier: bundleID
        ) {
            return (url.path as NSString)
                .lastPathComponent
                .replacingOccurrences(of: ".app", with: "")
        }
        return bundleID
    }

    /// Resolve a bundle identifier to its app icon (32×32 rounded-rect).
    func resolveAppIcon(for bundleID: String) -> NSImage? {
        guard let url = NSWorkspace.shared.urlForApplication(
            withBundleIdentifier: bundleID
        ) else { return nil }
        let icon = NSWorkspace.shared.icon(forFile: url.path)
        icon.size = NSSize(width: 32, height: 32)
        return icon
    }

    // Known app name overrides
    private static let knownApps: [String: String] = [
        "com.apple.Safari":              "Safari",
        "com.apple.finder":              "Finder",
        "com.apple.mail":                "邮件",
        "com.apple.Notes":               "备忘录",
        "com.apple.iChat":               "信息",
        "com.apple.Terminal":            "终端",
        "com.apple.dt.Xcode":            "Xcode",
        "com.apple.Preview":             "预览",
        "com.apple.textedit":            "文本编辑",
        "com.microsoft.VSCode":          "VS Code",
        "com.google.Chrome":             "Chrome",
        "org.mozilla.firefox":           "Firefox",
        "com.microsoft.Word":            "Word",
        "com.microsoft.Excel":           "Excel",
        "com.microsoft.Powerpoint":      "PowerPoint",
        "com.microsoft.autoupdate2":     "Microsoft Update",
        "com.tencent.xinWeChat":         "微信",
        "com.tencent.qq":               "QQ",
        "com.alibaba.DingTalkMac":       "钉钉",
        "com.bytedance.lark":            "飞书",
    ]

    // MARK: - Search History

    func addToHistory(query: String) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        searchHistory.removeAll {
            $0.query.caseInsensitiveCompare(trimmed) == .orderedSame
        }
        searchHistory.insert(SearchHistoryEntry(query: trimmed), at: 0)

        if searchHistory.count > maxHistoryCount {
            searchHistory = Array(searchHistory.prefix(maxHistoryCount))
        }
        saveToDisk()
    }

    func removeFromHistory(id: UUID) {
        searchHistory.removeAll { $0.id == id }
        saveToDisk()
    }

    func clearHistory() {
        searchHistory.removeAll()
        saveToDisk()
    }

    /// Return history entries whose query matches the given prefix.
    func suggestions(for prefix: String) -> [SearchHistoryEntry] {
        let trimmed = prefix.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return Array(searchHistory.prefix(8)) }
        return searchHistory.filter {
            $0.query.localizedCaseInsensitiveContains(trimmed)
        }.prefix(5).map { $0 }
    }

    // MARK: - Persistence

    private func saveToDisk() {
        guard let data = try? JSONEncoder().encode(searchHistory) else { return }
        UserDefaults.standard.set(data, forKey: storageKey)
    }

    private func loadFromDisk() {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let saved = try? JSONDecoder().decode(
                [SearchHistoryEntry].self, from: data
              ) else { return }
        searchHistory = saved
    }

    // MARK: - Private Helpers

    /// Split a raw search query into tokens (whitespace-separated).
    private func tokenize(_ query: String) -> [String] {
        query.lowercased()
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
    }

    /// All user-facing searchable strings for a clipboard item.
    private func searchableFields(for item: ClipboardItem) -> [String] {
        var fields = [item.content, item.displayLabel, item.type.label]
        if let bundleID = item.sourceBundleID {
            fields.append(bundleID)
            fields.append(resolveAppName(for: bundleID))
        }
        return fields
    }
}
