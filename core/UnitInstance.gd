class_name UnitInstance
extends RefCounted

const Enums = preload("res://core/Enums.gd")
const CardData = preload("res://core/CardData.gd")
const FantasyReader = preload("res://core/FantasyReader.gd")

## 804.5。只有规则替换才继承未结算的对象，普通离场后再占同格不继承。
var replaced_by: UnitInstance

func current_target() -> UnitInstance:
	var u := self
	while u.replaced_by: u = u.replaced_by
	return u

var card_data: CardData
var owner_id: int = 0
var slot_index: int = -1
var current_zone: Enums.ZoneType = Enums.ZoneType.ATTACK_ZONE

## M12-35 攻击力发生改变即失去本次许可，之后恢复到 5 也不会恢复许可。
var odin_double_attack := false
## 玄武的自动修正按当前法力计算。底值只记录伤害和其他修正，失去或恢复门槛时不重置伤害。
var current_ap: int = 0:
	get: return current_ap + _xuanwu_bonus()
	set(value):
		var base := value - _xuanwu_bonus()
		if odin_double_attack and base != current_ap:
			odin_double_attack = false
			has_attacked_this_turn = attacks_performed_this_turn >= get_max_attacks_per_turn()
		current_ap = base
var current_dp: int = 0:
	get: return current_dp + _xuanwu_bonus()
	set(value): current_dp = value - _xuanwu_bonus()
var max_dp: int = 0:
	get: return max_dp + _xuanwu_bonus()
	set(value): max_dp = value - _xuanwu_bonus()

## 攻击频次控制：支持单回合单次或多次攻击 (如怒帝·李玄飞)
var attacks_performed_this_turn: int = 0
var has_attacked_this_turn: bool = false
var has_defended_this_turn: bool = false
var temporary_max_attacks_per_turn: int = 0

## 白皮书 925。盖放仍占战区，记录的是本次进场回合，重新盖放不刷新。
var face_down := false
var entered_turn := 0
## 603.2 仅主动移动成功时记录，效果换区、重盖和翻开不刷新。
var last_move_turn := -1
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
var temporary_enemy_spirit_immunity := false
var temporary_own_immunity := false
var temporary_immunity_cost := -1
var temporary_magic_resist := 0
var temporary_unpreventable := false
var temporary_heal_on_hit := false
var temporary_flying := false
## 本回合失去卡牌效果及临时战斗修正（M1-18、M1-20）。
var effects_suppressed_this_turn := false:
	get: return effects_suppressed_this_turn or (pi_seals > 0 and card_data and card_data.id not in ["M8-20","M8-40","M11-14","M12-29"])
## 多重 π 结界。独立于回合失效，直到最后一张离开才恢复。
var pi_seals := 0
var _sealed_stats := Vector2i.ZERO
var _sealed_turn_stats := Vector2i.ZERO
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
	var limit := temporary_max_attacks_per_turn
	if limit <= 0 and card_data: limit = card_data.max_attacks_per_turn
	return maxi(limit,2 if odin_double_attack and current_ap == 5 else 1)

func can_defend() -> bool:
	return not face_down and not has_defended_this_turn and not effects_suppressed_this_turn and card_data != null and (temporary_defense or card_data.has_defense or "S12-C03" in s12_copied_effects)

## F·R 的伤害代受是独立的自动式效果，不能从一般的卡牌免疫推断。
func is_fantasy_reader() -> bool:
	return not face_down and not effects_suppressed_this_turn and FantasyReader.handles(card_data)

func immune_to_card_effects() -> bool:
	return is_fantasy_reader() or (temporary_own_immunity and temporary_opponent_immunity)

func receives_pi_seal() -> bool:
	if not card_data or card_data.variable_cost: return false
	var neutral := card_data.total_cost
	for amount: int in card_data.element_cost.values(): neutral -= amount
	return neutral in [3,1,4]

func add_pi_seal() -> void:
	if not receives_pi_seal(): return
	pi_seals += 1
	if pi_seals > 1: return
	_sealed_turn_stats = Vector2i(temporary_ap_bonus,temporary_dp_bonus)
	_sealed_stats = Vector2i(current_ap-card_data.attack_power,max_dp-card_data.defense_power)-_sealed_turn_stats
	current_ap = card_data.attack_power
	current_dp -= max_dp-card_data.defense_power
	max_dp = card_data.defense_power
	temporary_ap_bonus = 0
	temporary_dp_bonus = 0

func remove_pi_seal() -> void:
	if pi_seals <= 0: return
	pi_seals -= 1
	if pi_seals > 0: return
	current_ap += _sealed_stats.x+_sealed_turn_stats.x
	current_dp += _sealed_stats.y+_sealed_turn_stats.y
	max_dp += _sealed_stats.y+_sealed_turn_stats.y
	temporary_ap_bonus += _sealed_turn_stats.x
	temporary_dp_bonus += _sealed_turn_stats.y
	_sealed_stats = Vector2i.ZERO
	_sealed_turn_stats = Vector2i.ZERO

func clear_sealed_turn_stats() -> void:
	_sealed_turn_stats = Vector2i.ZERO

func can_receive_stat_modifiers() -> bool:
	return pi_seals == 0 and not face_down and not immune_to_card_effects() and (card_data == null or not card_data.is_devout or effects_suppressed_this_turn)

func immune_to_opponent_effects() -> bool:
	return temporary_opponent_immunity or (not effects_suppressed_this_turn and card_data != null and card_data.immune_to_opponent_effects)

## 831.1 选择及结算对象时检查。法力石本身没有合计法力费用。
func allows_effect(player: int, source: CardData = null, from_stone: bool = false) -> bool:
	if face_down or immune_to_card_effects(): return false
	if immune_to_opponent_effects() and player != owner_id: return false
	if temporary_own_immunity and player == owner_id: return false
	if card_data and card_data.id == "SP-31" and not effects_suppressed_this_turn and source and not source.variable_cost and source.total_cost <= 4: return false
	if source and source.primary_element == Enums.Element.EARTH and card_data and card_data.id == "M9-10" and not effects_suppressed_this_turn: return false
	if player != owner_id and source and card_data and not effects_suppressed_this_turn:
		if card_data.id == "M9-33" and source.primary_element in [Enums.Element.WIND,Enums.Element.WATER]: return false
		if card_data.id == "M9-55" and not from_stone and not source.variable_cost:
			var neutral := source.total_cost
			for value: int in source.element_cost.values(): neutral -= value
			if neutral in [3,1,4]: return false
	if from_stone: return not temporary_stone_immunity
	if player != owner_id and source:
		if source.card_type == Enums.CardType.BATTLE_SPIRIT and (temporary_enemy_spirit_immunity or _active_xuanwu(CardData.XUANWU_QIAN)): return false
		if source.card_type in [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL] and _active_xuanwu(CardData.XUANWU_KUN): return false
	return not source or source.variable_cost or source.total_cost > temporary_immunity_cost

func blocks_effect_move() -> bool:
	return pi_seals > 0 or cannot_be_moved_by_card_effect_this_turn or immune_to_card_effects() or (card_data != null and not effects_suppressed_this_turn and card_data.id in ["M10-02","M11-14","M13-06"])

func allows_enchant(player: int, source: CardData) -> bool:
	return allows_effect(player,source) and (card_data.id != "M10-02" or effects_suppressed_this_turn)

func clear_stone_effects() -> void:
	odin_double_attack = false
	temporary_stone_immunity = false
	temporary_opponent_immunity = false
	temporary_enemy_spirit_immunity = false
	temporary_own_immunity = false
	temporary_immunity_cost = -1
	temporary_magic_resist = 0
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
	odin_double_attack = false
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
## 白皮书 830：此战魂当前结界的灵魂武装（每张战魂最多 2 张，每项含 card、ap、dp 和独立的 identity，玄武另保留 mana_zones 引用）
var attached_arms: Array[Dictionary] = []
## 405.2 跨玩家结界按施加者记录，随基础卡移动，不占魔法位或灵魂武装数量。
var attached_enchantments: Array[Dictionary] = []

## 只由武装提供。保留法力区数组引用，不持有对局对象，也不把免疫写进回合临时效果。
func _active_xuanwu(id: String = "") -> int:
	var count := 0
	for arm: Dictionary in attached_arms:
		if not arm.has("mana_zones") or (not id.is_empty() and arm.card.id != id): continue
		var mana: Array = arm.mana_zones[owner_id]
		if mana.size() >= 4 and mana.count(Enums.Element.WATER) >= 2:
			count += 1
	return count

func _xuanwu_bonus() -> int:
	if attached_arms.is_empty() or not can_receive_stat_modifiers(): return 0
	return 6 * _active_xuanwu()

func strikes_first() -> bool:
	return not face_down and not effects_suppressed_this_turn and (temporary_first_strike or card_data.first_strike)

func suppress_effects_this_turn() -> void:
	if face_down or effects_suppressed_this_turn or immune_to_card_effects():
		return
	if card_data and card_data.id in ["M8-20","M8-40","M11-14","M12-29"]:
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
	if face_down or immune_to_opponent_effects() or temporary_enemy_spirit_immunity or is_fantasy_reader(): return true
	if _active_xuanwu(CardData.XUANWU_QIAN): return true
	return not effects_suppressed_this_turn and card_data != null and (card_data.id in ["M1-20","M1-149","S12-C03"] or "S12-C03" in s12_copied_effects)

func immune_to_opponent_magic_effects() -> bool:
	if face_down or immune_to_opponent_effects() or is_fantasy_reader(): return true
	if _active_xuanwu(CardData.XUANWU_KUN): return true
	return not effects_suppressed_this_turn and card_data != null and (card_data.id == "S12-C09" or "S12-C09" in s12_copied_effects)
