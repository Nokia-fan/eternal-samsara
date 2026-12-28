class_name CardData
extends Resource

const Enums = preload("res://core/Enums.gd")
const XUANWU_QIAN := "GG2015-01"
const XUANWU_KUN := "GG2015-02"

@export var id: String = ""
@export var card_name: String = ""
@export var card_type: Enums.CardType = Enums.CardType.BATTLE_SPIRIT
@export var primary_element: Enums.Element = Enums.Element.FIRE
## 白皮书 203.3–4 与 206.6.e。底边第二种属性和左下法力石徽章分别记录。
## 没有单独标示徽章的牌沿用主属性。不能把两种卡牌属性同时当作两点法力。
@export var secondary_element: int = -1
@export var stone_emblem: int = -1
@export var rarity: String = "C"

## 法力门槛：场上所需法力石总数量
@export var total_cost: int = 0

## 特定属性需求：如 { Enums.Element.FIRE: 2 } 代表需要至少 2 张火法力石
@export var element_cost: Dictionary = {}

## 战力数值
@export var attack_power: int = 0
@export var defense_power: int = 0

## 字段/阵营标签 (如 ["人类", "反抗军", "鬼莲小队"])
@export var subtypes: Array[String] = []

## 效果描述与背景风味文本
@export_multiline var effect_text: String = ""
@export_multiline var flavor_text: String = ""

## 官方卡牌构筑与出场规则标志
@export var is_extra_deck: bool = false       ## 属于额外卡组 (如阵型卡、额外构筑卡)
@export var is_unique_on_field: bool = false  ## 【场上唯一】：己方战场同时只允许存在 1 张同名卡
@export var is_deck_unique: bool = false      ## 【卡组唯一】：构筑中限 1 张
@export var is_round_unique: bool = false     ## 【回合唯一】：本回合限使用 1 张同名卡
@export var is_sanctuary: bool = false        ## 【圣域】：己方场上同时只允许 1 张圣域，圣域魔法免疫对方效果对象
@export var is_enchant: bool = false          ## 【结界】：附着于战魂/载具的持续魔法，不能作为一次性魔法直接送墓
@export var has_ambush: bool = false          ## 【埋伏】：可盖放使用，免属性门槛与场上唯一限制
@export var deck_copy_limit: int = 0         ## 卡文明示的构筑张数，独立于军团
@export var unlimited_copies: bool = false    ## 规则允许在卡组中放入超过 3 张
@export var deck_restriction_min_count: int = 0 ## 「A」限定(X)：X>0 表示主卡组最少 X 张；0 表示全部战魂均须符合
@export var deck_restriction_negated: bool = false ## 非「A」限定
@export var deck_restriction_or_traits: Array[String] = [] ## 「A」或「B」限定

## 官方真实战斗关键字与状态词条
@export var is_instant := false
@export var has_flash: bool = false           ## 【闪现】：无视一回合一战魂限制
@export var has_advance: bool = false         ## 【进击】：置于防守区时亦可主动发起攻击
@export var has_flying: bool = false          ## 【飞翔】：穿透敌方防守区直接攻击本体
@export var has_piercing: bool = false        ## 【穿透/贯通】：击破防守区单位时，溢出伤害直击敌方玩家本体
@export var has_sniper: bool = false          ## 【长距狙击】：可越过防守区护卫直接选定敌方攻击区单位为攻击目标
@export var max_attacks_per_turn: int = 1     ## 每回合最大攻击次数 (如怒帝李玄飞为 2 次)
@export var has_defense: bool = false         ## 【防守】：拦截转移敌方攻击目标
@export var is_devout: bool = false           ## 【虔诚】：AP/DP 免疫一切敌我效果变动
@export var shield_value: int = 0             ## 【护盾 X】：每次受创固定减免 X 点伤害
@export var magic_resist: int = 0             ## 【魔法抗性 X】：免疫对方合计法力费用 X 以下的魔法效果
@export var immune_to_opponent_effects: bool = false  ## 无条件的「自动 此卡免疫对方卡牌效果」
@export var immune_to_magic_move: bool = false ## 不能被魔法的效果移动
@export var army_limit: int = 0                ## 【军团 X】：同名战魂在主卡组中的张数上限
@export var damage_unpreventable: bool = false ## 此卡造成的伤害不能被防止
@export var regeneration_value: int = 0       ## 【再生 X】：战斗生还后恢复 X 点 DP
@export var transfiguration_name: String = "" ## 【变幻『A』】：可从手牌直接替换场上目标 A
@export var boarding_capacity: int = 0        ## 【载具(X) / 搭载】：载具可搭载战魂数量
@export var boarding_trait: String = ""       ## 【『A』载具(X)】：限定特征 A
@export var has_soul_arm: bool = false        ## 【灵魂武装】：可结界变武装或解放
@export var arm_ap_bonus: int = 0             ## 武装态提供的攻击修正
@export var arm_dp_bonus: int = 0             ## 武装态提供的防御修正
@export var dedicated_target_name: String = "" ## 『A』专用特征对应的名称关键字

## 卡牌结构化原子效果列表 (数据驱动，便于直接配置与扩充)
## 格式: [{ "trigger": "ON_ENTER_BOARD", "op": "DRAW_CARD", "target": "OWNER_PLAYER", "value": 1 }]
@export var effects: Array[Dictionary] = []

## 卡图路径（占位符，由后续资源接入）
@export var art_path: String = ""

## 特殊脚本钩子 (针对非标异能，Callable 签名: func(game_state: GameState, context: Dictionary) -> void)
var custom_effect_hook: Callable = Callable()

## 919.2。搭载和变幻后的乘员复查使用同一特征条件。
func accepts_rider(rider: CardData) -> bool:
	if not rider or rider.card_type != Enums.CardType.BATTLE_SPIRIT: return false
	var required := boarding_trait
	if id == "MR-18": required = "神"
	if id == "FH-22": required = "海盗"
	return required.is_empty() or required in rider.subtypes

func is_xuanwu_arm() -> bool:
	return id == XUANWU_QIAN or id == XUANWU_KUN

func arm_bonus_label() -> String:
	if is_xuanwu_arm(): return "两水两无时 +6/+6"
	return "+%d/+%d" % [arm_ap_bonus,arm_dp_bonus]

static func parse_count(s: String) -> int:
	var t := s.strip_edges()
	if t.is_valid_int():
		return t.to_int()
	var digits := {"零": 0, "一": 1, "二": 2, "两": 2, "三": 3, "四": 4, "五": 5, "六": 6, "七": 7, "八": 8, "九": 9}
	if t == "十":
		return 10
	if t.contains("十"):
		var parts := t.split("十")
		var tens := 1 if parts[0].is_empty() else int(digits.get(parts[0], 0))
		var ones := 0 if parts.size() < 2 or parts[1].is_empty() else int(digits.get(parts[1], 0))
		return tens * 10 + ones
	return int(digits.get(t, 0))

## 规范：必须提供无参构造器，防止 Inspector 序列化崩溃
func _init(
	p_id: String = "",
	p_name: String = "",
	p_type: Enums.CardType = Enums.CardType.BATTLE_SPIRIT,
	p_elem: Enums.Element = Enums.Element.FIRE,
	p_total_cost: int = 0,
	p_ap: int = 0,
	p_dp: int = 0
) -> void:
	id = p_id
	card_name = p_name
	card_type = p_type
	primary_element = p_elem
	total_cost = p_total_cost
	attack_power = p_ap
	defense_power = p_dp

@export var first_strike: bool = false
@export var unique_group: String = ""
@export var variable_cost: bool = false
@export var deck_trait_restriction: String = "" ## 「A」限定：主卡组的战魂需具有 A 特征
@export var series_code: String = "" ## 系列代码（如 M1、M2、G2、SA、S12）
@export var data_status: String = "verified" ## verified / reviewed / ocr / missing
@export var art_source: String = "" ## "" = 内嵌资源，archive = 从 archive/<id>.webp 按需加载
@export var has_archive_art: bool = false
@export var reprint_of: String = "" ## 若为同名复刻卡，记录对应的核心卡号（如 M1-05）

func has_element(color: int) -> bool:
	return color == primary_element or (secondary_element >= 0 and color == secondary_element)

@export var has_stone_emblem := true

## -1 在实体法力石位置占位，不产生法力，也不是无属性法力。
func produced_mana() -> int:
	return int(stone_element()) if has_stone_emblem else -1

func stone_element() -> Enums.Element:
	return (stone_emblem as Enums.Element) if stone_emblem >= 0 else primary_element

static func is_print_id(code: String) -> bool:
	return (
		not code.is_empty()
		and not code.begins_with("EL-G1-")
	)

static func is_catalog_card(card: CardData) -> bool:
	return card != null and card.art_source == "archive" and not is_print_id(card.id)
