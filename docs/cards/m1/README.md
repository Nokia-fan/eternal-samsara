# M1 PDF 卡文与离线图鉴

[离线查卡](M1.html) · [JSON](cards.json) · [CSV](M1.csv) · [规则核对表](../../rules/m1_reference.md)

用户指定 V4 CMYK PDF 为校对底本，原文件不改写。01～150 共 150 个位置，147 和 148 暂无 PDF，保留空位。148 份已逐张转录效果栏、特征、费用及适用攻防，按左上角标志暂分为战魂 90、载具 9、魔法 46、阵型 3。M1-10 左上双剑与效果栏载具字样并存。卡名、文本和图标为人工转录，非逐字认证。review 标注疑点。未收录风味文字和画师等非对战信息。

id 对应 PDF 文件名，printed_id 保留可见卡号，sha256 校验 PDF。M1-38 是巨颚，39 是独角。M1-146 卡底与 140 重号，不能按印刷号去重。note 为早期图鉴的闪版备注，不用于裁定。费用里的“无”代表通用门槛。不同起动行分别保留，未把变幻门槛计入普通费用。97 的特殊数值单列，阵型不推定费用。卡文颜色图标按属性转写，标点与空格作了整理。

从项目根目录重建，需安装 PyMuPDF。检查脚本另需 Python Playwright 和 /usr/bin/chromium。

```sh
base=/mnt/M/媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版
python docs/cards/m1/build.py "$base/M1" docs/cards/m1
python docs/cards/m1/build.py "$base/M8" docs/cards/m8
python docs/cards/check_catalogs.py
```

148 张有图卡已导入 [Godot 实卡练习局](../print_play.md)。

卡牌数据已含 148 个可见 PDF 编号。实装按 M1 卡号顺序推进：M1-01～09 的已知效果已接入或沿用现有实现，M1-11～15 的可确认效果已接入；M1-10 的组群/卡种依据不足，保留图鉴和构筑数据、对战中拦截部署。M1-11 特殊放置绕过费用与部署上限、M1-13 选择任一方墓地魔法的解释仍需官方规则核验。图鉴行数不代表整套效果已完成。总进度见 [M1–M14 系列实装表](../m_series_progress.md)，规则边界见 [M1 卡面规则核对](../../rules/m1_reference.md)。
