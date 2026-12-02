# MathWatch — Apple Watch 专业数学计算器

一个独立 watchOS App（SwiftUI，watchOS 9.0+），带表达式解析引擎、科学计算与函数图像绘制。仓库的 GitHub Actions 会构建出**未签名 IPA**，签名与安装由使用者自行处理。

## 功能

- **表达式计算**：四则运算、括号、运算优先级、隐式乘法（`2π`、`2sin(x)`、`3(1+2)`）、幂 `^`、取模 `%`、阶乘 `!`、`Ans` 复用上一结果。
- **开根与幂**：`√(9)`、`sqrt(x)`、`cbrt(x)`、`root(n,x)`（n 次根，例如 `root(3,8)=2`）、`x²`、`xʸ`。
- **科学函数**：`sin cos tan asin acos atan sinh cosh tanh ln log log2 log10 exp abs floor ceil round sign deg rad pow logb atan2 mod min max`。
- **角度单位**：DEG / RAD 切换，三角函数输入与反三角函数输出自动换算。
- **函数图像**：输入 `f(x)`，自动采样 240 点绘制曲线、网格、坐标轴；支持放大/缩小/平移/重置、8 个预设函数、函数值表；定义域外或奇点自动断开曲线，y 轴按 3%~97% 分位自适应（避免 `1/x` 把图像压平）。
- **历史记录**：本地持久化，点一条即可回填到计算页继续算。

## 目录结构

```
project.yml                      XcodeGen 项目描述（生成 .xcodeproj）
MathWatch/MathWatchApp.swift     @main 入口
MathWatch/ContentView.swift      分页容器（计算 / 图像 / 历史 / 说明）
MathWatch/Expression.swift       词法分析 + Pratt 解析器 + 求值器
MathWatch/Store.swift            状态、历史、角度单位持久化
MathWatch/CalculatorView.swift   计算器键盘与显示
MathWatch/PlotView.swift         函数图像绘制
MathWatch/HistoryView.swift      历史与说明
MathWatch/Info.plist             watchOS App bundle 配置
scripts/ci_build.sh              CI 上的 xcodebuild 构建脚本
build_ipa.sh                     本地一键生成未签名 IPA
.github/workflows/build-ipa.yml  macOS CI 编译 + 打包 + 发布未签名 IPA
```

## 在 macOS 上自己构建（Xcode 15+）

```bash
brew install xcodegen
cd MathWatch
./build_ipa.sh          # 自动生成工程、编译、打包、校验
```

等价的手工命令：

```bash
xcodegen generate --spec project.yml
xcodebuild -project MathWatch.xcodeproj \
  -scheme MathWatch -configuration Release -sdk watchos \
  -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY= \
  ONLY_ACTIVE_ARCH=YES DISABLE_DIAMOND_PROBLEM_DIAGNOSTIC=YES build
```

生成的 `.app` 在 `build/Build/Products/Release-watchos/MathWatch.app`。打包 IPA：

```bash
rm -rf Payload && mkdir Payload
cp -R build/Build/Products/Release-watchos/MathWatch.app Payload/
zip -qry MathWatch.ipa Payload
```

## 签名与安装（自行处理）

CI 产出的是**未签名 IPA**（`CODE_SIGNING_ALLOWED=NO`，包内无 `_CodeSignature`、无描述文件），因为签名需要你自己的证书与描述文件。IPA 结构为 `Payload/MathWatch.app/`，内含 watchOS 通用二进制（arm64_32 + arm64）与 Info.plist。

1. **推荐**：用 Xcode 打开 `MathWatch.xcodeproj` → Target `MathWatch` → Signing & Capabilities → 勾选 Automatically manage signing 并选择你的 Team → 把 `PRODUCT_BUNDLE_IDENTIFIER`（`com.mathwatch.MathWatch`）改成你自己的 Bundle ID → 选择配对的 Apple Watch 设备直接 Run 安装，或 Product → Archive 后导出。
2. **重签 IPA**：解压 IPA，用自己的签名身份对 `Payload/MathWatch.app` 做 `codesign`，带正确的 entitlements，再重新打包。注意 watchOS App 通常通过配对 iPhone 上的 Xcode / Apple Configurator / TestFlight 分发，不能像 iOS 那样随意侧载。

## 表达式语法速查

| 写法 | 含义 |
| --- | --- |
| `2+3*4` | 优先级 |
| `2^3^2` | 右结合幂，等于 512 |
| `-2^2` | 等于 -4（幂优先于一元负号） |
| `2π`、`2sin(30)`、`3(1+2)` | 隐式乘法 |
| `√(9)`、`root(3,8)` | 平方根、三次根 |
| `sin(30)` | DEG 模式下等于 0.5 |
| `Ans*2` | 上一结果乘 2 |
| `root(2,x)` | 绘图页写作 `sqrt(x)` 亦可 |
| `logb(2,8)` | 以 2 为底 8 的对数，等于 3 |

绘图页固定按**弧度**计算，`sin(x)` 的周期是 2π；可在输入框写任意含 `x` 的表达式，例如 `x^3-3x`、`exp(-x^2)`、`abs(x)`。

## CI

`.github/workflows/build-ipa.yml` 在 `macos-15` 上用 XcodeGen 生成工程，调用 `scripts/ci_build.sh` 编译并打包成 `MathWatch.ipa`，再把 IPA 上传为 GitHub Release 资源与 Actions artifact。在 Actions 页面手动 `Run workflow` 触发。

**关于产品类型**：Xcode 16 命令行构建 `application.watchapp2` 时，`CopyAndPreserveArchs` 与 `Ld` 会争用同一可执行文件并报 `Multiple commands produce`（ad-hoc 身份、单架构、archive 均无法绕过）。本项目因此使用普通 `type: application` + `SDKROOT=watchos`；Xcode 会根据 Info.plist 中的 `WKApplication=1`、`UIDeviceFamily=4` 自动补齐 `CFBundleSupportedPlatforms=WatchOS` 等键，产物仍是标准 watchOS App。该配置已在 macOS 15 / Xcode 16.4 上验证可编译。

## 已知限制

- 未附带 AppIcon（asset catalog），系统显示默认占位图标；如需上架，请自行在 Xcode 里添加 `Assets.xcassets/AppIcon.appiconset`。
- IPA 未签名，不能直接在真机安装，需要先签名。
- 阶乘仅支持 0~170 的整数；负数开偶次方、除以零、log 非正数等会返回明确错误提示。
- 已在 macOS CI 上完成编译与打包验证，但未在 Apple Watch 模拟器或真机上运行验证 UI 交互与 Digital Crown 等运行时行为。
