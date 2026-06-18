import AppKit
import SwiftUI

// MARK: - Screenshot Tool View

/// Custom screenshot tool with interactive capture overlay + annotation editor.
struct ScreenshotToolView: View {
    let panel: QuickActionsPanel
    @State private var selectedMode: ScreenshotMode = .area
    @State private var isCapturing = false
    @State private var errorMessage: String?

    private enum ScreenshotMode: String, CaseIterable {
        case area = "区域截图"
        case window = "窗口截图"
        case full = "全屏截图"

        var icon: String {
            switch self {
            case .area:   return "rectangle.dashed"
            case .window: return "macwindow"
            case .full:   return "rectangle.inset.filled"
            }
        }

        var captureMode: ScreenshotCaptureMode {
            switch self {
            case .area:   return .area
            case .window: return .window
            case .full:   return .full
            }
        }
    }

    var body: some View {
        VStack(spacing: DesignSystem.spacingMD) {
            modePicker
            actionButton
            tipsSection

            if let msg = errorMessage {
                Text(msg)
                    .font(.system(size: 11))
                    .foregroundColor(.red)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.red.opacity(0.08))
                    .cornerRadius(6)
            }
        }
        .padding(.horizontal, 28)
        .padding(.bottom, 24)
        .disabled(isCapturing)
    }

    // MARK: - Mode Picker

    private var modePicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("截图模式", icon: "camera.viewfinder")

            HStack(spacing: 8) {
                ForEach(ScreenshotMode.allCases, id: \.self) { mode in
                    modeButton(for: mode)
                }
            }
        }
    }

    private func modeButton(for mode: ScreenshotMode) -> some View {
        let isSelected = selectedMode == mode
        return Button {
            selectedMode = mode
        } label: {
            VStack(spacing: 6) {
                Image(systemName: mode.icon)
                    .font(.system(size: 20))
                Text(mode.rawValue)
                    .font(.system(size: 10.5, weight: .medium))
            }
            .foregroundColor(isSelected ? .white : .secondary.opacity(0.55))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background {
                if isSelected {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(acmeGradient)
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .inset(by: 0.5)
                            .stroke(.white.opacity(0.15), lineWidth: 0.5)
                    }
                    .shadow(
                        color: Color(NSColor(calibratedRed: 0.4, green: 0.45, blue: 0.95, alpha: 0.35)),
                        radius: 8, x: 0, y: 3
                    )
                } else {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.primary.opacity(0.05))
                }
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Action Button

    private var actionButton: some View {
        VStack(spacing: 8) {
            Button {
                startCapture()
            } label: {
                Label(isCapturing ? "截图中..." : "开始截图", systemImage: "camera.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
            .buttonStyle(PrimaryButtonStyle())
            .keyboardShortcut(.return, modifiers: .command)

            HStack(spacing: 12) {
                Button {
                    quickToClipboard()
                } label: {
                    Label("截图到剪贴板", systemImage: "doc.on.clipboard")
                        .font(.system(size: 11))
                }
                .buttonStyle(SecondaryButtonStyle())

                Button {
                    quickToFile()
                } label: {
                    Label("保存到文件", systemImage: "square.and.arrow.down")
                        .font(.system(size: 11))
                }
                .buttonStyle(SecondaryButtonStyle())
            }
        }
    }

    // MARK: - Tips

    private var tipsSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            SectionLabel("使用方式", icon: "info.circle")
            Text("区域模式：拖拽选择截图区域\n窗口模式：点击选择窗口\n全屏模式：自动截取所有屏幕")
                .font(.system(size: 10.5))
                .foregroundColor(.secondary.opacity(0.55))
                .lineSpacing(2)
            Text("截图完成后自动进入标注编辑器（支持箭头、矩形、文字等标注）")
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(DesignSystem.accent.opacity(0.7))
                .padding(.top, 2)
        }
    }

    // MARK: - Capture

    // overlay callbacks already arrive on main thread (deferred by the overlay itself).
    private func applyCaptureResult(_ result: ScreenshotCaptureResult) {
        isCapturing = false
        switch result {
        case .success(let img):
            openEditor(with: img)
        case .cancelled:
            panel.show()
        case .failed:
            panel.show()
            errorMessage = "截图失败。请检查「系统设置 > 隐私与安全性 > 屏幕录制」中是否已授权妙贴。"
        }
    }

    private func startCapture() {
        errorMessage = nil
        isCapturing = true
        panel.orderOut(nil)

        DispatchQueue.main.async {
            let overlay = ScreenshotOverlayController()
            overlay.onCapture = { result in
                applyCaptureResult(result)
            }
            overlay.startCapture(mode: selectedMode.captureMode)
        }
    }

    private func quickToClipboard() {
        errorMessage = nil
        isCapturing = true
        panel.orderOut(nil)

        DispatchQueue.main.async {
            let overlay = ScreenshotOverlayController()
            overlay.onCapture = { [weak panel] result in
                guard let panel = panel else { return }
                isCapturing = false
                switch result {
                case .success(let img):
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.writeObjects([img])
                    panel.show()
                case .cancelled:
                    panel.show()
                case .failed:
                    panel.show()
                    errorMessage = "截图失败。请检查「系统设置 > 隐私与安全性 > 屏幕录制」中是否已授权妙贴。"
                }
            }
            overlay.startCapture(mode: selectedMode.captureMode)
        }
    }

    private func quickToFile() {
        errorMessage = nil
        isCapturing = true
        panel.orderOut(nil)

        DispatchQueue.main.async {
            let overlay = ScreenshotOverlayController()
            overlay.onCapture = { [weak panel] result in
                guard let panel = panel else { return }
                isCapturing = false
                switch result {
                case .success(let img):
                    savePanel(for: img)
                case .cancelled:
                    panel.show()
                case .failed:
                    panel.show()
                    errorMessage = "截图失败。请检查「系统设置 > 隐私与安全性 > 屏幕录制」中是否已授权妙贴。"
                }
            }
            overlay.startCapture(mode: selectedMode.captureMode)
        }
    }

    private func openEditor(with image: NSImage) {
        DispatchQueue.main.async {
            let editor = ScreenshotEditorPanel(image: image) { [weak panel] in
                panel?.show()
            }
            editor.show()
        }
    }

    private func savePanel(for image: NSImage) {
        let sp = NSSavePanel()
        sp.allowedContentTypes = [.png]
        sp.nameFieldStringValue = "Screenshot_\(DateFormatter.screenshotFmt.string(from: Date())).png"
        sp.begin { resp in
            if resp == .OK, let url = sp.url,
               let tiff = image.tiffRepresentation,
               let bmp = NSBitmapImageRep(data: tiff),
               let png = bmp.representation(using: .png, properties: [:]) {
                try? png.write(to: url)
            }
            panel.show()
        }
    }
}

private extension DateFormatter {
    static let screenshotFmt: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd_HHmmss"
        return f
    }()
}
