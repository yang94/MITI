import AppKit
import SwiftUI

// MARK: - Settings View

struct SettingsView: View {
    let closeAction: () -> Void
    @ObservedObject private var settings = SettingsManager.shared
    @State private var maxCountSlider: Double = 500
    @State private var showResetAlert = false
    @State private var selectedSection: SettingsSection = .clipboard
    @Namespace private var sectionNamespace

    var body: some View {
        ZStack {
            glassBackground

            VStack(spacing: 0) {
                headerView
                sectionTabBar
                contentArea
                footerView
            }
        }
        .frame(width: 460, height: 570)
        .onAppear { maxCountSlider = Double(settings.maxHistoryCount) }
        .alert("恢复默认设置", isPresented: $showResetAlert) {
            Button("取消", role: .cancel) {}
            Button("恢复", role: .destructive) {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) {
                    settings.resetAll()
                    maxCountSlider = Double(settings.maxHistoryCount)
                }
            }
        } message: {
            Text("所有设置将恢复为默认值，此操作不可撤销。")
        }
    }

    // MARK: - Glass Background

    private var glassBackground: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(.ultraThinMaterial)
                .shadow(color: .black.opacity(0.22), radius: 45, x: 0, y: 18)
                .shadow(color: .black.opacity(0.10), radius: 8, x: 0, y: 4)

            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(
                    LinearGradient(
                        stops: [
                            .init(color: .white.opacity(0.10), location: 0),
                            .init(color: .white.opacity(0.03), location: 0.30),
                            .init(color: .clear, location: 1),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(borderGradient, lineWidth: 0.8)
                .opacity(0.75)

            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .inset(by: 1)
                .stroke(.white.opacity(0.10), lineWidth: 0.5)
        }
    }

    private var borderGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color(NSColor(calibratedRed: 0.4, green: 0.5, blue: 1.0, alpha: 0.45)),
                Color(NSColor(calibratedRed: 0.7, green: 0.4, blue: 1.0, alpha: 0.30)),
                Color(NSColor(calibratedRed: 0.4, green: 0.6, blue: 1.0, alpha: 0.40)),
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    // MARK: - Header

    private var headerView: some View {
        HStack(spacing: 12) {
            appIconView
            VStack(alignment: .leading, spacing: 1) {
                Text("妙贴设置")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.primary)
                Text("偏好与个性化")
                    .font(.system(size: 10.5))
                    .foregroundColor(.secondary.opacity(0.6))
            }
            Spacer()
        }
        .padding(.horizontal, 28)
        .padding(.top, 28)
        .padding(.bottom, 14)
    }

    private var appIconView: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(appIconGradient)
                .frame(width: 32, height: 32)

            if let path = Bundle.main.path(forResource: "AppIcon", ofType: "jpeg"),
               let img = NSImage(contentsOfFile: path) {
                Image(nsImage: img)
                    .resizable()
                    .frame(width: 32, height: 32)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            } else {
                Image(systemName: "square.grid.2x2.fill")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(.white)
            }
        }
    }

    private var appIconGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color(NSColor(calibratedRed: 0.35, green: 0.45, blue: 0.95, alpha: 1)),
                Color(NSColor(calibratedRed: 0.60, green: 0.35, blue: 0.95, alpha: 1)),
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    // MARK: - Tab Bar

    private var sectionTabBar: some View {
        HStack(spacing: 4) {
            ForEach(SettingsSection.allCases) { section in
                tabButton(for: section)
            }
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 4)
        .padding(.bottom, 6)
    }

    private func tabButton(for section: SettingsSection) -> some View {
        let isSelected = selectedSection == section
        return Button {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.78)) {
                selectedSection = section
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: section.icon)
                    .font(.system(size: 11, weight: .medium))
                Text(section.rawValue)
                    .font(.system(size: 11.5, weight: isSelected ? .semibold : .medium))
            }
            .foregroundColor(isSelected ? .white : .secondary.opacity(0.7))
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background {
                if isSelected {
                    ZStack {
                        Capsule()
                            .fill(appIconGradient)
                        Capsule()
                            .inset(by: 0.5)
                            .stroke(.white.opacity(0.20), lineWidth: 0.5)
                    }
                    .matchedGeometryEffect(id: "tabBg", in: sectionNamespace)
                } else {
                    Capsule().fill(.clear)
                }
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Content Area

    private var contentArea: some View {
        ZStack {
            switch selectedSection {
            case .clipboard:
                ClipboardSettingsSection(settings: settings, maxCountSlider: $maxCountSlider)
                    .transition(.asymmetric(
                        insertion: .move(edge: .trailing).combined(with: .opacity),
                        removal: .move(edge: .leading).combined(with: .opacity)
                    ))
            case .appearance:
                AppearanceSettingsSection(settings: settings)
                    .transition(.asymmetric(
                        insertion: .move(edge: .trailing).combined(with: .opacity),
                        removal: .move(edge: .leading).combined(with: .opacity)
                    ))
            case .general:
                GeneralSettingsSection(settings: settings)
                    .transition(.asymmetric(
                        insertion: .move(edge: .trailing).combined(with: .opacity),
                        removal: .move(edge: .leading).combined(with: .opacity)
                    ))
            case .about:
                AboutSettingsSection(showResetAlert: $showResetAlert)
                    .transition(.asymmetric(
                        insertion: .move(edge: .trailing).combined(with: .opacity),
                        removal: .move(edge: .leading).combined(with: .opacity)
                    ))
            }
        }
        .frame(maxHeight: .infinity)
        .animation(.spring(response: 0.4, dampingFraction: 0.82), value: selectedSection)
    }

    // MARK: - Footer

    private var footerView: some View {
        HStack {
            Spacer()
            Button {
                closeAction()
            } label: {
                Text("完成")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 40)
                    .padding(.vertical, 8)
                    .background(
                        ZStack {
                            Capsule().fill(appIconGradient)
                            Capsule()
                                .inset(by: 0.5)
                                .stroke(.white.opacity(0.20), lineWidth: 0.5)
                        }
                    )
                    .shadow(color: appIconGradientShadow, radius: 8, x: 0, y: 4)
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.return, modifiers: [])
            .keyboardShortcut(.escape, modifiers: [])
            .scaleEffectOnPress()
            Spacer()
        }
        .padding(.horizontal, 28)
        .padding(.top, 9)
        .padding(.bottom, 12)
    }

    private var appIconGradientShadow: Color {
        Color(NSColor(calibratedRed: 0.4, green: 0.45, blue: 0.95, alpha: 0.35))
    }
}

// MARK: - Preview

#Preview {
    SettingsView(closeAction: {})
}
