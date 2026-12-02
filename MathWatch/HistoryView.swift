import SwiftUI

struct HistoryView: View {
    @EnvironmentObject var state: CalcState
    @EnvironmentObject var router: TabRouter

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                if state.history.isEmpty {
                    Text("暂无历史记录，先去计算页算一题")
                        .font(.caption)
                        .foregroundColor(.secondary)
                } else {
                    Button(action: { state.clearHistory() }) {
                        Text("清空历史").font(.caption2)
                    }

                    ForEach(state.history) { item in
                        Button(action: {
                            state.use(item)
                            router.selected = 0
                        }) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(item.expr)
                                    .font(.system(size: 11, design: .monospaced))
                                    .lineLimit(1)
                                Text("= " + item.result)
                                    .font(.system(size: 15, weight: .semibold, design: .monospaced))
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(5)
                            .background(Color.secondary.opacity(0.12))
                            .cornerRadius(6)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 10)
        }
        .navigationTitle("历史")
    }
}

struct AboutView: View {
    @EnvironmentObject var state: CalcState

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text("MathWatch 1.0").font(.headline)
                Text("独立 watchOS 应用 · SwiftUI · 未签名构建")
                    .font(.caption2)
                    .foregroundColor(.secondary)

                Group {
                    Text("计算页").font(.subheadline)
                    Text("四则运算、括号、优先级、幂 ^、开方 √、n 次根 root(n,x)、阶乘 !、隐式乘法 2π、2sin(x)、Ans 上一结果、π 与 e。")
                        .font(.caption2)
                    Text("科学函数").font(.subheadline)
                    Text("sqrt / cbrt / abs / exp / ln / log / log2 / sin / cos / tan / asin / acos / atan / sinh / cosh / tanh / floor / ceil / round / sign / deg / rad / root / pow / logb / atan2 / mod / min / max。")
                        .font(.caption2)
                    Text("函数图像页").font(.subheadline)
                    Text("输入 f(x)，自动采样绘制曲线、网格与坐标轴，支持放大缩小、平移、预设函数、函数值表；定义域外自动断开，按弧度 RAD 计算。")
                        .font(.caption2)
                    Text("角度单位").font(.subheadline)
                    Text("当前 \(state.angleMode.rawValue)。三角函数输入与反三角函数输出随此设置换算。")
                        .font(.caption2)
                    Text("关于签名").font(.subheadline)
                    Text("本构建产物未签名，请用你自己的 Apple Developer 账号在 Xcode 里选 Team 后编译安装，或自行重签名后分发。")
                        .font(.caption2)
                }
                .foregroundColor(.secondary)
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 10)
        }
        .navigationTitle("说明")
    }
}
