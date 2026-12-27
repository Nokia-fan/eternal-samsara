extends "res://tests/test_feedback_ui.gd"

const Responses := preload("res://core/PrintResponse.gd")
const QIAN := "GG2015-01"
const KUN := "GG2015-02"
const GODDESS := "M12-32"
const WATER := Enums.Element.WATER
const FIRE := Enums.Element.FIRE

func run() -> void:
	CardDatabase.initialize()
	GameSettings.set_val("auto_pass_empty",false,false)
	for id: String in [QIAN,KUN]:
		_summon(id)
		_equip(id)
		_rewrite(id,false)
		_rewrite(id,true)
	_shared()
	_vehicles()
	_vehicle_rewrite()
	_before_activation()
	arena = load("res://scenes/DuelArena.tscn").instantiate()
	root.add_child(arena)
	TurnSteps.keep_opening(arena)
	await frame()
	for id: String in [QIAN,KUN]:
		await _touch_summon(id)
	await _touch_rewrite(false)
	await _touch_rewrite(true)
	arena.queue_free()
	await frame()
	print("PASS GG2015 玄武 · 召唤、瞬间、结界、解放、共享起动1、载具独立搭载、现在女神")
	quit()

func _state() -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	s.current_turn = 3
	for p in 2: s.mana_zone[p] = [WATER,WATER,FIRE,FIRE]
	return s

func _place(s: GameState, id: String, slot: int) -> UnitInstance:
	var u := UnitInstance.new(card(id),0,slot,ATK)
	assert(s.boards[0].place_unit(u,ATK,slot))
	return u

func _choose(opts: Dictionary, fragment: String) -> Callable:
	for label: String in opts:
		if fragment in label: return opts[label]
	assert(false,"缺少选项 %s %s" % [fragment,opts.keys()])
	return Callable()

func _finish(s: GameState, p: int) -> void:
	assert(not s.pass_response_priority(1-p) and s.pass_response_priority(p))
	PrintDuel.resolve(s.pop_chain_effect().effect)
	s.finish_chain_resolution()

func _summon(id: String) -> void:
	var s := _state()
	var c := card(id)
	assert(c.has_soul_arm and c.dedicated_target_name == "玄武" and c.is_instant and c.is_unique_on_field)
	assert(c.first_strike == (id == QIAN) and c.has_piercing == (id == KUN))
	assert(c.arm_ap_bonus == 0 and c.arm_dp_bonus == 0)
	s.hand[0] = [c,c]
	for mana: Array in [[WATER,WATER,FIRE],[WATER,FIRE,FIRE,FIRE]]:
		s.mana_zone[0] = mana
		assert(not PrintDuel.deploy(s,0,c,ATK,0,true))
	s.mana_zone[0] = [WATER,WATER,FIRE,FIRE]
	assert(PrintDuel.deploy(s,0,c,ATK,0,true))
	var u: UnitInstance = s.boards[0].attack_slots[0]
	assert(u.current_ap == 6 and u.current_dp == 6 and not u.immune_to_opponent_battle_spirit_effects() and not u.immune_to_opponent_magic_effects())
	assert(s.mana_zone[0].size() == 4 and s.hand[0] == [c] and s.spirit_used(0))
	s.has_summoned_spirit_this_turn = false
	assert(ActionValidator.can_play_card(s,0,c,DEF,2) == Enums.ActionResult.FAIL_UNIQUE_RESTRICTION)
	s.hand[1] = [c]
	assert(s.begin_priority_window(1))
	var actions: Dictionary = Responses.options(s,1)[c]
	assert(s.queue_chain_effect(1,c,"hand","防守区 3",actions["防守区 3"],true))
	_finish(s,1)
	assert(s.boards[1].defense_slots[2].card_data == c and s.spirit_used(1))

func _equip(id: String) -> void:
	var s := _state()
	var arm := card(id)
	var other := KUN if id == QIAN else QIAN
	s.hand[0] = [arm]
	_place(s,"G1-07",0)
	assert(PrintDuel.zone_activation_options(s,0,arm,"hand").is_empty())
	var host := _place(s,other,1)
	s.mana_zone[0][0] = FIRE
	assert(PrintDuel.zone_activation_options(s,0,arm,"hand").is_empty())
	s.mana_zone[0][0] = WATER
	PrintDuel.resolve(_choose(PrintDuel.zone_activation_options(s,0,arm,"hand"),"专用武装结界"))
	assert(s.hand[0].is_empty() and not s.effect_chain.is_open and not s.spirit_used(0))
	assert(host.current_ap == 12 and host.current_dp == 12 and host.max_dp == 12)
	assert(host.immune_to_opponent_battle_spirit_effects() == (id == QIAN))
	assert(host.immune_to_opponent_magic_effects() == (id == KUN))
	assert(host.allows_effect(1,card("M1-08")) == (id == KUN))
	for magic: String in ["M1-99","M1-141"]:
		assert(host.allows_effect(1,card(magic)) == (id == QIAN))
		assert(s.boards[0].immune_to_opponent_magic_effects(host,card(magic)) == (id == KUN))
		assert(host.allows_effect(0,card(magic)))
	assert(host.allows_effect(0,card("M1-08")) and host.allows_effect(1,arm,true))
	assert(PrintDuel.activation_options(s,host).is_empty())
	host.take_damage(2)
	s.mana_zone[0][0] = FIRE
	assert(host.current_ap == 6 and host.current_dp == 4 and host.max_dp == 6)
	assert(not host.immune_to_opponent_battle_spirit_effects() and not host.immune_to_opponent_magic_effects())
	s.mana_zone[0][0] = WATER
	assert(host.current_ap == 12 and host.current_dp == 10)
	s.used.clear()
	s.current_turn += 2
	PrintDuel.resolve(_choose(PrintDuel.activation_options(s,host),"解放武装 · "+arm.card_name+" → 防区3"))
	var freed: UnitInstance = s.boards[0].defense_slots[2]
	assert(freed.card_data == arm and freed.current_ap == 6 and freed.current_dp == 6)
	assert(host.current_ap == 6 and host.current_dp == 4 and host.attached_arms.is_empty())
	assert(not host.immune_to_opponent_battle_spirit_effects() and not host.immune_to_opponent_magic_effects())
	assert(PrintDuel.activation_options(s,freed).is_empty() and PrintDuel.activation_options(s,host).is_empty())

func _shared() -> void:
	var s := _state()
	var a := _place(s,QIAN,0)
	var b := _place(s,KUN,1)
	var host := _place(s,"M1-08",2)
	var first := _choose(PrintDuel.activation_options(s,a),"驯火使者")
	var stale := _choose(PrintDuel.activation_options(s,b),"驯火使者")
	assert(s.queue_chain_effect(0,a.card_data,"field","结界",first,false,a))
	assert(s.used.has("soul_arm_0") and not s.used.has("soul_arm_1"))
	_finish(s,0)
	PrintDuel.resolve(stale)
	assert(host.current_ap == 8 and host.current_dp == 10 and host.attached_arms.size() == 1)
	assert(b in s.boards[0].face_up_units() and PrintDuel.activation_options(s,b).is_empty())
	s.hand[0] = [card(QIAN)]
	assert(PrintDuel.zone_activation_options(s,0,card(QIAN),"hand").is_empty())
	s.used.clear()
	s.current_turn += 2
	var next := _choose(PrintDuel.activation_options(s,b),"驯火使者")
	assert(s.queue_chain_effect(0,b.card_data,"field","结界",next,false,b))
	assert(s.leave_field(host,s.graveyard[0]))
	_finish(s,0)
	assert(s.used.has("soul_arm_0") and b in s.boards[0].face_up_units())

func _goddess(s: GameState) -> Dictionary:
	var c := card(GODDESS)
	s.hand[1] = [c]
	assert(PrintDuel.zone_activation_options(s,1,c,"hand").is_empty())
	s.destiny_sea[1] = [card("M11-49")]
	var opts := PrintDuel.zone_activation_options(s,1,c,"hand")
	return PrintDuel.resolve(_choose(opts,"防守区1"))

func _rewrite(id: String, release: bool) -> void:
	var s := _state()
	var host := _place(s,"M1-08",0)
	var source := host
	if release: PrintDuel.attach_arm(host,card(id),s)
	else: source = _place(s,id,1)
	var label := "解放武装" if release else "灵魂武装结界"
	var action := _choose(PrintDuel.activation_options(s,source),label)
	assert(s.queue_chain_effect(0,source.card_data,"field",label,action,false,source))
	var choices := _goddess(s)
	assert(choices.has("不改写"))
	PrintDuel.resolve(_choose(choices,"已起动的"+card(id).card_name))
	assert(s.player_hp[1] == 30 and s.effect_chain.items.size() == 1)
	_finish(s,0)
	assert(s.player_hp == [30,29] and s.used.has("soul_arm_0"))
	assert(source in s.boards[0].face_up_units() and host.attached_arms.size() == int(release))
	assert(PrintDuel.activation_options(s,source).is_empty())
	PrintDuel.FantasyEvents.end_turn(s)
	PrintDuel.resolve(_choose(PrintDuel.leave_trigger_options(s),"现在女神移回手牌"))
	assert(s.hand[1] == [card(GODDESS)])

func _before_activation() -> void:
	var s := _state()
	var u := _place(s,QIAN,0)
	var other := _place(s,KUN,1)
	s.hand[0] = [card(KUN)]
	assert(s.begin_priority_window(1))
	PrintDuel.resolve(_choose(_goddess(s),"玄武·乾的结界"))
	assert(not s.pass_response_priority(1))
	assert(PrintDuel.activation_options(s,other).is_empty())
	assert(PrintDuel.zone_activation_options(s,0,card(KUN),"hand").is_empty())
	s.pass_response_priority(0)
	assert(_choose(PrintDuel.activation_options(s,other),"灵魂武装结界").is_valid())
	PrintDuel.resolve(_choose(PrintDuel.activation_options(s,u),"神圣伤害"))
	assert(s.player_hp[1] == 29 and PrintDuel.activation_options(s,other).is_empty())

func _touch_summon(id: String) -> void:
	var s := set_state()
	s.mana_zone[0] = [WATER,WATER,FIRE,FIRE]
	s.hand[0] = [card(id)]
	arena._refresh_ui()
	await frame()
	await create_timer(0.45).timeout
	await press(arena.hand_container.get_child(0),true)
	await press(arena.p0_def_slots[1],true)
	assert(s.effect_chain.items.size() == 1)
	await both_pass()
	var u: UnitInstance = s.boards[0].defense_slots[1]
	assert(u and u.card_data == card(id) and u.current_ap == 6 and u.current_dp == 6)

func _boarding(s: GameState, vehicle: UnitInstance) -> Dictionary:
	var picks := {}
	var actions := PrintDuel.activation_options(s,vehicle)
	for label: String in actions:
		if label.begins_with("搭载战魂"): picks[label] = actions[label]
	return picks

func _vehicles() -> void:
	for p in 2:
		var s := _state()
		s.active_player_id = p
		var board := s.boards[p]
		var a := UnitInstance.new(card("M1-29"),p)
		var b := UnitInstance.new(card("M1-29"),p)
		assert(board.place_unit(a,ATK,0) and board.place_unit(b,ATK,1))
		assert(board.place_unit(UnitInstance.new(card("M1-27"),p),ATK,2))
		for i in 3:
			var rider := UnitInstance.new(card("G1-13"),p)
			rider.face_down = i == 2
			assert(board.place_unit(rider,DEF,i))
		assert(s.boards[1-p].place_unit(UnitInstance.new(card("G1-13"),1-p),DEF,0))
		var opts := _boarding(s,a)
		assert(opts.size() == 2)
		assert(s.queue_chain_effect(p,a.card_data,"field","搭载",_choose(opts,"防区2"),false,a))
		assert(a.mounted_spirits.is_empty())
		assert(not s.pass_response_priority(1-p))
		assert(_boarding(s,b).is_empty())
		assert(s.pass_response_priority(p))
		PrintDuel.resolve(s.pop_chain_effect().effect)
		s.finish_chain_resolution()
		assert(board.defense_slots[1] == null and board.defense_slots[0] and a.mounted_spirits == [card("G1-13")])
		assert(a.card_data.boarding_capacity > 1 and _boarding(s,a).is_empty())
		PrintDuel.resolve(_choose(opts,"防区1"))
		assert(s.queue_chain_effect(p,b.card_data,"field","搭载",_choose(_boarding(s,b),"防区1"),false,b))
		_finish(s,p)
		assert(b.mounted_spirits == [card("G1-13")] and a.mounted_spirits.size() == 1)
		assert(not s.used.has("soul_arm_%d" % p))
		board.defense_slots[2].face_down = false
		assert(_boarding(s,a).is_empty() and _boarding(s,b).is_empty())
		s.used.clear()
		s.current_turn += 2
		assert(s.queue_chain_effect(p,a.card_data,"field","搭载",_choose(_boarding(s,a),"防区3"),false,a))
		assert(s.leave_field(board.defense_slots[2],s.hand[p]))
		assert(board.place_unit(UnitInstance.new(card("G1-13"),p),DEF,2))
		_finish(s,p)
		assert(a.mounted_spirits.size() == 1 and _boarding(s,a).is_empty() and _boarding(s,b).size() == 1)

func _vehicle_rewrite() -> void:
	var s := _state()
	var a := _place(s,"M1-29",0)
	var b := _place(s,"M1-29",1)
	var rider := _place(s,"G1-13",2)
	assert(s.begin_priority_window(1))
	PrintDuel.resolve(_choose(_goddess(s),"搭载 · 攻区1"))
	s.pass_response_priority(1)
	s.pass_response_priority(0)
	PrintDuel.resolve(_choose(PrintDuel.activation_options(s,a),"神圣伤害"))
	assert(s.player_hp[1] == 29 and a.mounted_spirits.is_empty() and rider in s.boards[0].face_up_units())
	assert(PrintDuel.activation_options(s,a).is_empty())
	PrintDuel.resolve(_choose(_boarding(s,b),"攻区3"))
	assert(b.mounted_spirits == [rider.card_data] and a.mounted_spirits.is_empty())

func _touch_rewrite(vehicle: bool) -> void:
	var s := set_state()
	var a := _place(s,"M1-29" if vehicle else QIAN,0)
	var b := _place(s,"G1-13" if vehicle else KUN,1)
	s.mana_zone[0] = [WATER,WATER,FIRE,FIRE]
	s.hand[1] = [card(GODDESS)]
	s.destiny_sea[1] = [card("M11-49")]
	arena._refresh_ui()
	await frame()
	var label := "搭载战魂" if vehicle else "灵魂武装结界"
	var effect := _choose(PrintDuel.activation_options(s,a),label)
	assert(arena._queue_chain_callable(a.card_data,label,effect,0,"field",false,Callable(),a))
	await frame()
	await press(button(arena.get_node("InstantResponse"),"现在女神"),true)
	await press(button(arena,"防守区1"),true)
	await press(button(arena,"已起动的"+a.card_data.card_name),true)
	assert(s.has_priority(1) and s.effect_chain.items.size() == 1)
	await both_pass()
	assert(s.player_hp[1] == 29 and s.boards[1].defense_slots[0].card_data == card(GODDESS))
	assert(a in s.boards[0].face_up_units() and b.attached_arms.is_empty())
	assert(b in s.boards[0].face_up_units() and a.mounted_spirits.is_empty())
	assert(PrintDuel.activation_options(s,a).is_empty())
