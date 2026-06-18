import AppKit
import SwiftUI

// MARK: - Color Picker Tool View

/// Screen color picker using the system color sampler.
/// Displays the picked color and its hex / RGB / HSL representations.
struct ColorPickerToolView: View {
    @State private var pickedColor: NSColor = .white
    @State private var copiedHex = false
    @State private var copiedRGB = false
    @State private var hasPicked = false

    var body: some View {
        VStack(spacing: DesignSystem.spacingMD) {
            pickButton
            if hasPicked {
                colorDisplay
                colorValues
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 28)
        .padding(.bottom, 24)
    }

    // MARK: - Pick Button

    private var pickButton: some View {
        Button {
            pickColor()
        } label: {
            Label("从屏幕取色", systemImage: "eyedropper.halffull")
                .font(.system(size: 13, weight: .semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
        }
        .buttonStyle(PrimaryButtonStyle())
    }

    // MARK: - Color Display

    private var colorDisplay: some View {
        VStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(nsColor: pickedColor))
                .frame(height: 80)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(Color.white.opacity(0.15), lineWidth: 1)
                )
                .shadow(color: Color(nsColor: pickedColor).opacity(0.3), radius: 12, x: 0, y: 6)

            Text("点击颜色区域重新拾取")
                .font(.system(size: 10))
                .foregroundColor(.secondary.opacity(0.45))
        }
        .onTapGesture {
            pickColor()
        }
    }

    // MARK: - Color Values

    private var colorValues: some View {
        VStack(spacing: DesignSystem.spacingSM) {
            colorRow(label: "HEX", value: hexString, action: { copyHex() })
            colorRow(label: "RGB", value: rgbString, action: { copyRGB() })
            colorRow(label: "HSL", value: hslString, action: nil)
        }
    }

    private func colorRow(label: String, value: String, action: (() -> Void)?) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundColor(.secondary)
                .frame(width: 36, alignment: .leading)

            Text(value)
                .font(.system(size: 13, weight: .medium, design: .monospaced))
                .foregroundColor(.primary)

            Spacer()

            if let action {
                Button(action: action) {
                    Image(systemName: copiedHex && label == "HEX"
                          || copiedRGB && label == "RGB" ? "checkmark" : "doc.on.doc")
                        .font(.system(size: 11))
                }
                .buttonStyle(.plain)
                .foregroundColor(copiedHex && label == "HEX"
                                 || copiedRGB && label == "RGB" ? .green : .secondary)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(DesignSystem.cardBg)
        .cornerRadius(DesignSystem.radiusMD)
    }

    // MARK: - Color String Computations

    private var hexString: String {
        guard let rgb = pickedColor.usingColorSpace(.sRGB) else { return "#000000" }
        let r = Int(round(rgb.redComponent * 255))
        let g = Int(round(rgb.greenComponent * 255))
        let b = Int(round(rgb.blueComponent * 255))
        return String(format: "#%02X%02X%02X", r, g, b)
    }

    private var rgbString: String {
        guard let rgb = pickedColor.usingColorSpace(.sRGB) else { return "0, 0, 0" }
        let r = Int(round(rgb.redComponent * 255))
        let g = Int(round(rgb.greenComponent * 255))
        let b = Int(round(rgb.blueComponent * 255))
        return "\(r), \(g), \(b)"
    }

    private var hslString: String {
        guard let rgb = pickedColor.usingColorSpace(.sRGB) else { return "0°, 0%, 0%" }
        let r = rgb.redComponent
        let g = rgb.greenComponent
        let b = rgb.blueComponent
        let maxVal = max(r, g, b)
        let minVal = min(r, g, b)
        let l = (maxVal + minVal) / 2

        if maxVal == minVal {
            return "0°, 0%, \(Int(round(l * 100)))%"
        }

        let d = maxVal - minVal
        let s = l > 0.5 ? d / (2 - maxVal - minVal) : d / (maxVal + minVal)
        let h: CGFloat = {
            if maxVal == r { return ((g - b) / d).truncatingRemainder(dividingBy: 6) }
            if maxVal == g { return (b - r) / d + 2 }
            return (r - g) / d + 4
        }()
        let hue = Int(round(h * 60))
        return "\(hue)°, \(Int(round(s * 100)))%, \(Int(round(l * 100)))%"
    }

    // MARK: - Actions

    private func pickColor() {
        NSColorSampler().show { color in
            guard let color else { return }
            pickedColor = color
            hasPicked = true
        }
    }

    private func copyHex() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(hexString, forType: .string)
        withAnimation { copiedHex = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            withAnimation { copiedHex = false }
        }
    }

    private func copyRGB() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(rgbString, forType: .string)
        withAnimation { copiedRGB = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            withAnimation { copiedRGB = false }
        }
    }
}
