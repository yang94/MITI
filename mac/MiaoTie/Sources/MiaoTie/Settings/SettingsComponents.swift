import AppKit
import SwiftUI

// MARK: - Acme Gradient (Shared)

let acmeGradient = LinearGradient(
    colors: [
        Color(NSColor(calibratedRed: 0.35, green: 0.45, blue: 0.95, alpha: 1)),
        Color(NSColor(calibratedRed: 0.60, green: 0.35, blue: 0.95, alpha: 1)),
    ],
    startPoint: .topLeading,
    endPoint: .bottomTrailing
)

// MARK: - Glass Card

struct GlassCard<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(.ultraThinMaterial.opacity(0.4))

                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(
                            LinearGradient(
                                stops: [
                                    .init(color: .white.opacity(0.05), location: 0),
                                    .init(color: .white.opacity(0.01), location: 0.5),
                                    .init(color: .clear, location: 1),
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )

                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.12),
                                    Color.white.opacity(0.04),
                                    Color.white.opacity(0.08),
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 0.6
                        )
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

// MARK: - Glass Filter Row

struct GlassFilterRow: View {
    let group: FilterGroup
    let isFirst: Bool
    let isLast: Bool
    let onToggle: () -> Void
    let onMoveUp: () -> Void
    let onMoveDown: () -> Void
    let typeSummary: String

    @State private var isHovering: Bool = false

    var body: some View {
        HStack(spacing: 10) {
            filterIcon
            filterLabel
            Spacer()
            if isHovering, group.enabled {
                reorderButtons
                    .transition(.scale.combined(with: .opacity))
            }
            toggleSwitch
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(isHovering ? Color.primary.opacity(0.03) : Color.clear)
        )
        .onHover { hovering in
            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                isHovering = hovering
            }
        }
    }

    private var filterIcon: some View {
        Image(systemName: group.icon)
            .font(.system(size: 13))
            .foregroundColor(group.enabled ? DesignSystem.accent : Color.secondary.opacity(0.25))
            .frame(width: 22)
            .scaleEffect(group.enabled ? 1.0 : 0.85)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: group.enabled)
    }

    private var filterLabel: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(group.label)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundColor(group.enabled ? .primary.opacity(0.9) : .secondary.opacity(0.35))
            Text(typeSummary)
                .font(.system(size: 10))
                .foregroundColor(.secondary.opacity(0.35))
                .lineLimit(1)
        }
    }

    private var reorderButtons: some View {
        HStack(spacing: 2) {
            Button { onMoveUp() } label: {
                Image(systemName: "chevron.up")
                    .font(.system(size: 9, weight: .semibold))
                    .frame(width: 20, height: 20)
            }
            .buttonStyle(.plain)
            .disabled(isFirst)
            .opacity(isFirst ? 0.2 : 0.7)

            Button { onMoveDown() } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .semibold))
                    .frame(width: 20, height: 20)
            }
            .buttonStyle(.plain)
            .disabled(isLast)
            .opacity(isLast ? 0.2 : 0.7)
        }
    }

    private var toggleSwitch: some View {
        Toggle("", isOn: Binding(
            get: { group.enabled },
            set: { newValue in
                if newValue, !SettingsManager.shared.canEnableMoreFilters() { return }
                onToggle()
            }
        ))
        .toggleStyle(.switch)
        .controlSize(.small)
    }
}

// MARK: - Glass Toggle Row

struct GlassToggleRow: View {
    let icon: String
    let title: String
    let subtitle: String
    @Binding var isOn: Bool

    @State private var isHovering: Bool = false

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14))
                .foregroundColor(isOn ? DesignSystem.accent : Color.secondary.opacity(0.4))
                .frame(width: 24)
                .scaleEffect(isOn ? 1.0 : 0.9)
                .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isOn)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(isOn ? .primary : .secondary.opacity(0.6))
                Text(subtitle)
                    .font(.system(size: 10.5))
                    .foregroundColor(.secondary.opacity(0.45))
            }

            Spacer()

            Toggle("", isOn: $isOn)
                .toggleStyle(.switch)
                .controlSize(.small)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(isHovering ? Color.primary.opacity(0.025) : Color.clear)
        )
        .onHover { hovering in
            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                isHovering = hovering
            }
        }
    }
}

// MARK: - Version Badge

struct VerBadge: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(.system(size: 10.5, weight: .medium, design: .rounded))
            .foregroundColor(.secondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(
                Capsule()
                    .fill(Color.primary.opacity(0.05))
                    .overlay(
                        Capsule()
                            .stroke(Color.primary.opacity(0.08), lineWidth: 0.5)
                    )
            )
    }
}

// MARK: - Speed Button

struct SpeedButton: View {
    let speed: AnimationSpeed
    let isActive: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: speedIcon)
                    .font(.system(size: 14))
                Text(speed.rawValue)
                    .font(.system(size: 11.5, weight: isActive ? .semibold : .regular))
            }
            .foregroundColor(isActive ? .white : .secondary.opacity(0.6))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background {
                if isActive {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(acmeGradient)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .inset(by: 0.5)
                                .stroke(.white.opacity(0.15), lineWidth: 0.5)
                        )
                } else {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.primary.opacity(0.04))
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var speedIcon: String {
        switch speed {
        case .fast:   return "hare.fill"
        case .normal: return "tortoise.fill"
        case .slow:   return "tortoise"
        }
    }
}

// MARK: - Scale on Press Modifier

private struct ScaleOnPressModifier: ViewModifier {
    @State private var isPressed = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(isPressed ? 0.96 : 1.0)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: isPressed)
            .onLongPressGesture(minimumDuration: 0, pressing: { pressing in
                isPressed = pressing
            }, perform: {})
    }
}

extension View {
    func scaleEffectOnPress() -> some View {
        modifier(ScaleOnPressModifier())
    }
}
