extends "res://tools/audit_priority_rules.gd"

## 804.4–5。已结算的改写、临时控制和仍在连锁中的指定对象应跟随替换。
const Shift := preload("res://core/PrintShift.gd")

func run() -> void:
	CardDatabase.initialize()
	for p in 2:
		_sea_immunity(p)
		_wind_rescue(p)
		_bowl_shift(p,true)
		_bowl_shift(p,false)
		_rival_shift(p)
		_reoccupied_slot(p)
	print("联动检查 %d 项，通过 %d 项，差异 %d 项" % [checked,checked-failed,failed])
	quit(1 if failed else 0)

func _sea_immunity(p: int) -> void:
	var s := state(p)
	var u := unit(s,p,"M1-07")
	var immune := unit(s,p,"M1-20",1)
	var ordinary := unit(s,p,"M1-04",2)
	PrintDuel.attach_arm(u,c("GG2015-01"),-1,null,s)
	unit(s,1-p,"M12-02",0,DEF)
	assert(ordinary.effects_suppressed_this_turn)
	check(p,"海渊与乾",not u.effects_suppressed_this_turn and u.immune_to_opponent_battle_spirit_effects(),u.effects_suppressed_this_turn)
	check(p,"海渊与免疫对方战魂效果",not immune.effects_suppressed_this_turn and immune.immune_to_opponent_battle_spirit_effects(),immune.effects_suppressed_this_turn)
	while s.mana_zone[p].count(Enums.Element.WATER) >= 2: s.take_stone(p,s.mana_zone[p].find(Enums.Element.WATER))
	assert(u.effects_suppressed_this_turn)
	s.add_stone(p,c("MS-WATER"))
	check(p,"恢复两水后乾再次提供免疫",not u.effects_suppressed_this_turn,u.effects_suppressed_this_turn)

func _wind_rescue(p: int) -> void:
	var s := state(p)
	while not s.stones[p].is_empty(): s.take_stone(p,0)
	s.add_stone(p,c("MS-WIND"))
	s.add_stone(p,c("P3-S09"))
	var target := unit(s,p,"M1-97")
	var foe := unit(s,1-p,"M1-04")
	s.hand[p] = [c("M13-29")]
	target.take_damage(20)
	s.leave_field(target,s.graveyard[p],foe)
	var choices := PrintDuel.leave_trigger_options(s)
	var label := PrintDuel.placement_label(c("M13-29"),ATK,1)
	assert(label in choices)
	PrintDuel.resolve(choices[label])
	var rescuer: UnitInstance = s.boards[p].attack_slots[1]
	check(p,"孙尚香提供第二点风法力，佩雷格救援",rescuer != null and target.current_dp == target.max_dp,choices.size())
	unit(s,1-p,"M12-02",0,DEF)
	var permanent := unit(s,p,"M8-20",2)
	assert(not rescuer.effects_suppressed_this_turn)
	s.take_stone(p,1)
	check(p,"失去第二风后佩雷格受海渊影响，兰陵王不受影响",rescuer.effects_suppressed_this_turn and not permanent.effects_suppressed_this_turn,rescuer.effects_suppressed_this_turn)

func _change(s: GameState,p: int) -> UnitInstance:
	var card := c("M8-02")
	s.hand[p].append(card)
	var opts := Shift.choices(s,p,card)
	assert(opts.size() == 1)
	PrintDuel.resolve(opts.values()[0])
	var result: UnitInstance = s.boards[p].attack_slots[0]
	assert(result and result.card_data == card)
	return result

func _bowl_shift(p: int,before: bool) -> void:
	var q := 1-p
	var s := state(q)
	var target := unit(s,q,"M8-01")
	s.deck[p].append(c("M12-08"))
	s.hand[p] = [c("M12-54")]
	assert(s.begin_priority_window(p))
	assert(queue(s,p,"M12-54",play(s,p,"M12-54")))
	if before:
		assert(s.has_priority(q))
		target = _change(s,q)
	settle(s)
	assert(not s.effect_chain.is_open)
	if before:
		check(p,"金钵结算时对象已变幻",target in s.boards[p].face_up_units() and target.owner_id == p,target.owner_id)
		return
	assert(target in s.boards[p].face_up_units() and target.owner_id == p)
	assert(s.begin_priority_window(p))
	target = _change(s,p)
	assert(c("M8-01") in s.hand[q] and c("M8-01") not in s.hand[p])
	s.pass_response_priority(p)
	s.pass_response_priority(q)
	TurnSteps.end_turn(s)
	check(p,"金钵结算后变幻，回合结束归还",target in s.boards[q].face_up_units() and target.owner_id == q,target.owner_id)

func _rival_shift(p: int) -> void:
	var s := state(p)
	unit(s,p,"M8-01")
	s.hand[p] = [c("P1-83")]
	assert(queue(s,p,"P1-83",play(s,p,"P1-83")))
	assert(not s.pass_response_priority(1-p))
	var changed := _change(s,p)
	settle(s)
	check(p,"群雄逐鹿结算时对象已变幻",changed.card_data in s.stones[p],changed.card_data in s.stones[p])

func _reoccupied_slot(p: int) -> void:
	var s := state(p)
	var original := unit(s,p,"M8-01")
	s.hand[p] = [c("P1-83")]
	assert(queue(s,p,"P1-83",play(s,p,"P1-83")))
	assert(s.leave_field(original,s.hand[p]))
	var other := unit(s,p,"M8-01")
	settle(s)
	check(p,"同名战魂重新占格不继承对象",other in s.boards[p].face_up_units() and other.card_data not in s.stones[p],s.stones[p].size())
