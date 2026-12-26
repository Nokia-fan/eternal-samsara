class_name UnitInstance
extends RefCounted

const Enums = preload("res://core/Enums.gd")
const CardData = preload("res://core/CardData.gd")

var card_data: CardData
var owner_id: int = 0
var slot_index: int = -1
var current_zone: Enums.ZoneType = Enums.ZoneType.ATTACK_ZONE

var current_ap: int = 0
var current_dp: int = 0
var max_dp: int = 0

## 攻击频次控制：支持单回合单次或多次攻击 (如怒帝·李玄飞)
var attacks_performed_this_turn: int = 0
var has_attacked_this_turn: bool = false
var has_defended_this_turn: bool = false
var temporary_max_attacks_per_turn: int = 0

## 白皮书 925。盖放仍占战区，记录的是本次进场回合，重新盖放不刷新。
var face_down := false
var entered_turn := 0
var last_flip_turn := -1
var last_cover_turn := -1

## 状态标签
var is_frozen: bool = false
var has_stealth: bool = false
var temporary_element: int = -1
var temporary_defense := false
var temporary_attack_from_defense := false
var temporary_stone_immunity := false
var temporary_opponent_immunity := false
var temporary_own_immunity := false
var temporary_immunity_cost := -1
var temporary_unpreventable := false
var temporary_heal_on_hit := false
var temporary_flying := false
## 本回合失去卡牌效果及临时战斗修正（M1-18、M1-20）。
var effects_suppressed_this_turn := false
## 本回合不能被对手卡牌效果改变战区（M1-18 被展示时授予）。
var cannot_be_moved_by_card_effect_this_turn := false

func _init(p_card: CardData = null, p_owner: int = 0, p_slot: int = -1, p_zone: Enums.ZoneType = Enums.ZoneType.ATTACK_ZONE) -> void:
	if p_card != null:
		card_data = p_card
		owner_id = p_owner
		slot_index = p_slot
		current_zone = p_zone
		current_ap = p_card.attack_power
		current_dp = p_card.defense_power
		max_dp = p_card.defense_power

## 检查是否还能发动攻击
func can_attack() -> bool:
	if face_down or is_frozen or is_destroyed():
		return false
	return attacks_performed_this_turn < get_max_attacks_per_turn()

func get_max_attacks_per_turn() -> int:
	if effects_suppressed_this_turn: return 1
	if temporary_max_attacks_per_turn > 0: return temporary_max_attacks_per_turn
	if card_data != null and card_data.max_attacks_per_turn > 0: return card_data.max_attacks_per_turn
	return 1

func can_defend() -> bool:
	return not face_down and not has_defended_this_turn and not effects_suppressed_this_turn and card_data != null and (temporary_defense or card_data.has_defense or "S12-C03" in s12_copied_effects)

func can_receive_stat_modifiers() -> bool:
	return not face_down and (card_data == null or not card_data.is_devout or effects_suppressed_this_turn)

## 831.1 选择及结算对象时检查。法力石本身没有合计法力费用。
func allows_effect(player: int, source: CardData = null, from_stone: bool = false) -> bool:
	if face_down: return false
	if temporary_opponent_immunity and player != owner_id: return false
	if temporary_own_immunity and player == owner_id: return false
	if from_stone: return not temporary_stone_immunity
	return not source or source.variable_cost or source.total_cost > temporary_immunity_cost

func clear_stone_effects() -> void:
	temporary_stone_immunity = false
	temporary_opponent_immunity = false
	temporary_own_immunity = false
	temporary_immunity_cost = -1
	temporary_unpreventable = false
	temporary_heal_on_hit = false
	temporary_flying = false

## 记录一次攻击动作
func record_attack() -> void:
	attacks_performed_this_turn += 1
	has_attacked_this_turn = attacks_performed_this_turn >= get_max_attacks_per_turn()

## 承受伤害：返回是否被击破
func take_damage(amount: int) -> bool:
	if face_down: return false
	current_dp -= amount
	return is_destroyed()

## 判定是否击破
func is_destroyed() -> bool:
	return current_dp <= 0

## 回合重置
func reset_turn_flags() -> void:
	attacks_performed_this_turn = 0
	has_attacked_this_turn = false
	has_defended_this_turn = false
	temporary_max_attacks_per_turn = 0
	temporary_element = -1

var temporary_first_strike := false
var temporary_ap_bonus := 0
var temporary_dp_bonus := 0
var temporary_piercing := false
## S12-C01 已获得的可起动效果编号，按实例保存。
var s12_copied_effects: Array[String] = []
## 白皮书 919 / 842：载具已搭载的战魂卡牌
var mounted_spirits: Array[CardData] = []
## 冲击准备给乘员加值，解放该乘员时修正跟随到战区。
var rider_bonuses: Dictionary[int, int] = {}
## 白皮书 830：此战魂当前结界的灵魂武装（每张战魂最多 2 张，每项 {"card": CardData, "ap": int, "dp": int}）
var attached_arms: Array[Dictionary] = []

func strikes_first() -> bool:
	return not face_down and not effects_suppressed_this_turn and (temporary_first_strike or card_data.first_strike)

func suppress_effects_this_turn() -> void:
	if face_down or effects_suppressed_this_turn:
		return
	effects_suppressed_this_turn = true
	clear_stone_effects()
	has_attacked_this_turn = attacks_performed_this_turn >= 1
	current_ap -= temporary_ap_bonus
	temporary_ap_bonus = 0
	current_dp -= temporary_dp_bonus
	max_dp -= temporary_dp_bonus
	temporary_dp_bonus = 0
	temporary_first_strike = false
	temporary_piercing = false
	temporary_max_attacks_per_turn = 0
	temporary_defense = false
	temporary_attack_from_defense = false

func immune_to_opponent_battle_spirit_effects() -> bool:
	if face_down or temporary_opponent_immunity: return true
	return not effects_suppressed_this_turn and card_data != null and (card_data.id in ["M1-20","M1-149","S12-C03"] or "S12-C03" in s12_copied_effects)

func immune_to_opponent_magic_effects() -> bool:
	if face_down or temporary_opponent_immunity: return true
	return not effects_suppressed_this_turn and card_data != null and (card_data.id == "S12-C09" or "S12-C09" in s12_copied_effects)
