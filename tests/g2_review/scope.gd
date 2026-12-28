extends "res://tests/g2_review/basis.gd"

func _init() -> void:
	CardDatabase.initialize()
	_boundaries()
	_card_types()
	_chain()
	print("G2_SCOPE_OK")
	quit()

func _boundaries() -> void:
	var s := state()
	var protected := unit(s,1,"G2-74")
	var fire := unit(s,0,"G2-09")
	var other := unit(s,1,"G2-04",1)
	s.mana_zone[0] = [EARTH]
	assert(protected.allows_effect(0,fire.card_data))
	assert(s.leave_field(fire,s.graveyard[0],other,false,true))
	var choices := events(s)
	assert(labels(choices,protected.card_data.card_name).is_empty())
	assert(not labels(choices,other.card_data.card_name).is_empty())
	assert(s.current_effect_kind.is_empty() and s.current_effect_controller == -1)
	assert(protected.allows_effect(0,fire.card_data))
	pick(choices,"敌方攻2")
	assert(s.pending_leave_triggers.is_empty())
	assert(other.card_data in s.graveyard[1] and protected in s.boards[1].face_up_units())
	s.queue_card_event(0,fire.card_data,_nested,{"u":protected})
	var follow := take(s,"继续")
	assert(s.current_effect_kind.is_empty())
	pick(follow,"完毕")
	assert(s.current_effect_kind.is_empty() and s.current_effect_controller == -1)
	s.queue_card_event(0,fire.card_data,_as_rule,{"effect_kind":"rule","u":protected})
	take(s,"规则效果")
	assert(s.current_effect_kind.is_empty() and s.current_effect_controller == -1)
	print("G2-74 PASS 火凤真实触发筛选，普通发动不受误伤，嵌套及查询后清理")

func _nested(s: GameState, event: Dictionary) -> Dictionary:
	assert(s.current_effect_kind == "trigger" and s.current_effect_controller == 0)
	assert(not event.u.allows_effect(0,event.card))
	assert(event.u.allows_effect(1,event.card))
	return {"继续":_next.bind(s,event)}

func _next(s: GameState, event: Dictionary) -> Dictionary:
	assert(s.current_effect_kind == "trigger" and s.current_effect_controller == 0)
	s.with_effect_scope("activation",1,_activation.bind(s,event))
	assert(s.current_effect_kind == "trigger" and s.current_effect_controller == 0)
	assert(not event.u.allows_effect(0,event.card))
	return {"完毕":_finish.bind(s,event)}

func _activation(s: GameState, event: Dictionary) -> Dictionary:
	assert(s.current_effect_kind == "activation" and s.current_effect_controller == 1)
	assert(event.u.allows_effect(0,event.card))
	return {}

func _finish(s: GameState, event: Dictionary) -> void:
	assert(s.current_effect_kind == "trigger" and not event.u.allows_effect(0,event.card))

func _as_rule(s: GameState, event: Dictionary) -> Dictionary:
	assert(s.current_effect_kind == "rule" and event.u.allows_effect(0,event.card))
	return {"规则效果":_end_rule.bind(s)}

func _end_rule(s: GameState) -> void:
	assert(s.current_effect_kind == "rule" and s.current_effect_controller == 0)

func _expect(u: UnitInstance, blocked: Array) -> void:
	for kind: String in ["trigger","rule","activation","automatic","spell","special"]:
		var c := card("G2-04")
		assert(u.allows_effect(1-u.owner_id,c,false,kind) == (kind not in blocked),u.card_data.id+" "+kind)
		assert(u.allows_effect(u.owner_id,c,false,kind))

func _card_types() -> void:
	var s := state()
	var thunder := unit(s,0,"G2-105")
	_expect(thunder,[])
	s.add_stone(0,card("G2-101"),false,true)
	_expect(thunder,["activation","trigger"])
	s = state()
	thunder = unit(s,0,"G2-105")
	unit(s,0,"G2-101",2)
	_expect(thunder,["activation","trigger"])
	var vampire := unit(s,0,"G2-148",1)
	_expect(vampire,[])
	var singer := unit(s,0,"G2-151",0,DEF)
	_expect(vampire,["automatic","trigger"])
	s.leave_field(singer,s.removed[0])
	_expect(vampire,[])
	var knight := unit(s,0,"G2-132",0,DEF)
	s.graveyard[0] = [card("G2-229")]
	s.mana_zone[0] = [LIGHT,-1]
	_expect(knight,[])
	s.mana_zone[0] = [LIGHT,LIGHT]
	_expect(knight,["activation","automatic"])
	s.graveyard[0].clear()
	_expect(knight,[])
	print("G2-101、151、229 PASS 灵石与在场、吸血鬼阵营、墓中双光门槛与明确效果类别")

func _chain() -> void:
	var s := state()
	var c := unit(s,0,"G2-50")
	var t := unit(s,1,"G2-105")
	unit(s,1,"G2-101",2)
	activate(s,c,"无限冒险号")
	assert(s.current_effect_kind == "")
	assert(not s.pass_response_priority(1) and s.pass_response_priority(0))
	var top := s.pop_chain_effect()
	assert(s.current_effect_kind == "activation" and s.current_effect_controller == 0)
	assert(not t.allows_effect(0,c.card_data))
	PrintDuel.resolve(top.effect)
	s.finish_chain_resolution()
	assert(s.current_effect_kind.is_empty() and t.allows_effect(0,c.card_data))
	print("G2_SCOPE_CHAIN PASS 起动入链后判断，退出结算即解除")
