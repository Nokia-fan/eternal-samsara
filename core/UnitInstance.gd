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
## owner_id 表示当前控制者。控制权转移后，场外去向仍属于原拥有者。
var original_owner_id := -1
var slot_index: int = -1
var current_zone: Enums.ZoneType = Enums.ZoneType.ATTACK_ZONE

## M12-35 攻击力发生改变即失去本次许可，之后恢复到 5 也不会恢复许可。
var odin_double_attack := false
## 玄武的自动修正按当前法力计算。底值只记录伤害和其他修正，失去或恢复门槛时不重置伤害。
var current_ap: int = 0:
	get: return current_ap + _continuous_bonus()
	set(value):
		var base := value - _continuous_bonus()
		if odin_double_attack and base != current_ap:
			odin_double_attack = false
			has_attacked_this_turn = attacks_performed_this_turn >= get_max_attacks_per_turn()
		current_ap = base
var current_dp: int = 0:
	get: return current_dp + _continuous_bonus()
	set(value): current_dp = value - _continuous_bonus()
var max_dp: int = 0:
	get: return max_dp + _continuous_bonus()
	set(value): max_dp = value - _continuous_bonus()

## 攻击频次控制：支持单回合单次或多次攻击 (如怒帝·李玄飞)
var attacks_performed_this_turn: int = 0
var has_attacked_this_turn: bool = false
var has_defended_this_turn: bool = false
var temporary_max_attacks_per_turn: int = 0

## 白皮书 925。盖放仍占战区，记录的是本次进场回合，重新盖放不刷新。
var face_down := false
var blood_counters := 0
var horn_counters := 0
var _reading_horns := false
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
var temporary_enemy_magic_immunity := false
var temporary_own_immunity := false
var temporary_immunity_cost := -1
var temporary_magic_resist := 0
var temporary_unpreventable := false
var temporary_heal_on_hit := false
var temporary_flying := false
## 本回合失去卡牌效果及临时战斗修正（M1-18、M1-20）。
var duel: WeakRef
var _suppressed := false
var effects_suppressed_this_turn: bool:
	get:
		if _plant_protected(): return false
		return _local_suppression() or _sea_suppressed()
	set(value): _suppressed = value

func _local_suppression() -> bool:
	return _suppressed or (pi_seals > 0 and card_data and not _keeps_effects())

## 只读本身的卡文与法力门槛，供失效和持续封锁共同使用。
func _keeps_effects() -> bool:
	if not card_data: return false
	if card_data.id == "M13-29":
		var s := duel.get_ref() as GameState if duel else null
		return s != null and s.mana_count(owner_id,Enums.Element.WIND) >= 2
	return card_data.id in ["M8-20","M8-40","M11-14"] or "此卡不会失去效果" in card_data.effect_text

func _plant_protected() -> bool:
	if not duel or not card_data or "植物" not in card_data.subtypes or face_down: return false
	var s := duel.get_ref() as GameState
	if not s or not s.print_mode or s.mana_zone[owner_id].count(Enums.Element.LIGHT) < 2: return false
	for ally: UnitInstance in s.boards[owner_id].face_up_units():
		if ally.card_data.id == "SP-143": return true
	return false

## 按当前区域与法力石动态计算。只读取来源自己的失效标志，避免双方海渊递归查询。
func _sea_suppressed() -> bool:
	if not duel or face_down or not card_data or card_data.card_type != Enums.CardType.BATTLE_SPIRIT: return false
	if temporary_enemy_spirit_immunity or temporary_opponent_immunity or card_data.immune_to_opponent_effects or _keeps_effects(): return false
	# 海渊自身是对方战魂。此处不可回调依赖 effects_suppressed_this_turn 的免疫接口。
	if _printed_spirit_immunity() or _active_xuanwu(CardData.XUANWU_QIAN): return false
	var s := duel.get_ref() as GameState
	var q := 1-owner_id
	if not s or not s.print_mode or s.mana_zone[q].count(Enums.Element.WATER) < 2 or not s.boards[owner_id].in_attack_zone(self): return false
	if self not in s.boards[owner_id].attack_slots and self not in s.boards[owner_id].defense_slots: return false
	for source: UnitInstance in s.boards[q].face_up_units():
		if source.card_data.id == "M12-02" and not source._local_suppression(): return true
	return false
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
	if source and not source.variable_cost and source.total_cost <= 6 and source.card_type in [Enums.CardType.BATTLE_SPIRIT,Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL]:
		if card_data and card_data.id == "SP-21" and not effects_suppressed_this_turn: return false
		for arm: Dictionary in attached_arms:
			if arm.card.id == "SP-21": return false
	if player != owner_id and source:
		if source.card_type == Enums.CardType.BATTLE_SPIRIT and (temporary_enemy_spirit_immunity or _active_xuanwu(CardData.XUANWU_QIAN)): return false
		if source.card_type in [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL] and (temporary_enemy_magic_immunity or _active_xuanwu(CardData.XUANWU_KUN)): return false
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
	temporary_enemy_magic_immunity = false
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
## 从战区搭载时保留原实例。由手牌或法力区直接搭载的卡仍可只有印刷数据。
var mounted_units: Dictionary[int, UnitInstance] = {}
## 冲击准备给乘员加值，解放该乘员时修正跟随到战区。
var rider_bonuses: Dictionary[int, int] = {}
## 白皮书 830：此战魂当前结界的灵魂武装（每张战魂最多 2 张，每项含 card、ap、dp 和独立的 identity，玄武另保留 mana_zones 引用）
var attached_arms: Array[Dictionary] = []
## 405.2 跨玩家结界按施加者记录，随基础卡移动，不占魔法位或灵魂武装数量。
var attached_enchantments: Array[Dictionary] = []

func add_mounted_spirit(card: CardData, unit: UnitInstance = null) -> void:
	if unit:
		unit.current_zone = current_zone
		unit.slot_index = slot_index
		mounted_units[mounted_spirits.size()] = unit
	mounted_spirits.append(card)

func mounted_unit(index: int) -> UnitInstance:
	if index < 0 or index >= mounted_spirits.size(): return null
	var unit: UnitInstance = mounted_units.get(index)
	return unit if unit and unit.card_data == mounted_spirits[index] else null

func remove_mounted_spirit(index: int) -> void:
	mounted_units.erase(index)
	rider_bonuses.erase(index)
	for i in range(index+1,mounted_spirits.size()):
		if mounted_units.has(i):
			mounted_units[i-1] = mounted_units[i]
			mounted_units.erase(i)
		if rider_bonuses.has(i):
			rider_bonuses[i-1] = rider_bonuses[i]
			rider_bonuses.erase(i)
	mounted_spirits.remove_at(index)

func sync_mounted_positions() -> void:
	for i in mounted_spirits.size():
		var unit := mounted_unit(i)
		if not unit: continue
		unit.current_zone = current_zone
		unit.slot_index = slot_index

## 只由武装提供。保留法力区数组引用，不持有对局对象，也不把免疫写进回合临时效果。
func _active_xuanwu(id: String = "") -> int:
	var count := 0
	for arm: Dictionary in attached_arms:
		if not arm.has("mana_zones") or (not id.is_empty() and arm.card.id != id): continue
		var mana: Array = arm.mana_zones[owner_id]
		if mana.size() >= 4 and mana.count(Enums.Element.WATER) >= 2:
			count += 1
	return count

func _continuous_bonus() -> int:
	var bonus := horn_strength() if horn_counters > 0 else 0
	if not attached_arms.is_empty() and can_receive_stat_modifiers(): bonus += 6 * _active_xuanwu()
	return bonus

## SX-02 每张生效的来源各提供一次修正，指示物数量本身不叠加。
func horn_strength() -> int:
	if _reading_horns or not duel or face_down or not card_data or card_data.card_type != Enums.CardType.BATTLE_SPIRIT: return 0
	var s := duel.get_ref() as GameState
	if not s or (self not in s.boards[owner_id].attack_slots and self not in s.boards[owner_id].defense_slots): return 0
	_reading_horns = true
	var count := 0
	if can_receive_stat_modifiers():
		for board in s.boards:
			for source: UnitInstance in board.attack_slots + board.defense_slots:
				if not source or source.face_down or source.card_data.id != "SX-02" or source.effects_suppressed_this_turn: continue
				if source.owner_id != owner_id and immune_to_opponent_battle_spirit_effects(): continue
				if allows_effect(source.owner_id,source.card_data): count += 1
	_reading_horns = false
	return count

func strikes_first() -> bool:
	return not face_down and not effects_suppressed_this_turn and (temporary_first_strike or card_data.first_strike)

func suppress_effects_this_turn() -> void:
	if _plant_protected(): return
	if face_down or effects_suppressed_this_turn or immune_to_card_effects():
		return
	if _keeps_effects(): return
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

func _printed_spirit_immunity() -> bool:
	return card_data != null and (FantasyReader.handles(card_data) or card_data.id in ["M1-20","M1-149","S12-C03"] or "S12-C03" in s12_copied_effects)

func immune_to_opponent_battle_spirit_effects() -> bool:
	if face_down or immune_to_opponent_effects() or temporary_enemy_spirit_immunity: return true
	if _active_xuanwu(CardData.XUANWU_QIAN): return true
	return not effects_suppressed_this_turn and _printed_spirit_immunity()

func immune_to_opponent_magic_effects() -> bool:
	if face_down or immune_to_opponent_effects() or temporary_enemy_magic_immunity or is_fantasy_reader(): return true
	if _active_xuanwu(CardData.XUANWU_KUN): return true
	return not effects_suppressed_this_turn and card_data != null and (card_data.id == "S12-C09" or "S12-C09" in s12_copied_effects)

## 804.4 只复制已结算的状态。海渊等依赖战区或当前卡面的效果继续动态判断。
func inherit_shift_effects(old: UnitInstance) -> void:
	blood_counters = old.blood_counters
	horn_counters = old.horn_counters
	_suppressed = old._suppressed
	is_frozen = old.is_frozen
	temporary_first_strike = old.temporary_first_strike
	temporary_ap_bonus = old.temporary_ap_bonus
	temporary_dp_bonus = old.temporary_dp_bonus
	temporary_piercing = old.temporary_piercing
	temporary_max_attacks_per_turn = old.temporary_max_attacks_per_turn
	temporary_element = old.temporary_element
	temporary_defense = old.temporary_defense
	temporary_attack_from_defense = old.temporary_attack_from_defense
	temporary_stone_immunity = old.temporary_stone_immunity
	temporary_opponent_immunity = old.temporary_opponent_immunity
	temporary_enemy_magic_immunity = old.temporary_enemy_magic_immunity
	temporary_enemy_spirit_immunity = old.temporary_enemy_spirit_immunity
	temporary_own_immunity = old.temporary_own_immunity
	temporary_immunity_cost = old.temporary_immunity_cost
	temporary_magic_resist = old.temporary_magic_resist
	temporary_unpreventable = old.temporary_unpreventable
	temporary_heal_on_hit = old.temporary_heal_on_hit
	temporary_flying = old.temporary_flying
