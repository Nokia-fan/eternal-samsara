# M2、M3 独立复测

[离线逐卡页](../../deliverables/M2M3逐卡检验/index.html)　[执行结论](../../docs/cards/m23_review.md)　[待核与边界](../../docs/cards/m23_pending.md)　[汇总表](../../deliverables/M2M3逐卡检验/逐卡汇总.tsv)　[实测原始值](../../deliverables/M2M3逐卡检验/判据与实测.json)

## 核对口径

- [prints.psv](prints.psv) 固定 242 个印号的文字、属性、徽章、费用、种类、攻防、特征和能力。各项依据存于 [evidence.psv](evidence.psv)，原照片、PDF 和归档图分别记 SHA-256。王道表为原始 Excel 行号。空字段表示缺少对应来源，不能用同名再版抹掉差异。
- [confidence.tsv](confidence.tsv) 单列证据强度例外及需要保留的疑问。其余印号按高置信归类。高置信只表示当前采用的字样或适用性有清晰依据。复制技能的跨包组合、未明示的裁定仍看待核范围。
- [printing.gd](printing.gd) 读取固定抄件与真实运行时卡库，核查印字、能力、图像路径、构筑、法力、充能、部署与基本战斗条件。能力数字、载具限制、专用名称有单独核对表。结算时不从引擎输出反推预期。
- 每个独立效果试次占一个六列文本行。[trial.gd](trial.gd) 只为各局建立初态，提交真实命令、选择和连锁，并比较手写终态。[run.gd](run.gd) 校验编号唯一、输出原始选择项、实际选择、快照与断言。所有阶段的试次都用真实卡号，定向设置的生命、单位、牌堆和指示物不会声称由自然起手演变而来。
- 本号与 G2 对照以试次名称开头的印号区分。报告按交叉效果索引把 G2 对照附在对应主号下，判据依该试次实际印号单独书写。每个本号至少有一条直接试次，不能靠某条 G2 对照充数。

## 本地复跑

从已具备 Godot 4.7 脚本索引和资源的项目根目录运行。下面使用本机 Bash，输出留在独立临时目录。多组名来自六列文件表头，不会误读材料抄件或触控方案。

```bash
set -euo pipefail
python3 -IB ~/.local/lib/codex-remote-tuning/space.py
GODOT="${GODOT:-$HOME/.cache/eternal-samsara/godot-4.7}"
OUT="$(mktemp -d "$PWD/.runtime/m23-check.XXXXXXXX")"
T="res://tests/m23_review"
groups="$(cd tests/m23_review && grep -l '^试次|初态|' *.psv | sed 's/\.psv$//' | sort | paste -sd,)"
"$GODOT" --headless --path . --script "$T/printing.gd" -- "$OUT/printing.json"
"$GODOT" --headless --path . --script "$T/run.gd" -- "$groups" "$OUT/trials.json"
"$GODOT" --headless --path . --script "$T/run.gd" -- tactics_m3 "$OUT/panda.json" M3-15.
"$GODOT" --headless --path . --script "$T/run.gd" -- denial "$OUT/denial.json" M3-97.
```

单测第三个自定义参数按试次前缀筛选。确认输出中的试次数不为零，检查退出码和脚本错误。复测版应没有 `FAIL|`、`SCRIPT ERROR` 或 `ERROR:`。旧版对照的预期退出码可为 1，代表存在差异，运行异常不纳入统计。

以下脚本单独运行，不叠加至逐效分母。

```bash
for item in costs mounted_control marks; do
    "$GODOT" --headless --path . --script "$T/$item.gd"
done
xvfb-run -a "$GODOT" --rendering-method gl_compatibility --audio-driver Dummy \
    --resolution 1440x900 --path . --script "$T/formation_ui.gd"
```

## 试次符号

| 字段 | 解释 |
| --- | --- |
| 试次 | 印号、英文点和情景名。例如 `M2-66.lost`。星号代入该试次的主印号，纯数字按 G1 编号解析。 |
| 初态 | 小写代表我方，大写代表对方。`h t g r s m e b l` 依次为手牌、卡组、墓地、移出、法力石、魔法、额外、阵型、生命。`a d` 为攻防区，均从一开始。`t` 首项是卡组顶。 |
| 法力与附件 | `f` 的 0 至 5 对应火、水、风、地、光、暗，`f=-` 不额外预置。`w=a1:编号` 为乘员，`j` 为武装，`k` 为结界。指示物用 `mark=a2:血红` 或 `mark=a2:1:1`，已有战斗修正用 `bonus`。 |
| 行动 | `deploy.a1` 部署，`cast.h` 使用手牌魔法，`reply.H` 对方手牌响应，`skill.a1` 起动，`sskill.s1` 灵石，`magic.m1` 场上魔法，`form.e` 阵型，`hand.h` 手牌规则，`end` 到回合末。空格分隔各步完整结算，`+` 在清空连锁前追加命令或改变对象状态。 |
| 选择 | 按 `>` 分隔待点选的子串，`_` 对应空格。问号或无后续偏好时点第一项。写了选择却未执行，或菜单里找不到要求的字样，均算未通过。 |
| 独立预期 | `ok=110` 表示前三次命令中的前两次被接受，第三次被拒。`A1.power=1/2` 比较攻防，`g.sort` 忽略墓地顺序，`t.top` 和 `t.last` 分别比较顶、底。`-` 表示无卡。`has.2` 或 `absent.2` 核查第二层实际候选，省略序号则看全程。 |
| 依据与区别 | 用中文单列该局要区分的条件。若已有选择动作，即使最终数值偶然相同，也要检查选项与选择阶段。 |

例子可看 [双子目标离场](tactics_m2.psv)、[白水江的展示](tactics_m3.psv)、[多选和同名副本](batches.psv)、[物念皆拒的三种来源](denial.psv) 和 [复制后取得的自动效果](copied_auras.psv)。

## 触屏与原始记录

[scenarios.psv](scenarios.psv) 与 [ui_expect.psv](ui_expect.psv) 配对。补充的单位、载具用例在 [more_units.psv](../pack_review/more_units.psv) 和 [more_expect.psv](../pack_review/more_expect.psv)。[统一战场脚本](../pack_review/arena.gd) 负责实际触控、优先权和 HUD 记录，方案本身不会标成已通过。下例对本目录方案的实际 JSON 做只读核查，参数传一次完整录制的目录或不重叠分片。

```bash
python3 -IB tests/m23_review/verify_ui.py "$RUN_DIR" --only M3-97 --output "$OUT/ui.json"
```

[report.py](report.py) 把原版和复测结果与已冻结的六列判据做逐项交叉检查。缺印号、缺案、重号、判据变化或复测失败都会阻止生成。先在独立的旧版工程运行相同判据，取得 `OLD` 中的记录。目录里有旧版缺号时保留“修复前缺卡”的明确记录。跨批次要先按试次名取与本次初态、动作、选择及预期完全一致的记录。不能通过覆盖失败局来消除差异。

```bash
python3 -IB tests/m23_review/report.py \
    --print-before "$OLD/printing.json" --print-after "$OUT/printing.json" \
    --before "$OLD/trials.json" --after "$OUT/trials.json" --out "$OUT/report"
xvfb-run -a python3 -IB tests/m23_review/check_report.py
```

浏览器检查使用本机 Chromium 和 Python Playwright。页面原件按 `deliverables/M2M3逐卡检验/` 相对位置链接归档图和统一触屏报告。复核另存的页面时保留该目录层级，并通过 `--page` 传入新路径。页面只使用内嵌数据，不联网。
