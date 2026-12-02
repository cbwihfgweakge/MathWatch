import SwiftUI

private enum KeyAction {
    case insert(String)
    case clear
    case backspace
    case equals
    case wrap(prefix: String, suffix: String)
    case toggleAngle
}

private struct CalcKey: Identifiable {
    let id = UUID()
    let label: String
    let action: KeyAction
    var prominent: Bool = false
}

private func k(_ label: String, _ action: KeyAction, _ prominent: Bool = false) -> CalcKey {
    return CalcKey(label: label, action: action, prominent: prominent)
}

struct CalculatorView: View {
    @EnvironmentObject var state: CalcState

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 4)

    private var mainKeys: [CalcKey] {
        return [
            k("AC", .clear), k("⌫", .backspace), k("(", .insert("(")), k(")", .insert(")")),
            k("7", .insert("7")), k("8", .insert("8")), k("9", .insert("9")), k("÷", .insert("/")),
            k("4", .insert("4")), k("5", .insert("5")), k("6", .insert("6")), k("×", .insert("*")),
            k("1", .insert("1")), k("2", .insert("2")), k("3", .insert("3")), k("−", .insert("-")),
            k("0", .insert("0")), k(".", .insert(".")), k("π", .insert("pi")), k("+", .insert("+")),
            k("Ans", .insert("ans")), k("e", .insert("e")), k("^", .insert("^")), k("=", .equals, true)
        ]
    }

    private var sciKeys: [CalcKey] {
        return [
            k("√", .wrap(prefix: "√(", suffix: ")")),
            k("x²", .wrap(prefix: "(", suffix: ")^2")),
            k("xʸ", .insert("^")),
            k("1/x", .wrap(prefix: "1/(", suffix: ")")),
            k("sin", .wrap(prefix: "sin(", suffix: ")")),
            k("cos", .wrap(prefix: "cos(", suffix: ")")),
            k("tan", .wrap(prefix: "tan(", suffix: ")")),
            k("n!", .wrap(prefix: "(", suffix: ")!")),
            k("ln", .wrap(prefix: "ln(", suffix: ")")),
            k("log", .wrap(prefix: "log(", suffix: ")")),
            k("eˣ", .insert("e^")),
            k("10ˣ", .insert("10^")),
            k("asin", .wrap(prefix: "asin(", suffix: ")")),
            k("acos", .wrap(prefix: "acos(", suffix: ")")),
            k("atan", .wrap(prefix: "atan(", suffix: ")")),
            k("abs", .wrap(prefix: "abs(", suffix: ")")),
            k("ⁿ√", .wrap(prefix: "root(2,", suffix: ")")),
            k("mod", .insert("%")),
            k("±", .wrap(prefix: "-(", suffix: ")")),
            k(state.angleMode.rawValue, .toggleAngle)
        ]
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                display

                LazyVGrid(columns: columns, spacing: 4) {
                    ForEach(mainKeys) { item in
                        keyView(item)
                    }
                }

                Divider()

                Text("科学函数（先输入数值，再点函数键自动加括号）")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                LazyVGrid(columns: columns, spacing: 4) {
                    ForEach(sciKeys) { item in
                        keyView(item)
                    }
                }

                Text("角度单位 \(state.angleMode.rawValue)，点右下角切换；函数图像页固定按 RAD")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 10)
        }
        .navigationTitle("计算")
    }

    private var display: some View {
        VStack(alignment: .trailing, spacing: 2) {
            Text(state.expression.isEmpty ? "输入表达式" : state.expression)
                .font(.system(size: 12, design: .monospaced))
                .foregroundColor(.secondary)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .trailing)
            Text(state.errorMessage ?? state.result)
                .font(.system(size: 26, weight: .semibold, design: .monospaced))
                .foregroundColor(state.errorMessage == nil ? .primary : .red)
                .minimumScaleFactor(0.45)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(6)
        .background(Color.secondary.opacity(0.12))
        .cornerRadius(8)
    }

    private func keyView(_ item: CalcKey) -> some View {
        Button(action: { handle(item.action) }) {
            Text(item.label)
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .minimumScaleFactor(0.55)
                .lineLimit(1)
                .frame(maxWidth: .infinity, minHeight: 30)
                .background(item.prominent ? Color.orange.opacity(0.85) : Color.secondary.opacity(0.22))
                .cornerRadius(6)
        }
        .buttonStyle(.plain)
    }

    private func handle(_ action: KeyAction) {
        switch action {
        case .insert(let text):
            state.append(text)
        case .clear:
            state.clear()
        case .backspace:
            state.backspace()
        case .equals:
            state.equals()
        case .wrap(let prefix, let suffix):
            state.wrap(prefix: prefix, suffix: suffix)
        case .toggleAngle:
            state.angleMode = (state.angleMode == .deg) ? .rad : .deg
        }
    }
}
