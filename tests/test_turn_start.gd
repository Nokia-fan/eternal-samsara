extends SceneTree

const Responses := preload("res://core/PrintResponse.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	CardDatabase.initialize()
	_check_priority()
	_check_chain()
	_check_counter()
	_check_rules()
	_check_turn_triggers()
	_check_timed_rules()
	print("PASS priority, LIFO response, immediate rules, conditional instant, turn triggers and deck out")
	await _check_ui()
	print("PASS manual and AI pre-draw controls, cancel, nested choices, rules and priority reset")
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

func _check_priority() -> void:
	for p in 2:
		var s := _state(p)
		var normal := _card("M1-07")
		var flash := _card("M1-04")
		s.hand[p] = [normal,flash]
		s.allow_free_mana = true
		s.allow_extra_stone = true
		s.extra_deck[p] = [_card("MS-FIRE")]
		var attacker := _unit(s,p,"M1-01")
		s.start_turn()
		assert(s.has_priority(p) and not s.has_priority(1-p))
		assert(not s.place_mana(p,Enums.Element.FIRE) and not s.place_card_as_mana(p,normal))
		assert(not s.can_use_free_mana(p) and not s.can_use_extra_stone(p))
		assert(ActionValidator.can_declare_attack(s,attacker,Enums.TargetType.PLAYER,-1) != Enums.ActionResult.SUCCESS)
		assert(BattleAI.take_ai_turn(s,p).is_empty() and Responses.options(s,p).is_empty())
		s.mana_zone[p] = [0,0,0,0]
		assert(Responses.options(s,p).has(flash) and not Responses.options(s,p).has(normal))
		assert(not PrintDuel.deploy(s,p,normal,DEF,0))
		assert(not s.queue_chain_effect(p,normal,"hand","invalid",func(): pass))
		s.pass_response_priority(1-p)
		s.pass_response_priority(p)
		s.pass_response_priority(p)
		s.start_turn()
		s.next_turn()
		assert(s.hand[p].size() == 2 and s.current_phase == Enums.Phase.TURN_START)
		assert(s.has_priority(1-p) and s.active_player_id == p and s.effect_chain.consecutive_passes == 1)
		s.pass_response_priority(1-p)
		s.pass_response_priority(1-p)
		assert(s.hand[p].size() == 3 and s.deck[p].size() == 3 and s.current_phase == Enums.Phase.ACTION)
		assert(s.can_use_free_mana(p) and s.can_use_extra_stone(p) and s.has_priority(p))

func _queue(s: GameState,p: int,card: CardData,options: Dictionary,zone: String = "hand") -> void:
	assert(not options.is_empty())
	assert(s.queue_chain_effect(p,card,zone,options.keys()[0],options.values()[0]))
	assert(s.has_priority(1-p) and s.effect_chain.consecutive_passes == 0)

func _check_chain() -> void:
	var s := _state()
	var quake := _card("M1-122")
	var flash := _card("M1-04")
	s.hand[0] = [quake]
	s.hand[1] = [flash]
	s.mana_zone = [[3,3,3],[0,0,0]]
	s.start_turn()
	s.pass_response_priority(0)
	_queue(s,1,flash,Responses.options(s,1)[flash])
	_queue(s,0,quake,Responses.options(s,0)[quake])
	assert(not s.pass_response_priority(1) and s.pass_response_priority(0))
	assert(not s.has_priority(0) and s.deck[0].size() == 4 and s.hand[1].has(flash))
	var top := s.pop_chain_effect()
	assert(top.card == quake)
	PrintDuel.resolve(top.effect)
	assert(s.hand[0] == [_card("M1-07")] and s.hand[1].has(flash))
	PrintDuel.resolve(s.pop_chain_effect().effect)
	assert(s.boards[1].defense_slots[0].card_data == flash)
	s.finish_chain_resolution()
	assert(s.has_priority(0) and s.current_phase == Enums.Phase.TURN_START and s.deck[0].size() == 3)
	TurnSteps.pass_start(s)
	assert(s.hand[0] == [_card("M1-07"),_card("M1-08")] and s.hand[1].is_empty())
	# Even when the two decks share the exact same resource and target label.
	s = _state(1)
	s.start_turn()
	for p: int in [1,0]:
		s.hand[p] = [flash]
		s.mana_zone[p] = [0,0,0]
		_queue(s,p,flash,Responses.options(s,p)[flash])
	assert(Responses.options(s,1).is_empty())
	s.pass_response_priority(1)
	assert(s.pass_response_priority(0))
	for p in 2:
		PrintDuel.resolve(s.pop_chain_effect().effect)
		assert(s.boards[p].defense_slots[0].card_data == flash)
	s.finish_chain_resolution()
	assert(s.has_priority(1) and s.hand[1].is_empty())
	TurnSteps.pass_start(s)

func _check_counter() -> void:
	var s := _state()
	var unit := _unit(s,0,"M8-32")
	var counter := _card("G1-12")
	s.hand[1] = [counter]
	s.mana_zone[1] = [1,1,6]
	s.start_turn()
	var action := Responses.activated_effect_options(s,0)[0]
	assert(s.queue_chain_effect(0,unit.card_data,"field","起动抽牌",action.options.values()[0],true,action.unit))
	assert(Responses.activated_effect_options(s,1).is_empty())
	s.mana_zone[1][2] = Enums.Element.WATER
	var reaction := Responses.activated_effect_options(s,1)[0]
	assert(reaction.immediate and reaction.card == counter)
	PrintDuel.resolve(reaction.options.values()[0])
	assert(s.effect_chain.items.is_empty() and s.has_priority(1))
	assert(s.graveyard[0].has(unit.card_data) and s.graveyard[1].has(counter))
	s.hand[1].append(counter)
	assert(Responses.activated_effect_options(s,1).is_empty())
	s.pass_response_priority(1)
	assert(s.hand[0].is_empty())
	s.pass_response_priority(0)
	assert(s.hand[0].size() == 1)

func _check_rules() -> void:
	var s := _state()
	var singer := _card("M1-22")
	s.hand[1] = [singer]
	s.mana_zone[1] = [1,1,1]
	s.start_turn()
	s.pass_response_priority(0)
	assert(not Responses.options(s,1).has(singer))
	_unit(s,1,"M1-23")
	assert(Responses.options(s,1).has(singer))
	var general := _card("M1-11")
	s.hand[1] = [general]
	s.graveyard[1] = [_card("M1-03"),_card("M1-04"),_card("M1-05")]
	assert(Responses.activated_effect_options(s,1).is_empty())
	s.graveyard[1].append(_card("M1-06"))
	var actions := Responses.activated_effect_options(s,1)
	assert(actions.size() == 1 and actions[0].immediate)
	PrintDuel.resolve(actions[0].options.values()[0])
	assert(s.boards[1].defense_slots[0].card_data == general and not s.spirit_used(1))
	assert(s.has_priority(1) and s.effect_chain.consecutive_passes == 0)
	s.pass_response_priority(1)
	assert(s.has_priority(0) and s.hand[0].is_empty())
	s.pass_response_priority(0)
	assert(s.hand[0].size() == 1)
	s = _state()
	for p in 2:
		s.mana_zone[p] = [0]
		s.hand[p] = [_card("M8-03")]
		_unit(s,p,"M8-01")
	s.start_turn()
	for p in 2:
		assert(not s.shift_used(p))
		var shift := Responses.activated_effect_options(s,p).filter(func(a): return "变幻" in a.label)
		assert(shift.size() == 1 and shift[0].immediate)
		PrintDuel.resolve(shift[0].options.values()[0])
		assert(s.shift_used(p) and s.has_priority(p) and s.effect_chain.consecutive_passes == 0)
		s.pass_response_priority(p)
	assert(s.hand[0].size() == 1 and s.has_priority(0))
	s.pass_response_priority(0)
	assert(s.current_phase == Enums.Phase.ACTION and s.shift_used(0))

func _check_turn_triggers() -> void:
	var s := _state()
	_unit(s,1,"M1-52")
	s.stones[0] = [_card("M8-30")]
	var original := s.deck[0].duplicate()
	s.start_turn()
	assert(s.hand[1].has(_card("M1-52")) and s.boards[1].attack_slots[0] == null)
	assert(not s.has_priority(0) and not s.begin_priority_window(1))
	s.pass_response_priority(0)
	var order := PrintDuel.resolve(s.turn_start_options().values()[0])
	var second := PrintDuel.resolve(order.values()[2])
	PrintDuel.resolve(second.values()[1])
	assert(s.has_priority(0) and s.hand[0].is_empty())
	assert(s.deck[0] == [original[2],original[1],original[0],original[3]])
	TurnSteps.pass_start(s)
	assert(s.hand[0] == [original[2]])
	s = _state(1)
	s.deck[1].clear()
	s.graveyard[1].append(_card("M4-92"))
	s.mana_zone[1] = [5,5,5]
	s.start_turn()
	assert(s.pending_turn_start.size() == 1)
	BattleAI.resolve_turn_start_effect(s)
	assert(s.graveyard[1].is_empty() and s.hand[1].is_empty() and s.has_priority(1))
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
		if part not in button.text or not button.is_visible_in_tree(): continue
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

func _check_ui() -> void:
	set_meta("auto_rival",true)
	var arena := load("res://scenes/DuelArena.tscn").instantiate() as DuelArena
	root.add_child(arena)
	TurnSteps.keep_opening(arena)
	await process_frame
	arena.ai_opponent_toggle.button_pressed = false
	var s := _state()
	arena.game_state = s
	s.stones[0] = [_card("M8-30")]
	s.mana_zone[0] = [2]
	s.mana_zone[1] = [0,0,0]
	s.hand[1] = [_card("M1-04")]
	s.start_turn()
	arena._show_turn_start()
	await _click(arena,"检视并重排")
	await _click(arena,"当前第2张")
	await _click(arena,"当前第3张")
	assert(s.deck[0][0] == _card("M1-08") and s.deck[0][1] == _card("M1-09"))
	assert("当前第" not in arena.log_text.get_parsed_text())
	await _click(arena,"让过优先权")
	await _click(arena,"炎马斥候")
	await _click(arena,"放弃")
	assert(s.has_priority(1) and s.effect_chain.consecutive_passes == 1 and s.hand[0].is_empty())
	await _click(arena,"炎马斥候")
	await _click(arena,"防守区 1")
	assert(s.has_priority(0) and s.effect_chain.items.size() == 1 and s.boards[1].defense_slots[0] == null)
	await _click(arena,"让过优先权")
	await _click(arena,"让过优先权")
	assert(s.boards[1].defense_slots[0] and s.hand[0].is_empty() and s.has_priority(0))
	assert(s.pending_turn_start.is_empty() and s.current_phase == Enums.Phase.TURN_START)
	await _click(arena,"让过优先权")
	await _click(arena,"让过优先权")
	assert(s.hand[0] == [_card("M1-08")] and s.current_phase == Enums.Phase.ACTION)
	assert(not arena.has_node("TurnStartBlocker") and not arena.has_node("InstantResponse"))
	for zone: String in ["手牌","墓地"]:
		s = _state()
		arena.game_state = s
		s.mana_zone[1] = [5,5,6]
		s.hand[1] = [_card("S12-C04")]
		var origin: Array = s.hand[1] if zone == "手牌" else s.graveyard[1]
		origin.append(_card("S12-C01"))
		s.start_turn()
		arena._show_turn_start()
		await _click(arena,"让过优先权")
		await _click(arena,zone+"规则")
		await _click(arena,zone+"→攻1")
		await _click(arena,"规则触发")
		assert(s.has_priority(1) and s.effect_chain.items.is_empty() and s.effect_chain.consecutive_passes == 0)
		assert(s.hand[0].is_empty() and s.hand[1] == [_card("M1-07")])
		await _click(arena,"让过优先权")
		assert(s.has_priority(0) and s.hand[0].is_empty())
		await _click(arena,"让过优先权")
		assert(s.hand[0].size() == 1 and not arena.response_window_running)
	arena.ai_opponent_toggle.button_pressed = true
	set_meta("difficulty",1)
	s = _state(1)
	arena.game_state = s
	_unit(s,1,"S12-C04")
	s.start_turn()
	arena._show_turn_start()
	assert(s.effect_chain.items.size() == 1 and s.has_priority(0) and s.player_hp[0] == 30)
	await _click(arena,"让过优先权")
	assert(s.player_hp[0] == 28 and s.has_priority(0) and s.hand[1].is_empty())
	await _click(arena,"让过优先权")
	assert(s.hand[1].size() == 1 and s.current_phase == Enums.Phase.ACTION and not arena.response_window_running)
	arena.queue_free()
	await process_frame

func _check_timed_rules() -> void:
	var s := _state()
	s.mana_zone[1] = [4,5,5]
	s.hand[1] = [_card("M7-56")]
	s.graveyard[1] = [_card("M1-96")]
	s.start_turn()
	assert(not s.has_priority(0) and s.pending_turn_start.size() == 1)
	BattleAI.resolve_turn_start_effect(s)
	assert(s.boards[1].has_unit_named(_card("M7-56").card_name) and s.removed[1] == [_card("M1-96")])
	assert(s.has_priority(0) and not s.spirit_used(1) and s.hand[0].is_empty())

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
	assert(s.boards[0].magic_slots.count(null) == 1 and s.has_priority(0))

	s = _state()
	s.mana_zone[0] = [4,6]
	s.graveyard[0] = [_card("M13-39")]
	s.hand[0] = [_card("M13-38")]
	s.start_turn()
	BattleAI.resolve_turn_start_effect(s)
	assert(s.has_priority(0) and s.hand[0] == [_card("M13-38"),_card("M1-07")])
	assert(s.graveyard[0].is_empty() and s.boards[0].has_unit_named(_card("M13-39").card_name))
	TurnSteps.pass_start(s)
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
