import Foundation
import SwiftUI

struct HistoryItem: Identifiable, Codable {
    var id: UUID = UUID()
    let expr: String
    let result: String
}

final class TabRouter: ObservableObject {
    @Published var selected: Int = 0
}

final class CalcState: ObservableObject {
    @Published var expression: String = ""
    @Published var result: String = "0"
    @Published var errorMessage: String?
    @Published var history: [HistoryItem] = []
    @Published var ans: Double = 0

    private let historyKey = "MathWatch.History.v1"
    private let angleKey = "MathWatch.Angle.v1"

    init() {
        if let data = UserDefaults.standard.data(forKey: historyKey),
           let items = try? JSONDecoder().decode([HistoryItem].self, from: data) {
            history = items
        }
    }

    var angleMode: AngleMode {
        get {
            return AngleMode(rawValue: UserDefaults.standard.string(forKey: angleKey) ?? "DEG") ?? .deg
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: angleKey)
            objectWillChange.send()
        }
    }

    func append(_ text: String) {
        expression += text
        errorMessage = nil
    }

    func clear() {
        expression = ""
        result = "0"
        errorMessage = nil
    }

    func backspace() {
        if !expression.isEmpty {
            expression.removeLast()
            errorMessage = nil
        }
    }

    func wrap(prefix: String, suffix: String) {
        let base = expression.isEmpty ? result : expression
        expression = prefix + base + suffix
        errorMessage = nil
    }

    func insertFunction(_ name: String) {
        append(name + "(")
    }

    func equals() {
        let source = expression.trimmingCharacters(in: .whitespaces)
        guard !source.isEmpty else { return }

        do {
            let expr = try Expression.compile(source)
            let ctx = EvalContext(x: 0, ans: ans, angle: angleMode)
            let value = try expr.evaluate(ctx)
            guard value.isFinite else {
                errorMessage = "结果溢出"
                return
            }
            let text = formatNumber(value)
            result = text
            ans = value
            expression = text
            errorMessage = nil
            history.insert(HistoryItem(expr: source, result: text), at: 0)
            if history.count > 60 {
                history = Array(history.prefix(60))
            }
            saveHistory()
        } catch let error as MathError {
            errorMessage = error.errorDescription ?? "错误"
        } catch {
            errorMessage = "计算错误"
        }
    }

    func use(_ item: HistoryItem) {
        expression = item.expr
        result = item.result
        errorMessage = nil
    }

    func clearHistory() {
        history = []
        saveHistory()
    }

    private func saveHistory() {
        if let data = try? JSONEncoder().encode(history) {
            UserDefaults.standard.set(data, forKey: historyKey)
        }
    }
}
