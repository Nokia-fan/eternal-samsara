# M1 逐卡复测

配合 [逐卡检验](../../docs/cards/m1_review.md)、[待核问题](../../docs/cards/m1_pending.md) 和 [结果页](../../deliverables/M1逐卡检验/index.html) 使用。以下命令均从已导入的工程根目录执行，使用 Godot 4.7 的调试版可执行文件。

## 文件如何对应

- [reading.psv](reading.psv) 列出 151 个印号的读法和检验重点。关联脚本按子系统索引，个别牌另有跨包配合用例。
- [scenarios.psv](scenarios.psv) 用 188 个独立试次描述局面、操作、点选顺序和目的。首列含实际主卡号，M1-34SP 单独核对。星号指本试次所用卡，场面里的其他牌按所列印号布置。
- [ui_expectations.psv](ui_expectations.psv) 将每个试次的关键结果写成独立判据。搭建局面后由实际游戏完成结算。检查过程不会用预期数值回写游戏。
- [check_ui.py](check_ui.py) 只读 [共用对战驱动](../pack_review/replay.py) 的输出。缺试次、旧场景、缺字段、漏操作、结算未完成和判据不符均不算通过。可以按时间顺序传入多个输出目录，后传入的同名试次优先。
- [law.gd](law.gd) 是引擎用例助手。其余 25 个 gd 各自可运行。例如 [proof.gd](proof.gd) 核同名牌、卡种和双属性，[groups.gd](groups.gd) 核载具与搭载，[portal.gd](portal.gd) 核抽牌替代和优先权。分批记录见 [专项结果](../../deliverables/M1逐卡检验/专项结果.csv)。

## 定向运行

先确认临时空间。把各次输出放到新的项目私有目录，避免覆盖旧记录。

```bash
python3 -IB ~/.local/lib/codex-remote-tuning/space.py
export GODOT="${GODOT:-$HOME/.cache/eternal-samsara/godot-4.7}"
mkdir -p .runtime
OUT="$(mktemp -d "$PWD/.runtime/m1-check-XXXXXXXX")"
M1_RESULTS="$OUT/portal.json" "$GODOT" --headless --path . --script res://tests/m1_review/portal.gd
```

使用 law.gd 的 24 组可通过 M1_RESULTS 写出逐项 JSON。groups.gd 单独使用八个测试函数及断言，运行后要检查标准输出和错误输出，不能只根据进程退出来判断。

以下示例由脚本复制运行所需的工程代码及索引，以触控输入操作 M1-128 末页取牌，再复核实际状态。输出目标 ui 必须是尚未创建的目录。

```bash
python3 -IB tests/pack_review/replay.py --src . --media . --out "$OUT/ui" \
  --packs M1 --jobs 1 --touch --screen --match '^M1-128[.]pages$' tests/m1_review/scenarios.psv
python3 -IB tests/m1_review/check_ui.py "$OUT/ui" --match '^M1-128[.]pages$' --out "$OUT/pages.json"
```

保留 --screen 会调用 xvfb-run，以 1280×720 运行。去掉该选项即用无头显示驱动，触控输入维持不变。默认只保存前三个效果选择画面。这例的选页、选牌是第四和第五个选择。本次在隔离测试副本中将 tests/g1_review/arena.gd 的拍照上限从 3 增至 5，未改对局或点选逻辑。要复现全部 188 场，两个命令同时去掉 --match 和对应正则，使用新的输出路径。没有要求对每个印号保存截图。

## 判据读法

`1.a1.ap=7 1.G+G1-07 1.h=M1-19 menu~灼刃刀客 pick~飞蛇毒舌` 检查第一步后的攻击力、对方墓地、我方手牌及实际菜单和点选。每一项都须满足。

|语法|含义|
|---|---|
|before.、1.、2.、省略前缀|操作前、第一步后、第二步后、最终状态|
|小写、大写|己方和对方。a1、d1 分别表示攻击一和防守一，u 为在场单位编号列表。|
|l、t、h、g、s、e、m、f、x|生命、牌库、手牌、墓地、石、额外、魔法、阵型、移出区|
|#、=、+、!、~、^、$|取数量、完全相同、列表包含、列表不含、含子串、前缀、后缀|
|menu、pick、step、log|非优先权菜单、实际点选、操作记录、战报|
|Y、N、-|真、假、空值或空列表|

快照中战魂的 ap、dp、护盾、临时状态、乘员和武装等按实际字段检查。判据含空格时可用双引号包住整项。结果表保留每个条件对应的实测值及操作序列，重放失败时先看该次输出的 run-*/godot.log 和相应 ui-M1-*.json。
