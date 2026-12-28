# G2 实卡局复测

[逐卡判读](../../docs/cards/g2_review.md) · [印面冲突与待核](../../docs/cards/g2_pending.md) · [图像对读](../../deliverables/G2逐卡检验/index.html) · [逐号对照实测](../../deliverables/G2逐卡检验/逐号对照实测.csv) · [界面专项](../../deliverables/G2逐卡检验/界面专项.csv)

## 怎样判断结果

- [reading.psv](reading.psv) 按 G2-01 至 G2-261 单独写明费用、攻防和应观察的行为。G2-127SP 是旧图鉴中的另一张图，不另算一个可操作编号。
- [faces.gd](faces.gd) 检查卡面字段。[print_rules.gd](print_rules.gd) 和 [element.gd](element.gd) 另测触发数量、搭载特征、多个防守、变幻费、双色和法力石属性。印刷字段核对不能代替对局验证。
- [basis.gd](basis.gd) 只负责建立局面、查找选项及驱动引擎。专项脚本用实卡编号构造成功、不满足条件、换目标和时效等对照。判据直接写在各脚本中。看 Godot 是否出现脚本错误或断言失败，并检查最后的完成标志。仅凭进程退出码可能漏掉脚本断言错误。
- [boundaries.psv](boundaries.psv) 是 32 个专门给 G2 写的场景，覆盖物理卡替换、同名与异名、首次或第二次、不同牌区、受到实际伤害及免疫。运行 [boundaries.gd](boundaries.gd) 会逐项比较菜单和状态。其驱动来自 [M2 / M3 用例工具](../m23_review/trial.gd)。
- [editions.gd](editions.gd) 另核黄道卫士、暴烈怒涛号的题名计数及变幻，真理太阳造成神圣伤害与免疫，以及暴躁心律两个印号受触发限制时的表现。M3-121 的“珀耳”仍缺同号原印，测试只记录现有资料对对局和构筑的影响。
- [scenarios.psv](scenarios.psv) 与 [ui_expectations.psv](ui_expectations.psv) 以相同试次编号关联。前者配置初始局面和点击顺序，后者独立给出预期。成功、失效、无对象、不足费及主动放弃分别记载。[check_ui.py](check_ui.py) 还会检查实际点击、操作异常以及未结算的连锁或弹层。

## 受影响时可单独运行

在已完成 Godot 4.7 资源导入的项目副本根目录运行。以下命令为 Bash，每条可单独执行。只读查看报告和结果表无需再次运行。

```bash
GODOT="${GODOT:-$HOME/.cache/eternal-samsara/godot-4.7}"
mkdir -p .runtime
G2_OUT="$(mktemp -d "$PWD/.runtime/g2-check-XXXXXXXX")"
"$GODOT" --headless --audio-driver Dummy --path . --script res://tests/g2_review/faces.gd
"$GODOT" --headless --audio-driver Dummy --path . --script res://tests/g2_review/editions.gd
G2_RESULTS="$G2_OUT/boundaries.json" "$GODOT" --headless --audio-driver Dummy --path . --script res://tests/g2_review/boundaries.gd
```

|想复核的行为|专项脚本|
|---|---|
|实际破坏与离场、攻击时点、可防止与不可防止|[fire.gd](fire.gd)、[battle_step.gd](battle_step.gd)、[prevention.gd](prevention.gd)|
|乘员、载具、转移、变幻后来源和原持有人|[fleet.gd](fleet.gd)、[passenger.gd](passenger.gd)、[context.gd](context.gd)、[zones.gd](zones.gd)|
|天使、护盾、神圣伤害、起动和触发免疫|[angels.gd](angels.gd)、[divine.gd](divine.gd)、[scope.gd](scope.gd)、[silo.gd](silo.gd)|
|甲系、法力石、不同区域置石、圣域、羔羊和七封印|[sand.gd](sand.gd)、[famine.gd](famine.gd)、[sanctuary.gd](sanctuary.gd)、[seals.gd](seals.gd)|
|手牌与战区选择、乘员换装、超圣骸及额外结界|[fantasy.gd](fantasy.gd)、[pilots.gd](pilots.gd)、[relics.gd](relics.gd)、[enchants.gd](enchants.gd)|
|额外构筑、同进、检视张数、位置和主牌门槛|[extra.gd](extra.gd)、[zodiac.gd](zodiac.gd)、[construction.gd](construction.gd)|
|战斗中检视顶六、回底、同名禁入和换石|[order.gd](order.gd)|

## 对照相同和不同印次

[对应编号表](../pack_review/paired.psv) 只用于确定可对读的印次。费用、特征、是否为同名及效果范围分别看实卡。两个脚本都实际使用 G2 的卡片数据。

- [reprint_m1.py](reprint_m1.py) 在独立目录生成测试子类，只重载取卡和结果登记。保留脚本内明确要求原印号的支援角色。对照表中直接指定 G2 的测试与由 M1 换印的测试分列。原测试不输出数值时，结果表只记断言是否成立。
- [reprint_m23.gd](reprint_m23.gd) 从各组场景表选取目标编号，按本号替换，保留其他角色。G2-119 的移出与回底、141 的蛮牙与反抗军、153 的自动治疗、160 的门槛和 218 的攻守范围分别写明。限定 `G2_ONLY` 可按逗号分隔多个 G2 印号，`--` 后选填测试组。

```bash
python3 -IB tests/g2_review/reprint_m1.py --out "$G2_OUT" --godot "$GODOT" --groups order,field
G2_ONLY=G2-153 G2_RESULTS="$G2_OUT/music.json" "$GODOT" --headless --audio-driver Dummy --path . --script res://tests/g2_review/reprint_m23.gd -- combat,grave
```

## 复现界面操作

以下示例只跑复燃和真理太阳。依赖 `xvfb-run` 和 [实机驱动](../pack_review/arena.gd)，原始实录在临时目录。用 `--partial` 只核所选试次，其他场景列作未运行。可直接把已有实录目录交给核验脚本。复核整个本包专项时，移除编号筛选和 `--partial`，确保缺失试次也会被发现。

```bash
python3 -IB tests/pack_review/replay.py tests/g2_review/scenarios.psv --godot "$GODOT" --jobs 1 --touch --screen --only G2-167,G2-125 --out "$G2_OUT/touch"
python3 -IB tests/g2_review/check_ui.py "$G2_OUT/touch" --partial --out "$G2_OUT/checked.json"
```

界面判据用 `p`、`q` 区分我方与对方，`a1`、`d1` 为攻一和防一，`mid1` 指第一次操作结束时。`=` 要求完全一致，`!` 为不相等，`~` 为包含，`^` 为不包含，`-` 表示空。选项标签由 `menu` 和 `pick` 区分可选项与实选项。实际场景需要的次数、位置、实伤及手牌顺序均按各行判据判断。

## 记录边界

各阶段结果按当天参与的代码和场景记录。跨包后续修改以集成复测为准。G2-55 当前服从项目的防守区优先拦截约束，未实现印面越过防守区的一段。其他有争议的原字、同名判断和规则范围另见[待核项](../../docs/cards/g2_pending.md)。本包没有把“一次能出牌”或“对局走完”计为各项附属效果均已验证。
