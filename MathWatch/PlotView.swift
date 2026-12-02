import SwiftUI

private struct PlotData {
    var points: [(Double, Double?)] = []
    var yMin: Double = -1
    var yMax: Double = 1
}

private func projectX(_ x: Double, _ xMin: Double, _ xMax: Double, _ size: CGSize) -> CGFloat {
    return CGFloat((x - xMin) / (xMax - xMin)) * size.width
}

private func projectY(_ y: Double, _ data: PlotData, _ size: CGSize) -> CGFloat {
    return size.height - CGFloat((y - data.yMin) / (data.yMax - data.yMin)) * size.height
}

private func buildPlotData(_ expr: Expression, xMin: Double, xMax: Double, count: Int = 240) -> PlotData {
    var data = PlotData()
    var finite: [Double] = []

    for i in 0..<count {
        let x = xMin + (xMax - xMin) * Double(i) / Double(count - 1)
        if let y = expr.sample(at: x), Swift.abs(y) < 1e12 {
            data.points.append((x, y))
            finite.append(y)
        } else {
            data.points.append((x, nil))
        }
    }

    guard !finite.isEmpty else {
        return data
    }

    let sorted = finite.sorted()
    let loIdx = min(max(Int(Double(sorted.count) * 0.03), 0), sorted.count - 1)
    let hiIdx = min(max(Int(Double(sorted.count) * 0.97), 0), sorted.count - 1)
    var lo = sorted[loIdx]
    var hi = sorted[hiIdx]
    if hi - lo < 1e-9 {
        lo -= 1
        hi += 1
    }
    let pad = (hi - lo) * 0.12
    data.yMin = lo - pad
    data.yMax = hi + pad
    return data
}

private func gridPath(_ size: CGSize) -> Path {
    var path = Path()
    for i in 0...8 {
        let x = size.width * CGFloat(i) / 8
        path.move(to: CGPoint(x: x, y: 0))
        path.addLine(to: CGPoint(x: x, y: size.height))
    }
    for i in 0...6 {
        let y = size.height * CGFloat(i) / 6
        path.move(to: CGPoint(x: 0, y: y))
        path.addLine(to: CGPoint(x: size.width, y: y))
    }
    return path
}

private func axesPath(_ size: CGSize, _ data: PlotData, _ xMin: Double, _ xMax: Double) -> Path {
    var path = Path()
    let yZero = projectY(0, data, size)
    if yZero >= 0 && yZero <= size.height {
        path.move(to: CGPoint(x: 0, y: yZero))
        path.addLine(to: CGPoint(x: size.width, y: yZero))
    }
    let xZero = projectX(0, xMin, xMax, size)
    if xZero >= 0 && xZero <= size.width {
        path.move(to: CGPoint(x: xZero, y: 0))
        path.addLine(to: CGPoint(x: xZero, y: size.height))
    }
    return path
}

private func curvePath(_ data: PlotData, _ xMin: Double, _ xMax: Double, _ size: CGSize) -> Path {
    var path = Path()
    var started = false
    for (x, yOpt) in data.points {
        guard let y = yOpt else {
            started = false
            continue
        }
        let py = projectY(y, data, size)
        if py < -size.height * 2 || py > size.height * 3 {
            started = false
            continue
        }
        let point = CGPoint(x: projectX(x, xMin, xMax, size), y: py)
        if started {
            path.addLine(to: point)
        } else {
            path.move(to: point)
            started = true
        }
    }
    return path
}

private struct PlotCanvas: View {
    let data: PlotData
    let xMin: Double
    let xMax: Double

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                gridPath(geo.size).stroke(Color.secondary.opacity(0.28), lineWidth: 0.5)
                axesPath(geo.size, data, xMin, xMax).stroke(Color.secondary.opacity(0.65), lineWidth: 1)
                curvePath(data, xMin, xMax, geo.size).stroke(Color.orange, lineWidth: 2)
            }
            .clipped()
        }
        .frame(height: 150)
        .background(Color.secondary.opacity(0.08))
        .cornerRadius(8)
    }
}

struct PlotView: View {
    @State private var exprText: String = "sin(x)"
    @State private var xMin: Double = -10
    @State private var xMax: Double = 10
    @State private var showTable: Bool = false

    private let presets = ["sin(x)", "cos(x)", "x^2", "sqrt(x)", "exp(x)", "1/x", "abs(x)", "x^3-3x"]
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 4)

    private var compiled: Expression? {
        return try? Expression.compile(exprText)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                HStack(spacing: 4) {
                    Text("f(x) =").font(.caption)
                    TextField("sin(x)", text: $exprText)
                        .font(.system(size: 13, design: .monospaced))
                }
                .padding(6)
                .background(Color.secondary.opacity(0.12))
                .cornerRadius(8)

                if let expr = compiled {
                    plotSection(expr)
                } else {
                    Text("表达式无法解析：检查括号与函数名")
                        .font(.caption2)
                        .foregroundColor(.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    PlotCanvas(data: PlotData(), xMin: xMin, xMax: xMax)
                    controlRow()
                }

                Text("绘图按弧度 RAD；定义域外自动断开曲线")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 10)
        }
        .navigationTitle("函数图像")
    }

    private func plotSection(_ expr: Expression) -> some View {
        let data = buildPlotData(expr, xMin: xMin, xMax: xMax)
        return VStack(spacing: 8) {
            PlotCanvas(data: data, xMin: xMin, xMax: xMax)
            Text("x \(formatNumber(xMin)) ~ \(formatNumber(xMax)) · y \(formatNumber(data.yMin)) ~ \(formatNumber(data.yMax))")
                .font(.caption2)
                .foregroundColor(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)

            controlRow()

            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(presets, id: \.self) { preset in
                    Button(action: { exprText = preset }) {
                        Text(preset)
                            .font(.system(size: 11, design: .monospaced))
                            .minimumScaleFactor(0.6)
                            .lineLimit(1)
                            .frame(maxWidth: .infinity, minHeight: 26)
                            .background(Color.secondary.opacity(0.18))
                            .cornerRadius(5)
                    }
                    .buttonStyle(.plain)
                }
            }

            Button(action: { showTable.toggle() }) {
                Text(showTable ? "隐藏函数值表" : "显示函数值表")
                    .font(.caption2)
            }

            if showTable {
                VStack(alignment: .leading, spacing: 1) {
                    ForEach(tableRows(expr), id: \.self) { row in
                        Text(row)
                            .font(.system(size: 10, design: .monospaced))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(4)
                .background(Color.secondary.opacity(0.1))
                .cornerRadius(6)
            }
        }
    }

    private func controlRow() -> some View {
        return VStack(spacing: 4) {
            HStack(spacing: 4) {
                smallButton("放大") { zoom(0.5) }
                smallButton("缩小") { zoom(2) }
                smallButton("重置") { xMin = -10; xMax = 10 }
            }
            HStack(spacing: 4) {
                smallButton("← 平移") { pan(-0.2) }
                smallButton("平移 →") { pan(0.2) }
            }
        }
    }

    private func smallButton(_ title: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11))
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .frame(maxWidth: .infinity, minHeight: 26)
                .background(Color.secondary.opacity(0.18))
                .cornerRadius(5)
        }
        .buttonStyle(.plain)
    }

    private func zoom(_ factor: Double) {
        let mid = (xMin + xMax) / 2
        let half = (xMax - xMin) / 2 * factor
        xMin = mid - half
        xMax = mid + half
    }

    private func pan(_ fraction: Double) {
        let shift = (xMax - xMin) * fraction
        xMin += shift
        xMax += shift
    }

    private func tableRows(_ expr: Expression) -> [String] {
        return (0..<7).map { i in
            let x = xMin + (xMax - xMin) * Double(i) / 6
            let y = expr.sample(at: x).map { formatNumber($0) } ?? "无定义"
            return "x=\(formatNumber(x))   f=\(y)"
        }
    }
}
