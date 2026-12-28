# 《永恒之轮》（Eternal Samsara）项目代理与协作指令规范 (AGENTS.md)

本文件是本项目（《永恒之轮》数字化开发项目）中所有 AI Agent（包括 Antigravity、子代理及协作开发者）的**全局行为准则与项目元规范**。

---

## 1. 项目定位与核心愿景

本项目以中国早期经典国产原创集换式卡牌游戏（TCG）**《永恒之轮》（Eternal Samsara）**（千骐动漫/奥飞娱乐出品）及其官方剧情漫画《永恒之轮·萨卡篇》（周烈焚编剧、易飘扬主笔）为蓝本，进行现代化的**数字化重构与游戏开发**。

### 核心建设目标
1. **纯逻辑卡牌规则引擎（Core Rule Engine）**：解耦表现层，实现具备高鲁棒性、高确定性的状态机引擎，支持完整的法力门槛判定、防守区护卫强制拦截器与战斗序列。
2. **YGOPro 风格的跨端对战平台（Duel Platform）**：
   - **轻量即玩（Web-First）**：浏览器秒开、零安装门槛，手机与电脑跨端自适应。
   - **卡组构筑器（Deck Builder）**：支持全图鉴检索、属性/种类筛选、合法性自检与一键代码导入导出。
   - **自动化规则对局（Visual Duel Arena）**：自动门槛识别、合法出牌泛光、护卫拦截自动限制、战斗伤害结算与进墓。
   - **多样化对局模式**：本地双控沙盒、AI 试刀人机对弈、房间码/链接一键好友联机。
3. **首期目标（Godot 4 安卓触控端试作）**：
   - 基于 Godot 4.7（GDScript 2.0）快速实现移动端原型，涵盖安全区适配（刘海屏/打孔屏）、48dp+ 触控热区、手牌弧形贝塞尔布局、卡牌拖拽判定与独立战斗结算。

---

## 2. Godot 与移动卡牌 Skill 自动挂载指南 (Skills Protocol)

针对 Godot 4.7 项目中涉及的不同开发场景，Agent 必须自动加载并严格遵循以下位于 [`.agents/skills/`](.agents/skills) 的专属专业规范：

| 开发任务场景 | 强制参考 Skill 模块 | 核心工作规范与防坑要点 |
| :--- | :--- | :--- |
| **卡牌系统与连锁结算** | [`godot-genre-card-game`](.agents/skills/godot-genre-card-game/SKILL.md) / [`card-game`](.agents/skills/card-game/SKILL.md) | 严禁在 UI 脚本硬编码卡牌逻辑；卡牌效果统一采用 Callable/Command 的 LIFO 栈式结算；严禁卡牌瞬移（统一采用 `create_tween()` 补间链）；手牌使用 Curve2D 弧形排布；严禁在 `_process` 轮询攻防。 |
| **安卓/移动触控端适配** | [`godot-adapt-desktop-to-mobile`](.agents/skills/godot-adapt-desktop-to-mobile/SKILL.md) | 触摸事件使用 `InputEventScreenTouch`/`Drag` 替代鼠标；刘海屏调用 `DisplayServer.get_display_safe_area()`；触控按钮不低于 48dp 并避开手指遮挡；后台暂停降帧省电（`NOTIFICATION_APPLICATION_PAUSED`）。 |
| **GDScript 2.0 编写** | [`godot-gdscript`](.agents/skills/godot-gdscript/SKILL.md) | 必须启用全面静态类型（`:=` / `-> void`）；节点必须在 `@onready` 获取；暴露变量使用 `@export`；避免滥用 polling，统一使用 signal + await。 |
| **UI 界面与触控布局** | [`godot-ui-control`](.agents/skills/godot-ui-control/SKILL.md) | 采用 Container 节点体系，响应式 Anchor 锚点布局；分离 Theme 资源；避免硬编码绝对像素坐标。 |
| **卡牌数据与资源架构** | [`godot-resources`](.agents/skills/godot-resources/SKILL.md) | 卡牌定义派生自自定义 `Resource`；`_init()` 必须提供无参构造；数据与节点表现严格解耦。 |
| **解耦事件与战斗总线** | [`godot-signals-groups`](.agents/skills/godot-signals-groups/SKILL.md) | 跨模块通信使用 Global EventBus 单例信号解耦；严格避免深层 `get_parent().get_parent()` 强耦合调用。 |
| **安卓打包与 CLI 导出** | [`godot-export`](.agents/skills/godot-export/SKILL.md) | 配置 `export_presets.cfg`，支持安卓 Debug/Release 签名与 CLI 自动化无头导出。 |
| **卡组持久化存储** | [`save-systems`](.agents/skills/save-systems/SKILL.md) | 导出运行时必须读写 `user://` 目录，严禁在运行时向 `res://` 写入存档或自定义卡组。 |
| **音效与打击反馈** | [`godot-audio`](.agents/skills/godot-audio/SKILL.md) | 音频总线分流（BGM / SFX / Voice），出牌、重击、被击破打击音效及触觉振动反馈。 |

## 3. 核心资料速查索引（Knowledge Base）

- [战场美术与布局](docs/design/duel_visuals.md) · [战斗场景](scenes/DuelArena.tscn) · [布局与控件](scenes/duel/) · [原卡背](assets/ui/back.png) · [实卡属性纹章](assets/duel/attributes.webp) · [属性导入](tools/import_duel_marks.gd) · [持续魔法位](scenes/duel/MagicZone.gd) · [手牌缩小采样](assets/duel/hand_card.gdshader) · [布局与触摸回归](tests/test_duel_layout.gd)

所有代理在进行功能实现或设计时，必须以官方世界观与规则设定为准：

| 领域 | 核心内容提要 | 详尽参考文档 |
| :--- | :--- | :--- |
| **总设计文档 (GDD)** | 项目愿景、玩法规则、系统架构、移动端触控人体工学与路线图总览。 | [`docs/design/gdd_master.md`](docs/design/gdd_master.md) |
| **世界观设定与来源** | 映界（不稳定平行时空）、永恒之轮（因果主宰）、三大逆行者（圣童·宙、怒帝李玄飞、徘徊之菲朵拉）、三大势力（希望圣域、坏灭、峰渊古境）、反抗军鬼莲小队（萨卡、乌玛、钢多、伊娃）、上古圣骸兵装（亚火、不破）。正史来源、证据级别、缺口及 S12 迪亚比露材料见来源索引。 | [`docs/worldview/lore_and_factions.md`](docs/worldview/lore_and_factions.md) · [`docs/worldview/lore_source_archive.md`](docs/worldview/lore_source_archive.md) |
| **TCG 对战规则** | 胜负条件（累计 30 点伤害或牌库摸空）、卡组构筑（50-60 张，同名卡最多 3 张）、六大属性（红/蓝/绿/黄/白/紫）+ 无属性（黑）、法力门槛系统（非消耗制）、双层战场机制（3 格攻击区 + 3 格防守区，防守区护卫锁敌屏障）、四大卡牌类别（战魂、载具、魔法、阵型）、行动阶段内嵌独立战斗子流程。原始规则资料与来源状态见 [`docs/rules/source_archive.md`](docs/rules/source_archive.md)。 | [`docs/rules/tcg_core_rules.md`](docs/rules/tcg_core_rules.md) |
| **卡牌图鉴与编码** | G1 核心卡池（80卡基盘）、战魂/载具/魔法/阵型/法力石数值、技能效果、卡图占位规范。 | [`docs/cards/card_pool_g1.md`](docs/cards/card_pool_g1.md) / [`docs/cards/series_overview.md`](docs/cards/series_overview.md) |
| **系统架构规划** | 规则引擎分层、游戏控制器、状态数据模型（GameState/BoardState）、防守区强制拦截器、状态机转换协议。 | [`docs/architecture/system_design.md`](docs/architecture/system_design.md) |
| **文档同步规范** | 文档驱动开发（Living Docs）、同步原子提交原则、变更自检清单。 | [`docs/workflow/doc_sync_protocol.md`](docs/workflow/doc_sync_protocol.md) |

---

## 4. Agent 核心执行铁律（Absolute Operational Rules）

### 铁律一：文档同步更新铁律（Living Docs Protocol，最高优先级）
**代码与文档必须严格保持原子同步，严禁“先写代码、文档滞后”！**
1. **规则与数值变动**：凡修改战斗公式、区域逻辑、伤害判定或卡牌数值，必须在同一会话中同步更新 [`docs/rules/tcg_core_rules.md`](docs/rules/tcg_core_rules.md) 或相关数据文档。
2. **架构与模块变动**：凡调整目录结构、重构核心接口、变更状态机定义，必须同步更新 [`docs/architecture/system_design.md`](docs/architecture/system_design.md)。
3. **世界观与内容变动**：凡涉及剧情战役、新阵营设定或新人物，必须同步更新 [`docs/worldview/lore_and_factions.md`](docs/worldview/lore_and_factions.md)。
4. **根文件索引一致性**：保持本文件（`AGENTS.md`）和 `README.md` 的架构索引与实际工程文件结构 100% 一致。

### 铁律二：规则保真度与逻辑严密性（Rule Fidelity）

> 官方依据优先。按版本核对规则书、对应编号实卡及适用的官方勘误和裁定。项目约定、旧测试与转载不能代替官方裁定，有冲突时标明待核。

1. **防守区护卫机制不可妥协**：只要防守区存在单位，绝对禁止直接攻击敌方玩家，绝对禁止直接攻击敌方攻击区单位！
2. **法力门槛机制判定**：法力石提供的是“门槛”而非“消耗点数”，出牌不扣减法力石存量，黑色法力可用任意属性充抵。
3. **出牌频率限制**：每回合限放置 1 张法力石，每回合手牌限部署 1 张战魂。
4. **单次攻击独立战斗流程**：每只战魂/载具每回合限攻击 1 次，攻击后立即结算并返回行动阶段。

### 铁律三：验证驱动与自检闭环（Test-Driven Verification）
任何规则引擎的实现或重构必须编写配套的单元测试用例，覆盖：
- 胜负判定（生命值归零、抽空牌库）。
- 防守区护卫阻截生效与失效场景。
- 复杂属性法力门槛匹配场景。
- 战斗反击与单位击破进墓地流程。

---

## 5. 任务交付自检清单（Pre-Completion Checklist）

在宣告任务完成并向用户汇报前，Agent 必须对照本清单完成逐项确认：
- [ ] 1. 代码或逻辑变动是否已经过真实测试与执行验证？
- [ ] 2. 游戏规则逻辑是否完全符合《永恒之轮》标准规则？
- [ ] 3. 对应修改是否已同步沉淀至 `docs/` 对应文档？
- [ ] 4. 本文件 `AGENTS.md` 与根目录文档是否准确反映了最新状态？

- [M1 实卡图鉴与数据说明](docs/cards/m1/README.md) · [离线浏览](docs/cards/m1/M1.html)（已接入实卡练习局）

- [M1 规则核查](docs/rules/m1_audit.md) · [旧版内置卡文核查](docs/cards/builtin_audit.md)

- [C1 血族联动卡组说明书核对](docs/rules/c1_sources.md)（与 M1 分版记录）

- [玄武与灵魂武装](docs/rules/tcg_core_rules.md#玄武与灵魂武装) · [载具搭载](docs/rules/tcg_core_rules.md#载具搭载与现在女神) · [场上起动与现在女神](core/SoulArms.gd) · [召唤与改写回归](tests/test_xuanwu.gd)
- [实卡对局专项测试](docs/rules/priority_audit.md) · [战斗、时机、次数与封锁复测](tools/audit_priority_rules.gd) · [全卡表回合限制检查](tools/audit_turn_limits.gd) · [限定回合实卡结算](tests/test_turn_extras.gd)
- [保护、破坏与反击](tests/test_destruction_follow.gd) · [法力、免疫和变幻](tests/test_rule_interactions.gd) · [搭载与变幻](tests/test_vehicle_shift.gd) · [同名乘员与附属卡](tests/test_mounted_attachments.gd) · [阵型与战斗记录触控](tests/test_priority_ui.gd)
- [M1 卡面规则核对表](docs/rules/m1_reference.md) · [M8 星武装机图鉴](docs/cards/m8/README.md) · [浏览器检查](docs/cards/check_catalogs.py)

- [Godot 实卡练习局](docs/cards/print_play.md) · [启动脚本](启动游戏.sh) · [数据生成](tools/import_prints.py) · [实卡逻辑](core/PrintDuel.gd) · [对战测试](tests/test_print_duel.gd)
- [起手换牌界面](scenes/OpeningHand.gd) · [换牌与回合状态](core/GameState.gd) · [开局回归测试](tests/test_opening_hand.gd)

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
- [S12 迪亚比露项目试玩牌组与效果边界](docs/cards/s12/README.md) · [规则白皮书 1.22 核对](docs/rules/whitepaper_1.22_audit.md) · [卡牌效果回归](tests/test_s12.gd) · [S12 手动起动与连锁界面走查](tests/test_s12_manual_ui.gd) · [AI 防守与回合交接走查](tests/test_lobby.gd) · [跨区触发回归](tests/test_cross_zone.gd) · [限定构筑回归](tests/test_deck_restriction.gd) · [世界观故事来源索引](docs/worldview/lore_source_archive.md)
- [统一单位伤害与受伤触发](core/DamageResolver.gd)
- [攻击拖拽、防守与启动回归](tests/test_combat_controls.gd) · [插画上角裁切](assets/ui/art_corners.gdshader)
- [独立公开卡查](docs/cards/lookup/README.md) · [静态查询页](docs/cards/lookup/index.html) · [数据与压缩图片构建](tools/build_card_lookup.py) · [Nginx 端口配置](docs/cards/lookup/nginx.conf) · [项目交接](HANDOFF.md)
- [AI 预组库页面](scenes/AIPresets.gd) · [AI 预组数据](data/cards/ai_presets.json) · [预组生成脚本](tools/build_ai_presets.py) · [预组与命名回归测试](tests/test_ai_presets.gd)
- [开局调度、埋伏与灵石核对表](docs/rules/ambush_and_stones.md) · [盖放与翻开](core/PrintAmbush.gd) · [灵石起动](core/PrintStones.gd) · [起动命令](core/StoneAction.gd) · [旧版法力石起动](core/LegacyStoneActions.gd) · [灵石规则效果](core/StoneRules.gd) · [灵石进场](core/PrintStoneEntry.gd) · [灵石与结界](core/StoneAttachments.gd)
- [三国演义、关索与潜穴吞食](core/PrintExtraRules.gd) · [翻开时点与黄月英放置机械回归](tests/test_extra_flip.gd)
- [战区主动移动与效果移动](core/GameState.gd) · [双向移动与搭载回归](tests/test_zone_movement.gd)
- [生命之泉的发动与选位](core/DoubleDestiny.gd) · [命运之海操作说明](docs/cards/print_play.md#重新开局与二重命运) · [双方受伤与选位回归](tests/test_destiny_sea.gd)
- [三国战魂进场与替换](docs/rules/ambush_and_stones.md#三国战魂进场与替换) · [孙尚香与左慈](core/ThreeKingdomsExchange.gd) · [朱然检索与替换回归](tests/test_three_kingdoms_exchange.gd)
- [新旧对局规则](core/DuelRules.gd) · [起手与充能对照表](docs/rules/ambush_and_stones.md#起手与充能) · [设置与开局回归](tests/test_duel_rules.gd) · [额外法力石构筑与下费回归](tests/test_extra_stone_stock.gd) · [出战卡组与存档回归](tests/test_duel_deck.gd)
- [埋伏回归](tests/test_ambush.gd) · [起手与灵石回归](tests/test_opening_stones.gd) · [点选、触屏与响应走查](tests/test_feedback_ui.gd)
- [重新开局与二重命运](docs/cards/print_play.md) · [重开回归](tests/test_restart.gd) · [二重命运规则](core/DoubleDestiny.gd) · [进场与手牌回归](tests/test_double_destiny.gd) · [命运之海](tests/test_vehicle_arm_destiny.gd)
- [幻典战灵及谴责](docs/rules/fantasy.md) · [128 个编号核对](docs/rules/fantasy_cases.md) · [结算回归](tests/test_condemn.gd) · [战场操作回归](tests/test_fantasy_ui.gd)
