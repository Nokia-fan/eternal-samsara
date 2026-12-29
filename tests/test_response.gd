extends SceneTree

const Responses := preload("res://core/PrintResponse.gd")
const Shift := preload("res://core/PrintShift.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE

func _init() -> void:
	run.call_deferred()

func card(id: String) -> CardData:
	return CardDatabase.get_card(id)

func effect_choice(arena: DuelArena,label: String) -> Button:
	var actions := arena.get_node("EffectPicker").find_child("EffectScroll",true,false)
	for option: Button in actions.find_children("*","Button",true,false):
		if option.is_visible_in_tree() and label in option.text: return option
	return null

func capture(label: String) -> void:
	var directory := OS.get_environment("EW_DUEL_SHOTS")
	if not directory.is_empty() and DisplayServer.get_name() != "headless":
		assert(root.get_texture().get_image().save_png(directory.path_join(label+".png")) == OK)

func run() -> void:
	GameSettings.set_val("auto_pass_empty", false, false)
	CardDatabase.initialize()
	var s := GameState.new()
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	s.active_player_id = 1
	s.has_summoned_spirit_this_turn = true
	s.mana_zone[0] = [0,0,2,2]
	var normal := card("M1-01")
	var flash := card("M1-04")
	var bee := card("M1-50")
	var gust := card("M1-112")
	s.hand[0] = [flash,normal,bee,gust,card("M1-02")]
	assert(not PrintDuel.deploy(s,0,normal,ATK,1))
	s.response_player = 0
	var options := Responses.options(s,0)
	assert(not options.has(bee) and options.has(flash) and options.has(normal))
	PrintDuel.resolve(options[flash].values()[0])
	assert(not s.spirit_used(0))
	PrintDuel.resolve(Responses.options(s,0)[normal].values()[0])
	assert(s.spirit_used(0) and not Responses.options(s,0).has(card("M1-02")))
	assert(s.active_player_id==1 and s.has_summoned_spirit_this_turn)
	var activation_state := GameState.new()
	activation_state.print_mode = true
	activation_state.current_phase = Enums.Phase.ACTION
	activation_state.active_player_id = 1
	activation_state.response_player = 0
	var leader := UnitInstance.new(card("M1-01"),0,0,ATK)
	var foe := UnitInstance.new(card("M1-07"),1,0,ATK)
	assert(activation_state.boards[0].place_unit(leader,ATK,0))
	assert(activation_state.boards[1].place_unit(foe,ATK,0))
	activation_state.hand[0].append(card("M1-02"))
	var activated := Responses.activated_effect_options(activation_state,0)
	assert(activated.size()==1 and activated[0].card==leader.card_data,"generic M1 activated effects must appear during response priority")
	s.response_player = -1
	s.next_turn()
	s.pass_response_priority(1)
	assert(s.has_priority(0) and s.current_phase == Enums.Phase.END)
	var spells: Dictionary = Responses.options(s,0)[gust]
	PrintDuel.resolve(spells.values()[0])
	assert(s.graveyard[0].has(gust) and s.hand[0].has(flash))
	s.deck[0] = [card("M1-10")]
	s.deck[1] = [card("M1-10")]
	s.pass_response_priority(0)
	TurnSteps.pass_start(s)
	assert(s.response_player==-1 and s.boards[0].defense_slots[1].card_data==normal)
	assert(PrintDuel.deploy(s,0,bee,ATK,0))
	assert(not s.has_summoned_spirit_this_turn)
	TurnSteps.end_turn(s)
	TurnSteps.pass_start(s)
	assert(s.hand[0].has(bee) and s.boards[0].defense_slots[1].card_data==normal)
	s.active_player_id = 0
	s.mana_zone[0] = [0]
	s.hand[0] = [card("M8-03")]
	var old := UnitInstance.new(card("M8-01"),0,0,ATK)
	assert(s.boards[0].place_unit(old,ATK,0))
	old.record_attack()
	var shifts := Shift.choices(s,0,card("M8-03"))
	assert(shifts.size()==1)
	PrintDuel.resolve(shifts.values()[0])
	assert(s.hand[0].has(card("M8-01")) and not s.boards[0].attack_slots[0].can_attack())
	assert(Shift.choices(s,0,card("M8-01")).is_empty())
	print("PASS instant, flash, hand return and M8 shift")
	var arena := load("res://scenes/DuelArena.tscn").instantiate() as DuelArena
	root.add_child(arena)
	TurnSteps.keep_opening(arena)
	await process_frame
	arena.ai_opponent_toggle.button_pressed = false
	s = arena.game_state
	s.active_player_id = 1
	s.hand[0] = [flash,normal]
	s.mana_zone[0] = [0,0,2,2]
	assert(s.begin_priority_window(0))
	arena._refresh_ui()
	arena._response_window("对方即将攻击")
	await create_timer(0.5).timeout
	var panel := arena.get_node("InstantResponse")
	capture("ew-chain-response")
	var offered := panel.find_child("Responses",true,false).find_children("*","Button",true,false).filter(func(node: Node) -> bool:
		var option := node as Button
		return option.is_visible_in_tree() and flash.card_name in option.text)
	assert(offered.size() == 1)
	offered[0].pressed.emit()
	await process_frame
	for zone: String in ["防守区","攻击区"]:
		for slot in range(1,4):
			var title := "%s %d" % [zone,slot]
			var target := effect_choice(arena,title)
			assert(target != null and target.text == title)
	var guard := effect_choice(arena,"防守区 1")
	assert(guard != null and guard.text == "防守区 1")
	guard.pressed.emit()
	await process_frame
	await process_frame
	assert(s.boards[0].defense_slots[0]==null,"a response stays pending until both players pass")
	assert(s.effect_chain.items.size()==1 and s.response_player==1)
	var pass_button:Button = null
	for i in 16:
		await process_frame
		panel = arena.get_node_or_null("InstantResponse")
		if panel:
			pass_button = panel.find_child("PassPriority",true,false) as Button
			break
	assert(pass_button!=null and pass_button.text=="让过优先权")
	pass_button.pressed.emit()
	for i in 16:
		await process_frame
		panel = arena.get_node_or_null("InstantResponse")
		if panel: break
	assert(panel!=null and s.response_player==0)
	(panel.find_child("PassPriority",true,false) as Button).pressed.emit()
	for i in 16:
		await process_frame
		if s.response_player<0: break
	assert(s.boards[0].defense_slots[0]!=null)
	assert(s.response_player==-1)
	print("PASS response window, pending deployment, two passes, LIFO resolution")

	# Run the same priority loop with P1 controlled by AI. P1 should respond with
	# field C04, then pass when it is offered priority a second time; the loop
	# must settle and return control instead of waiting on an AI-only dialog.
	var ai_state := GameState.new()
	ai_state.print_mode = true
	ai_state.current_phase = Enums.Phase.ACTION
	ai_state.active_player_id = 0
	var c04 := card("S12-C04")
	assert(ai_state.boards[1].place_unit(UnitInstance.new(c04,1,0,ATK),ATK,0))
	assert(ai_state.begin_priority_window(0))
	assert(ai_state.queue_chain_effect(0,card("M1-01"),"field","AI 窗口测试原效果",ai_state.apply_damage_to_player.bind(1,1),false))
	arena.game_state = ai_state
	arena.ai_opponent_toggle.button_pressed = true
	arena._response_window("AI 连锁回归")
	var ai_panel:PanelContainer = null
	for i in 64:
		await process_frame
		ai_panel = arena.get_node_or_null("InstantResponse") as PanelContainer
		if ai_panel and ai_state.response_player==0: break
	assert(ai_panel!=null and ai_state.effect_chain.items.size()==2,"AI must add C04 above the original action")
	(ai_panel.find_child("PassPriority",true,false) as Button).pressed.emit()
	for i in 64:
		await process_frame
		if not arena.response_window_running: break
	assert(not arena.response_window_running and not ai_state.effect_chain.is_open,"AI response loop must finish without locking the arena")
	assert(ai_state.player_hp[0]==28 and ai_state.player_hp[1]==29,"AI C04 must resolve first, followed by the base effect")
	arena.ai_opponent_toggle.button_pressed = false
	print("PASS AI field response, automatic pass, and UI loop completion")
	arena.game_state = s
	arena._refresh_ui()
	await process_frame
	s.active_player_id = 0
	s.current_phase = Enums.Phase.ACTION
	s.mana_zone[0] = [0]
	s.hand[0] = [card("M8-03")]
	var base := UnitInstance.new(card("M8-01"),0,1,ATK)
	assert(s.boards[0].place_unit(base,ATK,1))
	arena._refresh_ui()
	await process_frame
	arena._on_hand_card_selected(arena.hand_container.get_child(0))
	assert(arena.btn_direct_attack.visible and arena.btn_direct_attack.text=="变幻")
	arena.btn_direct_attack.pressed.emit()
	await create_timer(0.5).timeout
	capture("ew-shift")
	var choice := effect_choice(arena,"轩辕星轮")
	assert(choice != null)
	choice.pressed.emit()
	assert(s.boards[0].attack_slots[1].card_data==card("M8-03") and s.hand[0].has(card("M8-01")))
	print("PASS M8 shift button and target")
	quit()
