import SwiftUI

// MARK: - Calculator Tool View

/// A simple four-function calculator with expression history display.
struct CalculatorToolView: View {
    @State private var display = "0"
    @State private var expression = ""
    @State private var currentNumber = ""
    @State private var previousNumber: Double = 0
    @State private var currentOperation: CalculatorOperation?
    @State private var hasResult = false

    private let buttons: [[CalculatorButton]] = [
        [.clear, .sign, .percent, .divide],
        [.number(7), .number(8), .number(9), .multiply],
        [.number(4), .number(5), .number(6), .subtract],
        [.number(1), .number(2), .number(3), .add],
        [.number(0), .decimal, .equals],
    ]

    private enum CalculatorButton: Equatable {
        case number(Int)
        case add, subtract, multiply, divide
        case equals, clear, sign, percent, decimal

        var label: String {
            switch self {
            case .number(let n): return "\(n)"
            case .add:           return "+"
            case .subtract:      return "−"
            case .multiply:      return "×"
            case .divide:        return "÷"
            case .equals:        return "="
            case .clear:         return "AC"
            case .sign:          return "±"
            case .percent:       return "%"
            case .decimal:       return "."
            }
        }

        var isOperation: Bool {
            switch self {
            case .add, .subtract, .multiply, .divide, .equals: return true
            default: return false
            }
        }

        var isWide: Bool { self == .number(0) }
    }

    private enum CalculatorOperation {
        case add, subtract, multiply, divide
    }

    var body: some View {
        VStack(spacing: DesignSystem.spacingMD) {
            displayArea
            buttonGrid
        }
        .padding(.horizontal, 28)
        .padding(.bottom, 24)
    }

    // MARK: - Display

    private var displayArea: some View {
        VStack(alignment: .trailing, spacing: 4) {
            Text(expression)
                .font(.system(size: 13, design: .monospaced))
                .foregroundColor(.secondary.opacity(0.45))
                .lineLimit(1)
                .truncationMode(.head)

            Text(display)
                .font(.system(size: 36, weight: .light, design: .monospaced))
                .foregroundColor(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
        .padding(.vertical, 12)
    }

    // MARK: - Button Grid

    private var buttonGrid: some View {
        VStack(spacing: 8) {
            ForEach(Array(buttons.enumerated()), id: \.offset) { _, row in
                HStack(spacing: 8) {
                    ForEach(Array(row.enumerated()), id: \.offset) { _, button in
                        calcButtonView(button)
                    }
                }
            }
        }
    }

    private func calcButtonView(_ button: CalculatorButton) -> some View {
        Button {
            handleTap(button)
        } label: {
            Text(button.label)
                .font(.system(size: button.isOperation ? 20 : 22, weight: .medium, design: .rounded))
                .frame(
                    width: button.isWide ? calculateWideButtonWidth() : calculateButtonSize(),
                    height: calculateButtonSize()
                )
                .background(buttonBackground(for: button))
                .foregroundColor(buttonForeground(for: button))
                .cornerRadius(12)
        }
        .buttonStyle(.plain)
    }

    private func calculateButtonSize() -> CGFloat {
        let available = 560.0 - 28.0 * 2 - 8.0 * 3
        return available / 4.0
    }

    private func calculateWideButtonWidth() -> CGFloat {
        calculateButtonSize() * 2 + 8
    }

    private func buttonBackground(for button: CalculatorButton) -> AnyShapeStyle {
        switch button {
        case .clear, .sign, .percent:
            return AnyShapeStyle(Color.primary.opacity(0.08))
        case .add, .subtract, .multiply, .divide, .equals:
            return AnyShapeStyle(acmeGradient)
        default:
            return AnyShapeStyle(DesignSystem.cardBg)
        }
    }

    private func buttonForeground(for button: CalculatorButton) -> Color {
        switch button {
        case .add, .subtract, .multiply, .divide, .equals:
            return .white
        default:
            return .primary
        }
    }

    // MARK: - Calculator Logic

    private func handleTap(_ button: CalculatorButton) {
        switch button {
        case .clear:
            display = "0"
            expression = ""
            currentNumber = ""
            previousNumber = 0
            currentOperation = nil
            hasResult = false

        case .sign:
            if display != "0", let value = Double(display) {
                let negated = -value
                display = formatNumber(negated)
                currentNumber = display
            }

        case .percent:
            if let value = Double(display) {
                let percented = value / 100
                display = formatNumber(percented)
                currentNumber = display
            }

        case .decimal:
            if hasResult {
                display = "0."
                currentNumber = "0."
                hasResult = false
                expression = ""
            } else if !display.contains(".") {
                display += "."
                currentNumber = display
            }

        case .number(let digit):
            if hasResult {
                display = "\(digit)"
                currentNumber = display
                expression = ""
                hasResult = false
            } else {
                if display == "0" {
                    display = "\(digit)"
                } else {
                    display += "\(digit)"
                }
                currentNumber = display
            }

        case .add, .subtract, .multiply, .divide:
            if let number = Double(currentNumber) {
                if let op = currentOperation, !hasResult {
                    previousNumber = calculate(previousNumber, number, op)
                    display = formatNumber(previousNumber)
                } else {
                    previousNumber = number
                }
            }
            currentNumber = ""
            hasResult = false
            switch button {
            case .add:      currentOperation = .add
            case .subtract: currentOperation = .subtract
            case .multiply: currentOperation = .multiply
            case .divide:   currentOperation = .divide
            default: break
            }
            let symbol = button.label
            expression = "\(formatNumber(previousNumber)) \(symbol)"

        case .equals:
            guard let number = Double(currentNumber), let op = currentOperation else { return }
            let result = calculate(previousNumber, number, op)
            expression = "\(formatNumber(previousNumber)) \(buttonLabel(for: op)) \(formatNumber(number)) ="
            display = formatNumber(result)
            previousNumber = result
            currentNumber = display
            currentOperation = nil
            hasResult = true
        }
    }

    private func buttonLabel(for op: CalculatorOperation) -> String {
        switch op {
        case .add:      return "+"
        case .subtract: return "−"
        case .multiply: return "×"
        case .divide:   return "÷"
        }
    }

    private func calculate(_ a: Double, _ b: Double, _ op: CalculatorOperation) -> Double {
        switch op {
        case .add:      return a + b
        case .subtract: return a - b
        case .multiply: return a * b
        case .divide:   return b == 0 ? .infinity : a / b
        }
    }

    private func formatNumber(_ value: Double) -> String {
        if value.isInfinite { return "错误" }
        if value.isNaN { return "错误" }
        if value == floor(value) && value < 1e15 {
            return String(format: "%.0f", value)
        }
        let formatter = NumberFormatter()
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 8
        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }
}
