import Foundation

// MARK: - Filter Group Model

/// A user-configurable clipboard filter group.
/// Stores which content types belong to a filter tab shown in the clipboard panel.
struct FilterGroup: Codable, Identifiable, Equatable, Hashable {
    var id: String
    var label: String
    var icon: String
    var types: Set<ClipboardContentType>

    /// Whether the user has enabled this group (shown in the filter bar)
    var enabled: Bool

    /// Sort order (lower = first after "全部")
    var order: Int

    init(id: String, label: String, icon: String, types: Set<ClipboardContentType>,
         enabled: Bool = true, order: Int = 0) {
        self.id = id
        self.label = label
        self.icon = icon
        self.types = types
        self.enabled = enabled
        self.order = order
    }

    // MARK: - Default Presets

    /// Default built-in filter groups (shown when no user customization exists)
    static let defaults: [FilterGroup] = [
        FilterGroup(id: "text",    label: "文本", icon: "text.alignleft",
                    types: [.text, .txt, .url, .email, .number, .color, .markdown], order: 0),
        FilterGroup(id: "code",    label: "代码", icon: "chevron.left.forwardslash.chevron.right",
                    types: [.code, .json, .swift, .ios, .android], order: 1),
        FilterGroup(id: "image",   label: "图片", icon: "photo.fill",
                    types: [.image], order: 2),
        FilterGroup(id: "file",    label: "文件", icon: "doc.fill",
                    types: [.document, .spreadsheet, .pdf, .txt, .folder, .model3d, .markdown, .unknown], order: 3),
        FilterGroup(id: "link",    label: "链接", icon: "link",
                    types: [.url, .email], order: 4),
        FilterGroup(id: "address", label: "地址", icon: "mappin.and.ellipse",
                    types: [.address], order: 5),
        FilterGroup(id: "archive", label: "压缩", icon: "archivebox.fill",
                    types: [.archive], order: 6),
    ]

    /// The "全部" group — always present, always first, never removable.
    static let allGroup = FilterGroup(
        id: "all", label: "全部", icon: "square.grid.2x2",
        types: Set(ClipboardContentType.allCases),
        enabled: true, order: -1
    )

    /// Max number of filter groups a user can enable
    static let maxFilters = 15
}
