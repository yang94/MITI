import AppKit
import SwiftUI

// MARK: - Image Insight View

/// Right-side panel showing image analysis results: QR codes, OCR text, and image description.
struct ImageInsightView: View {
    let analysis: ImageAnalysisResult
    let tintColor: NSColor

    var body: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 12) {
                qrCodeSection
                ocrSection
                descriptionSection
            }
            .padding(12)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - QR Code Section

    @ViewBuilder
    private var qrCodeSection: some View {
        if !analysis.qrCodeTexts.isEmpty {
            insightSectionHeader(icon: "qrcode", title: "二维码", count: analysis.qrCodeTexts.count)

            ForEach(Array(analysis.qrCodeTexts.enumerated()), id: \.offset) { index, text in
                qrCodeItem(text: text, index: index)
            }
        }
    }

    private func qrCodeItem(text: String, index: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("二维码 \(index + 1)")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(Color(nsColor: tintColor).opacity(0.8))

                Spacer()

                if let url = URL(string: text), url.scheme != nil {
                    Button(action: { NSWorkspace.shared.open(url) }) {
                        HStack(spacing: 2) {
                            Image(systemName: "arrow.up.right.square")
                                .font(.system(size: 8.5, weight: .medium))
                            Text("打开")
                                .font(.system(size: 8.5, weight: .medium))
                        }
                        .foregroundColor(Color(nsColor: tintColor).opacity(0.7))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Color(nsColor: tintColor).opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                    }
                    .buttonStyle(.borderless)
                    .focusable(false)
                }

                copyButton(text: text)
            }

            Text(text)
                .font(.system(size: 10.5, design: .monospaced))
                .foregroundColor(.primary.opacity(0.75))
                .textSelection(.enabled)
                .lineLimit(3)
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(Color(nsColor: tintColor).opacity(0.04))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .strokeBorder(Color(nsColor: tintColor).opacity(0.08), lineWidth: 0.5)
        )
    }

    // MARK: - OCR Section

    @ViewBuilder
    private var ocrSection: some View {
        if let text = analysis.recognizedText {
            insightSectionHeader(icon: "doc.text.viewfinder", title: "识别文字")

            VStack(alignment: .leading, spacing: 4) {
                let displayText = text.count > 500
                    ? String(text.prefix(500)) + "…"
                    : text
                Text(displayText)
                    .font(.system(size: 11))
                    .foregroundColor(.primary.opacity(0.8))
                    .textSelection(.enabled)
                    .lineLimit(15)

                HStack {
                    if text.count > 500 {
                        Text("已截断，共 \(text.count) 字符")
                            .font(.system(size: 9))
                            .foregroundColor(.secondary.opacity(0.4))
                    }
                    Spacer()
                    copyButton(text: text)
                }
            }
            .padding(8)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color(nsColor: tintColor).opacity(0.04))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(Color(nsColor: tintColor).opacity(0.08), lineWidth: 0.5)
            )
        }
    }

    // MARK: - Description Section

    @ViewBuilder
    private var descriptionSection: some View {
        if let description = analysis.imageDescription {
            insightSectionHeader(icon: "eye.fill", title: "图片描述")

            HStack(spacing: 6) {
                Image(systemName: "lightbulb.fill")
                    .font(.system(size: 11))
                    .foregroundColor(Color(nsColor: tintColor).opacity(0.6))

                Text(description)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.primary.opacity(0.8))
                    .lineLimit(5)

                Spacer()
            }
            .padding(8)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color(nsColor: tintColor).opacity(0.04))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(Color(nsColor: tintColor).opacity(0.08), lineWidth: 0.5)
            )
        }
    }

    // MARK: - Shared Components

    private func insightSectionHeader(icon: String, title: String, count: Int? = nil) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(Color(nsColor: tintColor).opacity(0.7))
            Text(title)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(Color(nsColor: tintColor).opacity(0.85))
            if let count = count, count > 1 {
                Text("×\(count)")
                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                    .foregroundColor(.secondary.opacity(0.5))
            }
            Spacer()
        }
    }

    private func copyButton(text: String) -> some View {
        Button(action: {
            let pasteboard = NSPasteboard.general
            pasteboard.clearContents()
            pasteboard.setString(text, forType: .string)
        }) {
            HStack(spacing: 2) {
                Image(systemName: "doc.on.doc")
                    .font(.system(size: 8.5, weight: .medium))
                Text("复制")
                    .font(.system(size: 8.5, weight: .medium))
            }
            .foregroundColor(Color(nsColor: tintColor).opacity(0.7))
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(Color(nsColor: tintColor).opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 4))
        }
        .buttonStyle(.borderless)
        .focusable(false)
    }
}
