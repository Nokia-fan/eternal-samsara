class_name CombatResolver
extends RefCounted

const Enums = preload("res://core/Enums.gd")
const Damage = preload("res://core/DamageResolver.gd")
const UnitInstance = preload("res://core/UnitInstance.gd")
const GameState = preload("res://core/GameState.gd")
const BoardState = preload("res://core/BoardState.gd")
const ActionValidator = preload("res://core/ActionValidator.gd")

## 206.3.g 空载时，攻击和反击都不能造成战斗伤害。
static func _combat_power(unit: UnitInstance) -> int:
	if unit.card_data.card_type == Enums.CardType.VEHICLE and unit.mounted_spirits.is_empty(): return 0
	return maxi(0,unit.current_ap)

## 只读战斗预估。宣言时重新计算，避免沿用过期目标。
static func preview_attack(
	game_state: GameState,
	attacker: UnitInstance,
	target_type: Enums.TargetType,
	target_slot: int
) -> Dictionary:
	var check: Enums.ActionResult = ActionValidator.can_declare_attack(game_state, attacker, target_type, target_slot)
	if check != Enums.ActionResult.SUCCESS:
		return {
			"success": false,
			"error_code": check,
			"message": "攻击宣言不符合规则"
		}
	
	var opponent_id: int = game_state.get_opponent_id(attacker.owner_id)
	var opponent_board: BoardState = game_state.boards[opponent_id]
	
	# 1. 直接攻击玩家本体
	if target_type == Enums.TargetType.PLAYER:
		var damage := _combat_power(attacker)
		if attacker.card_data.id == "M8-40": damage = 0

		return {
			"success": true,
			"target_type": "PLAYER",
			"damage_dealt": damage,
			"defender_destroyed": false,
			"attacker_destroyed": false,
			"opponent_remaining_hp": game_state.player_hp[opponent_id] - damage
		}
	
	# 2. 攻打战场单位 (防守区或攻击区)
	var defender: UnitInstance = null
	if target_type == Enums.TargetType.DEFENSE_ZONE:
		defender = opponent_board.defense_slots[target_slot]
	else:
		defender = opponent_board.attack_slots[target_slot]
	
	if defender.face_down:
		return {"success":true,"target_type":"UNIT","defender_hidden":true}

	var atk_raw := _combat_power(attacker)
	var def_raw := _combat_power(defender)
	var damage_to_defender: int = Damage.adjusted_amount(game_state,defender,atk_raw,attacker)
	var counter_damage_to_attacker: int = Damage.adjusted_amount(game_state,attacker,def_raw,defender)
	
	# 双方互相造成对撞伤害（白皮书 905.2：先攻仅在攻击卡牌时生效）
	if attacker.strikes_first() and not defender.strikes_first() and damage_to_defender >= defender.current_dp:
		counter_damage_to_attacker = 0
	var piercing := not attacker.effects_suppressed_this_turn and (attacker.card_data.has_piercing or attacker.temporary_piercing)
	if game_state.print_mode:
		var own := game_state.boards[attacker.owner_id]
		for slot: int in own.shield_targets:
			if own.shield_targets[slot] == attacker and own.magic_slots[slot] != null and own.magic_slots[slot].id in ["M2-94","G2-211"]:
				piercing = true
	elif target_type != Enums.TargetType.DEFENSE_ZONE:
		piercing = false
	return {
		"success": true, "target_type": "UNIT",
		"piercing_damage_dealt": maxi(0,damage_to_defender-defender.current_dp) if piercing else 0,
		"damage_to_defender": damage_to_defender,
		"counter_damage_to_attacker": counter_damage_to_attacker,
		"defender_destroyed": damage_to_defender >= defender.current_dp,
		"attacker_destroyed": counter_damage_to_attacker >= attacker.current_dp
	}

static func defense_candidates(game_state: GameState, attacker: UnitInstance, target_type: Enums.TargetType, target_slot: int) -> Array[UnitInstance]:
	if not game_state.print_mode or attacker == null:
		return []
	var owner := game_state.get_opponent_id(attacker.owner_id)
	var board: BoardState = game_state.boards[owner]
	var original_target: UnitInstance = null
	if target_type == Enums.TargetType.DEFENSE_ZONE and target_slot in range(3):
		original_target = board.defense_slots[target_slot]
	elif target_type == Enums.TargetType.ATTACK_ZONE and target_slot in range(3):
		original_target = board.attack_slots[target_slot]
	var choices: Array[UnitInstance] = []
	for unit: UnitInstance in board.get_guard_units() + board.get_attack_units():
		if unit == null or unit == original_target:
			continue
		if not unit.can_defend():
			continue
		var redirected_type := Enums.TargetType.DEFENSE_ZONE if unit.current_zone == Enums.ZoneType.DEFENSE_ZONE else Enums.TargetType.ATTACK_ZONE
		if ActionValidator.can_declare_attack(game_state,attacker,redirected_type,unit.slot_index) == Enums.ActionResult.SUCCESS:
			choices.append(unit)
	choices.sort_custom(func(a: UnitInstance,b: UnitInstance) -> bool:
		var a_survives := attacker.current_ap < a.current_dp
		var b_survives := attacker.current_ap < b.current_dp
		if a_survives != b_survives: return a_survives
		return a.current_dp > b.current_dp
	)
	return choices

static func defense_redirect(game_state: GameState, attacker: UnitInstance, target_type: Enums.TargetType, target_slot: int) -> UnitInstance:
	var choices := defense_candidates(game_state,attacker,target_type,target_slot)
	return choices[0] if not choices.is_empty() else null

static func resolve_combat(
	game_state: GameState,
	attacker: UnitInstance,
	target_type: Enums.TargetType,
	target_slot: int,
	defender_choice: UnitInstance = null,
	auto_defend: bool = true
) -> Dictionary:
	var original_type := target_type
	var original_slot := target_slot
	var opponent_id := game_state.get_opponent_id(attacker.owner_id)
	var forecast := preview_attack(game_state, attacker, target_type, target_slot)
	if not forecast.success:
		return forecast
	var redirect := defense_redirect(game_state,attacker,target_type,target_slot) if auto_defend else defender_choice
	if redirect and redirect not in defense_candidates(game_state,attacker,target_type,target_slot):
		redirect = null
	if redirect:
		target_type = Enums.TargetType.DEFENSE_ZONE if redirect.current_zone == Enums.ZoneType.DEFENSE_ZONE else Enums.TargetType.ATTACK_ZONE
		target_slot = redirect.slot_index
	if game_state.print_mode:
		preload("res://core/CardEffectRuntime.gd").trigger_on_attack(game_state, attacker)
	if game_state.print_mode and target_type != Enums.TargetType.PLAYER:
		var combat_board: BoardState = game_state.boards[opponent_id]
		var combat_defender: UnitInstance = combat_board.defense_slots[target_slot] if target_type == Enums.TargetType.DEFENSE_ZONE else combat_board.attack_slots[target_slot]
		var m1_20_can_suppress_defender := not combat_defender.face_down and combat_defender.card_data.card_type == Enums.CardType.BATTLE_SPIRIT and not combat_defender.immune_to_opponent_battle_spirit_effects()
		var m1_20_can_suppress_attacker := attacker.card_data.card_type == Enums.CardType.BATTLE_SPIRIT and not attacker.immune_to_opponent_battle_spirit_effects()
		var suppress_defender := not attacker.effects_suppressed_this_turn and m1_20_can_suppress_defender and attacker.card_data.id in ["M1-20", "M1-29", "SA-03"]
		var suppress_attacker := not combat_defender.face_down and not combat_defender.effects_suppressed_this_turn and m1_20_can_suppress_attacker and combat_defender.card_data.id in ["M1-20", "M1-29", "SA-03"]
		if suppress_defender: combat_defender.suppress_effects_this_turn()
		if suppress_attacker: attacker.suppress_effects_this_turn()
		if not attacker.effects_suppressed_this_turn and attacker.card_data.id == "SA-25" and combat_defender.can_receive_stat_modifiers():
			combat_defender.current_ap -= 1
			combat_defender.temporary_ap_bonus -= 1
		if not combat_defender.face_down and not combat_defender.effects_suppressed_this_turn and combat_defender.card_data.id == "SA-25" and attacker.can_receive_stat_modifiers():
			attacker.current_ap -= 1
			attacker.temporary_ap_bonus -= 1
		if attacker.is_destroyed() or combat_defender.is_destroyed():
			var attacker_destroyed_by_suppression := attacker.is_destroyed()
			var defender_destroyed_by_suppression := combat_defender.is_destroyed()
			attacker.record_attack()
			if attacker_destroyed_by_suppression:
				game_state.leave_field(attacker,game_state.graveyard[attacker.owner_id])
			if defender_destroyed_by_suppression:
				game_state.leave_field(combat_defender,game_state.graveyard[combat_defender.owner_id])
			return {
				"success":true,"target_type":"UNIT","battle_cancelled":true,
				"attacker_destroyed":attacker_destroyed_by_suppression,
				"defender_destroyed":defender_destroyed_by_suppression,
				"target_unit":redirect if redirect else combat_defender
			}
		# 925.7 拦截和战斗前效果完成后才翻开实际受击者。
		if combat_defender.face_down:
			preload("res://core/PrintAmbush.gd").reveal(game_state,combat_defender)
		forecast = preview_attack(game_state, attacker, target_type, target_slot)
	if not forecast.success:
		return forecast
	if redirect:
		redirect.has_defended_this_turn = true
		forecast["target_unit"] = redirect
		forecast["redirected_from"] = original_type
		forecast["redirected_slot"] = original_slot
	attacker.record_attack()
	if target_type == Enums.TargetType.PLAYER:
		game_state.apply_damage_to_player(opponent_id, forecast.damage_dealt, attacker.temporary_unpreventable)
		forecast.opponent_remaining_hp = game_state.player_hp[opponent_id]
		return forecast
	var board: BoardState = game_state.boards[opponent_id]
	var defender: UnitInstance = board.defense_slots[target_slot] if target_type == Enums.TargetType.DEFENSE_ZONE else board.attack_slots[target_slot]
	var raw_damage_to_defender := _combat_power(attacker)
	var raw_counter_damage := _combat_power(defender)
	if attacker.strikes_first() and not defender.strikes_first() and forecast.damage_to_defender >= defender.current_dp:
		raw_counter_damage = 0
	var damage_to_defender: int = forecast.damage_to_defender
	var counter_damage_to_attacker: int = forecast.counter_damage_to_attacker
	var defender_destroyed: bool = Damage.deal(game_state,defender,raw_damage_to_defender,attacker)
	var attacker_destroyed: bool = Damage.deal(game_state,attacker,raw_counter_damage,defender)
	if game_state.print_mode:
		PrintDuel.Stones.record_hit(game_state,attacker,defender,damage_to_defender)
		PrintDuel.Stones.record_hit(game_state,defender,attacker,counter_damage_to_attacker)
	var piercing_damage_dealt: int = forecast.piercing_damage_dealt
	if piercing_damage_dealt > 0:
		game_state.apply_damage_to_player(opponent_id,piercing_damage_dealt,attacker.temporary_unpreventable)

	# 击破送墓地处理 (再生 X 已统一移至 DamageResolver.deal，覆盖战斗与效果伤害)
	if defender_destroyed:
		game_state.leave_field(defender,game_state.graveyard[opponent_id],attacker)
	
	if attacker_destroyed:
		game_state.leave_field(attacker,game_state.graveyard[attacker.owner_id],defender)
	
	return {
		"success": true,
		"target_type": "UNIT",
		"damage_to_defender": damage_to_defender,
		"counter_damage_to_attacker": counter_damage_to_attacker,
		"piercing_damage_dealt": piercing_damage_dealt,
		"defender_destroyed": defender_destroyed,
		"attacker_destroyed": attacker_destroyed,
		"defender_remaining_dp": defender.current_dp,
		"attacker_remaining_dp": attacker.current_dp,
		"opponent_remaining_hp": game_state.player_hp[opponent_id],
		"target_unit": redirect if redirect else null,
		"redirected_from": original_type if redirect else null,
		"redirected_slot": original_slot if redirect else -1
	}
