# AI Todo RPG：开发原则与交付标准

> 文档状态：v0.1。以下规则默认适用于后续所有开发，除非在技术评审中明确修改。

## 1. 总体原则

1. **Todo 是核心**：任何成长、角色和奖励功能都不能降低新增、查看和完成任务的效率。
2. **先做最小闭环**：优先完成“输入 → AI 生成 → 确认 → 勾选 → 得分 → 保存”，再扩展外围能力。
3. **离线也能使用**：除 AI 生成、云同步等明确依赖网络的功能外，任务管理必须可以离线工作。
4. **用户拥有数据**：用户可以查看、修改、导出和删除自己的数据。
5. **失败必须可恢复**：网络失败、AI 失败、应用退出或同步冲突都不能造成任务静默丢失。
6. **规则简单可解释**：优先级、难度、得分和升级规则需要稳定，并能向用户解释。
7. **没有测试不算完成**：开发者必须自己运行相关测试，不能把首次验证留给用户。
8. **文档同步是功能的一部分**：涉及产品规则、数据模型、交互或验收标准的改动，必须同步 README、project.md 或 [feature-spec.md](./feature-spec.md)。

## 2. 推荐技术方向

首版优先使用原生 iPhone 技术栈：

- UI：SwiftUI；
- 并发：Swift Concurrency；
- 本地数据：SwiftData；如果兼容性或迁移能力不足，再评估 Core Data；
- 安全信息：Keychain；
- 通知：UserNotifications；
- 云同步：首版可不做，后续优先评估 CloudKit；
- AI：通过独立服务层调用，界面和业务逻辑不得直接依赖具体 AI 厂商。

最低支持的 iOS 版本需要在正式开发前确定，并记录在 README 和项目配置中。

## 3. 架构原则

采用按功能拆分、依赖方向清晰的分层架构：

```mermaid
flowchart TD
    UI["SwiftUI 界面"] --> Feature["Feature / 状态与交互"]
    Feature --> Domain["Domain / 业务规则"]
    Feature --> Service["Service / AI、通知"]
    Domain --> Repository["Repository 协议"]
    Service --> Repository
    Repository --> Data["Data / SwiftData、网络、Keychain"]
```

建议模块：

```text
App
├── Core
│   ├── Domain
│   ├── Data
│   ├── Services
│   └── DesignSystem
├── Features
│   ├── Today
│   ├── AICapture
│   ├── Planning
│   ├── Character
│   └── Rewards
└── Tests
```

约束：

- 页面只负责展示状态和发送用户操作，不直接读写数据库或调用网络。
- 得分、升级、连续天数等规则放在 Domain 层，保证可以独立测试。
- 数据访问通过 Repository 协议完成，方便测试时替换成内存实现。
- AI、通知和同步都通过协议隔离，不将第三方 SDK 扩散到整个项目。
- Feature 之间避免互相直接引用，共享能力下沉到 Core。
- 不为“以后可能需要”提前设计复杂抽象；出现第二个真实用例后再提取通用层。

## 4. 数据与存储原则

### 4.1 本地优先

- 用户新增或修改任务时，先可靠写入本地，再进行可选的云同步。
- UI 展示本地真实状态，不等待网络请求才能打开日常清单。
- AI 生成的计划先作为草稿保存，用户确认后再进入正式任务列表。
- 所有重要写操作需要有成功、失败或可重试状态，禁止静默失败。

### 4.2 数据模型

核心数据至少包括：

- Task：标题、状态、优先级、难度、时长、计划时间、截止时间、五维点数、来源、得分、大事件关联；
- PlanDraft：AI 原始输入、生成草稿、确认状态；
- MajorGoal：大事件、子任务、截止时间、进度、完成归档和子任务推进事件；
- DailyRecord：日期、完成数量、得分和连续状态；
- CharacterProfile：等级、经验、积分、当前季度五维点数；
- Reward：奖励名称、兑换价格、库存、稀有度、冷却、每周限定、是否启用；
- Redemption：兑换时间、消费积分和对应奖励。
- UserContextProfile：用户显式画像 Prompt 和基于习惯生成的隐式画像 Prompt；
- PointHistoryEvent：积分和五维点数增加历史；
- QuarterRecord：季度评级和季度五维快照；
- LifeRoutine：底层排程默认时间窗口，除非重新设计日历功能，不在设置首页直接暴露为大表单；
- UsageHabit：本地学习到的计划生成时间、各维度任务完成时间和样本数。

统一使用稳定 ID 和明确时间戳。日期计算必须基于用户当前日历与时区，避免跨时区后重复签到或丢失当天记录。

### 4.3 迁移与备份

- 每次数据结构变化都必须提供迁移方案和迁移测试。
- 不允许为了开发方便直接清空用户数据库。
- 调试数据与正式数据隔离。
- 云同步上线前必须定义冲突策略，例如“字段级最新修改优先”或“保留两个版本让用户选择”。
- 提供 JSON 或其他通用格式的数据导出能力，至少包含任务和奖励记录。

### 4.4 敏感信息

- 登录凭证、密钥和令牌只存 Keychain，禁止写入普通数据库、源码或日志。
- 自定义 AI 的 AK/SK 属于用户自带密钥（BYOK），只允许通过显式设置页录入、更新和清除。
- 普通数据导出、调试快照、崩溃日志和测试样例不得包含 AK/SK；如需展示状态，只能显示“已保存/未保存”。
- App 不内置录音或语音识别，不申请麦克风和语音识别权限；App 只接收输入框里的最终文字，系统输入法语音转文字视为普通文本。
- 发送给 AI 的内容只包含完成当前请求所需的信息。
- 用户生活偏好分为显式设置和本地学习两类；显式设置必须可查看、可修改，本地学习结果必须可解释，不能静默上传。
- 日志不得记录完整任务内容、用户输入文本、令牌和其他私人信息。

## 5. AI 功能原则

- AI 输出必须使用可验证的结构化格式，并经过本地 schema 校验。
- AI 只能生成计划草稿，未经用户确认不得批量覆盖现有任务。
- AI 生成失败时保留用户原始输入，并提供重试和手动创建入口。
- 每条生成任务都要有标题、优先级、难度、预估时长和所属维度。
- 生成后的建议时间必须经过本地排程层处理，不能完全信任模型直接给出的时间。
- 不可信字段需要降级处理，不能因为一个字段错误导致整个计划丢失。
- AI 提示词和输出版本需要记录版本号，方便回归测试与数据迁移。
- 使用固定测试样例验证拆解质量，包括短输入、长输入、模糊输入、互相冲突的截止时间和无网络场景。
- 健身和健康内容只提供一般性安排，不输出诊断、治疗或危险动作建议。

## 6. 测试原则

### 6.1 测试层级

| 类型 | 覆盖内容 | 运行时机 |
|---|---|---|
| 单元测试 | 得分、升级、连续天数、排序、日期和任务状态 | 每次相关修改后 |
| 数据测试 | 新增、编辑、删除、迁移、崩溃后恢复 | 数据层修改后 |
| 服务测试 | AI schema、错误降级和网络失败 | 服务层修改后 |
| UI 测试 | 新增任务、AI 确认、勾选、顺延、兑换 | 核心流程修改后 |
| 手动冒烟测试 | 真机布局、文本输入、通知、动画和无障碍 | 每次可发布版本 |

### 6.2 必须覆盖的边界情况

- 当天没有任务；
- 一次生成大量任务；
- 任务跨越午夜或用户切换时区；
- 重复点击完成、撤销完成和快速连续操作；
- AI 返回空值、错误 JSON、超时或部分字段缺失；
- 本地空间不足或保存失败；
- 应用在写入过程中被系统终止；
- 奖励积分不足、重复兑换和兑换后撤销；
- 深色模式、大字体、减少动态效果和 VoiceOver。

### 6.3 开发者自测要求

每次交付前，开发者需要：

1. 编译整个项目，确保无编译错误和新增警告；
2. 运行全部自动化测试；
3. 对本次修改涉及的核心路径进行模拟器或真机冒烟测试；
4. 记录实际执行的测试命令与结果；
5. 测试失败时先修复或明确说明原因，不以“理论上可用”作为交付结论；
6. 无法运行某项测试时，说明缺失条件、风险和用户可以执行的验证方式。

Debug 构建可以使用本地视觉验收环境变量或启动参数打开指定页面，例如 `AI_TODO_DEBUG_OPEN_AI_CAPTURE`、`AI_TODO_DEBUG_AI_INPUT`、`AI_TODO_DEBUG_AI_AUTOGENERATE`、`AI_TODO_DEBUG_FORCE_LOCAL_GENERATOR`、`AI_TODO_DEBUG_OPEN_TASK_EDIT`，以及对应的 `--ai-todo-debug-root-tab=today|planning|character|rewards|settings`、`--ai-todo-debug-visual-style=p5r|p3r`、`--ai-todo-debug-open-capture`、`--ai-todo-debug-input=...`、`--ai-todo-debug-autogenerate`、`--ai-todo-debug-force-local-generator`、`--ai-todo-debug-open-task-edit`、`--ai-todo-debug-today-task-list-sample`、`--ai-todo-debug-completion-burst`、`--ai-todo-debug-completion-title=...`、`--ai-todo-debug-level-up-burst`、`--ai-todo-debug-open-progress-log`、`--ai-todo-debug-progress-log-sample`、`--ai-todo-debug-growth-stats`、`--ai-todo-debug-growth-rules`、`--ai-todo-debug-rank-rules`、`--ai-todo-debug-quarter-history`、`--ai-todo-debug-quarter-history-sample`、`--ai-todo-debug-major-goal-history`、`--ai-todo-debug-mission-clear-burst`、`--ai-todo-debug-major-goal-history-sample`、`--ai-todo-debug-major-goal-history-expanded`、`--ai-todo-debug-open-major-goal-editor`、`--ai-todo-debug-open-milestone-create`、`--ai-todo-debug-open-milestone-edit`、`--ai-todo-debug-open-reward-add`、`--ai-todo-debug-open-reward-edit`、`--ai-todo-debug-reward-redeem-burst`、`--ai-todo-debug-reward-redeem-title=...`、`--ai-todo-debug-open-redemption-history`、`--ai-todo-debug-open-point-history`、`--ai-todo-debug-reward-history-sample`、`--ai-todo-debug-open-explicit-prompt`、`--ai-todo-debug-open-learned-prompt`、`--ai-todo-debug-open-ai-profile-editor`。这些开关只用于模拟器截图与回归检查，不是用户可见功能，Release 构建不得依赖它们。

## 7. UI 与交互原则

- iPhone 单手操作优先，主要操作放在容易触达的位置。
- 所有可点击区域至少约 44×44 pt。
- 正文优先使用系统字体；装饰字体不能影响任务标题的可读性。
- 支持深色模式、动态字体、VoiceOver 和减少动态效果。
- 颜色不能是表达优先级或状态的唯一方式，需要同时提供图形或文字。
- 勾选、删除、兑换等重要操作要有即时反馈，并为误操作提供撤销。
- 动画时长短且可跳过，不能延迟用户连续完成任务。
- 空状态、加载状态、失败状态和离线状态都需要明确设计。

## 8. 性能与可靠性

- 今日页应优先从本地数据快速显示，不能被 AI 或同步请求阻塞。
- 长任务列表使用懒加载，避免不必要的全量重绘。
- AI 和同步任务支持取消，页面退出后不继续更新失效状态。
- 所有异步操作都要处理取消、超时和重复请求。
- 不在主线程进行数据库大查询或 JSON 大解析。
- 发布前用真机检查启动速度、滚动流畅度、耗电和内存。

## 9. 代码质量与协作

- 保持改动小而聚焦，一个提交解决一个清晰问题。
- 新功能同时提交测试和必要文档。
- 不提交密钥、个人数据、构建产物和无关文件。
- 命名表达业务含义，避免 `Manager`、`Helper` 等职责模糊的万能类型。
- 只为“为什么这样做”写注释，不重复代码本身已经表达的内容。
- 引入第三方依赖前说明用途、维护状态、许可证、体积和替代方案。
- 依赖版本固定，并定期升级；升级后必须运行回归测试。
- 遇到不确定的产品规则时先写成显式假设，不把猜测埋进代码。

## 10. 可观测性与问题排查

- 记录必要的匿名技术事件，如启动失败、AI 请求失败和存储迁移失败。
- 区分调试日志与正式日志，正式环境默认降低日志详细度。
- 错误信息需要带稳定错误码，便于定位，但不能暴露敏感数据。
- 关键流程可记录耗时和成功率，但分析功能应允许用户选择是否参与。
- 崩溃收集工具上线前需要加入隐私说明并完成数据审查。

## 11. Definition of Done（完成标准）

一个功能只有同时满足以下条件才算完成：

- 符合已经确认的产品需求和界面状态；
- 正常流程与主要异常流程都可使用；
- 数据能够正确保存，应用重启后仍然存在；
- 有与风险相匹配的自动化测试；
- 全部已有测试通过；
- 已在目标 iPhone 模拟器或真机完成冒烟测试；
- 无新增编译警告、明显崩溃和敏感数据泄露；
- 必要的无障碍、隐私和错误提示已经实现；
- README、数据模型或相关设计文档已同步更新；
- 交付说明中列出改动、测试结果、已知限制和下一步。

## 12. 建议的持续集成检查

项目建立后，CI 至少执行：

```text
1. 解析并锁定依赖
2. Debug 编译
3. 静态检查与格式检查
4. 单元测试
5. 数据迁移测试
6. 核心 UI 测试
7. Release 编译
8. 检查是否意外提交密钥或超大文件
```

CI 失败时不合并到稳定分支。正式发布构建必须来自可追踪的提交和版本号，不能使用开发者电脑上的临时修改直接上传。
