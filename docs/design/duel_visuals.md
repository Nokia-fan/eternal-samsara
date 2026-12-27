# 《永恒之轮》战场美术与布局

2026-12-26 · Godot 4.7 · 横屏

## 先看实卡

战场沿用原来的双层战位和暗色桌布。角色、载具和阵型各有自己的时代与画风。把 M1 的[乌玛](../../assets/prints/webp/M1-80.webp)、[萨卡](../../assets/prints/webp/M1-149.webp)和[热盾守卫](../../assets/prints/webp/M1-03.webp)放在一起，可以看到它们通过同一套银圈属性、白字黑边和斜分攻防栏相互呼应。对局保留这套读牌顺序，让不同映界的插画自己表现差异。

[旧官网世界观存档](https://web.archive.org/web/20160515163634id_/http://el.cncgcg.com/background.php)和[项目来源索引](../worldview/lore_source_archive.md)说明了轮、世界与个体命运的关系。轮的图案直接取自收录的卡背。不同场景通过阵型实卡进入各自的半场，空场使用原有的[桌布着色器](../../assets/ui/table.gdshader)与主题色。

## 图源与识别

![实卡七种属性纹章](../../assets/duel/attributes.webp)

| 位置 | 来源 | 显示方式 |
| --- | --- | --- |
| 牌库、额外、对手手牌、埋伏和盖放动画 | [原卡背](../../assets/ui/back.png)，与 V3.3 图鉴的「永轮卡背.png」逐字节一致 | 保持原图比例。对手手牌只读取公开张数，盖放状态不保留单位名称、属性、攻防和旧图请求。 |
| 火、水、风、地 | [M1-03](../../assets/prints/webp/M1-03.webp)、[M1-23](../../assets/prints/webp/M1-23.webp)、[M1-61](../../assets/prints/webp/M1-61.webp)、[M1-42](../../assets/prints/webp/M1-42.webp) | 左下银圈按原像素取出，保留颜色、边缘金属和黑色图形。 |
| 光、暗、无 | [M1-80](../../assets/prints/webp/M1-80.webp)、[M1-86](../../assets/prints/webp/M1-86.webp)、[M8-97](../../assets/prints/webp/M8-97.webp) | 无属性使用灰底六芒星。自由法力只列六种可选属性。 |
| 公开战位 | [战位取景](../../scenes/ArtFraming.gd)和[对应的实卡图](../../scenes/DuelArt.gd) | 左下显示属性和短卡名，右下[攻防栏](../../scenes/CombatBadge.gd)用白底黑字，左攻右防。数值取当前对局，卡图保持原色。 |
| 实体灵石与持续魔法 | 对应实卡 | 有原图时显示该卡。基础纯法力石的旧色块由属性纹章代替。 |

[属性导入脚本](../../tools/import_duel_marks.gd)记录了七张实卡的坐标。变更来源时先复核银圈边界，然后从项目根运行 `godot --headless --path . -s tools/import_duel_marks.gd` 并重新导入。输出为 7 个 96 像素方格的无损 [WebP 图集](../../assets/duel/attributes.webp)，顺序与 `Enums.Element` 一致。图集、卡背使用多级纹理。手牌、魔法缩略图和平铺卡面按[屏幕像素采样](../../assets/duel/hand_card.gdshader)，固定短标题使用本项目的 [Noto Serif CJK SC 子集及许可](../../assets/duel/duel-title-OFL.txt)。

## 牌桌与操作

- **站位**　从上至下为对手防守、对手攻击、己方攻击、己方防守，每排三格。中线标出回合与行动方。绿框表示可以宣言攻击，青框标明所选攻击者，橙框标明合法目标。直接攻击可点或拖向对手生命条，护卫存在时显示阻挡提示。
- **左侧**　生命、牌库、法力。点牌库区域可试看阵型，已有阵型时查看该卡。阵型图渐显至 39% 不透明度，避免浅色插画遮住牌库文字。法力按属性纹章与数量显示，点整区查看实体灵石及合法起动。
- **右侧**　墓地与移出各自为一个可点计数，同排显示。额外卡组使用较大的卡背入口。三个魔法位保留实际位置，点任一在场卡直达详情。魔法列表按原格号排成三行，空位保留。同名魔法只列当前格可用的起动效果。点空位可查看整个区域。命运之海仅在这里列出数量。
- **手牌与右栏**　起手调度留出读牌空间。短横屏优先给七张起手牌留位置，更多手牌可翻页。点手牌或战位，右栏由战报切换到卡图、卡文与可用动作。点卡图放大，点「返回」退出详情。
- **响应条**　「无响应自动让过」与对局菜单的「无可用响应时自动让过」同步。仍有可用的牌或效果时，开关和「让过优先权」并排显示。短横屏按手牌区底边向上展开，缩放时保留可选卡牌和触控区域。
- **设置**　在「对局与操作」内分为对局规则、操作偏好、战场显示。45° 视角默认关闭，开启后以二维透视表现战位，设置会随玩家偏好保存。关闭战斗伤害预估仍会标出可以攻击的目标。减弱动效时直接切换视角。

[同类产品调研](ui_competitor_reference.md)只用于比较信息密度、查看卡文和点选牌堆的便利性。战场的站位、区域、配色与标识由本项目的实卡、规则和既有布局决定。

## 复测

运行[布局与触控回归](../../tests/test_duel_layout.gd)可导出同一局面。图形窗口覆盖 1920×1080、1366×768、1280×889、1024×768、844×390 和 640×360。无头运行只测布局和行为。需要实际写入设置时使用独立的临时用户目录，避免碰到个人存档。

```bash
mkdir -p .runtime/duel-preview
XDG_DATA_HOME="$(mktemp -d)" EW_DUEL_PREF_TEST=1 EW_DUEL_SHOTS="$PWD/.runtime/duel-preview" \
  bash 启动游戏.sh --resolution 1920x1080 -s tests/test_duel_layout.gd
bash 启动游戏.sh --resolution 1920x1080 -s tests/test_card_art_pipeline.gd
bash 启动游戏.sh --headless -s tests/test_combat_controls.gd
```

[同图色彩](../../tests/test_card_art_pipeline.gd)比较战位与详情采样，[阵型](../../tests/test_field_art.gd)检查半场切换。布局测试还会点选两半场的牌库，验证预览不占用阵型位，检查同名魔法隔格起动、取消和响应。[触控](../../tests/test_feedback_ui.gd)和[手动起动](../../tests/test_s12_manual_ui.gd)覆盖埋伏、灵石与响应。Web 另外检查触摸、缩放、视角保存和菜单显隐。浏览器触控模拟与实体设备应分开记录。
