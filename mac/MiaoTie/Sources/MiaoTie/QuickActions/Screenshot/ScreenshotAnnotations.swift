import AppKit
import SwiftUI

// MARK: - Annotation Tool

enum AnnotationTool: String, CaseIterable, Identifiable {
    case arrow = "箭头"
    case rect = "矩形"
    case circle = "圆形"
    case text = "文字"
    case highlight = "高亮"
    case pen = "画笔"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .arrow:     return "line.diagonal.arrow"
        case .rect:      return "rectangle"
        case .circle:    return "circle"
        case .text:      return "character.textbox"
        case .highlight: return "highlighter"
        case .pen:       return "pencil"
        }
    }
}

// MARK: - Annotation

struct ScreenshotAnnotation: Identifiable, Equatable {
    let id = UUID()
    let tool: AnnotationTool
    var startPoint: CGPoint
    var endPoint: CGPoint
    var color: ScreenshotAnnotColor
    var lineWidth: CGFloat
    var text: String?

    // Circle needs center + radius
    var center: CGPoint {
        CGPoint(x: (startPoint.x + endPoint.x) / 2,
                y: (startPoint.y + endPoint.y) / 2)
    }
    var radius: CGFloat {
        let dx = endPoint.x - startPoint.x
        let dy = endPoint.y - startPoint.y
        return sqrt(dx * dx + dy * dy) / 2
    }

    var rect: CGRect {
        CGRect(x: min(startPoint.x, endPoint.x),
               y: min(startPoint.y, endPoint.y),
               width: abs(endPoint.x - startPoint.x),
               height: abs(endPoint.y - startPoint.y))
    }

    static func == (lhs: ScreenshotAnnotation, rhs: ScreenshotAnnotation) -> Bool {
        lhs.id == rhs.id
    }
}

// MARK: - Annotation Color

enum ScreenshotAnnotColor: String, CaseIterable, Identifiable {
    case red, orange, yellow, green, blue, purple, white, black

    var id: String { rawValue }

    var color: Color {
        switch self {
        case .red:    return .red
        case .orange: return .orange
        case .yellow: return .yellow
        case .green:  return .green
        case .blue:   return .blue
        case .purple: return .purple
        case .white:  return .white
        case .black:  return .black
        }
    }

    var nsColor: NSColor {
        switch self {
        case .red:    return .systemRed
        case .orange: return .systemOrange
        case .yellow: return .systemYellow
        case .green:  return .systemGreen
        case .blue:   return .systemBlue
        case .purple: return .systemPurple
        case .white:  return .white
        case .black:  return .black
        }
    }
}

// MARK: - Line Width

enum AnnotLineWidth: CGFloat, CaseIterable, Identifiable {
    case thin = 2
    case medium = 4
    case thick = 6
    case extraThick = 10

    var id: CGFloat { rawValue }
}
