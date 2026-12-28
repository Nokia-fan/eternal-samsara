# 设置与规则帮助

## 战魂样式

「对局与操作」的「战场显示」提供[满格插画与横竖整卡](duel_visuals.md#战魂朝向与攻击反馈)。偏好随当前档案保存为 `duel_full_cards`，旧档缺省和恢复默认均为关闭。切换只更新公开战魂的画面，保留攻击选择和预估。

## 八种主题的选择页

[系统设置](../../scenes/SettingsDialog.gd) 从 [UITheme](../../core/UITheme.gd) 读取主题名、说明、示例牌和色板。八个入口按四列两行排列，每个入口整块可按。卡图取同号实卡缩略图，保留完整卡面比例。六枚位图徽章从[运行图目录](../../assets/illustrations/crests/)读取，罗尼亚与执刃分别使用独立的矢量徽章。卡名、画面及卡底小字以实印为准，主题旁的短句是项目对画面的解读。

| 主题 | 参考卡 | 主题徽章 |
|---|---|---|
| 映界星穹 | [M1-149](../../archive/M1-149.webp) | [samsara](../../assets/illustrations/crests/samsara.webp) |
| 鬼莲小队 | [M1-80](../../archive/M1-80.webp) | [rebel](../../assets/illustrations/crests/rebel.webp) |
| 希望圣域 | [M2-51](../../archive/M2-51.webp) | [sanctuary](../../assets/illustrations/crests/sanctuary.webp) |
| 星武装机 | [M8-03](../../archive/M8-03.webp) | [mecha](../../assets/illustrations/crests/mecha.webp) |
| 罗尼亚 | [M1-93](../../archive/M1-93.webp) | [ronia](../../assets/ui/hall/ronia.svg) |
| 执刃 | [CB-01](../../archive/CB-01.webp) | [blades](../../assets/ui/hall/blades.svg) |
| 元气幻兽 | [M10-47](../../archive/M10-47.webp) | [genki](../../assets/illustrations/crests/genki.webp) |
| 幻典战灵 | [M8-18](../../archive/M8-18.webp) | [phantom](../../assets/illustrations/crests/phantom.webp) |

[大厅主题选择页](../../scenes/HallThemePicker.gd)提供横向场景预览，点选后直接回到大厅。设置页保留完整参考卡与色板。确认和当前选项采用金属高光，次要操作只留细边。

每套色板依次展示背景、按钮、强调色和辅助色。当前主题同时显示描边与「当前使用」，键盘移过其他选项时仍可分辨。主题切换后沿用现有设置保存与通知流程，更新标题徽章、页签、选中状态和状态行。开启「减弱动效」会跳过入场和徽章缩放。

## 触控与键盘

[DialogFrame](../../scenes/DialogFrame.gd) 继承 [SafeFrame](../../scenes/SafeFrame.gd)。面板内的控件只占安全区的可用空间。桌面常用按钮高 72 个设计单位，移动端按屏幕密度和视口比例估算 48 dp，将高度限定在 112 至 144 个设计单位。极端像素密度下以设备实测为准。面板放不下的内容可以纵向滚动，滚动区跟随键盘焦点，Page Up 和 Page Down 每次移动约八成视口。

Esc、点击面板外或点击关闭按钮都会恢复上一个有效焦点。多个弹窗同时存在时，由相同视口内最上层可见的弹窗接收翻页和关闭操作。这样可以避免两个弹窗反复抢焦点。对局与操作页默认选中新规则，三个按钮分别选择新规则、旧规则和自由练习。摘要同步显示起手、先手首抽、手牌上限和充能来源，变更在下一局生效。音频页实时显示三条音量百分比，恢复默认值后同步刷新滑块、开关与下拉菜单。清理缓存会同时释放临时卡图和项目插画缓存，牌组与收藏继续保留。

[规则帮助](../../scenes/RulesHelpDialog.gd) 保留起手、回合、构筑及特殊规则四组原文。每组按原文小节生成左侧目录，右侧正文共用一个滚动区域，选中目录项后定位到相应段落，手动滚动及键盘翻页时同步标亮当前章节。此处只调整阅读和导航，规则依据及待核事项见[白皮书 1.22 核对](../rules/whitepaper_1.22_audit.md)。

## 验证

[弹窗回归测试](../../tests/test_settings_art.gd) 核对八枚徽章、八张缩略图、主题选中状态、控件尺寸、叠放焦点、键盘翻页、13 个小节跳转以及关闭后恢复焦点。另在独立用户目录运行 Godot 4.7，实际点击主题卡、偏好控件、恢复默认及清理缓存，复核桌面窗口和 1024 × 576 下 144 单位高触控布局。后者用隔离副本模拟移动端控件上限，尚未覆盖 Android 真机。

## 修订记录

2026-12-27　为让大厅和设置使用同一组独立主题，更新 [主题表和按钮](../../core/UITheme.gd)与设置页的四列布局。

2026-12-26　为统一触控和阅读体验，记录设置、规则说明与动效偏好。对应 `SettingsDialog.gd`、`RulesHelpDialog.gd`。
