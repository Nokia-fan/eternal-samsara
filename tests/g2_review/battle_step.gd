extends "res://tests/g2_review/basis.gd"

func _init() -> void:
	CardDatabase.initialize()
	var s := state()
	var other := state()
	var a := unit(s,0,"G2-15")
	var b := unit(other,0,"G2-15")
	var intruder := card("G2-09")
	assert(a.allows_effect(1,intruder))
	s.current_phase = Enums.Phase.COMBAT_SUB
	assert(not a.allows_effect(1,intruder))
	assert(a.allows_effect(0,intruder))
	a.effects_suppressed_this_turn = true
	assert(a.allows_effect(1,intruder))
	a.effects_suppressed_this_turn = false
	s.current_phase = Enums.Phase.ACTION
	s.queue_card_event(1,intruder,_normal)
	s.resolve_battle_step(_damage.bind(s,a,b,intruder))
	assert(a.allows_effect(1,intruder))
	take(s,"正常")
	var follow := take(s,"第一步")
	assert(not s.during_battle)
	pick(follow,"第二步")
	assert(not s.during_battle)
	take(s,"二级")
	assert(not s.during_battle and a.allows_effect(1,intruder))
	assert(s.pending_leave_triggers.is_empty())
	print("G2_BATTLE_STEP_OK")
	quit()

func _normal(s: GameState, _event: Dictionary) -> Dictionary:
	assert(not s.during_battle)
	return {"正常":_done}

func _damage(s: GameState, a: UnitInstance, b: UnitInstance, intruder: CardData) -> Dictionary:
	assert(s.during_battle and not a.allows_effect(1,intruder) and b.allows_effect(1,intruder))
	s.queue_card_event(1,intruder,_primary,{"a":a})
	return {}

func _primary(s: GameState, event: Dictionary) -> Dictionary:
	assert(s.during_battle and not event.a.allows_effect(1,event.card))
	return {"第一步":_next.bind(s,event)}

func _next(s: GameState, event: Dictionary) -> Dictionary:
	assert(s.during_battle and not event.a.allows_effect(1,event.card))
	return {"第二步":_chain.bind(s,event)}

func _chain(s: GameState, event: Dictionary) -> void:
	assert(s.during_battle and not event.a.allows_effect(1,event.card))
	s.queue_card_event(1,event.card,_secondary,{"a":event.a})

func _secondary(s: GameState, event: Dictionary) -> Dictionary:
	assert(s.during_battle and not event.a.allows_effect(1,event.card))
	return {"二级":_done}

func _done() -> void:
	pass
