import AppKit
import CoreImage.CIFilterBuiltins
import SwiftUI

// MARK: - QR Code Tool View

/// Generate QR codes from text and recognize QR codes from clipboard images.
struct QRToolView: View {
    @State private var inputText = ""
    @State private var qrImage: NSImage?
    @State private var decodedText = ""
    @State private var hasDecoded = false
    @State private var mode: QRMode = .generate

    private let context = CIContext()
    private let qrFilter = CIFilter.qrCodeGenerator()

    private enum QRMode: String, CaseIterable {
        case generate = "生成"
        case decode = "识别"

        var icon: String {
            switch self {
            case .generate: return "qrcode"
            case .decode:   return "qrcode.viewfinder"
            }
        }
    }

    var body: some View {
        VStack(spacing: DesignSystem.spacingMD) {
            modePicker
            if mode == .generate {
                generateSection
            } else {
                decodeSection
            }
        }
        .padding(.horizontal, 28)
        .padding(.bottom, 24)
    }

    // MARK: - Mode Picker

    private var modePicker: some View {
        HStack(spacing: 0) {
            ForEach(QRMode.allCases, id: \.self) { tab in
                modeButton(for: tab)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.primary.opacity(0.05))
        )
    }

    private func modeButton(for mode: QRMode) -> some View {
        let isSelected = self.mode == mode
        return Button {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                self.mode = mode
                qrImage = nil
                decodedText = ""
                hasDecoded = false
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: mode.icon)
                    .font(.system(size: 10.5, weight: .medium))
                Text(mode.rawValue)
                    .font(.system(size: 11.5, weight: .medium))
            }
            .foregroundColor(isSelected ? .white : .secondary.opacity(0.55))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .background {
                if isSelected {
                    ZStack {
                        RoundedRectangle(cornerRadius: 8)
                            .fill(acmeGradient)
                        RoundedRectangle(cornerRadius: 8)
                            .inset(by: 0.5)
                            .stroke(.white.opacity(0.15), lineWidth: 0.5)
                    }
                    .shadow(
                        color: Color(NSColor(calibratedRed: 0.4, green: 0.45, blue: 0.95, alpha: 0.35)),
                        radius: 8, x: 0, y: 3
                    )
                }
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Generate Section

    private var generateSection: some View {
        VStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                SectionLabel("输入文本", icon: "text.cursor")
                TextEditor(text: $inputText)
                    .codeEditorStyle(height: 80)
                Button {
                    generateQR()
                } label: {
                    Label("生成二维码", systemImage: "qrcode")
                        .font(.system(size: 11, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .keyboardShortcut(.return, modifiers: .command)
            }

            if let image = qrImage {
                VStack(spacing: 8) {
                    Image(nsImage: image)
                        .resizable()
                        .interpolation(.none)
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 180, height: 180)
                        .padding(8)
                        .background(Color.white)
                        .cornerRadius(12)

                    Button {
                        copyQRToClipboard()
                    } label: {
                        Label("复制到剪贴板", systemImage: "doc.on.clipboard")
                            .font(.system(size: 11))
                    }
                    .buttonStyle(SecondaryButtonStyle())
                }
            }

            Spacer(minLength: 0)
        }
    }

    // MARK: - Decode Section

    private var decodeSection: some View {
        VStack(spacing: 12) {
            Button {
                decodeFromClipboard()
            } label: {
                Label("从剪贴板识别二维码", systemImage: "qrcode.viewfinder")
                    .font(.system(size: 13, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
            .buttonStyle(PrimaryButtonStyle())
            .keyboardShortcut(.return, modifiers: .command)

            if hasDecoded {
                VStack(alignment: .leading, spacing: 6) {
                    SectionLabel("识别结果", icon: "text.viewfinder")
                    Text(decodedText)
                        .font(.system(size: 13))
                        .foregroundColor(.primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(DesignSystem.cardBg)
                        .cornerRadius(DesignSystem.radiusMD)

                    HStack(spacing: 8) {
                        Button {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(decodedText, forType: .string)
                        } label: {
                            Label("复制", systemImage: "doc.on.doc")
                                .font(.system(size: 11))
                        }
                        .buttonStyle(SecondaryButtonStyle())

                        if let url = URL(string: decodedText),
                           let scheme = url.scheme,
                           ["http", "https"].contains(scheme) {
                            Button {
                                NSWorkspace.shared.open(url)
                            } label: {
                                Label("打开链接", systemImage: "safari")
                                    .font(.system(size: 11))
                            }
                            .buttonStyle(SecondaryButtonStyle())
                        }
                    }
                }
            }

            Spacer(minLength: 0)
        }
    }

    // MARK: - QR Logic

    private func generateQR() {
        let trimmed = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let data = Data(trimmed.utf8)
        qrFilter.message = data
        qrFilter.correctionLevel = "M"

        guard let outputImage = qrFilter.outputImage else { return }

        let scale: CGFloat = 20
        let transformed = outputImage.transformed(by: CGAffineTransform(scaleX: scale, y: scale))

        guard let cgImage = context.createCGImage(transformed, from: transformed.extent) else { return }
        qrImage = NSImage(cgImage: cgImage, size: NSSize(width: cgImage.width, height: cgImage.height))
    }

    private func copyQRToClipboard() {
        guard let image = qrImage else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.writeObjects([image])
    }

    private func decodeFromClipboard() {
        guard let pasteboardImage = NSImage(pasteboard: NSPasteboard.general) else {
            decodedText = "剪贴板中没有图片"
            hasDecoded = true
            return
        }

        guard let tiffData = pasteboardImage.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiffData),
              let ciImage = CIImage(bitmapImageRep: bitmap) else {
            decodedText = "无法解析图片"
            hasDecoded = true
            return
        }

        let detector = CIDetector(
            ofType: CIDetectorTypeQRCode,
            context: context,
            options: [CIDetectorAccuracy: CIDetectorAccuracyHigh]
        )

        guard let features = detector?.features(in: ciImage) as? [CIQRCodeFeature],
              let first = features.first,
              let message = first.messageString else {
            decodedText = "未识别到二维码"
            hasDecoded = true
            return
        }

        decodedText = message
        hasDecoded = true
    }
}
