class_name CombatResolver
extends RefCounted

const Enums = preload("res://core/Enums.gd")
const EnchantLimits := preload("res://core/P3EnchantLimits.gd")
const Damage = preload("res://core/DamageResolver.gd")
const M23Combat := preload("res://core/M23Combat.gd")
const EarlyBattle := preload("res://core/EarlyCombat.gd")
const Fantasy := preload("res://core/FantasyDamage.gd")
const UnitInstance = preload("res://core/UnitInstance.gd")
const GameState = preload("res://core/GameState.gd")
const BoardState = preload("res://core/BoardState.gd")
const ActionValidator = preload("res://core/ActionValidator.gd")
const Runtime := preload("res://core/CardEffectRuntime.gd")
const Responses := preload("res://core/PrintResponse.gd")
const M1 := preload("res://core/M1Units.gd")
const Destruction := preload("res://core/PrintDestruction.gd")
const Loss := UnitInstance.CombatLoss

## 503.6。同一时点先判断双方的触发条件，再分别施加失效。
static func _loss(s: GameState, source: UnitInstance, target: UnitInstance) -> int:
	if not s.print_mode or source.face_down or target.face_down: return Loss.NONE
	var loss := Loss.STATS if M23Combat.strips_stats(s,source,target) else Loss.NONE
	if source.effects_suppressed_this_turn: return loss
	if M1.suppression(s,source,target): return Loss.BOTH
	if M23Combat.suppresses(s,source,target): return loss | Loss.EFFECTS
	if M1.key(source.card_data) == "M1-88" and target.card_data.card_type == Enums.CardType.BATTLE_SPIRIT:
		if target.allows_effect(source.owner_id,source.card_data,false,"trigger") and M1.targetable(s,source.owner_id,source.card_data,target):
			return Loss.STATS
	return loss

static func _apply_loss(s: GameState,u: UnitInstance,source: UnitInstance,loss: int) -> void:
	if loss == Loss.NONE: return
	s.with_effect_scope("trigger",source.owner_id,_suppress.bind(u,loss),false,source.card_data,source)

static func _suppress(u: UnitInstance,loss: int) -> Dictionary:
	if loss==Loss.STATS: u.suppress_stats_this_turn()
	else: u.suppress_effects_this_turn(loss==Loss.BOTH)
	return {}

## 206.3.g 空载时，攻击和反击都不能造成战斗伤害。
static func _combat_power(s: GameState,unit: UnitInstance,consume: bool = false,bonus: int = 0,preview: Dictionary = {}) -> int:
	if unit.card_data.card_type == Enums.CardType.VEHICLE and unit.mounted_spirits.is_empty(): return 0
	var amount := Fantasy.combat_stats(s,unit,preview).x + bonus + Fantasy.combat_bonus(s,unit,consume)
	# 铁甲蟹兵提高载具造成的伤害。突袭余量沿用战斗结果，不能再加一次。
	return maxi(0,amount + preload("res://core/M23Auras.gd").additional_damage(s,unit))

## 只读战斗预估。宣言时重新计算，避免沿用过期目标。
static func preview_attack(
	game_state: GameState,
	attacker: UnitInstance,
	target_type: Enums.TargetType,
	target_slot: int,
	before_battle: bool = true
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
		var bonus := PrintDuel.TurnUnits.blood_attack(game_state,attacker) if before_battle and game_state.pending_combat.is_empty() else 0
		var direct := Damage.hit(game_state,opponent_id,_combat_power(game_state,attacker,false,bonus),attacker,true)
		var damage := direct.received_by(opponent_id)

		return {
			"success": true,
			"target_type": "PLAYER",
			"damage_dealt": damage,
			"damage_to_defending_player": damage,
			"damage_to_attacking_player": direct.received_by(attacker.owner_id),
			"defender_destroyed": false,
			"attacker_destroyed": EnchantLimits.combat_armor(attacker) == 0 and direct.received_by(attacker) >= Fantasy.combat_stats(game_state,attacker).y,
			"opponent_remaining_hp": maxi(0,game_state.player_hp[opponent_id]-damage)
		}
	
	# 2. 攻打战场单位 (防守区或攻击区)
	var defender: UnitInstance = null
	if target_type == Enums.TargetType.DEFENSE_ZONE:
		defender = opponent_board.defense_slots[target_slot]
	else:
		defender = opponent_board.attack_slots[target_slot]
	
	if defender.face_down:
		return {"success":true,"target_type":"UNIT","defender_hidden":true}

	var starting := before_battle and game_state.pending_combat.is_empty()
	if starting and game_state.print_mode:
		var lose_attack := _loss(game_state,defender,attacker)
		var lose_defense := _loss(game_state,attacker,defender)
		if lose_attack or lose_defense:
			var forecast := _preview_unit.bind(game_state,attacker,defender,target_type,starting)
			return attacker.forecast_loss(lose_attack,defender.forecast_loss.bind(lose_defense,forecast))
	return _preview_unit(game_state,attacker,defender,target_type,starting)

static func _preview_unit(game_state: GameState, attacker: UnitInstance, defender: UnitInstance, target_type: Enums.TargetType, starting: bool) -> Dictionary:
	var opponent_id := defender.owner_id
	if attacker.is_destroyed() or defender.is_destroyed():
		return {"success":true,"target_type":"UNIT","battle_cancelled":true,
			"defender_destroyed":defender.is_destroyed(),"attacker_destroyed":attacker.is_destroyed(),
			"damage_to_defender":0,"counter_damage_to_attacker":0,"piercing_damage_dealt":0,
			"damage_to_defending_player":0,"damage_to_attacking_player":0,"opponent_remaining_hp":game_state.player_hp[opponent_id]}
	var hits := _combat_hits(game_state,attacker,defender,target_type,false,starting)
	var opponent_damage := hits.thorn + hits.attack.received_by(opponent_id) + hits.pierce.received_by(opponent_id)
	var attack_damage := hits.attack.received_by(defender)
	var counter_damage := hits.counter.received_by(attacker)
	var defender_can_break := EnchantLimits.combat_armor(defender) == 0
	var attacker_can_break := EnchantLimits.combat_armor(attacker) == 0
	if defender_can_break and attack_damage >= hits.defender_dp:
		opponent_damage += Fantasy.destruction_damage(game_state,attacker,defender)
	var remaining := maxi(0,game_state.player_hp[opponent_id]-opponent_damage)
	if remaining > 0 and attacker_can_break and counter_damage >= hits.attacker_dp:
		remaining = mini(30,remaining+Fantasy.white_tiger_healing(game_state,defender,attacker,hits.marks))
	return {
		"success": true, "target_type": "UNIT",
		"piercing_damage_dealt": hits.pierce.received_by(opponent_id),
		"damage_to_defending_player": opponent_damage,
		"damage_to_attacking_player": hits.counter.received_by(attacker.owner_id),
		"opponent_remaining_hp": remaining,
		"damage_to_defender": attack_damage,
		"counter_damage_to_attacker": counter_damage,
		"defender_destroyed": (defender_can_break and attack_damage + hits.counter.received_by(defender) >= hits.defender_dp) or (is_same(hits.attack.target,defender) and M1.scorpion(game_state,attacker,hits.attack) != null),
		"attacker_destroyed": (attacker_can_break and counter_damage + hits.attack.received_by(attacker) + hits.pierce.received_by(attacker) >= hits.attacker_dp) or (is_same(hits.counter.target,attacker) and M1.scorpion(game_state,defender,hits.counter) != null)
	}

## 同步计算攻防。先攻看防止和转移后的实伤，突袭只取原防守单位实际承受的超额。
class CombatHits:
	var attack: Damage.Hit
	var counter: Damage.Hit
	var pierce: Damage.Hit
	var thorn := 0
	var attacker_dp: int
	var defender_dp: int
	var early_lethal := false
	var piercing := false
	var marks: Dictionary

static func _combat_hits(game_state: GameState,attacker: UnitInstance,defender: UnitInstance,
		target_type: Enums.TargetType,consume: bool,before_battle: bool = false) -> CombatHits:
	var hits := CombatHits.new()
	# 攻击、反击可能由同一张卡承受。预览也只能计入一次“下一次伤害”。
	hits.marks = Fantasy.napoleon_marks(game_state,attacker,defender) if before_battle else {}
	var spent := hits.marks
	if before_battle and EarlyBattle.thorn(game_state,attacker,defender):
		var wound := Damage.hit(game_state,defender.owner_id,3,defender,false,false,false,spent)
		hits.thorn = wound.received_by(defender.owner_id)
	var atk_bonus := Fantasy.wusong_bonus(game_state,attacker,defender)+EarlyBattle.battle_bonus(game_state,attacker) if before_battle else 0
	var def_bonus := Fantasy.wusong_bonus(game_state,defender,attacker)+EarlyBattle.battle_bonus(game_state,defender) if before_battle else 0
	if before_battle:
		atk_bonus += PrintDuel.TurnUnits.horn_trigger(game_state,attacker,defender,true)
		def_bonus += PrintDuel.TurnUnits.horn_trigger(game_state,defender,attacker,true)
	if before_battle and defender.card_data.id == "KS-36" and Fantasy.armor_battle_triggers(game_state,defender,attacker):
		atk_bonus += Fantasy.wind_modifier(game_state,defender,attacker)
		def_bonus += Fantasy.wind_modifier(game_state,defender,defender)
	if attacker.stats_suppressed(): atk_bonus = 0
	if defender.stats_suppressed(): def_bonus = 0
	var blood := PrintDuel.TurnUnits.blood_attack(game_state,attacker) if before_battle and not attacker.stats_suppressed() else 0
	if atk_bonus+blood: spent["bonus:%d" % attacker.get_instance_id()] = atk_bonus+blood
	if def_bonus: spent["bonus:%d" % defender.get_instance_id()] = def_bonus
	hits.attacker_dp = Fantasy.combat_stats(game_state,attacker,spent).y + atk_bonus
	hits.defender_dp = Fantasy.combat_stats(game_state,defender,spent).y + def_bonus
	if before_battle:
		hits.attacker_dp += EarlyBattle.fox_penalty(game_state,defender,attacker)
		hits.defender_dp += EarlyBattle.fox_penalty(game_state,attacker,defender)
	# 开战触发把任一方的防御降到零时，双方都没有战斗伤害。
	if before_battle and (hits.attacker_dp <= 0 or hits.defender_dp <= 0):
		hits.attack = Damage.Hit.new()
		hits.counter = Damage.Hit.new()
		hits.pierce = Damage.Hit.new()
		return hits
	hits.attack = Damage.hit(game_state,defender,_combat_power(game_state,attacker,consume,atk_bonus + blood,spent),attacker,true,consume,false,spent)
	var attack_damage := hits.attack.received_by(defender)
	# 905.2–3。先攻只属于发起攻击的组群，反击者也有先攻不能取消提前结算。
	var early := attacker.card_data.id == "FH-51" and Fantasy.armor_battle_triggers(game_state,attacker,defender)
	hits.early_lethal = attack_damage >= hits.defender_dp and (early or Fantasy.strikes_first(game_state,attacker,spent)) \
		and EnchantLimits.combat_armor(defender) == 0
	var counter := 0 if hits.early_lethal else _combat_power(game_state,defender,consume,def_bonus,spent)
	hits.counter = Damage.hit(game_state,attacker,counter,defender,true,consume,false,spent)
	var piercing := Fantasy.has_piercing(game_state,attacker)
	if game_state.print_mode:
		var own := game_state.boards[attacker.owner_id]
		for slot: int in own.shield_targets:
			if own.shield_targets[slot] == attacker and own.magic_slots[slot] != null and own.magic_slots[slot].id in ["M2-94","G2-211","QX-83","QX-86"]:
				piercing = true
	elif target_type != Enums.TargetType.DEFENSE_ZONE:
		piercing = false
	hits.piercing = piercing and not Fantasy.david_blocks(game_state,attacker,spent) \
		and not preload("res://core/ValkyrieGuna.gd").blocks_piercing(game_state,attacker)
	if not consume: _pierce(game_state,attacker,defender,hits,false)
	return hits

## 903 从战魂实际承受的伤害计算溢出，不能提前消耗玩家的防伤。
static func _pierce(s: GameState,attacker: UnitInstance,defender: UnitInstance,hits: CombatHits,consume: bool) -> void:
	if hits.pierce: return
	var excess := maxi(0,hits.attack.received_by(defender)-hits.defender_dp) if hits.piercing else 0
	hits.pierce = Damage.hit(s,defender.owner_id,excess,attacker,true,consume,false,hits.marks)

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
		if not Fantasy.can_defend(game_state,unit):
			continue
		var redirected_type := Enums.TargetType.DEFENSE_ZONE if unit.current_zone == Enums.ZoneType.DEFENSE_ZONE else Enums.TargetType.ATTACK_ZONE
		if ActionValidator.can_declare_attack(game_state,attacker,redirected_type,unit.slot_index) == Enums.ActionResult.SUCCESS:
			choices.append(unit)
	var ap := Fantasy.combat_stats(game_state,attacker).x
	choices.sort_custom(func(a: UnitInstance,b: UnitInstance) -> bool:
		var a_dp := Fantasy.combat_stats(game_state,a).y
		var b_dp := Fantasy.combat_stats(game_state,b).y
		var a_survives := ap < a_dp
		var b_survives := ap < b_dp
		if a_survives != b_survives: return a_survives
		return a_dp > b_dp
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
	auto_defend: bool = true,
	interactive: bool = false
) -> Dictionary:
	return _resolve_attack(game_state,attacker,target_type,target_slot,defender_choice,auto_defend,interactive,true)

static func _resolve_attack(game_state: GameState,attacker: UnitInstance,target_type: Enums.TargetType,
		target_slot: int,defender_choice: UnitInstance,auto_defend: bool,interactive: bool,declaring: bool,timing: Dictionary = {}) -> Dictionary:
	if not game_state.pending_combat.is_empty() or game_state.effect_chain.is_open or not attacker:
		return {"success":false,"error_code":Enums.ActionResult.FAIL_INVALID_TARGET}
	if game_state.print_mode and (not game_state.pending_turn_start.is_empty() or not game_state.can_join_combat(attacker)):
		return {"success":false,"error_code":Enums.ActionResult.FAIL_INVALID_TARGET}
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
		preload("res://core/VehicleGroups.gd").record_defense(game_state,redirect)
		target_type = Enums.TargetType.DEFENSE_ZONE if redirect.current_zone == Enums.ZoneType.DEFENSE_ZONE else Enums.TargetType.ATTACK_ZONE
		target_slot = redirect.slot_index
	if not timing.is_empty():
		redirect = timing.redirect
		original_type = timing.original_type
		original_slot = timing.original_slot
	var burrow_trigger := false
	var fought := false
	if game_state.print_mode and declaring:
		var blood := PrintDuel.TurnUnits.blood_attack(game_state,attacker)
		if blood: PrintDuel._m1_apply_temp_stats(game_state,attacker,blood,0)
		Runtime.trigger_on_attack(game_state,attacker)
		burrow_trigger = PrintDuel.ExtraRules.queue_burrow_attack(game_state,opponent_id)
		if burrow_trigger and not interactive:
			PrintDuel.resolve_ai_leave_triggers(game_state,attacker.owner_id)
			if game_state.is_game_over: return {"success":true,"battle_cancelled":true}
		if not interactive:
			var board := game_state.boards[opponent_id]
			var defender: UnitInstance = null
			if target_type == Enums.TargetType.ATTACK_ZONE: defender = board.attack_slots[target_slot]
			if target_type == Enums.TargetType.DEFENSE_ZONE: defender = board.defense_slots[target_slot]
			if PrintDuel.ClosingBattle.declared(game_state,attacker,defender):
				PrintDuel.resolve_ai_leave_triggers(game_state,-1)
				if game_state.is_game_over: return {"success":true,"battle_cancelled":true}
				if ActionValidator.can_declare_attack(game_state,attacker,target_type,target_slot) != Enums.ActionResult.SUCCESS:
					return _retarget_automatically(game_state,attacker,auto_defend)
	if game_state.print_mode and target_type != Enums.TargetType.PLAYER:
		var combat_board: BoardState = game_state.boards[opponent_id]
		var combat_defender: UnitInstance = combat_board.defense_slots[target_slot] if target_type == Enums.TargetType.DEFENSE_ZONE else combat_board.attack_slots[target_slot]
		fought = M23Combat.begin(game_state,attacker,combat_defender)
		fought = preload("res://core/M1Dream.gd").begin(game_state,attacker,combat_defender) or fought
		var marks := Fantasy.napoleon_marks(game_state,attacker,combat_defender)
		var suppress_defender := _loss(game_state,attacker,combat_defender)
		var suppress_attacker := _loss(game_state,combat_defender,attacker)
		_apply_loss(game_state,combat_defender,attacker,suppress_defender)
		_apply_loss(game_state,attacker,combat_defender,suppress_attacker)

		if suppress_attacker or suppress_defender:
			game_state.refresh_colonies()
			M1.Groups.refresh_board(game_state.boards[attacker.owner_id])
			M1.Groups.refresh_board(game_state.boards[combat_defender.owner_id])
		EarlyBattle.begin(game_state,attacker,combat_defender)
		if game_state.is_game_over: return {"success":true,"battle_cancelled":true}
		Fantasy.battle_started(game_state,attacker,combat_defender)
		Fantasy.battle_started(game_state,combat_defender,attacker)
		game_state.used.merge(marks)
		Fantasy.sync_stats(game_state,attacker)
		Fantasy.sync_stats(game_state,combat_defender)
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
	elif game_state.print_mode:
		fought = M23Combat.begin(game_state,attacker,null)
	if fought and not interactive:
		PrintDuel.resolve_ai_leave_triggers(game_state,-1)
		if game_state.is_game_over: return {"success":true,"battle_cancelled":true}
		# 503.7。交战效果移去防守者时，自动对局也重选合法对象，不对空槽结算。
		if attacker not in game_state.boards[attacker.owner_id].face_up_units():
			return {"success":true,"battle_cancelled":true,"attacker_destroyed":true}
		if ActionValidator.can_declare_attack(game_state,attacker,target_type,target_slot)!=Enums.ActionResult.SUCCESS:
			return _retarget_automatically(game_state,attacker,auto_defend)
	if interactive and game_state.print_mode and game_state.current_phase == Enums.Phase.ACTION:
		var board := game_state.boards[opponent_id]
		var defender: UnitInstance = null
		if target_type == Enums.TargetType.ATTACK_ZONE: defender = board.attack_slots[target_slot]
		if target_type == Enums.TargetType.DEFENSE_ZONE: defender = board.defense_slots[target_slot]
		game_state.current_phase = Enums.Phase.COMBAT_SUB
		game_state.pending_combat = {
			"attacker":attacker,"defender":defender,"kind":target_type,"slot":target_slot,
			"redirect":redirect,"original_type":original_type,"original_slot":original_slot
		}
		if not timing.is_empty():
			game_state.pending_combat.merge({"stage":"second","declared":true,"fought":true})
		var declared_trigger := timing.is_empty() and declaring and PrintDuel.ClosingBattle.declared(game_state,attacker,defender)
		var needs_response := (not timing.is_empty() or declared_trigger or burrow_trigger or fought or PrintDuel.TurnUnits.chariot_ready(game_state,attacker) or Runtime.has_combat_activation(game_state)
			or PrintDuel.Stones.Legacy.has_battle_options(game_state) or Responses.has_combat_instant(game_state))
		if needs_response and game_state.begin_priority_window(attacker.owner_id):
			return {"success":true,"awaiting_response":true}
		game_state.pending_combat = {}
		game_state.current_phase = Enums.Phase.ACTION
	return _deal_combat_damage(game_state,attacker,target_type,target_slot,redirect,original_type,original_slot)

static func _retarget_automatically(s: GameState,attacker: UnitInstance,auto_defend: bool) -> Dictionary:
	if not s.can_join_combat(attacker):
		return {"success":true,"battle_cancelled":true,"attacker_destroyed":true}
	for kind: Enums.TargetType in [Enums.TargetType.DEFENSE_ZONE,Enums.TargetType.PLAYER,Enums.TargetType.ATTACK_ZONE]:
		for slot in 3:
			if ActionValidator.can_declare_attack(s,attacker,kind,slot) == Enums.ActionResult.SUCCESS:
				return _resolve_attack(s,attacker,kind,slot,null,auto_defend,false,false)
	attacker.record_attack()
	return {"success":true,"battle_cancelled":true}

## 503.7 先结清自由时机二。按实例重新验证，失去原目标时由行动方改选。
static func resume_combat(s: GameState) -> Dictionary:
	if s.pending_combat.is_empty() or s.effect_chain.is_open:
		return {"success":false,"error_code":Enums.ActionResult.FAIL_INVALID_TARGET}
	var battle := s.pending_combat
	var attacker: UnitInstance = battle.attacker
	if s.has_attacking_unit(true):
		var board := s.boards[1-attacker.owner_id]
		if s.has_valid_combat_target(true):
			if battle.get("stage","second") != "second":
				return preload("res://core/BattleTiming.gd").advance(s)
			s.pending_combat = {}
			s.current_phase = Enums.Phase.ACTION
			return _deal_combat_damage(s,attacker,battle.kind,battle.slot,battle.redirect,battle.original_type,battle.original_slot)
		var choices := {}
		for unit: UnitInstance in board.get_guard_units()+board.get_attack_units():
			var guard := unit.current_zone == Enums.ZoneType.DEFENSE_ZONE
			var kind := Enums.TargetType.DEFENSE_ZONE if guard else Enums.TargetType.ATTACK_ZONE
			if not preview_attack(s,attacker,kind,unit.slot_index).success: continue
			var name := "盖放卡牌" if unit.face_down else unit.card_data.card_name
			var label := "%s区 %d · %s" % ["防守" if guard else "攻击",unit.slot_index+1,name]
			choices[label] = _retarget.bind(s,battle,kind,unit.slot_index)
		if preview_attack(s,attacker,Enums.TargetType.PLAYER,0).success:
			choices["对方玩家"] = _retarget.bind(s,battle,Enums.TargetType.PLAYER,0)
		if not choices.is_empty(): return {"success":true,"retarget":choices}
	s.pending_combat = {}
	s.current_phase = Enums.Phase.ACTION
	attacker.record_attack()
	return {"success":true,"battle_cancelled":true,"attacker_destroyed":attacker.is_destroyed()}

static func _retarget(s: GameState,battle: Dictionary,kind: Enums.TargetType,slot: int) -> Dictionary:
	if not is_same(s.pending_combat,battle) or not s.has_attacking_unit(true) or s.effect_chain.is_open:
		return {"success":false,"error_code":Enums.ActionResult.FAIL_INVALID_TARGET}
	if battle.has("stage"):
		return preload("res://core/BattleTiming.gd").retarget(s,kind,slot)
	s.pending_combat = {}
	s.current_phase = Enums.Phase.ACTION
	# 只回到选择攻击对象，不再次宣言同一次攻击。
	return _resolve_attack(s,battle.attacker,kind,slot,null,true,true,false)

static func _deal_combat_damage(game_state: GameState,attacker: UnitInstance,target_type: Enums.TargetType,
		target_slot: int,redirect: UnitInstance,original_type: Enums.TargetType,original_slot: int) -> Dictionary:
	var action := _apply_combat_damage.bind(game_state,attacker,target_type,target_slot,redirect,original_type,original_slot)
	return game_state.resolve_battle_step(action)

static func _apply_combat_damage(game_state: GameState,attacker: UnitInstance,target_type: Enums.TargetType,
		target_slot: int,redirect: UnitInstance,original_type: Enums.TargetType,original_slot: int) -> Dictionary:
	var opponent_id := game_state.get_opponent_id(attacker.owner_id)
	if game_state.print_mode and target_type != Enums.TargetType.PLAYER:
		var enemy := game_state.boards[opponent_id]
		var combat_defender: UnitInstance = enemy.defense_slots[target_slot] if target_type == Enums.TargetType.DEFENSE_ZONE else enemy.attack_slots[target_slot]
		# 925.7 拦截和战斗前效果完成后才翻开实际受击者。
		if combat_defender.face_down:
			preload("res://core/PrintAmbush.gd").reveal(game_state,combat_defender)
		Fantasy.sync_stats(game_state,combat_defender)
	Fantasy.sync_stats(game_state,attacker)
	var forecast := preview_attack(game_state,attacker,target_type,target_slot,false)
	if not forecast.success:
		return forecast
	if redirect:
		forecast["target_unit"] = redirect
		forecast["redirected_from"] = original_type
		forecast["redirected_slot"] = original_slot
	attacker.record_attack()
	if target_type == Enums.TargetType.PLAYER:
		var direct := Damage.hit(game_state,opponent_id,_combat_power(game_state,attacker,true),attacker,true,true)
		_finish_direct(game_state,attacker,direct,forecast)
		return forecast
	var board: BoardState = game_state.boards[opponent_id]
	var defender: UnitInstance = board.defense_slots[target_slot] if target_type == Enums.TargetType.DEFENSE_ZONE else board.attack_slots[target_slot]
	var hits := _combat_hits(game_state,attacker,defender,target_type,true)
	_finish_exchange(game_state,attacker,defender,hits,forecast)
	return forecast

static func _finish_direct(s: GameState,attacker: UnitInstance,hit: Damage.Hit,report: Dictionary) -> void:
	# 部分伤害被承受后，仍可选择另一张卡处理余量。
	if PrintDuel.DamageWindow.offer(s,hit,attacker.owner_id,_finish_direct.bind(attacker,hit,report)): return
	var q := 1-attacker.owner_id
	var shared := hit.assumed
	Damage.apply_hit(s,q,hit,attacker)
	M23Combat.remove_hit(s,attacker,hit)
	M1.slay(s,attacker,hit)
	report.damage_dealt = hit.received_by(q)
	report.damage_to_defending_player = report.damage_dealt
	report.damage_to_attacking_player = shared + hit.received_by(attacker.owner_id)
	report.opponent_remaining_hp = s.player_hp[q]

static func _finish_exchange(game_state: GameState,attacker: UnitInstance,defender: UnitInstance,hits: CombatHits,report: Dictionary) -> void:
	var opponent_id := defender.owner_id
	var board := game_state.boards[opponent_id]
	var resume := _finish_exchange.bind(attacker,defender,hits,report)
	if PrintDuel.DamageWindow.offer(game_state,hits.attack,attacker.owner_id,resume): return
	var damage_to_defender := hits.attack.received_by(defender)
	# 防止先攻的致命伤后仍须反击，突袭只计算实际溢出。
	if hits.early_lethal and damage_to_defender < hits.defender_dp:
		hits.early_lethal = false
		hits.counter = Damage.hit(game_state,attacker,_combat_power(game_state,defender,true,0,hits.marks),defender,true,true,false,hits.marks)
	if PrintDuel.DamageWindow.offer(game_state,hits.counter,opponent_id,resume): return
	_pierce(game_state,attacker,defender,hits,true)
	if PrintDuel.DamageWindow.offer(game_state,hits.pierce,attacker.owner_id,resume): return
	var player_damage := hits.attack.received_by(opponent_id) + hits.pierce.received_by(opponent_id)
	if damage_to_defender >= hits.defender_dp: player_damage += Fantasy.destruction_damage(game_state,attacker,defender)
	var counter_damage_to_attacker := hits.counter.received_by(attacker)
	var assumed := hits.attack.assumed + hits.pierce.assumed
	player_damage += hits.counter.assumed
	Damage.apply_hit(game_state,defender,hits.attack,attacker)
	Damage.apply_hit(game_state,attacker,hits.counter,defender)
	if game_state.print_mode:
		PrintDuel.Stones.record_hit(game_state,attacker,defender,damage_to_defender)
		PrintDuel.Stones.record_hit(game_state,defender,attacker,counter_damage_to_attacker)
	Damage.apply_hit(game_state,opponent_id,hits.pierce,attacker)
	M23Combat.remove_hit(game_state,attacker,hits.attack)
	M23Combat.remove_hit(game_state,defender,hits.counter)
	M23Combat.remove_hit(game_state,attacker,hits.pierce)
	var slain_defender := M1.slay(game_state,attacker,hits.attack)
	var slain_attacker := M1.slay(game_state,defender,hits.counter)
	M1.slay(game_state,attacker,hits.pierce)
	var attacker_destroyed := attacker.is_destroyed() or slain_attacker == attacker
	var defender_destroyed := defender.is_destroyed() or slain_defender == defender

	# 击破送墓地处理 (再生 X 已统一移至 DamageResolver.deal，覆盖战斗与效果伤害)
	if defender_destroyed: _destroy_combatant(game_state,defender,attacker)
	if attacker_destroyed: _destroy_combatant(game_state,attacker,defender)
	
	report.merge({
		"success": true,
		"target_type": "UNIT",
		"damage_to_defender": damage_to_defender,
		"counter_damage_to_attacker": counter_damage_to_attacker,
		"piercing_damage_dealt": hits.pierce.received_by(opponent_id),
		"damage_to_defending_player": player_damage,
		"damage_to_attacking_player": hits.counter.received_by(attacker.owner_id) + assumed,
		"defender_destroyed": defender_destroyed,
		"attacker_destroyed": attacker_destroyed,
		"defender_remaining_dp": defender.current_dp,
		"attacker_remaining_dp": attacker.current_dp,
		"defender":defender,
		"opponent_remaining_hp": game_state.player_hp[opponent_id],
		"target_unit": report.get("target_unit"),
		"redirected_from": report.get("redirected_from"),
		"redirected_slot": report.get("redirected_slot",-1)
	},true)
	if game_state.print_mode:
		if defender_destroyed:
			_on_save(game_state,defender,_defender_saved.bind(weakref(game_state),attacker,defender,hits,report))
		if attacker_destroyed:
			_on_save(game_state,attacker,_attacker_saved.bind(attacker,report))

static func _destroy_combatant(s: GameState,unit: UnitInstance,source: UnitInstance) -> void:
	var board := s.boards[unit.owner_id]
	if unit not in board.attack_slots + board.defense_slots: return
	if not preload("res://core/G2Effects.gd").defer_combat_destroy(s,unit,source):
		s.leave_field(unit,s.graveyard[unit.owner_id],source,false,false,source.owner_id,true)

## 838.2。自动无效直接更新报告，可选保护等玩家完成全部选择再更新。
static func _on_save(s: GameState,unit: UnitInstance,action: Callable) -> void:
	if Destruction.on_saved(s,unit,action): return
	var deferred := preload("res://core/G2Battle.gd").pending_destruction(s,unit)
	if not deferred.is_empty(): deferred.after_save = action

static func _attacker_saved(attacker: UnitInstance,report: Dictionary) -> void:
	report.attacker_destroyed = false
	report.attacker_remaining_dp = attacker.current_dp

static func _defender_saved(duel: WeakRef,attacker: UnitInstance,defender: UnitInstance,hits: CombatHits,report: Dictionary) -> void:
	report.defender_destroyed = false
	report.defender_remaining_dp = defender.current_dp
	# 905.3。只有先攻跳过了原反击；通常交战不能重复造成伤害。
	var s := duel.get_ref() as GameState
	if not hits.early_lethal or not s or s.is_game_over or attacker not in s.boards[attacker.owner_id].face_up_units(): return
	var hit := Damage.hit(s,attacker,_combat_power(s,defender,true,0,hits.marks),defender,true,true,false,hits.marks)
	_finish_saved_counter(s,attacker,defender,hit,report)

static func _finish_saved_counter(s: GameState,attacker: UnitInstance,defender: UnitInstance,hit: Damage.Hit,report: Dictionary) -> void:
	if PrintDuel.DamageWindow.offer(s,hit,defender.owner_id,_finish_saved_counter.bind(attacker,defender,hit,report)): return
	report.damage_to_defending_player += hit.assumed
	var defeated := Damage.apply_hit(s,attacker,hit,defender)
	var received := hit.received_by(attacker)
	PrintDuel.Stones.record_hit(s,defender,attacker,received)
	M23Combat.remove_hit(s,defender,hit)
	var slain := M1.slay(s,defender,hit)
	if defeated: _destroy_combatant(s,attacker,defender)
	report.counter_damage_to_attacker = received
	report.damage_to_attacking_player = hit.received_by(attacker.owner_id)
	report.attacker_destroyed = attacker.is_destroyed() or slain == attacker
	report.attacker_remaining_dp = attacker.current_dp
	if report.attacker_destroyed: _on_save(s,attacker,_attacker_saved.bind(attacker,report))
