import SwiftUI

@main
struct MathWatchPhoneApp: App {
    var body: some Scene {
        WindowGroup {
            PhoneRootView()
        }
    }
}

struct PhoneRootView: View {
    var body: some View {
        NavigationView {
            List {
                Section("把计算器装到 Apple Watch") {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("本 App 是 iOS 宿主 + 内嵌 Watch App 的结构。安装到 iPhone 后，配对的手表会出现 MathWatch。")
                        Text("如果手表上没有自动出现，请按下面步骤手动安装一次。")
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }

                Section("安装步骤") {
                    StepRow(number: 1, text: "确认 iPhone 与 Apple Watch 已配对，且手表蓝牙/Wi‑Fi 正常。")
                    StepRow(number: 2, text: "在 iPhone 上打开系统自带的 Watch App。")
                    StepRow(number: 3, text: "进入「我的手表」→「可用 App」列表，找到 MathWatch。")
                    StepRow(number: 4, text: "点右侧「安装」，等待手表主屏出现 MathWatch 图标。")
                    StepRow(number: 5, text: "若列表里没有，重启 iPhone 与手表后重新打开 Watch App 刷新。")
                }

                Section("如果依然装不上") {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("签名要求：iOS App 与 Watch App 是两个独立 Bundle ID，需要各自有效的签名与描述文件。用 Xcode 打开工程、选中自己的 Team 并直接 Run 到 iPhone，Xcode 会自动处理两者。")
                        Text("也可以把随包附带的 MathWatch-watchos.ipa 交给 Xcode / Apple Configurator，直接安装到手表。")
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }

                Section("Bundle ID") {
                    KeyValueRow(key: "iOS 宿主", value: "com.mathwatch.MathWatch")
                    KeyValueRow(key: "Watch App", value: "com.mathwatch.MathWatch.watch")
                }

                Section("手表端功能") {
                    LabelRow(text: "表达式计算：优先级、括号、隐式乘法、幂、阶乘、Ans")
                    LabelRow(text: "开根：√ / sqrt / cbrt / root(n,x) n 次根")
                    LabelRow(text: "29 个科学函数、DEG / RAD 角度切换")
                    LabelRow(text: "函数图像：采样曲线、网格坐标轴、缩放平移、函数值表")
                    LabelRow(text: "历史记录持久化")
                }
            }
            .navigationTitle("MathWatch")
        }
    }
}

private struct StepRow: View {
    let number: Int
    let text: String
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(number)")
                .font(.headline)
                .foregroundStyle(.white)
                .frame(width: 26, height: 26)
                .background(Circle().fill(Color.orange))
            Text(text)
        }
        .padding(.vertical, 2)
    }
}

private struct KeyValueRow: View {
    let key: String
    let value: String
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(key).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.system(.footnote, design: .monospaced))
        }
    }
}

private struct LabelRow: View {
    let text: String
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(.orange)
            Text(text)
        }
    }
}
