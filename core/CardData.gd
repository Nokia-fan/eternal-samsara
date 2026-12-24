class_name CardData
extends Resource

const Enums = preload("res://core/Enums.gd")

@export var id: String = ""
@export var card_name: String = ""
@export var card_type: Enums.CardType = Enums.CardType.BATTLE_SPIRIT
@export var primary_element: Enums.Element = Enums.Element.FIRE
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
@export var is_extra_deck: bool = false       ## 属于额外卡组 (如阵型卡、特定战魂)
@export var is_unique_on_field: bool = false  ## 【场上唯一】：己方战场同时只允许存在 1 张同名卡
@export var is_deck_unique: bool = false      ## 【卡组唯一】：构筑中限 1 张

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
@export var army_limit: int = 0                ## 【军团 X】：同名战魂在主卡组中的张数上限
@export var damage_unpreventable: bool = false ## 此卡造成的伤害不能被防止
@export var regeneration_value: int = 0       ## 【再生 X】：战斗生还后恢复 X 点 DP
@export var transfiguration_name: String = "" ## 【变幻『A』】：可从手牌直接替换场上目标 A
@export var boarding_capacity: int = 0        ## 【搭乘】：载具可搭乘战魂数量

## 卡牌结构化原子效果列表 (数据驱动，便于直接配置与扩充)
## 格式: [{ "trigger": "ON_ENTER_BOARD", "op": "DRAW_CARD", "target": "OWNER_PLAYER", "value": 1 }]
@export var effects: Array[Dictionary] = []

## 卡图路径（占位符，由后续资源接入）
@export var art_path: String = ""

## 特殊脚本钩子 (针对非标异能，Callable 签名: func(game_state: GameState, context: Dictionary) -> void)
var custom_effect_hook: Callable = Callable()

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

static func is_print_id(code: String) -> bool:
	return code.begins_with("M") or code.begins_with("G2-") or code.begins_with("S12-")
