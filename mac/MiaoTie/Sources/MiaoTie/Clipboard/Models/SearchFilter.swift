import Foundation

// MARK: - Search Date Range

/// Predefined date range options for clipboard search filtering.
enum SearchDateRange: String, CaseIterable, Identifiable {
    case all
    case today
    case last7Days
    case last30Days

    var id: String { rawValue }

    var label: String {
        switch self {
        case .all:       return "全部时间"
        case .today:     return "今天"
        case .last7Days: return "近 7 天"
        case .last30Days: return "近 30 天"
        }
    }

    var sfSymbol: String {
        switch self {
        case .all:       return "clock"
        case .today:     return "sun.max"
        case .last7Days: return "calendar.badge.clock"
        case .last30Days: return "calendar"
        }
    }

    /// Whether the given date falls within this range.
    func contains(_ date: Date) -> Bool {
        switch self {
        case .all:       return true
        case .today:     return Calendar.current.isDateInToday(date)
        case .last7Days:
            guard let boundary = Calendar.current.date(
                byAdding: .day, value: -7, to: Date()
            ) else { return false }
            return date >= boundary
        case .last30Days:
            guard let boundary = Calendar.current.date(
                byAdding: .day, value: -30, to: Date()
            ) else { return false }
            return date >= boundary
        }
    }
}

// MARK: - Search Filter State

/// Aggregated filter state for the clipboard search bar.
/// Content-type filtering is handled separately by FilterGroup / activeFilterIndex.
struct SearchFilterState: Equatable {
    var sourceBundleID: String?
    var dateRange: SearchDateRange

    static let `default` = SearchFilterState(
        sourceBundleID: nil,
        dateRange: .all
    )

    var isActive: Bool {
        sourceBundleID != nil || dateRange != .all
    }

    /// Number of active filter dimensions (for badge display).
    var activeCount: Int {
        var count = 0
        if sourceBundleID != nil { count += 1 }
        if dateRange != .all { count += 1 }
        return count
    }
}
