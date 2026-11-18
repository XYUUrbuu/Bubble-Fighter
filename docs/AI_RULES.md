# Token 花园 · AI 协作规范（AI_RULES）

> 本文件约束所有 AI 助手在本项目中的编码行为。每次新开对话，请将本文件、
> `docs/DESIGN.md` 与 6 张预览图（`docs/reference/previews/`）一并提供给 AI。

---

## 1. 技术栈与运行环境

- 引擎：**Godot 4.7.2 标准版**（不是 .NET 版）。
- 语言：**带静态类型的 GDScript**。
  - 所有函数签名、变量、返回值必须显式标注类型；
  - 不使用 `:=` 推断到非基础类型时仍需写显式类型；
  - 禁止 `dynamic` 风格的 `Variant` 滥用。
- 渲染器：**Compatibility（兼容模式）**，禁止 Forward+ 专属特性。
- 物理：**60 Hz 固定 Tick**，所有计时（引信、滑门、传送带、无敌时间）必须基于
  `_physics_process` 与 `delta` 计算，禁止使用 `OS.get_ticks_*` 做业务计时。
- 版本控制：Git；功能跑通立刻提交，大改前先开分支。

---

## 2. 目录结构（必须遵守）

```
res://
├── assets/
│   ├── art/        # 导出的成品 PNG
│   ├── audio/      # 音乐与音效
│   └── fonts/      # 思源黑体 Regular / Bold
├── data/
│   ├── characters/ # 角色数据（JSON / Resource）
│   └── maps/       # 地图数据
├── scenes/
│   ├── screens/    # 标题、角色选择、地图选择等整屏界面
│   ├── match/      # 对局场景
│   ├── gimmicks/   # 地图机关小场景（传送门、滑门、传送带、加速板、可推石块）
│   └── ui/         # 通用 UI 组件
├── scripts/
│   ├── autoload/   # Events / Session / Audio
│   ├── core/       # 常量、格网模型等核心逻辑
│   ├── entities/   # 角色、Token、道具等实体
│   └── ai/         # 机器人 AI
├── tests/          # 单元测试（GUT 或 gdUnit4）
└── docs/           # 规范文档（含 .gdignore，不被导入）
```

- `docs/reference/art_src/` 存放 .ase / .psd 源文件，**位于 res:// 之外**，
  不参与导出。
- 禁止在 `scripts/` 之外新建平行脚本目录；禁止在 `assets/` 下存放脚本。

---

## 3. 命名规范

- 文件名：`snake_case.gd`、`snake_case.tscn`。
- 类名：`PascalCase`，必须 `class_name` 声明。
- 函数 / 变量：`snake_case`。
- 常量：`UPPER_SNAKE_CASE`，集中在 `scripts/core/constants.gd`。
- 自动加载：`Events`、`Session`、`Audio`（首字母大写，单例）。
- 资源命名示例：`char_claude_walk_down_01.png`、`token_black_02.png`。

---

## 4. 数值与常量管理

- **所有可调数值集中在 `scripts/core/constants.gd`**，通过 `Constants.XXX` 读取。
- 严禁在逻辑脚本中硬编码生命、范围、容量、引信、移速、无敌时间等数值。
- 未在 `docs/DESIGN.md` 中锁定的数值 **不得** 写入 `Constants`；先回到 DESIGN.md
  回填再编码。
- 数值变更流程：改 `DESIGN.md` → 改 `Constants` → 改逻辑脚本。

---

## 5. 架构边界

- **格网模型（Grid Model）是唯一事实来源**。精灵渲染、机器人 AI、HUD 只从
  Grid Model 读取状态或向其发送请求，不得各自维护一份棋盘副本。
- 所有逻辑在 `Vector2i` 格子坐标上运行；像素坐标仅用于绘制与平滑插值。
- 角色与地图 **数据化配置**（`data/characters/`、`data/maps/`），新增角色 / 地图
  不改逻辑代码。
- 玩家与机器人 **共用同一套输入接口**（移动方向、放置 Token）。
- 每个地图机关是 **独立小场景**，实现统一接口：
  - `blocks_movement() -> bool`
  - `blocks_blast() -> bool`
  - `on_enter(body: Node2D) -> void`
- 通过 `Events` 自动加载以 **事件名** 解耦音效、特效与 HUD；不直接跨场景
  调用方法。

---

## 6. 编码纪律

- **每次只实现一个系统**，按开发方案第 5 节顺序推进。
- **不要重写整个场景**。优先做最小化修改；改动前先列出影响面。
- **不写本阶段不需要的代码**：本切片不做联机、额外角色、额外地图、专属技能。
- **连锁爆炸使用队列在同一 Tick 内结算**，禁止递归。
- **爆炸边界**严格遵循 DESIGN.md §4.3：硬墙 / 关闭滑门停、木箱炸毁即停、
  石块阻挡。
- 受击扣血必须触发 1.5 秒无敌，禁止在无敌期内重复扣血。
- 禁止引入未经批准的第三方插件 / 字体 / 素材；商用许可先核对。

---

## 7. 测试与验收

- 每个系统完成后给出 **可在 Godot 编辑器中复现的验收步骤**：
  1. 打开哪个场景；
  2. 按哪些键；
  3. 预期看到什么。
- 关键逻辑（格网、爆炸、连锁、无敌）必须提供单元测试或 console 断言。
- 报告 Bug 时给出：复现步骤、报错信息、截图或录屏、相关日志。
- 跑通即提交；提交信息使用祈使句并关联系统编号（如 `S3: implement token fuse and blast`）。

---

## 8. 每次回答的固定结尾

AI 在每次交付代码后 **必须** 在回答末尾附上：

1. **本次改动文件清单**（路径 + 简述）。
2. **编辑器测试步骤**（步骤化、可复现）。
3. **本次未做的内容**（明确哪些留待后续切片）。
4. **建议的 Git 提交信息**。

未按此格式回答视为交付未完成。

---

## 9. Prompt 模板

```
目标：实现 <系统名>。
上下文：Godot 4.7.2 标准版 + 静态类型 GDScript + Compatibility 渲染器。
请先阅读 docs/DESIGN.md、docs/AI_RULES.md，以及 scripts/core/ 下相关脚本。
验收标准：<可观测的验收点>。
本次不做：<明确排除的范围>。
编码完成后：请按 AI_RULES.md §8 的固定结尾格式回复。
```