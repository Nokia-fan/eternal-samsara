# 《永恒之轮》项目文档同步更新规范（Living Docs Protocol）

## 一、 核心铁律（Non-Negotiable Rules）

本项目的核心开发原则是 **“文档与实现不可分割”（Docs as Code / Living Docs）**。任何参与本项目的 Agent 和开发者，必须严格遵守以下规范：

### 1. 同步提交原则（Atomic Sync Rule）
* **禁止任何“先改代码、稍后再补文档”的行为**。
* 凡是涉及以下情况的变更，必须在**同一个会话/任务批次**中同步更新对应文档：
  1. **规则调整 / 机制变动**：修改出牌逻辑、区域规则、伤害结算公式等，必须同步更新 [`docs/rules/tcg_core_rules.md`](file:///run/media/lu/Shared/永恒之轮/docs/rules/tcg_core_rules.md)。
  2. **卡牌数据 / 数值调整**：新增卡牌、修改费用门槛、调整属性或战力数值，必须同步更新卡牌数据库定义及文档。
  3. **架构变动 / API 调整**：重构状态机、调整模块划分、新增依赖，必须同步更新 [`docs/architecture/`](file:///run/media/lu/Shared/永恒之轮/docs/architecture/) 目录下的设计文档。
  4. **世界观设定扩展**：剧情模式、战役文案、势力角色变更，必须同步更新 [`docs/worldview/lore_and_factions.md`](file:///run/media/lu/Shared/永恒之轮/docs/worldview/lore_and_factions.md)。

### 2. 文档版本与变更日志（Changelog Protocol）
* 每次重大变更，需在受影响文档底部的 **“修订记录 (Revision History)”** 模块追加一条版本记录，包含：
  * **日期 (Date)**
  * **变更项 (Changes)**
  * **变更动因 (Rationale)**
  * **代码对应模块/文件**

---

## 二、 文档目录树规范与职责划分

```
docs/
├── worldview/               # 世界观设定、剧情、阵营、人物百科
│   ├── lore_and_factions.md
│   ├── lore_source_archive.md
│   └── alpha_sources.md
├── rules/                   # 官方 TCG 规则、结算细节、裁定 FAQ
│   └── tcg_core_rules.md
├── architecture/            # 软件架构、模块拓扑、引擎状态机设计
│   └── system_design.md
├── cards/                   # 卡牌图鉴、卡牌效果代码映射与数值表
├── workflow/                # 协作规范、文档同步协议、测试规范
│   └── doc_sync_protocol.md
└── api/                     # 规则引擎对外接口契约（UI/AI/网络层调用）
```

---

## 三、 Agent 自动化自检清单（Pre-flight Checklist）

在 Agent 宣告某个开发任务或重构任务完成之前，必须严格执行以下四步自检：

- [x] **1. 代码逻辑自检**：新逻辑是否通过对应单元测试？(57/57 项全通过)
- [x] **2. 规则一致性自检**：代码实现与 [`docs/rules/`](file:///run/media/lu/Shared/永恒之轮/docs/rules/) 规则书是否完全一致？(AI 智能门槛充能、前排防线筑墙、护卫破防阻截与战术直击)
- [x] **3. 文档同步更新**：相关 `docs/` 文件是否已如实补充新接口、新数据或逻辑改动？(GDD、规则书、卡池、架构全同步)
- [x] **4. 根目录导航一致**：[`AGENTS.md`](file:///run/media/lu/Shared/永恒之轮/AGENTS.md) 与 [`README.md`](file:///run/media/lu/Shared/永恒之轮/README.md) 的索引与当前项目状态是否吻合？

---

## 四、 修订记录 (Revision History)

| 版本/批次 | 日期 | 变更内容 | 状态与验证结论 |
| :--- | :--- | :--- | :--- |
| **v0.1.0** | 2026-11-03 | 完成纯逻辑规则引擎（Milestone 1）：状态机、门槛系统、护卫屏障、独立战斗与胜负判定。 | 自动化无头测试 `tests/test_runner.gd` 37 项全部 PASS。 |
| **v0.2.0** | 2026-11-03 | 完成触控对决场景试作（Milestone 2）：CardView、BoardSlot、DuelArena 拖拽与高亮。 | Godot 4.7 无头启动校验通过，支持平滑补间动画与规则联动。 |
| **v0.2.1** | 2026-11-03 | 强化完整回合流程（Turn Cycle）：实现 `start_turn()` 自动抽牌并流转至行动阶段，补全先攻第1回合禁攻、回合攻防标记与出牌频次重置。 | 自动化无头测试扩展至 42 项，全部 100% 通过。 |
| **v0.3.2** | 2026-11-03 | 贴吧与官方裁判历史档案考据：重构规则全书，确立 4 大效果分类、LIFO 逆序连锁、8 大战斗关键字与场上唯一机制。 | 规则全书全面修订，单测 57/57 项保持通过。 |
| **v0.3.3** | 2026-11-03 | 架构升级落地：CardData 接入进阶词条，ActionValidator 接入场上唯一/闪现/进击/飞翔判定，CombatResolver 接入护盾/再生减免，CardDatabase 划分主卡组与额外卡组（法力石/阵型绝不入抽牌库）。 | 单元测试套件扩充至 105 项，`tests/test_runner.gd` 105/105 项全部 100% 通过。 |
| **v0.3.4** | 2026-11-03 | 战场全区域空间重构与官方卡名修正：实装八大区域对战盘（新增阵型区、持续魔法区、法力区、墓地/额外卡组专属侧翼面板与数据联动）；核实并修正卡名（圣童·宙、怒帝·李玄飞）。 | 105/105 项单测全部 PASS，图形对战界面与规则文档全面同步。 |
| **v0.3.5** | 2026-11-03 | 【核心机制】任意手牌充能法力石落地：在 GameState 中实现 `place_card_as_mana()`，在 DuelArena 中实现拖拽任意手牌直落左翼【法力区】自动继承颜色转化为法力石，手牌选中即弹出充能提示。 | 单测套件扩充至 107 项，`tests/test_runner.gd` 107/107 项全部 100% 通过。 |
| **v0.3.6** | 2026-11-03 | 【视觉与交互终极重构】手牌视口与拖拽替身机制（DragProxy）根治手牌遮挡与裁剪问题；实现奇幻映界星轨战场背景绘制（ArenaBackground）；实装《萨卡篇·第一战》（鬼莲突袭 vs 怒帝李玄飞）全程剧情演练自对弈系统。 | 单测套件扩充至 115 项，`tests/test_runner.gd` 115/115 项全绿 PASS，场景与剧情链路自动化核验通过。 |

| **v0.3.0** | 2026-11-03 | 落地卡牌数据驱动效果引擎（Effect Engine）：新增 [`core/EffectResolver.gd`](file:///run/media/lu/Shared/永恒之轮/core/EffectResolver.gd)，在 [`core/CardData.gd`](file:///run/media/lu/Shared/永恒之轮/core/CardData.gd) 扩充 `effects` 数组与 `custom_effect_hook`，支持声明式扫荡伤害、回血、攻防Buff与脚本异能。 | 自动化无头测试扩展至 52 项，全部 100% 通过。 |
| **v0.3.1** | 2026-11-03 | 实现独立人机对手决策引擎（BattleAI）：新增 [`core/BattleAI.gd`](file:///run/media/lu/Shared/永恒之轮/core/BattleAI.gd)，具备法力需求感知充能、魔法适时施放、防守区护卫构筑、智能斩杀对撞，并在主界面挂载【人机对手自动应答开关】。 | 自动化无头测试扩展至 57 项全部 PASS，图形主场景流畅接管人机行动。 |
| **v0.3.2** | 2026-11-03 | 贴吧一手史料深度考据与官方规则全书重构：彻底厘清主卡组与额外卡组隔离、4大官方效果类型（自动/触发/规则/起动）、LIFO后发先致连锁堆栈、8大官方战斗关键字（闪现/进击/飞翔/防守/变幻/虔诚/护盾/再生）与场上唯一判定。 | 规则文档同步刷新至 [`docs/rules/tcg_core_rules.md`](file:///run/media/lu/Shared/永恒之轮/docs/rules/tcg_core_rules.md)。 |
