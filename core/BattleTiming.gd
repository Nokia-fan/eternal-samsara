extends RefCounted

const ATK := Enums.TargetType.ATTACK_ZONE
const DEF := Enums.TargetType.DEFENSE_ZONE
const PLAYER := Enums.TargetType.PLAYER
const WAIT := {"success":true,"awaiting_response":true}

static func title(s: GameState) -> String:
	match s.pending_combat.get("stage",""):
		"before": return "即将进入战斗阶段，是否让出优先权？"
		"first": return "自由时机 1 · 可发动防守"
		"second": return "自由时机 2 · 伤害判定前"
	return "交战响应"

static func begin(s: GameState,u: UnitInstance,kind: Enums.TargetType,slot: int) -> Dictionary:
	if not s.print_mode: return CombatResolver.resolve_combat(s,u,kind,slot)
	if not u or not s.pending_combat.is_empty() or s.current_phase != Enums.Phase.ACTION or s.effect_chain.is_open or not s.can_join_combat(u) or not s.pending_turn_start.is_empty():
		return {"success":false,"error_code":Enums.ActionResult.FAIL_INVALID_TARGET}
	var check := ActionValidator.can_declare_attack(s,u,kind,slot)
	if check != Enums.ActionResult.SUCCESS or not s.begin_priority_window(u.owner_id):
		return {"success":false,"error_code":check}
	s.battle_intent_cancelled = false
	s.pending_combat = {"attacker":u,"stage":"before","redirect":null,"declared":false}
	_target(s,kind,slot)
	return WAIT.duplicate()

static func _target(s: GameState,kind: Enums.TargetType,slot: int) -> void:
	var b := s.pending_combat
	var board := s.boards[1-s.active_player_id]
	b.kind = kind
	b.slot = slot
	b.original_type = kind
	b.original_slot = slot
	b.redirect = null
	b.defender = null if kind == PLAYER else (board.attack_slots if kind == ATK else board.defense_slots)[slot]

static func guards(s: GameState,p: int) -> Array[UnitInstance]:
	var b := s.pending_combat
	if b.get("stage","") != "first" or p == s.active_player_id or s.response_player != p or not s.has_priority(p) or not s.has_valid_combat_target(): return []
	if s.effect_chain.items.size() >= EffectChain.MAX_ITEMS: return []
	var out: Array[UnitInstance] = []
	for u: UnitInstance in CombatResolver.defense_candidates(s,b.attacker,b.kind,b.slot):
		if not s.effect_chain.has_pending(u.card_data,"防守 · "+u.card_data.card_name,p,"field",u,u.slot_index):
			out.append(u)
	return out

static func defend(s: GameState,p: int,u: UnitInstance) -> bool:
	if u not in guards(s,p): return false
	if not s.queue_chain_effect(p,u.card_data,"field","防守 · "+u.card_data.card_name,_redirect.bind(s,u,p),true,u,u.slot_index): return false
	preload("res://core/VehicleGroups.gd").record_defense(s,u)
	return true

static func _redirect(s: GameState,u: UnitInstance,p: int) -> Dictionary:
	var b := s.pending_combat
	if b.get("stage","") != "first" or not s.has_attacking_unit() or u not in s.boards[p].face_up_units(): return {}
	var kind := DEF if u.current_zone == Enums.ZoneType.DEFENSE_ZONE else ATK
	if ActionValidator.can_declare_attack(s,b.attacker,kind,u.slot_index) == Enums.ActionResult.SUCCESS:
		b.kind = kind
		b.slot = u.slot_index
		b.defender = u
		b.redirect = u
	return {}

static func _skip(u: UnitInstance) -> bool:
	return u != null and u.has_skill("M14-28") and not preload("res://core/FantasyDamage.gd").non_keyword_suppressed(u.duel_state(),u)

static func retarget(s: GameState,kind: Enums.TargetType,slot: int) -> Dictionary:
	_target(s,kind,slot)
	s.pending_combat.stage = "declare"
	return advance(s)

static func advance(s: GameState) -> Dictionary:
	var b := s.pending_combat
	var u: UnitInstance = b.attacker
	if _skip(u) or _skip(b.defender):
		s.pending_combat = {}
		s.current_phase = Enums.Phase.ACTION
		return CombatResolver._deal_combat_damage(s,u,b.kind,b.slot,b.redirect,b.original_type,b.original_slot)
	if b.stage != "first":
		if not b.declared:
			b.declared = true
			b.stage = "declare"
			s.current_phase = Enums.Phase.ACTION
			PrintDuel.ClosingBattle.declared(s,u,b.defender)
			var choices := PrintDuel.attack_trigger_options(s,u)
			if not choices.is_empty(): return {"success":true,"declaration":choices}
		b.stage = "first"
		s.current_phase = Enums.Phase.COMBAT_SUB
		s.begin_priority_window(u.owner_id)
		return WAIT.duplicate()
	s.pending_combat = {}
	s.current_phase = Enums.Phase.ACTION
	return CombatResolver._resolve_attack(s,u,b.kind,b.slot,null,false,true,not b.get("fought",false),b)
