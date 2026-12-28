# 八包战场复测

[图文对照](../../deliverables/八包逐卡复测/index.html) · [检验范围](../../docs/cards/pack_review.md) · [版本与证据缺口](../../docs/cards/pack_pending.md) · [G1 原判复核](../../docs/cards/g1_transition.md) · [浏览器触屏](browser.md)

## 打开一局

从已导入的 Godot 4.7 工程根目录运行。Python 3.10 以上，Linux 本机使用支持符号链接的工作目录。`GODOT` 指向引擎文件。手动操作需要桌面会话，命令行核对可无头运行。测试目录用 `.gdignore` 与发行包隔开。

```bash
export GODOT="$HOME/.cache/eternal-samsara/godot-4.7"
python3 tests/pack_review/manual.py --list M1-117
python3 tests/pack_review/manual.py M1-117.rider1
```

复制报告里「复测布置与操作」下的整行命令即可。F5 复位，PgUp、PgDn 切换上一局和下一局，窗口标题显示当前目的。双方都由你操作，无响应自动让过已关闭。每次打开使用临时工程与临时存档。关闭窗口只结束本次试验。

| 要看什么 | 可复制的用例编号 | 观察点 |
| --- | --- | --- |
| 选牌时点 | `G1-08.extra-timing` | 先宣言，双方让过后才显示放置候选。 |
| 同名不同印号 | `G1-52.twin` | 选走小妖精，两张火种可按印号排出两种顺序。 |
| 版本差异 | `G1-29.self`、`G1-29.extra-self` | 同一对象范围分别用首轮与补测口径解释。 |
| 强制护卫 | `G2-55.guard` | 有防守单位时，当前规则阻止越过防守区。 |
| 额外法力与目标 | `S1-05.search`、`S2-06.arm`、`S3-06.release` | 查看顶五检索范围、敌方武装和两名乘员的顺序。 |
| 指定战位 | `M1-97.release` | 解放武装，指向防区 3，战马显示 3/3。 |
| 同名乘员 | `M1-117.rider1`、`M1-117.rider2` | 仅选中乘员的凝云盾回底，另一张保留。 |
| 移出对象 | `M2-66.twins` | 分辨同卡名及不同战位。 |
| 双方交接 | `M3-102.choose` | 对方手牌两张，由对方选弃。 |

全表 1,825 个用例。G1 原始编号起首加 `G1-`，新增专项在小数点后加 `extra-`。例如原始场景表 `29.self` 和增补表 `G1-29.self` 对外分别是 `G1-29.self`、`G1-29.extra-self`。套件内部仍用各自表里的试次名。其余七包原名不变。

```bash
python3 tests/pack_review/manual.py G2-236.return --check-keys
python3 tests/pack_review/manual.py --check-layouts deliverables/八包逐卡复测/原始记录.zip
python3 tests/pack_review/check_delivery.py --sha256
```

第一行实际注入复位和翻页按键。第二行重新布置全部开局，等战场处理无目标触发再取样。旧记录有时省略没有结界的乘员列表，只将缺省与全空视为等价。第三行在本机核对表格、链接、初态目录、原始记录、浏览器读数索引和文件摘要，不启动游戏。以上操作都可无头运行。

## 数据与场景

```bash
python3 tests/pack_review/data_test.py
mkdir -p .runtime
WORK="$(mktemp -d "$PWD/.runtime/replay.XXXXXXXX")"
python3 tests/pack_review/suite.py --out "$WORK/base"
python3 tests/pack_review/suite.py --screen --out "$WORK/screen"
python3 tests/pack_review/compare_inputs.py "$WORK/screen" "$WORK/base" --out "$WORK/inputs.json"
python3 tests/pack_review/suite.py --auto-reference "$WORK/base" --out "$WORK/auto"
```

- 数据重建需要本机归档的图鉴和来源表。`--simple` 仅检查当前卡表和关键字段。完整检查在临时目录运行导入器，比较八包实卡、复刻索引和编译表。
- `suite.py` 覆盖 672 个基础场景、925 个专项。基础场景来自七包当前实卡，额外卡从牌堆进入，其他牌从手牌开始。不会为施放成功而修改先决条件。专项使用 [G1 新增](g1_extra.psv)、[三个 S 套组](scenarios.psv)、[G2](../g2_review/scenarios.psv)、[M1](../m1_review/scenarios.psv)、[M2 与 M3](../m23_review/scenarios.psv)、[跨包](cross_ui.psv)、[对应印次](reprints.psv)、[补充单位](more_units.psv)和[同名乘员](riders.psv)。
- `--screen` 使用 Xvfb、兼容 OpenGL 的渲染器和 1280 × 720 实窗。可用 `--jobs 2` 减少并行，默认 3。每次指定新输出目录。核对已有完整批次用 `python3 tests/pack_review/suite.py --verify "$WORK/base" --out "$WORK/recheck"`。
- `verification/summary.json` 汇总场数与通用读数。`verify.json` 保存使用者、生命、手牌、战位和窗口状态。分组判据单列。套件校验每个专项恰好有一组效果判据。比较器保留动作顺序、HUD、日志、菜单、阶段、连锁、起止局面和每步快照，忽略设备、坐标和截图路径。
- 自动让过批次先复核完整的手动基准。仅跳过没有其他可行动作且选择让过的窗口，逐项比较余下操作。用 `--verify "$WORK/auto" --auto-reference "$WORK/base" --out "$WORK/auto-recheck"` 可只验存量记录。直接用依赖可见菜单深度的手动判据评价自动批次，会漏掉未弹窗的入链步骤。
- 单局自动操作示例为 `python3 tests/pack_review/replay.py --touch --only M1-117.rider1 tests/pack_review/riders.psv`。仅采集该场景，不产生完整套件的通过结论。

## 独立判据与 G1 原始试次

继续使用上面的 `WORK`。每组另开临时设置与数据目录。以下脚本只做本机规则及席位模拟，不连接正式房间。

```bash
(
  set -e
  export XDG_DATA_HOME="$WORK/data" XDG_CONFIG_HOME="$WORK/config" XDG_CACHE_HOME="$WORK/cache"
  export G1_OUT="$WORK/rules"
  mkdir -p "$G1_OUT"
  for part in checks boundaries zones interactions techniques editions ai_ui online
  do
    "$GODOT" --headless --path "$PWD" --script "res://tests/pack_review/$part.gd"
  done
)
python3 tests/g1_review/replay.py --compare --screens
```

前六组分别产生 `supplement.json`、`boundaries.json`、`zones.json`、`interactions.json`、`techniques.json` 和 `editions.json`。后两组核对 AI 界面和联机席位。另见 [G2 规则](../g2_review/README.md)、[M1 规则](../m1_review/README.md)、[M2 与 M3 规则](../m23_review/README.md)。

最后一行按 [G1 原始试次](../g1_review/README.md)跑 228 场。取其输出的「隔离复测目录」作为下文的 `G1_RUN`。使用默认首轮归档与新增专项做逐项复核。

```bash
python3 tests/pack_review/g1_transition.py "$G1_RUN" "$WORK/rules/supplement.json" \
  "$WORK/base/verification/verify.json" --out "$WORK/g1-compare.json"
```

按原规则重放的结果完整保留。首轮 29 条现存差异和 21 条不再生成的检查另见逐项复核。请同时查看具体测试的现场读数和待核说明。
