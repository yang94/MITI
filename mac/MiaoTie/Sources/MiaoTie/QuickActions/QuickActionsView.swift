import AppKit
import SwiftUI

// MARK: - Tab Model

enum ToolTab: String, CaseIterable, Identifiable {
    case screenshot = "截图"
    case colorPicker = "取色"
    case calculator = "计算器"
    case translator = "翻译"
    case qrcode = "二维码"
    case notes = "便签"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .screenshot:  return "camera.viewfinder"
        case .colorPicker: return "eyedropper"
        case .calculator:  return "function"
        case .translator:  return "character.bubble"
        case .qrcode:      return "qrcode"
        case .notes:       return "note.text"
        }
    }
}

// MARK: - Main View

struct QuickActionsView: View {
    let panel: QuickActionsPanel
    @State private var selectedTab: ToolTab = .screenshot

    var body: some View {
        ZStack {
            glassBackground

            VStack(spacing: 0) {
                headerView

                if ToolTab.allCases.count <= 6 {
                    // 标签栏固定在左侧，与头部文字对齐
                    HStack(spacing: 6) {
                        ForEach(ToolTab.allCases) { tab in
                            tabButton(for: tab)
                        }
                    }
                    .padding(.horizontal, 28)
                    .padding(.vertical, 2)
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(ToolTab.allCases) { tab in
                                tabButton(for: tab)
                            }
                        }
                        .padding(.horizontal, 28)
                        .padding(.vertical, 2)
                    }
                }

                toolContent
                    .padding(.top, DesignSystem.spacingSM)
                    .transition(.opacity.combined(with: .move(edge: .trailing)))
            }
        }
        .frame(minWidth: 600, minHeight: 480)
        .onChange(of: selectedTab) {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) { }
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
                Text("妙贴快捷操作")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.primary)
                Text("日常截图、取色、计算等实用工具")
                    .font(.system(size: 10.5))
                    .foregroundColor(.secondary.opacity(0.6))
            }
            Spacer()

            // Close button
            Button {
                panel.closePanel()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 14))
                    .foregroundColor(.secondary.opacity(0.5))
            }
            .buttonStyle(.plain)
            .help("关闭面板 (⌘W)")
            .keyboardShortcut("w", modifiers: .command)

            // Quit button
            Button {
                panel.quitApp()
            } label: {
                Image(systemName: "power.circle.fill")
                    .font(.system(size: 14))
                    .foregroundColor(.red.opacity(0.5))
            }
            .buttonStyle(.plain)
            .help("退出妙贴 (⌘Q)")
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

    private func tabButton(for tab: ToolTab) -> some View {
        let isSelected = selectedTab == tab
        return Button {
            selectedTab = tab
        } label: {
            HStack(spacing: 5) {
                Image(systemName: tab.icon)
                    .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium))
                Text(tab.rawValue)
                    .font(.system(size: 11.5, weight: isSelected ? .semibold : .medium))
            }
            .foregroundColor(isSelected ? .white : .secondary.opacity(0.55))
            .padding(.horizontal, 13)
            .padding(.vertical, 6.5)
            .background {
                if isSelected {
                    ZStack {
                        Capsule()
                            .fill(acmeGradient)
                        Capsule()
                            .inset(by: 0.5)
                            .stroke(.white.opacity(0.15), lineWidth: 0.5)
                    }
                    .shadow(color: Color(NSColor(calibratedRed: 0.4, green: 0.45, blue: 0.95, alpha: 0.35)),
                            radius: 8, x: 0, y: 3)
                }
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Content

    @ViewBuilder
    private var toolContent: some View {
        Group {
            switch selectedTab {
            case .screenshot:  ScreenshotToolView(panel: panel)
            case .colorPicker: ColorPickerToolView()
            case .calculator:  CalculatorToolView()
            case .translator:  TranslatorToolView()
            case .qrcode:      QRToolView()
            case .notes:       NotesToolView()
            }
        }
        .padding(.top, DesignSystem.spacingSM)
    }
}
