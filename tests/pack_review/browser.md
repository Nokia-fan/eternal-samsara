# 八包 Chromium 触屏复测

[完整复测步骤](README.md) · [按印号查看](../../deliverables/八包逐卡复测/index.html) · [G1 首轮独立浏览器步骤](../g1_review/README.md)

完整专项共 925 例，含 G1 新增 37 例。首轮 G1 的 228 例、84 个详情和长菜单另测。基础 672 例使用 X11 实窗与无头触屏，未计入 Chromium 专项。

## 全量专项

先按复测步骤准备 `WORK/base` 和 `WORK/screen`，两批的 `all.psv` 和场景代码应相同。设 `TEMPLATES` 为含 `web.zip`、`noto.ttf`、`OFL.txt`、字体工具虚拟环境 `venv` 的本机目录。将浏览器导出及记录放在可建符号链接的新目录。

```bash
SNAPSHOT="$WORK/base/project"
SCENARIOS="$WORK/base/all.psv"
X11="$WORK/screen"
HEADLESS="$WORK/base"
python3 tests/pack_review/browser_build.py "$PWD" "$SNAPSHOT" "$SCENARIOS" "$TEMPLATES" "$WORK/web-all" --godot "$GODOT" --special
python3 tests/pack_review/browser_suite.py "$SNAPSHOT" "$WORK/web-all" "$X11" "$HEADLESS" "$WORK/mobile-all" --batch 18 --jobs 2
```

`--resume` 核对构建文件、驱动和试次清单，复验已经完成的记录，仅重跑中断组。若已保留下面的 17 个快测结果，可在首次启动时加 `--skip-sample`，只补其余 908 例。续跑时保留这个参数。单独核对时用新目录和 `--only M1-38.stone,G2-97.pair_pilot`。G1 增补使用表内试次 `G1-29.self`，对应报告的 `G1-29.extra-self`。

检查 `summary.json` 和各组的 `comparison.json`。收到的点触与屏内坐标、目标、战位、操作、菜单和结算必须符合判据。读图差异单列为 `art` 并使批次返回非零，先留原始帧，再复核。新增诊断会在每步初次读取 HUD 后另记 `board_readings`，最多再等 1.5 秒，检查对象仍在同一席位、同一战位且贴图可见。比较器仍单独检查原始读数。浏览器截图和本地实窗截图的分辨率不同。

## 七包 17 例快测

本组抽检从七包桌面复测中选取 17 个覆盖多步操作、跨区选择、同名对象与私密手牌的用例。Godot Web 构建沿用同批次布阵、原版战场与菜单。浏览器使用 Chromium 手机视口和 Playwright 点触真实 Canvas，测试脚本从 Godot 读取收到的触摸事件、战场 HUD 和结算状态。

| 卡包 | 用例 | 操作 |
| --- | --- | --- |
| G2 | `G2-40.extra`、`G2-198.swap`、`G2-197.repel` | 用墓地、手牌、移出区支付额外放置，选择法力石和墓牌后按序回底，交战中回底并改选攻击目标 |
| S1 | `S1-05.search`、`S1-06.draw` | 顶五检索两张鸟战魂，摸卡阶段发动瞬间并保留载具 |
| S2 | `S2-03.search`、`S2-06.arm` | 顶五检索岩石，选取对手战魂身上的灵魂武装 |
| S3 | `S3-03.place`、`S3-06.release` | 手牌战魂在魔法结算后进场，连续放置两名搭载乘员 |
| M1 | `M1-117.rider1`、`M1-117.rider2`、`M1-116.swarm`、`M1-129.counter` | 两名同名乘员各自结界及返底，跨区移动再放置，对手响应及卡组顶六重排 |
| M2 | `M2-88.maximum`、`M2-81.mount` | 同名墓牌分别转为法力石，从牌组揭示并选另一载具改搭载 |
| M3 | `M3-104.pierce`、`M3-29.multiple` | 只见背面的对手手牌二选一，场上与墓地共三张黑潮搭载 |

## 复测步骤

使用已经完成无头与 X11 复测的工程副本。准备同批次的试次表、Godot 4.7、现有 Web 导出模板目录、系统 Chromium 和 Python Playwright。以下命令从项目根目录执行。

```bash
export PYTHONDONTWRITEBYTECODE=1
python3 tests/pack_review/browser_build.py "$PWD" "$SNAPSHOT" "$SCENARIOS" "$TEMPLATES" "$WORK/web" --godot "$GODOT"
nice -n 8 python3 tests/pack_review/browser_touch.py "$SNAPSHOT" "$WORK/web" "$WORK/touch"
python3 tests/pack_review/browser_compare.py "$SNAPSHOT" "$WORK/touch" "$X11" "$HEADLESS"
```

浏览器监听本机回环地址。默认 844×390 CSS 像素、1× 像素倍率、SwiftShader。可使用 `--dpr 2` 生成高分辨率截图，或在支持的本机显卡上用 `--angle gl`。驱动末尾可指定若干用例重跑，每批使用新输出目录。若两条同名乘员试次来自独立 X11 批次，比较器接受 `--riders` 指定该批次。

浏览器输出 `browser.json`、每局的 `ui-*.json`、截图及日志。比较输出 `comparison.json`，保留每场与 X11、无头原件的对应路径、触摸计数、各阶段、菜单及差异。无结界的乘员在旧桌面记录中可能省略 `rider_enchant`，该字段与新记录的全空数组对应。浏览器数据中的非空挂载结界按原值核对。测试覆盖 Chromium 模拟手机触控、横屏视口与本地测试局。
