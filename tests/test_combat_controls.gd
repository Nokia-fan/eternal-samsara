extends SceneTree

var picked_defender: UnitInstance = null

func _on_defense_response(unit: UnitInstance) -> void:
	picked_defender = unit

func _init() -> void:
	run.call_deferred()

func resolve_action(arena: DuelArena) -> void:
	assert(arena.game_state.effect_chain.items.size() == 1)
	for player in [1,0]:
		await process_frame
		var panel := arena.get_node("InstantResponse")
		assert(arena.game_state.response_player == player)
		(panel.find_child("PassPriority",true,false) as Button).pressed.emit()
	await process_frame
	assert(not arena.response_window_running and not arena.game_state.effect_chain.is_open)

func run() -> void:
	GameSettings.set_val("auto_pass_empty", false, false)
	CardDatabase.initialize()
	var arena: DuelArena = load("res://scenes/DuelArena.tscn").instantiate()
	root.add_child(arena)
	TurnSteps.keep_opening(arena)
	arena.ai_opponent_toggle.button_pressed = false
	await process_frame
	var s := arena.game_state
	s.print_mode = true
	s.current_turn = 3
	s.current_phase = Enums.Phase.ACTION
	s.active_player_id = 0
	var attacker_card := CardDatabase.get_card("M1-07")
	var defense_card := CardDatabase.get_card("M1-03")
	assert(defense_card.has_defense)
	var attacker := UnitInstance.new(attacker_card,0,0,Enums.ZoneType.ATTACK_ZONE)
	var defender := UnitInstance.new(defense_card,1,0,Enums.ZoneType.ATTACK_ZONE)
	assert(s.boards[0].place_unit(attacker,Enums.ZoneType.ATTACK_ZONE,0))
	assert(s.boards[1].place_unit(defender,Enums.ZoneType.ATTACK_ZONE,0))
	arena._refresh_ui()
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/ew-defense-control.png")
	var redirected := CombatResolver.resolve_combat(s,attacker,Enums.TargetType.PLAYER,0)
	assert(redirected.success and redirected.get("target_unit") == defender)
	assert(s.player_hp[1] == 29 and defender.is_destroyed())
	arena.defense_response_selected.connect(_on_defense_response)
	var prompt_defender := UnitInstance.new(defense_card,1,1,Enums.ZoneType.DEFENSE_ZONE)
	var test_defenders: Array[UnitInstance] = [prompt_defender]
	arena.call_deferred("_choose_defense_response",attacker,{"kind":Enums.TargetType.PLAYER},test_defenders)
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/ew-defense-choice.png")
	var defense_popup := arena.get_child(-1)
	var defense_buttons := defense_popup.find_children("*","Button",true,false)
	defense_buttons[0].pressed.emit()
	await process_frame
	assert(picked_defender == prompt_defender)

	# Manual attack by dragging to the opponent's life badge.
	s.boards[1].remove_unit(Enums.ZoneType.ATTACK_ZONE,0)
	attacker.reset_turn_flags()
	arena._refresh_ui()
	var from := arena.p0_atk_slots[0].get_global_rect().get_center()
	var to := arena.p1_hp_label.get_global_rect().get_center()
	var finger := InputEventScreenTouch.new()
	finger.index = 2
	finger.pressed = true
	finger.position = from
	arena._input(finger)
	var slide := InputEventScreenDrag.new()
	slide.position = to
	slide.index = 2
	arena._input(slide)
	assert(arena.attack_drag_started and arena.attack_drag_line)
	var release := InputEventScreenTouch.new()
	release.index = 3
	release.position = to
	arena._input(release)
	assert(arena.attack_drag_started and s.player_hp[1] == 29)
	release.index = 2
	release.canceled = true
	arena._input(release)
	assert(s.player_hp[1] == 29 and not attacker.has_attacked_this_turn)
	assert(not arena.attack_drag_started and arena.selected_attacker_slot == null)
	assert(not arena.attack_drag_line and not arena.attack_drag_head and not arena.attack_drag_glow)
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = from
	root.push_input(down,true)
	var move := InputEventMouseMotion.new()
	move.position = to
	move.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(move,true)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/ew-attack-drag.png")
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.position = to
	root.push_input(up,true)
	assert(s.player_hp[1] == 25)
	attacker.reset_turn_flags()
	arena.selected_attacker_slot = arena.p0_atk_slots[0]
	var target_click := InputEventMouseButton.new()
	target_click.button_index = MOUSE_BUTTON_LEFT
	target_click.pressed = true
	arena._on_player_target_input(target_click)
	assert(s.player_hp[1] == 21)

	# Skill selection remains available for the unit's following attack.
	var skill_state := GameState.new()
	skill_state.print_mode = true
	skill_state.current_turn = 3
	skill_state.current_phase = Enums.Phase.ACTION
	skill_state.active_player_id = 0
	var flagship := CardDatabase.get_card("M1-24")
	var vehicle := CardDatabase.get_card("M1-23")
	var skill_unit := UnitInstance.new(flagship,0,1,Enums.ZoneType.ATTACK_ZONE)
	skill_state.boards[0].place_unit(skill_unit,Enums.ZoneType.ATTACK_ZONE,1)
	var skill_target := UnitInstance.new(CardDatabase.get_card("M1-04"),1,0,Enums.ZoneType.ATTACK_ZONE)
	skill_state.boards[1].place_unit(skill_target,Enums.ZoneType.ATTACK_ZONE,0)
	skill_state.mana_zone[0] = [Enums.Element.NEUTRAL]
	skill_state.graveyard[0] = [vehicle]
	arena.game_state = skill_state
	arena._refresh_ui()
	arena._on_slot_clicked(arena.p0_atk_slots[1])
	arena._on_charge_mana_pressed()
	var popup := arena.get_child(-1)
	var choices := popup.find_children("*","Button",true,false)
	choices[0].pressed.emit()
	assert(skill_state.hand[0].is_empty())
	await resolve_action(arena)
	assert(arena.selected_attacker_slot == null, "resolving an activated effect must leave attack mode")
	assert(not arena.btn_direct_attack.visible, "activation must not show the direct attack button")
	assert(arena.inspected_card == flagship and arena.preview.visible, "keep the activated card details open")
	assert(skill_state.hand[0].has(vehicle))
	arena._on_slot_clicked(arena.p1_atk_slots[0])
	assert(not skill_unit.has_attacked_this_turn, "choosing an effect target must not start combat")
	assert(skill_target in skill_state.boards[1].get_attack_units(), "effect selection must not attack the clicked unit")

	# The card inspector itself exposes a working field activation action.
	var detail_state := GameState.new()
	detail_state.print_mode = true
	detail_state.current_turn = 3
	detail_state.current_phase = Enums.Phase.ACTION
	detail_state.active_player_id = 0
	var detail_vehicle := CardDatabase.get_card("M1-23")
	var detail_unit := UnitInstance.new(flagship,0,2,Enums.ZoneType.ATTACK_ZONE)
	detail_state.boards[0].place_unit(detail_unit,Enums.ZoneType.ATTACK_ZONE,2)
	detail_state.mana_zone[0] = [Enums.Element.NEUTRAL]
	detail_state.graveyard[0] = [detail_vehicle]
	arena.game_state = detail_state
	arena._refresh_ui()
	arena._on_slot_clicked(arena.p0_atk_slots[2])
	var detail_actions := arena.activation_panel.find_children("*","Button",true,false)
	assert(not detail_actions.is_empty(), "selected field card should show its legal action")
	detail_actions[0].pressed.emit()
	assert(detail_state.hand[0].is_empty())
	await resolve_action(arena)
	assert(detail_state.hand[0].has(detail_vehicle), "inspector activation should resolve the selected vehicle")
	assert(arena.selected_attacker_slot == null, "inspector activation must clear attack mode")
	assert(not arena.btn_direct_attack.visible, "inspector activation must not leave an attack prompt")
	assert(arena.inspected_card == flagship and arena.preview.visible, "inspector activation should keep card details visible")

	# The prominent action button also casts a targeted spell from the hand.
	var hand_state := GameState.new()
	hand_state.print_mode = true
	hand_state.current_turn = 3
	hand_state.current_phase = Enums.Phase.ACTION
	hand_state.active_player_id = 0
	var hand_target := UnitInstance.new(CardDatabase.get_card("M1-30"),0,0,Enums.ZoneType.ATTACK_ZONE)
	hand_state.boards[0].place_unit(hand_target,Enums.ZoneType.ATTACK_ZONE,0)
	hand_state.hand[0] = [CardDatabase.get_card("M1-109")]
	hand_state.deck[0] = [CardDatabase.get_card("M1-02")]
	hand_state.mana_zone[0] = [Enums.Element.WATER,Enums.Element.WATER,Enums.Element.FIRE,Enums.Element.NEUTRAL]
	arena.game_state = hand_state
	arena._refresh_ui()
	await process_frame
	var hand_view := arena.hand_container.get_child(0) as CardView
	var drops := [0]
	hand_view.card_dropped.connect(func(_card: CardView, _pos: Vector2) -> void: drops[0] += 1)
	hand_view._start_drag(hand_view.global_position, 2)
	release.index = 3
	release.canceled = false
	hand_view._input(release)
	assert(hand_view.is_dragging and drops[0] == 0)
	release.index = 2
	release.canceled = true
	hand_view._input(release)
	assert(not hand_view.is_dragging and drops[0] == 0)
	arena._on_hand_card_selected(hand_view)
	assert(arena.btn_charge_mana.text == "施放 / 起动")
	assert(not arena.btn_draw_card.disabled, "selected hand card should enable the large art button")
	arena.btn_charge_mana.pressed.emit()
	assert(arena.effect_choice_open, "hand action button should open a target choice")
	var hand_actions := arena.find_children("*","Button",true,false)
	var hand_action: Button = null
	for action: Button in hand_actions:
		if action.text.begins_with("保护 ·"):
			hand_action = action
	assert(hand_action != null, "manual hand activation should show its legal vehicle target")
	hand_action.pressed.emit()
	assert(not hand_target.has_stealth)
	await resolve_action(arena)
	assert(hand_target.has_stealth and hand_state.hand[0].has(CardDatabase.get_card("M1-02")))

	# A graveyard card with a legal source-zone action can be opened and resolved.
	var grave_state := GameState.new()
	grave_state.print_mode = true
	grave_state.current_turn = 3
	grave_state.current_phase = Enums.Phase.ACTION
	grave_state.active_player_id = 0
	var grave_card := CardDatabase.get_card("S12-C01")
	var exile_cost := CardDatabase.get_card("S12-C02")
	grave_state.graveyard[0] = [grave_card]
	grave_state.hand[0] = [exile_cost]
	grave_state.mana_zone[0] = [Enums.Element.DARK,Enums.Element.DARK,Enums.Element.NEUTRAL]
	arena.game_state = grave_state
	arena._refresh_ui()
	await process_frame
	arena.pile_buttons[0].pressed.emit()
	await process_frame
	var grave_action: Button = null
	for action: Button in arena.find_children("*","Button",true,false):
		if "墓地→攻1" in action.text and exile_cost.card_name in action.text:
			grave_action = action
	assert(grave_action != null, "graveyard card should expose its legal activation")
	grave_action.pressed.emit()
	# 变幻将费用与战位合并为同一次选择。
	assert(exile_cost in grave_state.removed[0] and grave_state.boards[0].attack_slots[0].card_data == grave_card)
	assert(grave_card not in grave_state.graveyard[0] and grave_state.boards[0].get_attack_units().size() == 1)

	var protect_state := GameState.new()
	protect_state.print_mode = true
	protect_state.current_turn = 3
	protect_state.current_phase = Enums.Phase.ACTION
	protect_state.active_player_id = 1
	var protected_card := CardDatabase.get_card("M1-30")
	var protected_unit := UnitInstance.new(protected_card,0,0,Enums.ZoneType.ATTACK_ZONE)
	protect_state.boards[0].place_unit(protected_unit,Enums.ZoneType.ATTACK_ZONE,0)
	protect_state.hand[0] = [CardDatabase.get_card("M1-109")]
	protect_state.deck[0] = [CardDatabase.get_card("M1-02")]
	protect_state.mana_zone[0] = [Enums.Element.WATER,Enums.Element.WATER,Enums.Element.FIRE,Enums.Element.NEUTRAL]
	protect_state.response_player = 0
	var protect_options := PrintDuel.player_choices(protect_state,0,protect_state.hand[0][0],null)
	assert(protect_options.size() == 1)
	PrintDuel.resolve(protect_options.values()[0])
	assert(protected_unit.has_stealth and protect_state.hand[0].has(CardDatabase.get_card("M1-02")))
	arena.game_state = protect_state
	arena._refresh_ui()
	var protected_slot: BoardSlot = arena.p0_atk_slots[0]
	assert(protected_slot.status_label.visible and protected_slot.status_label.text == "避攻")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/ew-stealth-status.png")
	var hidden_attack := UnitInstance.new(attacker_card,1,0,Enums.ZoneType.ATTACK_ZONE)
	protect_state.response_player = -1
	assert(ActionValidator.can_declare_attack(protect_state,hidden_attack,Enums.TargetType.ATTACK_ZONE,0) == Enums.ActionResult.FAIL_INVALID_TARGET)
	var hidden_guard := UnitInstance.new(defense_card,0,1,Enums.ZoneType.DEFENSE_ZONE)
	hidden_guard.has_stealth = true
	protect_state.boards[0].place_unit(hidden_guard,Enums.ZoneType.DEFENSE_ZONE,1)
	assert(CombatResolver.defense_candidates(protect_state,hidden_attack,Enums.TargetType.PLAYER,0).is_empty())
	TurnSteps.end_turn(protect_state)
	TurnSteps.pass_start(protect_state)
	assert(not protected_unit.has_stealth and not hidden_guard.has_stealth)
	print("PASS defense keyword, life target drag, skill selection")
	quit()
