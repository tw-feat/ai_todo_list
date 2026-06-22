# AI Todo RPG

一个面向 iPhone 的 AI 待办应用原型。用户可以输入零散想法，应用将其整理成结构化的今日行动；完成任务后获得经验和积分，并推动角色多维成长与奖励兑换。

## 当前已经实现

- 日常任务：底部行动条合并快速新增和 AI 整理，自绘斜切 ticket 任务列表支持编辑、智能重排、勾选、撤销、删除和顺延到明天；
- 任务编辑：P5R 方向 ticket 编辑页，支持标题、备注、优先级、难度、时长、五维点数、日期时间和大事件/子任务关联；
- 文字输入与 AI 整理：将自然语言拆成任务草稿；输入页使用 `TEXT ONLY` 委托板，App 只处理输入框里的文本，不内置录音或语音识别；如果用户使用系统输入法语音转文字，App 也只读取转写后的普通文本；
- 计划确认：确认页使用编号 ticket 卡、任务统计和底部确认 Dock，确认前可以直接删除不需要的 AI 任务；
- 自动标注：五维点数、优先级、难度、预估时长和建议执行时间；
- 用户画像：设置首页只展示入口，二级页内用 EXPLICIT/LEARNED 票据卡分别编辑显式 Prompt 和隐式习惯 Prompt；
- 习惯学习：本地记录常用规划时间、不同维度任务的完成时间，用于后续排程；
- 游戏化：经验、等级、LEVEL UP 结算反馈、积分、连续天数、Combo、当前进展、五维成长、维度专属 Rank 称号、季度评级；
- 大事件：自绘 `MISSION BOARD` 页头、MISSION 档案卡、NEW/EDIT MISSION 票据编辑页、SUB TASK 票据编辑页、自绘 `IMPORT` 导入页、手动新增、展示目标进度、下一步行动、子任务拆解、多选子任务加入日常、选择导入日期、直接完成/取消子任务；日常任务完成关联子任务后会同步推进大事件，收尾时在任务/升级结算后触发 MISSION CLEAR 反馈并写入 MISSION LOG；支持活跃删除和历史删除；
- 奖励池：自绘奖池面板、面板内 `REDEEM LOG / POINT LOG` 斜切入口、NEW/EDIT REWARD 票据编辑页、自定义奖励、稀有度、库存、冷却、每周限定、积分校验、编辑删除、REDEEMED 兑换结算反馈、兑换记录和积分增加历史；
- 画风选择：设置页支持在 P5R 灵感红黑风格与 P3R 灵感蓝白风格之间切换；
- 多 AI 配置：设置首页只展示入口，二级页用 READY/FAILED/UNKNOWN 状态票据卡展示多个 Base URL、模型、AK/SK 和 Header 配置；
- 连接测试：设置页可直接验证当前 AI 配置是否可用；
- 凭证安全：AK/SK 存入 iOS Keychain，不进入任务快照和源码；
- 本地持久化：版本化 JSON 快照，原子写入 Application Support；
- 业务测试：任务生成、排程、习惯学习、得分、幂等完成/撤销、奖励限制和存储往返。

当前 AI 默认使用本地 `HeuristicPlanGenerator`，不上传数据、不依赖 API Key。用户也可以在“设置”页开启自定义 AI 服务：填写 OpenAI-compatible 的 Base URL、模型、AK，并按需填写 SK。在线 AI 请求失败或配置不完整时，App 会回落到本地生成器，保证 Todo 核心流程不断。

## 工程入口

- iPhone App：[AIToDoRPG.xcodeproj](./AIToDoRPG.xcodeproj)
- 可测试业务核心：[Sources/TodoRPGCore](./Sources/TodoRPGCore)
- 单元测试：[Tests/TodoRPGCoreTests](./Tests/TodoRPGCoreTests)
- 产品说明：[project.md](./project.md)
- 功能细化规格：[feature-spec.md](./feature-spec.md)
- 开发原则：[development-principles.md](./development-principles.md)
- UI 方向稿：[ui-concepts.md](./ui-concepts.md)

## 环境要求

- macOS；
- 完整 Xcode 16 或更高版本；
- iOS 17 或更高版本的模拟器或设备；
- 不需要麦克风或语音识别权限；App 只接收用户最终输入到文本框里的内容，系统输入法语音转文字不属于 App 权限范围。

当前开发机已经安装 Xcode 26.5 和 iOS 26.5 Simulator。项目已完成核心单元测试、完整 iOS 模拟器编译，并在 iPhone 17 Pro 模拟器中成功安装和启动。

## 运行方式

1. 安装并打开完整 Xcode。
2. 打开 `AIToDoRPG.xcodeproj`。
3. 选择一个 iPhone iOS 17+ 模拟器。
4. 运行 `AIToDoRPG` Scheme。

真机运行前需要将 Bundle Identifier 从 `com.example.AIToDoRPG` 改成自己的标识，并选择开发团队。

## 自定义 AK/SK 与多 AI 配置

在 App 的“设置”Tab 中可以维护多个 AI 配置。设置首页只显示“AI 配置”入口；进入二级页后使用自绘 `AI SERVICES` 页头、`ADD` 斜切按钮和 `CLOSE` 票据按钮，显示 P5R/P3R 风格的服务票据列表，点击某个配置后进入 `AI SERVICE EDIT` 全屏编辑页，可以配置：

- 是否启用自定义 AI；
- 供应商预设；
- 服务名；
- Base URL，例如 `https://api.example.com/v1`；
- 模型名；
- Access Key / AK；
- Secret Key / SK，可选；
- AK 是否按 `Authorization: Bearer <AK>` 发送；
- 自定义 AK Header / SK Header。
- 是否启用该配置；
- 测试连接状态。

安全策略：

- 每个配置的 AK/SK 独立写入 iOS Keychain；
- Base URL、模型名、Header 名等非敏感配置写入 UserDefaults；
- 任务 JSON 快照不会包含 AK/SK；
- 生成时会按“可用、未知、失败”的顺序尝试启用的配置，哪个成功请求就使用哪个；
- 所有配置都不可用时，会继续使用本地规则生成器。

当前内置预设：

| 供应商 | 默认 Base URL | 默认模型 |
|---|---|---|
| OpenAI | `https://api.openai.com/v1` | `gpt-5.4-mini` |
| DeepSeek | `https://api.deepseek.com` | `deepseek-v4-flash` |
| 通义千问 | `https://dashscope.aliyuncs.com/compatible-mode/v1` | `qwen-plus` |
| 智谱 GLM | `https://open.bigmodel.cn/api/paas/v4` | `glm-5.2` |

预设只是快速填充，用户仍然可以手动修改 Base URL、模型和 Header。DeepSeek 的旧模型名 `deepseek-chat` / `deepseek-reasoner` 官方标注将在 2026-07-24 弃用，因此默认使用新模型名。

## 用户画像 Prompt 与智能排程

App 支持两种方式了解用户生活节奏：

1. 显式画像：用户主动输入作息、偏好、限制和常见任务，作为长期 Prompt 维护。
2. 隐式画像：App 在本地记录用户常在什么时间生成计划，以及不同生活维度任务常在什么时间完成，并生成可编辑的 Prompt。

在线 AI 生成时会带上用户画像 Prompt；本地排程仍会根据本地习惯给任务填入建议开始/结束时间。用户仍然可以在任务编辑页手动修改任务日期、计划时间、截止时间、五维点数以及关联的大事件/子任务。

用户画像不直接铺在设置首页；设置首页只保留入口，但入口卡会用 `EXPLICIT / LEARNED` 状态票据提示画像是否已维护。用户画像二级页使用自绘 `PROFILE PROMPT` 页头和 `CLOSE` 票据按钮，显式画像和隐式画像在二级页内以 EXPLICIT/LEARNED 票据卡分别编辑。Prompt 编辑页使用 `PROMPT EDIT` 全屏票据页和底部保存 Dock，避免设置页过重，也避免长文本编辑后找不到保存入口。

AI 配置也不直接铺在设置首页；首页入口只显示服务数量、启用数量、READY 数量和已保存 AK 数量。完整配置列表、连接测试和 AK/SK 编辑都在二级页与 `AI SERVICE EDIT` 全屏编辑页完成。

## 画风选择

设置页提供两个原创视觉方向：

- **P5R 红黑**：红黑黄、高对比、斜切卡片，偏冲刺和行动；
- **P3R 蓝白**：深蓝、冷白、蓝色光感，偏记录和复盘。

画风切换会同步影响全局背景、自绘底部 Dock、按钮、卡片、标签和完成反馈；不会只换局部按钮颜色。底部 Dock 不再依赖系统 TabBar 的选中胶囊，避免不同 iOS 版本出现选中态错位。

两套画风只借鉴节奏、对比和色彩方向，不使用原作素材、Logo 或角色资源。

## 日常记录、五维点数与季度评级

- “今天”入口已调整为“日常”；
- “当前进展”可以打开 BATTLE LOG 时间线，查看几点完成了什么、获得多少 XP/积分和哪些五维点数；浮层使用自绘 `BATTLE LOG` 页头和 LOG 票据卡，积分和五维收益以自适应徽章展示，避免多维任务挤出屏幕；
- “每日记录”不再弹窗，改为和“日常任务”同层切换；提供 P5R 风格压缩月历，按真实星期对齐日期，点击某一天可以查看当天概述和当天任务，并可用文字为该日新增任务；
- 日常任务卡片使用 P5R/P3R 共用的斜切 ticket：米色/冷白纸张、黑描边、偏移阴影、顶部状态色条和斜切积分章；标题超过 5 个字符时截断为省略号，右侧只展示五维属性 icon，最多展示 2 个维度，更多维度用省略号表示；
- 任务支持多维点数，所有任务都会增加执行力；单维最高 3 点，多维总计最高 5 点；
- 完成任务会播放 SwiftUI 矢量黑红结果牌反馈、触发成功触感；`CLEAR!` 面板包含 `TRACE` 票据，标明本次已写入 `POINT LOG`、同步 `DAILY RECORD`，若有关联大事件则显示 `MISSION LINK`；如果本次完成跨过等级阈值，会在 `CLEAR!` 后接续弹出 `LEVEL UP!` 成长结算层，避免反馈堆叠，并尊重 iOS“减少动态效果”设置；
- 非工作任务单条积分控制在 10 以下，工作任务单条控制在 20 以下，普通任务每日整体控制在 100 以下；大事件任务不受该日上限影响；
- 成长页使用自绘 `GROWTH REPORT` 页头，`RULE / LOG` 斜切按钮分别进入成长规则和季度历史，不再依赖系统导航栏 toolbar；顶部季度报告牌展示整体评级、等级、季度剩余天数和评级进度；下方用黑描边五维星展示执行力、学识、体魄、工作、生活，并用 `SOCIAL STATS` ticket 卡展示每个维度的 Rank、称号、阶段、点数、升级进度和下一步行动提示；
- 每个维度都有独立 Rank 档案，例如执行力 R1 是“平平无奇 / 觉醒前夜”，工作 R1 是“摸清门路 / 交付起步”，不能复用同一套文案；
- 成长页提供 `RULE BOOK` 规则说明入口；整体评级按“五维进度 50% + 本季度获得积分进度 50%”计算，兑换消费不扣评级进度，规则页使用自绘标题和 `CLOSE` 票据按钮，内容用 P5R 方向的档案 ticket 展示评级阈值、季度上限和五维称号含义。

## 奖励池

- 顶部奖池面板展示当前积分、可兑换奖励数、本季度获得积分和有限库存总量；兑换历史和积分历史入口内嵌为 `REDEEM LOG / POINT LOG` 斜切按钮，不使用系统 toolbar 菜单；
- 奖励卡片使用 READY/LOCKED 票据展示当前兑换状态，并展示稀有度、消耗积分、已兑换次数、库存、冷却、每周限定和最近兑换时间；
- 不可兑换时直接展示原因，例如积分不足、库存不足、本周已兑换或冷却中；
- 兑换成功会弹出 P5R 方向的 `REDEEMED!` 结算反馈，`TRACE` 票据展示 `REDEMPTION LOG`、`POINT BALANCE` 和 `STOCK`，写入兑换历史、减少库存、扣除当前积分余额，并保留积分获得历史用于季度评级；
- 兑换历史和积分增加历史使用同一套 P5R 灵感 LOG 票据卡，分别记录奖励/任务名称、发生时间和积分变化，避免退回普通系统列表。

## 测试

只运行业务核心测试：

```sh
./scripts/test.sh
```

运行核心测试并编译 iOS 模拟器 App：

```sh
./scripts/verify.sh
```

`verify.sh` 在测试失败、缺少完整 Xcode 或 App 编译失败时都会返回非零状态。

## 架构

```text
SwiftUI Views
     │
  AppStore
     │
Domain Engines ────── PlanGenerating
     │                    │
ScheduleEngine        Local / Custom AI
     │                    │
SnapshotPersisting    Keychain / URLSession
     │
JSONSnapshotStore
```

业务核心只依赖 Foundation。界面、计划生成器与存储实现通过协议边界连接，后续可以替换成在线 AI 和 SwiftData/CloudKit，而不重写任务得分与成长规则。

## 当前限制

- 本地生成器是可用的离线基线，不等同于真正的大语言模型；
- 自定义在线 AI 当前按 OpenAI-compatible `/chat/completions` JSON 返回解析，复杂 AK/SK 签名类供应商仍需增加专门适配器；
- 大事件已经支持 MISSION BOARD 自绘页头、MISSION 档案卡、NEW/EDIT MISSION 票据编辑页、手动新增和编辑；子任务支持 SUB TASK 票据页新增/编辑、删除二次确认、折叠展示、拆解确认、自绘 IMPORT 导入面板、多选子任务、选择导入日期、防重复导入、直接完成/取消子任务、进度型子任务、MISSION CLEAR 完成反馈、完成归档、MISSION LOG 历史查看和历史删除；
- 尚未实现云同步、通知、小组件和 Apple Health；
- App 图标和角色换装仍待设计；
- 已完成模拟器首屏视觉验收；真机不再需要麦克风与语音识别权限验收。

## 最近验证结果

- Xcode：26.5（Build 17F42）；
- iOS Simulator：26.5；
- 核心测试：22 项通过，0 项失败；
- iOS Simulator Debug 构建：通过，无项目编译警告；
- iPhone 17 Pro 模拟器：安装成功、启动成功；
- 视觉验收：设置页画风切换、设置入口票据卡、AI SERVICES 配置列表、PROFILE PROMPT 用户画像列表、AI SERVICE EDIT 页、用户画像 PROMPT EDIT 页、成长页 GROWTH REPORT 自绘页头、RULE BOOK 规则页、季度历史 QUARTER LOG 和五维明细 ticket、奖励池面板与内嵌 LOG 入口、奖励 NEW/EDIT REWARD ticket 页、奖励 REDEEMED 结算反馈层、兑换/积分 LOG、日常斜切任务 ticket、自绘底部 Dock、日常底部 AI 整理条、AI 整理输入/确认 ticket 页、任务编辑 ticket 页、完成任务 CLEAR 反馈层、成长 LEVEL UP 反馈层、大事件 MISSION BOARD 页头、大事件 IMPORT 导入页、大事件 MISSION CLEAR 反馈层、大事件 NEW/EDIT MISSION ticket 页、子任务 SUB TASK ticket 页、无 App 内置语音入口、当前进展 BATTLE LOG 和历史大事件 MISSION LOG 票据样式均已完成构建后检查；
- 关联验收：大事件进度型子任务已覆盖“完成累加、重复完成不重复计数、撤销后回退进度和归档状态”核心测试；IMPORT 导入规则已覆盖“多选子任务、指定导入日期、同日防重复、跳过已完成子任务、写入大事件/子任务关联”核心测试。
- 奖励验收：奖励兑换已覆盖“库存为 0 不可兑换、不扣积分、不写兑换历史、兑换成功扣积分、减少库存、写入兑换历史、保留积分获得历史用于季度评级”核心测试。
