extends SceneTree

func _init() -> void:
	run.call_deferred()

func shot(title: String) -> void:
	if DisplayServer.get_name() != "headless":
		await create_timer(0.65).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/ew-"+title+".png")

func wait_ai_turn_and_pass(arena:DuelArena,max_frames:int=900) -> void:
	for i in max_frames:
		if not arena.ai_busy: return
		await process_frame
		var panel := arena.get_node_or_null("InstantResponse") as PanelContainer
		if panel and arena.game_state.response_player==0:
			var pass_button := panel.find_child("PassPriority",true,false) as Button
			if pass_button and pass_button.is_visible_in_tree(): pass_button.pressed.emit()

func pass_handoff(arena: DuelArena) -> void:
	var deadline := Time.get_ticks_msec() + 12000
	while arena.game_state.active_player_id == 0 and Time.get_ticks_msec() < deadline:
		await process_frame
		var panel := arena.get_node_or_null("InstantResponse") as PanelContainer
		if panel and panel.visible:
			(panel.find_child("PassPriority",true,false) as Button).pressed.emit()
	assert(arena.game_state.active_player_id == 1)
	await process_frame

func run() -> void:
	GameSettings.set_val("auto_pass_empty", false, false)
	var home := load("res://scenes/Home.tscn").instantiate() as Control
	home.album_path = "user://lobby_test_%d.cfg" % Time.get_ticks_usec()
	root.add_child(home)
	await process_frame
	await shot("home")
	home._packs()
	home._draw_pack("M1")
	assert(home.results.get_child_count() == 5)
	await shot("pack")
	DirAccess.remove_absolute(home.album_path)
	home.queue_free()
	await process_frame
	var arena: DuelArena = load("res://scenes/DuelArena.tscn").instantiate()
	root.add_child(arena)
	TurnSteps.keep_opening(arena)
	await process_frame
	var s := arena.game_state
	s.current_turn = 3
	for i in 3:
		var zone := Enums.ZoneType.ATTACK_ZONE
		var side := i%2
		var unit := UnitInstance.new(CardDatabase.get_card(["M1-07","M8-03","M1-77"][i]),side,i,zone)
		s.boards[side].place_unit(unit,zone,i)
		if i==2: unit.record_attack()
	arena._refresh_ui()
	await process_frame
	assert(arena.p0_atk_slots[0].ready_to_attack and not arena.p0_atk_slots[2].ready_to_attack)
	assert(s.extra_deck[1].size()>0)
	await shot("flat")
	arena._tilt(true)
	await shot("tilt")
	arena._tilt(false)
	arena.pile_buttons[2].pressed.emit()
	await shot("extra")
	arena.get_child(-1).queue_free()
	arena.ai_opponent_toggle.button_pressed = false
	s.active_player_id = 1
	var old_turn := s.current_turn
	arena._on_end_turn_pressed()
	for p: int in [1,0]:
		assert(s.has_priority(p) and s.current_phase == Enums.Phase.END)
		(arena.find_child("PassPriority",true,false) as Button).pressed.emit()
	assert(s.active_player_id == 0 and s.current_turn == old_turn + 1)
	TurnSteps.pass_start_ui(arena)
	for zone in [0,1]:
		arena.pile_buttons[zone].pressed.emit()
		assert(arena.get_child(-1) is ColorRect)
		arena.get_child(-1).queue_free()
	# AI-controlled P0 in print mode used to return after handing off the turn,
	# leaving its full-screen mouse blocker and ai_busy flag behind.
	var ai_state := GameState.new()
	ai_state.print_mode = true
	ai_state.current_phase = Enums.Phase.ACTION
	ai_state.active_player_id = 0
	for i in 12:
		ai_state.deck[0].append(CardDatabase.get_card("M1-01"))
		ai_state.deck[1].append(CardDatabase.get_card("M1-01"))
	arena.game_state = ai_state
	arena.ai_opponent_toggle.button_pressed = false
	arena._run_ai_turn(0)
	await create_timer(2.2).timeout
	# Both players pass the previous end window before P1 gets start priority.
	for p in 2:
		assert(ai_state.has_priority(p))
		(arena.find_child("PassPriority",true,false) as Button).pressed.emit()
	assert(not arena.ai_busy)
	assert(arena.get_node_or_null("AITurnBlocker") == null)
	assert(ai_state.active_player_id == 1)
	TurnSteps.pass_start_ui(arena)
	arena.ai_opponent_toggle.button_pressed = true
	arena._run_ai_turn(1)
	await wait_ai_turn_and_pass(arena)
	await process_frame
	assert(not arena.ai_busy)
	assert(arena.get_node_or_null("AITurnBlocker") == null)
	assert(ai_state.active_player_id == 0)
	# Every print card with art should resolve to a loadable texture through the fallback route.
	var missing_art: Array[String] = []
	for card: CardData in CardDatabase.get_all_cards():
		if CardData.is_print_id(card.id):
			if card.art_source == "archive" and not card.has_archive_art:
				continue
			if not CardDatabase.get_art_texture(card) is Texture2D: missing_art.append(card.id)
	assert(missing_art.is_empty(), "missing/unloadable art: %s" % ", ".join(missing_art))
	# Full player AI handoff reaches an opponent attack that opens a manual defense prompt.
	# The prompt must be above the AI input blocker and accept the in-game response action.
	# 初级 AI 优先直击。其他难度可能优先击破前排的热盾守卫，根本不进入拦截选择。
	set_meta("difficulty", 0)
	var guard_state := GameState.new()
	guard_state.print_mode = true
	guard_state.current_turn = 3
	guard_state.current_phase = Enums.Phase.ACTION
	guard_state.active_player_id = 0
	# Keep the defender in the attack row: direct player attacks are legal, so
	# the response prompt can ask the human whether this unit should intercept.
	var manual_guard := UnitInstance.new(CardDatabase.get_card("M1-03"),0,0,Enums.ZoneType.ATTACK_ZONE)
	var incoming_attacker := UnitInstance.new(CardDatabase.get_card("M1-07"),1,0,Enums.ZoneType.ATTACK_ZONE)
	assert(guard_state.boards[0].place_unit(manual_guard,Enums.ZoneType.ATTACK_ZONE,0))
	assert(guard_state.boards[1].place_unit(incoming_attacker,Enums.ZoneType.ATTACK_ZONE,0))
	for i in 12:
		guard_state.deck[0].append(CardDatabase.get_card("M1-01"))
		guard_state.deck[1].append(CardDatabase.get_card("M1-01"))
	arena.game_state = guard_state
	arena.ai_opponent_toggle.button_pressed = true
	arena._refresh_ui()
	arena._run_ai_turn(0)
	# Pass during P1's pre-draw window, then during the pre-attack window.
	for i in 900:
		await process_frame
		if arena.has_node("DefenseResponse"): break
		var panel := arena.get_node_or_null("InstantResponse") as PanelContainer
		if panel and guard_state.response_player==0:
			(panel.find_child("PassPriority",true,false) as Button).pressed.emit()
	if guard_state.active_player_id != 1 or not arena.ai_busy:
		push_error("AI handoff did not reach the opponent's manual defense prompt")
		quit(1)
		return
	if not manual_guard in CombatResolver.defense_candidates(guard_state,incoming_attacker,Enums.TargetType.PLAYER,0):
		push_error("The manual defense prompt must offer the selected guard before combat resolves")
		quit(1)
		return
	var ai_blocker := arena.get_node_or_null("AITurnBlocker") as Control
	if ai_blocker == null:
		push_error("AI blocker missing during opponent attack")
		quit(1)
		return
	var defense_prompt := arena.get_node_or_null("DefenseResponse") as ColorRect
	if defense_prompt == null or defense_prompt.z_index <= ai_blocker.z_index:
		push_error("defense prompt is hidden behind the AI blocker")
		quit(1)
		return
	var prompt_buttons := defense_prompt.find_children("*","Button",true,false)
	if prompt_buttons.size() < 2:
		push_error("manual defense prompt has no choices")
		quit(1)
		return
	var intercept := prompt_buttons[0] as Button
	intercept.pressed.emit()
	# 拦截后仍保留战斗中的优先权。双方让过后，才出现受伤触发选择。
	for frame in 900:
		await process_frame
		if arena.has_node("EffectPicker"): break
		var panel := arena.get_node_or_null("InstantResponse") as Control
		if panel and guard_state.has_priority(0):
			(panel.find_child("PassPriority",true,false) as Button).pressed.emit()
	var trigger_overlay := arena.get_node_or_null("EffectPicker") as ColorRect
	if trigger_overlay == null or trigger_overlay.z_index <= ai_blocker.z_index:
		push_error("damage-trigger choice is hidden behind the AI blocker")
		quit(1)
		return
	var trigger_button := button_with_prefix(trigger_overlay,"对手玩家 · 热盾守卫")
	if trigger_button == null:
		push_error("defender damage trigger did not offer a player target")
		quit(1)
		return
	trigger_button.pressed.emit()
	await wait_ai_turn_and_pass(arena)
	await process_frame
	assert(not arena.ai_busy and arena.get_node_or_null("AITurnBlocker") == null, "AI must finish and release the board after defense response")
	assert(guard_state.active_player_id == 0, "control should return after the opponent's AI turn")
	assert(guard_state.player_hp[1] == 28,"the defender's chosen damage trigger should resolve before the AI hands back the turn")
	print("PASS home, pack, field and piles")
	quit()

func button_with_prefix(root_node: Node,prefix: String) -> Button:
	for child: Node in root_node.find_children("*","Button",true,false):
		var button := child as Button
		if button and button.text.begins_with(prefix):
			return button
	return null
