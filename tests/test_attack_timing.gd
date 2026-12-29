extends SceneTree

const Timing := preload("res://core/BattleTiming.gd")
const Groups := preload("res://core/VehicleGroups.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const PLAYER := Enums.TargetType.PLAYER

func _initialize() -> void:
	CardDatabase.initialize()
	for p in 2:
		_guard(p)
		_blade(p)
		_reselect(p)
		_chain_before(p,"M1-07")
		_chain_before(p,"M14-28")
	print("PASS 战斗前、神键防守入链、时机二、青龙被选、原对象失效")
	quit()

func _new(p: int) -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	s.active_player_id = p
	s.current_turn = 4
	return s

func _unit(s: GameState,p: int,id: String) -> UnitInstance:
	var u := UnitInstance.new(CardDatabase.get_card(id),p,0,ATK)
	assert(s.boards[p].place_unit(u,ATK,0))
	return u

func _close(s: GameState) -> Dictionary:
	assert(not s.pass_response_priority(s.active_player_id))
	assert(not s.pass_response_priority(1-s.active_player_id))
	return CombatResolver.resume_combat(s)

func _guard(p: int) -> void:
	var q := 1-p
	var s := _new(p)
	var a := _unit(s,p,"M1-07")
	var g := _unit(s,q,"G2-117")
	var shield := CardDatabase.get_card("M2-93")
	assert(not g.card_data.has_defense and shield.has_defense)
	assert(s.boards[q].place_magic(shield,0))
	s.boards[q].shield_targets[0] = g
	assert(Groups.defense_count(s,g) == 1)
	assert(Timing.begin(s,a,PLAYER,0).awaiting_response)
	assert(not s.has_attacking_unit() and not s.pass_response_priority(p))
	assert(not Timing.defend(s,q,g))
	assert(not s.pass_response_priority(q))
	assert(CombatResolver.resume_combat(s).awaiting_response)
	assert(s.pending_combat.stage == "first" and not s.pass_response_priority(p))
	assert(Timing.defend(s,q,g) and s.pending_combat.defender == null)
	assert(not s.pass_response_priority(p) and Timing.guards(s,q).is_empty())
	assert(s.pass_response_priority(q))
	PrintDuel.resolve(s.pop_chain_effect().effect)
	s.finish_chain_resolution()
	assert(s.pending_combat.defender == g and g.defenses_this_turn == 1)
	assert(_close(s).awaiting_response and s.pending_combat.stage == "second")
	var late := UnitInstance.new(CardDatabase.get_card("M1-03"),q,1,ATK)
	assert(s.boards[q].place_unit(late,ATK,1))
	assert(not s.pass_response_priority(p) and not Timing.defend(s,q,late))
	assert(not s.pass_response_priority(q))
	assert(CombatResolver.resume_combat(s).success and s.pending_combat.is_empty())
	assert(not late.has_defended_this_turn and s.player_hp[q] == 30)

func _blade(p: int) -> void:
	var s := _new(p)
	var a := _unit(s,p,"M1-07")
	_unit(s,1-p,"M14-28")
	assert(Timing.begin(s,a,Enums.TargetType.ATTACK_ZONE,0).awaiting_response)
	assert(_close(s).success and s.pending_combat.is_empty() and not s.effect_chain.is_open)

func _reselect(p: int) -> void:
	var s := _new(p)
	var a := _unit(s,p,"M1-07")
	_unit(s,1-p,"M1-04")
	assert(Timing.begin(s,a,Enums.TargetType.ATTACK_ZONE,0).awaiting_response)
	assert(_close(s).awaiting_response)
	s.boards[1-p].remove_unit(ATK,0)
	var report := _close(s)
	assert(report.has("retarget") and s.player_hp[1-p] == 30)
	assert(report.retarget["对方玩家"].call().awaiting_response)
	assert(s.pending_combat.stage == "first")
	assert(_close(s).awaiting_response and _close(s).success and a.has_attacked_this_turn)

func _chain_before(p: int,id: String) -> void:
	var s := _new(p)
	var a := _unit(s,p,id)
	var other := _unit(s,1-p,"M1-04")
	assert(Timing.begin(s,a,PLAYER,0).awaiting_response)
	assert(not s.pass_response_priority(p))
	var order: Array[int] = []
	for u: UnitInstance in [other,a]:
		assert(s.queue_chain_effect(u.owner_id,u.card_data,"field","测试响应",order.append.bind(u.owner_id),true,u))
	assert(not s.pass_response_priority(1-p) and s.pass_response_priority(p))
	for i in 2:
		PrintDuel.resolve(s.pop_chain_effect().effect)
		assert(s.pending_combat.stage == "before" and not s.battle_intent_cancelled)
	s.finish_chain_resolution()
	assert(order == [p,1-p] and s.battle_intent_cancelled and s.pending_combat.is_empty())
	assert(s.current_phase == Enums.Phase.ACTION and s.has_priority(p) and not a.has_attacked_this_turn)
	assert(s.player_hp[1-p] == 30 and Timing.begin(s,a,PLAYER,0).awaiting_response)
	assert(not s.battle_intent_cancelled)
	var report := _close(s)
	if id != "M14-28":
		assert(report.awaiting_response and _close(s).awaiting_response)
		report = _close(s)
	assert(report.success and a.has_attacked_this_turn and s.player_hp[1-p] < 30)
