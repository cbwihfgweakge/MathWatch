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
| `MathWatch-signed.ipa` | 用你提供的 p12 + 描述文件**已签名**的版本：两个 `.app` 都带 `_CodeSignature` 与 `embedded.mobileprovision`，可直接装到 iPhone |

前两个是**未签名** IPA；`MathWatch-signed.ipa` 已用上述 Ad Hoc 证书签好。它仍受描述文件设备白名单约束（见下一节）。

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

## 手表报「无法验证完整性」的原因（必读）

Apple 官方技术说明 **TN2319** 把 watch App 安装时的 `Application Verification Failed / 无法验证完整性` 列为专门的故障类别，头号原因就是：**Apple Watch 的 UDID 没有加入描述文件的设备列表**。官方要求把 phone、watch、iPad 的 UDID 都添加到 Certificates, Identifiers & Profiles → Devices，再重新生成描述文件；配对的手表 UDID 可在 Xcode → Devices 窗口的 "Paired Watch Information" 一节看到。

本次提供的证书包解析结果：

| 字段 | 值 | 影响 |
| --- | --- | --- |
| 证书 | `iPhone Distribution: James Walker (BN9FBSM8L6)` | 有效至 2027-10-29 |
| 描述文件类型 | Ad Hoc 分发（`get-task-allow=false`） | 只能装在已注册设备上 |
| `ProvisionedDevices` | **1 台**（文件名即该 iPhone 的 UDID） | **手表 UDID 不在其中** → 手表安装被拒 |
| `application-identifier` | `BN9FBSM8L6.app.snowleopard6351.opal6411` | 精确 App ID，非通配符 |
| `Platform` | iOS / xrOS / visionOS | 未列 watchOS |

**结论**：这是签名材料的限制，不是 App 代码或包结构问题。iPhone 能打开（UDID 匹配），手表装不上（UDID 不匹配）。重签、换安装工具、改代码都绕不过描述文件的设备白名单；描述文件是 Apple 签发的 CMS，改设备列表会使其失效。

### 三条可执行解法

1. **补手表 UDID 后重新生成描述文件（推荐）**：在 Apple Developer 后台（Team `BN9FBSM8L6`）把 Apple Watch 的 UDID 加进 Devices，重新生成包含 iPhone + Watch 两台设备的 Ad Hoc 描述文件，再用 `scripts/sign_ipa.sh` 重签一次。手表 UDID 可在 Xcode → Window → Devices and Simulators → 选中配对 iPhone → "Paired Watch Information" 获取，或在 iPhone 的 Watch App → 通用 → 关于本机查看。
2. **改用 Xcode 自动签名**：在 Mac 上登录自己的 Apple ID，两个 Target 勾选自动签名后直接 Run 到 iPhone。Xcode 会自动注册配对设备并为 Watch App 生成描述文件，免费账号也可用（签名 7 天有效）。
3. **改用企业 In-House 描述文件**：`ProvisionsAllDevices=true` 的企业分发描述文件不校验设备白名单，任意设备都能装，需要企业开发者账号。

> 第二个常见坑也已在本仓库修掉：很多第三方签名工具只签外层 iOS App、**漏签 `Watch/` 目录里的嵌套 App**，同样会触发这个报错。`scripts/sign_ipa.sh` 先签 Watch App 再签 iOS App，两个 `.app` 都嵌入描述文件。

### 换成 Apple 账号签名能不能装到手表？

**能，但必须走 Xcode 自动签名，让 Xcode 把配对的手表 UDID 注册进描述文件。** 换账号本身不是关键，关键是描述文件的设备列表里有没有手表。

Apple 官方说明：依附型 watchOS App 调试时，需要把「已配对 Apple Watch 的 iPhone」连到 Mac，Xcode 自动签名会创建所需签名资产并注册设备；`iOS App Development` 类型的描述文件同时覆盖 iOS 与 watchOS App，生成时需要勾选设备（含手表 UDID）。

| 方式 | 能否装到手表 | 说明 |
| --- | --- | --- |
| 付费 Apple Developer Program + Xcode 自动签名 | **可以，最稳** | 官方标准路径，Xcode 自动注册 iPhone + Watch 并生成两份 development profile |
| 免费 Apple ID（Personal Team）+ Xcode 自动签名 | **通常可以** | 依附型 Watch App 走 iOS App Development profile；设备配额 3 台（iPhone + Watch 够用），但签名 / App ID / 设备都 **7 天过期**，到期需重新 Run |
| 只在侧载工具里换 Apple 账号，仍用这份 Ad Hoc 描述文件 | **不行** | 描述文件设备列表没变，手表 UDID 依旧缺失 |
| 免费账号 + 独立 watchOS App（备用包直装手表） | **受限** | watch-only profile 在免费 Personal Team 下常配置失败，建议用付费账号 |

操作：在 Mac 上打开 `MathWatch.xcodeproj`，两个 Target 都勾选 **Automatically manage signing**、选自己的 Team，连接已配对手表的 iPhone，选中 `MathWatchPhone` scheme 直接 Run。Xcode 会保留工程里的 `com.mathwatch.MathWatch`，一般无需手动改 Bundle ID；若手动改了，记得同步改 `MathWatch/Info.plist` 里的 `WKCompanionAppBundleIdentifier`（它是硬编码值）。

**限制**：这条路径需要 Mac + Xcode。如果只有 Windows / Linux，无法让 Xcode 注册设备，仍走解法 1（付费账号后台注册手表 UDID → 重新生成 Ad Hoc 描述文件 → 用 `scripts/sign_ipa.sh` 重签）。

## 选项 2：代码改了什么

- `project.yml`：从单 watchOS target 改为 `MathWatchPhone`（iOS）+ `MathWatchWatch`（watchOS）双 target，显式声明两个 scheme，避免自动 scheme 把两个平台混编。
- `iOSApp/`：新增 iOS 宿主 App（`MathWatchPhoneApp.swift`），提供安装指引界面与 AppIcon 资源；iOS 宿主安装后在手机主屏可见。
- `MathWatch/Info.plist`：新增 `WKCompanionAppBundleIdentifier`，把 watch App 声明为「依附 iOS 宿主」而非独立 App。
- `scripts/ci_build.sh` / `build_ipa.sh`：分别用 `iphoneos` 与 `watchos` SDK 编译，再手工组装 `Watch/` 目录（绕开 Xcode 16 的 Embed Watch Content 阶段冲突），并产出两个 IPA。
- `.github/workflows/build-ipa.yml`：macOS 15 构建机产出并发布两个 IPA 到 Release 与 Actions artifact。

引擎与 UI 源码（8 个 Swift 文件）保持不变。

## 签名要点与一键重签

| Target | Bundle ID | 平台 |
| --- | --- | --- |
| `MathWatchPhone` | `com.mathwatch.MathWatch` | iOS 16+ |
| `MathWatchWatch` | `com.mathwatch.MathWatch.watch` | watchOS 9+ |

非独立 Watch App 需要在 Apple Developer 后台为这两个 ID 各建 App ID 与描述文件；用 Xcode 自动签名可省去手工环节。若手动 `codesign` 重签，注意 `Payload/MathWatch.app/Watch/MathWatchWatch.app` 也要一并签，且两者的 Team ID 必须一致。

在 macOS 上用自己的 p12 + 描述文件重签（换成含手表 UDID 的描述文件后直接复用）：

```bash
bash scripts/sign_ipa.sh \
  MathWatch.ipa \
  证书.p12 \
  'p12密码' \
  描述文件.mobileprovision \
  MathWatch-signed.ipa
```

脚本做了这些事：解析描述文件里的 App ID / Team / 设备列表 → 导入证书到临时钥匙串 → 改写两个 `.app` 的 `CFBundleIdentifier` 并嵌入描述文件 → **先签 Watch App、再签 iOS App** → `codesign --verify --deep --strict` 校验 → 重新打包。描述文件为精确 App ID 时，两个 App 的 Bundle ID 会统一为该 App ID（Ad Hoc 精确 profile 只能匹配一个 ID）；通配符 App ID 时保留原 Bundle ID。

p12 兼容性：OpenSSL 3 导出的 PBES2/AES-256/SHA256 格式 macOS `security import` 无法识别（报 `MAC verification failed`），脚本会自动转成 3DES + SHA1 兼容格式后重试，不需要手工处理。

CI 侧的 `.github/workflows/sign-ipa.yml` 使用同样的脚本，证书经加密 Secret 传入 runner，不写入仓库。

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
