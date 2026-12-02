# MathWatch — Apple Watch 专业数学计算器

SwiftUI 实现的 Apple Watch 计算器，含表达式解析、开根 / n 次根、科学函数、函数图像与历史记录。

## 这一版修了什么

上一版交付的 `MathWatch.ipa` 是**裸 watchOS 平台 App**：`Payload/MathWatch.app` 里只有一个 watchOS 可执行文件，`UIDeviceFamily=4`。把它用侧载工具装到 **iPhone** 上，iOS 不会为它生成主屏图标，也不会把它推送到配对的手表 —— 这正是「提示安装成功，但没有图标、Watch 里也没有这个软件」的原因。watchOS App 本来就不在 iPhone 主屏显示，而 iPhone 分发手表 App 的机制依赖 **iOS App 内嵌的 `Watch/` 目录**，不是靠一个 watchOS 平台的 IPA。

这一版改成标准的**双 App 结构**：

```
MathWatch.ipa
└── Payload/
    └── MathWatch.app/                 iOS 宿主（有图标，装到 iPhone）
        ├── MathWatch                  iOS 可执行文件
        ├── Info.plist                 UIDeviceFamily = 1,2
        ├── Assets.car                 AppIcon
        └── Watch/
            └── MathWatchWatch.app/    watchOS App（由 iPhone 分发到手表）
                ├── MathWatchWatch     watchOS 可执行文件
                └── Info.plist         WKApplication=1
                                       WKCompanionAppBundleIdentifier=com.mathwatch.MathWatch
```

关键约束：watch App 的 Bundle ID 必须以 iOS 宿主为前缀（`com.mathwatch.MathWatch.watch`），且 `WKCompanionAppBundleIdentifier` 必须等于宿主 Bundle ID（`com.mathwatch.MathWatch`）。iOS 才会把它列为「可用 App」并允许安装到手表。

## 两个交付文件

| 文件 | 用途 |
| --- | --- |
| `MathWatch.ipa` | **主交付**。iOS 宿主 + 内嵌 Watch App，装到 iPhone |
| `MathWatch-watchos.ipa` | 备用。**独立** watchOS App（已移除 companion 声明），可用 Xcode / Apple Configurator 直接装到手表 |

两个都是**未签名** IPA，签名按约定由你自行处理。

## 选项 1：如何安装

### 方式 A — 装到 iPhone，再同步到手表（对应主交付 IPA）

1. **先签名**。iOS App 和 Watch App 是**两个 Bundle ID**，需要两份有效的签名 / 描述文件；用同一个 Team 签。最省事的做法是跳过手动重签，直接用 Xcode 打开工程（见方式 B）。
2. 把 `MathWatch.ipa` 装到 iPhone（Xcode、Apple Configurator、Sideloadly / AltStore / TrollStore 等均可，取决于你的环境）。
3. 确认 iPhone 与 Apple Watch 已配对、手表在线。
4. 打开 iPhone 上的系统 **Watch App** →「我的手表」→ 下拉到「**可用 App**」→ 找到 **MathWatch** → 点「安装」。
5. 等待手表主屏出现 MathWatch 图标即可打开使用。

> 若「可用 App」里始终不出现：重启 iPhone 与手表后再看；或改用方式 B / 方式 C。部分第三方侧载方式不会触发 iOS 的手表 App 分发流程，此时 IPA 结构是对的，但推送环节受限 —— 这是签名与安装通道的问题，不是包结构问题。

### 方式 B — 用 Xcode 直接运行（最可靠，推荐）

Xcode 会一次性处理 iOS App 与 Watch App 两份签名，并把 Watch App 自动装到配对的手表：

```bash
brew install xcodegen
xcodegen generate --spec project.yml
open MathWatch.xcodeproj
```

在 Xcode 里：两个 Target（`MathWatchPhone`、`MathWatchWatch`）都勾选 **Automatically manage signing**，选同一个 Team；若 `com.mathwatch.MathWatch` 被占用，把两个 Bundle ID 一起换成自己的（保持「Watch ID = iOS ID + 后缀」）。选中 `MathWatchPhone` scheme 与你的 iPhone，直接 Run。

### 方式 C — 直接装到 Apple Watch（对应备用 IPA）

`MathWatch-watchos.ipa` 是独立 watchOS App，不走 iPhone 分发。构建时已把这份副本的 `WKCompanionAppBundleIdentifier` 移除，因此它不要求 iPhone 上先装宿主 App：

- Xcode → Window → **Devices and Simulators** → 选中已配对的 Apple Watch →「Installed Apps」下的 `+` → 选择 IPA / `.app`；
- 或用 **Apple Configurator 2**（Mac）把 IPA 拖到手表。

前提同样是先用自己的证书签名。直接把 watchOS IPA 装到 **iPhone** 是无效路径，不要这么做。

## 选项 2：代码改了什么

- `project.yml`：从单 watchOS target 改为 `MathWatchPhone`（iOS）+ `MathWatchWatch`（watchOS）双 target，显式声明两个 scheme，避免自动 scheme 把两个平台混编。
- `iOSApp/`：新增 iOS 宿主 App（`MathWatchPhoneApp.swift`），提供安装指引界面与 AppIcon 资源；iOS 宿主安装后在手机主屏可见。
- `MathWatch/Info.plist`：新增 `WKCompanionAppBundleIdentifier`，把 watch App 声明为「依附 iOS 宿主」而非独立 App。
- `scripts/ci_build.sh` / `build_ipa.sh`：分别用 `iphoneos` 与 `watchos` SDK 编译，再手工组装 `Watch/` 目录（绕开 Xcode 16 的 Embed Watch Content 阶段冲突），并产出两个 IPA。
- `.github/workflows/build-ipa.yml`：macOS 15 构建机产出并发布两个 IPA 到 Release 与 Actions artifact。

引擎与 UI 源码（8 个 Swift 文件）保持不变。

## 签名要点

| Target | Bundle ID | 平台 |
| --- | --- | --- |
| `MathWatchPhone` | `com.mathwatch.MathWatch` | iOS 16+ |
| `MathWatchWatch` | `com.mathwatch.MathWatch.watch` | watchOS 9+ |

非独立 Watch App 需要在 Apple Developer 后台为这两个 ID 各建 App ID 与描述文件；用 Xcode 自动签名可省去手工环节。若手动 `codesign` 重签，注意 `Payload/MathWatch.app/Watch/MathWatchWatch.app` 也要一并签，且两者的 Team ID 必须一致。

## 功能

- 表达式：优先级、括号、隐式乘法（`2π`）、幂 `^`、取模、阶乘、`Ans`
- 开根：`√`、`sqrt`、`cbrt`、`root(n,x)` n 次根
- 29 个科学函数、DEG / RAD 角度换算
- 函数图像：240 点采样、网格坐标轴、缩放平移、预设函数、函数值表、定义域外自动断线
- 历史记录持久化
- 手表端 4 个分页：计算 / 图像 / 历史 / 说明

## 本地构建

在 macOS + Xcode 15+ 上：

```bash
brew install xcodegen
bash build_ipa.sh
```

产出 `MathWatch.ipa` 与 `MathWatch-watchos.ipa`。CI 侧在 `macos-15`（Xcode 16.4）上以 `workflow_dispatch` 手动触发，仓库已验证可复现。

## 已知限制

- 编译与打包已在 macOS CI 验证，但 Linux 沙箱无 watchOS / iOS 运行时，未在模拟器或真机验证 UI 交互与手表端实际安装流程。
- watchOS App 未附带专用 AppIcon，手表端显示系统占位图标；iOS 宿主已带 AppIcon。
- IPA 未签名，安装前必须自行签名；第三方侧载通道是否触发手表 App 分发取决于签名与工具，方式 B / C 最可靠。
- 不含 App Store 分发所需的图标全尺寸集、启动屏与隐私清单，仅用于自签安装。
