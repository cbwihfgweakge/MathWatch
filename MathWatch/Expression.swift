import Foundation
import Darwin

// MARK: - Angle mode

enum AngleMode: String, CaseIterable, Identifiable {
    case deg = "DEG"
    case rad = "RAD"
    var id: String { rawValue }
}

struct EvalContext {
    var x: Double = 0
    var ans: Double = 0
    var angle: AngleMode = .deg
}

enum MathError: Error, LocalizedError {
    case emptyExpression
    case invalidCharacter(String)
    case unexpectedToken(String)
    case mismatchedParentheses
    case unknownIdentifier(String)
    case wrongArgumentCount(String)
    case divisionByZero
    case domainError(String)
    case overflow

    var errorDescription: String? {
        switch self {
        case .emptyExpression: return "空表达式"
        case .invalidCharacter(let s): return "非法字符 \(s)"
        case .unexpectedToken(let s): return "语法错误 \(s)"
        case .mismatchedParentheses: return "括号不匹配"
        case .unknownIdentifier(let s): return "未知符号 \(s)"
        case .wrongArgumentCount(let s): return "参数个数错误 \(s)"
        case .divisionByZero: return "除数为零"
        case .domainError(let s): return "定义域错误 \(s)"
        case .overflow: return "结果溢出"
        }
    }
}

// MARK: - Tokenizer

private enum Token {
    case number(Double)
    case id(String)
    case op(String)
    case lparen
    case rparen
    case comma
    case eof

    var label: String {
        switch self {
        case .number(let v): return String(v)
        case .id(let s): return s
        case .op(let s): return s
        case .lparen: return "("
        case .rparen: return ")"
        case .comma: return ","
        case .eof: return "结束"
        }
    }
}

private func tokenize(_ text: String) throws -> [Token] {
    var tokens: [Token] = []
    let chars = Array(text)
    var i = 0

    while i < chars.count {
        let c = chars[i]

        if c.isWhitespace {
            i += 1
            continue
        }

        // Numbers, including scientific notation (1e-3)
        if c.isNumber || c == "." {
            var buf = ""
            while i < chars.count {
                let ch = chars[i]
                if ch.isNumber || ch == "." {
                    buf.append(ch)
                    i += 1
                    continue
                }
                if ch == "e" || ch == "E" {
                    var j = i + 1
                    if j < chars.count && (chars[j] == "+" || chars[j] == "-" || chars[j] == "−") {
                        j += 1
                    }
                    if j < chars.count && chars[j].isNumber {
                        buf.append("e")
                        i += 1
                        if i < chars.count && (chars[i] == "+" || chars[i] == "-" || chars[i] == "−") {
                            buf.append(chars[i] == "−" ? "-" : chars[i])
                            i += 1
                        }
                        while i < chars.count && chars[i].isNumber {
                            buf.append(chars[i])
                            i += 1
                        }
                    }
                }
                break
            }
            guard let value = Double(buf) else {
                throw MathError.invalidCharacter(buf)
            }
            tokens.append(.number(value))
            continue
        }

        // Identifiers: functions, constants, variable x
        if c.isLetter || c == "π" {
            var buf = ""
            while i < chars.count {
                let ch = chars[i]
                if ch.isLetter || ch.isNumber || ch == "π" {
                    buf.append(ch)
                    i += 1
                } else {
                    break
                }
            }
            tokens.append(.id(buf == "π" ? "pi" : buf.lowercased()))
            continue
        }

        // Operators and symbol aliases
        switch c {
        case "+": tokens.append(.op("+")); i += 1
        case "-", "−": tokens.append(.op("-")); i += 1
        case "*", "×", "·": tokens.append(.op("*")); i += 1
        case "/", "÷": tokens.append(.op("/")); i += 1
        case "^": tokens.append(.op("^")); i += 1
        case "%": tokens.append(.op("%")); i += 1
        case "!": tokens.append(.op("!")); i += 1
        case "(": tokens.append(.lparen); i += 1
        case ")": tokens.append(.rparen); i += 1
        case ",", ";": tokens.append(.comma); i += 1
        case "√": tokens.append(.id("sqrt")); i += 1
        default:
            throw MathError.invalidCharacter(String(c))
        }
    }

    tokens.append(.eof)
    return tokens
}

// MARK: - AST

indirect enum Node {
    case num(Double)
    case constant(Double)
    case variable
    case ans
    case neg(Node)
    case fact(Node)
    case binary(String, Node, Node)
    case function(String, [Node])
}

// MARK: - Parser (Pratt / precedence climbing, with implicit multiplication)

private final class Parser {
    let tokens: [Token]
    var pos = 0

    init(_ tokens: [Token]) {
        self.tokens = tokens
    }

    var current: Token {
        return tokens[min(pos, tokens.count - 1)]
    }

    func advance() {
        pos += 1
    }

    func parse() throws -> Node {
        if tokens.count <= 1 {
            throw MathError.emptyExpression
        }
        let node = try expression(minPrec: 0)
        if case .eof = current {
            return node
        }
        throw MathError.unexpectedToken(current.label)
    }

    private func startsPrimary(_ t: Token) -> Bool {
        switch t {
        case .number, .id, .lparen: return true
        default: return false
        }
    }

    private func binaryInfo(_ t: Token) -> (String, Int, Bool)? {
        guard case .op(let s) = t else { return nil }
        switch s {
        case "+", "-": return (s, 10, false)
        case "*", "/", "%": return (s, 20, false)
        case "^": return (s, 30, true)
        default: return nil
        }
    }

    func expression(minPrec: Int) throws -> Node {
        var left = try prefix()

        while true {
            // Postfix factorial
            if case .op("!") = current {
                advance()
                left = .fact(left)
                continue
            }

            // Implicit multiplication: 2pi, 2sin(x), 3(1+2)
            if startsPrimary(current) && 20 >= minPrec {
                let right = try expression(minPrec: 21)
                left = .binary("*", left, right)
                continue
            }

            guard let (op, prec, rightAssoc) = binaryInfo(current), prec >= minPrec else {
                break
            }
            advance()
            let rhsMin = rightAssoc ? prec : prec + 1
            let right = try expression(minPrec: rhsMin)
            left = .binary(op, left, right)
        }

        return left
    }

    private func prefix() throws -> Node {
        switch current {
        case .number(let v):
            advance()
            return .num(v)

        case .op("+"):
            advance()
            return try expression(minPrec: 25)

        case .op("-"):
            advance()
            return .neg(try expression(minPrec: 25))

        case .lparen:
            advance()
            let inner = try expression(minPrec: 0)
            guard case .rparen = current else {
                throw MathError.mismatchedParentheses
            }
            advance()
            return inner

        case .id(let name):
            advance()
            switch name {
            case "pi": return .constant(Double.pi)
            case "e": return .constant(2.718281828459045)
            case "x": return .variable
            case "ans": return .ans
            default:
                if case .lparen = current {
                    advance()
                    var args: [Node] = []
                    if case .rparen = current {
                        advance()
                    } else {
                        while true {
                            args.append(try expression(minPrec: 0))
                            if case .comma = current {
                                advance()
                                continue
                            }
                            guard case .rparen = current else {
                                throw MathError.mismatchedParentheses
                            }
                            advance()
                            break
                        }
                    }
                    return .function(name, args)
                }
                throw MathError.unknownIdentifier(name)
            }

        default:
            throw MathError.unexpectedToken(current.label)
        }
    }
}

// MARK: - Evaluator

private func toRadians(_ v: Double, _ mode: AngleMode) -> Double {
    return mode == .deg ? v * Double.pi / 180.0 : v
}

private func fromRadians(_ v: Double, _ mode: AngleMode) -> Double {
    return mode == .deg ? v * 180.0 / Double.pi : v
}

private func clamp(_ v: Double, _ lo: Double, _ hi: Double) -> Double {
    return min(max(v, lo), hi)
}

private func evalNode(_ node: Node, _ ctx: EvalContext) throws -> Double {
    switch node {
    case .num(let v):
        return v

    case .constant(let v):
        return v

    case .variable:
        return ctx.x

    case .ans:
        return ctx.ans

    case .neg(let a):
        return -(try evalNode(a, ctx))

    case .fact(let a):
        let v = try evalNode(a, ctx)
        if v < 0 || v != v.rounded() || v > 170 {
            throw MathError.domainError("阶乘仅支持 0~170 的整数")
        }
        return Darwin.tgamma(v + 1).rounded()

    case .binary(let op, let l, let r):
        let a = try evalNode(l, ctx)
        let b = try evalNode(r, ctx)
        switch op {
        case "+": return a + b
        case "-": return a - b
        case "*": return a * b
        case "/":
            if b == 0 { throw MathError.divisionByZero }
            return a / b
        case "%":
            if b == 0 { throw MathError.divisionByZero }
            return a.truncatingRemainder(dividingBy: b)
        case "^":
            return pow(a, b)
        default:
            throw MathError.unexpectedToken(op)
        }

    case .function(let name, let args):
        let v = try args.map { try evalNode($0, ctx) }

        switch name {
        // One-argument functions
        case "sqrt":
            guard v.count == 1 else { throw MathError.wrongArgumentCount(name) }
            guard v[0] >= 0 else { throw MathError.domainError("sqrt") }
            return Darwin.sqrt(v[0])
        case "cbrt":
            guard v.count == 1 else { throw MathError.wrongArgumentCount(name) }
            return Darwin.cbrt(v[0])
        case "abs":
            guard v.count == 1 else { throw MathError.wrongArgumentCount(name) }
            return Swift.abs(v[0])
        case "exp":
            guard v.count == 1 else { throw MathError.wrongArgumentCount(name) }
            return Darwin.exp(v[0])
        case "ln":
            guard v.count == 1 else { throw MathError.wrongArgumentCount(name) }
            guard v[0] > 0 else { throw MathError.domainError("ln") }
            return Darwin.log(v[0])
        case "log", "log10":
            guard v.count == 1 else { throw MathError.wrongArgumentCount(name) }
            guard v[0] > 0 else { throw MathError.domainError("log") }
            return Darwin.log10(v[0])
        case "log2":
            guard v.count == 1 else { throw MathError.wrongArgumentCount(name) }
            guard v[0] > 0 else { throw MathError.domainError("log2") }
            return Darwin.log2(v[0])
        case "sin":
            guard v.count == 1 else { throw MathError.wrongArgumentCount(name) }
            return Darwin.sin(toRadians(v[0], ctx.angle))
        case "cos":
            guard v.count == 1 else { throw MathError.wrongArgumentCount(name) }
            return Darwin.cos(toRadians(v[0], ctx.angle))
        case "tan":
            guard v.count == 1 else { throw MathError.wrongArgumentCount(name) }
            return Darwin.tan(toRadians(v[0], ctx.angle))
        case "asin":
            guard v.count == 1 else { throw MathError.wrongArgumentCount(name) }
            return fromRadians(Darwin.asin(clamp(v[0], -1, 1)), ctx.angle)
        case "acos":
            guard v.count == 1 else { throw MathError.wrongArgumentCount(name) }
            return fromRadians(Darwin.acos(clamp(v[0], -1, 1)), ctx.angle)
        case "atan":
            guard v.count == 1 else { throw MathError.wrongArgumentCount(name) }
            return fromRadians(Darwin.atan(v[0]), ctx.angle)
        case "sinh":
            guard v.count == 1 else { throw MathError.wrongArgumentCount(name) }
            return Darwin.sinh(v[0])
        case "cosh":
            guard v.count == 1 else { throw MathError.wrongArgumentCount(name) }
            return Darwin.cosh(v[0])
        case "tanh":
            guard v.count == 1 else { throw MathError.wrongArgumentCount(name) }
            return Darwin.tanh(v[0])
        case "floor":
            guard v.count == 1 else { throw MathError.wrongArgumentCount(name) }
            return Darwin.floor(v[0])
        case "ceil":
            guard v.count == 1 else { throw MathError.wrongArgumentCount(name) }
            return Darwin.ceil(v[0])
        case "round":
            guard v.count == 1 else { throw MathError.wrongArgumentCount(name) }
            return v[0].rounded()
        case "sign":
            guard v.count == 1 else { throw MathError.wrongArgumentCount(name) }
            return v[0] > 0 ? 1 : (v[0] < 0 ? -1 : 0)
        case "deg":
            guard v.count == 1 else { throw MathError.wrongArgumentCount(name) }
            return v[0] * 180.0 / Double.pi
        case "rad":
            guard v.count == 1 else { throw MathError.wrongArgumentCount(name) }
            return v[0] * Double.pi / 180.0

        // Two-argument functions
        case "root":
            guard v.count == 2 else { throw MathError.wrongArgumentCount(name) }
            if v[0] == 0 { throw MathError.domainError("root 的次数不能为 0") }
            if v[1] < 0 && (1.0 / v[0]) != (1.0 / v[0]).rounded() {
                throw MathError.domainError("负数的偶次根")
            }
            return pow(v[1], 1.0 / v[0])
        case "pow":
            guard v.count == 2 else { throw MathError.wrongArgumentCount(name) }
            return pow(v[0], v[1])
        case "logb":
            guard v.count == 2 else { throw MathError.wrongArgumentCount(name) }
            guard v[0] > 0 && v[0] != 1 && v[1] > 0 else { throw MathError.domainError("logb") }
            return Darwin.log(v[1]) / Darwin.log(v[0])
        case "atan2":
            guard v.count == 2 else { throw MathError.wrongArgumentCount(name) }
            return fromRadians(Darwin.atan2(v[0], v[1]), ctx.angle)
        case "mod":
            guard v.count == 2 else { throw MathError.wrongArgumentCount(name) }
            if v[1] == 0 { throw MathError.divisionByZero }
            return v[0].truncatingRemainder(dividingBy: v[1])
        case "min":
            guard v.count == 2 else { throw MathError.wrongArgumentCount(name) }
            return Swift.min(v[0], v[1])
        case "max":
            guard v.count == 2 else { throw MathError.wrongArgumentCount(name) }
            return Swift.max(v[0], v[1])

        default:
            throw MathError.unknownIdentifier(name)
        }
    }
}

// MARK: - Public facade

struct Expression {
    let source: String
    private let node: Node

    static func compile(_ source: String) throws -> Expression {
        let tokens = try tokenize(source)
        let parsed = try Parser(tokens).parse()
        return Expression(source: source, node: parsed)
    }

    func evaluate(_ ctx: EvalContext) throws -> Double {
        return try evalNode(node, ctx)
    }

    /// Returns nil for out-of-domain or non-finite values (used by the plotter to break the curve).
    func sample(at x: Double, angle: AngleMode = .rad, ans: Double = 0) -> Double? {
        let ctx = EvalContext(x: x, ans: ans, angle: angle)
        guard let v = try? evalNode(node, ctx), v.isFinite else {
            return nil
        }
        return v
    }
}

func formatNumber(_ v: Double) -> String {
    if !v.isFinite {
        return "错误"
    }
    if v == 0 {
        return "0"
    }
    if Swift.abs(v) >= 1e12 || Swift.abs(v) < 1e-8 {
        return String(format: "%.6e", v)
    }
    return String(format: "%.10g", v)
}
