# 《永恒之轮》（Eternal Samsara）数字化对战平台

[密语账号版](https://homekey.top/wheel/)和[个人空间版](https://homekey.top/eternal-wheel/)共用[多人大厅](docs/design/online.md)。点主界面「昵称」设置公开名字，再点「多人模式」。一键创建「昵称的房间」，入房后由房主修改规则。可以从列表、房间号或链接加入，两个对战位分别选卡组、准备后开局。其他玩家可随时观战。[房间实测](deliverables/联机实测/对战房间.png) · [手机界面](deliverables/联机实测/手机房间.png) · [观战视角](deliverables/联机实测/观战视角.png)

仓库包含游戏运行素材与测试源码。文档中标注的本机画册、批量复测截图、录像和美术原始资料另行保存，部分本机链接在 GitHub 上不可用。

本机运行 `bash 启动游戏.sh`，从主菜单进入单机练习、人机对战、世界档案、开包、鉴赏或卡组构筑。详见[玩法与效果范围](docs/cards/print_play.md)。

点大厅底栏右侧的「主题」打开[八套主题预览](deliverables/执刃大厅/themes-hall.png)。希望圣域、罗尼亚和执刃各有独立入口。罗尼亚可在永夜星辉与执刃两幅之间轮播，执刃主题可在原种、奥迦与阿尔法之间轮播。点右上角卡号查看原卡。

[本机画册](deliverables/画册/index.html)收录 113 幅插画与包装原画、60 张数字包装成品和 650 张对读卡图。先看[六幅萨卡篇](deliverables/画册/萨卡篇.html)，或直接打开[九段界面实录](deliverables/动效预览.mp4)。首次制作和分发见[美术验收与画册构建](docs/design/art_review.md)。

「设置 → 对局与操作」默认使用新规则，可单独点选「新规则」或「旧规则」。旧规则起手 7 张，先手首回合不抽牌，手牌上限 7 张，仅用手牌充能。新规则起手 5 张，先手首回合抽 1 张，手牌上限 8 张，可用手牌或额外卡组携带的法力石充能。更改在下一局生效。

点有埋伏的手牌再点空位可盖放，点己方法力区可选择实体石起动。详见[规则与卡号](docs/rules/ambush_and_stones.md)。
开局时双方各可选择一次「保留手牌」或「整手重抽」。重抽会将整手洗回自己的主卡组，再抽相同张数。参见[起手换牌测试](tests/test_opening_hand.gd)。

己方行动阶段，点选战魂或载具，再点另一战区标有「可移动」的空位，也可直接拖过去。每张卡每回合可主动移动一次，进场回合和攻击宣言后不能主动移动。

[持续魔法区](docs/cards/print_play.md#查看持续魔法与结界)没有通用张数上限。最新一张显示在最前，左滑看旧牌，右滑返回。点牌面打开在场清单，可上下滑动查看效果和结界归属，选择可起动的牌进行操作。

抽牌前、战斗伤害结算前和结束阶段都有自由时机。交战双方都可以使用满足条件的瞬间牌。实卡对局默认在没有可用的牌或效果时自动让过。可从对局菜单或响应条切换，选择会保留到下一局。轮到你持有优先权时，点亮起的卡牌，再选效果、目标或区域。双方连续让过后先结算连锁，再由回合玩家先操作。只有空连锁上的连续两次让过才推进到抽牌或结束结算。详见[实卡练习局](docs/cards/print_play.md)。

> 官方依据优先。按版本核对规则书、对应编号实卡及适用的官方勘误和裁定。项目约定、旧测试与转载不能代替官方裁定，有冲突时标明待核。

独立公开卡查：[使用与数据说明](docs/cards/lookup/README.md) · [公开入口](https://el.homekey.top/) · [本次交接](HANDOFF.md)。公开站 `20261226T021614Z` 的 68 个系列覆盖 4,207 张卡，含 167 个独立图鉴页和 4,129 个原图入口。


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
   - [星武装机情节梳理](docs/worldview/stararms_outline.md) · [纯文本情节稿](deliverables/星武装机·情节梳理.txt) · [插图阅读版](deliverables/星武装机·情节梳理.pdf)。刑事线、校园线、独立战术通信与实卡旁线分读，区分正篇、预告、断铐结果及试写。
   - [三份剧场录音出处与校读](docs/worldview/stararms_cv.md) · [五段关卡复核](docs/design/stararms_review.md) · [实机图文对照](deliverables/星武装机前期/剧场复核.html)。原声和逐句听校稿在独立资料卷，游戏内提供带出处的转述。
   - [星武同行试演](deliverables/星武同行/index.html) · [12 套对手牌表和卡组码](deliverables/星武同行/敌方专属卡组.txt) · [同行位、援助与过场提案](docs/design/stararms_companions.md)。解开丝结后给小怜让路，等她求助再断铐。另可试演廉贞交锋。两段独立于正式对战。
   - [星武装机旧设与废案补遗 TXT](deliverables/星武装机·旧设与废案补遗.txt) · [逐图线索与实卡对读](docs/worldview/stararms_recollections.md)。回忆、版本差异和项目试写另列，不据此确定人物关系及生死。
   - [星武装机前期三关](docs/design/stararms_opening.md) · [本机直达](试玩星武装机.sh) · [试玩说明](deliverables/星武装机前期/试玩说明.txt) · [修订前实机录像](deliverables/星武装机前期/三关实录.mp4) · [选关](scenes/StarOpening.tscn) · [关卡资源](data/cards/stararms/) · [同行与援助](core/StarBattle.gd) · [对手牌组](data/cards/star_rivals.json) · [触屏通关测试](tests/test_star_ui.gd)。从剧情章节进入，可带自组实卡组。
   - [选关页剧场手记](scenes/StarTheatre.gd) · [12 页分场](data/cards/stararms/theatre.tres) · [分线索引](core/StarBook.gd) · [单页资源](core/StarExcerpt.gd) · [阅读与旧档回归](tests/test_star_theatre.gd)。三场分别为日常番外、撤离演练和拟态训练。
4. **[TCG 核心对战规则全书 (Core Rules)](docs/rules/tcg_core_rules.md)**：胜负条件、双层阵地（攻击区/防守区护卫机制）、法力石门槛体系、卡牌四大分类、回合战斗流程；[规则白皮书 1.22 原件及历史版本](docs/rules/source_archive.md) · [起动/优先权核查](docs/rules/whitepaper_1.22_audit.md)。
5. **[系统架构设计方案 (System Architecture)](docs/architecture/system_design.md)**：纯逻辑规则引擎分层、状态机模型、护卫拦截器与事件驱动拓扑。
6. **[文档同步更新铁律 (Doc Sync Protocol)](docs/workflow/doc_sync_protocol.md)**：代码与文档同步提交规则与工作流自检要求。
7. **[系列卡牌概览与编码规范 (Series Overview)](docs/cards/series_overview.md)**：系列历史、卡牌编号规则（EL-G1-BS-xxx）、罕贵度体系与数据契约。
8. **G1 实卡与对战复测**　G1-01 至 G1-83 和单列的 G1-10-SP37 共 84 条。[逐卡检验](docs/cards/g1_review.md) · [文字校勘](docs/cards/g1_proofreading.md) · [实拍与战场截图](deliverables/G1逐卡检验/index.html) · [独立复测](tests/g1_review/README.md)。旧版 [EL-G1 原型图鉴](docs/cards/card_pool_g1.md)收录 80 张设计样例。
9. **八包校订与实机对照**　756 个印号，1,825 个战场用例。[八包逐卡复测](docs/cards/pack_review.md) · [待核与异文](docs/cards/pack_pending.md) · [G1 判据复核](docs/cards/g1_transition.md) · [实卡和战场对照](deliverables/八包逐卡复测/index.html) · [可填写用例表](deliverables/八包逐卡复测/八包复测用例.xlsx) · [本机开局与自动复测](tests/pack_review/README.md) · [完整离线包](deliverables/永恒之轮-八包逐卡复测.zip)

### 美术与界面

- [映界图志与美术验收](docs/design/art_review.md) · [离线画册](deliverables/画册/index.html) · [萨卡篇六幅](deliverables/画册/萨卡篇.html) · [造型对照](deliverables/画册/造型对照.html) · [包装图录](deliverables/画册/包装图录.html) · [实机动效](deliverables/动效预览.mp4)
- [故事分线](docs/worldview/illustrated_story.md) · [漫画署名、四册与回目](docs/worldview/creator_sources.md) · [官网九篇补充](docs/worldview/official_supplements.md) · [官坛补证](docs/worldview/archive_addenda.md) · [实卡逐图核对](docs/cards/checks/README.md) · [人物与物件](data/cards/illustration_cast.json)
- [罗尼亚与执刃原卡、实机对照](deliverables/执刃大厅/index.html) · [CB-01 实卡与漫画对照](deliverables/执刃大厅/CB-01复核/index.html) · [上线核验](deliverables/执刃大厅/CB-01复核/上线核验.txt) · [实机轮播](deliverables/执刃大厅/实机轮播.mp4) · [八主题选择页](scenes/HallThemePicker.gd) · [大厅按钮](scenes/EmblemButton.gd) · [按钮与预览图集](tools/pack_hall_previews.sh) · [录制](tools/render_hall.gd) · [切换与迁移测试](tests/test_blade_hall.gd)
- [三主题大厅实录](deliverables/三主题大厅/实机轮播.mp4) · [双景回归](tests/test_hall_pairs.gd) · [星武双主题实录](deliverables/星武大厅/实机轮播.mp4) · [轮播测试](tests/test_star_lobby.gd) · [大厅与主题切换](scenes/HomeArtwork.gd) · [世界档案](scenes/WorldReader.gd) · [章节](docs/design/chapter_art.md) · [收藏册](docs/design/album_browser.md) · [构筑与预组界面](docs/design/deck_ui.md) · [设置和帮助](docs/design/settings_art.md)
- [封绘与包装依据](docs/design/pack_art.md) · [陈列盒](scenes/BoxDisplay.gd) · [拆封](scenes/PackOpener.gd) · [按弧线发牌](scenes/PackDeal.gd) · [翻牌](scenes/PackRevealCard.gd) · [过渡](scenes/ScreenMotion.gd)
- [并发转码](tools/pack_illustrations.sh) · [独立包装渲染](tools/render_packages.gd) · [画册构建](tools/build_art_guide.py) · [画册浏览器测试](tools/test_art_guide.py) · [Web 触控测试](tools/test_ui_web.py) · [九段录像生成](tools/render_ui_tour.sh)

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
│       ├── CardDatabase.gd # 演示卡、实卡与图鉴数据加载
│       ├── story_book.json # 世界档案正文和出处
│       └── illustration_cast.json # 画中人物和物件
├── assets/illustrations/   # 运行时插图和透明徽记
├── assets/ui/hall/         # 大厅按钮、图标、矢量徽记和主题预览
├── deliverables/           # 离线画册、包装成品、图版和动效录像
├── tools/                  # 图像构建、资料校验、导出和服务脚本
│   └── wheel/              # 密语账号、联机网关、房间与无头裁判
│       ├── web/            # 共享大厅、房间与联机战场
│       └── engine/         # 按房间执行合法动作，分发玩家与观战快照
├── scenes/                 # 表现层场景与移动端触控交互
│   ├── Home.gd             # 大厅、主题和导航
│   ├── OnlineGateway.gd    # 网页版昵称与多人入口
│   ├── HallThemePicker.gd  # 八主题预览与切换
│   ├── HomeArtwork.gd      # 轮播、取景与画面动效
│   ├── EmblemButton.gd     # 主按钮、工具和底栏
│   ├── WorldReader.gd      # 世界档案与实卡对读
│   ├── PackOpener.gd       # 包装、盒绘与翻牌
│   ├── AlbumBrowser.gd     # 收藏册与分版查图
│   ├── CardView.tscn/gd    # 卡牌视图 (触控微放大、防遮挡、平滑弹回补间)
│   ├── BoardSlot.tscn/gd   # 槽位视图 (护卫蓝光/下牌绿光/锁敌红光)
│   ├── ArenaBackground.gd  # 桌布与阵型背景
│   ├── duel/               # 实卡战场布局与控件
│   ├── DuelArena.tscn/gd   # 试刀对决主竞技场 (生命条/手牌栏/战斗结算/卡组跳转)
│   └── DeckBuilder.tscn/gd # YGOPro 风格卡组构筑终端 (多维筛选/代码导入导出/出战)
├── tests/
│   ├── test_online.gd      # 联机裁判、公开信息与预组对战
│   ├── test_runner.gd      # 核心规则的自动化无头单元测试
│   ├── test_arena_scene.gd # 对战大盘与构筑器场景挂载与节点完整性测试
│   ├── test_story_flow.gd  # 《永恒之轮·萨卡篇》全流程事件链路剧情验证
│   └── self_play_simulation.gd # AI vs AI 双人自我演练规则实机走查脚本
└── docs/                   # 项目知识库与设计文档
    ├── design/             # 总设计、美术原稿、界面与验收记录
    ├── cards/              # 卡牌系列图鉴、资料库与公开卡查
    │   └── lookup/         # 独立只读网页卡查
    ├── worldview/          # 世界观、势力、角色百科与来源索引
    ├── rules/              # 项目规则稿、分版依据与待核项
    ├── architecture/       # 系统架构与模块设计
    └── workflow/           # 文档同步更新规范与自检清单
```

---

## 🚀 运行与验证

网页联机见[架构与构建说明](docs/architecture/system_design.md#多人模式与服务端裁判)、[房间与断线回归](tools/wheel/test_rooms.py)、[三端触屏测试](tools/wheel/check_web.py)及[回环网关测试](tools/wheel/check_gateway.py)。

### 1. 运行核心规则引擎自动化测试 (Headless)
```bash
godot --headless -s tests/test_runner.gd
```
*涵盖：30 HP 终局判定、牌库摸空判负、防守区护卫强制拦截器、复杂属性法力门槛充抵、战斗反击击破进墓、出牌与充能频次限制、烈刃穿透打脸、长距狙击越障、怒帝双重攻击、卡组 50-60 卡自检、同名卡限3、`ES://` 便携卡组代码导入导出回环、持续魔法与阵型落场。实卡模块另有分组回归，见下方链接。*

### 2. 运行移动对战主场景 (Visual Duel Arena)

- [战场美术与布局](docs/design/duel_visuals.md) · [满格插画、横竖整卡与攻击反馈](docs/design/duel_visuals.md#战魂朝向与攻击反馈) · [战斗场景](scenes/DuelArena.tscn) · [布局与控件](scenes/duel/) · [原卡背](assets/ui/back.png) · [实卡属性纹章](assets/duel/attributes.webp) · [属性导入](tools/import_duel_marks.gd) · [持续魔法位](scenes/duel/MagicZone.gd) · [前版试稿存档](docs/design/art_sources/duel/) · [手牌缩小采样](assets/duel/hand_card.gdshader) · [布局与触摸回归](tests/test_duel_layout.gd)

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
- [27 张修复卡图与印号](docs/cards/repair27.md) · [原件及双尺寸校验值](docs/cards/repair27.json)
- [15 张高清卡图与印号](docs/cards/repair15.md) · [原件和双尺寸校验值](docs/cards/repair15.json)
- [独立公开卡查](docs/cards/lookup/README.md) · [构建脚本](tools/build_card_lookup.py) · [免账号查询](https://el.homekey.top/)

- [M1 多步魔法与区域选择](core/PrintSpells.gd) · [圣骸、先攻与移出测试](tests/test_m1_spells.gd)

- [CB-01 原种之影及实卡依据](docs/cards/alpha_art.md) · [鉴赏界面](scenes/ArtGallery.gd) · [循环动效](scenes/AlphaArt.gd) · [导出帧](tools/render_alpha.gd) · [对战主题](assets/ui/arena.tres)

- [执刃与神键资料核查](docs/worldview/alpha_sources.md)
- [世界观故事来源索引](docs/worldview/lore_source_archive.md)

- [战斗预估与操作说明](docs/cards/print_play.md) · [攻击选择回归测试](tests/test_attack_preview.gd)

- [阵型背景试看](docs/cards/print_play.md) · [半场背景](scenes/ArenaBackground.gd) · [切换测试](tests/test_field_art.gd)

- [主菜单](scenes/Home.gd) · [八套大厅主题](docs/design/art_review.md#罗尼亚与执刃大厅) · [运行插画](assets/illustrations/) · [牌堆与计数](scenes/PileButton.gd) · [战位与攻防显示](scenes/BoardSlot.gd) · [界面测试](tests/test_lobby.gd) · [滚动及卡图测试](tests/test_catalog_scroll.gd) · [Web 构建](tools/build_web.sh) · [分发说明](docs/architecture/system_design.md)

- [PDF 清单](docs/cards/pdf_archive.json) · [扫描图按需加载](scenes/ScanArt.gd) · [攻防徽标](scenes/CombatBadge.gd) · [灵石与图鉴测试](tests/test_expansion.gd) · [AI 难度验证](tests/test_ai_levels.gd)

- [扩展实卡数据](data/cards/expansion.json) · [PDF 导入](tools/import_alpha.py) · [阿尔法及神键测试](tests/test_alpha.gd) · [主题效果](tests/test_theme_skills.gd) · [包装资料](docs/cards/pack_history.md) · [密语账号服务](tools/wheel/service.py) · [账号测试](tools/wheel/test_service.py) · [收藏重置测试](tests/test_album.gd)

- [瞬间响应](core/PrintResponse.gd) · [变幻](core/PrintShift.gd) · [响应实机测试](tests/test_response.gd) · [变幻测试](tests/test_shift.gd) · [变幻实卡诊断](tools/audit_shift_rules.gd) · [差异记录](docs/rules/shift.md) · [黄道与神键测试](tests/test_zodiac.gd) · [琉璃测试](tests/test_glass.gd) · [魔法补充测试](tests/test_more_spells.gd)
- [回合开始效果](core/TurnStartEffects.gd) · [同时点顺序测试](tests/test_turn_start.gd) · [抽牌前优先权测试](tests/test_turn_priority.gd) · [对局测试步骤](tests/TurnSteps.gd)
- [优先权与手牌调整界面](scenes/PriorityPanel.gd) · [回合结束和双向出牌测试](tests/test_turn_end.gd) · [自动让过与交战瞬间触屏测试](tests/test_auto_pass.gd) · [效果列表拖动与防误选测试](tests/test_effect_scroll.gd)
- [持续魔法叠牌](scenes/duel/MagicZone.gd) · [在场清单](scenes/duel/MagicList.gd) · [拖动与起动测试](tests/test_magic_fan.gd)
- [符文与堕天使规则、50+12 牌表](docs/rules/runes_and_angels.md) · [场上魔法](core/FieldMagic.gd) · [符文](core/PrintRunes.gd) · [额外放置](core/PrintAngels.gd) · [抽牌检索](core/PrintDraw.gd) · [武装组群](core/PrintArms.gd) · [牌组回归](tests/test_rune_deck.gd) · [触屏回归](tests/test_rune_ui.gd)
- [借刀杀人与大闹天宫](core/PrintP3.gd) · [盖放、攻击力与免疫测试](tests/test_p3_spells.gd)
- [LIFO 响应连锁](core/EffectChain.gd) · [连锁状态与优先权](core/GameState.gd) · [连锁及 AI 响应回归](tests/test_effect_chain.gd)
- [回合开始事件](core/TurnStartEffects.gd) · [结算顺序选择](scenes/EffectOrder.gd) · [顺序与耶梦回归](tests/test_turn_start.gd) · [使用中手牌回归](tests/test_chain_use.gd) · [交战响应回归](tests/test_battle_window.gd)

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

- [黄金守卫双人插画、S8 卡面与 2025 玩家交流版对照](docs/design/art_sources/guards/index.html)（本地原图，未接入公开卡查）

- [免疫与伤害顺序](docs/rules/tcg_core_rules.md#免疫伤害顺序与进场专项) · [效果归属](tests/test_wave_immunity.gd) · [伤害优先级](tests/test_wave_damage.gd) · [格纳库减费](tests/test_wave_cost.gd) · [规则放置与进场触发](tests/test_wave_entry.gd)

- [大厅异画鉴赏 · 黄金守卫与血族九图](docs/cards/alpha_art.md#黄金守卫与血族图册) · [游戏素材](assets/illustrations/guards/) · [翻页与返回测试](tests/test_lobby_art.gd)

- [翱翔之阵双印次、失去效果与护卫回归](tests/test_wave_wings.gd)

- [三国 DIY · 王小刚教了一个神（非官方，SP-162 至 SP-166）](docs/design/art_sources/diy_wxg/index.html) · [独立鉴赏入口](scenes/ArtGallery.gd)

- [三国 DIY 构筑与对战](docs/rules/three_kingdoms_diy.md) · [五张卡数据](data/cards/three_kingdoms_diy.json) · [50 张卡组码](deliverables/三国DIY卡组码.txt) · [双席裁判回归](tests/test_diy_match.gd)

- [额外魔法进场](docs/rules/tcg_core_rules.md#额外魔法进场) · [神键](core/GalaxyExtra.gd) · [圣域](core/SanctuaryExtra.gd) · [规则放置](core/ExtraMagic.gd) · [事件进场](core/ExtraMagicEvents.gd) · [双席回归](tests/test_extra_magic.gd) · [触屏回归](tests/test_extra_magic_ui.gd)

- [持续魔法通用施放](docs/rules/tcg_core_rules.md#持续魔法通用施放) · [347 个印号回归](tests/test_continuous_cast.gd) · [触屏施放](tests/test_continuous_touch.gd) · [无限神殿与元气爆发](docs/rules/extra_events.md) · [双席用例](tests/test_extra_temple_energy.gd) · [夜月共鸣和额外载具](docs/rules/extra_spirits.md) · [规则放置](core/ExtraSpirits.gd) · [实卡回归](tests/test_extra_spirits.gd)

- [手牌结界与目标](docs/rules/tcg_core_rules.md#手牌结界与目标) · [结界回归](tests/test_enchant_cast.gd) · [结界触屏](tests/test_enchant_touch.gd) · [西游及三国](tests/test_p3_enchant_limits.gd) · [榛树精灵](tests/test_hazel_spirit.gd)

- [伤害前选择](core/PrintDamageWindow.gd) · [防伤与后续结算](docs/rules/priority_audit.md#防伤选择后的结算顺序) · [洛克·内斯](tests/test_loch_ness.gd) · [双席伤害时点](tests/test_damage_timing.gd)

- [法力之印](docs/rules/tcg_core_rules.md#法力之印) · [构筑与双席投影](tests/test_mana_seal.gd) · [AI 实卡响应](tests/test_mana_seal_ai.gd)

- [凌操与关羽](docs/rules/three_feedback.md) · [三国回归](tests/test_three_feedback.gd) · [信风](docs/rules/trade_wind.md) · [弃牌回归](tests/test_trade_wind.gd) · [飞翔目标](tests/test_flight_ui.gd) · [精灵之枪](tests/test_pegasus_lance.gd)

- [密语账号跨端同步](docs/design/online.md) · [浏览器同步](tools/wheel/sync.js) · [手机与电脑独立会话测试](tools/wheel/check_sync.py)

- [战魂进攻 V2](scenes/duel/CombatMotion.gd) · [进攻实机回归](tests/test_combat_motion.gd) · [移出区](docs/design/removed.md) · [移出区分页](scenes/duel/RemovedPile.gd) · [触屏回归](tests/test_removed_pile_ui.gd)

- [星宿与毕宿起动](docs/rules/star_lodge_skills.md) · [亢宿、心宿与毕宿离场](docs/rules/star_lodge_leave.md) · [构筑检索](tests/test_star_lodge_catalog.gd) · [起动回归](tests/test_star_lodge_skills.gd) · [离场回归](tests/test_star_lodge_leave.gd)

- [辛菲特利额外构筑](docs/rules/sinfi.md) · [构筑检索](tests/test_sinfi_catalog.gd) · [暴熊双席](tests/test_sinfi.gd) · [邪道骑士](docs/rules/heresy_knight.md) · [进场与破坏](tests/test_heresy_knight.gd)

- [六张高清实卡图](docs/cards/repair6.md) · [图片版本与校验](docs/cards/repair6.json)

- [六张高清卡图](docs/cards/repair6.md) · [虚灵之影](docs/rules/gt153.md) · [起动测试](tests/test_gt153.gd) · [女武神—古娜](docs/rules/gt174.md) · [自动效果测试](tests/test_gt174.gd)

- [官方调整核查清单](docs/rules/official_adjustments_audit.md) · [构筑数量与跨区回归](tests/test_deck_copy_limits.gd) · [翼甲·辉风](docs/rules/wing_armor.md) · [双席回归](tests/test_wing_armor.gd)

- [墓地起动](core/GraveActions.gd) · [连锁](tests/test_grave_actions.gd) · [触屏](tests/test_grave_touch.gd) · [偃月—绽六](docs/rules/zhan_ui.md) · [清除范围](docs/rules/zhan_cleanse.md) · [双席](tests/test_zhan.gd) · [清除](tests/test_zhan_cleanse.gd) · [操作](tests/test_zhan_ui.gd)

- [攻击优先权](core/BattleTiming.gd) · [战斗前连锁与防守回归](tests/test_attack_timing.gd) · [本地战斗时机](docs/rules/timing_ui.md) · [触屏回归](tests/test_timing_ui.gd) · [联机时机](docs/rules/online_timing.md) · [双席回归](tests/test_online_timing.gd)

- [效果中查看手牌](docs/design/inspect_hand.md) · [只读手牌面板](scenes/duel/HandInspection.gd) · [触屏回归](tests/test_inspect_hand.gd) · [联机手牌回归](tools/wheel/check_hand_view.py)

- [PR #14、#15 实测与分版](docs/rules/pr14_15.md) · [手牌与阵型](docs/rules/hand_and_formations.md) · [铠魔](core/ArmorMagic.gd) · [伤害结算](core/DamageResolver.gd) · [「然后」与起动费用](docs/rules/then_resolution.md) · [铠魔回归](tests/test_armor_magic.gd) · [ER 与 S12 分版](tests/test_er_diabiel.gd) · [双席复测](tools/audit_then.gd)
- [暴行分版、邪说消除免疫与蠊兵回手](docs/rules/then_sand.md) · [双席复测](tools/audit_then_sand.gd)
- [PR #13 调整复测](docs/rules/effect_inventory.md) · [起动与结算](docs/rules/activation13.md) · [检索展示](docs/rules/search13.md) · [变幻、咒杀术和费用](docs/rules/data13.md) · [回合开始与置石](tests/test_pr13_start.gd) · [双席起动](tests/test_activation13.gd) · [费用及变幻测试](tests/test_adjustment_data.gd)
- [全卡效果核查与接手清单](docs/rules/effect_inventory.md) · [检视与展示](tools/audit_search_visibility.gd) · [生成实测报告](tools/report_card_inventory.py)

- [DF-65 与 DF-73 高清卡面](docs/cards/repair2.md) · [原件与双尺寸校验](docs/cards/repair2.json)
