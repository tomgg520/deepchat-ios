# DeepChat for iOS

一个只面向 DeepSeek API 的轻量 iOS 聊天客户端：输入自己的 DeepSeek API Key，即可与 DeepSeek 对话，随时切换 **4.1 Flash / 4 Pro**，自由开关 **联网搜索** 与 **深度思考**。

- 最低系统：**iOS 14.0**（arm64，iPhone）
- 无第三方依赖、无统计、无广告、无自带服务端
- 原生 SwiftUI / UIKit，面向老设备做了流式渲染与内存优化
- 可生成**未签名 IPA**，直接交给 TrollStore 安装（无需签名）

> 本项目是非官方客户端，与 DeepSeek 官方无关。

![DeepChat 图标](DeepChat/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024x1024@1x.png)

## 功能

- **仅需 API Key**：首次启动输入 DeepSeek API Key，不要求登录、注册或配置服务器地址
- **模型切换**：顶部菜单在 `4.1 Flash`（`deepseek-flash`）与 `4 Pro`（`deepseek-v4-pro`）之间切换
- **联网搜索**：通过 DeepSeek 服务端工具 `deepseek_web_search` / `deepseek_read_url` 实现，App 内可以看到搜索、读网页、页内查找的进度以及引用来源
- **深度思考**：开启后显示完整思考过程（流式时只渲染最新 2000 字，完成后可折叠展开）；与联网同时开启时，由服务端执行深度思考搜索
- **流式输出**：逐字显示回答，可随时停止；60ms 节流刷新 UI，降低老设备压力
- **多会话**：本地保存历史对话，支持新建、切换、删除、清空
- **失败恢复**：网络/API 错误映射为中文提示；最后一条失败回复可一键重试
- **状态与用量**：每轮显示模型、联网/思考标记、输入/输出 token、缓存命中 token、思考 token
- **账户余额**：设置页查询 `/user/balance`，显示币种、总余额、赠送余额与充值余额
- **深色模式**：跟随系统外观
- **本地存储**：会话保存在 App 沙盒；API Key 优先保存在系统钥匙串

## 获取 IPA

### 方法一：GitHub Actions（推荐，无需 Mac）

1. 在 GitHub 新建一个仓库。
2. 把本目录 **`DeepChat-iOS` 里的内容**（不是外层目录）上传到仓库根目录，确保 `.github/workflows/build-ipa.yml` 位于仓库根目录。
3. 打开仓库的 **Actions → Build unsigned IPA → Run workflow**，选择分支后运行。
4. 等待构建完成后，在该次运行页面底部下载 artifact：**`DeepChat-ipa`**。
5. 解压下载的 zip，得到 `DeepChat.ipa`。
6. 把 IPA 传到 iPhone（AirDrop、文件 App、网盘均可），使用 **TrollStore → 用 TrollStore 打开 / 安装**。

> 该构建完全跳过代码签名（`CODE_SIGNING_ALLOWED=NO`），产物就是给 TrollStore 或自签工具用的未签名 IPA。

### 方法二：在 Mac 上本地构建

前置条件：

- macOS，装有完整的 **Xcode 16.4（Xcode 16.x）**（不能用只有 Command Line Tools 的环境）
- 已安装 Node.js（用于重新生成 Xcode 工程）

在项目根目录运行：

```bash
bash scripts/build-ipa.sh
```

也可以运行 `bash scripts/build-ipa.command`（如果确实要双击运行，先执行 `chmod +x scripts/build-ipa.command` 赋予可执行权限）。成功后项目根目录会出现 `DeepChat.ipa`。

构建脚本会自动在 `/Applications` 中优先寻找 `Xcode_16*.app`，找不到时回退到 Xcode 26.x 并打印警告，也可以手动指定：

```bash
sudo xcode-select -s /Applications/Xcode_16.4.app/Contents/Developer
bash scripts/build-ipa.sh
```

### 为什么优先使用 Xcode 16.x？

项目的 `IPHONEOS_DEPLOYMENT_TARGET` 固定为 `14.0`，这样安装到 iOS 14 设备上时系统允许启动。

Xcode 16.x 仍能构建 iOS 14.0 目标：Apple DTS 在[开发者论坛](https://developer.apple.com/forums/thread/782160)中确认，Xcode 16 系列允许在工程里手动设置更低的部署目标，只是新版本不再支持在旧系统上真机调试。相比之下，Xcode 26 的官方支持列表只列出 iOS 15+ 部署目标；社区反馈它仍可把目标设为 14.0 并完成构建，但属于官方不支持组合，可能产生警告或在新版本中失效。由于当前环境没有 Xcode，本项目的 iOS 14.0 目标**尚未在 Xcode 中实测**，首次构建请以 Actions 日志为准。因此：

- CI 固定在 `macos-15`，优先自动选择 `/Applications/Xcode_16*.app`（当前镜像自带 Xcode 16.4，默认值也是它）
- 仅当镜像缺少 Xcode 16.x 时才回退到 `Xcode_26*.app`，并输出警告
- 构建脚本同样优先 Xcode 16.x；若最终使用的 Xcode 主版本 ≥ 27 会直接报错提示

> 注意：在 Windows / Linux 上无法本地编译 iOS IPA；本项目未在当前工作区实际调用 Xcode 编译过，首次构建请在 Actions 日志中确认结果。如果 Xcode 16.x 明确报部署目标错误，可改用兼容的 Xcode 15.4/16.4 环境并将目标保持 14.0，不要把部署目标提高到 15.0。

## 使用说明

1. 首次启动，在引导页粘贴 DeepSeek API Key。Key 可以在 <https://platform.deepseek.com/api_keys> 创建。
2. 进入聊天页后，在顶部标题处点击当前模型名称切换 `4.1 Flash` / `4 Pro`。
3. 顶部的 **联网** 和 **深度思考** 两个胶囊按钮可独立开关，设置会自动保存为默认值。
4. 输入消息，点击右侧蓝色发送按钮；生成过程中按钮变为红色停止按钮。
5. 左上角按钮打开会话列表；右上角齿轮打开设置（修改 Key、查看余额、清空会话）。
6. 助手回答结束后会显示：

   - 思考过程（可展开 / 收起）
   - Markdown 渲染的回答与代码块（代码块支持一键复制）
   - 联网搜索来源（最多显示 8 条链接）
   - 模型、联网/思考状态、token 用量详情

### 模型与联网

| 选项 | API model | 说明 |
| --- | --- | --- |
| 4.1 Flash | `deepseek-flash` | 官方推荐用于联网工具；响应更快 |
| 4 Pro | `deepseek-v4-pro` | 更强的推理能力；官方联网工具指南只推荐 Flash |

两者的上下文窗口、思考模式等能力以 DeepSeek 官方文档为准。选择 4 Pro 并开启联网时，App 会显示提示：**4 Pro 可能不支持联网工具，建议使用 4.1 Flash**。如果服务端拒绝，错误会显示在回复中，切回 Flash 即可。

### 思考与联网的关系

- 深度思考关闭 + 联网关闭：直接回答
- 深度思考关闭 + 联网开启：普通联网搜索
- 深度思考开启 + 联网开启：服务端深度思考搜索（搜索、打开页面、页内查找）
- 深度思考开启 + 联网关闭：只进行模型思考

具体行为以 DeepSeek 服务端当前实现为准。

## 隐私与安全

- App 只向 **`https://api.deepseek.com`** 发送请求，没有自建中转服务器，也不会把 Key 发送到其他域名
- API Key 优先保存在系统 **Keychain**（`com.deepchat.ios` / `deepseek-api-key`）
- 某些 TrollStore 未签名安装可能没有 Keychain 权限（`errSecMissingEntitlement`）。这种错误发生时，App 会把 Key 退回到 App 私有沙盒文件 `Application Support/DeepChat/credential.json`，并在设置页用 **「已保存（应用私有存储）」** 标出
  - 只有 Keychain 权限缺失才会降级；其他 Keychain 错误不会静默降级
  - 该文件使用 iOS 文件保护等级 `completeFileProtectionUntilFirstUserAuthentication`，并标记为不进入 iCloud 备份
  - 如果设备已越狱 / TrollStore 环境可被其他高权限程序读取沙盒，这属于平台环境风险，请自行评估
- 会话历史保存在 App 沙盒 `Application Support/DeepChat/Conversations/`，不上传云端
- 请求只包含当前对话上下文；App 不包含统计 SDK、广告 SDK 或崩溃上报
- 会话中会保存服务端返回的 `reasoning_content`、`server_tool_calls` 与引用来源，便于后续轮次复用联网上下文；这些数据只会随对话请求再次发送给 DeepSeek

## 目录结构

```text
DeepChat-iOS/
├── .github/workflows/build-ipa.yml   # GitHub Actions 未签名 IPA 构建
├── DeepChat.xcodeproj/               # 由 tools/gen-xcodeproj.mjs 生成
├── DeepChat/
│   ├── App/DeepChatApp.swift
│   ├── Models/Models.swift
│   ├── Services/
│   │   ├── DeepSeekClient.swift      # Chat Completions 流式请求、余额请求
│   │   └── ConversationStore.swift
│   ├── Stores/
│   │   ├── APIKeyStore.swift
│   │   ├── AppSettings.swift
│   │   └── ChatController.swift
│   ├── Support/
│   │   ├── Theme.swift
│   │   ├── Formatters.swift
│   │   └── KeychainStore.swift
│   ├── Views/
│   │   ├── RootView.swift
│   │   ├── OnboardingView.swift
│   │   ├── ChatView.swift
│   │   ├── ConversationListView.swift
│   │   ├── SettingsView.swift
│   │   └── Components/
│   │       ├── Composer.swift
│   │       ├── MessageRow.swift
│   │       ├── MarkdownView.swift
│   │       └── SmallViews.swift
│   └── Resources/
│       ├── Info.plist
│       └── Assets.xcassets/
├── scripts/
│   ├── build-ipa.sh
│   └── build-ipa.command
├── tools/
│   ├── gen-xcodeproj.mjs             # 生成 .xcodeproj 并校验 pbxproj
│   └── make_icon.py                  # 生成全部 App 图标尺寸
└── README.md
```

## 实现说明

### 请求格式

`DeepSeekClient` 通过 `POST https://api.deepseek.com/chat/completions` 发送：

```json
{
  "model": "deepseek-flash",
  "messages": [],
  "stream": true,
  "stream_options": { "include_usage": true },
  "thinking": { "type": "enabled" },
  "tools": [
    { "type": "deepseek_web_search" },
    { "type": "deepseek_read_url" }
  ]
}
```

- `tools` 只在联网开关打开时发送；联网由服务端执行，客户端不执行工具，也不需要二次请求
- 不发送 `max_tokens` / `temperature`，使用 DeepSeek 服务端默认值
- 多轮历史中保留 assistant 的 `content`、`reasoning_content` 和原始 `server_tool_calls`，保证联网上下文可续用
- 流式响应同时处理 `delta.content`、`delta.reasoning_content`、choice 级 `server_tool_event`、最终分片中的 `server_tool_calls` / `annotations` / `usage`
- 遇到 400 / 401 / 402 / 403 / 404 / 422 / 429 / 5xx、流中错误对象、网络错误都会转成中文提示
- `finish_reason = length` 会提示内容被截断；`content_filter` 会显示安全策略拦截提示；用户主动停止保存为 `cancelled`

### iOS 14 兼容

- 只用 iOS 14 已有的 SwiftUI / UIKit API（`NavigationView`、`LazyVStack`、`Menu`、`InsetGroupedListStyle`、`onChange` 单参数闭包等）
- 未使用 `.foregroundStyle`、`.tint`、`.task`、`.searchable`、`.textSelection`、`.presentationDetents`、`@FocusState` 等 iOS 15+ 接口
- `Info.plist` 面向 SwiftUI `@main` 生命周期，包含最小 `UIApplicationSceneManifest`，不设置 ATS 例外（只访问 HTTPS）

### 性能考虑（老设备）

- SwiftUI `LazyVStack` 按需渲染消息
- 流式阶段以纯文本显示，结束后才启用完整的 Markdown 解析和代码块 / 链接视图
- 思考过程在流式阶段只显示最后 2000 个字符，完成后完整内容可展开
- UI 更新按 60ms 节流；重试 / 切换会话时不会滚动动画

## 常见问题

**保存 Key 后显示「已保存（应用私有存储）」？**  
说明当前 TrollStore/未签名安装没有 Keychain 权限，App 自动使用了降级存储，功能不受影响。如果系统后续允许 Keychain，下一次保存会自动尝试回到 Keychain。

**401 / 402 / 429 是什么？**  
401 = API Key 无效或过期；402 = 余额不足；429 = 请求太频繁。具体信息以 DeepSeek 返回的错误正文为准，App 会展示服务端消息。

**为什么 4 Pro + 联网可能失败？**  
DeepSeek 官方联网工具指南推荐使用 4.1 Flash。服务端拒绝时会给出错误，切换到 Flash 即可。

**回答被截断 / 出现安全提示？**  
`finish_reason=length` 表示达到输出上限，可让模型继续生成；`content_filter` 表示内容被安全策略拦截，App 会给出相应提示。

**构建失败提示没有 Xcode 16.x / 部署目标不支持？**  
确认运行在 `macos-15`（或带 Xcode 16.4 的 Mac），并保留 `IPHONEOS_DEPLOYMENT_TARGET=14.0`。CI 会优先选择 Xcode 16.x；如果日志显示已回退到 Xcode 26.x 且它对 iOS 14.0 报错，请改用带 Xcode 16.4 的 macOS 15 环境本地构建。不要把部署目标提高到 15.0，否则 iOS 14 设备无法安装。

**有没有 ipa 直接下载？**  
当前工作区环境没有 Xcode，无法在这里编译 IPA；仓库提供 Actions 一键构建。运行一次 workflow 后即可从 artifact 下载 `DeepChat.ipa`。

## 开发与静态校验

重新生成 Xcode 工程（修改 / 新增 Swift 文件后）：

```bash
node tools/gen-xcodeproj.mjs
```

脚本会扫描 `DeepChat/` 下的所有 Swift 文件和唯一的 `Assets.xcassets`，生成 `DeepChat.xcodeproj`，并在写入后校验 pbxproj 引用是否完整、是否只有一个资源。

本地环境没有 Swift 编译器，因此只做了静态校验：

- Xcode 工程生成器和 pbxproj OpenStep 解析校验通过
- Info.plist、两个 `Contents.json` 解析通过
- 9 个 App 图标尺寸、RGB 不透明、文件齐全
- 所有 Swift 文件通过 tree-sitter 语法解析（不能替代 Xcode 类型检查）
- GitHub Actions 的 YAML 为人工检查（本机无 YAML 解析器）

**未在真机或模拟器运行过，也未实际编译出 IPA。** 首次在 Xcode / Actions 中构建时，请留意编译日志。

## 限制

- 仅支持文本聊天，暂不支持上传图片 / 文件（即使 4.1 Flash 支持视觉能力）
- 不提供自定义 Base URL、自定义 System Prompt、温度等采样参数
- 不提供 iCloud 会话同步
- 仅 iPhone 竖屏
- Markdown 为轻量自研解析器，不覆盖完整 CommonMark / GFM 语法
- 只有未签名 IPA 方案，不包含 App Store 签名配置
- 4 Pro 的联网工具支持情况取决于 DeepSeek 服务端，界面会在选择 Pro + 联网时提醒

## License

仅供个人学习与使用。DeepSeek、DeepSeek API 及相关标识归其权利人所有。
