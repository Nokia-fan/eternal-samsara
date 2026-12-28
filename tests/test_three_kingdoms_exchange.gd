extends "res://tests/test_feedback_ui.gd"

const Responses := preload("res://core/PrintResponse.gd")
const SUN := "P3-S09"
const ZUO := "SP-113"
const ZHU := "P1-103"
const WATER := Enums.Element.WATER
const WIND := Enums.Element.WIND

func run() -> void:
	CardDatabase.initialize()
	GameSettings.set_val("auto_pass_empty",false,false)
	for p in 2:
		_multiple(p)
		_zuo(p)
		_attached_axe(p)
		_reserved_water(p)
		_search(p)
	_restrictions()
	_same_source()
	arena = load("res://scenes/DuelArena.tscn").instantiate()
	root.add_child(arena)
	TurnSteps.keep_opening(arena)
	await frame()
	await _ui_search()
	await _ui_zuo()
	await _ui_hand_stone()
	await _ui_priority()
	arena.queue_free()
	await frame()
	print("PASS 三国进场与孙尚香、左慈替换")
	quit()

func _state(p: int) -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.active_player_id = p
	s.current_phase = Enums.Phase.ACTION
	s.current_turn = 3
	for _i in 6: s.deck[p].append(card("M1-07"))
	return s

func _choose(opts: Dictionary, part: String) -> Callable:
	for label: String in opts:
		if part in label: return opts[label]
	assert(false,"未找到 %s，现有 %s" % [part,opts.keys()])
	return Callable()

func _place(s: GameState, p: int, id: String, hidden: bool = false) -> void:
	var c := card(id)
	s.hand[p].append(c)
	var choices := PrintDuel.placement_options(s,p,c,s.hand[p],hidden)
	assert(not choices.is_empty())
	PrintDuel.resolve(choices.values()[0])

func _multiple(p: int) -> void:
	var s := _state(p)
	var sun := card(SUN)
	var original := card("M1-07")
	s.hand[p] = [sun]
	s.graveyard[p] = [sun]
	s.extra_deck[p] = [card("MS-WATER")]
	assert(s.place_extra_mana_stone(p,card("MS-WATER")))
	s.add_stone(p,original)
	s.add_stone(p,card("P1-36"))
	var serial := s.stone_id(p,0)
	_place(s,p,"P3-S14")
	var opts := PrintDuel.leave_trigger_options(s)
	assert(opts.size() == 5 and "法力石3" not in str(opts.keys()))
	var first := _choose(opts,"手牌孙尚香替换法力石1")
	PrintDuel.resolve(first)
	PrintDuel.resolve(first)
	assert(s.stone_id(p,0) == serial and s.stones[p][0] == sun)
	assert(s.hand[p] == [original] and s.graveyard[p] == [sun] and s.removed[p] == [card("MS-WATER")])
	assert(s.extra_deck[p].is_empty() and s.deck[p].size() == 5)
	opts = PrintDuel.leave_trigger_options(s)
	assert(opts.size() == 2 and "法力石1" not in str(opts.keys()))
	PrintDuel.resolve(_choose(opts,"墓地孙尚香替换法力石2"))
	assert(s.pending_leave_triggers.is_empty() and s.stones[p] == [sun,sun,card("P1-36")])
	assert(s.graveyard[p] == [original] and s.hand[p] == [original,original] and s.deck[p].size() == 4)
	assert(s.mana_zone[p].size() == 3 and s.mana_count(p,WIND) == 2 and s.mana_count(p,WATER) == 3)
	assert(s.has_placed_mana_this_turn and not s.spirit_used(p))
	s.hand[p].append(sun)
	s.add_stone(p,original)
	_place(s,p,"P3-S33")
	PrintDuel.resolve(_choose(PrintDuel.leave_trigger_options(s),"手牌孙尚香替换法力石4"))
	assert(s.deck[p].size() == 3 and s.stones[p].count(sun) == 3 and s.hand[p].size() == 4)
	print("PASS P%d 同次进场两张分别替换，第三张同回合再发动" % p)

func _search(p: int) -> void:
	var s := _state(p)
	s.add_stone(p,card("MS-WATER"))
	s.deck[p].push_front(card(SUN))
	_place(s,p,ZHU)
	assert(s.pending_leave_triggers.front().kind == "unit_enter")
	var results := PrintDuel.resolve(_choose(PrintDuel.leave_trigger_options(s),"检视牌库顶 8 张"))
	PrintDuel.resolve(_choose(results,SUN))
	assert(s.hand[p] == [card(SUN)] and s.stones[p] == [card("MS-WATER")])
	PrintDuel.resolve(_choose(PrintDuel.leave_trigger_options(s),"不发动"))
	assert(s.hand[p] == [card(SUN)] and s.stones[p] == [card("MS-WATER")] and s.pending_leave_triggers.is_empty())
	_place(s,p,"P3-S14")
	PrintDuel.resolve_ai_leave_trigger(s)
	assert(s.stones[p] == [card(SUN)] and s.hand[p] == [card("M1-07")] and not s.has_placed_mana_this_turn)
	assert(s.removed[p] == [card("MS-WATER")] and s.graveyard[p].is_empty())

func _field_zuo(s: GameState, p: int) -> UnitInstance:
	var u := UnitInstance.new(card(ZUO),p,0,DEF)
	assert(s.boards[p].place_unit(u,DEF,0))
	s.add_stone(p,card("MS-LIGHT"))
	s.add_stone(p,card("MS-LIGHT"))
	s.add_stone(p,card("MS-WATER"))
	return u

func _zuo(p: int) -> void:
	var s := _state(p)
	var u := _field_zuo(s,p)
	s.hand[p] = [card(ZUO),card("P3-S22"),card("M1-07"),card("P3-S14")]
	assert(PrintDuel.activation_options(s,u).is_empty())
	s.add_stone(p,card("MS-EARTH"))
	u.attacks_performed_this_turn = 1
	u.take_damage(1)
	var opts := PrintDuel.activation_options(s,u)
	assert(opts.size() == 2)
	var face := _choose(opts,"左慈替换为")
	assert(EffectChain.is_immediate_rule(face))
	PrintDuel.resolve(face)
	assert(u == s.boards[p].defense_slots[0] and u.card_data == card("P3-S14") and not u.face_down)
	assert(u.current_dp == u.max_dp-1 and u.attacks_performed_this_turn == 1 and not s.spirit_used(p))
	assert(s.hand[p].count(card(ZUO)) == 2 and not s.boards[p].allows_unit(card(ZUO)))
	assert(PrintDuel.placement_options(s,p,card(ZUO),s.hand[p]).is_empty())
	assert(not PrintDuel.deploy(s,p,card(ZUO),ATK,0))
	TurnSteps.end_turn(s)
	assert(s.boards[p].allows_unit(card(ZUO)))
	var r := _state(1-p)
	var other := _field_zuo(r,p)
	r.add_stone(p,card("MS-WATER"))
	other.take_damage(2)
	r.hand[p] = [card("P3-S14"),card(SUN)]
	assert(r.begin_priority_window(1-p))
	r.pass_response_priority(1-p)
	var actions := Responses.activated_effect_options(r,p)
	assert(not actions.is_empty())
	var hidden := _choose(actions[0].options,"盖放")
	PrintDuel.resolve(hidden)
	assert(other.face_down and other.current_dp == other.max_dp and other.entered_turn == r.current_turn)
	assert(r.has_priority(p) and r.effect_chain.consecutive_passes == 0 and r.effect_chain.items.is_empty())
	assert(r.pending_leave_triggers.is_empty() and r.hand[p] == [card(SUN),card(ZUO)])
	PrintDuel.Ambush.reveal(r,other)
	assert(r.pending_leave_triggers.size() == 1 and r.pending_leave_triggers[0].kind == "flip")
	print("PASS P%d 左慈正面、埋伏、战斗状态、同回合封锁与对方回合优先权" % p)

func _restrictions() -> void:
	var s := _state(0)
	s.hand[0] = [card(SUN)]
	s.add_stone(0,card("MS-FIRE"))
	_place(s,1,"P3-S14")
	_place(s,0,"P3-S33",true)
	_place(s,0,"M1-09")
	assert(s.pending_leave_triggers.is_empty())
	_place(s,0,"P3-S14")
	assert(PrintDuel.leave_trigger_options(s).is_empty())
	PrintDuel.resolve_ai_leave_trigger(s)
	s.add_stone(0,card("MS-WATER"))
	_place(s,0,"P1-21")
	var stale := _choose(PrintDuel.leave_trigger_options(s),"法力石1")
	s.take_stone(0,0)
	PrintDuel.resolve(stale)
	assert(s.stones[0] == [card("MS-WATER")] and s.hand[0] == [card(SUN)] and s.deck[0].size() == 6)
	var r := _state(0)
	r.add_stone(0,card(SUN))
	r.add_stone(0,card("MS-EARTH"))
	var cost := CardData.new()
	cost.total_cost = 2
	cost.element_cost = {WIND:1,WATER:1}
	assert(not r.meets_mana(0,cost))
	cost.element_cost = {WIND:1}
	assert(r.meets_mana(0,cost))
	r.add_stone(0,card("MS-WATER"))
	cost.element_cost = {WIND:1,WATER:1}
	assert(r.meets_mana(0,cost))

func _ui_search() -> void:
	var s := set_state()
	s.extra_deck[0] = [card("MS-WATER")]
	assert(s.place_extra_mana_stone(0,card("MS-WATER")))
	s.hand[0] = [card(ZHU)]
	s.deck[0] = [card(SUN),card("M1-07")]
	arena._refresh_ui()
	await frame()
	await create_timer(0.45).timeout
	await press(arena.hand_container.get_child(0),true)
	await press(arena.p0_def_slots[1],true)
	assert(s.effect_chain.items.size() == 1)
	await both_pass()
	await press(button(arena,"检视牌库顶 8 张"))
	await press(button(arena,SUN),true)
	assert(s.hand[0] == [card(SUN)] and s.stones[0] == [card("MS-WATER")])
	await press(button(arena,"手牌孙尚香替换法力石1"),true)
	assert(s.stones[0] == [card(SUN)] and s.hand[0] == [card("M1-07")] and s.removed[0] == [card("MS-WATER")])
	assert(s.pending_leave_triggers.is_empty() and not arena.effect_choice_open and not s.effect_chain.is_resolving)
	print("PASS 实际触屏部署朱然，检索后替换额外水石抽牌")

func _ui_zuo() -> void:
	var s := set_state()
	var u := _field_zuo(s,0)
	s.add_stone(0,card("MS-EARTH"))
	s.hand[0] = [card(ZHU)]
	s.deck[0] = [card(SUN),card("M1-07")]
	arena._refresh_ui()
	await frame()
	await press(arena.p0_def_slots[0])
	await press(button(arena.activation_panel,"左慈替换为"),true)
	assert(u.card_data == card(ZHU) and s.hand[0] == [card(ZUO)])
	await press(button(arena,"检视牌库顶 8 张"))
	await press(button(arena,SUN))
	var pick := button(arena,"手牌孙尚香替换法力石4")
	var scroll := pick.get_parent().get_parent() as ScrollContainer
	scroll.ensure_control_visible(pick)
	await frame()
	await press(pick,true)
	assert(s.stones[0][3] == card(SUN) and s.removed[0] == [card("MS-EARTH")])
	assert(s.hand[0] == [card(ZUO),card("M1-07")])
	assert(not arena.effect_choice_open and not s.effect_chain.is_open and s.pending_leave_triggers.is_empty())
	print("PASS 实际左慈替换朱然，进场检索孙尚香再替换")

func _ui_priority() -> void:
	GameSettings.set_val("auto_pass_empty",true,false)
	var s := set_state()
	var u := _field_zuo(s,1)
	s.add_stone(1,card("MS-EARTH"))
	s.hand[1] = [card("P3-S14")]
	arena._refresh_ui()
	arena._response_window("行动响应")
	await frame()
	assert(s.has_priority(1) and s.effect_chain.consecutive_passes == 1)
	await press(button(arena.get_node("InstantResponse"),"左慈"),true)
	await press(button(arena,"盖放倾奇者"),true)
	await frame()
	assert(u.face_down and s.hand[1] == [card(ZUO)])
	assert(s.pending_leave_triggers.is_empty() and s.effect_chain.items.is_empty())
	assert("黄月英" not in arena.log_text.get_parsed_text())
	assert(not arena.response_window_running and not arena.effect_choice_open)
	print("PASS 对手自动让过后第二座位可用左慈，盖放不泄露手牌")

func _same_source() -> void:
	# 同名实体共享 CardData，不用字典或回合标记去重。墓地的副本换掉额外石也要移出原石。
	for from_hand: bool in [false,true]:
		var s := _state(0)
		s.extra_deck[0] = [card("MS-WATER")]
		assert(s.place_extra_mana_stone(0,card("MS-WATER")))
		s.add_stone(0,card("M1-09"))
		var source := s.hand[0] if from_hand else s.graveyard[0]
		source.append_array([card(SUN),card(SUN)])
		_place(s,0,"P3-S14")
		for i in 2:
			var opts := PrintDuel.leave_trigger_options(s)
			assert(opts.size() == 3-i)
			PrintDuel.resolve(_choose(opts,"替换法力石%d" % (1+i)))
		assert(s.stones[0] == [card(SUN),card(SUN)] and s.removed[0] == [card("MS-WATER")])
		assert(source.count(card("M1-09")) == 1 and card("MS-WATER") not in source)
		assert(s.deck[0].size() == 4 and s.hand[0].count(card("M1-07")) == 2)
		assert(s.pending_leave_triggers.is_empty() and s.mana_zone[0].size() == 2)
		s.add_stone(0,card("MS-EARTH"))
		s.add_stone(0,card("MS-EARTH"))
		assert(s.meets_mana(0,card("P3-S14")) and s.mana_count(0,WIND) == 2)
		s.extra_deck[0] = [card("P3-S31")]
		assert(not PrintDuel.Ambush.flip_options(s,{"owner_id":0,"card":card("P3-S14")}).is_empty())
	print("PASS 手牌或墓地两张同名副本、额外石移出、两点水风法力与黄月英门槛")

func _ui_hand_stone() -> void:
	# 从手牌实际下费并经过双方让过，再由朱然进场。用不同卡名区分原卡和替换后抽到的牌。
	for from_hand: bool in [true,false]:
		var s := set_state()
		var tai := card("P1-21")
		var sun := card(SUN)
		var drawn := card("M1-07")
		s.hand[0] = [tai,card(ZHU)]
		if from_hand: s.hand[0].append(sun)
		else: s.graveyard[0].append(sun)
		s.deck[0] = [drawn]
		arena._refresh_ui()
		await frame()
		await create_timer(0.45).timeout
		await press(arena.hand_container.get_child(0),true)
		await press(arena.btn_hand_to_mana,true)
		assert(s.effect_chain.items.size() == 1 and s.stones[0].is_empty())
		await both_pass()
		assert(s.stones[0] == [tai] and tai not in s.hand[0] and s.pending_leave_triggers.is_empty())
		await create_timer(0.45).timeout
		await press(arena.hand_container.get_child(0),true)
		await press(arena.p0_def_slots[1],true)
		await both_pass()
		await press(button(arena,"不发动 · 灵石进场"))
		var origin := "手牌" if from_hand else "墓地"
		await press(button(arena,origin+"孙尚香替换法力石1"),true)
		assert(s.stones[0] == [sun] and s.mana_zone[0] == [WATER])
		assert(s.hand[0] == ([tai,drawn] if from_hand else [drawn]))
		assert(s.graveyard[0] == ([] if from_hand else [tai]))
		assert(s.removed[0].is_empty() and s.deck[0].is_empty() and not s.is_game_over)
		assert(s.has_placed_mana_this_turn and not s.can_place_mana(0))
		assert(s.pending_leave_triggers.is_empty() and not arena.effect_choice_open)
		print("PASS 太史慈手牌下费，朱然进场，孙尚香从%s来，太史慈移回%s并抽1张" % [origin,origin])

func _attached_axe(p: int) -> void:
	var s := _state(p)
	var host := _field_zuo(s,p)
	s.add_stone(p,card("MS-FIRE"))
	s.hand[p] = [card(ZHU)]
	var axe := UnitInstance.new(card("QX-47"),p,0,ATK)
	assert(s.boards[p].place_unit(axe,ATK,0))
	PrintDuel.resolve(_choose(PrintDuel.activation_options(s,axe),"灵魂武装结界"))
	assert(host.attached_arms.size() == 1)
	s.current_turn += 2
	s.used.clear()
	var opts := PrintDuel.activation_options(s,host)
	assert(EffectChain.is_immediate_rule(_choose(opts,"左慈替换为")))
	var release := _choose(opts,"解放武装 · 狂暴之斧 → 攻区1")
	assert(not EffectChain.is_immediate_rule(release))
	PrintDuel.resolve(release)
	assert(host.attached_arms.is_empty() and host.card_data.id == ZUO)
	assert(s.boards[p].attack_slots[0].card_data == card("QX-47"))
	print("PASS P%d 左慈保留规则替换和武装解放" % p)

func _reserved_water(p: int) -> void:
	# 单独验证门槛算法。昊融为西游限定，正常构筑不混入孙尚香。
	for last: String in ["MS-EARTH","MS-WIND","MS-WATER"]:
		var s := _state(p)
		for id: String in ["GG2015-06",SUN,"MS-WATER",last]: s.add_stone(p,card(id))
		s.pending_leave_triggers.clear()
		assert(s.boards[p].place_unit(UnitInstance.new(card(ZHU),p,0,DEF),DEF,0))
		var opts := PrintDuel.stone_options(s,p,0)
		assert(opts.is_empty() == (last == "MS-EARTH"))
	print("PASS P%d 风2水2必须占四个不同的法力来源" % p)
