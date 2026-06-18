import SwiftUI
import Combine

/// Animation speed preference
enum AnimationSpeed: String, CaseIterable, Identifiable, Codable {
    case fast    = "快速"
    case normal  = "标准"
    case slow    = "缓慢"

    var id: String { rawValue }

    /// Spring response (seconds)
    var response: Double {
        switch self {
        case .fast:    return 0.25
        case .normal:  return 0.40
        case .slow:    return 0.60
        }
    }

    /// Spring damping fraction
    var dampingFraction: Double {
        switch self {
        case .fast:    return 0.82
        case .normal:  return 0.75
        case .slow:    return 0.70
        }
    }

    /// CASpringAnimation parameters tuned to match Apple's native spring feel.
    /// All three presets maintain ~0.7 damping ratio (the same ratio Apple uses
    /// for system animations like Dynamic Island, sheet presentations, etc.).
    ///
    /// | preset  | stiffness | damping | mass | settlingDuration (approx) |
    /// |---------|-----------|---------|------|---------------------------|
    /// | fast    | 350       | 25      | 1.0  | ~0.35s                    |
    /// | normal  | 250       | 22      | 1.0  | ~0.55s                    |
    /// | slow    | 150       | 18      | 1.0  | ~0.80s                    |
    var springStiffness: CGFloat {
        switch self {
        case .fast:    return 350
        case .normal:  return 250
        case .slow:    return 150
        }
    }

    var springDamping: CGFloat {
        switch self {
        case .fast:    return 25
        case .normal:  return 22
        case .slow:    return 18
        }
    }

    /// Spring mass (kept at 1.0 for all presets — Apple's default).
    var springMass: CGFloat { 1.0 }

    /// Hide animation duration (matches the collapse feel).
    var hideDuration: CFTimeInterval {
        switch self {
        case .fast:    return 0.25
        case .normal:  return 0.35
        case .slow:    return 0.50
        }
    }
}

final class SettingsManager: ObservableObject {
    static let shared = SettingsManager()

    // MARK: - Published settings

    /// Max clipboard history items (50...10000)
    @Published var maxHistoryCount: Int = 500 {
        didSet { applyAndSave() }
    }

    /// Animation speed
    @Published var animationSpeed: AnimationSpeed = .normal {
        didSet { applyAndSave() }
    }

    /// Auto-start monitoring on launch
    @Published var autoStartMonitoring: Bool = true {
        didSet { applyAndSave() }
    }

    /// Show count badge in menu bar (future use)
    @Published var showCountBadge: Bool = false {
        didSet { applyAndSave() }
    }

    /// User-customized filter groups for the clipboard panel.
    /// Only enabled groups (sorted by order) are shown, plus the mandatory "全部" group.
    @Published var filterGroups: [FilterGroup] = FilterGroup.defaults {
        didSet { applyAndSave() }
    }

    // MARK: - UserDefaults keys

    private enum Key {
        static let maxHistoryCount    = "MiaoTie_Settings_MaxHistoryCount"
        static let animationSpeed     = "MiaoTie_Settings_AnimationSpeed"
        static let autoStartMonitoring = "MiaoTie_Settings_AutoStartMonitoring"
        static let showCountBadge     = "MiaoTie_Settings_ShowCountBadge"
        static let filterGroups       = "MiaoTie_Settings_FilterGroups"
    }

    private var cancellables = Set<AnyCancellable>()
    private var suppressSave = false

    private init() {
        load()
    }

    // MARK: - Persistence

    private func load() {
        let defaults = UserDefaults.standard

        // Max history count
        let savedMax = defaults.integer(forKey: Key.maxHistoryCount)
        if savedMax >= 50, savedMax <= 10000 {
            maxHistoryCount = savedMax
        }

        // Animation speed
        if let raw = defaults.string(forKey: Key.animationSpeed),
           let speed = AnimationSpeed(rawValue: raw) {
            animationSpeed = speed
        }

        // Auto-start monitoring
        if defaults.object(forKey: Key.autoStartMonitoring) != nil {
            autoStartMonitoring = defaults.bool(forKey: Key.autoStartMonitoring)
        }

        // Show count badge
        if defaults.object(forKey: Key.showCountBadge) != nil {
            showCountBadge = defaults.bool(forKey: Key.showCountBadge)
        }

        // Filter groups
        if let data = defaults.data(forKey: Key.filterGroups),
           let groups = try? JSONDecoder().decode([FilterGroup].self, from: data) {
            filterGroups = groups
        }
    }

    private func applyAndSave() {
        guard !suppressSave else { return }
        let defaults = UserDefaults.standard
        defaults.set(maxHistoryCount, forKey: Key.maxHistoryCount)
        defaults.set(animationSpeed.rawValue, forKey: Key.animationSpeed)
        defaults.set(autoStartMonitoring, forKey: Key.autoStartMonitoring)
        defaults.set(showCountBadge, forKey: Key.showCountBadge)
        if let data = try? JSONEncoder().encode(filterGroups) {
            defaults.set(data, forKey: Key.filterGroups)
        }
    }

    func resetAll() {
        suppressSave = true
        maxHistoryCount = 500
        animationSpeed = .normal
        autoStartMonitoring = true
        showCountBadge = false
        filterGroups = FilterGroup.defaults
        suppressSave = false

        let defaults = UserDefaults.standard
        [Key.maxHistoryCount,
         Key.animationSpeed,
         Key.autoStartMonitoring,
         Key.showCountBadge,
         Key.filterGroups].forEach { defaults.removeObject(forKey: $0) }
    }

    // MARK: - Filter Group Helpers

    /// Returns the active filter groups in display order:
    /// "全部" always first, then enabled groups sorted by `order`.
    var activeFilterGroups: [(label: String, icon: String, types: Set<ClipboardContentType>)] {
        var result: [(label: String, icon: String, types: Set<ClipboardContentType>)] = [
            (FilterGroup.allGroup.label, FilterGroup.allGroup.icon, FilterGroup.allGroup.types)
        ]
        let enabled = filterGroups.filter(\.enabled).sorted { $0.order < $1.order }
        for g in enabled {
            result.append((g.label, g.icon, g.types))
        }
        return result
    }

    var enabledFilterCount: Int {
        filterGroups.filter(\.enabled).count
    }

    func canEnableMoreFilters() -> Bool {
        enabledFilterCount < FilterGroup.maxFilters
    }

    func toggleFilter(id: String) {
        guard let idx = filterGroups.firstIndex(where: { $0.id == id }) else { return }
        var group = filterGroups[idx]
        if !group.enabled && !canEnableMoreFilters() { return }
        group.enabled.toggle()
        filterGroups[idx] = group
    }

    func moveFilter(id: String, up: Bool) {
        guard let idx = filterGroups.firstIndex(where: { $0.id == id }) else { return }
        let target = up ? idx - 1 : idx + 1
        guard target >= 0, target < filterGroups.count else { return }
        var groups = filterGroups
        // Swap orders
        let tmp = groups[idx].order
        groups[idx].order = groups[target].order
        groups[target].order = tmp
        // Swap positions in array
        groups.swapAt(idx, target)
        filterGroups = groups
    }
}
