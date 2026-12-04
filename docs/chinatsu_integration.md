# 新角色「千夏 · 音浪天使 (`chinatsu`)」全链路接入报告

## 角色设定与技能设计

| 项目 | 配置内容 |
| :--- | :--- |
| **角色 ID / 显示名 / 称号** | `chinatsu` / **千夏** / **音浪天使** |
| **主题色 (`accent_color`)** | `Color(0.94, 0.50, 0.68)`（粉樱 × 薄荷双色音浪视觉） |
| **专属天赋（音浪）** | 开局自带 **2 发音浪火炮**（`fireball_charges = 2`）+ 轻盈移速加成（`+12 px/s`） |
| **终极技（天使音浪炮）** | 向前轰出穿透激光音浪（碎箱、连爆、命中敌方与 Boss）+ 震飞周围 4 格炸弹 + `2.8s` 疾跑加速 + `0.45s` 短暂无敌，附带粉樱/薄荷双层音浪扩散环 |
| **选人特效与动作** | `CharacterPoseVfx` 新增粉樱/薄荷星芒音浪粒子与双环声波；选人点击触发振翅跃起切换胜利立绘动画 |
| **AI 与 LLM 联动** | `Bot` 新增千夏大招释放策略（直线压制/清箱/危险区震弹脱险）与技能描述；`LlmBrain` 目标枚举加入 `chinatsu` |

## 涉及修改文件（共 74 个文件：11 个代码/场景文件 + 63 张透明 PNG）

- **全套 63 张透明 PNG（`art/characters/chinatsu/`）**：
  - 6 张 `256×256` RGBA 立绘：`portrait_select.png`、`portrait_title_01..03.png`（悬停 3 帧弹跳）、`portrait_victory.png`、`portrait_defeat.png`
  - 57 张 `80×80` RGBA 局内序列帧：`idle_{down,side,up}.png`、`idle_{down,side,up}_01..06.png`、`walk_{down,side,up}_01..12.png`
- **已修改的 11 个代码/场景与测试文件**：
  - `scripts/core/constants.gd`、`scripts/core/character_catalog.gd`
  - `scripts/entities/player.gd`、`scripts/ai/bot.gd`、`scripts/autoload/llm_brain.gd`
  - `scenes/screens/character_select_screen.tscn`、`scripts/screens/character_select_screen.gd`
  - `scripts/screens/character_pose_vfx.gd`、`scripts/screens/title_screen.gd`、`scripts/screens/mode_select_screen.gd`
  - `tests/bnb_audit_and_feel_test.gd`

## 云端 Godot 4.7.2 无头回归测试结果

- 运行环境：`Godot Engine v4.7.2.stable.official.ed1daf0bf` (`--headless`)
- 资源导入：全部 63 张 `art/characters/chinatsu/*.png` 导入零报错
- 测试结果：**283 / 283 PASS（0 ERRORS，0 FAIL）**，含 4 项千夏专项端到端测试：
  - `chinatsu-catalog-portraits-and-all-3view-sprites-valid: PASS`
  - `chinatsu-ui-6-character-title-select-and-pose-vfx: PASS`
  - `chinatsu-talent-starts-with-fireball-ammo-and-agile-speed: PASS`
  - `chinatsu-ultimate-fires-sonic-laser-repels-bombs-and-boosts: PASS`

## 本地 / 反重力一键同步步骤

1. 切换到本分支：`git fetch origin && git checkout feat/add-character-chinatsu`
2. 将配套完整更新包 `chinatsu_complete_update_pack.zip` 直接解压覆盖到项目根目录（内含全部 11 个已改代码文件与 63 张透明 PNG，无需手动打补丁）。
3. 提交并推送至本分支，再用 Godot 4.7.2 打开查看实机画面或直接提 PR 合并到 `main`。
