# 永恒之轮项目交接

2026-12-29 [PR #14、#15 实测与分版](docs/rules/pr14_15.md)。87 条调整中 81 条在所测场景通过，6 条待印号或修订正文。「然后」双席 178 项通过，另验对象变化、伤害防止、铠魔墓地副本和两张 JX 实卡。ST3-27 保留旧版移出自身，G1-70 自毁封手。双站及裁判候选构建 6a0e4d47c5，基于已带分屏修复的网页。

2026-12-29 16:14 PR #13 已合并，双站与联机裁判更新为 7551c94585（源码 3d91c45）。[全卡核查](docs/rules/effect_inventory.md)中 36 个印号的 108 项差异已消除，固定检查 401/401，随机 24 局、联机 36 局，内外 HTTPS 各 88 项通过。L599、其余 65 条调整和吕布对盖放牌的处理仍待核。构建、实测报告和回退入口见本机 .runtime/pr13-cloud/上线核验.md。

2026-12-29 战斗时点与查看手牌，源码 9c169b4，构建 13e0424dca。战斗前有连锁则结清后回行动阶段，不扣攻次。普通攻击再经两个自由时机，仅第一次可防守。青龙偃月有效时直接判伤。效果和响应面板可只读查看自己的手牌。核心双席、联机 36 局、触屏和浏览器回归通过。详见 docs/rules/online_timing.md、docs/design/inspect_hand.md。

2026-12-29 09:57 游戏双站和裁判 a06fc2760b（源码 46d4835）已上线。PR #11 修复生命之泉下的翼甲，#12 接入四张墓地起动。M14-27 [绽六](docs/rules/zhan_ui.md) 支持墓地和移出区精确选副本、取回战魂、[清除有归属的对方效果](docs/rules/zhan_cleanse.md)，无归属记录的旧状态保留。双席、触屏、36 局通过。

2026-12-29 已合入 #9 构筑限制和 #10 核查清单。游戏双站与裁判 ca78db6b13 对应源码 9c92c5e。SP-146 飞翔与先攻随结界存在，风一时加 2/2。火尖枪限二，三套预组已调整。双席、112 套预组及 36 局回归通过。[核查原表](docs/rules/official_adjustments_audit.md)仍有未处理条目，暗影魔龙暂缓。

2026-12-29 游戏双站与联机裁判已发布 7b4f8594ca（源码 90ee66b），公共卡查两入口 20261229-art6。[六张高清图](docs/cards/repair6.md)及缩略图已用公网和回环核验。GT-153、GT-174 已转入主卡池。M11-45 辛菲特利保留，M11-46 为额外暴熊，旧主卡组若用此编号指代邪道骑士应改选 M11-44。双席专项、36 局及浏览器构筑和联机通过，M 盘裁判启动易超时，复测使用 Linux 临时盘。记录在 .runtime/m11-fix-cloud/核验。

2026-12-28 23:47 星宿版之后，密语和个人空间网页更新为 f0ca37b29b，裁判保留 66fae393a6。公开卡查主域与 8463 共用 20261228-art27。[27 张修复卡图](docs/cards/repair27.md)均已核印，AS-97 和 GT-170 保留横版。后续网页构建需沿用 recovered_images.json，并从最新 archive、thumbs 生成 web_direct.json。发布与回退见 server66 手册，构建在 .runtime/repair27/ss/src，入口和包在 .runtime/repair27/payload。

2026-12-28 23:47 双站及裁判 66fae393a6 上线 c427089，补 SS-03/06/13/22 构筑与对战。实测 SS-13 搜索加入主卡、双席技能与离场、36 局联机、内外各 62 项通过。毕宿修正暂行解释见[起动说明](docs/rules/star_lodge_skills.md)，非战区直接回库待补见[离场说明](docs/rules/star_lodge_leave.md)。

2026-12-28 22:09 双站上线 ebabb90253，a160f4f 接入 Godot 战场[战魂进攻 V2](docs/design/duel_visuals.md#战魂朝向与攻击反馈)和[移出区分页及关闭](docs/design/removed.md)。双样式、弱动效、120 张分页、844×390 Web 双控双方空区关闭及继续操作、双席联机复测和内外各 46 项通过。独立联机房间界面、账号服务及裁判保持原版。

2026-12-28 双站 4d44511e75 和密语同步服务已发布 db16ead，裁判保留 417d17d0a4。密语账号前台 15 秒和恢复焦点拉取，按卡组名合并，旧本机牌组可载入副本后保存。独立双会话、Godot Web 载入与改名删除恢复、回环和公网各 46 项核验通过。旧标签页需刷新。见[密语同步](docs/design/online.md)。

2026-12-28 版本 417d17d0a4 已上线双站和裁判。cd83af2 修复凌操、关羽、七个信风印号、飞翔目标及精灵之枪。25 组本机测试、36 局联机和内外各 46 项通过。G1 逐卡检查 1383 项中 14 项差异与 878c93e 完全一致（G1-08 和旧结界检查），仍待单独核对。

2026-12-28 [五色法力之印](docs/rules/tcg_core_rules.md#法力之印) 4980286 已上线双站和裁判 82d1cbec9c。AI 双席 60 项、240 局 AI、36 局联机模拟及内外各 46 项验证通过。SP-67 无属性产出限制按己方实体卡处理，范围待官方裁定。符文触控测试已改用可见条件按钮，在发布候选与本机均通过实渲染。图鉴、滚动和同卡色彩抽测通过。PR #8 没有独立问题附件，其他待核项见[埋伏](docs/rules/ambush_and_stones.md)与[变幻](docs/rules/shift.md)。

2026-12-28 合入 [PR #8](https://github.com/Nokia-fan/eternal-samsara/pull/8) 的 d2ed17c，保留主线结界与战魂样式。补测并修复防伤选择后暴怒龙卷的移出去向、伤害后抽牌及阴阳二气瓶延迟破坏。见[结算顺序](docs/rules/priority_audit.md#防伤选择后的结算顺序)。25 组测试通过，含 36 局联机模拟。北京时间 19:25 已将 d11923f 的运行时改动合入线上版本，双站和联机裁判从 d9f02107c7 更新至 c2c66684d8。保留线上战场界面和上一版回退点，公网和回环各 46 项检查通过。

2026-12-28 双站和联机裁判已更新至 d9f02107c7。[手牌结界与目标](docs/rules/tcg_core_rules.md#手牌结界与目标) 修复阵营、名称、特征组合、指向和结算复查。原 248 个印号中十个普通魔法、传说启航和榛树精灵已重新分类。[236 个结界印号均验证入链并附着](docs/rules/enchant_cast.csv)。[双方同名触屏选目标](deliverables/战魂攻防/结界选目标.png) 和 36 局联机模拟通过。后续核验冰封血凝的非战魂目标、缺文印号和各卡独立能力，M4-55 见[校核记录](docs/rules/hazel_spirit.md)。

2026-12-28 双站和裁判更新至 65f197d43b，保留两种战魂显示样式。[持续魔法通用施放](docs/rules/tcg_core_rules.md#持续魔法通用施放) 固定场景下非额外、非结界持续魔法从 102 个印号可进场增至 347/347，含 49 个圣域。[逐卡对照](docs/rules/continuous_cast.csv) 只统计施放与留场，结界另列，后续按目标条件和留场能力分别核验。补齐无限神殿、元气爆发、28 张夜月共鸣及超·潜龙和超·银影的相关放置流程。触屏、90 局 AI 和 36 局联机模拟通过。

2026-12-28 已在本机合入 Xeeg幸格 的[战魂朝向与攻击反馈](docs/design/duel_visuals.md#战魂朝向与攻击反馈)，保留手动取景和星武同行。战魂样式可在设置中切换，默认满格插画，横竖整卡可选。两种均支持攻击动画，双入口已更新至 943c3880b1，裁判保留 11107bd991。发布源码见 .runtime/styles-cloud/web/src，回环及公网各 46 项检查通过。

2026-12-28 [额外魔法进场](docs/rules/tcg_core_rules.md#额外魔法进场) 已核对银河空刃（虚华或神眷共 18 张）、五张额外圣域、规则放置和事件进场。18 组回归通过，含双席 36 局 11,358 步。[神键触屏操作](.runtime/extra-magic-tests/M2-93-options.png) · [部署核验](.runtime/extra-magic-cloud/核验/publish.log)。后续核对元气幻兽专用魔法的实卡对应关系、个别墓地移动和进场后的其他能力。

2026-12-28 版本 11107bd991 已上线密语、个人空间和联机裁判。修正 M10-98 仅入额外及 M11-21 先结界后抽牌。见 [幻典构筑](docs/rules/fantasy.md) 和 [灵魂武装](docs/rules/tcg_core_rules.md#玄武与灵魂武装)，回归用例为 test_fantasy_decks 和 test_xuanwu。已有主卡中的 M10-98 需手动移至额外。

[大厅试样 01](deliverables/大厅试样/index.html)于 2026-12-27 完成。卡背与实卡为参考，只新绘对战按钮，未发布。

更新日期：2026-12-28

## 2026-12-28 · G1、G2、S1 至 S3、M1 至 M3 检验和上线

[八包逐卡复测](docs/cards/pack_review.md) · [待核与异文](docs/cards/pack_pending.md) · [G1 判据复核](docs/cards/g1_transition.md) · [实卡和战场对照](deliverables/八包逐卡复测/index.html) · [可填写用例表](deliverables/八包逐卡复测/八包复测用例.xlsx) · [本机开局与自动复测](tests/pack_review/README.md)

北京时间 11:42，两套游戏网页从 `d9c6093128` 升至 `1fb81ec3ad`，裁判从 `8104c70d6e` 同步升至此版。[本机发布源码与核验](.runtime/cards-cloud-20261228/上线核验.md) · [测试明细](.runtime/cards-cloud-20261228/核验/复测清单.tsv)。线上保留原图册、双入口和联机兼容映射。只更新相关运行文件、数据与裁判。未带入其他在研内容，未更新独立公开卡查。下次发布先检查现场与后续记录，复核选择席位、额外阵型指令和翱翔之阵。回退点见服务器手册第 25 节。

逐号检验 756 条，205 个印号有字段变动。M2-105 恢复虚空伏击，M2-106 补回生灵涂炭。没有批量迁移牌表。G1 首轮原判现为 1,721 / 1,750，29 项不符及 21 项未产生另附复核。其余 672 个基础场景和 925 个专项与 G1 原场景合计 1,825 场。使用 `python3 tests/pack_review/manual.py M1-117.rider1` 可直接开局。G1-29 调整版本、G2-55 护卫例外、缺失原印及其他异文详列待核表。

发布源码复核 1,825 场，另有 45 组回归、36 局裁判模拟、10 项服务与房间测试，使用临时身份检查双人和旁观。两入口各 151 项、裁判 323 项，公网及回环各 24 项访问检查通过。浏览器 925 个专项的初次读图差异另保留 4 个补测，均已显示。未测实体安卓手机。[完整离线包](deliverables/永恒之轮-八包逐卡复测.zip)。

## 2026-12-28 · 双入口与联机裁判上线

北京时间 10:46，[密语账号版](https://homekey.top/wheel/)与[个人空间版](https://homekey.top/eternal-wheel/)同步从 `fba5bd114f` 切至 `97760c269b`。以上一版网页源码为底，合入主线 `fa5dba1..9b4df8e` 的 48 个运行文件差分和 9 个印号的卡库校订。保留联机大厅、同名连锁、多张移出、S9-111 与 S6-04 的线上处理。未更改起手重抽，未发布本机并行校订、星武剧情扩展或大厅试样。

额外卡组使用阵型须按 `extra_formation` 入链。裁判只在生成浏览器操作时将来源显示为 `extra`，确保旧版联机界面能从牌堆详情操作。下次发布应从本次独立源码与现场版本进行比对，保留这项映射。本机另有 `choice_player` 等开发改动，勿用发布版整文件覆盖。联机显示兼容补丁与验证材料已另存，开发源码和暂存区未改。

[发布核验与复测入口](.runtime/cloud-pr567-20261228-97760c269b/上线核验.md) · [测试明细](.runtime/cloud-pr567-20261228-97760c269b/核验/发布测试.tsv)。本次 89 项 Godot 回归、36 局裁判模拟、10 项账号和房间测试通过。两站各 145 项、裁判 147 项哈希通过，公网和回环各 20 项 HTTPS 检查通过。回退点与操作见服务器手册第 25 节。

## 2026-12-28 · 三国替换、武装搭载和实卡结算

已整合 #5 三国战魂替换、#6 玄武与载具搭载、#7 战斗与变幻。两方都有先攻时由攻方先造成伤害。搭载、变幻与解放保留乘员的伤害、攻击记录和附属卡。先攻造成的破坏若被无效，存活的守方仍可反击。战斗记录等玩家完成保护选择再显示。变幻后继续追踪已指定的战魂、临时控制权和已生效的搭载改写。

[实卡复测与待补入口](docs/rules/priority_audit.md) · [破坏与反击](tests/test_destruction_follow.gd) · [载具变幻](tests/test_vehicle_shift.gd) · [同名乘员与附属卡](tests/test_mounted_attachments.gd) · [法力与免疫](tests/test_rule_interactions.gd) · [阵型和战斗记录](tests/test_priority_ui.gd)

本机沿用 VehicleGroups 保存乘员和附属卡。毒浪与黑龙的保护、龙骨枪的追加伤害和 SP-144 的乘员保护都经过双座位复测。额外卡组的阵型使用接入联机裁判的响应流程，[联机测试](tests/test_online.gd)覆盖 M1-145、WD-96 使用前隐藏、入链、双方让过、公开与同回合限制。此处记录合并阶段，随后独立发布的范围见上方双入口记录。

## 2026-12-27 · S9-111 宣言与结算分离修复上线

北京时间 22:27，[密语账号版](https://homekey.top/wheel/)和[个人空间版](https://homekey.top/eternal-wheel/)均由 `415bde37b3` 升级至 `fba5bd114f`，服务端无头裁判 `/opt/wheel-online/current` 同步切换至 `releases/fba5bd114f`（远端备份 `/root/ew-s9-111-fba5bd114f/backup/`）。

- 移除 [PrintDraw.gd](core/PrintDraw.gd) 中 `S9-111 昂贵的预言` 宣言时的 `remaining < 2` 拦截，按设计师说明与白皮书 1.22 §826.4 区分宣言入链与结算执行：手牌 3 张（两张 `M3-96` + 一张 `S9-111`）现可依次宣言连锁 `M3-96` → `S9-111` → `M3-96`，逆序结算为 0 手抽 2 → 弃 2 检 1 → 1 手抽 2（共 3 张手牌）；若结算时手牌仍不足 2 张则不舍弃、不检索直接送墓。
- 同步更新 [runes_and_angels.md](docs/rules/runes_and_angels.md)、[test_rune_deck.gd](tests/test_rune_deck.gd)、[test_battle_window.gd](tests/test_battle_window.gd) 与 [test_multi_trigger_and_copies.gd](tests/test_multi_trigger_and_copies.gd)；5 组关联回归零 `SCRIPT ERROR` 通过，隔离源码通过新回归，两站 SHA-256、`www-data` 可读、四项服务 `active` 及 6 项匿名 HTTPS 边界通过。

## 2026-12-27 · 多张移出触发与同名卡同连锁修复上线

北京时间 21:17，[密语账号版](https://homekey.top/wheel/)和[个人空间版](https://homekey.top/eternal-wheel/)均从 `121964125f` 升级至 `415bde37b3`，服务端无头裁判 `/opt/wheel-online/current` 同步切换至 `releases/415bde37b3`。沿用联机界面 `online.cad2e7a9c56e.js`、卡背 `card-back.74a0a1fe349f.webp`、八套主题与登录边界，保留旧包 `121964125f`。本次隔离构建位于 `.runtime/multi-trigger-20261227/`，远端备份在 `/root/ew-multi-trigger-415bde37b3/backup/`。

- **移出与舍弃触发逐条结算**：`PrintDuel` 中移出、舍弃与战区移动触发改用 `is_same()` 按事件对象身份消费，防止多张同名牌（如多张 `S12-C03`～`C06`）同时移出或连锁移出时旧回调误消后续触发；补齐 `S6-02`/`S6-03`、`S7-58`/`S8-45`/`S9-46`、`S11-C09`/`S9-121`、`G2-222`、`S7-41` 触发及 `CardEffectRuntime`/`DamageResolver`/`PrintDuel`/`PrintSpells`/`PrintG1G2` 中遗漏的 `queue_banish_trigger`/`discard_card` 入口；`M9-64` 支持墓地多张逐一选择回手；`DuelArena` 关闭弹层先 `remove_child` 再 `queue_free`，避免连续触发弹层重名。
- **非唯一/非回合唯一同名卡与多技能单位同连锁**：`EffectChain` 新增 `source_slot` 区分同张持续魔法在不同魔法槽的起动；`DuelArena` 详情栏起动补传 `source_unit`；`S12-C01`、`M1-72`、`M8-07` 按技能项区分在链状态，同一技能不重复入链、不同技能可同链响应；手牌剩余同名副本不再因前一张已在连锁中被误拦；`S6-04` 补齐旧版「变化」语法及免计回合一次变幻限制。
- **验证**：新增回归 [test_multi_trigger_and_copies.gd](tests/test_multi_trigger_and_copies.gd)，28 组 Godot 核心/界面/联机测试与 10 组房间/账号 Python 测试全过；隔离导出源码单独通过 `test_multi_trigger_and_copies.gd` 与 `test_s12.gd`；两站 SHA-256、`www-data` 可读、`wheel`/`wheel-online`/`nginx`/`secure-login` 服务状态与 6 项匿名 HTTPS 边界（200/401/303）校验通过。

## 2026-12-27 · 双入口多人房间上线

北京时间 18:58，[密语账号版](https://homekey.top/wheel/)和[个人空间版](https://homekey.top/eternal-wheel/)从 `dc6c30657d` 切到 `121964125f`，联机界面 `online.cad2e7a9c56e.js`。保留持续魔法区和 CB-01 版本。两个入口共用房间，个人空间有独立身份。主界面可设置昵称，一键开房自动入座，房号独立。房主进房后可调规则，两个席位各自选卡组并准备，旁观者只收到公开战况。[玩法](docs/design/online.md) · [房间截图](deliverables/联机实测/对战房间.png) · [手机观战](deliverables/联机实测/观战视角.png)

本次从已核对的上版 Web 源码增量构建，保留本机其他未发布修改。完整构建现场在 `.runtime/multiplayer-20261227-7LmrmJa1/`，`web/src` 与 `web/out` 对应网页，`server6/project` 对应同源裁判，`release/deployed-check.sha` 为两站各 129 项校验清单。新导出先核对实际线上版本，保留带版本的联机 JS、卡背和登录注入点，核对登录后、个人空间及匿名边界。变更核心与卡库时同时生成裁判包，见[构建与复测](docs/architecture/system_design.md#多人模式与服务端裁判)。重启房间进程会清空活跃房间与对局，昵称及递增房号保留。

隔离环境使用两个全新密语身份和模拟已登录的个人空间身份核对入房、满座观战、规则、刷新回座、对局、认输、房主交接和改名持久化。正式服务器的隔离 Nginx 与裁判完成开局复测，公网及回环各检查 12 项 HTTPS 登录边界。未读取真实用户会话或代用个人空间凭据。运维手册第 25 节记录服务、数据及回退流程。

[联机验收记录与十张截图](deliverables/联机实测/验收.md)。账号与房间 10 项回归通过，发布版裁判用 18 副预组完成 36 局。双向开房、个人空间担任房主、刷新后找回准备和跨设备自组卡组均已验证。当前工作区另有四处并行校订的卡名与游戏数据不同，详见验收记录。发布前后的游戏卡名一致，未改动核对表。

## 2026-12-27 · 持续魔法区上线

北京时间 18:40，[账号版](https://homekey.top/wheel/)和[个人空间版](https://homekey.top/eternal-wheel/)由 ea8d9f2863 更新到 dc6c30657d，主线与本机 [8291e0b](https://github.com/Nokia-fan/eternal-samsara/commit/8291e0b7cc2d8b1a0a7f8c00156c0d994471b9e9)。新包沿用线上 CB-01 美术与八套主题，仅替换入口和带版本号的游戏包。后续构建请先核实线上实际包和[本次导出源码](.runtime/magic-fan-20261227-gOCGmYCs/web/src/)。

魔法区张数不封顶。最新一张在前，向左拖动查看旧牌，右滑或点箭头返回。点牌面打开上下滚动的在场清单，结界另列。保留场上唯一、M10-99 只补到三张「梦境」和命运之海的隐藏规则。主线 77 组、本地 91 组通过。三档模拟触摸和桌面对局验证第 13 张魔法、长列表滚动和起动，未测实体手机。两站各核对 127 项，升级前后临时账号的主题、卡组、收藏和存档版本检查通过。[实测画面](.runtime/magic-fan-20261227-gOCGmYCs/复测.html) · [核验](.runtime/magic-fan-20261227-gOCGmYCs/上线核验.txt)

## 2026-12-27 · CB-01 大厅修订已上线

18:03（北京时间），[账号版](https://homekey.top/wheel/)和[个人空间版](https://homekey.top/eternal-wheel/)从 `ff08d02d2d` 切至 `ea8d9f2863`。在「主题 → 执刃」用「下一幅」切到阿尔法（原种）。[实卡和漫画扉页对照](deliverables/执刃大厅/CB-01复核/index.html) · [1920 × 960 原图](deliverables/执刃大厅/CB-01复核/阿尔法原种·实卡修订.png) · [上线画面](deliverables/执刃大厅/CB-01复核/云端回读·大厅.png) · [上线核验](deliverables/执刃大厅/CB-01复核/上线核验.txt) · [大厅对照包](deliverables/永恒之轮-大厅对照.zip)

原卡决定人物比例和四处暖色尖片的位置与遮挡。扉页补支撑腿三环、落地靴尖、落影和脚前金刃。题字挡住的局部及横向延伸由项目补绘。尖片名称及功能未定。替换大厅背景和执刃预览，调整该图的取景、底渐变和缩小过滤，取消水波。独立的《原种之影》及其他主题不变。[依据和范围](docs/design/art_review.md#cb-01-单图复核--2026-12-27)

两站各 127 项校验通过。回读的入口、包、背景和实卡小图相同。原实卡大图的边框不同，已保留。抽查无损原图 17 处像素，四种尺寸各 22 处取景，七种尺寸核对对照页。大厅回归与 Chromium 触屏通过。分别用两站回读文件在隔离账号下升级和刷新，原画模式截图相同，收藏、卡组及存档版本不变。未登录线上个人账号。下一版打包请以[本次导出源码](.runtime/cb01-launch-20261227-r7IyP4Is/web/src/)和[发布清单](.runtime/cb01-launch-20261227-r7IyP4Is/release/deployed-check.sha)为基线，保留按需下载的 `origin.c522e64dd79c.webp`。本次只更新大厅资源和显示，未推送 GitHub。

## 2026-12-27 · 星武装机剧场听校、重排与五段关卡复核

[离线资料索引](/mnt/M/Workspace/Archives/永恒之轮/星武装机CV剧场-20261227/资料索引.html) · [完整资料包](/mnt/M/Workspace/Archives/永恒之轮/星武装机CV剧场-20261227.zip) · [压缩包校验](/mnt/M/Workspace/Archives/永恒之轮/星武装机CV剧场-20261227.zip.sha256) · [逐句听校](/mnt/M/Workspace/Archives/永恒之轮/星武装机CV剧场-20261227/听校.html) · [可编辑稿](/mnt/M/Workspace/Archives/永恒之轮/星武装机CV剧场-20261227/文稿/星武装机·三份录音听校稿.docx) · [出处与校注](docs/worldview/stararms_cv.md) · [剧情读本](deliverables/星武装机·情节梳理.pdf) · [五段实机对照](deliverables/星武装机前期/剧场复核.html) · [逐关取舍](docs/design/stararms_review.md)

- 三份原件的下载件、独立资料卷与 GitHub 草稿回读一致。原声仍留在资料区。听校 17 场 199 条，其中 28 条需复听。读本 24 页。离线索引可查 92 张对读卡图。修订前后的稿件均留存，手记和游戏导出不含音频。从成品包重新解压，1,533 个文件逐项校验通过，另有校验清单。包内对读、听校、图文复核和两段网页试玩均可离线使用。
- 当前剧情看[分线重排](docs/worldview/stararms_outline.md)。刑事课案件、独白与校园 3102 行动的联系未证实。静透露来意在第三弹 06:45，小怜误会在 08:06，正篇到 09:32。09:42 后才是下回预告，断铐结果另见 M9-17。天罗八阵图单列。保健室撤离是后续提案，未增加正式关卡。
- Godot 选关新增 12 页[剧场手记](scenes/StarTheatre.gd)。原三关分属日常番外、撤离演练「谁来断后」及拟态训练，原胜负规则与存档键不变。[同行网页](deliverables/星武同行/index.html)救援增加先让路、等她求助再断铐的选择，廉贞交锋独立。早先记录的三关视频和分段听读页保留为初版。
- 已在隔离资料目录通过 `star_theatre`、`star_campaign`、`star_ui`、`chapter_art`、`story_flow`、`star_balance`。640 局输出与改前一致。12 套牌组码往返、496 组网页组合及 4 组纯魔法手牌通过。独立 Web 导出模拟 844×390、740×360 触控，手记跳转、卡图与返回正常。未测实体手机，未执行线上发布。待补下一回台本或原声、正式配音表。

## 2026-12-27 · G1 逐卡检验与卡文校勘

[图文与实机操作](deliverables/G1逐卡检验/index.html) · [逐卡报告](docs/cards/g1_review.md) · [校勘与判读](docs/cards/g1_proofreading.md) · [复测工作簿](deliverables/G1逐卡检验/G1复测用例.xlsx) · [运行方法](tests/g1_review/README.md)。只检验和记录，未修改游戏或发布。G1-01 至 83 加 SP-37 共 84 条，71 条主项偏差、4 条组合偏差、9 条已测效果符合。按同号实拍与官方调整核对，12 条优先校勘，21 的注释及 29 的调整适用范围保留推断。

主表 `36927cc` 加当时工作区。228 个固定局面在 Godot 4.7 桌面和 Chromium 手机视口比对。共 1,767 项，231 项明确差异、7 项版本、2 项前置。同一偏差可影响多项。两次后续补丁复核到 `2b466fe` 及 `ff08d02d2d` 的本地发布源码，主表读数相同。另测交战中打出瞬间、命运的相会长菜单。复查可从 `10-SP37`、`25`、`52.twin`、`60`、`76.full` 开始。水龙、模仿之影另缺图。未接真实手机。

## 2026-12-27 · 效果选项滚动上线

北京时间 16:43，[账号版](https://homekey.top/wheel/)和[个人空间版](https://homekey.top/eternal-wheel/)由 b9bebee897 更新至 ff08d02d2d，主线 [2b466fe](https://github.com/Nokia-fan/eternal-samsara/commit/2b466fe5924a5a75e8b54ee511e86eb98ef570f1)。沿用线上八主题和资源，仅更新四个对局界面脚本。后续发布以[该版导出源码](.runtime/effect-scroll-20261227-majuHwN0/web/src/)与两站实际版本为准。

效果选项、结算顺序和侧栏可上下拖动，响应条与牌堆可以横滑。检索最后一项、残酷天使第 12 项和第 11 张灵石均通过。主线 76 组、本机 90 组通过，另测三组图形界面。浏览器用三种尺寸模拟触控，未测实体手机。临时存档核对罗尼亚主题、50＋12 卡组、收藏和版本。两站各 127 项通过，登录正常。[复测画面](.runtime/effect-scroll-20261227-majuHwN0/复测.html) · [上线核验](.runtime/effect-scroll-20261227-majuHwN0/上线核验.txt) · [清单](.runtime/effect-scroll-20261227-majuHwN0/release/deployed-check.sha)。回退位置见运维日志。

## 2026-12-27 · 交战响应与符文补丁上线

北京时间 16:10，[账号版](https://homekey.top/wheel/)和[个人空间版](https://homekey.top/eternal-wheel/)从 `e13df2f3a2` 更新至 `b9bebee897`。GitHub 主线 [021919d](https://github.com/Nokia-fan/eternal-samsara/commit/021919dc2ae5d4c76bdf7595f8f0cc7c410f67bb)。本次基于八主题大厅的发布副本，只替换五个规则脚本。下一次更新请核对两站当前版本和[导出源码](.runtime/combat-response-20261227-U0j0YiFc/web/src/)，保留主题和存档。

补齐双方手牌的交战瞬间检查，修复全能符文重复换牌、禁名变幻丢牌。主线含复测 75 组、本机合并副本 89 组通过。临时账号保留罗尼亚主题、50＋12 卡组、收藏和存档版本。每个入口均通过 127 项检查，登录保护正常，未操作真实玩家存档。移动端用模拟触控，未测安卓真机。[复测报告](.runtime/combat-response-20261227-U0j0YiFc/复测.html) · [上线核验](.runtime/combat-response-20261227-U0j0YiFc/上线核验.txt) · [发布清单](.runtime/combat-response-20261227-U0j0YiFc/release/deployed-check.sha)。回退位置见运维日志。

## 2026-12-27 · 星武装机 CV 音频归档

本机下载目录的「永恒之轮·CV剧场-20261227」保留三份原音频和[听读索引](/home/sigma/Downloads/永恒之轮·CV剧场-20261227/听读索引.html)。项目 GitHub 的 [Release 草稿](https://github.com/Nokia-fan/eternal-samsara/releases/tag/untagged-a3626b2399cf199f0947)只存原音频及原名、大小、校验值。三件回读的 SHA-256 全部相符，共 124,444,625 字节。见[回读记录](.runtime/cv-archive-20261227-50lrrc/remote-verified.json)。未公开发布，未接入对战、关卡或世界档案。

- 《天罗八阵图》为战术通信片段，可对读 M8-77。文件名中的“战斗场景1”不足以证明它是第一弹。
- 第二弹内嵌标题为《永恒之轮·星武装机系列·刑事线剧情》。04:37 提到 2012 年事件和失去首领，06:22 后有代配说明及阎沙华日语特典。首领姓名和姐妹关系未证实。
- 第三弹校园线可用 3102 与 M9-18 对上莫怜。01:39 起是保健室，06:42 诸葛静说明保护星轮的来意，09:42 转为下回预告。不要把预告、实卡 M9-17 的结局与本集已经演出的情节混写。

本机两套语音识别与卡图交叉核对。Chromium 实测三种宽度，320 与 390 像素触控模拟均逐段通过 23 处跳转及暂停。发行方、正式配音名单与剧场所据版本待原始节目单或刊载信息核对，暂单列为声音资料。

## 2026-12-27 · CB-01 横幅单图复核

[前稿的原卡、漫画扉页及横幅](deliverables/执刃大厅/CB-01复核/扉页版对照.html)。有妖气第 35 回目录为《致命曙光》，转载扉页印《绝命曙光》。同画可确认为一腿横折、支撑腿三环、靴尖点地。早先将后腿藏到卷浪后面的判断已撤回。题字遮住的踝甲局部和横向背景为补绘。[回名与依据](docs/worldview/creator_sources.md#第-35-回扉页与-cb-01)

本次只交付 CB-01 候选横幅。隔离副本实测两种横屏、14 处轮廓与原画取景。浏览器验证五种视口、两种来源与三组局部。未换游戏源图、画册或线上版本。后续接入时需同步更换此图的取景与预览，否则会压住靴尖。[该图取景差异](.runtime/cb01-review-20261227-2o643MjL/CB-01-preview.patch)与[对应回归](.runtime/cb01-review-20261227-2o643MjL/CB-01-proof.gd)保存在本地。

## 2026-12-27 · 八主题大厅与按钮

北京时间 15:34，[账号版](https://homekey.top/wheel/)与[个人空间版](https://homekey.top/eternal-wheel/)从 `ec9868713d` 更新至 `e13df2f3a2`。从前版的实际导出源码单独构建，保留符文、额外放置及对局改动。下次发布先核对线上版本及[本轮源码](/mnt/M/永恒之轮/.runtime/hall-split-20261227-nQ7DOi5o/web/src)，勿用旧版覆盖。[发布清单](/mnt/M/永恒之轮/.runtime/hall-split-20261227-nQ7DOi5o/release/deployed-check.sha)每站 127 项，回退位置见运维日志。

底栏使用五个功能入口和一个主题徽章。希望圣域、罗尼亚和执刃已拆开。罗尼亚双画独立字标、配色和光效，执刃三幅保留原卡可见姿态。主按钮、功能图标、难度与通用弹窗按钮均已更新。旧版圣域分支设置在读取时迁移。详见[画面与参照卡](deliverables/执刃大厅/index.html)、[实机轮播](deliverables/执刃大厅/实机轮播.mp4)和[复测说明](docs/design/art_review.md#罗尼亚与执刃大厅)。两版画册已重打包并解压核对。

19 项 Godot 回归通过，浏览器验证大厅、故事、小屏触控、实卡查看及暂停与恢复。隔离账号验证旧设置升级、刷新保留所选画面、卡组和收藏不变，并以 50 + 12 的已存卡组进入对战。线上核文件、权限和进程，未读写真实玩家的账号或存档，未覆盖 Android 真机。

## 2026-12-27 · 符文与堕天使

北京时间 15:15，[账号版](https://homekey.top/wheel/)与[个人空间版](https://homekey.top/eternal-wheel/)由 6ea096150d 更新至 ec9868713d。主线 [36927cc](https://github.com/Nokia-fan/eternal-samsara/commit/36927cc4730d82218836d9f0d12901997931f3ec)。在正式大厅基础上合入对战、卡牌和界面改动，保持主题、引擎、图片、登录服务及玩家存档。下次发布请核对现网与[本次清单](.runtime/rune-feedback-20261227-Y7qoaA/release/deployed-check.sha)、[对应工程](.runtime/rune-feedback-20261227-Y7qoaA/web/src/)。两站各 127 项校验、包体解压和未登录访问检查通过。

[原牌组码](.runtime/rune-feedback-20261227-Y7qoaA/符文与堕天使.txt) · [操作图解](.runtime/rune-feedback-20261227-Y7qoaA/验收.html) · [离线图解包](.runtime/rune-feedback-20261227-Y7qoaA/符文与堕天使·操作图解.zip)。主线 75 个、本机 89 个测试脚本全过，另跑[新旧规则及换边对战](.runtime/rune-feedback-20261227-Y7qoaA/probes/rune_sweep.gd) 96 局共 1539 回合，逐卡核验双方区域。浏览器隔离账号验证旧版升级、重新登录、主题、收藏、卡组和存档版本号，实测原牌表开局。保存同名卡组前记得改名。

[牌表和核对依据](docs/rules/runes_and_angels.md) · [操作](docs/cards/print_play.md#符文与额外放置) · [结算测试](tests/test_rune_deck.gd) · [触屏测试](tests/test_rune_ui.gd)。复测以 50 主卡、12 额外为准。SP-47 和 SP-48 依箭头左侧门槛放置，选战位才执行，自动让过保留所有合法响应。M6-92 按官网勘误，物理效果伤害分类依据白皮书 1.22。SP-47 印刷名待高清图复核，毕业演出不足四种时的处理见规则页。存档格式与大厅资源不变。

### 交战瞬间与符文结算

按白皮书 503.7.a 补齐双方的[瞬间手牌检查](tests/test_battle_window.gd)，覆盖[自动让过](tests/test_auto_pass.gd)和[手动让过](tests/test_duel_layout.gd)。[牌组测试](tests/test_rune_deck.gd)检查全能符文一次起动只换牌一次、变幻禁名时保留原组群。[触屏测试](tests/test_rune_ui.gd)检查 SP-48 交战选取三张同名结界时的取消与重选。未改主题、卡组码和存档格式。

### 效果选项滚动

在效果弹窗、战场侧栏和牌堆的动作列表里，可以按住选项上下滑动。响应条和牌堆支持左右滑动。[触屏回归](tests/test_effect_scroll.gd)用「昂贵的预言」检索 47 张牌中的最后一种、用「残酷天使」选择第 12 项，横滑到法力区第 11 张并起动灵石，另测拖回原位、系统取消、放弃、结算顺序和手牌调整。只改界面输入，不改合法目标、优先权、主题或存档。

## 2026-12-27 · 持续魔法区与在场清单

撤销魔法区的三格上限，结算时放置。保留攻防区各三格、同名限制、M10-99 的梦境计数和命运之海的非公开规则。魔法区左滑看旧牌，点选后可上下滑动清单，结界标明基础卡。[操作](docs/cards/print_play.md#查看持续魔法与结界) · [规则](docs/rules/tcg_core_rules.md) · [触屏回归](tests/test_magic_fan.gd) · [规则回归](tests/test_rune_deck.gd)

## 2026-12-27 · 孙尚香与左慈

已接入 P3-S09 孙尚香与 SP-113 左慈的替换。可用左慈换入朱然，检索孙尚香后选石并抽牌。卡号、时点和去向见[三国战魂进场与替换](docs/rules/ambush_and_stones.md#三国战魂进场与替换)。运行 `godot --headless -s tests/test_three_kingdoms_exchange.gd` 可复测两个座位、同名副本、额外法力石、手动选择与自动让过。另测左慈装备狂暴之斧后仍可解放。风水重复计数仅用构造局面回归，昊融的西游构筑限制照旧。

## 2026-12-27 · 无可用响应时自动让过

北京时间 14:07，[账号版](https://homekey.top/wheel/)和[个人空间版](https://homekey.top/eternal-wheel/)均从 da8ff745a6 升级至 `index.d663e4c0a5.pck`。主线 [2c221e5](https://github.com/Nokia-fan/eternal-samsara/commit/2c221e58be343e8bf21705483c3d9962eee87e1f)。从上一版线上工程只移入六个界面文件的差异，保留线上主题和存档服务。本机进行中的大厅和星武剧情未随本次更新上线。

主线 73 组、本机 87 组通过，含 7,803 项规则测试。浏览器触控确认关闭偏好后刷新仍停在抽牌前，点响应条可恢复自动让过。两个入口各校验 122 项文件，登录保护、服务进程和图片目录未变化，未操作生产存档。隔离账号升级前后复核星武主题、收藏、卡组及存档版本号。[实测截图](.runtime/auto-pass-20261227-yvUNJq/验收.html) · [线上文件校验清单](.runtime/auto-pass-20261227-yvUNJq/release/deployed-check.sha)

实卡对局沿用玩家的操作偏好，新玩家默认开启。对局菜单和响应条可随时切换。只有灰色手牌时直接让过，场上有可起动的战魂、灵石或其他合法选项时仍会询问。连锁结算后重新判断，手牌调整仍由玩家选牌。

[使用说明](docs/cards/print_play.md#回合开始与抽牌) · [自动与手动模式回归](tests/test_auto_pass.gd)。专门检查逐次点击的用例显式关闭自动让过。用临时用户目录并设置 `EW_DUEL_PREF_TEST=1` 可验证触屏开关和偏好写盘。

## 星武装机前期三关 · 2026-12-27

[试玩说明](deliverables/星武装机前期/试玩说明.txt) · [初版三关实机录像](deliverables/星武装机前期/三关实录.mp4) · [设计、依据和复测](docs/design/stararms_opening.md)

本机运行 `bash 试玩星武装机.sh`，或在大厅「剧情章节 → 星武装机 → 选择前期关卡」进入。玩家沿用自己的称呼和合规实卡组，与星轮一起切磋、迎击和尝试拟态。对手来自原牌表 02、01、03。独立网页的莫怜与廉贞战仍在原处。片段顺序未定稿，旧设转述未写进剧情。

[关卡资源](data/cards/stararms/)与[对手牌组](data/cards/star_rivals.json)由 StarCampaign 载入。StarBattle 监听己方行动、成功充能、生命下降和回合末效果。StarDock 挂在战报栏，同行出击沿用守卫与响应。普通战场不增加槽位。剧情进度独立保存在本地，只记称呼、所选牌组和通关片段。网页构建的字库扫描已含 .tres。

Godot 4.7 下三个关卡测试和原有 30 项相关回归通过，含自组牌实际点按连续过关、五套预组 640 局固定种子演练。Chromium 在 844×390、740×360 横屏验证迎击、拟态、返回和刷新进度。12 套 ES 卡组码往返及旧试演用例通过。仅本地构建，无线上变更。真人试玩可先看第二关拦截提示是否易懂、白泽能否提供足够的速攻收益。过场保留分镜建议。

## 双入口发布 · 2026-12-27 13:32 北京时间

[账号版](https://homekey.top/wheel/)和[个人空间版](https://homekey.top/eternal-wheel/)均已切换至 `index.da8ff745a6.pck`，含 PR #4 的额外法力石及重开修正。进行中的对局可在打完后刷新页面。原来已保存的合规卡组无需重存。旧版游戏包 f9d734ce68 仍可供已打开的页面读取。此次保留线上主题，没有发布本机在做的其他大厅和剧情。

两端各 122 项 SHA-256 校验通过，网页包可解压，服务进程、登录和存档脚本、主题图片与卡图目录均未变。未操作生产账号或存档。隔离账号在旧版保存卡组与收藏，选用星武装机主题。更新后主题保留，账号存档版本不变。空白浏览器重新登录同一测试账号可读出原卡组、收藏和两水一火。[复测截图](.runtime/pr4-merge-20261227-HSs5Pq/验收.html) · [文件校验清单](.runtime/pr4-merge-20261227-HSs5Pq/release/deployed-check.sha)

## 星武装机旧设补遗 · 2026-12-27

[星武装机旧设与废案补遗 TXT](deliverables/星武装机·旧设与废案补遗.txt) · [逐图线索与实卡对读](docs/worldview/stararms_recollections.md)

六张补充图属同一讲述者，末两张有重合。按现有官网存档和实卡分列怀表、廉贞、失落圣诞与后续转折。未取得原始设定集，阎沙华原名的字形、姐妹关系、人物生死和幕后人的姓名待核，不能合并不同版本。[同行提案](docs/design/stararms_companions.md)另有巨门代受与怀表留字的备选写法，既有试演、牌表、情节 TXT 和 PDF 未改动。后续优先核对怀表旧照、废案保留范围与巨门实际战果。

## 星武装机同行试演 · 2026-12-27

[星武同行试演](deliverables/星武同行/index.html) · [12 套对手牌表和卡组码](deliverables/星武同行/敌方专属卡组.txt) · [同行位、援助与过场提案](docs/design/stararms_companions.md)

玩家以自己的昵称和卡组参战。独立同行位由星轮、诸葛静交接。救援莫怜时解开两处丝结，决战廉贞时玩家与同伴分别行动，条件满足后发一张本关援助。试演仅读取本地卡图与索引，未改 Godot 战场、AI 预组库、收藏或线上服务。关卡和台词为改编，章节待定。

12 套主卡组各 50 张，TXT 卡组码经项目 DeckManager 导入、构筑校验、导出往返通过。112 套预组与 12 套对手牌组各测两名同伴和两段战斗，共 496 种组合，另测全魔法手牌。Chromium 桌面和触屏模拟共六种尺寸通过。复测命令见提案。仅救援、决战有简化操作，未验证整套实卡技能和正式 AI 战力。后续可先用救援验证规则接入。

## 星武装机情节整理 · 2026-12-27

[星武装机情节梳理](docs/worldview/stararms_outline.md) · [纯文本情节稿](deliverables/星武装机·情节梳理.txt) · [插图阅读版](deliverables/星武装机·情节梳理.pdf)

情节以轩辕星轮、诸葛静、小黄和莫怜为主。官网专题的 2016、2019 两次快照内容一致，校验值与[官网清单](docs/worldview/official_source_index.json)的 `world3` 相符。TXT 按故事顺序整理，交战经过与店前重逢分段标注为试写。资料稿可回看 83 个卡号的图，PDF 共 8 页，末页收录 7 条官网存档链接。

[M9-17](archive/M9-17.webp)明确由星轮打破手铐，未说明谁操作 M-NOVA、莫怜还记得谁。[SP-64](archive/SP-64.webp)没有写出受保护的城名。第 7 页《店前的台阶》是项目试写，不能据此给正式剧情定年或认定断铐与护城同场。教程仅核到官网新闻标题。章节由策划另定，过场待选，未改动游戏、规则或世界档案。

## PR #3 上线记录 · 2026-12-27

[账号版](https://homekey.top/wheel/)和[个人空间版](https://homekey.top/eternal-wheel/)当时使用 `index.876c164b90.pck`。GitHub 已合并 [PR #3](https://github.com/Nokia-fan/eternal-samsara/pull/3)（b7364c3），后续提交 944d4d4 修复巴尔封锁同名新进场时误拦场内换区，以及风压配合鸟战魂的禁移。重建还需保留本机美术与设置界面调整。上一版 4f02b1912d 已备份。

[主线测试](.runtime/pr3-20261227/finalprsuite) 70/70，[含美术整合测试](.runtime/pr3-20261227/finalartsuite) 78/78，[Web 触控测试](.runtime/pr3-20261227/smoke) 两尺寸通过。浏览器实测旧规则先手 7 张不抽，在局内切换规则并重新开局后按新规则发 5 张，双方让过后抽至 6 张。

两端各按[核验清单](.runtime/pr3-20261227/deployed-check.sha)比对首页、压缩包、100 幅外置插画和 9 对修正原图与缩略图，共 120 项，均一致。匿名入口分别返回 200、303，游戏包和插画分别返回 401、303。未登录生产账号，未改存档服务。

## 载具搭载

[每辆载具独立起动一次](docs/rules/tcg_core_rules.md#载具搭载与现在女神)。现有玄武测试同时复测两辆同名逆戟鲸、同名乘员、现在女神改写及触屏响应。

## 2026-12-27 · 玄武与灵魂武装

GG2015-01、02 已按原卡恢复双斜线数值。两水两无时点手牌再点空战位可通常使用，点选专用结界则直接给玄武装备。场上结界与解放共享起动次数，响应时可用 M12-32 改写。见[规则和范围](docs/rules/tcg_core_rules.md#玄武与灵魂武装)与[触屏及结算回归](tests/test_xuanwu.gd)。另测两座位在失去加成前已受 5、6、7 点伤害的去向、变幻继承武装解放与改写，以及明置战魂的重新盖放与解放选项并存。核对 AS-19 的单值攻防、M10-59 和 DF-61 的解放限制及 M11-21 的两风条件。

## 2026-12-27 · 额外法力石

[PR #4](https://github.com/Nokia-fan/eternal-samsara/pull/4) 已合并至 [1acf07a](https://github.com/Nokia-fan/eternal-samsara/commit/1acf07a41adce6ba58d8e8effa581189ecc416ef)，含原提交 307a0a2 和修正 7470b04。独立目录下主线 72 组、本机整合版 82 组通过。保留线上 f9d734ce68 的星武大厅与全部主题，单独构建 da8ff745a6，两个入口均已部署。Chromium 触屏模拟中，保存同名预组后刷新，先手让过后由 5 张变 6 张，放一张水石后重开又可选两水一火。切换旧规则后重开，先手保持 7 张且无额外下石入口。

构筑器选择实卡预组后，点「法力石」可以筛选六种通用法力石。主页从显示的当前卡组开局，构筑器直接出战使用本次编辑的清单。新规则的额外下石按己方余量逐张结算，不能替换属性。详见[下费说明](docs/rules/ambush_and_stones.md#额外法力石)和[回归测试](tests/test_extra_stone_stock.gd)。

重开回归通过战场按钮和确认框重载场景，检查主页选用的卡组不会被旧临时清单替换。补充核对了实卡 EL 和演示石、含备牌的出战校验、卡组改名及 AI 预组选用。名称末尾的 `.json` 作为名称的一部分保留。重新进入构筑器优先加载已选卡组，避免与同名内置预组混淆。「直接开战」不覆盖命名存档。见[出战与存档回归](tests/test_duel_deck.gd)。在临时空目录运行写盘用例，未改动正式存档。

## 2026-12-27 · 新旧规则

在「设置 → 对局与操作」中分别选择新规则、旧规则或自由练习。首次开局和恢复默认时使用新规则，保留玩家已明确保存的选择。每局发牌时锁定双方的规则。旧规则起手 7 张、先手首回合不抽、上限 7 张，仅手牌充能。新规则起手 5 张、先手首回合抽 1 张、上限 8 张，可从手牌或额外卡组中携带的法力石下费，通常充能合计一次。两个版本都保留整手重抽和抽牌前的优先权窗口。详见[对照表](docs/rules/ambush_and_stones.md#起手与充能)和[设置切换测试](tests/test_duel_rules.gd)。

## 2026-12-27 · 命运之海

M11-80 由受伤方决定是否发动。选择「是」才随机翻开一张战魂，然后点选攻击区或防守区的空位。手动对战双方均需自行选择。新增伤害效果应将来源控制者传给 `GameState.apply_damage_to_player`。复测见[生命之泉专项测试](tests/test_destiny_sea.gd)。

## 2026-12-27 · 主动移动战区

实卡练习局支持点选和拖动。两种输入均调用 [GameState.move_voluntarily](core/GameState.gd)，原有卡牌效果继续调用 `move_unit`。移动保留单位、已受伤害和乘员，复用战区移动触发。复测见[战区移动测试](tests/test_zone_movement.gd)。

## 额外卡组与埋伏翻开

[额外卡组规则](core/PrintExtraRules.gd)在战魂公开身份后先检查三国演义，再处理战魂自身效果。任一方在额外卡组或魔法区有潜穴吞食，三费及以下战魂翻开时不能触发额外魔法。规则与覆盖范围见[核对表](docs/rules/ambush_and_stones.md)，复测运行 [test_extra_flip.gd](tests/test_extra_flip.gd)。

## P3 瞬间魔法

[借刀杀人与大闹天宫](core/PrintP3.gd) 已接入行动阶段、优先权面板和 AI。使用者与效果归属按白皮书第 835 条和项目裁定区分。运行 [实卡测试](tests/test_p3_spells.gd) 检查目标和区域，运行 [回合交接测试](tests/test_turn_end.gd) 检查触屏操作。

## 练习局的回合交接

- 抽牌前和结束阶段共用[优先权面板](scenes/PriorityPanel.gd)。玩家可点选实际卡牌和起动、规则效果，灰色手牌可查看原因。AI 对局和「跳过对手」也经过结束阶段。
- 对局设置保留 5 或 7 张起手。项目采用整手等量重抽，结束时只由回合玩家调整至 8 张。当前行为与版本差异见[核心规则](docs/rules/tcg_core_rules.md)。
- 新增[回合结束测试](tests/test_turn_end.gd)，覆盖鼠标和触屏出牌、多次连锁、回合结束待机效果、调整手牌与交接。旧记录按各自版本保留。

## 2026-12-26 · 重新开局与二重命运

修正旧场景的延迟布局、重开确认及鼠标和触屏重开。生命之泉由额外构筑启用，二重命运的盖放、放置及进场效果接入对战界面。同步幻典战灵和谴责修复，详见[核对范围](docs/rules/fantasy.md)及[剩余项](docs/rules/fantasy_cases.md)。两处 Web 入口已核验包 `ec40d376e4`，前版 `c240e02878` 保留。本机 70 个 Godot 测试脚本通过。未合并 PR #1。

## 美术与故事已上线

2026-12-26　永恒之轮美术版已发布到 https://homekey.top/wheel/ 与 https://homekey.top/eternal-wheel/ ，两端 index.c240e02878.pck。每端 121 文件、解压和读取权限核对通过，匿名入口 200/303，游戏包和插画 401/303。未改账号、存档、服务配置。旧入口 06292268bb 和替换前图档备份 /root/ew-art-c240e02878/previous/。如需回退，在该批次目录核对版本后执行 python3 deploy.py rollback。未登录生产账号。 本次使用下方已验收的构建，后续并行对战开发未追加发布。

## 2026-12-26 · 美术与故事（发布前验收）

- [画册与验收](docs/design/art_review.md) · [原画及卡文对读](deliverables/画册/index.html) · [萨卡篇](deliverables/画册/萨卡篇.html) · [包装图录](deliverables/画册/包装图录.html) · [九段录像](deliverables/动效预览.mp4)。本机用 `bash 启动游戏.sh`。人物、场景、徽记、选章、故事及包装共 106 幅。游戏大厅和 36 页世界档案已接入，卡包 46 个主入口、6 张 S7 分册、8 盒。包装与补画使用数字项目设计，具体名称与包装史料分开标注。
- 萨卡篇六幅保留漫画线条、分层明暗和适量细节。重看菲尼斯的眼睛和发辫，丝丝美个人所持金色大剑的弧形护手与翼形剑格，地劫以 M10-52 确认。「小树枝」明确属于飞断，个人剑名与重逢现场的完整装束待核。见[漫画资料](docs/worldview/creator_sources.md)、[官网补充](docs/worldview/official_supplements.md)及[卡文校读](docs/cards/flavor_audit.md)。649 张图档中 554 项录文，64 项待核，其他分版、局部及标点状态另列。新增 F·R 对读，纪念图不计入登岛名单。
- 大厅与原画过渡、陈列盒转动、撕封、弧线发牌、翻面和新卡反光支持减弱动效。可见区加载用于收藏、构筑和预组。当前批次 66 个 Godot 脚本通过。预组备牌按限定特征验证 15/16 张边界，拦截弹窗测试固定初级 AI 直击，均未改变 AI 或规则。最新本机卡查 4,207 项中 649 份题名及小字与校读表相符，九个归档图修订需与缩图一并保留。
- 本机 Web 验收副本在 `.runtime/art-20261226-c240e02878/out/`，依赖项目 `archive`、`thumbs` 的本机链接。117 个静态文件校验见同级 `web.sha256`。844 × 390 与 740 × 360 两条 Chromium 触控流程共 185 个 HTTP 响应，JS 和 Godot 零报错。两份本机 ZIP 均在 `deliverables/`，压缩包从版本控制排除，重建命令见美术验收。逐份解压各测五种尺寸，原画版 981 张图片、轻量版 815 张，对照清单与本机文件一致。
- 不覆盖下方 `cc381a2` 的线上发布记录。并发的对战开发仍在继续。后续在真实 Android 设备检查安全区、帧率、字体与触摸，原始分镜、低清小字和发行授权需另核。

## 实卡战场已上线 · 2026-12-26 06:25 UTC

- [账号入口](https://homekey.top/wheel/)和[个人空间](https://homekey.top/eternal-wheel/)使用 `index.06292268bb.pck`。原桌布与实卡标识、左侧牌库、右侧计数与魔法位、视角设置已上线。打开对局菜单再显示「退出账号」，避免遮挡结束回合。已开局的页面可在打完后刷新。
- 独立构建以线上 `299acd0` 为基础，对接该版本的卡图和响应接口。增加魔法位进区序号，防止旧窗口对已替换的卡起动。未发布同期 PR #1 规则修复、选图、图鉴、组牌或大厅插画。主工作区保留各自进度。
- 06:44 UTC 已将这批 69 个文件同步至 `main`，见[GitHub 提交 `cc381a2`](https://github.com/Nokia-fan/eternal-samsara/commit/cc381a27d66b4a296f81826acd8bf6a5c76f6a6d)。本机与 GitHub 主分支一致。干净副本复跑 45 个 Godot 测试脚本和两项账号服务测试均通过。复现时可直接检出该提交，原始补丁只适用于基线 `299acd0`。
- Godot 4.7 发布源码 45 个测试脚本及两项账号测试通过，Web 严格检查 162 文件无错误警告。Chromium 分别跑过独立游戏页及本机临时账号，确认调度、阵型、魔法空位、放大、菜单、视角读回与横屏触摸。生产站两端解压校验一致，登录页及资源保护通过，未登录生产账号。实体设备待复测。
- [发布核验与复现](/mnt/M/永恒之轮/.runtime/board-20261226/release-06292268bb/README.md) · [基线补丁](/mnt/M/永恒之轮/.runtime/board-20261226/release-06292268bb/source.patch)。服务器备份 `/root/ew-game-backup-20261226T062353Z/`，可按记录恢复 `index.2b91973e19.pck` 与旧版账号脚本。后续合并时保留本机更完整的选图、结算顺序和共用设置控件。

## 实卡对局的四项规则修复 · 2026-12-26

- 将 PR #1 修复分支的四项规则按本机接口接入。保留本机战场界面、起手偏好、调度、通常抽牌、盖放和灵石进场。未合并原 PR，未发布。
- [使用中副本](tests/test_chain_use.gd)覆盖同名、展示、费用和进场失败。[回合开始](tests/test_turn_start.gd)覆盖双方排序、圣域互斥、耶梦跳过与实际使用成功。[交战响应](tests/test_battle_window.gd)覆盖阴阳二气瓶、目标失效及人机操作。[原有操作](tests/test_feedback_ui.gd)继续验证盖放保密、取消及灵石响应。
- 13:45 本机快照经 Godot 4.7 验证。主规则 7,803 项、本次相关的 10 个脚本及两个横屏尺寸的模拟触摸均通过。全套 55/56，唯一失败的 [M1-08 卡图色差](tests/test_card_art_pipeline.gd)在移除补丁后四组采样完全相同，后续在战场布局中解决，见下节。
- [规则核对](docs/rules/whitepaper_1.22_audit.md)记录适用条文和卡号。排序目前针对已接入的回合开始事件。后续新增其他时点时，先区分同一时点和前一效果引发的后续事件。

## 实卡战场与视角设置 · 2026-12-26

- 对局恢复原桌布、阵型半场、左侧牌库与原卡背。用[实卡纹章](assets/duel/attributes.webp)标明属性，白色斜分栏显示实时攻防。保留三列攻防站位，右侧墓地和移出各为一个可点计数，额外区保留卡背，持续魔法按原位点选。右栏继续显示战报、详情和合法起动项。
- 「设置 → 对局与操作 → 战场显示」可保存 45° 视角和伤害预估偏好，初始视角为平铺。阵型预览降低不透明度以保留文字对比度。视角、选牌、查看魔法和盖放保密只涉及显示与操作，本次未修改规则引擎。
- [持续魔法区](scenes/duel/MagicZone.gd)与详情共用三格位置。点同名卡仅显示该格的起动项，按进区标识复核后沿用响应连锁。已用 G1-79 第一、三格并存的局面验证选格、替换失效、取消、响应和伤害结算。
- Godot 4.7 本机快照通过全部 56 个测试脚本。[布局测试](tests/test_duel_layout.gd)覆盖六种横屏尺寸、短屏七张手牌、触控与偏好回读。战位按偶数宽度对齐像素后，[M1-08 取色](tests/test_card_art_pipeline.gd)在隔离副本和本机启动器均通过，沿用原测试阈值。
- [战场美术、素材与复测](docs/design/duel_visuals.md)。本机 Web 构建已用 Chromium 模拟触摸测试调度、卡面放大、阵型预览、魔法空位、菜单显隐和视角刷新保存。战场已按上方独立版本发布，实体手机和平板触控待复核。整合时保留已有选图逻辑、触摸选择器、结算顺序选择和字体许可。

## 公开卡查 · 2026-12-26

- 现网批次 `20261226T021614Z`。在[系列页](https://el.homekey.top/series/G1/#G1-01)点卡号可定位并分享，点“查看原图”可在新窗口核对。这两项不依赖脚本。点卡名时，有独立图鉴的直接打开详情，其余进入需要脚本的交互卡查。4,207 张卡中 4,129 张带独立原图。78 条无图记录保留检索，不生成空链接。167 个独立详情保持原网址。
- [按卡名核对规范网址与系列内定位](/mnt/M/SSH/archive/homekey-discovery-20261226T021614Z/reports/crawl/cards.csv)。没有独立页面的卡用对应系列页查收录，分享单卡位置可用带卡号的锚点。
- 支持图片地图，按 236 个公开网页与 4,129 个不同原图分开计数。保留版本查询参数和懒加载缩略图。确认 757 项文件内容与源项目一致，公网页面、原图、定位、筛选、兼容端口和无脚本浏览复核通过。卡库、手工修订与游戏存档未变。上一版 `20261226T012747Z` 保留。

### 早先的详情页发布

- [正式入口](https://el.homekey.top/) · [雄狮盟主 M1-01](https://el.homekey.top/cards/M1-01/) · [星武拟态·白泽 M8-05](https://el.homekey.top/cards/M8-05/) · [站点地图](https://el.homekey.top/sitemap.xml)
- 发布 `20261226T012747Z`。线上目录含 4,207 张卡、68 个系列。只为带原图、卡名、效果信息与 `verified` 标记的 167 张卡生成独立页面。其余仍在系列和交互卡查中。原有筛选和 `?card=编号` 直达保留。8463 仍兼容旧链接并排除收录。
- 236 个公开页面、757 个文件摘要和压缩内容验证通过。无脚本 42 个布局与两档交互实测通过，原图、同系列跳转和切卡可用。未变更卡库数据、游戏或玩家存档。
- [维护说明](docs/cards/lookup/README.md) · [逐页复核](/mnt/M/SSH/archive/homekey-seo-20261226T012747Z/reports/report.html) · [290 行 CSV](/mnt/M/SSH/archive/homekey-seo-20261226T012747Z/reports/pages.csv)。卡查域名 IndexNow 已接收 236 项通知，收录情况需后续核实。前版 `20261225T002754Z` 保留。只刷新网页用 `tools/refresh_lookup_pages.py`，完整构建前另行核对本机在改的卡库构建脚本与手工修订。下面的旧版本号与数量是各次发布时的记录。

## 2026-12-22 初版交接

- 上线免账号、只读卡查：[https://homekey.top:8463/](https://homekey.top:8463/)。当前 release：`/opt/eternal-wheel-card-lookup/releases/20261222T122556Z`。上一版保留在 `releases/20261222T085126Z`，可回退。
- 收录 270 张结构化卡牌和 2,041 张扫描档案。270 张卡图为 WebP，合计 32,413,562 B；扫描图由 Nginx `/archive/` 复用服务器已有目录，没有重复上传。
- 修正扫描 OCR 数据源：`data/cards/terms.json` 只作为辅助检索词，不再混进 OCR 字段。RapidOCR 重新处理全部 2,041 张：2,033 张有中文 OCR 输出，8 张纯插画档案只识别到编号或插画小字。M2-105、M2-44、M14-20 有少量人工核字修正，规则见 `docs/cards/lookup/scan_ocr_fixes.json`。
- 详情原图按实际比例完整显示，并能在新标签页打开；桌面侧栏保留在结果旁边，筛选和切换卡牌时仍可操作。页头字标、ES 剑形 favicon 和页尾感谢信仰大佬提供资源的文字已保留。
- 更新 `docs/cards/lookup/README.md` 和 `docs/architecture/system_design.md`。

## 验证

- 本机构建清单 SHA-256 全部通过；270 张卡牌与 2,041 张扫描记录的编号唯一，270 张 WebP 共 32,413,562 B。
- 公网 Chromium：打开 M2-105、切换到 S11-B05；完整原图链接打开 `/archive/S11-B05.webp`。M2-105 原图自然尺寸 584×810，M14-20 为 810×580，详情图按比例显示。390px 手机视口没有横向溢出；无 JS 错误或失败请求。
- 8460–8463 首页均为 200，8463 的 `cards.json`、`scans.json`、M2-105 与 M14-20 原图均为 200；POST 为 403。服务器 root 与 `www-data` 对发布清单校验通过，`nginx -t` 成功。

## 待续

- 机器 OCR 未逐张人工校对；存在错字、漏字和顺序问题。详情页已提供完整原图入口，不能把 OCR 当成正式规则文本。后续核字只需在 `scan_ocr_fixes.json` 记录有原图依据的改正，再重建发布。
- M8 90 张补充卡文仍标为未校对；应继续逐卡对照原图。

## 下一步

优先按用户反馈校对长效果和搜索常用卡，将人工改正与机器识别分开记录，并保留完整卡面供再次核对。

## 2026-12-22 白皮书 1.22 优先权连锁与 AI 响应

- 新增共享 `EffectChain`：普通部署、施法和已接入的起动效果进入同一 LIFO 连锁；双方连续让过后才开始结算，结算过程中不能插入新连锁项。GameState 保存优先权、连锁项和当前效果控制者，DuelArena 显示连锁并交替收集玩家/AI 响应。
- 迪亚比露 S12 手动走查：C04 起动后先停在响应窗；双方让过后才扣生命。C02 的费用在连锁结算前保留，连锁清空后再进入真实检索目标选择。AI 在可用时选择 C04 响应，并完成自己的后续目标/让过流程，不再锁死。
- `test_effect_chain.gd`、`test_response.gd`、`test_s12.gd`、`test_s12_manual_ui.gd`、`test_print_duel.gd`、`test_lobby.gd` 通过；截图分别记录 C04 连锁待响应和 C02 目标选择。
- Web 冷载 27,838,700 B。2026-12-22 12:33 UTC 更新私人 `/opt/eternal-wheel` 和公开 `/opt/wheel-auth/game` 的 `index.html`、`index.pck.gz`、`index.js.gz`、`index.wasm.gz`。两处文件 SHA-256 与本机构建一致。回退文件在 `/opt/eternal-wheel-backup-20261222T123320Z` 与 `/root/wheel-auth-game-backup-20261222T123320Z`。各自 2,041 张 `/archive` 图保留；Nginx、wheel 服务、账号和存档未改。
- 匿名复核：私人入口 303、公开登录页 200、公开 PCK 401；Nginx 和 wheel 服务 active。规则书所有自由时机都还没有对应 UI 窗口，AI 的复杂目标选择仍是启发式；后续需按系列逐步补齐并继续用实机对局核对。

## 2026-12-24 卡查全系列补齐与统一检索改造（本地已构建，待上线）

- 新增 [tools/export_missing_archive.py](tools/export_missing_archive.py)，从本机 V4 CMYK PDF 库补齐漏掉的 **19 个系列共 345 张 PDF**（`SP` 151、`G1` 83、`SS` 28、`GG` 23、`JX` 18、`SX` 13、`SD` 8、`PA` 4、`无编号专属` 4、`5TH`/`6TH`/`BX` 各 2、`4TH`/`EL`/`PN`/`T0`/`T2`/`TW`/`YY` 各 1）。[archive/](archive/) 增至 **2,386 张 WebP（184 MB，新增约 35 MB）**，[docs/cards/pdf_archive.json](docs/cards/pdf_archive.json) 同步为 2,386 条。
- 升级 [tools/build_card_lookup.py](tools/build_card_lookup.py)、[docs/cards/lookup/index.html](docs/cards/lookup/index.html) 和 [docs/cards/lookup/app.js](docs/cards/lookup/app.js)：默认视图合并展示 **全部 43 个系列、2,634 张卡牌**（270 结构化 + 2,364 其余扫描档案），不再割裂为两个 Tab；同时保留“结构化数据 270”和“扫描档案 2,386”筛选视图。
- 描述与 OCR 清理：90 张 M8 占位卡剥离 `"完整效果见卡面"` 提示并拆分“已整理关键词 + 未校对识别文字”；新增 [docs/cards/lookup/card_ocr_fixes.json](docs/cards/lookup/card_ocr_fixes.json) 修正 10 张卡 12 处高频明显误识；增加水印/角标清洗及保守的 `auto_name` / `type` 提取（并过滤明显乱码行）。
- 验证：本机构建 278 个文件 SHA-256 校验通过，270 结构化 ID 与 2,386 扫描 ID 全唯一，`app.js` 语法检查通过。
- 遗留与下一步：
  1. 本机当前无 `rapidocr_onnxruntime`，新增 345 张扫描图暂由 Tesseract 生成 OCR，彩底识别质量偏弱；后续安装 RapidOCR 后需对这 345 张重跑高质量 OCR。
  2. M8 90 张与其余扫描卡仍需继续对照原图逐张校对正式卡文。
  3. 确认后可将新版 `dist/` 与新增 345 张 `archive/*.webp` 增量发布到 `server66` 的 `8463` 入口。

### 2026-12-24 RapidOCR 补齐与上线（`releases/20261224T020300Z`）

- 在 `/home/sigma/.cache/ew-archive/venv` 安装 `rapidocr_onnxruntime-1.2.3`，精准清除 345 张新增扫描图的旧 Tesseract 缓存后以 6 并发重跑 RapidOCR（保留原 2,041 张结果）。`auto_name` 覆盖率提升至 **2,371 / 2,386（99.4%）**，`auto_type` 提升至 **1,904 / 2,386（79.8%）**；2,378 张有中文 OCR 输出，仅 8 张纯插画/版权小字。
- 将新增 345 张 WebP 增量上传至 `server66:/opt/wheel-auth/game/archive/`（共 **2,386 张**）；硬链接复用旧版 `images/` 发布新 release `/opt/eternal-wheel-card-lookup/releases/20261224T020300Z` 并原子切换 `current`（保留 `20261222T122556Z` 可回退）。
- 服务器 `root` 与 `www-data` 双端校验 `site.sha256` 全部通过，`nginx -t` 通过。

### 2026-12-24 结构化提取精修、UX 升级与上线（`releases/20261224T021000Z`）

- 修复旧 `auto_type` 粗暴子串匹配错误（原 22 张重叠真值卡错 9 张）：基于关键词栏、`WAR SOUL`、`持续/结界于`、`AP/DP` 和横版比例重做规则，**22/22 真值卡 `type` 与 `ap/dp` 100% 匹配**；`SP-ZHAOYUN`（横版异画战魂）准确标为战魂。
- 新增 `auto_apdp`（859 / 2,386）与基于 270 张真值特征白名单的 `auto_traits`（1,529 / 2,386）；强化尾部 `ILLUS`/版权行清理，M8 残留版权行从 74/90 降至 5/90，并精确归类 12 张纯插画卡（`M13-79..84`、`M14-79..84`）。
- 前端新增 URL 参数同步与分享（`?q=...&card=...`）、按卡号/卡名/系列/攻击力排序、键盘操作（`/`、`←`/`→`、`Esc`）、一键复制分享链接与卡号/卡文；扫描卡详情明确标出“自动提取字段（待核）”。
- 原子发布 `/opt/eternal-wheel-card-lookup/releases/20261224T021000Z`（保留 `20261224T020300Z` 可回退），双端 SHA-256、`nginx -t` 及公网 8463 全项验证通过，POST 返回 403。

### 2026-12-24 系列分组与卡面全段自动拆分上线（`releases/20261224T022000Z`）

- 新增 [docs/cards/lookup/known_traits.json](docs/cards/lookup/known_traits.json)（整合 67 条真值特征 + 扫描高频特征词），在 [tools/build_card_lookup.py](tools/build_card_lookup.py) 中实现 `parse_card_sections()` 与最大正向特征切分 `split_concatenated_traits()`，把卡面文本自动拆分为独立字段：
  - `parsed_keywords`：关键词与限制（1,973 / 2,386）
  - `parsed_skills`：逐条分开的技能列表，标注 `触发` / `起动` / `自动` / `规则` / `灵石`（2,340 / 2,386）
  - `flavor`：底部风味小字/简介（1,297 / 2,386）
  - `traits`：逐个拆开的独立特征标签（2,064 / 2,386，如 `龙人豪杰` → `龙人` + `豪杰`，`龙武侠四象` → `龙` + `武侠` + `四象`）
- 修复 `M2-01`（`AP/DP` 在特征行上方）和 `M8-13`（尾部纯 ASCII 版权乱码行）的拆分边界，两者现已干净分离。
- 前端升级：系列下拉框按 4 大类（主系列 `M1–M14` 自然数字序 / 核心世代 `G` / 主题预组 `S` / 特典活动 `P / SP / 其他`）使用 `<optgroup>` 分组并显示数量；详情页分层展示独立特征胶囊（点击直接按特征筛选）、关键词徽章、彩色技能条、无标题斜体虚线分隔底部小字及默认折叠的原始 OCR 对照区。
- 原子发布 `/opt/eternal-wheel-card-lookup/releases/20261224T022000Z`（保留 `20261224T021000Z` 可回退），双端 SHA-256、`nginx -t` 及公网 8463 全项验证通过，POST 返回 403。

### 2026-12-24 逐卡精校 M8 全量 90 张 + 独立关键词拆分上线（`releases/20261224T024000Z`）

- 抽检并拒绝了 3 个 `flash_lite` 子代理生成的批处理覆盖文件（存在混入风味文字/卡名/空技能/错特征等缺陷），已全部删除不予采纳。
- 亲自逐张精校全部 **90 张 M8 未完整转录卡**，写入 [docs/cards/lookup/overrides/m8.json](docs/cards/lookup/overrides/m8.json)：拆分独立 `keywords`、`skills`（按 `触发`/`起动`/`自动`/`规则`/`效果` 归类，清零版权与卡号噪声）、`flavor`（底部小字独立）和 `traits`（战魂缺特征从 46 张降为 **0**）。
- 升级 [tools/build_card_lookup.py](tools/build_card_lookup.py)：新增 `split_keywords()` 将粘连关键词拆为独立标签（如 `G1-01` → `['场上唯一', '瞬间', '先攻', '突袭', '①②变幻『柏骥』']`），并接入 `overrides/*.json` 优先级覆盖机制。
- 将待人工精核的其余 **223 张有缺陷扫描卡** 单独清单化至 [docs/cards/lookup/review_queue.json](docs/cards/lookup/review_queue.json)，方便后续按系列分批手工核对。
- 原子发布 `/opt/eternal-wheel-card-lookup/releases/20261224T024000Z`（保留 `20261224T022000Z` 可回退），双端 SHA-256、`nginx -t` 及公网 8463 验证通过，POST 返回 403。

### 2026-12-24 全面统一为单一图鉴 Schema（`releases/20261224T025000Z`）

- 消除“已植入游戏 vs 仅扫描”的割裂：在 [tools/build_card_lookup.py](tools/build_card_lookup.py) 中新增 `build_unified_catalog()` 输出统一 `catalog.json`（**2,634 张卡牌、43 个系列，每张完全相同的 25 个字段**）。
- 移除 [docs/cards/lookup/index.html](docs/cards/lookup/index.html) 和 [docs/cards/lookup/app.js](docs/cards/lookup/app.js) 中的三个割裂 Tab；全部卡牌共用同一套筛选、卡片摘要、详情排版（特征独立胶囊可点筛选、关键词徽章、彩色技能条、无标题斜体虚线分隔底部小字、折叠原始识别文本）。
- 增加行尾内嵌 `卡号 + 罕贵度 + ILLUS` 截断清洗与 `auto_name` 括号自动闭合；全量 2,634 张括号未闭合缺陷清零（`0`），覆盖：`traits` 2,256 / `keywords` 2,043 / `skills` 2,622 / `flavor` 1,471 / `ap/dp` 1,061。
- 原子发布 `/opt/eternal-wheel-card-lookup/releases/20261224T025000Z`（保留 `20261224T024000Z` 可回退），双端 SHA-256、`nginx -t` 及公网 8463 验证通过，POST 返回 403。

### 2026-12-24 分割算法重写与 PDF 覆盖核查（`releases/20261224T032000Z`）

- 核查本机 `/mnt/M/媒体备份_2026-12-11`（含 `H盘保全_2026-12-05`）、`/mnt/M/新建文件夹` 和 `/mnt/G/Downloads`：仅存在 `永恒之轮图鉴-信仰重置_CMYK参考版` 一套完整 PDF 图鉴库（**43 个系列、2,634 张 PDF，已全部导入并扫描**），未发现额外的非 PDF 轻量化图鉴小包。
- 清理了此前被拒绝子代理遗留在根目录的 11 个 `parse_m8*.py` 临时脚本。
- 重写 [tools/build_card_lookup.py](tools/build_card_lookup.py) 的 `strip_ocr_noise()`、`extract_auto_name()` 和 `parse_card_sections()` 句末风味拆分：
  - `footer_in_skill`（技能混入卡号/ILLUS/版权）：**168 → 0**
  - `name_is_sentence`（风味文字被当卡名）：**23 → 8**
  - `possible_flavor_in_skill`：**6 → 4**
  - 救回 `M9-23`、`M9-24`、`M9-51`、`M11-34`、`M11-50`、`M2-18`、`M4-49`、`M6-89`、`G2-26`、`S11-B22` 等典型问题卡；全量 `traits` 2,271、`keywords` 2,059、`skills` 2,622。
- 原子发布 `/opt/eternal-wheel-card-lookup/releases/20261224T032000Z`（保留 `20261224T025000Z` 可回退），双端 SHA-256、`nginx -t` 及公网 8463 校验通过，POST 返回 403。

### 2026-12-24 绑定独立域名 `el.homekey.top`

- `el.homekey.top` 已解析至 `66.154.125.60`。使用服务器既有 `certbot/certbot:v5.8.0` 签发独立 ECDSA HTTPS 证书（`/var/snap/docker/common/roleplay-demo/certbot/etc/live/el.homekey.top/`，有效期至 `2027-03-24`，自动纳入 `rumu-demo-cert-renew.service` 续期）。
- 新增 `/etc/nginx/conf.d/el-homekey-top.conf`：HTTP 80 → HTTPS 443 跳转；443 指向 `/opt/eternal-wheel-card-lookup/current` 与 `/archive/` → `/opt/wheel-auth/game/archive/`，保留只读限制（`POST 403`）。原 `https://homekey.top:8463/` 兼容入口保持不变。
- `nginx -t` 与 `reload` 通过。

### 2026-12-24 全局修复 OCR 徽章居中错位断句 Bug（`releases/20261224T032500Z`）

- 依据用户截图 `M4-67 摄血护士—艾伦` 定位到全局性问题：左侧垂直居中的技能徽章（`触发` / `起动1` / `自动` / `规则` / `灵石`）在 OCR Y 排序时落入同一句两行文本中间，导致一句话被错误拆成 `[效果] 前半句` + `[触发] 后半句`。
- 在 [tools/build_card_lookup.py](tools/build_card_lookup.py) 的 `parse_card_sections()` 中加入错位徽章回贴与断句缝合逻辑（`M4-67`、`M9-08`、`M9-11`、`M9-15`、`M9-22`、`M9-38` 等全部恢复完整正确，`M9-10` 等独立技能未被误合并）；全站明显断句错位（结尾为 `，、的以玩征` 后跟新徽章）清零为 **`0`**。
- 原子发布 `/opt/eternal-wheel-card-lookup/releases/20261224T032500Z`，`https://el.homekey.top/` 与 `https://homekey.top:8463/` 同步生效。

### 2026-12-24 合并 V3.3 独有缺失卡图（`releases/20261224T033300Z`）

- 在 `/mnt/TheFirst/永轮图鉴v3.3` 中筛选并新增 [tools/import_v33_missing.py](tools/import_v33_missing.py)，导出 **106 张 V4 PDF 库缺失的独有卡图**（`S8` 47、`S9` 25、`S11` 12、`S10` 7、`PN` 6、`S13` 5、`GG` 1、`M5` 1、`P3` 1、`SP` 1；剔除 C1 文字错乱图、海报说明及 V4 已有基卡的重复 SP/SR）。
- 全站总数增至 **2,740 张卡牌、44 个系列（新解锁 `S10`）**；[archive/](archive/) 与远端 `/opt/wheel-auth/game/archive/` 同步增至 **2,492 张 WebP**。
- 修正 [tools/build_card_lookup.py](tools/build_card_lookup.py) 的 `series_for()` 以识别 `V3.3/<系列>/` 路径；RapidOCR 识别 106 张新卡后发布 `/opt/eternal-wheel-card-lookup/releases/20261224T033300Z`，`https://el.homekey.top/` 与 `https://homekey.top:8463/` 同步生效。

### 2026-12-24 切分 C1 血族联动 5 张拼图为 20 张高清单卡（`releases/20261224T034800Z`）

- 将 V3.3 `C1/` 的 5 张横向拼图精确切分为 **20 张高清单卡 WebP**（`~585×810`：`C1-01`–`C1-18` 含异画 `C1-12ALT`、`C1-13ALT`），替换旧的 5 张拼图记录并上传至 `server66:/opt/wheel-auth/game/archive/`。
- 对照原图逐张人工核对全部 20 张血族联动单卡的卡名、种类、攻防、特征、关键词、技能与底部小字，写入 [docs/cards/lookup/overrides/manual_verified.json](docs/cards/lookup/overrides/manual_verified.json)；同步补充 `血族`、`血腥夜愿`、`战车` 至 [known_traits.json](docs/cards/lookup/known_traits.json) 并跑 RapidOCR 保留原文对照。
- 原子发布 `/opt/eternal-wheel-card-lookup/releases/20261224T034800Z`，全站总收录升至 **2,760 张卡牌、45 个系列**，`https://el.homekey.top/` 与 `8463` 同步生效。

### 2026-12-24 彩色法力圆球渲染器上线（`releases/20261224T041000Z`）

- 前端 [app.css](docs/cards/lookup/app.css) 与 [app.js](docs/cards/lookup/app.js) 新增彩色法力圆球渲染（`[火2]`/`[水1]`/`[风1]`/`[地2]`/`[光2]`/`[暗2]`/`[无2]` → 七色实体圆球徽章，带 `aria-label` 与属性 `title`；复制文本时自动转为纯文本 `暗2 无2`）。
- 实测基于 RapidOCR 文本框左端圆形区域 HSV 采样在 7 组已知样本上达到 **7/7 100% 准确**（`G2-151` 暗+无、`G2-90` 水/风、`M4-67` 暗+暗、`6TH-01` 火、`5TH-01` 风、`CB-01` 光+光）。
- 先在 [manual_verified.json](docs/cards/lookup/overrides/manual_verified.json) 为全部 8 张截图核对卡（`G2-151`、`G2-150`、`G2-90`、`M4-67`、`CB-01`、`6TH-01`、`6TH-02`、`5TH-01`）写入精确法力圆球标记并核正 `G2-151`（`乐怒嘶喊—庞克` + `Lost ControL! RocK & ROLL!!`）；原子发布至 `releases/20261224T041000Z`。

### 2026-12-24 全站属性徽章自动识别上线（`releases/20261224T041500Z`）

- 解决用户反馈“筛选 `风 + 幻典战灵` 只出现 5 张”的根因：此前 2,490 张扫描卡 `element` 为空，导致属性筛选把非 M1/M8 卡牌全部过滤。
- 在 [tools/build_card_lookup.py](tools/build_card_lookup.py) 中接入 `detect_element_from_badge()`（采样左下角属性徽章 `(0.05, 0.84, 0.18, 0.94)` 的 HSV）：**267 张真值卡实测 `260/267（97.4%）`**，**22 张重叠扫描卡 `22/22（100%）`**。
- 全站 **2,708 / 2,760（98.1%）** 张卡牌完成属性补齐（暗 549、地 543、水 525、火 433、风 337、光 270、无 51；纯插画/横版阵型 52 张留空）。`风 + 幻典战灵` 从 **5 张恢复至 16 张**（覆盖 `M8`/`M9`/`M10`/`M11`/`5TH`/`SP`）。
- 原子发布 `/opt/eternal-wheel-card-lookup/releases/20261224T041500Z`，`https://el.homekey.top/` 与 `8463` 同步生效。

### 2026-12-24 全面整合 U 盘《永恒之轮王道全牌表 2020-02-17》（`releases/20261224T042500Z`）

- 从 U 盘只读拷贝两份历史数据表至 [docs/cards/sources/](docs/cards/sources/)：
  1. `永恒之轮王道全牌表 3.xls`（2020-02-17 版，**2,632 张唯一卡号**，精确命中现有 `2,587 / 2,760` 张；确认 `M1-34 蠊兵` 另一条异画风味文字为 `“本小姐才不是‘小强’！”`）。
  2. `永恒之轮查卡器_按系列分表 2.xlsx`（旧查卡器 1.48 本地提取，33 个工作表、1,658 条早期编号记录及 3,334 个内嵌媒体素材，留作早期 `AS`/`DF`/`FH`/`GT`/`KS`/`MR`/`QX`/`SA`/`WD`/`ST` 系列对照）。
- 飞书链接 `https://my.feishu.cn/base/NURUbHSZBaqymJsP6kMcScydnVc` 跳转登录页，需账号权限，暂无法匿名抓取。
- 新增 [tools/import_wangdao_json.py](tools/import_wangdao_json.py) 生成 [docs/cards/lookup/wangdao_cards.json](docs/cards/lookup/wangdao_cards.json)，并在 [tools/build_card_lookup.py](tools/build_card_lookup.py) 中设为扫描卡主数据源（优先级：`manual_verified.json` 原图核对 > `王道全牌表` > `RapidOCR`）。
- 全站 **2,760 张 · 45 系列** 现达到：**`verified + reviewed` 2,626 张（95.1%）**、七色法力门槛彩球 **`2,586` 张**、风味小字 **`2,588` 张**、攻防 **`2,585` 张**、特征 **`2,267` 张**、关键词 **`2,425` 张**；前端属性筛选升级为支持双属性匹配，详情门槛栏同步渲染七色实体法力圆球。
- 原子发布 `/opt/eternal-wheel-card-lookup/releases/20261224T042500Z`，`https://el.homekey.top/` 与 `8463` 同步生效。

### 2026-12-24 导入飞书《永恒之轮卡面收集》71 表与旧查卡器参考图（`releases/20261224T053000Z`）

- 已登录飞书并导出完整 `.base` 快照（配置+数据，解压 28.5 MB JSON，71 张表 / 10,028 条记录）至 [docs/cards/sources/feishu/永恒之轮卡面收集.base](docs/cards/sources/feishu/永恒之轮卡面收集.base)，另存 `00_收集总览.xlsx`、`SA_传说启航.xlsx`、`FH_烽火燎原.xlsx`、`永恒之轮王道全牌表.xls` 与 `王道卡表_原始逐行.json`（核实其 2,632 个唯一卡号与本地 `wangdao_cards.json` 一致）。
- 飞书 Web 端批量下载附件 ZIP 在服务端压缩成功后强制跳 `applink.feishu.cn` 唤起桌面端、无浏览器直链；改用新增脚本 [tools/import_feishu_missing.py](tools/import_feishu_missing.py) 离线提取：
  - 从 `.base` 与 `永恒之轮查卡器_按系列分表 2.xlsx` 提取此前卡查完全缺失的 **1,446 张卡牌**（`SA` 112、`WD` 110、`AS` 113、`DF` 105、`FH` 116、`QX` 117、`KS` 117、`MR` 116、`GT` 175、`S1`–`S7` 89、`SF` 13、`ST` 61、`ST1` 3、`ST2` 62、`ST3` 60、`EL` +23、`S11` +24、`SL` +4、`BX` +4 等）至 `docs/cards/lookup/feishu_missing_cards.json`。
  - 从本地旧查卡器 1.48 Excel 内嵌媒体按行列锚点精确提取 **1,352 张参考 WebP**（`106×149` 缩略图，不覆盖任何现有高清 PDF/V3.3 图），[archive/](archive/) 与远端 `/opt/wheel-auth/game/archive/` 增至 **3,864 张 WebP**。
- 更新 [tools/build_card_lookup.py](tools/build_card_lookup.py)、[docs/cards/lookup/app.js](docs/cards/lookup/app.js) 与 [docs/cards/lookup/app.css](docs/cards/lookup/app.css)：接入 `feishu_missing_cards.json`、新增早期经典系列 `<optgroup>` 分组、增加 94 张无图记录的干净占位与详情保护。
- 全站总数从 **2,760 张 · 45 系列** 跃升至 **4,206 张 · 68 系列**（**+1,446 张 / +23 系列**）。
- 原子发布 `/opt/eternal-wheel-card-lookup/releases/20261224T053000Z`（保留 `20261224T042500Z` 可回退）；双端 SHA-256、`nginx -t` 及公网 `https://el.homekey.top/` 与 `8463`（含 `SA-01`/`AS-01`/`FH-01`/`GT-01`/`S1-01` WebP）均返回 200，`POST` 返回 403。
- 遗留与下一步：1,352 张早期系列参考图目前为 `106×149` 旧查卡器缩略图，94 张暂无卡图；飞书内另有 `483` 张原图登记与 `213×300` 修复打印候选图（可通过飞书桌面端批量下载附件 ZIP 后增量替换）。

### 2026-12-24 逐张扫查补齐飞书漏网卡图与 3 张超高清 PDF（`releases/20261224T060100Z`）

- 逐张核查飞书 `S4`–`S7`、`S11`、`EL`、`SL`、`KS`、`MR`、`ST2`、`S10`、`AS`、`WD` 的 `修复打印候选` / `原始卡图` 及 `02`/`03` 素材表，共挖出并转换 **18 张新补/升级 WebP**（其中 **10 张此前完全无图**，**8 张画质升级**）：
  - **3 张 `600×828` 超高清 PDF 渲染**：`S11C-20`（新增）、`ST2-61`（新增）、`AS-87`（替换缩略图）。
  - **7 张新增缺失图**：`S6-07`（`431×600`）、`EL-15`、`WD-34`、`WD-91`、`WD-110`、`ST2-08`、`ST2-60`、`ST2-62`（注：`ST2-61` 已计入 PDF，共补齐 10 张）。
  - **7 张 `213×300` 清晰候选图升级**：`AS-23`、`AS-27`、`AS-65`、`AS-113`、`WD-23`、`WD-42`、`WD-106`。
- 全站现为 **4,206 张 · 68 系列，4,122 张有图（98.0%），仅剩 84 张无图**；双端 SHA-256、`nginx -t` 及公网 10 张新图 URL 均返回 200。
- 已确认在飞书内也确实为空的缺失卡：`S4-20`、`S5` 5 张、`S6` 6 张、`S7-94`、`S11` 23 张、`EL` 12 张、`SL` 4 张、`KS` 4 张、`MR` 4 张、`S10` 3 张。

### 2026-12-24 找回 `M1-34 SP 蠊兵` 异画、补齐 6 张零散缺图并升级 `S1`–`S3`（`releases/20261224T062700Z`）

- **找回 `M1-34 SP 蠊兵` 异画（“本小姐才不是‘小强’！”）**：在飞书 `02 原始素材` 中找到 4 份实图，以干净扫描单卡 `298×417` 上线为独立条目 `M1-34SP`（另存 `1080×1440` 实拍备份 `M1-34SP-photo.webp` 及原图 `M1-34.pdf`、`G2-84` 贴吧图于 `docs/cards/sources/feishu/batch3/`）。
- **补齐剩余零散缺图**：`G1-10`（`600×828` PDF）、`M10-62`（`600×828` PDF，并关联重复项 `待识别-王道卡表-832` 死神薛莎）、`M3-113`（`600×838` 高清重建卡面）、`M3-121`（`600×835` 高清重建卡面）、`S8-117`（`600×838` 高清重建卡面）、`DF-01`（`213×298`）、`GT-177`（`213×297`，旧库误标 `GT-117`）；并将飞书错号重复项 `S-85` / `S0-108` 挂接本地已有的 `/archive/S9-85.webp` 与 `/archive/S9-108.webp`。
- **`S1`–`S3` 全量升级**：18 张全部从旧查卡器 `106×149` 缩略图升级为飞书 `213×300` 级清晰图；抽查证实 `S4`/`S5` 内有 133–166 KB 高清卡图。
- 全站最新：**4,207 张 · 68 系列，4,129 张有图（98.1%），仅剩 78 张在飞书内也为空的缺图**；双端 SHA-256、`nginx -t` 及公网 11 张新图 URL 均返回 200。

### 2026-12-24 飞书 OpenAPI 全量同步全部 65 张系列表（3,904 / 3,904 零失败，`releases/20261224T080000Z`）

- 借助用户创建的只读飞书自建应用 `el`（仅开通 `bitable:app:readonly`、`drive:drive:readonly`，临时 `user_access_token` 仅经进程环境变量传递、未落盘），升级 [tools/download_feishu_attachments.py](file:///mnt/M/永恒之轮/tools/download_feishu_attachments.py) 为批量 `5 个/请求` 获取 `tmp_download_url` + 8 并发 CDN 下载 + `--series-only`。
- **全量下载完成**：全部 65 张系列表共 **`3,904 / 3,904` 个附件（100.00%，`failed=0`）**，原件留存于 [docs/cards/sources/feishu/attachments/](file:///mnt/M/永恒之轮/docs/cards/sources/feishu/attachments/)（**15 GB**），断点清单 `docs/cards/lookup/feishu_attachments_manifest.json`。
- **自动只升不降转换**：共升级/新增 **`3,801` 张 WebP（355 MB）**，本地与远端 `/opt/wheel-auth/game/archive/` 同步达到 **`4,130` 张 WebP**；`SA`/`WD`/`AS`/`DF`/`FH`/`QX`/`KS`/`MR`/`GT`/`S1`–`S7`/`ST`/`ST2`/`ST3`/`SF` 等早期经典系列均已从旧查卡器 `106×149` 缩略图批量升级为飞书 `213×300` / `431×600` / `600×828` PDF 渲染清晰图。
- 原子发布 `/opt/eternal-wheel-card-lookup/releases/20261224T080000Z`（含 `.gz` 预压缩静态文件）；`root` / `www-data` 双端 SHA-256、`nginx -t` 及公网 `home`/`SA-01`/`WD-01`/`AS-01`/`S7-01`/`M4-56`/`M1-34SP` 均返回 200。远端磁盘剩余 `3.8G`（94%）。
- 遗留与提醒：远端磁盘使用率已达 94%，后续如需继续传大文件建议先清理旧 release；飞书临时 `user_access_token` 约 2 小时过期，且未写入任何文件。

### 2026-12-24 飞书 1,446 张导入卡全面清洗与 `M1-34` 异画线索补齐（`releases/20261224T054601Z`）

- 排查并修复飞书/旧查卡器导入卡的 7 类系统性解析缺陷（同步更新 [tools/build_card_lookup.py](tools/build_card_lookup.py) 的 `normalize_feishu_fields()` 与 [tools/import_feishu_missing.py](tools/import_feishu_missing.py)）：
  - 双属性黏连拆分为空格分隔（如 `FH-01` `风暗` → `风 暗`），使前端多属性筛选正常命中；全量黏连清零。
  - 数字枚举映射中文：`type` `'3'` → `阵型`（35 张，同时清除 `element='0'`）、`'4'` → `载具`（20 张）、`'5'` → `指示物`（2 张）、`'0'`（5 张）归为 `战魂`；清除脏 `rarity` `'0'`/`'7'`。
  - 特征分隔符 `｜`/`|` 全面拆分（修复 299 张，如 `FH-01` `['鸟', '魔兽']`），`[xxx]专用` 统一为 `『xxx』专用`。
  - 剔除重复混入 `skills` 效果列表的纯特征行（修复 284 张）及飞书内部维护说明噪音（963 条 `"本行仅为代表记录"` 等）。
- 核查服务器 `/opt/wheel-auth/game/archive/`（共 3,865 张 WebP）：`C1-12ALT`、`C1-13ALT`、`CB-01`、`SP-07-ALT1`、`SS-31-ALT1`、`S10-01SP`、`S10-26SP`、`G1-10-SP37` 均返回 HTTP 200；用户所找的 `M1-34 蠊兵` SP 异画（风味：`“本小姐才不是‘小强’！”`）在飞书 `02 原始素材与识别线索` 中登记有来源线索，但 `.base` 快照不含附件二进制，本地与服务器均暂无原图文件，已在 `M1-34` 备注中补齐说明。
- 原子发布 `/opt/eternal-wheel-card-lookup/releases/20261224T054601Z` 并通过公网校验。

### 2026-12-24 在线卡查流量与加载速度全面优化（`releases/20261224T075508Z`）

- **精简 `catalog.json` + 预压缩 `.gz`**：移除预拼 `search_text`（改由前端内存构建）及重复 `original_image`/空字符串字段，构建时自动预生成 `catalog.json.gz` / `app.js.gz` / `app.css.gz` / `index.html.gz`；`catalog.json` 原始体积从 **`6.20 MB` → `3.6 MB`**，实际公网 gzip 传输仅 **`633,989 B`（`619 KB`，直降 `90.2%`）**。
- **双分辨率 `240px` 网格缩略图**：新增 [tools/build_thumbs.py](tools/build_thumbs.py)，仅对宽 `>240px` 的高清图生成 `quality=68` WebP 缩略图至 `thumbs/`（**2,802 张共 `46.3 MB`**，vs 原图 **`367.1 MB`**，直降 **`87.4%`**；1,328 张 ≤240px 旧图跳过不二次劣化）；上传至 `server66:/opt/wheel-auth/game/thumbs/` 共用一份，网格优先加载 `/thumbs/`，点开详情才拉高清原图。
- **前端体验与文案**：[docs/cards/lookup/app.js](docs/cards/lookup/app.js) 启用内存搜索索引、手机端自适应每页 `24` 张、动态填充 `index.html` 顶部真实系列与卡牌数（修复旧的 `43 个系列、2,634 张卡牌` 文案）。
- **Nginx 加速与缓存**：更新 `server66:/etc/nginx/conf.d/el-homekey-top.conf`（已备份 `/tmp/el-homekey-top.conf.bak`），开启 `gzip on; gzip_static on; gzip_vary on;`，添加 `/thumbs/` 映射，带 `?v=` 的静态文件返回 `Cache-Control: public, max-age=31536000, immutable`，不带 `?v=` 保持 `no-cache`。
- 实测验证：`el.homekey.top` → `200`（`index.html` `2,002 B`），`8463` → `200`，`POST` → `403`；`S8-117` `20.1 KB` vs `171.4 KB`、`G1-10` `19.6 KB` vs `135.6 KB`、`AS-87` `18.7 KB` vs `164.2 KB`。

### 2026-12-25 可玩版导入全量扩展卡牌数据（+3,852 张，合计 4,122 张实卡）

- 新增 [tools/export_playable_catalog.py](tools/export_playable_catalog.py)，从已清洗的 `docs/cards/lookup/dist/catalog.json` 导出全部可玩类型（`战魂`/`载具`/`魔法`/`持续魔法`/`阵型`）且不在 `prints.json`/`expansion.json` 的新卡至 `data/cards/catalog_cards.json`：**3,852 张 · 67 个系列**（原始 `1,853,906 B`，gzip -9 仅 `354,979 B`）。
  - 分类：`战魂` 2,488、`魔法` 1,207、`载具` 88、`阵型` 52、`持续魔法` 17。
  - 状态：`reviewed` 3,655（王道全牌表/飞书清洗）、`ocr` 101、`missing` 96；含效果正文 `3,552 / 3,852`、含本地/远端 `archive/` WebP 卡图 `3,813 / 3,852`。
- 扩展 [core/CardData.gd](core/CardData.gd)（新增 `series_code`、`data_status`、`art_source`、`has_archive_art`、`is_catalog_card()`）与 [data/cards/CardDatabase.gd](data/cards/CardDatabase.gd)：抽出共用 `_populate_print_card()` 并新增 `_load_catalog()`，`get_card()` 支持全量 **4,153 张**（301 核心 + 3,852 扩展）查询；`get_all_cards()` 保持核心池 301 张不变以兼容现有测试与构筑逻辑，另提供 `get_catalog_cards()`、`get_all_playable_cards()`、`get_catalog_series()`、`get_catalog_cards_by_series()`。
- 升级 [scenes/DeckBuilder.gd](scenes/DeckBuilder.gd) 与 [scenes/ScanArt.gd](scenes/ScanArt.gd)：补齐全部 67 个扩展系列下拉筛选、扩展搜索（匹配卡名/特征/效果/风味），右侧详情完整展示结构化卡面字段及数据状态徽记，无图卡友好占位不再报错。
- 验证：新增 [tests/test_catalog_cards.gd](tests/test_catalog_cards.gd) 及回归 `test_print_duel.gd`、`test_expansion.gd`、`test_s12.gd`、`test_effect_chain.gd`、`test_deck_restriction.gd` 均通过；`DeckBuilder.gd` 与 `ScanArt.gd` `--check-only` 通过。
- 遗留与下一步：这 3,852 张扩展卡已进入可玩版数据库与构筑浏览界面，但**对战规则效果脚本仍按系列逐步补齐**（目前核心可对局规则仍集中在 M1/M8/S12 与少量扩展卡）；如需开放部分“无效果白板/基础关键词”扩展卡直接入组试玩，可再放开 `DeckManager` 与 `DeckBuilder` 的构筑开关。

### 2026-12-25 G1 + G2 全量 345 张实卡升格为真正可玩卡池

- 新增 [tools/export_g1g2_playable.py](tools/export_g1g2_playable.py)，导出 **`data/cards/g1g2.json`（339 张：`G1` 84、`G2` 255，全部有 `archive/` 高清 WebP 卡图）** 和 **`data/cards/reprints.json`（72 张同名复刻映射至已实现 `M1`/`M8`/`M2` 核心卡号）**；与 `expansion.json` 原有 6 张 G2 合计 **`G1` 84 + `G2` 261 = 345 张**，核心可构筑实卡总数跃升至 **`609` 张**。同步重跑 `export_playable_catalog.py`，`catalog_cards.json` 降至 3,513 张零重复。
- 升级 [core/CardData.gd](core/CardData.gd)（`is_print_id()` 覆盖 `G1-*`、新增 `reprint_of`）、[data/cards/CardDatabase.gd](data/cards/CardDatabase.gd)（加载 `g1g2.json`、支持 `canonical_id()` 复刻桥接、桌面端直接缓存加载 `res://archive/<id>.webp`）、[scenes/CardView.gd](scenes/CardView.gd) 与 [scenes/DeckBuilder.gd](scenes/DeckBuilder.gd)（Web 端按需走 `ScanArt.render()`，下拉框 `G1`/`G2` 直接进入可构筑视图）。
- 升级 [core/PrintShift.gd](core/PrintShift.gd)：支持 `变幻『...』` / `变幻「...」` 方括号费用及**双变幻**（如 `G2-104 飞断&苍雷`），直接解锁 **G1 20 张 + G2 38 张 = 58 张变幻卡**。
- 新增 [core/PrintG1G2.gd](core/PrintG1G2.gd) 并接入 [core/PrintDuel.gd](core/PrintDuel.gd) / [core/PrintSpells.gd](core/PrintSpells.gd)：
  - 全部 **72 张同名复刻卡**通过 `CardDatabase.canonical_id()` 直接复用已实现的 `M1`/`M8`/`M2` 魔法、进场、起动逻辑。
  - 专属实现招牌卡：`G1-01 柏骥`、`G1-07 萤火虫`、`G1-08 命运的相会`、`G1-09 结界崩坏`、`G1-10`/`G1-10-SP37 火种`、`G1-11 絮飞`、`G2-01 查查`、`G2-02 轰巴`、`G2-05 烈焰锻造师`、`G2-10 少年怒帝—李玄飞`、`G2-100 丝丝美`、`G2-101 凯文`。
  - 数据驱动解析其余 G1/G2 魔法与进场触发的常见效果（伤害、抽牌、治疗、破坏战魂/魔法、移回手牌、临时 `+AP/+DP` 强化）。
- 在 [core/DeckManager.gd](core/DeckManager.gd) 新增两套合法 50 张实卡预组：`G1 · 升龙柏骥`、`G2 · 双色精选`。
- 验证：新增 [tests/test_g1g2.gd](tests/test_g1g2.gd) 通过（`G1=84 G2=261 reprints=72`，复刻桥接、单/双变幻解析与实机变幻、单卡结算、两套预组合法校验及各 5 场 AI 完整自动对局均通过）；回归 `test_print_duel.gd`（90 场 AI 对局）、`test_shift.gd`、`test_s12.gd`、`test_effect_chain.gd` 全部 0 错误通过。
- 遗留与下一步：部分高复杂度 G1/G2 单卡的特殊规则（如组群、载具附着、多段条件检索、指示物细节）目前只按基础/通用分支结算，后续可按实战反馈逐张精修。

### 2026-12-25 全部 M1–M14 系列升格为可构筑可对战卡池（+1,172 张，核心可构筑达 1,781 张）

- 新增 [tools/export_m_series_playable.py](tools/export_m_series_playable.py)，导出 **`data/cards/m_series.json`（1,172 张，`1,172 / 1,172` 全部有 `archive/` 高清 WebP 卡图，gzip -9 仅 `150,955 B`）**，排除 1 条无图重复记录 `待识别-王道卡表-832`。
  - 覆盖：`M1` 151（+3）、`M2` 121（+116）、`M3` 120、`M4` 103、`M5` 116、`M6` 102、`M7` 90、`M8` 100、`M9` 100（+99）、`M10` 100、`M11` 84（+83）、`M12` 84、`M13` 78、`M14` 78（**`M1`–`M14` 合计 `1,427` 张**）。
  - 扩展 `data/cards/reprints.json` 至 **`210` 条**（本批新增 **`138` 张** M 系列同名复刻映射到已实现核心卡）。
  - 同步重跑 `export_playable_catalog.py`，剩余 `catalog_cards.json` 降至 `2,338` 张（53 个系列，零重复）。
- [data/cards/CardDatabase.gd](data/cards/CardDatabase.gd) 统一循环加载 `g1g2.json` 与 `m_series.json`，核心可构筑实卡总数跃升至 **`1,781` 张**（含 31 张演示卡共 **`1,812` 张**；加上其余扩展池共 **`4,150` 张**）。
- [core/PrintG1G2.gd](core/PrintG1G2.gd) 作用域修正为 `c.art_source == "archive" and CardData.is_print_id(c.id)`：覆盖全部 **`1,511` 张新增可玩实卡（G1/G2/M1–M14）**，同时**绝不覆盖** `prints.json` / `expansion.json` 中 270 张核心精校卡的专属规则（修复了测试发现的 `M1 · 海底人` vs `M8 · 星武装机` 第 7 回合卡牌守恒 `total=50` 误触发问题）。
- [scenes/DeckBuilder.gd](scenes/DeckBuilder.gd) 将 `M1`–`M14`、`G1`、`G2` 全部纳入可构筑视图。
- [core/DeckManager.gd](core/DeckManager.gd) 新增 4 套合法 50+ 张实卡预组：`M2 · 龙魂圣盾`、`M9 · 昼夜行者`、`M11 · 童话星辉`、`M13 · 新纪精选`。
- 验证：新增 [tests/test_m_all.gd](tests/test_m_all.gd)（`M1-M14 total=1427 reprints=138 shift_parsed=146`，4 套新预组合法 + AI 完整对局 + 全程 `total == 51` 守恒）、`test_g1g2.gd`、`test_print_duel.gd`（全部 `M` 预组 **130 场 AI 对局**）全部 0 错误通过。
- 遗留与下一步：所有 `M1`–`M14`、`G1`、`G2` 现已可构筑可对战（复刻桥接 + 关键词 + 146 张 M 系列变幻 + 通用魔法/进场结算）；复杂单卡（组群、附着、多段条件检索等）后续按实战需要逐系列精修。

### 2026-12-25 G1 首批（G1-01～G1-24）逐卡精修与断言验证

- 逐张对照 `data/cards/g1g2.json` 卡面原文，在 [core/PrintG1G2.gd](core/PrintG1G2.gd)、[core/DamageResolver.gd](core/DamageResolver.gd)、[core/PrintDuel.gd](core/PrintDuel.gd) 中精修以下 `G1` 卡牌的精确效果：
  - `G1-01 柏骥`：修正为精确回收墓地特征『玄兵』卡牌并抽 1 牌。
  - `G1-04 龙王—辰轩`：进场检视卡组顶 10 张，将名称含『长老』的战魂加入手牌并洗牌。
  - `G1-05 龙王—辰轩（升龙）`：自动光环，对方战魂受到的所有伤害均 +2（接入 `DamageResolver.adjusted_amount()`）。
  - `G1-06 墨灵`：离场触发检索名称含『柏骥』的战魂加入手牌并洗牌。
  - `G1-17 激流术·瀑白龙`：召唤 `4/4` 水属性特征「龙」的「水龙指示物」放置进我方战区。
  - `G1-20 雨艺`：进场将我方场上一张战魂移动战区。
  - `G1-21 独臂勇者—且风`：进场将场上一张战魂移回手牌。
  - `G1-24 小妖精`：从场上送墓时抽 1 张牌。
- 回归测试：`test_g1g2.gd`（新增 `G1-05` +2 光环、`G1-17` 4/4 水龙指示物、`G1-04` 顶 10 检索断言）、`test_print_duel.gd`、`test_m_all.gd` 全部 0 错误通过。
- 待续（按批精修）：`G1-12/13/14/15/16/18/19/22/23` 中涉及手牌舍弃反制、组群、载具附着、持续魔法结界的卡，以及 `G1-25～G1-84`；之后依次推进 `G2` 与 `M2`–`M14`。

### 2026-12-25 全量原子效果编译管线与 DSL 运行时上线（3,073 张已编译，覆盖全部 4,150 张已导入卡）

- 新增离线原子效果编译器 [tools/compile_card_effects.py](tools/compile_card_effects.py)，对 `g1g2.json`（339）+ `m_series.json`（1,172）+ `catalog_cards.json`（2,338）全部 **`3,849` 张**非核心卡牌进行结构化原子编译，输出：
  - [data/cards/compiled_effects.json](data/cards/compiled_effects.json)：含 **`3,073` 张**有结构化规则的卡牌（原始 `416,405 B`，gzip -9 仅 **`32,476 B`**）。
  - [docs/cards/effect_coverage_report.md](docs/cards/effect_coverage_report.md)：透明覆盖报告（绝不虚报）：
    - `g1g2`（339）：`226` 已编译 + `72` 复刻 + `21` 纯关键词 + `20` 持续/光环，**`unparsed = 0`**。
    - `m_series`（1,172）：`790` 已编译 + `138` 复刻 + `100` 纯关键词 + `127` 持续/光环，**`unparsed = 17`（1.4%）**。
    - `catalog`（2,338）：`1,469` 已编译 + `520` 纯关键词/白板 + `262` 持续/光环，**`unparsed = 87`（3.7%）**。
- 扩充底层规则支持：[core/CardData.gd](core/CardData.gd) 与 [data/cards/CardDatabase.gd](data/cards/CardDatabase.gd) 新增 `magic_resist`（`魔法抗性(X)`）、`immune_to_magic_move`、`has_flying`；[core/BoardState.gd](core/BoardState.gd) 启用 `魔法抗性(X)` 拦截低费魔法；[core/GameState.gd](core/GameState.gd) 启用 `prevent_player_dmg` 挡玩家伤害及自动将扩展卡 `ON_LEAVE` 规则入队。
- 新增统一原子 DSL 运行时 [core/CardEffectRuntime.gd](core/CardEffectRuntime.gd)（30+ 种原子操作、成本校验与扣除、起动次数限制、`SPELL`/`ON_ENTER`/`ON_LEAVE`/`ACTIVATE`/`ON_COMBAT_DMG`/`ON_BATTLE_KILL`/`HAND_DISCARD` 统一接口），按优先级接入 [core/PrintG1G2.gd](core/PrintG1G2.gd) 与 [core/PrintDuel.gd](core/PrintDuel.gd)（核心 270 张 > 210 张复刻 > G1/G2 手工精修 > 编译原子 DSL）。
- `S·E·R·S` 战魂池因 `M8`–`M13` 补齐正式增至 **23 张**，更新 [tests/test_deck_restriction.gd](tests/test_deck_restriction.gd) 验证完整池拒绝非法混编并接受纯 `S·E·R·S` 卡组。
- 验证：新增 [tests/test_all_effects.gd](tests/test_all_effects.gd) 通过（`Total imported=4150 with_dsl=3073 spell=386 enter=356 leave=359 activate=707`，验证 `prevent_player_dmg`、`魔法抗性(5)`、`G1-76 百鬼夜行`、`G1-24 小妖精` 及 100 张随机原子魔法烟测零错误）；全量回归 `test_g1g2`、`test_m_all`、`test_print_duel`、`test_s12`、`test_effect_chain`、`test_shift`、`test_deck_restriction` 全部 0 错误通过。
- 遗留与下一步：仍有 **104 张**（`m_series` 17 + `catalog` 87）复杂异能标为 `unparsed`（如《泡沫悲歌》《十一点五十六分》等特殊胜利条件、多段替换/拷贝/宣言、载具附着、组群机制），以及部分 `CONTINUOUS`/`ENCHANT` 光环需逐卡精修；后续如需把这 104 张特殊卡逐张手写补齐，可对照 `effect_coverage_report.md` 逐批推进。

### 2026-12-25 预组系列升格、10 套官方主题预组复现、图片加载优化与双站上云

- **预组实卡与复现**：新增 [tools/export_precons_playable.py](tools/export_precons_playable.py) 导出 `data/cards/precons.json`（**621 张**，`C1`/`S8`/`S9`/`S11`/`S12`/`S13`/`SD`/`SF`/`ST`/`ST2`/`ST3`，gzip -9 仅 48 KB，`597 / 621` 有图），`reprints.json` 增至 **331 条**，`compiled_effects.json` 覆盖 **3,094 张**（gzip -9 32.9 KB；`g1g2` unparsed=0、`m_series` unparsed=13、`precons` unparsed=5、`catalog` unparsed=78）。核心可构筑实卡增至 **`2,402` 张**。
- 在 [core/DeckManager.gd](core/DeckManager.gd) 复现 10 套官方主题预组（`S12-A` 穿镜奇缘、`S12-B` 女帝号令、`S11-A` 天马骑士团、`S11-B` 斯罗战团、`S11-C` 符文学院、`S11-D` 女武神英灵、`C1` 血族联动、`ST` 吕布、`ST2` 魏军、`ST3` 曹丕）。新增 [tests/test_precons.gd](tests/test_precons.gd) 验证 **10 套全部合法并完成各 2 场 AI 完整对局 + 全程 `total == 51` 守恒**。
- **修复图片加载过慢与网格空白**：
  - 重写 [scenes/ScanArt.gd](scenes/ScanArt.gd)：网格优先拉取 240px `/thumbs/<id>.webp`（404 自动回退 `/archive/`）、6 路并发流式队列、独立双缓存（240 缩略图 + 48 大图）。
  - 修复 [scenes/DeckBuilder.gd](scenes/DeckBuilder.gd)：统一 5×5（25 张/页）流畅分页，修复 `_load_visible()` 误清空可视按钮图标及对 `res://archive/` 误调 `load()` 的问题。
- **双站原子上云（`server66`）**：
  - Web 构建冷载总计 **`28,516,530 B`**（低于 29.9 MB 预算），SHA-256：`index.html` `17349b41...`、`index.js.gz` `3e716eb7...`、`index.pck.gz` `9445280a...`、`index.wasm.gz` `282610a7...`。
  - 更新 `/opt/eternal-wheel` 与 `/opt/wheel-auth/game`，备份于 `/opt/eternal-wheel-backup-20261225` 与 `/root/wheel-auth-game-backup-20261225`。
  - 硬链接补齐 `/opt/eternal-wheel/archive`（`4,130` 张）与 `/opt/eternal-wheel/thumbs`（`2,802` 张，零额外大文件磁盘占用，根盘余 `3.6G`）。
  - 更新 `/etc/nginx/conf.d/homekey-top.conf`（备份 `/tmp/homekey-top.conf.bak-20261225`），补充 `image/webp webp;` 并以更长 `^~` 前缀为 `/eternal-wheel/thumbs/` 与 `/eternal-wheel/archive/` 开启 `Cache-Control "private, max-age=86400"`。
  - 验证：`nginx -t` 通过，`nginx`/`wheel` active；匿名私人入口/缩略图 303，公开登录页 200，公开 PCK/缩略图 401，卡查 `el.homekey.top` 200。

### 2026-12-25 经典老卡与小卡包全量扩充（核心可构筑达 3,807 张）+ 错别字纠正 + 搁置清单 + 上云

- 新增 [tools/export_classic_and_packs.py](tools/export_classic_and_packs.py)：
  - 自动纠正 **`40` 处**错别字/防和谐拆字（`木仓→枪` 15、`弓单→弹` 8、`－→—` 4、`登陆→登录` 3、`申一海格力斯→神—海格力斯` 1、`。。→。` 1、` 』→』` 1、` ）→）` 1）并剥离 `6` 处旧查卡器重复头。
  - 新增升格 **`data/cards/classic_and_packs.json`（`1,405` 张，100% 有高清 WebP 卡图，gzip -9 仅 `133,947 B`，`unparsed = 0`）**：
    - 经典 8 系列（`839` 张）：`AS` 106、`DF` 102、`FH` 110、`KS` 112、`MR` 109、`QX` 114、`SA` 92、`WD` 94。
    - 小卡包/专题（`566` 张）：`P1` 104、`P2` 100、`P3` 83、`SP` 138、`GG` 25、`SS` 24、`JX` 15、`SX` 13、`EL` 10、`S10` 7、`PN` 7、`S1`/`S2`/`S3` 各 6、`BX` 5、`PA` 3、`ST1` 3、`5TH`/`6TH`/`CB` 各 2、`4TH`/`T0`/`T2`/`TW`/`YY` 各 1。
  - `reprints.json` 增至 **`511` 条**（新增 180 条同名复刻）；`compiled_effects.json` 维持 **`3,179` 张**（gzip -9 `33,904 B`）；剩余 `catalog_cards.json` 仅 **`312` 张**搁置卡（gzip -9 `12.4 KB`）。
  - 生成透明搁置清单 [docs/cards/shelved_cards_list.md](docs/cards/shelved_cards_list.md)（共 **330** 条：231 张缺效果正文 + 99 条特殊/模糊/缺图卡）。
- `CardData.gd`、`CardDatabase.gd`、`DeckBuilder.gd` 全面接入 60 个可构筑实卡系列；`昼夜行者` 战魂池因 `M7`–`M9` 补齐正式增至 **24 张**，同步更新 [tests/test_m8_day_night.gd](tests/test_m8_day_night.gd)。
- **全量回归 10/10 全部通过（10s）**：`test_print_duel`、`test_m8_day_night`、`test_all_effects`、`test_precons`、`test_g1g2`、`test_m_all`、`test_s12`、`test_effect_chain`、`test_shift`、`test_deck_restriction`。
- **双站原子上云（`server66`）**：Web 冷载 **`28,590,765 B`**，两站 `index.pck.gz` SHA-256 一致（`b026e099fb1cd2c22b78fd1c94385da2b63473145dd537fc838fa9e82c0b00c6`），公网 `private=303`、`wheel=200`、`pck=401`。


### 2026-12-25 前端页面全面美化、自由/剧情模式分流、设置系统与拟真开包

- **多系列动态主题与设置持久化（纯代码着色，零外部生图）**：
  - 新增 [core/GameSettings.gd](file:///mnt/M/永恒之轮/core/GameSettings.gd)（持久化至 `user://settings.cfg`，Web 按 profile 隔离，管理主题、音量/静音、动画节奏、默认难度、操作习惯）与 [core/UITheme.gd](file:///mnt/M/永恒之轮/core/UITheme.gd)（6 套官方阵营/系列主题：`映界星穹`、`反抗军·赤炎鬼莲`、`希望圣域·天使`、`星武装机`、`元气幻兽`、`幻典战灵`，动态生成全套 Godot 控件样式）。
  - 升级 [assets/ui/table.gdshader](file:///mnt/M/永恒之轮/assets/ui/table.gdshader) 与 [scenes/ArenaBackground.gd](file:///mnt/M/永恒之轮/scenes/ArenaBackground.gd)，通过 [core/EventBus.gd](file:///mnt/M/永恒之轮/core/EventBus.gd) `theme_changed` 信号实时驱动全站背景星空与 UI 控件同步换肤。
  - 新增统一设置弹窗 [scenes/SettingsDialog.gd](file:///mnt/M/永恒之轮/scenes/SettingsDialog.gd)（主题切换、对局与操作节奏、音频滑条与卡图缓存清理），可在大厅、构筑器、剧情模式、对战台随时呼出。
- **新版主大厅 + 自由/剧情模式分流**：
  - 重构 [scenes/Home.gd](file:///mnt/M/永恒之轮/scenes/Home.gd)：顶部导航状态栏（当前卡组/收藏计数/主题徽章/设置）、核心双模式主卡片（**自由模式**：人机对战+难度选择+双控沙盒；**剧情模式**：直达章节界面）、底部功能坞（卡组构筑/开包收藏/卡面鉴赏/设置）。
  - 新增剧情模式入口 [scenes/StoryMode.tscn](file:///mnt/M/永恒之轮/scenes/StoryMode.tscn) / [scenes/StoryMode.gd](file:///mnt/M/永恒之轮/scenes/StoryMode.gd)：展示 4 大篇章（萨卡篇序章可试玩 + 希望圣域/星武装机/迪亚比露筹备中占位）与详情面板。
- **拟真铝膜开包模拟器**：
  - 新增 [scenes/PackOpener.gd](file:///mnt/M/永恒之轮/scenes/PackOpener.gd)：调研 [docs/cards/pack_history.md](file:///mnt/M/永恒之轮/docs/cards/pack_history.md) 与 `/mnt/TheFirst/永轮图鉴v3.3/永轮发展史1/2.jpg` 确认实体补充包形态后，使用官方核心卡原画 + 程序化锯齿铝膜压边与镭射扫光合成 8 款卡包封面，支持**货架选包 → 拖拽/点击撕开封口 + 闪光爆裂 → 逐张翻牌 / 全部翻开 + 压轴高光槽 + NEW 徽章 + 大图预览**，默认 8 张/包（可切 5 张速开）。
- **卡组构筑器与对战台精修**：
  - [core/DeckManager.gd](file:///mnt/M/永恒之轮/core/DeckManager.gd) 过滤 `__active_duel_deck__` 内部文件，新增 `list_saved_decks_detailed()` 与 `rename_deck_file()`。
  - [scenes/ScanArt.gd](file:///mnt/M/永恒之轮/scenes/ScanArt.gd) 提速至 8 路并发 + 在途请求合并去重 + LRU 缓存 + 桌面端优先读 `thumbs/`。
  - [scenes/DeckBuilder.gd](file:///mnt/M/永恒之轮/scenes/DeckBuilder.gd) 补齐搜索防抖、独立搜索结果输出栏（不再搜不到时隐藏中间卡组栏）、可视区懒加载、实时卡类/均费统计条与全屏暗色遮罩卡组管理弹窗。
  - [scenes/DuelArena.gd](file:///mnt/M/永恒之轮/scenes/DuelArena.gd) 接入 `UITheme`、双方 30 HP 动态血条、顶栏设置按钮与动画速度倍率。
- **验证**：新增 [tests/test_ui_polish.gd](file:///mnt/M/永恒之轮/tests/test_ui_polish.gd)，联合 [tests/test_arena_scene.gd](file:///mnt/M/永恒之轮/tests/test_arena_scene.gd)、[tests/test_lobby.gd](file:///mnt/M/永恒之轮/tests/test_lobby.gd) 全部 0 错误通过。
- **双端云端发布（2026-12-25）**：Web 冷载总计 **`28,574,251 B`**（已修复 `UITheme._get_font()` 优先加载 `res://subset.ttf` 保证 Web 中文字体清晰），同步更新 `/opt/eternal-wheel` 与 `/opt/wheel-auth/game`；SHA-256：`index.html` `49e70c26...`、`index.js.gz` `070cfc6f...`、`index.pck.gz` `c3c72504...`、`index.wasm.gz` `8f74a367...`（双端逐字节一致）；回退备份位于 `/opt/eternal-wheel-backup-20261225-ui` 与 `/root/wheel-auth-game-backup-20261225-ui`；`nginx`/`wheel` active，公网匿名私人 `303`、公开登录 `200`、未登录 PCK `401`，根盘余 `3.5G`。

### 2026-12-25 卡图直读 + 复刻匹配恢复 S4–S7 与 GT（核心可构筑达 3,950 张）+ 上云

- 对剩余 `231` 张缺效果正文卡（`GT` 174、`S7` 38、`S4` 9、`S6` 6、`S5` 4）完成分析：
  - **实测拒用低置信度 OCR**：`190×266`～`223×312` 小图放大 3× 后 RapidOCR 置信度仅 `0.53–0.65` 且乱码严重，未采纳进游戏。
  - **精确/标点归一化复刻匹配 `132` 张 + 直接 `read_file` 肉眼读图核对 `11` 张**（`S4-12 烈风螳螂`、`S6-29 异界支援`、`S7-117 魔灵战将`、`S7-24 柏骥（战龙变）`、`S7-41 斗龙巨剑`、`S7-55 激流术·瀑白龙`、`GT-157 白骨博物馆`、`GT-164 黑夜的统治者`、`GT-45 掘岩角虫`、`GT-81 时间魔法师`、`GT-89 工程机兵—稳固`）→ 新增 [tools/recover_s4_s7_gt.py](tools/recover_s4_s7_gt.py) 输出 **`data/cards/s4_s7_gt.json`（`143` 张，gzip -9 仅 `13.6 KB`）**。
  - 修正旧表错标：`S7-55` 真卡名为 `激流术·瀑白龙`（复刻 `G1-17`）、`GT-45` 真实属性为 `风`。
- **现已完成**：`S4`（9/9）、`S5`（4/4）、`S6`（6/6）、`S7`（38/38）全部 100% 完结；`GT` 恢复 86/174（仅剩 88 张 `213×298` 低清糊图且无复刻）；核心可构筑实卡突破 **`3,950` 张**，`reprints.json` 达 **`645` 条**，`compiled_effects.json` 达 **`3,315` 张**（gzip -9 `35.3 KB`）；剩余 `catalog_cards.json` 仅 **`169` 张**（gzip `8.9 KB`）。
- **全量回归 10/10 通过（10s）**；Web 冷载 **`28,636,806 B`** 原子部署至 `server66` 两站（`index.pck.gz` SHA-256 `e32a3a3b0ff87fe7654bec079809e8292ba1461a900d7aec5cef853787876821`），公网 `private=303`、`wheel=200`、`pck=401`。

### 2026-12-25 卡组拖拽构筑 + 对战台真伪 3D 透视 Shader + 中央直击靶区双端上云

- **卡组构筑器交互升级**（[scenes/DeckBuilder.gd](file:///mnt/M/永恒之轮/scenes/DeckBuilder.gd)）：
  - 支持**拖拽入组 / 拖出移走**（左侧卡池拖动卡牌带半透明幽灵预览，中间卡组区亮起“松手加入主卡组/额外卡组”落点光框；卡组列表拖出即移走 1 张；移动端保留竖向滑动、横向拖动触发拖拽）。
  - 支持**左键双击 / 右键快捷 +1、卡组列表右键 -1**；列表自动按费用排序，每条带属性色竖条与费用圆标；新增 **7 柱迷你费用曲线图（0–6+）**。
- **对战台真伪 3D 透视 & 中央直击区**（[assets/ui/perspective_tilt.gdshader](file:///mnt/M/永恒之轮/assets/ui/perspective_tilt.gdshader)、[scenes/BoardSlot.gd](file:///mnt/M/永恒之轮/scenes/BoardSlot.gd)、[scenes/DuelArena.gd](file:///mnt/M/永恒之轮/scenes/DuelArena.gd)）：
  - 新增 2D 单点透视梯形变形 Shader，开启 `45°` 视角时对每张场上单位卡牌按排深与左右列位置进行真实的梯形透视拉伸、平滑过渡与地面阴影，不再只是平面压扁。
  - 在对战台正上方中央新增醒目的 **「对手领袖直击靶区」**（`HeroDirectTarget`），选中攻击者或开始拖拽时直击可用则亮红金大框并显示预计伤害，被护卫阻挡则提示护卫保护；拖拽攻击线升级为发光外描边 + 动态旋转箭头尖端。
- **顺手修复**：[core/CardEffectRuntime.gd](file:///mnt/M/永恒之轮/core/CardEffectRuntime.gd) 第 646 行 `trait` 参数名（Godot 4.7 关键字冲突）改为 `trait_filter`。
- **验证与双端上云**：`test_ui_polish.gd`、`test_attack_preview.gd` 通过；Web 冷载 **`28,610,190 B`**，同步部署 `/opt/eternal-wheel` 与 `/opt/wheel-auth/game`，4 文件 SHA-256（`92a6a182...` / `c6e90cef...` / `b6128b1e...` / `0a51859d...`）双端逐字节一致，`nginx`/`wheel` active，公网 `303`/`200`/`401`。

## 2026-12-26 实卡练习局的埋伏、灵石和开局调度

- 盖放只检验合计门槛，普通部署继续验色。支持点击、拖放、瞬间响应、保密、拦截和翻开。己方法力区能点选指定实体石，起动按优先权入链。进场触发和手动起动分开，朱然先确认再从固定顶八检视。额外法力石计入额外 25 张。标准默认七张，额外与自由默认五张，可指定五或七张。开局可整手洗回一次并重抽五张，AI 默认保留。
- 本地对照 11 张卡图修订 M5-68、P2-48、S9-84、SP-17、SP-90、SP-136 和 S12-A01 至 S12-A05，核对人工记录和对战数据，重新编译后校验一致。详见[说明、回归及未覆盖卡号](docs/rules/ambush_and_stones.md)。
- Godot 4.7 本机 44 个测试脚本通过，含核心 7,802 项断言。新增埋伏、起手与灵石、实机交互三个脚本。另对齐旧测试中的异步优先权、初始化、图鉴与预组数、构筑容量、护卫、阵型移出和载具数据。遍历 29 张埋伏、51 张带起动的灵石和 51 张自身进场处理。另测 15 张旧版法力石起动和 18 张规则式效果，包含魔导地雷、施诗及 16 张河图的检索。规则式操作保留优先权，AI 响应暂不自动选用这类效果。KS-19 仍需对方抽牌阶段开放优先权，复杂效果仍需逐张核对。
- 本批次独立 Web 导出压缩主体 12,711,350 B。含同期组牌、插画改动的工作区快照另测 13,115,709 B，24 张插画外置，通过 29.9 MB 构建检查。两版均用 Chromium 触屏验证双通道人机发牌、整手重抽与直接选法力。混合快照另测图鉴滚动、额外构筑、埋伏、起动及响应等 8 个脚本。未改抽牌前和回合结束的优先权窗口，也未改变幻判定时序。

### 2026-12-26 02:56 UTC 对战 Web 发布

- 从 0d3be1a 单独构建本节修复并发布至[账号版对战](https://homekey.top/wheel/)和个人空间版。两处首页均引用 `index.2b91973e19.pck`，压缩资源包为 2,554,901 B。上一版 `index.1281449a7e.pck` 留存。已有页面可刷新后新开一局。
- 发布版通过 Godot 4.7 全部 44 个脚本、核心 7,802 项断言和账号服务两项测试。Chromium 在本机隔离账号环境验证登录、自由模式发牌和整手重抽。线上核对两处首页和资源包摘要、服务读取权限、登录页和匿名访问限制。未使用线上玩家账号。
- 此发布不包含同期组牌界面改版、插画和独立卡查等未提交改动。账号服务、存档、卡图及服务器配置保持原样。单卡和时点限制见[核对表](docs/rules/ambush_and_stones.md)。

大厅试样 02 见 deliverables/大厅试样/映界星穹.html，M1-149 与 M2-99 取材，已验三尺寸，未发布。

星武装机大厅试样见 deliverables/大厅试样/星武装机.html。M8-03、04、66 已对照，三尺寸验证，仅浏览器试样。

星武装机双景浏览器试样见 deliverables/大厅试样/双景.html，含卡背字标重绘与底栏，三尺寸检查，尚未接入 Godot。

双景试样改用星武装机标志.png，通用字标保留，双背景三尺寸已截图。

地劫字标与试样见 deliverables/大厅试样/地劫.html，已测三尺寸和原卡弹窗，未接游戏。

星武装机大厅已接入天魁和地劫分支，离音、幻罗新增两图。tests/test_star_lobby.gd、lobby_art、ui_polish、lobby 通过。Web 构建 f9d734ce68 本地触控通过，后续上线见下方记录。实录见 deliverables/星武大厅/实机轮播.mp4。

2026-12-27　永恒之轮星武大厅上线，/opt/wheel-auth/game 与 /opt/eternal-wheel 由 876c164b90 更新至 f9d734ce68，保留 PR #3 修正。两处 deploy.py verify 各 122 项 SHA-256、解压、读取通过，nginx 和 wheel active。匿名入口 200/303，包及两张新增图 401/303，未登录生产账号。server66 /root/ew-star-f9d734ce68 内核对版本后可用 python3 deploy.py rollback 回退。

映界星穹、鬼莲小队、希望圣域已实装本地大厅。三套双景与星武分支回归、lobby_art、ui_polish 通过。实录见 deliverables/三主题大厅/实机轮播.mp4，上线见下方记录。

希望圣域新增罗尼亚与执刃分支，5 幅背景、2 枚字标。Godot 五项、Web 0e915c6814 横屏触控和本机画册通过。此包仅为试验，正式版本见下方记录。见 deliverables/执刃大厅/实机轮播.mp4。

2026-12-27　06:28 UTC 大厅主题已上线[账号版](https://homekey.top/wheel/)和[个人空间版](https://homekey.top/eternal-wheel/)。从线上 d663e4c0a5 合入映界星穹、鬼莲小队、希望圣域及罗尼亚和执刃分支，发布 6ea096150d，保留无可响应时的自动让过，未带入并行开发中的剧情。第三枚金白徽章可切换菲尼斯、罗尼亚、执刃。罗尼亚两景，执刃三景含奥迦、阿尔法与阿尔法（原种）。

两站各 127 项校验通过，旧版入口和包保留。浏览器实测横屏触控、五幅新图、暂停和恢复自动轮播、刷新保留分支。隔离账号升级时主题、卡组、收藏、存档版本均保留。生产仅核对文件与未登录访问权限。[实机记录](/mnt/M/永恒之轮/.runtime/hall-release-20261227-8dnQQ2/验收.html)与同目录 web/out 为本次上线基线。后续发布请先复核现网版本。回退位置见运维日志。

2026-12-28 本机规则专项。双向免疫、伤害结算、骨架手牌减费、炎狱督军规则放置与进场触发共 75 项通过，详见 [判据](deliverables/免疫与伤害专项.txt) 及 tests/test_wave_*.gd。当时尚未发布，翱翔之阵后续裁定见下。

2026-12-28 双站与联机裁判 8104c70d6e 已发布。基于 97760c269b 单独移植，见 .runtime/cloud-wave/。翱翔之阵由阵型提供攻击许可，飞马自身失去效果仍可攻击，阵型移除或不满足条件时停用，双印次双席位 28 项通过。旧裁判狼王以持续攻击修正实现，逐枚操作只在开发版。回退见服务器手册第 25 节。

2026-12-28 密语与个人空间前端更新为 d9c6093128，发布源码 .runtime/gallery-cloud/web/src，基于 .runtime/cloud-wave 的 8104c70d6e 增补鉴赏页、中文字体和 14 张图。三国 DIY 五张逐页标明王小刚教了一个神。裁判仍为 8104c70d6e，未更改规则、账号、存档或公开卡查。两站回退见运维手册。

2026-12-28 三国 DIY · 王小刚教了一个神。SP-162 至 SP-166 开放本地构筑对战，见 [规则与卡组码](docs/rules/three_kingdoms_diy.md)。双席出牌、镜像及 36 局回归通过。隔离裁判 .runtime/diy-play/final。线上另有独立排除 DIY 的发布任务，未切换服务器。后续应基于当时发布版合入图包、客户端、卡表和裁判，核对曹操复制的旧卡专用效果。

2026-12-28 三国 DIY 955128524b 已同步上线 /wheel/、/eternal-wheel/ 与 wheel-online，替代 1fb81ec3ad。双席五卡、36 局回归、隔离浏览器构筑和跨入口对战通过。线上双站各 164 项、裁判 327 项和内外 HTTPS 各 46 项通过。旧版与回退见服务器手册，核验见 .runtime/diy-cloud/核验。SP-163 复制旧卡专用效果仍需逐张补测。

2026-12-28 两入口和联机裁判从 955128524b 更新至 f1c06f0ac0。三国 DIY 作者更正为王小刚教了一个神。构筑系列菜单保留全部、全部图鉴、实卡系列编号与三国 DIY，删除主题与非系列分组，不改卡池和开包。构筑、图鉴、署名与加牌回归通过，见 .runtime/diy-menu/check 和核验目录。

### 2026-12-29 DF-65 和 DF-73

[高清卡面](docs/cards/repair2.md) 已上线双站 c7a8b4c6c4 和卡查 20261229-df2，裁判维持 7551c94585。私库 df2-20261229 已验证原件。下次静态包基线见 .runtime/repair2/web。
