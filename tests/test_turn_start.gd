extends SceneTree

const ATK := Enums.ZoneType.ATTACK_ZONE

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	GameSettings.set_val("auto_pass_empty", false, false)
	CardDatabase.initialize()
	_check_turn_triggers()
	_check_timed_rules()
	_check_order()
	_check_instance_lifetime()
	print("PASS turn start timing, forced returns, priority by side and effect order")
	set_meta("auto_rival",true)
	var arena := load("res://scenes/DuelArena.tscn").instantiate() as DuelArena
	root.add_child(arena)
	TurnSteps.keep_opening(arena)
	arena.ai_opponent_toggle.button_pressed = false
	arena._refresh_ui()
	await process_frame
	await _check_order_ui(arena)
	await _check_handoff(arena)
	arena.queue_free()
	await process_frame
	print("PASS player and AI ordering, declined and successful use choices")
	quit()

func _card(id: String) -> CardData:
	var card := CardDatabase.get_card(id)
	assert(card != null,id)
	return card

func _state(active: int = 0) -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.current_turn = 3 if active == 0 else 2
	s.active_player_id = active
	for p in 2:
		s.deck[p] = [_card("M1-07"),_card("M1-08"),_card("M1-09"),_card("M1-10")]
	return s

func _unit(s: GameState,p: int,id: String) -> UnitInstance:
	var u := UnitInstance.new(_card(id),p,0,ATK)
	assert(s.boards[p].place_unit(u,ATK,0))
	return u

func _check_turn_triggers() -> void:
	var s := _state()
	_unit(s,1,"M1-52")
	s.stones[0] = [_card("M8-30")]
	var original := s.deck[0].duplicate()
	s.start_turn()
	assert(s.turn_start_order_player() == 0 and s.hand[1].is_empty())
	PrintDuel.resolve(s.turn_start_options()["先结算 P1 的效果"])
	assert(s.hand[1].has(_card("M1-52")) and s.boards[1].attack_slots[0] == null)
	assert(not s.has_priority(0) and not s.begin_priority_window(1))
	s.pass_response_priority(0)
	var order := PrintDuel.resolve(s.turn_start_options().values()[0])
	var second := PrintDuel.resolve(order.values()[2])
	PrintDuel.resolve(second.values()[1])
	assert(s.has_priority(0) and s.hand[0].is_empty())
	TurnSteps.pass_start(s)
	assert(s.has_priority(0) and s.current_phase == Enums.Phase.ACTION)
	assert(s.deck[0] == [original[1],original[0],original[3]])

	assert(s.hand[0] == [original[2]])
	s = _state(1)
	s.deck[1].clear()
	s.graveyard[1].append(_card("M4-92"))
	s.mana_zone[1] = [5,5,5]
	s.start_turn()
	assert(s.pending_turn_start.size() == 1)
	BattleAI.resolve_turn_start_effect(s)
	assert(s.graveyard[1].is_empty() and s.has_priority(1))

	TurnSteps.pass_start(s)
	assert(s.hand[1] == [_card("M4-92")] and not s.is_game_over)
	s = _state()
	s.current_phase = Enums.Phase.ACTION
	s.mana_zone[0] = [5,0,0]
	var rose := _card("M1-140")
	s.hand[0] = [rose]
	PrintDuel.resolve(PrintDuel.player_choices(s,0,rose,null).values()[0])
	assert(s.boards[0].magic_slots[0] == rose and s.hand[0].is_empty())
	s.player_hp[0] = 25
	s.start_turn()
	BattleAI.resolve_turn_start_effect(s)
	assert(s.player_hp[0] == 27 and s.player_hp[1] == 28 and s.has_priority(0))

	TurnSteps.pass_start(s)
	s.player_hp[1] = 1
	TurnSteps.end_turn(s)

	TurnSteps.pass_start(s)
	TurnSteps.end_turn(s)
	BattleAI.resolve_turn_start_effect(s)
	assert(s.is_game_over and s.winner_id == 0 and s.hand[0].size() == 1 and not s.has_priority(0))

func _click(arena: DuelArena,part: String) -> void:
	await process_frame
	await process_frame
	var panel := arena.get_node_or_null("InstantResponse")
	var scope: Node = panel if panel and panel.is_visible_in_tree() else arena.get_child(-1)
	for button: Button in scope.find_children("*","Button",true,false):
		if not button.is_visible_in_tree() or (part not in button.text and part != button.tooltip_text): continue
		for scroll: ScrollContainer in arena.find_children("*","ScrollContainer",true,false):
			if scroll.is_ancestor_of(button):
				scroll.ensure_control_visible(button)
				await process_frame
		var pos := button.get_global_rect().get_center()
		assert(root.get_visible_rect().has_point(pos),part)
		for pressed in [true,false]:
			var event := InputEventMouseButton.new()
			event.position = pos
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = pressed
			root.push_input(event,true)
		await process_frame
		await process_frame
		return
	assert(false,"Missing button: "+part)

func _check_timed_rules() -> void:
	var s := _state()
	s.mana_zone[1] = [4,5,5]
	s.hand[1] = [_card("M7-56")]
	s.graveyard[1] = [_card("M1-96")]
	s.start_turn()
	assert(not s.has_priority(0) and s.pending_turn_start.size() == 1)
	BattleAI.resolve_turn_start_effect(s)
	assert(s.boards[1].has_unit_named(_card("M7-56").card_name) and s.removed[1] == [_card("M1-96")])
	TurnSteps.pass_start(s)
	assert(s.has_priority(0) and not s.spirit_used(1) and s.hand[0] == [_card("M1-07")])

	s = _state()
	s.mana_zone[0] = [1,1]
	s.hand[0] = [_card("M8-92")]
	s.graveyard[0] = [_card("M7-65")]
	s.start_turn()
	assert(s.has_priority(0) and s.pending_turn_start.is_empty())

	TurnSteps.pass_start(s)
	var host := _unit(s,0,"M8-63")
	TurnSteps.end_turn(s)
	assert(s.pending_turn_start.size() == 2)
	BattleAI.resolve_turn_start_effect(s)
	assert(s.boards[0].shield_targets[0] == host and s.boards[0].magic_slots[0] == _card("M7-65"))
	assert(s.has_priority(1) and s.pending_turn_start.is_empty() and _card("M8-92") in s.hand[0])
	s.boards[0].remove_magic(0)

	TurnSteps.pass_start(s)
	TurnSteps.end_turn(s)
	BattleAI.resolve_turn_start_effect(s)
	assert(s.boards[0].magic_slots[0] == _card("M8-92") and _card("M8-92") not in s.hand[0])

	s = _state()
	s.extra_deck[0] = [_card("M10-99"),_card("M10-90"),_card("M10-91"),_card("M10-90")]
	s.start_turn()
	BattleAI.resolve_turn_start_effect(s)
	assert(s.extra_deck[0] == [_card("M10-99"),_card("M10-90")])
	assert(s.boards[0].magic_count() == 2 and s.has_priority(0))

	for existing in 4:
		s = _state()
		for i in 3: assert(s.boards[0].add_magic(_card("S11-C07")))
		s.extra_deck[0] = [_card("M10-99")]
		for id: String in ["M10-90","M10-91","M11-76","M12-77"]:
			if s.boards[0].magic_count() < 3+existing: assert(s.boards[0].add_magic(_card(id)))
			else: s.extra_deck[0].append(_card(id))
		s.start_turn()
		BattleAI.resolve_turn_start_effect(s)
		assert(s.boards[0].magic_count() == 6 and s.extra_deck[0].size() == 2)
		assert(s.pending_turn_start.is_empty() and s.has_priority(0))

	s = _state()
	s.mana_zone[0] = [4,6]
	s.graveyard[0] = [_card("M13-39")]
	s.hand[0] = [_card("M13-38")]
	s.start_turn()
	BattleAI.resolve_turn_start_effect(s)
	TurnSteps.pass_start(s)
	assert(s.has_priority(0) and s.hand[0] == [_card("M13-38"),_card("M1-07"),_card("M1-08")])
	assert(s.graveyard[0].is_empty() and s.boards[0].has_unit_named(_card("M13-39").card_name))

	assert(s.hand[0].size() == 3)

	s = _state()
	s.mana_zone[0] = [1,1,6]
	s.hand[0] = [_card("M14-21")]
	s.start_turn()
	assert(s.has_priority(0))

	TurnSteps.pass_start(s)
	s.boards[0].place_magic(_card("M1-140"),0)
	TurnSteps.end_turn(s)
	assert(s.pending_turn_start.size() == 1)
	BattleAI.resolve_turn_start_effect(s)
	assert(s.boards[0].has_unit_named(_card("M14-21").card_name) and s.has_priority(1))

	s = _state()
	s.hand[0] = [_card("SP-125")]
	s.mana_zone[0] = [5,5,6]
	_unit(s,0,"M8-60")
	s.start_turn()
	BattleAI.resolve_turn_start_effect(s)
	assert(s.removed[0] == [_card("M8-60")] and s.pending_leave_triggers.is_empty())
	assert(s.boards[0].attack_slots[0].card_data == _card("SP-125") and s.has_priority(0))

func _swords(s: GameState,p: int) -> void:
	_unit(s,p,"M8-63")
	s.mana_zone[p] = [1,1]
	s.graveyard[p] = [_card("M7-65")]
	s.hand[p] = [_card("M8-92")]

func _check_order() -> void:
	for active in 2:
		var s := _state(active)
		_swords(s,0)
		_swords(s,1)
		s.start_turn()
		assert(s.turn_start_order_player() == active and s.pending_turn_start.size() == 4)
		var sides := s.turn_start_options()
		assert(sides.size() == 2 and "M8-92" not in str(sides.keys()))
		PrintDuel.resolve(sides.values()[1])
		PrintDuel.resolve(sides.values()[0]) # 已关闭的旧选择不得改变顺序
		for p: int in [1-active,active]:
			assert(s.turn_start_order_player() == p and not s.has_priority(p))
			var choices := s.turn_start_options()
			assert(choices.size() == 2)
			PrintDuel.resolve(choices.values()[p])
			PrintDuel.resolve(choices.values()[1-p])
			assert(s.turn_start_order_player() < 0 and s.pending_turn_start[0].owner_id == p)
			assert(s.turn_start_options().size() == 1)
			PrintDuel.resolve(s.turn_start_options().values()[0])
			assert(s.boards[p].magic_slots[0] == _card("M8-92" if p else "M7-65"))
			assert(s.hand[p].size() == 1-p and s.graveyard[p].size() == p)
		assert(s.pending_turn_start.is_empty() and s.has_priority(active))
		TurnSteps.pass_start(s)
		assert(s.hand[active].size() == 2-active)


	# 重名效果按事件身份分别选择，嵌套重排完成后再回到剩余事件。
	var multi := _state()
	multi.stones[0] = [_card("M8-30"),_card("M8-30")]
	multi.mana_zone[0] = [1,1]
	assert(multi.boards[0].place_magic(_card("M1-140"),0))
	multi.start_turn()
	var all := multi.turn_start_options()
	assert(all.size() == 3)
	PrintDuel.resolve(all.values()[2])
	var reorder := PrintDuel.resolve(multi.turn_start_options().values()[0])
	assert(multi.turn_start_order_player() < 0 and reorder.size() == 3)
	reorder = PrintDuel.resolve(reorder.values()[2])
	PrintDuel.resolve(reorder.values()[0])
	assert(multi.turn_start_order_player() == 0 and multi.pending_turn_start.size() == 2)
	while not multi.pending_turn_start.is_empty(): BattleAI.resolve_turn_start_effect(multi)
	assert(multi.player_hp[1] == 28)
	# 先处理回合玩家的致命触发，另一方的强制回手不应提前执行。
	var lethal := _state()
	var bee := _unit(lethal,1,"M1-50")
	assert(lethal.boards[0].place_magic(_card("M1-140"),0))
	lethal.player_hp[1] = 2
	lethal.start_turn()
	PrintDuel.resolve(lethal.turn_start_options()["先结算 P0 的效果"])
	PrintDuel.resolve(lethal.turn_start_options().values()[0])
	assert(lethal.is_game_over and lethal.boards[1].attack_slots[0] == bee and lethal.hand[1].is_empty())

func _check_instance_lifetime() -> void:
	var s := _state()
	var rose := _card("M1-140")
	var maid := _card("M8-30")
	s.add_stone(0,maid)
	s.add_stone(0,maid)
	assert(s.boards[0].place_magic(rose,0))
	s.start_turn()
	assert(s.pending_turn_start.size() == 3)
	var retained := s.stone_id(0,1)
	var first := s.turn_start_options()
	assert(s.take_stone(0,0) == maid)
	s.add_stone(0,maid)
	assert(s.boards[0].remove_magic(0) == rose and s.boards[0].place_magic(rose,0))
	s.refresh_start_effects()
	PrintDuel.resolve(first.values()[0])
	assert(s.pending_turn_start.size() == 1 and s.pending_turn_start[0].stone_id == retained)
	PrintDuel.resolve(s.turn_start_options()["不发动 · 保留原顺序"])
	TurnSteps.pass_start(s)
	assert(s.player_hp[1] == 30 and s.hand[0].size() == 1 and s.current_phase == Enums.Phase.ACTION)

func _check_order_ui(arena: DuelArena) -> void:
	var s := _state()
	arena.game_state = s
	_swords(s,0)
	s.graveyard[1] = [_card("M4-92")]
	s.mana_zone[1] = [5,5,5]
	s.start_turn()
	arena._show_turn_start()
	await _click(arena,"先结算 P1")
	await _click(arena,"移回我方卡组顶")
	assert(s.deck[1][0] == _card("M4-92") and s.turn_start_order_player() == 0)
	await _click(arena,"M8-92")
	await _click(arena,"从手牌结界")
	assert(s.boards[0].magic_slots[0] == _card("M8-92") and s.graveyard[0] == [_card("M7-65")])
	assert(s.has_priority(0) and not arena.has_node("EffectOrder"))

	TurnSteps.pass_start_ui(arena)
	for decline in [true,false]:
		s = _state()
		arena.game_state = s
		s.mana_zone[0] = [1,1,5,5]
		s.hand[0] = [_card("M14-21")]
		s.graveyard[0] = [_card("M1-96")]
		assert(s.boards[0].place_magic(_card("M4-92"),0))
		s.start_turn()
		arena._show_turn_start()
		await _click(arena,"不发动 · 留在原区域" if decline else "手牌→攻1")
		TurnSteps.pass_start_ui(arena)
		assert(s.has_priority(0) and not arena.has_node("TurnStartBlocker") and not arena.effect_choice_open)
		assert(s.hand[0].size() == 1 + int(decline) and s.boards[0].get_attack_units().size() == int(not decline))
		assert(s.graveyard[0] == [_card("M1-96")])
		if decline: assert("耶梦" not in arena.log_text.get_parsed_text())

	# 从手牌实际使用并结算「梦」卡后，允许本次使用者选择一次复活。
	s = _state()
	arena.game_state = s
	s.mana_zone[0] = [5,5,5]
	s.hand[0] = [_card("M13-55")]
	s.graveyard[0] = [_card("M1-96")]
	s.current_phase = Enums.Phase.ACTION
	arena._refresh_ui()
	arena._response_window("响应测试")
	await _click(arena,"梦刺天使")
	await _click(arena,"攻击区 1")
	await _click(arena,"让过优先权")
	await _click(arena,"让过优先权")
	assert(s.effect_chain.is_resolving and not s.graveyard[0].is_empty())
	await _click(arena,"复活恶梦骑士—恐惧至防守区 1")
	assert(s.has_priority(0) and not arena.effect_choice_open and s.graveyard[0].is_empty())
	assert(s.boards[0].defense_slots[0].card_data == _card("M1-96"))

	# 规则放置不应被通常手牌使用的门槛拦截，也不进入连锁。
	s = _state()
	arena.game_state = s
	s.current_phase = Enums.Phase.ACTION
	var general := _card("M1-11")
	s.hand[0] = [general]
	s.graveyard[0] = [_card("M1-03"),_card("M1-04"),_card("M1-05"),_card("M1-06")]
	arena._refresh_ui()
	arena._deploy_card_to_slot(general,arena.p0_atk_slots[0])
	assert(s.hand[0].is_empty() and s.boards[0].attack_slots[0].card_data == general)
	assert(not s.effect_chain.is_open and not s.spirit_used(0))
	assert(arena.effect_choice_open)
	await _click(arena,"不发动 · 炎狱督军")
	assert(not arena.effect_choice_open and s.boards[0].attack_slots[0].current_dp == general.defense_power)
	arena.ai_opponent_toggle.button_pressed = true
	s = _state(1)
	arena.game_state = s
	_swords(s,0)
	_swords(s,1)
	s.start_turn()
	arena._show_turn_start()
	assert(s.boards[1].magic_slots[0] == _card("M7-65"))
	assert(s.turn_start_order_player() == 0 and s.hand[0] == [_card("M8-92")])
	await _click(arena,"M8-92")
	await _click(arena,"从手牌结界")
	assert(s.boards[0].magic_slots[0] == _card("M8-92"))
	TurnSteps.pass_start_ui(arena)
	arena.ai_opponent_toggle.button_pressed = false

func _check_handoff(arena: DuelArena) -> void:
	var s := _state(1)
	s.current_phase = Enums.Phase.ACTION
	arena.game_state = s
	_swords(s,0)
	arena._refresh_ui()
	arena._on_end_turn_pressed()
	await process_frame
	await _click(arena,"让过优先权")
	await _click(arena,"让过优先权")
	assert(s.active_player_id == 0 and s.current_phase == Enums.Phase.TURN_START)
	assert(s.deck[0].size() == 4 and arena.has_node("EffectOrder"))
	arena._on_end_turn_pressed()
	assert(s.active_player_id == 0 and s.current_turn == 3)
	await _click(arena,"M7-65")
	await _click(arena,"从墓地结界")
	TurnSteps.pass_start_ui(arena)
	assert(s.current_phase == Enums.Phase.ACTION and s.deck[0].size() == 3)
	assert(s.hand[0] == [_card("M8-92"),_card("M1-07")])
	assert(not arena.has_node("TurnStartBlocker") and not arena.response_window_running)
