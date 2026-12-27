extends "res://tests/test_feedback_ui.gd"

func run() -> void:
	CardDatabase.initialize()
	arena = load("res://scenes/DuelArena.tscn").instantiate()
	root.add_child(arena)
	TurnSteps.keep_opening(arena)
	await frame()
	_damage_sources()
	_reveal_once()
	_blocked_and_ai()
	for p in 2:
		await _player_choices(p)
	await _ai_attacks()
	arena.queue_free()
	await frame()
	print("PASS M11-80 optional reveal, exact copy, both players and zones, entry and 840.3")
	quit()

func _sea(p: int = 0) -> GameState:
	var s := set_state()
	s.active_player_id = 1-p
	s.extra_deck[p] = [card("M11-80")]
	assert(PrintDuel.activate_destiny_sea(s,p))
	s.destiny_sea[p] = [card("M14-39")]
	s.deck[p] = [card("M1-01"),card("M1-07"),card("M1-20")]
	return s

func _answer(s: GameState, prefix: String) -> void:
	var options := PrintDuel.leave_trigger_options(s)
	for label: String in options:
		if label.begins_with(prefix):
			PrintDuel.resolve(options[label])
			return
	assert(false,"missing option "+prefix)

func _damage_sources() -> void:
	var s := _sea()
	s.apply_damage_to_player(0,1,false,0)
	s.apply_damage_to_player(0,1)
	s.apply_damage_to_player(0,0,false,1)
	s.used["prevent_player_dmg0"] = true
	s.apply_damage_to_player(0,1,false,1)
	s.used.clear()
	assert(s.pending_leave_triggers.is_empty() and s.destiny_sea[0].size() == 1)
	for p in 2:
		s.active_player_id = p
		s.hand[p] = [card("M1-98")]
		s.mana_zone[p] = [Enums.Element.FIRE,Enums.Element.FIRE]
		assert(PrintDuel.cast(s,p,card("M1-98"),null,0))
		assert(s.pending_leave_triggers.size() == p and s.boards[0].face_up_units().is_empty())
	_answer(s,"否")
	s.apply_damage_to_player(0,1,false,1)
	s.apply_damage_to_player(0,2,false,1)
	assert(s.pending_leave_triggers.size() == 2)
	_answer(s,"是")
	assert(s.pending_leave_triggers[0].kind == "sea_place" and s.pending_leave_triggers[1].kind == "sea")
	_answer(s,"放置")
	assert(PrintDuel.leave_trigger_options(s).is_empty()) # 第二次伤害时已无牌可翻。
	PrintDuel.resolve_ai_leave_triggers(s,1)
	assert(s.hand[0].size() == 2 and s.pending_leave_triggers.is_empty())
	s = _sea()
	s.apply_damage_to_player(0,30,false,1)
	assert(s.is_game_over and s.pending_leave_triggers.is_empty())
	s = _sea()
	s.destiny_sea[0].clear()
	s.apply_damage_to_player(0,1,false,1)
	assert(s.pending_leave_triggers.is_empty())

func _reveal_once() -> void:
	var s := _sea()
	s.destiny_sea[0] = [card("M13-20"),card("M13-27"),card("M13-20")]
	var original := s.destiny_sea[0].duplicate()
	seed(840)
	var expected := randi()
	seed(840)
	s.apply_damage_to_player(0,3,false,1)
	var options := PrintDuel.leave_trigger_options(s)
	assert(options.size() == 2 and s.pending_leave_triggers[0].card == card("M11-80"))
	_answer(s,"否")
	PrintDuel.resolve(options.values()[0]) # 已拒绝的旧回调无效。
	assert(randi() == expected and s.destiny_sea[0] == original and s.pending_leave_triggers.is_empty())
	var seen := {}
	for i in 32:
		s = _sea()
		s.destiny_sea[0] = original.duplicate()
		s.apply_damage_to_player(0,1,false,1)
		var yes: Callable = PrintDuel.leave_trigger_options(s).values()[0]
		PrintDuel.resolve(yes)
		var event: Dictionary = s.pending_leave_triggers[0]
		var slots := PrintDuel.leave_trigger_options(s)
		PrintDuel.resolve(yes)
		assert(is_same(s.pending_leave_triggers[0],event) and slots.size() == 6)
		assert(slots.keys() == PrintDuel.leave_trigger_options(s).keys())
		assert(s.destiny_sea[0] == original and s.boards[0].face_up_units().is_empty())
		seen[event.index] = true
		for label: String in slots: assert(event.card.card_name in label)
		var rest := original.duplicate()
		rest.remove_at(event.index)
		PrintDuel.resolve(slots.values()[0])
		PrintDuel.resolve(slots.values()[1])
		assert(s.boards[0].face_up_units().size() == 1 and s.destiny_sea[0] == rest)
	assert(seen.size() == 3)

func _blocked_and_ai() -> void:
	var s := _sea()
	for zone: Enums.ZoneType in [ATK,DEF]:
		for slot in 3:
			if zone == ATK and slot == 1: continue
			assert(s.boards[0].place_unit(UnitInstance.new(card("M1-07"),0,slot,zone),zone,slot))
	s.apply_damage_to_player(0,1,false,1)
	_answer(s,"是")
	var slots := PrintDuel.leave_trigger_options(s)
	assert(slots.size() == 1 and "攻击区2" in slots.keys()[0] and s.destiny_sea[0].size() == 1)
	assert(s.boards[0].place_unit(UnitInstance.new(card("M1-07"),0,1,ATK),ATK,1))
	PrintDuel.resolve(slots.values()[0])
	assert(s.pending_leave_triggers.is_empty() and s.destiny_sea[0].size() == 1)
	s.apply_damage_to_player(0,1,false,1)
	PrintDuel.resolve_ai_leave_triggers(s,1)
	assert(s.destiny_sea[0].size() == 1 and s.pending_leave_triggers.is_empty() and s.hand[0].is_empty())
	# 即便另一张能进场，翻到场上唯一冲突的战魂也不能重抽。
	s = _sea()
	assert(s.boards[0].place_unit(UnitInstance.new(card("M14-39"),0,0,ATK),ATK,0))
	var pool := [card("M14-39"),card("M13-20")]
	seed(8403)
	var blocked: int = [0,1].pick_random()
	seed(8403)
	if blocked == 1: pool.reverse()
	s.destiny_sea[0] = pool.duplicate()
	s.apply_damage_to_player(0,1,false,1)
	_answer(s,"是")
	assert(s.pending_leave_triggers[0].card == card("M14-39") and PrintDuel.leave_trigger_options(s).is_empty())
	PrintDuel.resolve_ai_leave_triggers(s,1)
	assert(s.destiny_sea[0] == pool and s.hand[0].is_empty() and s.boards[0].face_up_units().size() == 1)
	s = _sea(1)
	s.destiny_sea[1] = [card("M11-23")]
	s.mana_zone[1] = [Enums.Element.WIND,Enums.Element.WIND]
	s.hand[0] = [card("M1-01")]
	s.apply_damage_to_player(1,1,false,0)
	PrintDuel.resolve_ai_leave_trigger(s)
	PrintDuel.resolve_ai_leave_trigger(s)
	assert(s.destiny_sea[1].is_empty() and "抽1张并随机将对方1张手牌放回卡组底" in PrintDuel.leave_trigger_options(s))
	PrintDuel.resolve_ai_leave_triggers(s,0)
	assert(s.hand[1].size() == 1 and s.pending_leave_triggers.is_empty())

func _player_choices(p: int) -> void:
	var s := _sea(p)
	var attacker := UnitInstance.new(card("M1-07"),1-p,0,ATK)
	attacker.entered_turn = 1
	assert(s.boards[1-p].place_unit(attacker,ATK,0))
	if p == 1:
		# 前一项由场景自动结算，也不能替关闭自动对手的 P1 选择生命之泉。
		s.pending_leave_triggers.append({"kind":"unit","owner_id":1,"card":card("M1-36")})
	var report := CombatResolver.resolve_combat(s,attacker,Enums.TargetType.PLAYER,0)
	assert(report.success and s.player_hp[p] < 30)
	arena._refresh_ui()
	await frame()
	assert(arena.effect_choice_open and s.pending_leave_triggers[0].kind == "sea")
	if p == 1:
		assert(s.hand[p].size() == 1)
		s.hand[p].clear()
	await press(button(arena,"否 · 保留盖放"),p == 1)
	assert(s.destiny_sea[p].size() == 1 and s.pending_leave_triggers.is_empty() and not arena.effect_choice_open)
	if p == 1:
		assert(s.boards[p].place_unit(UnitInstance.new(card("M1-07"),p,0,DEF),DEF,0))
	PrintDuel.resolve(PrintDuel.damage_options(s,1-p,2,true,false,false).values()[0])
	arena._refresh_ui()
	await frame()
	await press(button(arena,"是 · 随机翻开"),p == 0)
	assert(s.boards[p].face_up_units().size() == p and s.hand[p].is_empty() and s.destiny_sea[p].size() == 1)
	var target := button(arena,"攻击区3" if p == 0 else "防守区2")
	assert(s.pending_leave_triggers[0].card == card("M14-39"))
	assert(target.get_parent().find_children("*","Button",false,false).size() == 6-p)
	assert(target.get_index() == (2 if p == 0 else 4))
	assert(target.get_parent().get_parent().get_global_rect().encloses(target.get_global_rect()))
	await press(target,p == 0)
	var unit: UnitInstance = s.boards[p].attack_slots[2] if p == 0 else s.boards[p].defense_slots[1]
	assert(unit and unit.card_data == card("M14-39") and not unit.face_down and unit.entered_turn == s.current_turn)
	assert(s.hand[p].is_empty() and s.destiny_sea[p].is_empty() and s.pending_leave_triggers[0].kind == "unit_enter")
	await press(button(arena,"进入战区 · 抽2张"),p == 1)
	assert(s.hand[p].size() == 2 and s.pending_leave_triggers.is_empty() and not arena.effect_choice_open)
	print("PASS P%d combat decline, effect accept, manual placement and draw" % p)

func _ai_attacks() -> void:
	var s := _sea()
	s.deck[1] = [card("M1-07")]
	arena.ai_opponent_toggle.button_pressed = true
	var attacker := UnitInstance.new(card("M1-07"),1,0,ATK)
	attacker.entered_turn = 1
	assert(s.boards[1].place_unit(attacker,ATK,0))
	arena._run_ai_turn(1)
	var picked := false
	for i in 900:
		if not arena.ai_busy: break
		await process_frame
		var picker := arena.get_node_or_null("EffectPicker")
		if picker and not picker.is_queued_for_deletion() and not picked:
			assert(arena.has_node("AITurnBlocker") and s.player_hp[0] < 30)
			await press(button(picker,"是 · 随机翻开"),true)
			assert(s.destiny_sea[0].size() == 1 and s.boards[0].face_up_units().is_empty())
			await press(button(arena,"防守区3"),true)
			assert(s.boards[0].defense_slots[2].card_data == card("M14-39"))
			await press(button(arena,"进入战区 · 抽2张"),true)
			picked = true
			continue
		var panel := arena.get_node_or_null("InstantResponse") as Control
		if panel and panel.visible and not panel.is_queued_for_deletion() and s.has_priority(0):
			await press(button(panel,"让过优先权"))
	await frame()
	assert(picked and not arena.ai_busy and not arena.has_node("AITurnBlocker"))
	assert(s.active_player_id == 0 and s.pending_leave_triggers.is_empty() and not s.is_game_over)
	print("PASS human touch choices during an AI attack, including return to the next turn")
