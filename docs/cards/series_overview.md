# 《永恒之轮》系列卡牌概览与编码规范 (Series Overview)

---

## 一、 系列与卡包历史架构

《永恒之轮》（Eternal Samsara）历史上推出了多套经典补充包与预组体系，并在 G1 世代建立了完善的 80 卡核心基盘：

| 系列代码 | 系列/包名称 | 发行定位 | 核心流派与代表阵营 |
| :--- | :--- | :--- | :--- |
| **ST-01** | **圣域起始预组（Sanctuary Starter）** | 官方新手起始卡组（50张） | 希望圣域（天使加护、防守区护卫、神圣治愈、光/白与地/黄） |
| **ST-02** | **坏灭起始预组（Havoc Starter）** | 官方新手起始卡组（50张） | 坏灭帝国（怒帝强袭、直伤灼烧、以战养战、火/红与暗/紫） |
| **G1** | **G1 核心绝闪包（Base Set Core 80）** | 首期核心大卡池（全80张） | 包含反抗军鬼莲小队、圣骸兵装、神眷骑士、坏灭狂斗士及中立奇兽 |
| **BP-01** | **第一弹补充包：《守护之力》 (Shield of Protection)** | 首度扩展补充包 | 强化防守区护卫反击机制、引入北欧女武神体系前序战魂 |
| **BP-02** | **第二弹补充包：《烽火燎原》 (Prairie Fire)** | 进攻型扩展补充包 | 强化火系猛攻与穿透打击、补全女武神战团与高费战魂 |

---

## 二、 卡牌编号与分类编码体系

为了保障数字化工程（Godot Resource 命名及数据库 ID）的统一与严谨性，统一采用如下规范：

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

## 三、 卡牌罕贵度划分（Rarity Tiers）

| 罕贵度代号 | 级别名称 | 实体卡表现形式 | 数字化特效（Godot Shader） |
| :--- | :--- | :--- | :--- |
| **C** | Common (平卡) | 标准卡纸印刷 | 基础无光泽 |
| **U** | Uncommon (银字) | 卡名烫银 | 标题边缘银色微光 |
| **R** | Rare (金字/面闪) | 卡面局部覆闪膜 | 倾斜时全息流光 |
| **SR** | Super Rare (超绝闪) | 全卡面碎钻闪膜 | 粒子浮动闪烁、动态光晕 |
| **UR** | Ultra Rare (终极秘稀) | 凹凸立体浮雕烫金闪 | 动态全息呼吸 Shader、出场全屏特写 |

---

## 四、 卡牌数据结构定义契约（Data Contract）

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
