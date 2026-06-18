import AppKit
import SwiftUI

// MARK: - Settings Section Enum

enum SettingsSection: String, CaseIterable, Identifiable {
    case clipboard  = "灵动板"
    case appearance = "外观"
    case general   = "通用"
    case about     = "关于"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .clipboard:  return "rectangle.on.rectangle"
        case .appearance: return "circle.lefthalf.filled"
        case .general:    return "switch.2"
        case .about:      return "info.circle"
        }
    }
}

// MARK: - Clipboard Settings Section

struct ClipboardSettingsSection: View {
    @ObservedObject var settings: SettingsManager
    @Binding var maxCountSlider: Double

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {
                historyCard
                filterCard
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 6)
        }
    }

    // MARK: - History Card

    private var historyCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 14) {
                clipboardHeader
                sliderTrack
                sliderLabels
                descriptionHint
            }
            .padding(16)
        }
    }

    // MARK: - Filter Card

    private var filterCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 10) {
                filterHeader

                Divider().opacity(0.08)

                VStack(spacing: 6) {
                    ForEach(Array(settings.filterGroups.enumerated()), id: \.element.id) { idx, group in
                        GlassFilterRow(
                            group: group,
                            isFirst: idx == 0,
                            isLast: idx == settings.filterGroups.count - 1,
                            onToggle: { settings.toggleFilter(id: group.id) },
                            onMoveUp: { settings.moveFilter(id: group.id, up: true) },
                            onMoveDown: { settings.moveFilter(id: group.id, up: false) },
                            typeSummary: typeSummary(for: group)
                        )
                    }
                }

                HStack(spacing: 4) {
                    Image(systemName: "info.circle.fill")
                        .font(.system(size: 9))
                        .foregroundColor(DesignSystem.accent.opacity(0.4))
                    Text("\"全部\"固定显示在最前，不可移除；最多启用 \(FilterGroup.maxFilters) 个分类")
                        .font(.system(size: 10))
                }
                .foregroundColor(.secondary.opacity(0.4))
            }
            .padding(16)
        }
    }

    private var clipboardHeader: some View {
        HStack(spacing: 6) {
            Image(systemName: "clock.badge")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(DesignSystem.accent)
            Text("历史记录")
                .font(.system(size: 13, weight: .semibold))
            Spacer()
            Text("\(Int(maxCountSlider)) 条")
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundColor(DesignSystem.accent)
                .contentTransition(.numericText())
                .animation(.spring(response: 0.3, dampingFraction: 0.7), value: Int(maxCountSlider))
        }
    }

    private var sliderTrack: some View {
        VStack(spacing: 2) {
            ZStack {
                Capsule()
                    .fill(Color.primary.opacity(0.06))
                    .frame(height: 6)

                Capsule()
                    .fill(sliderGradient)
                    .frame(height: 6)
                    .scaleEffect(x: (maxCountSlider - 50) / 9950, y: 1, anchor: .leading)
                    .animation(.spring(response: 0.3, dampingFraction: 0.7), value: maxCountSlider)
            }

            Slider(value: $maxCountSlider, in: 50...10000, step: 10) { editing in
                if !editing {
                    settings.maxHistoryCount = Int(maxCountSlider)
                }
            }
            .controlSize(.small)
        }
    }

    private var sliderGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color(NSColor(calibratedRed: 0.4, green: 0.5, blue: 1.0, alpha: 0.8)),
                Color(NSColor(calibratedRed: 0.65, green: 0.4, blue: 1.0, alpha: 0.8)),
            ],
            startPoint: .leading,
            endPoint: .trailing
        )
    }

    private var sliderLabels: some View {
        HStack {
            Label("50 条", systemImage: "tortoise")
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(.secondary.opacity(0.5))
            Spacer()
            Label("10000 条", systemImage: "hare")
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(.secondary.opacity(0.5))
        }
    }

    private var descriptionHint: some View {
        Text("设置妙贴灵动板记录的历史条目上限")
            .font(.system(size: 10.5))
            .foregroundColor(.secondary.opacity(0.5))
    }

    private var filterHeader: some View {
        HStack(spacing: 6) {
            Image(systemName: "line.3.horizontal.decrease")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(DesignSystem.accent)
            Text("过滤分类")
                .font(.system(size: 13, weight: .semibold))
            Spacer()
            categoryUsageBadge
        }
    }

    private var categoryUsageBadge: some View {
        HStack(spacing: 4) {
            ForEach(0..<FilterGroup.maxFilters, id: \.self) { i in
                Circle()
                    .fill(
                        i < settings.enabledFilterCount
                            ? Color(NSColor(calibratedRed: 0.5, green: 0.55, blue: 1.0, alpha: 0.9))
                            : Color.primary.opacity(0.10)
                    )
                    .frame(width: 5, height: 5)
            }
        }
    }

    private func typeSummary(for group: FilterGroup) -> String {
        let names = group.types.sorted(by: { $0.rawValue < $1.rawValue }).map(\.label)
        return names.prefix(5).joined(separator: "、") + (names.count > 5 ? "…" : "")
    }
}

// MARK: - Appearance Settings Section

struct AppearanceSettingsSection: View {
    @ObservedObject var settings: SettingsManager

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {
                GlassCard {
                    VStack(alignment: .leading, spacing: 14) {
                        appearanceHeader
                        speedSelector
                        speedHint
                    }
                    .padding(16)
                }
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 6)
        }
    }

    private var appearanceHeader: some View {
        HStack(spacing: 6) {
            Image(systemName: "sparkles")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(DesignSystem.accent)
            Text("动画速度")
                .font(.system(size: 13, weight: .semibold))
            Spacer()
            speedPreviewDots
        }
    }

    private var speedPreviewDots: some View {
        HStack(spacing: 3) {
            ForEach(0..<3) { i in
                Circle()
                    .fill(DesignSystem.accent.opacity(0.6))
                    .frame(width: 4, height: 4)
                    .scaleEffect(1.0 + 0.14 * sin(Double(i) * 1.5))
                    .animation(
                        .easeInOut(duration: settings.animationSpeed.response * 2)
                            .repeatForever(autoreverses: true),
                        value: settings.animationSpeed
                    )
            }
        }
    }

    private var speedSelector: some View {
        HStack(spacing: 6) {
            ForEach(AnimationSpeed.allCases) { speed in
                SpeedButton(speed: speed, isActive: settings.animationSpeed == speed) {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
                        settings.animationSpeed = speed
                    }
                }
            }
        }
    }

    private var speedHint: some View {
        HStack(spacing: 6) {
            Image(systemName: "circle.fill")
                .font(.system(size: 5))
                .foregroundColor(.secondary.opacity(0.4))
            Text("调整界面过渡与交互动画的速度")
                .font(.system(size: 10.5))
                .foregroundColor(.secondary.opacity(0.5))
        }
    }
}

// MARK: - General Settings Section

struct GeneralSettingsSection: View {
    @ObservedObject var settings: SettingsManager

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {
                GlassCard {
                    VStack(alignment: .leading, spacing: 10) {
                        generalHeader
                        Divider().opacity(0.08)
                        generalToggles
                    }
                    .padding(16)
                }
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 6)
        }
    }

    private var generalHeader: some View {
        HStack(spacing: 6) {
            Image(systemName: "switch.2")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(DesignSystem.accent)
            Text("通用选项")
                .font(.system(size: 13, weight: .semibold))
        }
    }

    private var generalToggles: some View {
        Group {
            GlassToggleRow(
                icon: "play.circle",
                title: "启动时自动监控妙贴灵动板",
                subtitle: "开启后应用启动即开始记录复制内容",
                isOn: Binding(
                    get: { settings.autoStartMonitoring },
                    set: { settings.autoStartMonitoring = $0 }
                )
            )
            GlassToggleRow(
                icon: "number",
                title: "菜单栏显示计数徽章",
                subtitle: "在菜单栏图标旁显示灵动板条目数量",
                isOn: Binding(
                    get: { settings.showCountBadge },
                    set: { settings.showCountBadge = $0 }
                )
            )
        }
    }
}

// MARK: - About Settings Section

struct AboutSettingsSection: View {
    @Binding var showResetAlert: Bool

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {
                GlassCard {
                    VStack(spacing: 16) {
                        appIconLarge
                        appIdentity
                        appBadges
                        Divider().opacity(0.08)
                        resetButton
                    }
                    .padding(24)
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 6)
        }
    }

    private var appIconLarge: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(acmeGradient)
                .frame(width: 52, height: 52)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .inset(by: 0.5)
                        .stroke(.white.opacity(0.25), lineWidth: 0.5)
                )

            if let path = Bundle.main.path(forResource: "AppIcon", ofType: "jpeg"),
               let img = NSImage(contentsOfFile: path) {
                Image(nsImage: img)
                    .resizable()
                    .frame(width: 52, height: 52)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            } else {
                Image(systemName: "square.grid.2x2.fill")
                    .font(.system(size: 24, weight: .medium))
                    .foregroundColor(.white)
            }
        }
    }

    private var appIdentity: some View {
        VStack(spacing: 3) {
            Text("妙贴")
                .font(.system(size: 16, weight: .bold))
            Text("macOS 效率工具")
                .font(.system(size: 11))
                .foregroundColor(.secondary)
        }
    }

    private var appBadges: some View {
        HStack(spacing: 8) {
            VerBadge("v1.0.0")
            VerBadge("macOS 14+")
        }
    }

    private var resetButton: some View {
        Button {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
                showResetAlert = true
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "arrow.counterclockwise")
                    .font(.system(size: 11, weight: .medium))
                Text("恢复默认设置")
                    .font(.system(size: 12, weight: .medium))
            }
            .foregroundColor(.red.opacity(0.7))
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.red.opacity(0.06))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(Color.red.opacity(0.15), lineWidth: 0.5)
                    )
            )
        }
        .buttonStyle(.plain)
        .scaleEffectOnPress()
    }
}
