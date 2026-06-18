import AppKit
import SwiftUI

// MARK: - Design Tokens

enum DesignSystem {
    // Spacing
    static let spacingXS: CGFloat = 4
    static let spacingSM: CGFloat = 8
    static let spacingMD: CGFloat = 12
    static let spacingLG: CGFloat = 16
    static let spacingXL: CGFloat = 24

    // Radius
    static let radiusSM: CGFloat = 6
    static let radiusMD: CGFloat = 8
    static let radiusLG: CGFloat = 12
    static let radiusXL: CGFloat = 16

    // Font sizes
    static let fontCode: CGFloat = 12
    static let fontCaption: CGFloat = 11
    static let fontBody: CGFloat = 13

    // Colors
    static let cardBg = Color.primary.opacity(0.04)
    static let border = Color.primary.opacity(0.08)
    static let divider = Color.primary.opacity(0.06)
    static let subtleText = Color.primary.opacity(0.5)
    static let inputBg = Color.primary.opacity(0.03)
    static let accent = Color(NSColor(calibratedRed: 0.45, green: 0.52, blue: 0.98, alpha: 1.0))
    static let accentNS = NSColor(calibratedRed: 0.45, green: 0.52, blue: 0.98, alpha: 1.0)
}

// MARK: - Primary Button Style

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11, weight: .semibold))
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(DesignSystem.accent)
            .foregroundColor(.white)
            .cornerRadius(DesignSystem.radiusSM)
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

// MARK: - Secondary Button Style

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11, weight: .medium))
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(configuration.isPressed ? Color.primary.opacity(0.08) : Color.primary.opacity(0.04))
            .foregroundColor(.primary.opacity(0.75))
            .cornerRadius(DesignSystem.radiusSM)
            .overlay(
                RoundedRectangle(cornerRadius: DesignSystem.radiusSM)
                    .stroke(DesignSystem.border, lineWidth: 0.5)
            )
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

// MARK: - Ghost Button Style (icon only)

struct GhostButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11))
            .padding(5)
            .background(configuration.isPressed ? Color.primary.opacity(0.08) : Color.clear)
            .foregroundColor(.secondary)
            .cornerRadius(DesignSystem.radiusSM)
            .scaleEffect(configuration.isPressed ? 0.93 : 1.0)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

// MARK: - Code Editor Style

struct CodeEditorModifier: ViewModifier {
    let height: CGFloat

    func body(content: Content) -> some View {
        content
            .font(.system(size: DesignSystem.fontCode, design: .monospaced))
            .scrollContentBackground(.hidden)
            .padding(8)
            .background(DesignSystem.inputBg)
            .cornerRadius(DesignSystem.radiusMD)
            .overlay(
                RoundedRectangle(cornerRadius: DesignSystem.radiusMD)
                    .stroke(DesignSystem.border, lineWidth: 0.5)
            )
            .frame(height: height)
    }
}

// MARK: - Section Label

struct SectionLabel: View {
    let icon: String
    let text: String

    init(_ text: String, icon: String) {
        self.text = text
        self.icon = icon
    }

    var body: some View {
        Label(text, systemImage: icon)
            .font(.system(size: 11, weight: .medium))
            .foregroundColor(DesignSystem.subtleText)
            .labelStyle(.titleAndIcon)
    }
}

// MARK: - Tag

struct TagView: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.system(size: 9, weight: .medium))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(color.opacity(0.12))
            .foregroundColor(color)
            .cornerRadius(3)
    }
}

// MARK: - Helpers

extension View {
    func codeEditorStyle(height: CGFloat = 120) -> some View {
        modifier(CodeEditorModifier(height: height))
    }
}
