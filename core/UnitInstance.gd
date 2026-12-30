class_name UnitInstance
extends RefCounted

const Enums = preload("res://core/Enums.gd")
const CardData = preload("res://core/CardData.gd")
const FantasyReader = preload("res://core/FantasyReader.gd")
const RevisedContinuous := preload("res://core/RevisedContinuous.gd")
const RevisedSpirits := preload("res://core/RevisedSpirits.gd")

## 804.5。只有规则替换才继承未结算的对象，普通离场后再占同格不继承。
var replaced_by: UnitInstance

func current_target() -> UnitInstance:
	var u := self
	while u.replaced_by: u = u.replaced_by
	return u

var card_data: CardData
var owner_id: int = 0
## owner_id 是当前控制者。200.1a、600.3 要求跨场取得的牌离场时仍归拥有者。
var original_owner_id: int = -1

func true_owner() -> int:
	return original_owner_id if original_owner_id >= 0 else owner_id

## 「岚龙」的场上合计法力随法力石变化，印刷数据和墓地费用保持原值。
func field_total_cost() -> int:
	if not card_data or face_down: return 0
	if not effects_suppressed_this_turn and (card_data.id in ["M3-119","G2-61"] or has_skill("M3-119")):
		var s := duel_state()
		if s and preload("res://core/M23Effects.gd").meets(s,owner_id,{Enums.Element.WATER:1}):
			return maxi(0,card_data.total_cost-1)
	return card_data.total_cost

## 战场和乘员共同持有弱引用，不延长对局寿命。未进场的独立实例允许为空。
var duel_ref: WeakRef

func duel_state() -> GameState:
	return duel_ref.get_ref() as GameState if duel_ref else null

var slot_index: int = -1
var current_zone: Enums.ZoneType = Enums.ZoneType.ATTACK_ZONE

## M12-35 攻击力发生改变即失去本次许可，之后恢复到 5 也不会恢复许可。
var odin_double_attack := false
## 815.2、914.2。保留每项修正的寿命和实物指示物。失去修正期间只展示印刷值与净伤害，
## 结界离场、封印解除和回合清理仍各自撤回自己的修正。
var _raw_ap := 0
var blood_counters := 0
var horn_counters := 0
var _reading_horns := false
var _raw_dp := 0
var _raw_max_dp := 0
var current_ap: int = 0:
	get: return card_data.attack_power if stats_suppressed() else _raw_ap + _xuanwu_bonus() - petrify_bonus()
	set(value):
		if stats_suppressed():
			_raw_ap += value-card_data.attack_power
		else:
			var unmodified := value - _xuanwu_bonus() + petrify_bonus()
			if unmodified != _raw_ap: _attack_changed()
			_raw_ap = unmodified
var current_dp: int = 0:
	get: return card_data.defense_power-(_raw_max_dp-_raw_dp) if stats_suppressed() else _raw_dp + _xuanwu_bonus() + petrify_bonus()
	set(value):
		if value > 0: survived_lethal_combat = false
		_raw_dp = value+(_raw_max_dp-card_data.defense_power) if stats_suppressed() else value - _xuanwu_bonus() - petrify_bonus()
var max_dp: int = 0:
	get: return card_data.defense_power if stats_suppressed() else _raw_max_dp + _xuanwu_bonus() + petrify_bonus()
	set(value):
		if stats_suppressed(): _raw_max_dp += value-card_data.defense_power
		else: _raw_max_dp = value - _xuanwu_bonus() - petrify_bonus()

func _attack_changed() -> void:
	if not odin_double_attack: return
	odin_double_attack = false
	has_attacked_this_turn = attacks_performed_this_turn >= get_max_attacks_per_turn()

## 攻击频次控制：支持单回合单次或多次攻击 (如怒帝·李玄飞)
var attacks_performed_this_turn: int = 0
var has_attacked_this_turn: bool = false
var has_defended_this_turn: bool = false
var defenses_this_turn := 0
var temporary_max_attacks_per_turn: int = 0

## 白皮书 925。盖放仍占战区，记录的是本次进场回合，重新盖放不刷新。
var face_down := false
var entered_turn := 0
## 603.2 仅主动移动成功时记录，效果换区、重盖和翻开不刷新。
var last_move_turn := -1
var last_flip_turn := -1
var last_cover_turn := -1

## 状态标签
var is_frozen: bool = false:
	set(value): is_frozen = record_effect_flag(&"is_frozen",value)
var has_stealth: bool = false
var temporary_element: int = -1
var temporary_defense := false
var temporary_attack_from_defense := false
var temporary_stone_immunity := false
var temporary_opponent_immunity := false
var temporary_enemy_spirit_immunity := false
var temporary_enemy_magic_immunity := false
var temporary_no_enemy_magic_target := false
var temporary_prevent_all_damage := false
var formation_enemy_spirit_immunity := false
var temporary_own_immunity := false:
	set(value): temporary_own_immunity = record_effect_flag(&"temporary_own_immunity",value)
var temporary_immunity_cost := -1
var temporary_magic_resist := 0
var temporary_unpreventable := false
var temporary_spirit_magic_immunity := false
var temporary_move_prohibition := false:
	set(value): temporary_move_prohibition = record_effect_flag(&"temporary_move_prohibition",value)
var temporary_spirit_immunity := false:
	set(value): temporary_spirit_immunity = record_effect_flag(&"temporary_spirit_immunity",value)
var temporary_full_card_immunity := false:
	set(value): temporary_full_card_immunity = record_effect_flag(&"temporary_full_card_immunity",value)
var temporary_no_player_damage := false:
	set(value): temporary_no_player_damage = record_effect_flag(&"temporary_no_player_damage",value)
var temporary_untransferable := false
var temporary_activation_immunity := false
var temporary_enemy_activation_rule_immunity := false
var temporary_keyword_loss := false:
	set(value): temporary_keyword_loss = record_effect_flag(&"temporary_keyword_loss",value)
var temporary_lost_piercing := false
var temporary_stat_exchange_blocked := false
var g2_dragon_ward := false
var g2_extra_attacks := 0
var temporary_stat_value := -1
var temporary_stat_defense := -1
var temporary_heal_on_hit := false
var temporary_flying := false:
	set(value): temporary_flying = record_effect_flag(&"temporary_flying",value)
## G1-16。承受者是玩家，不能以玩家编号当作 UnitInstance 存取。
var redirect_next_to_owner := false
## 815、816。失去效果与失去战斗修正独立处理。
enum CombatLoss { NONE = 0, EFFECTS = 1, STATS = 2, BOTH = 3 }
## A lasting flag may have multiple independent effects keeping it active.
var effect_flag_sources: Dictionary = {}
var effect_stat_sources: Dictionary = {}
var clearing_effects := false

func record_effect_flag(flag: StringName,value: bool,controller: int = -2) -> bool:
	if clearing_effects: return value
	if not value:
		effect_flag_sources.erase(flag)
		return false
	if controller == -2:
		var state := duel_state()
		controller = state.current_effect_controller if state else -1
	var sources: Dictionary = effect_flag_sources.get_or_add(flag,{})
	sources[controller] = true
	return true

func apply_effect_flag(flag: StringName,controller: int) -> void:
	record_effect_flag(flag,true,controller)
	var was_clearing := clearing_effects
	clearing_effects = true
	set(flag,true)
	clearing_effects = was_clearing

func _record_effect_stat(stat: StringName,old: int,value: int) -> int:
	if clearing_effects or old == value: return value
	var state := duel_state()
	var controller := state.current_effect_controller if state else -1
	if controller < 0 and value == 0:
		effect_stat_sources.erase(stat)
	elif controller >= 0:
		var sources: Dictionary = effect_stat_sources.get_or_add(stat,{})
		sources[controller] = int(sources.get(controller,0)) + value - old
	return value

var _forecast_loss := 0
var _lost_effects := false
var effects_suppressed_this_turn := false:
	get: return can_lose_effects() and not _plant_protected() and (_local_suppression() or _sea_suppressed())
	set(value): _lost_effects = record_effect_flag(&"effects_suppressed_this_turn",value)
var stats_suppressed_this_turn := false:
	set(value): stats_suppressed_this_turn = record_effect_flag(&"stats_suppressed_this_turn",value)
var enchanted_shield := 0
var devout_by_magic := false
var rooted_by_magic := false
var enchanted_special_ward := false
## 多重 π 结界。独立于回合失效，直到最后一张离开才恢复。
var pi_seals := 0
var _counters: Array[Dictionary] = []
var _next_counter := 1
## 本回合不能被对手卡牌效果改变战区（M1-18 被展示时授予）。
var cannot_be_moved_by_card_effect_this_turn := false:
	set(value): cannot_be_moved_by_card_effect_this_turn = record_effect_flag(&"cannot_be_moved_by_card_effect_this_turn",value)
var temporary_enemy_move_protection := false

func _init(p_card: CardData = null, p_owner: int = 0, p_slot: int = -1, p_zone: Enums.ZoneType = Enums.ZoneType.ATTACK_ZONE) -> void:
	if p_card != null:
		card_data = p_card
		owner_id = p_owner
		slot_index = p_slot
		current_zone = p_zone
		_raw_ap = p_card.attack_power
		_raw_dp = p_card.defense_power
		_raw_max_dp = p_card.defense_power

## 203.4。临时属性覆盖原有两色，失去临时属性后再以印刷信息为准。
func has_element(color: int) -> bool:
	if face_down or card_data == null: return false
	return color == temporary_element if temporary_element >= 0 else card_data.has_element(color)

## 不同寿命的修正分开保存，回合清理不会擦去仍然有效的结界或指示物。
var early_bonus := Vector2i.ZERO
var legion_bonus := 0
var camouflaged := false
var enchanted_piercing := false
var enchanted_first := false
var enchanted_regeneration := 0
var tiger_immune := false
var double_attack := false
var rock_defense := false
var wei_protected := false
var g2_advance := false
var g2_flying := false

func has_advance_keyword() -> bool:
	if face_down or not card_data or effects_suppressed_this_turn or temporary_keyword_loss: return false
	if wei_protected or temporary_attack_from_defense or g2_advance or get_meta("m23_advance",false): return true
	if card_data.id == "G2-133":
		var s := duel_state()
		return s != null and preload("res://core/M23Effects.gd").meets(s,owner_id,{Enums.Element.LIGHT:2})
	return card_data.has_advance or learned(&"has_advance")

func flies() -> bool:
	if face_down or not card_data or effects_suppressed_this_turn or temporary_keyword_loss or get_meta("m23_suppressed_keywords",false): return false
	if RevisedContinuous.loses_flight_and_piercing(self): return false
	return card_data.has_flying or learned(&"has_flying") or temporary_flying or g2_flying or get_meta("m23_flying",false) or preload("res://core/WingArmor.gd").active(self)

var carried_damage := 0
var no_attack_this_turn := false:
	set(value): no_attack_this_turn = record_effect_flag(&"no_attack_this_turn",value)
var untargetable_magic := false
var prevent_all_damage := false
var copied_kings: Array[String] = []
## 834。本回合获得的效果依附于当前场上实例，包含特殊能力。仅持有定义引用，不改定义。
var acquired_effects: Array[CardData] = []

func learned(property: StringName) -> bool:
	if face_down or effects_suppressed_this_turn: return false
	var absorbed := preload("res://core/WesternForms.gd").jade_model(self)
	if absorbed and absorbed.get(property): return true
	for model: CardData in acquired_effects:
		if model.get(property): return true
	return false

func has_skill(id: String) -> bool:
	if face_down or effects_suppressed_this_turn or not card_data: return false
	if card_data.id == id or id in copied_kings: return true
	for model: CardData in acquired_effects:
		if model.id == id or preload("res://core/M23Effects.gd").effect_key(model) == id: return true
	# 仅合并已逐字核实的王，不依赖其他包的同名自动映射。
	match id:
		"G2-16": return card_data.id == "M1-147" or "M1-147" in copied_kings
		"M1-86": return card_data.id == "G2-138" or "G2-138" in copied_kings
		"M3-74": return card_data.id == "G2-145" or "G2-145" in copied_kings
	return false

## 检查是否还能发动攻击
func can_attack() -> bool:
	if face_down or no_attack_this_turn or rooted_by_magic or is_frozen or is_destroyed():
		return false
	if preload("res://core/P3EnchantLimits.gd").blocks_attack(self): return false
	return attacks_performed_this_turn < get_max_attacks_per_turn()

func get_max_attacks_per_turn() -> int:
	if effects_suppressed_this_turn: return 1
	var limit := temporary_max_attacks_per_turn
	if limit <= 0 and card_data: limit = card_data.max_attacks_per_turn
	return maxi(limit,2 if double_attack or (odin_double_attack and current_ap == 5) else 1)+g2_extra_attacks

func can_defend() -> bool:
	return preload("res://core/VehicleGroups.gd").own_defenses(self) > maxi(1 if has_defended_this_turn else 0,defenses_this_turn)

## F·R 的伤害代受是独立的自动式效果，不能从一般的卡牌免疫推断。
func is_fantasy_reader() -> bool:
	return not face_down and not effects_suppressed_this_turn and FantasyReader.handles(card_data)

func immune_to_card_effects(effect_kind: String = "") -> bool:
	return (effect_kind != "defense" and RevisedSpirits.king_immune(self)) or temporary_full_card_immunity or is_fantasy_reader() or (temporary_own_immunity and temporary_opponent_immunity) or preload("res://core/G2Zodiac.gd").immune(self)

func receives_pi_seal() -> bool:
	if not card_data or card_data.variable_cost: return false
	var neutral := card_data.total_cost
	for amount: int in card_data.element_cost.values(): neutral -= amount
	return neutral in [3,1,4]

func add_pi_seal() -> void:
	if not receives_pi_seal(): return
	var before := current_ap
	pi_seals += 1
	if current_ap != before: _attack_changed()

func remove_pi_seal() -> void:
	if pi_seals <= 0: return
	var before := current_ap
	pi_seals -= 1
	if current_ap != before: _attack_changed()

func can_lose_effects() -> bool:
	if wei_protected: return false
	if not card_data: return true
	if RevisedContinuous.keeps_effects(duel_state(),self): return false
	if card_data.id == "M13-29":
		var state := duel_state()
		return not state or state.mana_count(owner_id,Enums.Element.WIND) < 2
	return card_data.id not in ["G2-73","M8-20","M8-40","M11-14","M12-29"] and "此卡不会失去效果" not in card_data.effect_text

func _local_suppression() -> bool:
	return _lost_effects or pi_seals > 0 or (_forecast_loss & CombatLoss.EFFECTS) != 0

func _plant_protected() -> bool:
	if not card_data or face_down or "植物" not in card_data.subtypes: return false
	var state := duel_state()
	if not state or not state.print_mode or state.available_mana(owner_id).count(Enums.Element.LIGHT) < 2: return false
	var board := state.boards[owner_id]
	for ally: UnitInstance in board.attack_slots + board.defense_slots:
		if ally and not ally.face_down and ally.card_data.id == "SP-143" and not ally._local_suppression(): return true
	return false

func _sea_suppressed() -> bool:
	if face_down or not card_data or card_data.card_type != Enums.CardType.BATTLE_SPIRIT: return false
	if temporary_enemy_spirit_immunity or temporary_opponent_immunity or card_data.immune_to_opponent_effects: return false
	if _printed_spirit_immunity() or _active_xuanwu(CardData.XUANWU_QIAN) > 0: return false
	var state := duel_state()
	var opponent := 1-owner_id
	if not state or not state.print_mode or state.available_mana(opponent).count(Enums.Element.WATER) < 2: return false
	if not state.boards[owner_id].in_attack_zone(self) or self not in state.boards[owner_id].attack_slots + state.boards[owner_id].defense_slots: return false
	var board := state.boards[opponent]
	for source: UnitInstance in board.attack_slots + board.defense_slots:
		if source and not source.face_down and source.card_data.id == "M12-02" and not source._local_suppression(): return true
	return false

func stats_suppressed() -> bool:
	return card_data != null and (stats_suppressed_this_turn or pi_seals > 0 or (_forecast_loss & CombatLoss.STATS) != 0 or ((card_data.is_devout or learned(&"is_devout") or devout_by_magic) and not effects_suppressed_this_turn))

## 战斗预估只改变同步读数，真实指示物、临时效果、区域和攻击次数均不写入。
func forecast_loss(loss: int, calculate: Callable) -> Dictionary:
	var previous := _forecast_loss
	_forecast_loss |= loss
	var result: Dictionary = calculate.call()
	_forecast_loss = previous
	return result

func can_receive_stat_modifiers() -> bool:
	return not stats_suppressed() and not face_down and not immune_to_card_effects()

## 804.3/4/7。以结算前的原始修正和已受伤害为准，动态光环、组群修正由新卡重算。
func inherit_battle_values(old: UnitInstance) -> void:
	blood_counters = old.blood_counters
	horn_counters = old.horn_counters
	var dynamic := old.group_bonus+old.early_bonus
	_raw_ap += old._raw_ap-old.card_data.attack_power-dynamic.x
	_raw_dp += old._raw_dp-old.card_data.defense_power-dynamic.y
	_raw_max_dp += old._raw_max_dp-old.card_data.defense_power-dynamic.y
	_lost_effects = old._lost_effects
	stats_suppressed_this_turn = old.stats_suppressed_this_turn
	_counters = old._counters.duplicate(true)
	_next_counter = old._next_counter

## 925.10–12。盖放清除指示物、已作用效果和伤害，不重置序号以免旧对象指向新指示物。
func reset_covered_stats() -> void:
	blood_counters = 0
	horn_counters = 0
	_counters.clear()
	_lost_effects = false
	stats_suppressed_this_turn = false
	temporary_ap_bonus = 0
	temporary_dp_bonus = 0
	group_bonus = Vector2i.ZERO
	early_bonus = Vector2i.ZERO
	legion_bonus = 0
	_raw_ap = card_data.attack_power
	_raw_dp = card_data.defense_power
	_raw_max_dp = _raw_dp

## 828.5–8。每枚指示物独立编号，普通指示物不产生战斗修正。
func counter_list() -> Array[Dictionary]:
	return _counters.duplicate(true)

## 206.1.d、804.7。从法力区转回战区时，同一枚指示物仍保留原序号及修正。
func receive_counters(items: Array[Dictionary]) -> void:
	if not accepts_counters(): return
	for item: Dictionary in items:
		_counters.append(item.duplicate())
		_next_counter = maxi(_next_counter,item.serial+1)
		_counter_delta(item.ap,item.dp)

func adjust_counters(ap: int,dp: int,count: int = 1) -> void:
	_add_counters("%+d/%+d" % [ap,dp],ap,dp,count)

func add_named_counter(title: String,count: int = 1) -> void:
	if not title.is_empty(): _add_counters(title,0,0,count)

func _add_counters(title: String,ap: int,dp: int,count: int) -> void:
	if count <= 0 or not accepts_counters(): return
	for i in count:
		# 各单位分别编号。场上跨区或成为武装后，以原单位和该编号共同识别同一枚。
		_counters.append({"origin":get_instance_id(),"serial":_next_counter,"name":title,"ap":ap,"dp":dp})
		_next_counter += 1
	_counter_delta(ap*count,dp*count)

func _counter_delta(ap: int,dp: int) -> void:
	if ap != 0 and not stats_suppressed(): _attack_changed()
	_raw_ap += ap
	_raw_dp += dp
	_raw_max_dp += dp

func remove_counter(serial: int) -> bool:
	for i in _counters.size():
		var item: Dictionary = _counters[i]
		if item.serial != serial: continue
		_counters.remove_at(i)
		_counter_delta(-item.ap,-item.dp)
		return true
	return false

func immune_to_opponent_effects() -> bool:
	if temporary_opponent_immunity: return true
	if effects_suppressed_this_turn or not card_data: return false
	if tiger_immune: return true
	if card_data.id == "G2-15":
		var s := duel_state()
		return s != null and (s.current_phase == Enums.Phase.COMBAT_SUB or s.during_battle)
	return card_data.immune_to_opponent_effects or learned(&"immune_to_opponent_effects")

## G2-56 改变命中卡的当前特征，不污染同号卡或战区外的印刷信息。
var printed_traits_card: CardData

func lose_traits_for_turn() -> void:
	if printed_traits_card or not card_data: return
	printed_traits_card = card_data
	card_data = card_data.duplicate() as CardData
	card_data.subtypes = []

func restore_printed_traits() -> void:
	if printed_traits_card:
		card_data = printed_traits_card
		printed_traits_card = null

func attack_target_forbidden() -> bool:
	return has_stealth or (current_zone == Enums.ZoneType.ATTACK_ZONE and has_skill("G2-55"))

## 831.1 选择及结算对象时检查。法力石本身没有合计法力费用。
func allows_effect(player: int, source: CardData = null, from_stone: bool = false, effect_kind: String = "") -> bool:
	if face_down: return false
	if source and not from_stone and (source.id in ["P3-X35","SP-124"] or (source.id == "SP-113" and effect_kind == "rule")): return true
	if immune_to_card_effects(effect_kind): return false
	if not from_stone and source and not source.variable_cost and source.total_cost <= 6 and source.card_type in [Enums.CardType.BATTLE_SPIRIT,Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL]:
		if card_data and card_data.id == "SP-21" and not effects_suppressed_this_turn: return false
		for arm: Dictionary in attached_arms:
			if arm.card.id == "SP-21": return false
	if preload("res://core/P3EnchantLimits.gd").blocks_effect(self,player,source,from_stone): return false
	if preload("res://core/ClosingBattle.gd").protects_group(self,player,source,from_stone): return false
	if player != owner_id and source and not from_stone and source.card_type in [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL] and not effects_suppressed_this_turn:
		if card_data.id == "S12-C09" or "S12-C09" in s12_copied_effects: return false
	if immune_to_opponent_effects() and player != owner_id: return false
	if temporary_own_immunity and player == owner_id: return false
	if preload("res://core/G2Immunity.gd").blocks(self,player,source,from_stone,effect_kind): return false
	if source:
		if printed_traits_card and not from_stone and source.card_type in [Enums.CardType.BATTLE_SPIRIT,Enums.CardType.VEHICLE]: return false
		if not source.has_element(Enums.Element.WATER) and preload("res://core/G2Fleet.gd").water_only(self): return false
	if card_data and card_data.id == "SP-31" and not effects_suppressed_this_turn and source and not source.variable_cost and source.total_cost <= 4: return false
	if source and source.primary_element == Enums.Element.EARTH and card_data and card_data.id == "M9-10" and not effects_suppressed_this_turn: return false
	if player != owner_id and source and card_data and not effects_suppressed_this_turn:
		if card_data.id == "M9-33" and source.primary_element in [Enums.Element.WIND,Enums.Element.WATER]: return false
		if card_data.id == "M9-55" and not from_stone and not source.variable_cost:
			var neutral := source.total_cost
			for value: int in source.element_cost.values(): neutral -= value
			if neutral in [3,1,4]: return false
	if player != owner_id and source:
		if not from_stone and camouflaged and source.total_cost <= 4: return false
		if not from_stone and source.card_type == Enums.CardType.BATTLE_SPIRIT:
			if has_skill("G1-39") or has_skill("G1-41") or has_skill("G1-48"): return false
	if from_stone: return not temporary_stone_immunity
	if source and source.card_type == Enums.CardType.BATTLE_SPIRIT:
		if temporary_spirit_immunity or preload("res://core/M23Auras.gd").blocked_spirit(self,player,source): return false
		if card_data.id == "M6-09" and not effects_suppressed_this_turn and not source.variable_cost:
			if preload("res://core/G2Immunity.gd").reference_total(duel_state(),player,source,effect_kind) >= 6: return false
		if not effects_suppressed_this_turn and card_data and card_data.id in ["M3-54","G2-92"]: return false
		if player != owner_id and immune_to_opponent_battle_spirit_effects(effect_kind): return false
	if player != owner_id and source and source.card_type in [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL]:
		if temporary_no_enemy_magic_target or temporary_enemy_magic_immunity or _active_xuanwu(CardData.XUANWU_KUN) > 0: return false
	return not source or temporary_immunity_cost < 0 or preload("res://core/G2Immunity.gd").reference_total(
			duel_state(),player,source,effect_kind) > temporary_immunity_cost

func blocks_effect_move() -> bool:
	return temporary_move_prohibition or pi_seals > 0 or cannot_be_moved_by_card_effect_this_turn or immune_to_card_effects() or has_skill("M10-02") or has_skill("M11-14") or has_skill("M13-06")

## 828.8.3 替代卡牌指示物可被指定，但不能承载结界或新的指示物。
func petrify_bonus() -> int:
	return 4 if card_data and card_data.id == "M9-42" and not face_down and not effects_suppressed_this_turn \
		and preload("res://core/Activation13.gd").petrify_serial(self) > 0 else 0

func accepts_counters() -> bool:
	return card_data and not face_down and not card_data.id.begins_with("TOKEN-")

func allows_enchant(player: int, source: CardData) -> bool:
	return accepts_counters() and allows_effect(player,source) and (card_data.id != "M10-02" or effects_suppressed_this_turn)

func clear_stone_effects() -> void:
	acquired_effects.clear()
	odin_double_attack = false
	temporary_stone_immunity = false
	temporary_opponent_immunity = false
	temporary_enemy_spirit_immunity = false
	temporary_enemy_magic_immunity = false
	temporary_no_enemy_magic_target = false
	temporary_prevent_all_damage = false
	temporary_own_immunity = false
	temporary_immunity_cost = -1
	temporary_magic_resist = 0
	temporary_unpreventable = false
	temporary_spirit_magic_immunity = false
	temporary_move_prohibition = false
	temporary_spirit_immunity = false
	temporary_full_card_immunity = false
	temporary_no_player_damage = false
	temporary_untransferable = false
	temporary_activation_immunity = false
	temporary_enemy_activation_rule_immunity = false
	temporary_keyword_loss = false
	temporary_lost_piercing = false
	temporary_stat_exchange_blocked = false
	temporary_stat_value = -1
	temporary_stat_defense = -1
	temporary_heal_on_hit = false
	temporary_flying = false

## 记录一次攻击动作
func record_attack() -> void:
	attacks_performed_this_turn += 1
	has_attacked_this_turn = attacks_performed_this_turn >= get_max_attacks_per_turn()

## 承受伤害：返回是否被击破
var survived_lethal_combat := false

func take_damage(amount: int, combat: bool = false) -> bool:
	if face_down: return false
	current_dp -= amount
	survived_lethal_combat = combat and current_dp <= 0 and preload("res://core/P3EnchantLimits.gd").combat_armor(self) > 0
	return is_destroyed()

## 判定是否击破
func is_destroyed() -> bool:
	# 仅查留场关系。免疫与魔法无效检查会反过来读取场上存活单位。
	return current_dp <= 0 and (not survived_lethal_combat or preload("res://core/P3EnchantLimits.gd").combat_armor(self,false) == 0)

## 回合重置
func reset_turn_flags() -> void:
	odin_double_attack = false
	attacks_performed_this_turn = 0
	has_attacked_this_turn = false
	has_defended_this_turn = false
	defenses_this_turn = 0
	temporary_max_attacks_per_turn = 0
	temporary_element = -1

var temporary_first_strike := false:
	set(value): temporary_first_strike = record_effect_flag(&"temporary_first_strike",value)
var temporary_ap_bonus := 0:
	set(value): temporary_ap_bonus = _record_effect_stat(&"temporary_ap_bonus",temporary_ap_bonus,value)
var temporary_dp_bonus := 0:
	set(value): temporary_dp_bonus = _record_effect_stat(&"temporary_dp_bonus",temporary_dp_bonus,value)
var _turn_piercing := false
var temporary_piercing := false:
	set(value): _turn_piercing = value
	get: return _turn_piercing or enchanted_piercing or learned(&"has_piercing")
## S12-C01 已获得的可起动效果编号，按实例保存。
var s12_copied_effects: Array[String] = []
## 白皮书 919 / 842：载具已搭载的战魂卡牌
var mounted_spirits: Array[CardData] = []
var mounted_units: Dictionary[int, UnitInstance] = {}
var group_bonus := Vector2i.ZERO
var group_movement_protection := false
var group_protected_this_turn := false
## 冲击准备给乘员加值，解放该乘员时修正跟随到战区。
var rider_bonuses: Dictionary[int, int] = {}
## 白皮书 830：此战魂当前结界的灵魂武装（每张战魂最多 2 张，每项含 card、ap、dp 和独立的 identity，玄武另保留 mana_zones 引用）
var attached_arms: Array[Dictionary] = []
## 405.2 跨玩家结界按施加者记录，随基础卡移动，不占魔法位或灵魂武装数量。
var attached_enchantments: Array[Dictionary] = []

## 动态加值不记进底值。获得或失去法力门槛不会重置原伤害。
func _active_xuanwu(id: String = "") -> int:
	if attached_arms.is_empty(): return 0
	var state := duel_state()
	if not state: return 0
	var mana: Array = state.available_mana(owner_id)
	if mana.size() - mana.count(-1) < 4 or mana.count(Enums.Element.WATER) < 2: return 0
	var count := 0
	for arm: Dictionary in attached_arms:
		if arm.card.is_xuanwu_arm() and (id.is_empty() or arm.card.id == id): count += 1
	return count

func _xuanwu_bonus() -> int:
	var count := _active_xuanwu()
	var arm := 6 * count if count > 0 and not face_down and not immune_to_card_effects() else 0
	return arm + (horn_strength() if horn_counters > 0 else 0)

## SX-02 每张生效的来源各提供一次修正，指示物数量本身不叠加。
func horn_strength() -> int:
	if _reading_horns or face_down or not card_data or card_data.card_type != Enums.CardType.BATTLE_SPIRIT: return 0
	var s := duel_state()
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


func granted_piercing() -> bool:
	return _turn_piercing

func strikes_first() -> bool:
	if temporary_keyword_loss or get_meta("m23_suppressed_keywords",false): return false
	return not face_down and not effects_suppressed_this_turn and (temporary_first_strike or enchanted_first or card_data.first_strike or learned(&"first_strike") or preload("res://core/WingArmor.gd").active(self))

func suppress_stats_this_turn() -> void:
	if face_down or stats_suppressed_this_turn or immune_to_card_effects(): return
	var before := current_ap
	stats_suppressed_this_turn = true
	_finish_suppression(before)

func suppress_effects_this_turn(with_stats: bool = false) -> void:
	if face_down or immune_to_card_effects(): return
	var before := current_ap
	if with_stats: stats_suppressed_this_turn = true
	if can_lose_effects() and not _lost_effects and not _plant_protected():
		effects_suppressed_this_turn = true
		clear_stone_effects()
		has_attacked_this_turn = attacks_performed_this_turn >= 1
		temporary_first_strike = false
		temporary_piercing = false
		temporary_max_attacks_per_turn = 0
		temporary_defense = false
		temporary_attack_from_defense = false
	_finish_suppression(before)

func _finish_suppression(before: int) -> void:
	if current_ap != before: _attack_changed()
	var state := duel_state()
	if state:
		if is_destroyed(): preload("res://core/M1Units.gd").leave(state,self,state.graveyard[owner_id],null,true)
		state.refresh_print_effects()

func immune_to_opponent_battle_spirit_effects(effect_kind: String = "") -> bool:
	if effect_kind != "defense" and RevisedSpirits.king_immune(self): return true
	if temporary_spirit_immunity or temporary_full_card_immunity or temporary_spirit_magic_immunity: return true
	if get_meta("m23_blade_ward",false): return true
	if preload("res://core/G2Immunity.gd").blocks(self,1-owner_id,null,false,effect_kind): return true
	if formation_enemy_spirit_immunity: return true
	if face_down or immune_to_opponent_effects() or temporary_enemy_spirit_immunity or is_fantasy_reader(): return true
	if _active_xuanwu(CardData.XUANWU_QIAN) > 0: return true
	return not effects_suppressed_this_turn and _printed_spirit_immunity()

func _printed_spirit_immunity() -> bool:
	if card_data and preload("res://core/DiyLuBu.gd").spirit_immunity(self): return true
	return card_data != null and (FantasyReader.handles(card_data) or CardDatabase.canonical_id(card_data) in ["M1-20","M1-149","S12-C03"] or card_data.id in ["G1-39","G1-41","G1-48","M2-51","G2-116","M3-54","G2-92"] or "S12-C03" in s12_copied_effects)

func immune_to_opponent_magic_effects() -> bool:
	if RevisedSpirits.king_immune(self): return true
	if temporary_full_card_immunity or temporary_spirit_magic_immunity or temporary_enemy_magic_immunity or _active_xuanwu(CardData.XUANWU_KUN) > 0: return true
	if preload("res://core/G2Immunity.gd").blocks(self,1-owner_id,null,false,""): return true
	if face_down or immune_to_opponent_effects() or is_fantasy_reader(): return true
	return not effects_suppressed_this_turn and card_data != null and (card_data.id == "S12-C09" or "S12-C09" in s12_copied_effects)
