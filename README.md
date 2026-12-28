# 《永恒之轮》（Eternal Samsara）数字化对战平台

本机运行 `bash 启动游戏.sh`，从主菜单进入单机练习、人机对战、开包、鉴赏或卡组构筑。详见[玩法与效果范围](docs/cards/print_play.md)。

「设置 → 对局与操作」默认使用新规则，可单独点选「新规则」或「旧规则」。旧规则起手 7 张，先手首回合不抽牌，手牌上限 7 张，仅用手牌充能。新规则起手 5 张，先手首回合抽 1 张，手牌上限 8 张，可用手牌或额外卡组携带的法力石充能。更改在下一局生效。

点有埋伏的手牌再点空位可盖放，点己方法力区可选择实体石起动。详见[规则与卡号](docs/rules/ambush_and_stones.md)。
开局时双方各可选择一次「保留手牌」或「整手重抽」。重抽会将整手洗回自己的主卡组，再抽相同张数。参见[起手换牌测试](tests/test_opening_hand.gd)。

己方行动阶段，点选战魂或载具，再点另一战区标有「可移动」的空位，也可直接拖过去。每张卡每回合可主动移动一次，进场回合和攻击宣言后不能主动移动。

[持续魔法区](docs/cards/print_play.md#查看持续魔法与结界)没有通用张数上限。最新一张显示在最前，左滑看旧牌，右滑返回。点牌面打开在场清单，可上下滑动查看效果和结界归属，选择可起动的牌进行操作。

抽牌前、战斗伤害结算前和结束阶段都有自由时机。交战双方都可以使用满足条件的瞬间牌。实卡对局默认在没有可用的牌或效果时自动让过。可从对局菜单或响应条切换，选择会保留到下一局。轮到你持有优先权时，点亮起的卡牌，再选效果、目标或区域。双方连续让过后先结算连锁，再由回合玩家先操作。只有空连锁上的连续两次让过才推进到抽牌或结束结算。详见[实卡练习局](docs/cards/print_play.md)。

> 官方依据优先。按版本核对规则书、对应编号实卡及适用的官方勘误和裁定。项目约定、旧测试与转载不能代替官方裁定，有冲突时标明待核。

独立公开卡查：[使用与数据说明](docs/cards/lookup/README.md) · [公开入口](https://homekey.top:8463/) · [本次交接](HANDOFF.md)。


本项目旨在打造一个类似 **YGOPro / Master Duel** 的《永恒之轮》（Eternal Samsara）现代化数字卡牌对战平台，主打 **“轻量免装、点击即玩、自动裁判规则引擎、多端互通”**。涵盖全卡图鉴构筑器、智能对战台、本地沙盒/AI以及好友联机房间。

---

- [重新开局与二重命运](docs/cards/print_play.md) · [重开回归](tests/test_restart.gd) · [二重命运规则](core/DoubleDestiny.gd) · [进场与手牌回归](tests/test_double_destiny.gd) · [命运之海](tests/test_vehicle_arm_destiny.gd)
- [幻典战灵及谴责](docs/rules/fantasy.md) · [128 个编号核对](docs/rules/fantasy_cases.md) · [结算回归](tests/test_condemn.gd) · [战场操作回归](tests/test_fantasy_ui.gd)

在实卡对局中，点己方战区右侧的「额外 12」牌堆（数字随余量变化）查看 SP-47 和 SP-48 的放置条件。手牌左侧固定充能，右侧使用。部分持续符文能空场放置，结界仍要选战魂。[查看符文与额外放置操作](docs/cards/print_play.md#符文与额外放置)。

## 📚 文档中心

项目严格实行 **Living Docs（活文档）同步开发模式**，所有设计与规则均在代码变更时同步保持最新：

1. **[总设计文档 (GDD Master)](docs/design/gdd_master.md)**：项目总体愿景、设定全景、TCG 核心玩法、Godot 架构与移动触控设计。
2. **[AI 代理开发准则 (AGENTS.md)](AGENTS.md)**：开发核心规范、Agent 协作指南与交付检查清单。
3. **[世界观与势力设定 (Lore & Factions)](docs/worldview/lore_and_factions.md)**：映界背景、永恒之轮、三大势力（希望圣域/坏灭/峰渊古境）、命运逆行者、鬼莲小队与圣骸兵装。
   - [世界观故事来源索引](docs/worldview/lore_source_archive.md)：来源级别、故事线索、S12 迪亚比露卡面叙事、预组资料缺口与再创作边界。
4. **[TCG 核心对战规则全书 (Core Rules)](docs/rules/tcg_core_rules.md)**：胜负条件、双层阵地（攻击区/防守区护卫机制）、法力石门槛体系、卡牌四大分类、回合战斗流程；[规则白皮书 1.22 原件及历史版本](docs/rules/source_archive.md) · [起动/优先权核查](docs/rules/whitepaper_1.22_audit.md)。
5. **[系统架构设计方案 (System Architecture)](docs/architecture/system_design.md)**：纯逻辑规则引擎分层、状态机模型、护卫拦截器与事件驱动拓扑。
6. **[文档同步更新铁律 (Doc Sync Protocol)](docs/workflow/doc_sync_protocol.md)**：代码与文档同步提交规则与工作流自检要求。
7. **[系列卡牌概览与编码规范 (Series Overview)](docs/cards/series_overview.md)**：系列历史、卡牌编号规则（EL-G1-BS-xxx）、罕贵度体系与数据契约。
8. **[首期核心卡池图鉴 (Card Pool G1)](docs/cards/card_pool_g1.md)**：首批 80 卡核心基盘（鬼莲小队、圣骸机甲、天使战团、怒帝坏灭、女武神、魔法与法力石）。

---

## 🛠️ 项目结构规划

```text
永恒之轮/
├── AGENTS.md               # Agent 核心准则与工程规范
├── agent.md                # 兼容索引入口
├── README.md               # 项目主页与导航
├── project.godot           # Godot 4.7 引擎配置文件 (1920x1080 移动触控适配)
├── core/                   # 纯逻辑无头规则引擎 (解耦设计，跨端复用)
│   ├── Enums.gd            # 全局枚举 (属性/卡类/区域/阶段/结果)
│   ├── CardData.gd         # 卡牌 Resource 基类 (含原型技能字段)
│   ├── UnitInstance.gd     # 战场单位运行时实例 (攻防/状态/攻击频次控制)
│   ├── BoardState.gd       # 阵地状态 (攻3/防3/魔3/阵型1/护卫查询)
│   ├── GameState.gd        # 对决全局状态 (30 HP/手牌/牌库/法力/墓地)
│   ├── ActionValidator.gd  # 法力门槛核验、防守区护卫锁敌拦截器、长距狙击路由
│   ├── CombatResolver.gd   # 战斗对撞、烈刃穿透溢出打脸、反击、击破送墓
│   ├── EffectResolver.gd   # 数据驱动原子效果与异能钩子解释器
│   ├── BattleAI.gd         # 启发式独立人机对手 AI 决策引擎
│   ├── DeckManager.gd      # 卡组 50-60 张合法性校验、ES:// Base64 码导入导出、原子存盘
│   └── EventBus.gd         # 全局解耦事件信号总线 (Autoload)
├── data/
│   └── cards/
│       └── CardDatabase.gd # G1 核心卡牌资源仓库 (首期完整 27 张核心卡)
├── scenes/                 # 表现层场景与移动端触控交互
│   ├── CardView.tscn/gd    # 卡牌视图 (触控微放大、防遮挡、平滑弹回补间)
│   ├── BoardSlot.tscn/gd   # 槽位视图 (护卫蓝光/下牌绿光/锁敌红光)
│   ├── ArenaBackground.gd  # 奇幻映界动态星轨背景绘制
│   ├── DuelArena.tscn/gd   # 试刀对决主竞技场 (生命条/手牌栏/战斗结算/卡组跳转)
│   └── DeckBuilder.tscn/gd # YGOPro 风格卡组构筑终端 (多维筛选/代码导入导出/出战)
├── tests/
│   ├── test_runner.gd      # 自动化无头单元测试 (13组大类，178 项核心用例)
│   ├── test_arena_scene.gd # 对战大盘与构筑器场景挂载与节点完整性测试
│   ├── test_story_flow.gd  # 《永恒之轮·萨卡篇》全流程事件链路剧情验证
│   └── self_play_simulation.gd # AI vs AI 双人自我演练规则实机走查脚本
└── docs/                   # 项目知识库与设计文档
    ├── design/             # 总设计文档 (GDD)
    ├── cards/              # 卡牌系列图鉴、资料库与公开卡查
    │   └── lookup/         # 独立只读网页卡查
    ├── worldview/          # 世界观、势力、角色百科与来源索引
    ├── rules/              # 项目规则稿、分版依据与待核项
    ├── architecture/       # 系统架构与模块设计
    └── workflow/           # 文档同步更新规范与自检清单
```

---

## 🚀 运行与验证

### 1. 运行核心规则引擎自动化测试 (Headless)
```bash
godot --headless -s tests/test_runner.gd
```
*涵盖：30 HP 终局判定、牌库摸空判负、防守区护卫强制拦截器、复杂属性法力门槛充抵、战斗反击击破进墓、出牌与充能频次限制、烈刃穿透打脸、长距狙击越障、怒帝双重攻击、卡组 50-60 卡自检、同名卡限3、`ES://` 便携卡组代码导入导出回环、持续魔法与阵型落场。实卡模块另有分组回归，见下方链接。*

### 2. 运行移动对战主场景 (Visual Duel Arena)

- [战场美术与布局](docs/design/duel_visuals.md) · [战斗场景](scenes/DuelArena.tscn) · [布局与控件](scenes/duel/) · [原卡背](assets/ui/back.png) · [实卡属性纹章](assets/duel/attributes.webp) · [属性导入](tools/import_duel_marks.gd) · [持续魔法位](scenes/duel/MagicZone.gd) · [手牌缩小采样](assets/duel/hand_card.gdshader) · [布局与触摸回归](tests/test_duel_layout.gd)

左侧查看生命、牌库和法力，中线标记行动方。右侧点墓地或移出计数、额外卡背、在场魔法可分别查看。点右栏插画放大，右上「菜单」可切换自动对手、构筑或返回主菜单。「设置 → 对局与操作 → 战场显示」可切换 45° 视角和伤害预估。

```bash
godot scenes/DuelArena.tscn
```
*支持拖拽出牌和点按选目标。绿框标出可攻击单位，青框标出选中的攻击者，橙框标出合法目标。可直击时点对手生命条或把攻击者拖到生命条上。*

### 3. 运行卡组构筑终端 (Deck Builder)
```bash
godot scenes/DeckBuilder.tscn
```
*支持全卡图鉴多维属性/卡类检索、主卡组/额外卡组编成、实时规则合法性自检、3套标准预设一键装配、`ES://` 便携代码复制与导入、本地 `user://decks/` 原子存盘与一键出战。*

- [M1 实卡图鉴与数据说明](docs/cards/m1/README.md) · [离线浏览](docs/cards/m1/M1.html)（已接入实卡练习局）

- [M1 规则核查](docs/rules/m1_audit.md) · [旧版内置卡文核查](docs/cards/builtin_audit.md)

- [C1 血族联动卡组说明书核对](docs/rules/c1_sources.md)（与 M1 分版记录）

- [玄武与灵魂武装](docs/rules/tcg_core_rules.md#玄武与灵魂武装) · [载具搭载](docs/rules/tcg_core_rules.md#载具搭载与现在女神) · [场上起动与现在女神](core/SoulArms.gd) · [召唤与改写回归](tests/test_xuanwu.gd)
- [实卡对局专项测试](docs/rules/priority_audit.md) · [战斗、时机、次数与封锁复测](tools/audit_priority_rules.gd) · [全卡表回合限制检查](tools/audit_turn_limits.gd) · [限定回合实卡结算](tests/test_turn_extras.gd)
- [保护、破坏与反击](tests/test_destruction_follow.gd) · [法力、免疫和变幻](tests/test_rule_interactions.gd) · [搭载与变幻](tests/test_vehicle_shift.gd) · [同名乘员与附属卡](tests/test_mounted_attachments.gd) · [阵型与战斗记录触控](tests/test_priority_ui.gd)
- [M1 卡面规则核对表](docs/rules/m1_reference.md) · [M8 星武装机图鉴](docs/cards/m8/README.md) · [浏览器检查](docs/cards/check_catalogs.py)
- [S12 迪亚比露项目试玩牌组与效果边界](docs/cards/s12/README.md) · [白皮书 1.22 起动规则核查](docs/rules/whitepaper_1.22_audit.md) · [卡牌效果回归](tests/test_s12.gd) · [真实鼠标起动与连锁目标走查](tests/test_s12_manual_ui.gd) · [AI 防守与回合交接走查](tests/test_lobby.gd) · [跨区触发回归](tests/test_cross_zone.gd) · [限定构筑回归](tests/test_deck_restriction.gd)

- [Godot 实卡练习局](docs/cards/print_play.md) · [启动脚本](启动游戏.sh) · [数据生成](tools/import_prints.py) · [实卡逻辑](core/PrintDuel.gd) · [对战测试](tests/test_print_duel.gd)
- [独立公开卡查](docs/cards/lookup/README.md) · [构建脚本](tools/build_card_lookup.py) · [免账号查询](https://homekey.top:8463/)

- [M1 多步魔法与区域选择](core/PrintSpells.gd) · [圣骸、先攻与移出测试](tests/test_m1_spells.gd)

- [CB-01 原种之影及实卡依据](docs/cards/alpha_art.md) · [鉴赏界面](scenes/ArtGallery.gd) · [循环动效](scenes/AlphaArt.gd) · [导出帧](tools/render_alpha.gd) · [对战主题](assets/ui/arena.tres)

- [执刃与神键资料核查](docs/worldview/alpha_sources.md)
- [世界观故事来源索引](docs/worldview/lore_source_archive.md)

- [战斗预估与操作说明](docs/cards/print_play.md) · [攻击选择回归测试](tests/test_attack_preview.gd)

- [阵型背景试看](docs/cards/print_play.md) · [半场背景](scenes/ArenaBackground.gd) · [切换测试](tests/test_field_art.gd)

- [主菜单与新绘牌匾](scenes/Home.gd) · [牌匾素材](assets/ui/menu-plaque.png) · [牌堆与计数](scenes/PileButton.gd) · [战位与攻防显示](scenes/BoardSlot.gd) · [界面测试](tests/test_lobby.gd) · [滚动及卡图测试](tests/test_catalog_scroll.gd) · [Web 构建](tools/build_web.sh) · [分发说明](docs/architecture/system_design.md)

- [PDF 清单](docs/cards/pdf_archive.json) · [扫描图按需加载](scenes/ScanArt.gd) · [攻防徽标](scenes/CombatBadge.gd) · [灵石与图鉴测试](tests/test_expansion.gd) · [AI 难度验证](tests/test_ai_levels.gd)

- [扩展实卡数据](data/cards/expansion.json) · [PDF 导入](tools/import_alpha.py) · [阿尔法及神键测试](tests/test_alpha.gd) · [主题效果](tests/test_theme_skills.gd) · [包装资料](docs/cards/pack_history.md) · [密语账号服务](tools/wheel/service.py) · [账号测试](tools/wheel/test_service.py) · [收藏重置测试](tests/test_album.gd)

- [瞬间响应](core/PrintResponse.gd) · [变幻](core/PrintShift.gd) · [响应实机测试](tests/test_response.gd) · [变幻测试](tests/test_shift.gd) · [变幻实卡诊断](tools/audit_shift_rules.gd) · [差异记录](docs/rules/shift.md) · [黄道与神键测试](tests/test_zodiac.gd) · [琉璃测试](tests/test_glass.gd) · [魔法补充测试](tests/test_more_spells.gd)
- [回合开始效果](core/TurnStartEffects.gd) · [同时点顺序测试](tests/test_turn_start.gd) · [抽牌前优先权测试](tests/test_turn_priority.gd) · [对局测试步骤](tests/TurnSteps.gd)
- [优先权与手牌调整界面](scenes/PriorityPanel.gd) · [回合结束和双向出牌测试](tests/test_turn_end.gd) · [自动让过与交战瞬间触屏测试](tests/test_auto_pass.gd) · [效果列表拖动与防误选测试](tests/test_effect_scroll.gd)
- [持续魔法叠牌](scenes/duel/MagicZone.gd) · [在场清单](scenes/duel/MagicList.gd) · [拖动与起动测试](tests/test_magic_fan.gd)
- [符文与堕天使规则、50+12 牌表](docs/rules/runes_and_angels.md) · [场上魔法](core/FieldMagic.gd) · [符文](core/PrintRunes.gd) · [额外放置](core/PrintAngels.gd) · [抽牌检索](core/PrintDraw.gd) · [武装组群](core/PrintArms.gd) · [牌组回归](tests/test_rune_deck.gd) · [触屏回归](tests/test_rune_ui.gd)
- [借刀杀人与大闹天宫](core/PrintP3.gd) · [盖放、攻击力与免疫测试](tests/test_p3_spells.gd)
- [LIFO 响应连锁](core/EffectChain.gd) · [连锁状态与优先权](core/GameState.gd) · [连锁及 AI 响应回归](tests/test_effect_chain.gd)

- [取景与卡底小字](docs/cards/print_play.md) · [取景组件](scenes/ArtFraming.gd) · [取景测试](tests/test_framing.gd) · [M1 系列效果](docs/rules/series.md) · [系列测试](tests/test_series.gd)
- [YGO Mobile、影之诗与 KARDS 界面参考](docs/design/ui_competitor_reference.md) · [PDF WebP 与色彩核查](docs/cards/m8/art_color_check.md) · [卡底小字审计](docs/cards/flavor_audit.md) · [PDF 圆角图导入](tools/pdf_card_art.py)
- [M8 昼夜行者卡文与待核项](docs/cards/m8/README.md) · [昼夜实装回归](tests/test_m8_day_night.gd)
- [M1–M14 卡池实装进度](docs/cards/m_series_progress.md) · [M1 连续批次回归](tests/test_m_series_step.gd)
- [统一单位伤害与受伤触发](core/DamageResolver.gd)
- [攻击拖拽、防守与启动回归](tests/test_combat_controls.gd) · [插画上角裁切](assets/ui/art_corners.gdshader)
- [开局调度、埋伏与灵石核对表](docs/rules/ambush_and_stones.md) · [盖放与翻开](core/PrintAmbush.gd) · [灵石起动](core/PrintStones.gd) · [起动命令](core/StoneAction.gd) · [旧版法力石起动](core/LegacyStoneActions.gd) · [灵石规则效果](core/StoneRules.gd) · [灵石进场](core/PrintStoneEntry.gd) · [灵石与结界](core/StoneAttachments.gd)
- [三国演义、关索与潜穴吞食](core/PrintExtraRules.gd) · [翻开时点与黄月英放置机械回归](tests/test_extra_flip.gd)
- [战区主动移动与效果移动](core/GameState.gd) · [双向移动与搭载回归](tests/test_zone_movement.gd)
- [生命之泉的发动与选位](core/DoubleDestiny.gd) · [命运之海操作说明](docs/cards/print_play.md#重新开局与二重命运) · [双方受伤与选位回归](tests/test_destiny_sea.gd)
- [三国战魂进场与替换](docs/rules/ambush_and_stones.md#三国战魂进场与替换) · [孙尚香与左慈](core/ThreeKingdomsExchange.gd) · [朱然检索与替换回归](tests/test_three_kingdoms_exchange.gd)
- [新旧对局规则](core/DuelRules.gd) · [起手与充能对照表](docs/rules/ambush_and_stones.md#起手与充能) · [设置与开局回归](tests/test_duel_rules.gd) · [额外法力石构筑与下费回归](tests/test_extra_stone_stock.gd) · [出战卡组与存档回归](tests/test_duel_deck.gd)
- [埋伏回归](tests/test_ambush.gd) · [起手与灵石回归](tests/test_opening_stones.gd) · [点选、触屏与响应走查](tests/test_feedback_ui.gd)
