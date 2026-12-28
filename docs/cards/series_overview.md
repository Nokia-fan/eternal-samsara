# 《永恒之轮》系列卡牌概览与编码规范 (Series Overview)

---

## 一、实卡系列与原型代号

查实物应按[旧官网与官坛商品资料](official_pack_sources.md)、[包装史料](pack_history.md)、[卡面校读](checks/README.md)和同号实卡分版定位。现有数字项目以实印号为首要线索，同号异卡还需看卡名、画面、语言和稀有度。

| 范围 | 用法 |
| --- | --- |
| SA、WD、AS、DF、FH、QX、KS、MR、GT | 早期扩充包。守护之力与烽火燎原分别见 DF 与 FH。 |
| ST、ST2、ST3 | 黄金包。原记录中的 ST1 异号按[收藏册映射](../design/album_browser.md)另查。 |
| M1–M14、S1–S13、G1–G2、P1–P3 | 分系列查阅。新生女神篇相关三副卡组为 S4、S5、S6。S7 另有[六种主题](../design/s7_portfolio.md)。 |
| 纪念商品与项目主题 | 一周年、二周年及赠品以当年公告为据。跨系列选览、G1 与 G2 的新绘画题及封面设计属于项目创作。[新绘包装目录](../design/pack_art.md) |

## 二、旧版原型编码示例

以下保留早期工程示例，便于追溯旧脚本和[原型卡池](card_pool_g1.md)。其中「G1 核心 80」、ST01／ST02 圣域与坏灭预组、BP-01／BP-02 以及各类前缀均是旧企划代号。实卡 G1 的编号、题名和发行资料需另外核对。两类编号不能相互推算。旧演示卡核查见[内置卡文核查](builtin_audit.md)。

### 1. 编号格式：`EL-{系列}-{种类缩写}-{序号}`
* **前缀**：`EL`（Eternal Samsara / 永恒之轮）
* **系列标识**：
  * `G1`：核心首发系列（80卡）
  * `ST01` / `ST02`：专属预组补充
  * `BP01` / `BP02`：扩展包系列
* **卡牌种类缩写**：
  * `BS`：战魂（Battle Spirit，剑盾徽记）
  * `VH`：载具（Vehicle，舵轮徽记）
  * `SP`：非持续魔法（Instant/Normal Spell，五角星徽记）
  * `CSP`：持续魔法（Continuous Spell，五角星光环徽记）
  * `FM`：阵型（Formation，绳徽徽记）
  * `MS`：法力石（Mana Stone）
* **编号示例**：
  * `EL-G1-BS-001`：鬼莲见习战士 萨卡
  * `EL-G1-VH-010`：圣骸·亚火
  * `EL-G1-SP-025`：逆转之拳
  * `EL-G1-MS-001`：赤炎法力石

---

## 三、旧版罕贵度与特效设想（Rarity Tiers）

| 罕贵度代号 | 级别名称 | 实体卡表现形式 | 数字化特效（Godot Shader） |
| :--- | :--- | :--- | :--- |
| **C** | Common (平卡) | 标准卡纸印刷 | 基础无光泽 |
| **U** | Uncommon (银字) | 卡名烫银 | 标题边缘银色微光 |
| **R** | Rare (金字/面闪) | 卡面局部覆闪膜 | 倾斜时全息流光 |
| **SR** | Super Rare (超绝闪) | 全卡面碎钻闪膜 | 粒子浮动闪烁、动态光晕 |
| **UR** | Ultra Rare (终极秘稀) | 凹凸立体浮雕烫金闪 | 动态全息呼吸 Shader、出场全屏特写 |

---

## 四、旧版数据示例（Data Contract）

用于指导后续生成 Godot 4.7 的 `.tres` 资源文件或数据库 JSON 定义：

```yaml
card_id: "EL-G1-BS-001"
card_name: "鬼莲见习战士 萨卡"
card_type: "BATTLE_SPIRIT" # BATTLE_SPIRIT | VEHICLE | SPELL | CONTINUOUS_SPELL | FORMATION | MANA_STONE
primary_element: "FIRE"   # FIRE | WATER | WIND | EARTH | LIGHT | DARK | NEUTRAL
rarity: "SR"              # C | U | R | SR | UR
total_cost: 2             # 场上所需法力石总量门槛
element_cost:             # 特定属性法力石门槛要求
  FIRE: 1                 # 1红 + 1任意
attack_power: 3           # 攻击力 (AP)
defense_power: 2          # 防御力 (DP)
subtypes: ["人类", "反抗军", "鬼莲小队"]
effect_timing: "ON_ATTACK" # ON_ENTER | ON_ATTACK | ON_DESTROYED | ON_GUARD | PASSIVE | ACTIVATED
effect_text: "【攻击时】若对手防守区没有战魂，本次攻击伤害+1点。"
flavor_text: "“怀着拯救世界的愿望，帅到掉渣的救世勇者在此登场！”"
art_path: "res://assets/cards/EL-G1-BS-001.png" # 卡图资源占位符，由用户后续提供
```

- [M1 实卡图鉴](m1/README.md) 已收录 148 张图，147、148 仅有空文本。

- [M1 PDF 卡文与校对](m1/README.md) · [M8 星武装机](m8/README.md)

- [S12 黑色「迪亚比露」预组与卡面核对](s12/README.md) · [S12-C01 PDF](/mnt/M/媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版/S12/S12-C01.pdf)

## 修订记录

2026-12-26　拆分早期演示号与可考实卡编号，避免包装采用错误系列名。对应 `PackCatalog.gd` 和 `PrintIndex.gd`。
