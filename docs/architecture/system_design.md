# 《永恒之轮》数字化规则引擎与对战平台架构方案（YGO 风格）

## 一、 产品定位与核心目标（Product Vision）

本项目目标是打造一个类似 **YGOPro / Master Duel / DuelingBook** 的《永恒之轮》线上对战与集换平台，核心理念是 **“轻量免装、点击即玩、高保真自动裁定、全平台畅享”**：

1. **Web-First 零门槛即玩**：
   * 采用现代化响应式 Web 技术栈（支持 PWA），电脑端与手机端浏览器无需下载几个 G 的客户端，点击链接即可开局。
   * 支持通过分享房间链接 / 房间码快速邀请好友对战。
2. **自动化规则裁定系统（Auto-Arbitration Engine）**：
   * 类似 YGOPro / YGOMobile，由核心规则引擎进行 100% 自动合法性检验、防守区护卫拦截、门槛检测、战斗数值比对、亡语与击破进墓结算，避免繁重的玩家手动裁定争执。
3. **全套周边配套工具**：
   * **卡组构筑器（Deck Builder）**：支持全卡图鉴检索、属性/种类多维筛选、合法性自检、卡组代码一键导入导出。
   * **单人沙盒演练与人机对弈（Sandbox & AI Bot）**：单人可双控自测卡组，或与基础 AI 进行试刀练习。
   * **对局回放系统（Replay System）**：操作全时序记录，支持复盘、暂停、回放与分享。

---

## 二、 总体系统拓扑

```
+-------------------------------------------------------------------------+
|                  客户端表现层 (Presentation - Web PWA)                  |
|  +--------------------+  +--------------------+  +-------------------+  |
|  | 卡组构筑器 (Deck)  |  | 对战场地 (Arena)   |  | 大厅/房间 (Lobby) |  |
|  | - 卡图筛选/检索    |  | - 双层棋盘/护卫特效|  | - 链接分享/联机   |  |
|  | - 代码导入导出     |  | - 行动提示/阶段流转|  | - 观战/回放播放器 |  |
|  +--------------------+  +--------------------+  +-------------------+  |
+-------------------------------------------------------------------------+
                                    |
          +-------------------------+-------------------------+
          | (本地模式：单人/AI/沙盒)                           | (联机模式：房间P2P/中继)
          v                                                   v
+-----------------------------------+             +-----------------------+
|  本地引擎实例 (Local Core Engine) |             | 联机房间/中继服务器   |
|  - 纯 TypeScript 无头状态机       |             | (WebSocket/WebRTC)    |
+-----------------------------------+             +-----------------------+
          |                                                   |
          +-------------------------+-------------------------+
                                    | 状态同步 (Action/State Diff)
                                    v
+-------------------------------------------------------------------------+
|                    核心规则引擎 (Eternal Rule Core)                      |
|  +---------------------------+  +------------------------------------+  |
|  | 动作验证器 (Action Guard)  |  | 状态机调度器 (Phase & Turn FSM)    |  |
|  | - 法力门槛判定器          |  | - 抽牌/主行动/战斗子流程/结束流程  |  |
|  | - 防守区强制拦截拦截器    |  +------------------------------------+  |
|  | - 出牌频次/攻击次数检验   |  | 战斗结算器 (Combat Resolver)       |  |
|  +---------------------------+  | - 单位对撞/生命点数扣减/击破进墓   |  |
|  +---------------------------+  +------------------------------------+  |
|  | 确定性随机数与快照 (Seed) |  | 事件总线 (Core EventBus)           |  |
|  +---------------------------+  +------------------------------------+  |
+-------------------------------------------------------------------------+
                                    |
                                    v
+-------------------------------------------------------------------------+
|                     底层数据层 (Data & Card Registry)                   |
|  - GameState (Players[2], 30 HP, Hands, Decks, Graveyards, ManaZones)   |
|  - BoardState (AttackZones[3], DefenseZones[3], MagicZone)              |
|  - CardDatabase (战魂、载具、魔法、阵型、法力石结构化元数据)            |
+-------------------------------------------------------------------------+
```

---

## 三、 核心平台功能模块规划

### 1. 卡组构筑器（Deck Builder）
* **展示与检索**：
  * 属性筛选：红（火）、蓝（水）、绿（风）、黄（地）、白（光）、紫（暗）、黑（无）。
  * 类别筛选：战魂、载具、魔法（非持续/持续）、阵型。
  * 费用与数值区间：按法力总门槛、特定属性需求、攻防数值排序检索。
* **卡组校验与保存**：
  * 主卡组数量检查（50 ～ 60 张）。
  * 同名卡上限检查（≤ 3 张）。
  * 额外卡组检查（法力石配置）。
  * 一键导出为标准 JSON 字符串或 Base64 短码，支持跨设备无缝复制粘贴分享。

### 2. 交互式对战棋盘（Duel Arena）
* **战场布局呈现**：
  * 双方清晰的“前线攻击区（3 格）”与“后方防守区（3 格）”。
  * 玩家状态栏：生命值（实卡练习局以数字显示，初始 30 HP）、法力区（当前各属性激活法力石一览）、手牌与墓地槽位。
* **智能交互提示（智能高亮）**：
  * **出牌提示**：当前法力石满足门槛的手牌自动泛光提示可打出。
  * **目标拦截高亮**：发起攻击时，若敌方防守区有单位，系统**强制锁定并高亮防守区合法目标**，置灰非法直接攻击路线，让规则直观呈现在视觉交互中。
  * **阶段流转按钮**：一键切换“行动 ➔ 战斗 ➔ 回合结束”，流畅无歧义。

### 3. 联机与对弈生态（Multiplayer & Game Modes）
* **双人沙盒（Hotseat Sandbox）**：同一屏幕下由单人轮流操作双方，用于测试新卡组连击与规则探索。
* **人机试炼（AI Bot Duel）**：内置基于状态评估的基础 AI，能自动充能法力、下怪、阻挡与攻击，适合新手上手。
* **快速联机（Room / P2P Netplay）**：
  * 创建房间即生成分享链接（如 `https://domain/#/duel/room-xyz`）。
  * 两人接入后自动启动对决，状态增量同步，断线重连。

---

## 四、 技术选型与双轨推进路线

项目采取 **“Godot 4 安卓端原型试作先行 ➔ 跨端对战平台演进”** 的双轨方案：

### 1. 首期试作：Godot 4.7 安卓移动版（Mobile Touch Prototype）
* **引擎版本**：本地已安装 Godot 4.7.2（GDScript 2.0 纯静态类型）。
* **移动端核心特性**：
  * **触控与手势**：使用 `InputEventScreenTouch` 与 `InputEventScreenDrag` 处理卡牌拖曳与目标吸附。
  * **安全区自适应**：调用 `DisplayServer.get_display_safe_area()` 自适应全面屏、刘海屏与打孔屏。
  * **触控热区与遮挡规避**：卡牌与操作按钮严格遵守 48dp+ 最小触控标准，重要状态数值置于手指触点上方。
  * **卡牌弧形排布与补间动画**：手牌依托 `Curve2D` 贝塞尔弧线排布，牌堆出牌/送墓采用 `create_tween()` 连续补间。
  * **资源驱动架构**：卡牌数据派生自 `Resource`，UI 采用响应式信号绑定。
  * **卡组管理与构筑器体系**：`core/DeckManager.gd` 负责 50-60 卡合法性判定、同名卡上限自检、`ES://` 便携代码 Base64 导入导出、以及 `user://decks/` 原子安全持久化存盘；表现层 `scenes/DeckBuilder.tscn` 提供七色属性与卡类多维过滤网格、检视器以及一键出战能力。

### 2. 长远演进：跨端自动化对战网络（YGOPro 风格）
* **规则内核解耦**：状态机、动作合法性检验器（ActionValidator）、战斗结算器（CombatResolver，含穿透、长距狙击、霸道连击）保持与渲染解耦，未来可直接输出多端（Android APK / Web PWA / 独立桌面端）。


## M1 离线资料

[图鉴及构建脚本](../cards/m1/README.md)从 cards.json 与实卡原图生成独立 HTML 和 CSV，不读写游戏状态，不依赖 CardDatabase，不改变原有卡牌 ID。

### 分系列图鉴更新

M1 与 M8 使用 docs/cards/m1/build.py 读取对应系列目录的 cards.json、template.html 和用户指定 PDF，校验 SHA256，输出单文件图鉴。M1 同步导出 CSV。docs/cards/check_catalogs.py 在浏览器中校验卡文、索引、解码和筛选。离线生成后供游戏导入。

## 独立公开卡查

docs/cards/lookup/ 与 tools/build_card_lookup.py 生成独立静态查卡页，不依赖 Godot 规则引擎、账号服务或玩家存档。公开入口为 https://homekey.top:8463/，Nginx 只允许 GET/HEAD。卡牌索引包含 270 条结构化牌文及 WebP 卡图；扫描档案索引包含 2,041 个 PDF 编号、机器 OCR 文本及单独的历史索引词。`data/cards/terms.json` 是检索提示，不作为 OCR 文本；RapidOCR 为 2,033 张识别到中文内容，8 张纯插画扫描仅检测到编号或插画小字，3 张扫描有少量人工修正，其他 OCR 仍未逐字校对。扫描图通过 Nginx /archive/ 映射到服务器已部署的 WebP 目录，不重复复制 144 MiB 扫描图。详情面板固定在结果旁边，完整卡图按比例显示并可在新标签页打开，搜索、筛选和结果列表可继续操作。M8 未完整转录卡面以单独的未校 OCR 文本辅助搜索和阅读，不作为正式裁定文本。

## 三国战魂进场与替换

[ThreeKingdomsExchange](../../core/ThreeKingdomsExchange.gd) 在明置进场时登记 `sun_exchange`，轮到该事件才查询手牌和墓地。朱然的检索、展示和洗牌先完成。每次选择仅消费当前事件，结算时复核来源、法力石序号与卡牌。符合条件的其他副本继续询问。替换沿用法力区位置和序号，`GameState.meets_mana` 校验时为水属性要求预留法力，其余可兼作风属性。

左慈通过 `StoneRules.Command` 立即结算，使用 `PrintStones.replace_print` 保留单位实例。明置接入进场队列，盖放沿用埋伏清理。场上禁入名单由原有回合交接流程清除。[两座位与触屏测试](../../tests/test_three_kingdoms_exchange.gd)覆盖从左慈到朱然检索再到孙尚香替换的完整过程。激活菜单先收集通用武装操作，再加入左慈的立即替换。风水复合门槛通过 `mana_count` 传入需预留的水属性数量。

## Godot 实卡练习局

[DuelRules](../../core/DuelRules.gd) 统一定义每套规则的起手数、先手首抽、上限和法力来源。设置沿用 `mana_rule_mode` 标识。默认值由 `DuelRules.DEFAULT_MODE` 统一指定。首次开局、恢复默认、无效设置和旧版的跟随规则（起手为 0）均使用新规则。旧存档曾单独指定 5 张或 7 张时，分别迁移到新规则或旧规则，原自由练习保留。新版保存的明确选择在重启后继续生效。每次开局由 `DuelArena` 读取设置，`GameState` 在发牌后锁定本局选择。对局中更改设置只影响下一局。[切换回归](../../tests/test_duel_rules.gd) 检查两个版本的结算和操作。

主页开局通过一次性的 `home_duel_deck` 传递当前显示的卡组名。对战场景读取后清除该值。确认重开或对局结束后直接重开时，重载前再次传入本局卡组名（空串表示默认预组）。取消重开不会传递名称。新场景从原清单恢复主卡组和额外卡组。构筑器和预组直接出战沿用 `__active_duel_deck__`。选石时按己方额外卡组中的实体卡分组显示余量，`GameState` 在宣言、入链和放置时核对所选卡的副本，成功时移除一张。详见[构筑与下费回归](../../tests/test_extra_stone_stock.gd)。

`DeckManager.is_playable_save` 在大厅和对局入口复用构筑器的三份清单校验。存档接口接收卡组名，扩展名只在枚举磁盘文件时去掉一次，`A` 和 `A.json` 各自保存、加载、改名和删除。大厅和构筑器共用 `resolve_saved_deck_name` 确定出战存档。管理页改名时同步当前出战名称。双下划线开头的名称留给内部使用。「直接开战」写入带备牌的临时清单，保留大厅选择。AI 预组点「设为出战并开战」成功后更新当前出战名称，单独收藏预组不改选择。

发牌后，`GameState.deal_opening_hands` 进入 `OPENING` 阶段。`opening_player_id` 记录待确认玩家，`choose_opening_hand` 校验顺序并执行整手洗回和等量抽牌。回合与响应优先权在双方确认前保持关闭。`scenes/OpeningHand.gd` 负责预览、选择和同设备交接，`DuelArena` 将决定传给规则引擎。人机对战中，`BattleAI.wants_opening_redraw` 只读取自己的起手牌，在缺少三费以内可部署的战魂或载具时重抽。回归命令为 `godot --headless -s tests/test_opening_hand.gd`。

双方确认和每次换回合都进入 `GameState.start_turn()`。`TURN_START` 是抽牌阶段内的自由时机。`TurnStartEffects` 仅在开始时收集一次待选效果，最后一个选择完成后才向回合玩家开放优先权。`PrintResponse` 对双方按来源区域、门槛、次数和时机生成候选。规则动作直接处理并清除连续让过记录。连锁结算后只重开窗口，不再重置回合。空连锁上两次有效让过才进入 `DRAW`，检查首回合豁免与抽空判负后转入 `ACTION`。

`GameState.next_turn()` 从行动阶段进入 `END`。人机和手动交接都经 `DuelArena._play_end_phase()`。两处自由时机共用 [PriorityPanel](../../scenes/PriorityPanel.gd)，候选来自实际持权方。选择卡牌后进入原有效果选择器，取消不让过。只有 `pass_response_priority()` 在空连锁上收到双方连续让过时才启动对应的抽牌或结束处理。每次连锁结算重新开放原时机。

[对局控制器](../../scenes/DuelArena.gd)在每次交接时读取实卡对局的 `auto_pass_empty` 偏好，默认开启。对人类玩家同时查询 `PrintResponse.options` 和 `activated_effect_options`，用同一份结果判断是否显示响应条并填充选项。两者都为空时可直接调用 `pass_response_priority()`，继续原有连锁和阶段处理。AI 仍走自己的决策。

响应条与对局菜单共用 `GameSettings`，由 `settings_changed` 同步。空窗口中切换为开启时，响应条通过 `selected` 返回，控制器重新检查持权方和候选。在菜单或设置中切换时，等弹窗关闭再继续。触发顺序、结算选项和手牌调整独立处理。

`_finish_turn_end()` 按持有者处理回合结束抽牌、场上对象及灵石。若在此时触发离场效果，停在 `END_EFFECTS` 等待选择。`complete_end_effects()` 再清除临时状态。超过上限时进入 `HAND_ADJUST`，由 `adjust_hand()` 移动指定牌。之后 `_advance_turn()` 移交回合。响应循环在阶段切换时退出，下一回合的优先权由新窗口处理。用 `godot --headless -s tests/test_turn_end.gd` 验证。

`DuelArena._show_turn_start` 在 AI 行动前也等待玩家响应。剧情固定演示自动让过，测试用 `TurnSteps` 模拟确认和让过。运行 `godot --headless -s tests/test_turn_start.gd` 检查双方时序、触发和鼠标操作。

从根目录执行 `python tools/import_prints.py`，逐条对照两套 HTML 和 JSON，保留 assets/prints 下旧 JPEG 作回退，并用 `tools/pdf_card_art.py` 从 V4 PDF 提取透明圆角 WebP。M8 数值表与 S·E·R·S 限定维护在导入脚本。CardDatabase 对有 PDF WebP 的卡优先选 WebP，其余回退到 JPG。重建后用 Godot 重新导入资源；Web 导出把 WebP 降至 600 像素、质量 0.58，并在构建副本中排除对应重复 JPG。当前 Godot 4.7 Web 冷载为 27.84 MB，低于 30 MB 首次下载目标。CardDatabase 按系列编号注册 CardData，保留旧 EL-G1。DeckManager 负责预设、同名计数及存档。GameState.print_mode 区分实卡练习局，stones 保存法力石身份，mana_zone 供旧门槛校验使用。PrintDuel 为 DuelArena 与 BattleAI 提供部署、起动、目标选项与施法，选项绑定 Callable；EffectChain 由 GameState 保存优先权、待结算项和当前效果控制者。双方连续让过后按 LIFO 结算，在效果结算期间禁止插入新连锁项。BoardSlot 和 CardView 读取同一 art_path。运行 `tests/test_print_duel.gd`、`tests/test_effect_chain.gd` 检查基础对战和连锁状态。详见[实卡操作](../cards/print_play.md)。

### P3 魔法的宣告和结算

[PrintP3](../../core/PrintP3.gd) 供手牌菜单、优先权面板和 AI 共用。两张牌优先使用专用逻辑，即使没有合法选项也不回退到编译指令或通用文本解析。手牌入链时移出一个副本，结算使用 `has_spell_source` 和 `consume_play_source`，失效时由 `complete_chain_card` 单次送墓。

卡表只将独立、无条件的「此卡免疫对方卡牌效果」自动效果解析为常驻免疫。借刀杀人按对方的身份检查效果许可。大闹天宫用 `DamageResolver.hit` 禁止转移和防止，保留受伤触发，批量计算后再处理破坏离场。

### M1 目标选择与区域移动

DuelArena 的目标弹窗、详情栏、牌堆和对应的动作列表与 EffectOrder、PriorityPanel 共用 [TouchChoices](../../scenes/TouchChoices.gd) 的滚动处理。按钮把拖动交给父列表，按下时记录位置与偏移。沿列表方向移动达到 12 个逻辑像素后滚动，忽略触屏派生的鼠标事件。拖回原位或系统取消均拦截本次选择。下一次轻点与键盘选择独立处理。[回归测试](../../tests/test_effect_scroll.gd)通过视口输入验证滚动和最终结算。

core/PrintSpells.gd 提供菜单式施法和合法性校验。PrintDuel.resolve 以 Callable 结算，可返回下一组必选项供人机共用。DuelArena 呈现卡面、目标及区域浏览。手动起动在进入效果选择前清空攻击选择；保留的详情栏按卡牌实际所在区域恢复，避免手牌变幻落场后仍显示旧区域操作。详情操作区锚定面板底部，保证小屏也能看到合法起动按钮。AI 行动阻挡层设在 z20，防守响应、效果选项和瞬间响应分别绘制在其上层；AI 交接回归实际等待手动防守并处理 M1-03 受伤触发后确认恢复操作。GameState.leave_field 负责战斗、伤害、换装、回手和回卡组的离场替代；GameState.move_unit 负责攻防区效果移动并记录 M1-59～62 触发。单位伤害经过 `DamageResolver.gd`；受伤触发以及 M1-34～37、M1-59～62 离场/移动触发先入 GameState 队列，再由界面向人类玩家提供选择、由 AI 自动处理。M1-44 的己方木灵魔法送墓触发通过 `send_magic_to_grave` 排队。stones 保存法力石实体，mana_zone 保存对应属性；M1-38、44、47 同步更新两者。UnitInstance 保存临时 AP/DP 修正、临时防守、防区攻击许可和攻击上限；修正受压制时回滚，DP 回滚致死由调用方送墓；回合结束统一还原。M1-48 的三次攻击上限随回合清除。removed 与 graveyard 分开，exile_on_leave、temporary_first_strike、temporary_ap_bonus、temporary_dp_bonus、temporary_defense、temporary_attack_from_defense、temporary_max_attacks_per_turn 和 temporary_piercing 在结束阶段清理。M1 顺序批次回归在 `tests/test_m_series_step.gd`，连续效果测试在 `tests/test_series.gd`。S12 手动点击流程见 `tests/test_s12_manual_ui.gd`。tests/test_m1_spells.gd 在固定局面调用真实场景按钮，图形模式下截图写入 user://。测试请使用独立 XDG_DATA_HOME。

M8-07、08、69、72 的昼夜行者规则由 PrintDuel 和 PrintSpells 分步执行：起动能力按每条效果分别计次，持续魔法支持部署、变幻和检索，M8-08 通过进场候选完成放置与抽牌。DeckManager 在主卡组拥有足够数量的对应战魂时执行限定特征检查；当前卡池不全时发出提示并暂缓判定。S·E·R·S 限制需待 M8 底部特征完整转录后启用。测试见 `tests/test_m8_day_night.gd`。

### 对战与异画界面

`DuelArena` 和 `ArenaBackground` 沿用 `assets/ui/arena.tres` 主题与 `assets/ui/table.gdshader` 桌布。对手手牌只传公开张数。`BoardSlot` 横排显示公开单位，按实卡位置排列属性与当前攻防。卡组列表由滚动与布局信号驱动可视区图像装载。ArtGallery 在场景内展示实卡对照和 AlphaArt，使用 assets/alternate/pond.gdshader 与补间时间控制循环，关闭后释放。详见[CB-01 异画说明](../cards/alpha_art.md)。

战斗预估由 `CombatResolver.preview_attack` 只读调用攻击合法性判定并计算交锋伤害。正式攻击重新调用同一方法，成功后才记录攻击、扣除防御及执行离场。

正式交战在登记攻击者和目标后，沿用战斗专属效果和灵石检查，同时由 `PrintResponse.has_combat_instant` 复用响应菜单的 `options`，检查双方的瞬间手牌。同步查询只临时指定响应方，返回前恢复，不移交优先权、不入链、不累计让过。存在合法响应时由 `begin_priority_window` 交给回合玩家，再按人机或自动让过设置处理。连锁结束后由 `resume_combat` 复核目标。

阵型背景由 DuelArena 在两翼刷新时读取 formation_slot，实际阵型优先于本地试看。ArenaBackground 按双方独立补间显示横版卡图，重开清空。试看不写入 GameState。

### 启动与 Web 分发
Home.tscn 是入口。Home.gd 用 SceneTree 的 auto_rival 元数据传递练习选项。DuelArena 按 ActionValidator 结果标绿，按独立区域列出牌堆。`PileButton.gd` 分别绘制墓地、移出的数字入口和带卡背的牌库、额外卡组入口。CardView 只调整抬起层级，曲线位置在容器排序时更新。

在独立空目录准备 Godot 4.7 stable 官方导出模板 web_nothreads_release.zip 重命名为 web.zip，Google Fonts ofl/notosanssc 的可变字体重命名为 noto.ttf，附 OFL.txt。目录下创建 venv 并安装 fonttools。在工程根执行 bash tools/build_web.sh 绝对路径。工程副本使用兼容渲染、680 像素上限、有损 0.65 及中文字体子集，保留源图。部署只取 out 下的 *.gz、*.png、index.html、*worklet.js、OFL.txt，服务器必须支持 gzip_static always 和 gunzip on，并配置 application/wasm。未压缩的 JS、PCK、WASM 无需上传。浏览器清除站点数据可能删除本地存档。

### PDF 图鉴和动画分步
tools/import_pdf_archive.py 用 PyMuPDF 从指定 V4 目录生成 JPEG 中间预览、卡号清单及 docs/cards/pdf_archive.json。依次运行 Godot 脚本 tools/archive_import.gd 与 python tools/finish_index.py，原件保持只读。archive/ 下 WebP 独立分发，Godot 忽略导入，Web 构建后另将 archive/*.webp 放到受保护的同名子目录。ScanArt 桌面直接解码，Web 按相对页面地址请求，最多保留 36 份最近纹理。terms.json 来自早期图鉴识别提示加个别 PDF 人工补录，不参与规则。主题是相关卡检索，含提及主题的效果，可能有误收、遗漏。扫描数据不注册进战斗卡库。

实卡模式共用 BattleAI.choose_attack / execute_attack，难度 0 顺序选合法目标，1 评估护卫交换，2 比较反击、斩杀与高威胁目标并调整危急防守。准备步骤仍批量处理。对战界面部署后播放移动补间，AI 每次攻击单独结算并等待动画。开包记录写入沿用本地 album.cfg。入口及测试见项目 README。

图鉴按 V4 PDF 文件名和 SHA-256 建索引，CB-01、CB-02 纳入按需加载。Web 请求失败最多重试两次，换卡后忽略旧响应。卡组列表在网格完成排版后再按可见区加载缩略图。卡图质量参数和首次下载体积检查见 tools/build_web.sh。

### 公开版与个人空间版

公开版由 tools/wheel/service.py 动态下发首页，Nginx 对游戏静态资源执行独立 session 校验。服务仅监听回环，独立动态用户，数据目录 /var/lib/wheel。账号匹配使用 scrypt 和服务端密钥，持久化随机档案 ID、收藏版本和会话摘要。跨站请求禁止写入，收藏更新带版本号和档案 ID，冲突提示刷新。仅收藏跨设备，套牌在浏览器按账号隔离。SQLite 备份使用 Backup API，服务密钥须同时安全保留。公开目录 /opt/wheel-auth/game 与私人目录 /opt/eternal-wheel 相互独立，公开更新不得复制私人存档。公开站点取消时先撤销 homekey-top.conf 中对 wheel-location.conf 的引用，检查 Nginx 后重载，再停 wheel.service，保留数据目录。

### 响应与替换

GameState.effect_chain 记录连锁项、优先权和当前结算者；`response_player` 反映当前持有优先权的玩家。PrintResponse 列出瞬间牌和当前优先权方可起动的场上效果。部署、施法和已接入的起动效果进入同一 LIFO 栈；两次连续让过触发结算，结算时目标菜单由原效果控制者完成，AI 控制的目标选择自动处理。DuelArena 在抽牌前、普通动作后、AI 攻击前和结束阶段窗口提供响应入口；规则式变幻继续走独立即时流程。未接入的自由时机仍不会自动弹出窗口。攻击目标在响应结束后重新检查，CombatResolver 在预估阶段计算溢出，结算复用预估值。

### 2026-12-22 取景和印刷文本

scenes/ArtFraming.gd 共用战位和背景裁切，data/cards/focus.json 采用高 190 的缩略图焦点值。战位及角色背景通常裁取卡面中央 62% 宽，避开左右上角类型与费用标；M8-01「轩辕星轮」战位取中央 66% 宽、56% 高的竖幅肖像，并用等比居中显示，展示完整头部与上身且不露角标，左右以低对比蓝灰渐层填充。用户微调仍按卡号和用途保存归一化左上角，并受安全范围约束，配置位于 user:// 下与牌组目录同级。单位行动状态不再给原画加灰蓝色调，使用 READY 边框表达可行动。CardDatabase 合并 data/cards/flavor_{m1,extra,prints}.json 到 CardData.flavor_text，规则沿用 effect_text。回归见 tests/test_framing.gd、tests/test_series.gd。


### 2026-12-22 攻击输入和防守

BoardSlot 负责选中，DuelArena 在根视图读取拖拽起点与落点，支持目标战位和对手生命值。CombatResolver.defense_candidates 将【防守】单位过滤到可成为目标的候选，DuelArena 通过选择面板接收玩家拦截决定。AI 对局将决定传回 CombatResolver，直接点选攻击也使用同一解析。单位起动的效果面板刷新时可传入 keep_attacker 保持选中。art_corners.gdshader 只装饰战位边角；战位和角色背景通常取卡面中央 62% 宽，M8-01 战位取 66% 宽、56% 高的竖幅并等比居中，横向限 17%–83%，两侧用蓝灰渐层衬底；横版阵型铺图取中央 75% 宽并避开左上角标。行动后保留原画颜色，READY 边框承担行动提示。回归见 tests/test_combat_controls.gd、tests/test_framing.gd、tests/test_field_art.gd。

### 载具搭载与起动次数

载具搭载沿用场上起动命令。每个载具实例独立记录起动和改写，结算时重新核对乘员、所在战区、特征及容量。`UnitInstance.mounted_units` 保存从战区搭载的实例，`mounted_spirits` 仍兼容仅有卡牌数据的来源。`BoardState.units_with_mounted` 用于刷新回合记录和查询结界。乘员解放时同步调整实例与修正的下标，离场由 `GameState.leave_mounted_spirit` 处理归属和附属卡。

### 灵魂武装与起动次数

[场上武装操作](../../core/SoulArms.gd)在 EffectChain 接受起动时登记本回合的共享次数。结界使用战魂实例标识，解放按武装实例识别，变幻时通过 `current_target()` 找到继承者，再核对原武装。现在女神可改写已入链或尚未起动的效果，保留原控制者。手牌直装由 PrintDuel 立即处理。UnitInstance 引用法力区数组，动态计算玄武修正。解放后复查原战魂。移走法力石、改色或更新殖民法力后，`GameState.check_arm_hosts` 从实际战位检查失去修正后应破坏的战魂。交换法力石时延至整次替换完成后检查。

### 符文、结界与额外战魂

2026-12-27　为区分施放和起动，[PrintRunes](../../core/PrintRunes.gd)生成放置、附着和起动命令。EffectChain 接受起动时才占次数，魔法按槽位和入场序号、战魂按实例区分。[FieldMagic](../../core/FieldMagic.gd)按控制方枚举魔法区和双方战魂下的结界，同名副本以附着记录区分。UnitInstance.current_target 只沿变幻的替换关系追踪待结算对象。DamageResolver 在检查不能防止和伤害转移后，按实际承受者处理护盾及特殊伤害防止。

[PrintAngels](../../core/PrintAngels.gd)沿用 StoneRules.Command。选择材料只生成下一组选项，战位命令复核后一次移动。PrintResponse 和行动面板复用条件。DuelArena 在嵌套选择后只分派一次后续触发，完成后再通知优先权面板。[PrintDraw](../../core/PrintDraw.gd)把非公开区域的选牌留在结算期，战报隐藏检视内容。[PrintArms](../../core/PrintArms.gd)记录组群的战破和专用离场。[实卡编号](../rules/runes_and_angels.md)由编译器排除重复的通用效果，测试覆盖[牌表](../../tests/test_rune_deck.gd)和[触屏](../../tests/test_rune_ui.gd)。

### 2026-12-22 S12 起动与规则书 1.22

S12-C01 手牌/墓地规则动作、C02 必选检索目标、C01 复制效果、全局移出触发和 C09 三目标预选接入；响应面板改为列出所有当前合法的场上起动效果。EffectChain 将普通动作和合法响应送入 LIFO 栈，AI 可使用 C04 响应并自动通过后续空窗口。真实鼠标流程覆盖 C01 手/墓地操作、C04 响应以及 C02 的挂起、双方让过和目标选择。回归：`tests/test_effect_chain.gd`、`tests/test_response.gd`、`tests/test_s12_manual_ui.gd`。规则核对记录见 `docs/rules/whitepaper_1.22_audit.md`。

### 2026-12-26 实卡练习局的开局与区域事件

- **初始手牌**　`GameSettings.duel_rules()` 返回本局规则，初始张数由 `DuelRules.opening_count` 决定。`PrintDuel.start()` 填好牌库后调用 `GameState.deal_opening_hands()`。`can_mulligan()` 检查阶段与玩家顺序。`keep_opening_hand()` 和 `mulligan()` 共用 `choose_opening_hand()`，完成确认或整手等量重抽。修改设置不会改变已发出的牌。
- **法力区**　`GameState.stones[p]` 和 `mana_zone[p]` 的前一段一一对应，自由属性追加在尾部。增删实卡统一用 `add_stone()` 和 `take_stone()`。每次进入分配新编号，`stone_id()` 和 `stone_index()` 负责映射。索引变化、同名副本、离场再回场都不能让旧回调命中新牌。通常置石由 `mana_placement()` 返回命令，玩家的手牌或额外置石在连锁结算时移牌。自由属性直接增加。AI 主行动仍沿用同步充能路径。
- **起动**　`PrintDuel.stone_options()` 委托 [PrintStones](../../core/PrintStones.gd) 检查法力、优先权、次数和可选目标。[StoneAction](../../core/StoneAction.gd) 绑定进区编号、使用者、回合和效果。`EffectChain.queue()` 在入链时调用 `declare()` 计次，双方让过后逆序执行。取消目标选择不占次数。响应面板的 `mana` 项和玩家点选法力区共用此入口。[StoneAttachments](../../core/StoneAttachments.gd) 处理灵石与结界、武装的关联。
- **旧版起动**　[LegacyStoneActions](../../core/LegacyStoneActions.gd) 按编号处理旧版法力石条件。战斗限定效果在攻守对象确定后通过 `begin_battle()` 记录战斗对象，有合法选项才打开响应。结束后 `end_battle()` 复核双方是否还在场。临时改色跟随进区编号，伤害转移由 `DamageResolver` 结算。
- **法力区规则式效果**　[StoneRules](../../core/StoneRules.gd) 的 `Command` 单独封装立即结算操作。`EffectChain.additional_choices()` 允许先收齐不同的目标，取消时不移动牌。`is_immediate_rule()` 区分立即命令，连锁拒绝将其入栈。施诗、丝丝美和河图的检索沿用已有优先权。AI 响应暂跳过此类命令。
- **触发**　沿用 `pending_leave_triggers` 事件队列，增加 `stone_enter`、`unit_enter`、`flip` 和 `stone_hit`。[PrintStoneEntry](../../core/PrintStoneEntry.gd) 区分普通进场与使用进场。场内换区通过 `from_field` 排除进场触发。当前效果的目标和后续选择全部完成后，`_resolve_leave_trigger_window()` 处理队首事件。玩家和 AI 通过 `PrintDuel.leave_trigger_options()` 共享选项，消费时比对事件实例，防止旧回调重复结算。多次检视只从首次截取的候选集合移除已选牌。
- **命运之海**　伤害结算传递来源控制者。`GameState` 在对方卡牌实际造成非致命伤害时排入 `sea` 事件。玩家同意后，[DoubleDestiny](../../core/DoubleDestiny.gd) 随机一次，将选中卡和下标存入队首的 `sea_place` 事件。[PrintDuel](../../core/PrintDuel.gd) 复核该事件与空位，成功放置才从原下标移除、标记来源并处理进场效果。无合法空位时保留盖牌。对战场景逐项判断是否交给 AI，避免连续结算时跳过手动选择。
- **战区移动**　对局场景用 `GameState.voluntary_move_error` 标记另一战区的可用空位。点选和拖放都在 `move_voluntarily` 复核规则并立即执行，成功后写入单位的 `last_move_turn`。战场在新单位放入时补记进场回合，变幻继承原单位的进场及移动记录。卡牌效果仍直接调用 `move_unit`。两条路径共用槽位迁移和移动触发，保留单位实例与搭载关系。
- **移动检查**　`GameState` 在标记空位和执行移动时复核「风压」及魔法免疫。`BoardState.move_between_zones()` 先核对原单位和目标空位，再交换占位，保留进场回合。`place_unit()` 继续检查同名进场封锁。
- **埋伏**　状态存在 `UnitInstance` 的 `face_down`、`entered_turn`、`last_flip_turn` 和 `last_cover_turn`。部署与瞬间响应均调用 `ActionValidator.can_play_card(..., face_down)`。战斗用完整战位，普通效果遍历 `BoardState.face_up_units()`。[PrintAmbush](../../core/PrintAmbush.gd) 负责翻开、重盖和翻开触发。`CombatResolver` 的预览隐藏盖牌，实际计算战斗伤害前才翻开最终受击者。`BoardSlot` 取消旧异步绘图，连锁摘要与战报用 `EffectChain.public_name()`、`public_label()` 过滤非公开信息。
- **额外卡组**　[PrintExtraRules](../../core/PrintExtraRules.gd) 在公开身份后登记可选规则事件，先于战魂的翻开事件。共用事件队列按实例消费，抽牌完成后才生成战魂的选项。攻击宣言只登记一次魔法区的潜穴吞食。卡牌效果通过 `BoardState.magic_effect_target` 排除免疫魔法。庞统的跨玩家结界在基础卡上记录原持有者，离场或重盖时清理。

规则依据、卡号及验证入口见[埋伏与灵石核对表](../rules/ambush_and_stones.md)。

### 战场布局与图像

- `DuelLayout` 依据安全区、横屏比例与可用空间安排四排战位。进入横屏对局时临时采用 `CONTENT_SCALE_ASPECT_EXPAND`，退出时恢复窗口设置。网页取画布的 CSS 宽度计算触控尺寸。手牌随容器排序，`HandStrip` 用 Curve2D 和补间排布、翻页。
- 左翼的 `Leader`、`PileButton`、`ManaWell` 显示生命、牌库与法力。右翼的 `SideZones` 把墓地和移出并为一行，窄屏时将额外卡组和魔法区并排。`MagicZone` 横向展示当前浏览的部分牌面，复用缩略图控件。点选打开 `MagicList`，列表按副本定位，沿用 `TouchChoices` 区分滚动与点击。`DuelArena` 查询 `magic_activation_options`，起动前复核副本或灵石进区标识，再通过共用的效果选择和响应窗口处理。`Journal` 在战报与卡文间切换。点击、拖动和响应继续通过 `DuelArena` 调用规则层。
- `BoardState.next_magic_slot()` 只查询可复用的索引或下一个尾部索引，结算时才写入。为兼容旧版引用，初始预留三个索引，后续按需扩展。离场不搬移其余副本。`magic_generation` 记录本方递增的入场序号，配合稳定索引识别同名卡和重入场，起动次数不会沿用。单张卡的数量条件由对应规则处理。
- `FieldMagic.overview()` 提供公开快照，按入场序号倒排，单列结界与基础卡。选择目标仍经 `entries()` 或 `magic_effect_target()` 过滤免疫。启用命运之海时清单为空，仅传张数。对局内的索引、浏览位置与快照无需写入玩家档案。
- `DuelStyle` 复用原卡背和[实卡属性图集](../../assets/duel/attributes.webp)。[导入脚本](../../tools/import_duel_marks.gd)集中维护图源坐标。`CombatBadge` 以实卡白底斜分栏显示当前攻防。
- `SettingsDialog` 在「对局与操作」下分组展示选项。`GameSettings` 的 `duel_tilt` 偏好默认关闭，使用现有偏好存储与 `settings_changed` 信号同步战场。关闭伤害预估只影响结果文字，目标合法性仍由规则层判断。
- `ArtFraming.region` 可选传入公开卡号，以便异步返回的 ImageTexture 缺少资源路径时也能找到取景配置。BoardSlot 在异步回填前复核当前单位和盖放状态。手牌材质只处理缩小采样，透视着色器只移动战位纹理的顶点。
- 网页的 `ew-battle-hud` 事件仅控制 [账号按钮](../../tools/wheel/sync.js) 显隐。对局时让出右下角，打开对局菜单或退出场景时恢复。未登录的本地版无需此桥接。
- [素材、生成来源与复测方式](../design/duel_visuals.md) · [布局回归](../../tests/test_duel_layout.gd)

## 修订记录

2026-12-27　为避免出战与重开读取不同卡组，统一存档校验并在战场重载时传递卡组名。对应 `core/DeckManager.gd`、`scenes/Home.gd` 和 `scenes/DuelArena.gd`。

2026-12-26　战场恢复原桌布、左侧牌库和原卡背，引入实卡属性图集与按位点选的持续魔法区。将视角移入设置，扩展触控、横屏和偏好保存测试。

2026-12-26　为解决同名牌误选、触发与起动混用、盖牌信息泄漏和模式未影响起手的问题，补充 `GameState`、`EffectChain`、`PrintDuel`、`DuelArena` 与埋伏、灵石起动、规则式效果及进场事件脚本的协作方式。

### 幻典战灵与指定连锁项

[幻典战灵核对表](../rules/fantasy.md)索引专用规则与测试。PrintDuel 汇集区域和战位动作，EffectChain 保存当前结算卡及控制者，反制操作按连锁项身份检查对象。FantasyEvents 收集跨区、离场和结束事件。FantasyDamage 与 DamageResolver 共用预估和实伤路径，战位只读取计算后的数值。专用效果由编译器跳过通用匹配，避免同一张牌执行两次。

2026-12-26　接入 [P3 魔法结算](../../core/PrintP3.gd)，修正无效选项回退和范围伤害的处理，增加 [实卡回归](../../tests/test_p3_spells.gd)。

2026-12-27　[响应条](../../scenes/PriorityPanel.gd)和[布局](../../scenes/duel/DuelLayout.gd)接入局内开关，避免重复生成空窗口，附[回归测试](../../tests/test_auto_pass.gd)。

### 破坏前的选择

实卡的战斗与效果破坏在 GameState.leave_field 移除实例前调用 PrintDestruction。可选保护通过 pending_leave_triggers 队首交给控制者，沿用 PrintDuel 的单次事件回调。放弃保护时复用原去向和来源，跳过重复询问。
PrintSaveCosts 为破坏前窗口列出手牌、墓地和场上可支付的费用，复用舍弃和移出 API，支付成功后再清伤。

`GameState.leave_field` 和 `FieldMagic.destroy` 接受可选的 `after_destroy` 回调。若存在保护选择，事件保留回调，直到实际破坏才继续后续效果。战斗使用独立的 `after_save`，在保护及其后续选择完成后复核存活实例，按需补结算反击并更新原战斗报告。玩家与 AI 的交互战斗都在选择结束后写日志。

### 变幻后的对象与阵型

`UnitInstance.current_target()` 只沿规则替换记录追踪目标。魔法结算和回合末归还仍需检查当前战区及控制者。`SoulArms` 给变幻后的载具继承已生效的搭载改写，保留原键供已经入链的效果使用。

`PrintFormation` 区分从额外卡组使用阵型的 `extra_formation` 和场上起动的 `formation`。两者先经 `EffectChain` 交出优先权，使用阵型结算时才替换旧阵型。

### 限定回合的卡牌

PrintTimedMagic 复用 PrintRunes.Activation 和魔法位进区序号。起动时复核优先权、回合归属与原实例，宣言时占用次数。后续选择复用原连锁结算窗口。
PrintTurnUnits 按具体战魂实例和效果分别登记起动。使用中的计谋绑定原连锁项，检视手牌时后续菜单仅在结算中生成。
