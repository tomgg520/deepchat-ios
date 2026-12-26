# DeepChat for iOS

一个只面向 DeepSeek API 的轻量 iOS 聊天客户端：输入自己的 DeepSeek API Key，即可与 DeepSeek 对话，随时切换 **4.1 Flash / 4 Pro**，自由开关 **联网搜索** 与 **深度思考**；支持修改消息、重新生成回复并在多个版本间自由切换，查看每轮 token 与预估人民币费用，以及跟随系统 / 浅色 / 深色三种界面外观。

- 当前版本：**1.4.7**（工程 build 13）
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
- **修改与版本切换**：用户消息下方有「修改」按钮；保存后原内容保留为版本，可用 `‹ 1/2 ›` 箭头在修改前 / 修改后之间自由切换
- **重新生成与版本切换**：AI 回复下方有「重新生成」按钮；每次生成都保留为独立版本，可在前后版本之间切换，并从选中的版本继续对话
- **多会话**：本地保存历史对话，支持新建、切换、删除、清空；在对话列表中长按某条对话会弹出改名窗口，输入框自动聚焦并唤出键盘，可修改它的标题
- **失败恢复**：网络/API 错误映射为中文提示；失败或中断的回复可直接「重新生成」重试
- **本轮用量与费用**：回复下方「本轮用量」展示该轮 token 明细，并按 DeepSeek 官方价目估算人民币费用
- **账户余额**：设置页查询 `/user/balance`，显示币种、总余额、赠送余额与充值余额
- **界面外观**：设置页可选跟随系统 / 浅色 / 深色，立即生效
- **长消息折叠与键盘收起**：超长用户消息折叠时，原生文本控件只接收前 11 行预览文本，完整正文不进入视图树；点击气泡内「展开全文」后才加载全文；点击键盘上方的聊天区域空白处即可收起键盘
- **长对话分页加载**：聊天页每次只渲染当前分支最近 24 条消息；滑到顶部时自动加载更早的一页，向上翻看时再继续渲染更早历史；打开或切换对话时收起到最近 24 条；首次定位完成前消息列表不接收点击，防止误触
- **完整上下文与缓存**：API 请求发送当前活动分支的全部历史消息，不在客户端按 60 条 / 24 万字符裁剪。上下文按追加方式发送，保持 DeepSeek 提示缓存的前缀稳定；聊天页的 24 条分页只影响本地渲染，不会影响发给模型的历史，也不会丢失对话开头的设定
- **原生长文本渲染**：消息正文与 Markdown 回复使用单个原生文本控件 + `NSAttributedString` 排版（不再为每个 Markdown 块创建一个 SwiftUI `Text`），并缓存排版结果，改善老设备长回复的滚动流畅度
- **长按选择部分文字**：已生成的消息由原生可选择文本控件承载，长按文字可拖动选区手柄、只拷贝其中一段，不再通过整块气泡的菜单复制整条消息；流式生成阶段仍使用较轻量的不可选文本控件，生成结束后切换为可选版本
- **生成时顺滑滚动**：回复流式输出时，只有用户停留在底部才自动跟随新文字；用户一开始拖动列表就暂停自动跟随，不会被强行拉回底部；消息列表只使用原生滚动，不添加自定义 SwiftUI 手势，滑动不会与自动跟随抢触摸；消息行使用 `Equatable`，只有正在变化的回复会重新绘制；滚动请求按轮合并，避免连续跳动
- **气泡宽度与打开定位**：短消息气泡按文字的实际宽度收缩，不再撑满整行；打开对话时先隐藏消息列表，直接滚动到最近消息后再显示，避免先闪出顶部内容
- **输入与发送**：输入框宽度固定，文字超过宽度后自动在框内换行，输入框不会被横向撑开；内容变高时输入框向上扩展，最高约 110pt 后内部滚动；键盘的回车键只会在输入框内换行，方便编辑多行消息；发送消息只能点击输入框右侧的蓝色发送按钮
- **本地存储**：会话（包括编辑和重新生成产生的所有历史版本）保存在 App 沙盒；API Key 优先保存在系统钥匙串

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
4. 输入消息，输入框会在固定宽度内自动换行，文字增多时向上扩展；点击右侧蓝色发送按钮发送；键盘上的回车键只会在输入框内换行，方便编辑多行消息。生成过程中发送按钮变为红色停止按钮。输入时点击键盘上方的聊天区域空白处可收起键盘。
5. 左上角按钮打开会话列表：轻点切换对话，长按某条对话会弹出窗口，可修改该对话的标题；修改后的标题会一直保留，不会被之后的消息自动标题覆盖。右上角齿轮打开设置（修改 Key、查看余额、清空会话）。
6. 助手回答结束后会显示：

   - 思考过程（可展开 / 收起）
   - Markdown 渲染的回答（单个原生文本视图排版；长按文字选择任意一段后拷贝）
   - 联网搜索来源（最多显示 8 条链接）
   - 模型、联网/思考状态与总 token 数；带有可用用量数据的回复下方会出现「本轮用量」按钮
   - 「重新生成」按钮；用户消息下方有「修改」按钮；同一位置存在多个版本时显示 `‹ n/m ›` 切换箭头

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

### 消息编辑、重新生成与版本

- **修改用户消息**：点用户气泡下方的「修改」，保存后会保留原消息为旧版本，把修改后的内容作为同一位置的新版本，并立即用修改后的内容重新请求回答。新分支只继承被修改消息之前的上下文，修改前产生的后续消息仍保留在旧分支里。
- **重新生成 AI 回复**：点回复下方的「重新生成」，App 会以当前问题之前的上下文重新向 DeepSeek 请求，原来的回复保留为旧版本。请求会使用当前选中的模型以及当前联网 / 深度思考开关。对较早的 AI 回复重新生成时，新分支会挂在该问题上，原来继续聊的后续消息仍完整保留在旧版本分支中；视图会切换，可用版本箭头随时切回。
- **切换版本**：同一位置有多个版本时（修改前 / 修改后的用户消息，或多次重新生成的 AI 回复），消息下方会出现 `‹ n/m ›` 箭头。点左右箭头即可在版本之间切换；切换只改变当前活动的对话分支，不会删除旧内容。
- **继续对话**：切到某个版本后再发送新消息或再次重新生成，会从该版本所在的分支继续，形成新的分支；其他旧分支仍然保留，可随时切换回来。切换版本本身不会发起 API 请求，也不会额外计费。
- **生成过程中**：为避免分支状态冲突，生成期间「修改」、「重新生成」和版本箭头会暂时禁用；可先点红色按钮停止，再切换版本或重新生成。失败 / 中止的回复可点「重新生成」重试，也可以直接继续输入新消息。生成期间仍可上下滑动查看历史消息或当前回复：上滑后自动跟随暂停，滑回底部附近后恢复，不会被强行拉回底部。
- 每个 AI 回复版本都会记录该次回复的 token 用量；用户消息不记录用量。切换 AI 回复版本后，回复下方显示的用量对应当前选中的那条回复。

### 长消息折叠与键盘收起

- 如果单条用户消息达到 **600 字符或 8 行**（按换行计），且实际渲染高度超过 **12 行**，气泡会自动折叠为前 11 行预览加省略号（最多 12 行）；点击气泡内的「展开全文」可查看完整内容，点击「收起」可重新折叠。
- 输入消息时，点击键盘上方的聊天区域、消息列表或顶部标题栏的空白处，会收起键盘。
- 折叠状态下气泡只接收截断后的预览文本（前 11 行 + 省略号），完整正文不会进入文本控件；展开时才把完整正文交给原生文本控件。展开 / 收起只改变本机显示，不会修改消息内容或对话版本，也不会额外发起 API 请求。

### 每轮用量与费用

每次 AI 回复完成后，如果 DeepSeek 返回了本轮 `usage`，回复下方会显示 **「本轮用量」**。点开可以查看：

- 总 tokens、输入 tokens、缓存命中输入、缓存未命中输入、输出 tokens
- 输出中的深度思考 tokens（已包含在输出 tokens 内，不重复计费）
- 本轮输入费用、输出费用、合计费用（人民币）
- 本轮适用的时段（高峰 / 空闲）和单项单价

当前内置单价（人民币 / 百万 tokens，2026-12-17 查询自 DeepSeek 官方人民币价格页）：

| 模型 | 时段 | 缓存命中输入 | 缓存未命中输入 | 输出 |
| --- | --- | ---: | ---: | ---: |
| 4.1 Flash | 高峰 | ¥0.04 | ¥2 | ¥8 |
| 4.1 Flash | 空闲 | ¥0.02 | ¥1 | ¥4 |
| 4 Pro | 高峰 | ¥0.30 | ¥9 | ¥27 |
| 4 Pro | 空闲 | ¥0.15 | ¥4.5 | ¥13.5 |

- 高峰时段按北京时间判断：工作日 9:00–12:00、14:00–18:00；其余时间及周末为空闲时段。当前实现按周一至周五判断工作日，未内置中国法定节假日 / 调休日历，节假日费用请以官方账单为准。
- 费用按该轮消息发起时间所在时段估算；`缓存未命中输入 = 输入 tokens − 缓存命中 tokens`（下限为 0）；思考 tokens 已包含在输出 tokens 中，不重复计费。
- 联网工具调用目前不单独收费（以官方政策为准）。
- **这是本地估算，不是 DeepSeek 官方账单**。如果中途停止、请求失败或接口未返回 `usage`，该轮不会出现「本轮用量」按钮；实际扣费、优惠与价格调整以 DeepSeek 平台账单为准。

### 界面外观

进入 **设置 → 外观**，可在 **跟随系统 / 浅色 / 深色** 三项之间切换。选择会立即应用到聊天页、设置页、消息编辑弹窗和用量详情弹窗，并自动保存，下次启动继续生效。

## 隐私与安全

- App 只向 **`https://api.deepseek.com`** 发送请求，没有自建中转服务器，也不会把 Key 发送到其他域名
- API Key 优先保存在系统 **Keychain**（`com.deepchat.ios` / `deepseek-api-key`）
- 某些 TrollStore 未签名安装可能没有 Keychain 权限（`errSecMissingEntitlement`）。这种错误发生时，App 会把 Key 退回到 App 私有沙盒文件 `Application Support/DeepChat/credential.json`，并在设置页用 **「已保存（应用私有存储）」** 标出
  - 只有 Keychain 权限缺失才会降级；其他 Keychain 错误不会静默降级
  - 该文件使用 iOS 文件保护等级 `completeFileProtectionUntilFirstUserAuthentication`，并标记为不进入 iCloud 备份
  - 如果设备已越狱 / TrollStore 环境可被其他高权限程序读取沙盒，这属于平台环境风险，请自行评估
- 会话历史保存在 App 沙盒 `Application Support/DeepChat/Conversations/`，不上传云端
- 请求只包含当前活动分支上的对话上下文；被编辑或重新生成产生的非活动旧版本只保存在本地，不会发送给 API
- App 不包含统计 SDK、广告 SDK 或崩溃上报
- 会话中会保存服务端返回的 `reasoning_content`、`server_tool_calls` 与引用来源，便于后续轮次复用联网上下文；这些数据只会随对话请求再次发送给 DeepSeek
- 修改和重新生成产生的所有历史版本都保存在同一份本地会话文件中；只有删除整个会话或「清空全部对话」才会移除它们，这些数据不会上传到除 DeepSeek 之外的服务器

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
│   │   ├── KeychainStore.swift
│   │   └── Pricing.swift             # 官方价目与人民币费用估算
│   ├── Views/
│   │   ├── RootView.swift
│   │   ├── OnboardingView.swift
│   │   ├── ChatView.swift
│   │   ├── ConversationListView.swift
│   │   ├── EditMessageView.swift     # 编辑用户消息
│   │   ├── UsageDetailView.swift     # 本轮 token 与费用明细
│   │   ├── SettingsView.swift
│   │   └── Components/
│   │       ├── Composer.swift
│   │       ├── MessageRow.swift
│   │       ├── MarkdownView.swift
│   │       ├── NativeAttributedText.swift # 原生 UILabel / 可选 UITextView / NSAttributedString 渲染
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
- **发送完整历史**：构造请求时不再按消息条数或字符数截取最近一段，而是发送当前活动分支的全部有效消息；DeepSeek V4 两个模型的上下文窗口为 1M tokens。客户端只过滤失败 / 流式占位回复，并合并相邻 user 消息，不会丢弃早期的正常对话。这样从第 0 个 token 开始的消息前缀在各轮之间保持不变，DeepSeek 的上下文缓存才能持续命中，模型也不会忘记开头的 prompt
- 请求历史只从当前活动分支提取；仍在流式生成的占位回复、带错误的失败回复会被过滤，不发送给 API
- 失败 / 中止回复被过滤后，如果继续发送新消息导致请求里出现两条相邻的 user 消息，请求构建阶段会把它们用空行合并为一条，以满足 DeepSeek 对 user / assistant 角色交替的要求；界面上两条消息仍各自保留
- 流式响应同时处理 `delta.content`、`delta.reasoning_content`、choice 级 `server_tool_event`、最终分片中的 `server_tool_calls` / `annotations` / `usage`
- 遇到 400 / 401 / 402 / 403 / 404 / 422 / 429 / 5xx、流中错误对象、网络错误都会转成中文提示
- `finish_reason = length` 会提示内容被截断；`content_filter` 会显示安全策略拦截提示；用户主动停止保存为 `cancelled`

### 消息版本与对话树

- `ChatMessage` 保持消息内容、思考、来源、用量等字段；会话数据改用 `MessageNode` 树，节点保存 `parentID`、`childIDs` 与 `activeChildID`；`Conversation` 额外保存根消息的版本列表 `rootVersionIDs` 和当前根版本 `activeRootVersionID`
- 界面显示的线性消息列表由 `Conversation.messages` 从当前根版本开始，沿 `activeChildID` 一直走到叶子得到；其他子节点作为历史版本保留，不参与当前显示与请求
- 修改用户消息：在同一个父节点下添加新的用户消息兄弟节点（如果修改的是第一条消息，则添加新的根版本），把父节点的 `activeChildID` 指向新版本，再为新用户消息创建新的助手回复子节点
- 重新生成：在同一个用户消息父节点下添加新的助手回复兄弟节点，并把它设为该父节点的 `activeChildID`
- 版本切换：只修改根版本 / 父节点的活动指针，整条活动路径随之切换到所选版本所在的分支，不重写或复制节点内容，也不发起网络请求
- 旧版（1.0.0）只含 `messages` 数组的会话 JSON 会自动迁移为一条父子链；`ConversationStore` 加载时会把仍标记为流式生成的节点恢复为中断状态，提示用「重新生成」继续

### 外观实现

- `AppSettings` 新增 `AppAppearance`（system / light / dark）并使用 UserDefaults 持久化
- `RootView` 通过 `.preferredColorScheme(...)` 应用所选外观；`ChatView` 的 `.sheet` 内容也显式传入同一个值，保证弹窗与主界面一致
- `Info.plist` 保持 `UIUserInterfaceStyle = Automatic`，实际外观由 App 内设置决定

### iOS 14 兼容

- 只用 iOS 14 已有的 SwiftUI / UIKit API（`NavigationView`、`LazyVStack`、`Menu`、`InsetGroupedListStyle`、`sheet(item:)`、`SegmentedPickerStyle`、`onChange` 单参数闭包等）
- 等宽数字使用 iOS 13+ 的 `Font.monospacedDigit()`，不使用 iOS 15 才提供的 `Text.monospacedDigit()`
- 未使用 `.foregroundStyle`、`.tint`、`.task`、`.searchable`、`.textSelection`、`.presentationDetents`、`@FocusState` 等 iOS 15+ 接口
- 长文本与 Markdown 用 UIKit `UILabel` / `UITextView` + `NSAttributedString`（`NSLayoutManager` / `NSTextStorage` 均为 iOS 7+ API）排版，不依赖 iOS 15 才有的 TextKit 2 或 SwiftUI 富文本接口
- 部分文字选择使用系统 `UITextView` 自带的选区手势与拷贝菜单（从一开始就支持 `isSelectable` 与 `isScrollEnabled = false`），不依赖 iOS 15+ 的 `.textSelection`
- `Info.plist` 面向 SwiftUI `@main` 生命周期，包含最小 `UIApplicationSceneManifest`，不设置 ATS 例外（只访问 HTTPS）

### 性能考虑（老设备）

- SwiftUI `LazyVStack` 按需渲染消息；聊天页进一步按最近 24 条消息分页，只把当前窗口放进视图树，屏幕外较远的消息不参与渲染。向上滚到顶部会自动加载更早一页并保持当前阅读位置；打开或切换对话时收起到最近一页；生成过程中不会重置分页窗口，避免内容跳动
- `Conversation.messages` 通过节点字典一次遍历当前活动分支（O(n)），避免在长对话、流式刷新时反复扫描整棵消息树
- 消息正文不再由多个 SwiftUI `Text` 拼装：一条完成的 Markdown 回复会先转成**一个** `NSAttributedString`，交给一个不可编辑、不可滚动的原生可选择 `UITextView` 用 TextKit 排版与绘制；不再为每个段落 / 列表 / 代码块创建子视图，也不再嵌套横向 `ScrollView`。流式阶段仍用单个 `UILabel` 显示纯文本，结束后切换为完整 Markdown 的可选文本视图；旧的整块 `.contextMenu` 整条复制已移除。每个可选择 `UITextView` 自身的平移手势和文本拖拽也已关闭，只保留长按选字、拖动选区手柄和拷贝菜单，避免与外层聊天列表的滑动抢触摸
- Markdown 渲染结果按「消息 id + 浅色/深色」用 `NSCache` 缓存（每种配色最多 80 条、约 6 MB），滚动和界面刷新不会重复解析、重建同一条消息的富文本
- 思考过程在流式阶段只显示最后 2000 个字符，完成后完整内容可展开；思考区也使用原生文本控件
- 超长用户消息的折叠是“真正的截断”：首次测量最多只排前 13 行，预计算「前 11 行 + …」，折叠时只把这个预览字符串交给原生文本控件，完整正文不会进入文本控件；展开时才显示全文。测量结果和预览富文本均按消息 id 缓存
- 用户消息气泡按内容自然宽度布局，短消息不会把原生文本控件拉伸到整行宽；打开 / 切换对话时在完成底部定位前先隐藏消息列表，避免首帧显示顶部内容后再跳动
- **输入框自动换行**：输入框的 `UITextView` 设置 `textContainer.widthTracksTextView = true` 并降低横向抗压优先级，外层用 `frame(maxWidth: .infinity)` / `layoutPriority(1)` 固定可用宽度，文字超过宽度即按当前宽度折行，不再把输入框或整行撑宽；高度在 23–110pt 之间随内容自适应，超过 110pt 后改为内部滚动
- **生成时的滚动跟手性**：在消息列表底部放置距离探针，以 PreferenceKey 上报距底部距离；自动跟随的暂停由 `ScrollPanObserver` 监听原生 `UIScrollView` 自己的 `panGestureRecognizer` 开始 / 结束状态完成。它不是新增手势识别器，而是给原生手势加一个观察 target，因此不改变手势识别顺序，也不拦截触摸；用户一开始拖动就暂停跟随，滑回底部 48pt 内且距离在减少时恢复。消息列表上绝不挂 SwiftUI `DragGesture`（在 iOS 14 上它会与原生平移手势争抢触摸，导致列表偶发滑不动）。流式刷新时滚动请求通过引用类型对象合并、每次 runloop 最多滚动一次；生成分片只更新底部当前消息，不再重置分页窗口或强制回滚，因此用户上滑后可以稳定阅读历史。消息行 `MessageRow` 实现 `Equatable`，除当前流式回复外，父视图刷新时其余行会跳过重算
- UI 更新按 60ms 节流；重试 / 切换会话时不会滚动动画
- 编辑和重新生成只向消息树追加节点并切换活动指针，不复制或重建整段历史；费用在打开「本轮用量」时按需计算
- 编辑弹窗使用原生 `TextEditor`；旧的线性会话无需用户操作即可在加载时迁移

## 常见问题

**保存 Key 后显示「已保存（应用私有存储）」？**  
说明当前 TrollStore/未签名安装没有 Keychain 权限，App 自动使用了降级存储，功能不受影响。如果系统后续允许 Keychain，下一次保存会自动尝试回到 Keychain。

**401 / 402 / 429 是什么？**  
401 = API Key 无效或过期；402 = 余额不足；429 = 请求太频繁。具体信息以 DeepSeek 返回的错误正文为准，App 会展示服务端消息。

**为什么 4 Pro + 联网可能失败？**  
DeepSeek 官方联网工具指南推荐使用 4.1 Flash。服务端拒绝时会给出错误，切换到 Flash 即可。

**回答被截断 / 出现安全提示？**  
`finish_reason=length` 表示达到输出上限，可让模型继续生成；`content_filter` 表示内容被安全策略拦截，App 会给出相应提示。

**修改消息 / 重新生成后，原来的内容去哪了？**  
旧内容不会被删除：原用户消息或原 AI 回复会保留为同一位置的旧版本，消息下方出现 `‹ n/m ›` 箭头后即可切换。修改较早的用户消息时，新分支不包含原消息之后的内容；切回该消息的旧版本，原来的后续对话会重新出现。切换到某个版本后再发送或重新生成，会从选中的分支继续，旧分支仍然保留。

**每次修改 / 重新生成都会重新消耗 token 吗？**  
只有实际发出 API 请求才会消耗 token。修改消息并保存、点击「重新生成」都会发起新请求，对应的回复分别记录自己的用量；仅在本地切换版本不会发起请求，也不会产生费用。

**长对话里为什么只显示最近的消息？怎么查看更早内容？**  
为了在旧设备上保持流畅，聊天页初次只渲染当前分支最近 24 条消息。向上滑动到顶部会自动加载并渲染更早的一页，可以继续向上翻看更早历史；打开或切换对话时，窗口会重新收起到最近 24 条，较早的消息仍然保存在本地，不会丢失。**这只是渲染分页，不会裁剪发送给 API 的历史**：AI 仍然能看到当前分支的完整对话（1.4.5 起）。

**聊到几十轮后，缓存命中突然变成 0、费用暴涨、还忘了开头的 prompt？**  
1.4.4 及更早版本的请求构造器在客户端只保留最近 60 条 / 24 万字符，长对话会把更早的消息整体删掉：一方面模型看不到开头内容，另一方面每轮消息前缀都变了，DeepSeek 的提示缓存无法命中，输入 token 几乎全部按未命中价格计费。1.4.5 已移除这段裁剪，改为发送当前活动分支的全部有效历史；只需升级后重新发送一轮，完整前缀就会重新建立缓存，之后继续增长时会沿用同一前缀。

**上下文能无限增长吗？**  
不能。DeepSeek V4 两个模型的上下文窗口都是 1M tokens（具体以官方文档为准），客户端不会再偷偷截断历史；如果真的超过服务端上下文上限，API 会返回错误并显示在回复里，此时需要新建对话或手动精简较早内容。

**生成回复时上滑查看历史，会被自动拉回底部吗？**  
不会。只有当消息列表停留在底部附近（48pt 以内）时才会自动跟随新文字；用户一开始拖动列表就暂停跟随，从上方滑回底部附近后恢复。生成期间修改 / 重新生成按钮仍会禁用，停止生成后可继续操作版本。

**为什么以前滑动会突然卡住，但拖右侧滚动条却正常？**  
旧版为了判断用户是否正在上滑，在消息列表的 `ScrollView` 上额外挂了一个 SwiftUI `DragGesture`；在 iOS 14 上它会和 `ScrollView` 自带的原生平移手势争抢触摸，表现为列表突然怎么滑都不动，而右侧滚动条走的是系统自己的滚动路径所以仍然正常。1.4.4 已移除这个 `DragGesture`，改为给原生 `UIScrollView` 的平移手势添加一个只读监听 target，在用户开始拖动时暂停自动跟随；它不是新增手势识别器，不会抢触摸。同时关闭了每条消息的可选择 `UITextView` 自带的平移 / 文本拖拽手势，只保留长按选择、拖动选区手柄和拷贝菜单。消息列表的原生滑动手势不再被任何自定义手势拦截。

**输入框为什么不会横向变宽？**  
输入框宽度由聊天区域固定，文字超过宽度会自动折行，气泡和输入框都不会被撑宽；高度随内容增长，达到约 110pt 后可在输入框内部滚动。

**怎么只复制回答中的一段文字？**  
长按气泡里的文字进入系统选择模式，拖动两端的手柄选中需要的部分，再点菜单里的「拷贝」。现在不再使用整块气泡菜单复制全文；需要整条时可点系统选择菜单里的「全选」。正在流式生成的回复暂不支持选择，生成结束后即可长按选择。

**为什么「本轮用量」和 DeepSeek 平台账单不完全一致？**  
App 根据服务端返回的 `usage` 和内置价目计算，是本地估算而非官方账单；实际扣费还会受官方价格调整、优惠、计费时间点、联网工具政策等影响。高峰 / 空闲时段按消息发起时的北京时间判断，未内置法定节假日日历。最终以 DeepSeek 平台账单为准。

**怎么切换白天 / 黑暗模式？**  
进入 **设置 → 外观**，选择「跟随系统」「浅色」或「深色」。切换立即生效，并会记住选择。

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

- Xcode 工程生成器和 pbxproj OpenStep 解析校验通过（23 个 Swift 文件、25 个文件引用；MARKETING_VERSION 1.4.7、CURRENT_PROJECT_VERSION 13、iOS 14.0）
- Info.plist、两个 `Contents.json` 解析通过
- 9 个 App 图标尺寸、RGB 不透明、文件齐全
- 所有 23 个 Swift 文件通过 tree-sitter 语法解析（不能替代 Xcode 类型检查）
- 另做了一轮 iOS 14 API 审查：等宽数字改用 `Font.monospacedDigit()`（iOS 13+），未使用 `Text.monospacedDigit()` 等 iOS 15+ 接口；原生文本渲染使用 TextKit 1（`NSTextStorage` / `NSLayoutManager` / `NSTextContainer`，均为 iOS 7+ API），没有使用 TextKit 2 或 SwiftUI 的 iOS 15+ 富文本接口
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
- 费用为本地估算，仅基于接口返回的 `usage` 与内置价目；不处理优惠、赠送额度、官方调价或中国法定节假日 / 调休
- 编辑与重新生成产生的版本只保存在本机，不提供跨设备同步、版本导出或单独删除某个中间版本的功能；要清除这些历史需删除整个会话或清空全部对话

## License

仅供个人学习与使用。DeepSeek、DeepSeek API 及相关标识归其权利人所有。
