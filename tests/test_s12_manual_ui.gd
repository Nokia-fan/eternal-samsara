extends SceneTree

const ATK := Enums.ZoneType.ATTACK_ZONE
const CardView = preload("res://scenes/CardView.gd")
const BoardSlot = preload("res://scenes/BoardSlot.gd")

func _init() -> void:
	run.call_deferred()

func view_for(arena:DuelArena,id:String) -> CardView:
	for child:Node in arena.hand_container.get_children():
		var view := child as CardView
		if view and view.card_data.id == id: return view
	return null

func button_containing(node:Node,part:String) -> Button:
	for child:Node in node.find_children("*","Button",true,false):
		var button := child as Button
		if button and part in button.text: return button
	return null

func wait_for_response_panel(arena:DuelArena,expected_player:int) -> PanelContainer:
	for i in 24:
		await process_frame
		var panel := arena.get_node_or_null("InstantResponse") as PanelContainer
		if panel and arena.game_state.response_player == expected_player: return panel
	return null

func pass_response(arena:DuelArena,expected_player:int) -> void:
	var panel := await wait_for_response_panel(arena,expected_player)
	assert(panel!=null,"expected P%d response priority" % expected_player)
	var pass_button := panel.find_child("PassPriority",true,false) as Button
	assert(pass_button.text=="让过优先权")
	await click_control(pass_button)

func click_control(control:Control) -> void:
	await process_frame
	assert(is_instance_valid(control) and control.is_visible_in_tree(),"clicked control must be visible")
	var position := control.get_global_transform_with_canvas() * (control.size * 0.5)
	var viewport_size := control.get_viewport().get_visible_rect().size
	position *= Vector2(root.size.x / viewport_size.x,root.size.y / viewport_size.y)
	assert(control.size.x > 0.0 and control.size.y > 0.0,"clicked control must have a real hit area")
	var motion := InputEventMouseMotion.new()
	motion.position = position
	Input.parse_input_event(motion)
	await process_frame
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = position
	press.pressed = true
	Input.parse_input_event(press)
	await process_frame
	press = InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = position
	press.pressed = false
	Input.parse_input_event(press)
	await process_frame

func save_frame(path:String) -> void:
	await process_frame
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)

func run() -> void:
	GameSettings.set_val("auto_pass_empty", false, false)
	CardDatabase.initialize()
	root.size = Vector2i(1280,720)
	var arena := load("res://scenes/DuelArena.tscn").instantiate() as DuelArena
	root.add_child(arena)
	TurnSteps.keep_opening(arena)
	await process_frame
	await process_frame
	arena.ai_opponent_toggle.button_pressed = false

	# Click the real hand card and its detail-panel action, then verify C01 enters
	# the selected empty slot in the same resolution as its exile cost.
	var state := GameState.new()
	state.print_mode = true
	state.current_turn = 3
	state.active_player_id = 0
	state.current_phase = Enums.Phase.ACTION
	state.mana_zone[0] = [Enums.Element.DARK,Enums.Element.DARK,Enums.Element.NEUTRAL]
	var c01:CardData = CardDatabase.get_card("S12-C01")
	var c02:CardData = CardDatabase.get_card("S12-C02")
	state.hand[0] = [c01,c02]
	arena.game_state = state
	arena._refresh_ui()
	await process_frame
	var c01_view := view_for(arena,"S12-C01")
	assert(c01_view != null)
	await click_control(c01_view)
	assert(arena.inspected_card == c01 and arena.inspected_zone == "hand")
	var transform_button := button_containing(arena.activation_panel,"暗2无1")
	assert(transform_button != null,"C01's hand effect must be shown in its details")
	await save_frame("/tmp/ew-s12-01-c01-detail-action.png")
	await click_control(transform_button)
	await process_frame
	assert(c02 in state.removed[0] and state.boards[0].attack_slots[0] != null)
	assert(arena.selected_attacker_slot == null,"transform must not enter attack mode")
	assert(arena.inspected_card == c01 and arena.inspected_zone == "field")
	await save_frame("/tmp/ew-s12-02-c01-transformed.png")

	# The detail panel records copied text and exposes its activated ability.
	var c04:CardData = CardDatabase.get_card("S12-C04")
	state.removed[0].append(c04)
	arena._preview(c01,0)
	var copy_button := button_containing(arena.activation_panel,"获得被移出效果 · 迪亚比露（封印解除23%）")
	assert(copy_button != null)
	await click_control(copy_button)
	assert("S12-C04" in state.boards[0].attack_slots[0].s12_copied_effects)
	assert(button_containing(arena.activation_panel,"起动 · 对方受到2点暗伤") != null)
	await save_frame("/tmp/ew-s12-03-copied-effect-status.png")

	# A real response window lets the human activate field C04 on the AI turn.
	var response_state := GameState.new()
	response_state.print_mode = true
	response_state.current_turn = 4
	response_state.active_player_id = 1
	response_state.current_phase = Enums.Phase.ACTION
	var response_c04:CardData = CardDatabase.get_card("S12-C04")
	var c04_unit := UnitInstance.new(response_c04,0,0,ATK)
	assert(response_state.boards[0].place_unit(c04_unit,ATK,0))
	var enemy_data:CardData = CardDatabase.get_card("M1-07")
	var enemy := UnitInstance.new(enemy_data,1,0,ATK)
	assert(response_state.boards[1].place_unit(enemy,ATK,0))
	arena.game_state = response_state
	arena._preview(response_c04,0)
	arena._response_window("对手行动中")
	await pass_response(arena,1)
	var human_response_panel := await wait_for_response_panel(arena,0)
	assert(human_response_panel!=null)
	var response_button := button_containing(human_response_panel,"迪亚比露（封印解除23%）\n攻区1\n起动效果")
	assert(response_button != null,"S12 activation must be listed beside instant responses")
	await save_frame("/tmp/ew-s12-04-response-window.png")
	await click_control(response_button)
	await process_frame
	var resolve_button := button_containing(arena,"起动 · 对方受到2点暗伤")
	assert(resolve_button != null,"response activation must enter effect resolution mode")
	await click_control(resolve_button)
	assert(response_state.player_hp[1] == 30,"field activation must stay pending until the chain resolves")
	await save_frame("/tmp/ew-s12-04b-chain-pending.png")
	await pass_response(arena,1)
	await pass_response(arena,0)
	assert(response_state.player_hp[1] == 28,"C04 response should resolve two dark damage")
	assert(response_state.response_player == -1,"the response priority loop must return to the active player")
	assert(arena.selected_attacker_slot == null and not c04_unit.has_attacked_this_turn,"starting an effect must not attack")
	await save_frame("/tmp/ew-s12-05-response-resolved.png")

	# Clicking an enemy card after the response still cannot arm an attack.
	var enemy_slot:BoardSlot = arena.p1_atk_slots[0]
	await click_control(enemy_slot)
	assert(not c04_unit.has_attacked_this_turn and arena.selected_attacker_slot == null)

	# The same C01 rule action is available from the graveyard detail panel.
	var flow_state := GameState.new()
	flow_state.print_mode = true
	flow_state.current_turn = 6
	flow_state.active_player_id = 0
	flow_state.current_phase = Enums.Phase.ACTION
	flow_state.mana_zone[0] = [Enums.Element.DARK,Enums.Element.DARK,Enums.Element.NEUTRAL]
	var grave_c01:CardData = CardDatabase.get_card("S12-C01")
	var grave_cost:CardData = CardDatabase.get_card("S12-C02")
	flow_state.graveyard[0].append(grave_c01)
	flow_state.hand[0].append(grave_cost)
	arena.game_state = flow_state
	arena.inspected_zone = "graveyard"
	arena._preview(grave_c01,0)
	arena._refresh_inspector_actions(grave_c01,"graveyard")
	var grave_transform := button_containing(arena.activation_panel,"墓地→")
	assert(grave_transform != null,"C01 graveyard action must be listed in the inspector")
	await click_control(grave_transform)
	assert(grave_cost in flow_state.removed[0] and flow_state.boards[0].attack_slots[0] != null)
	assert(arena.inspected_zone == "field","after the graveyard action the detail view should follow C01 onto the board")

	# Field C02 exposes its full cost/target sequence in card details. The result
	# opens a target chooser with the actual card identity and can be clicked.
	var c02_field:CardData = CardDatabase.get_card("S12-C02")
	var c02_unit := UnitInstance.new(c02_field,0,1,ATK)
	assert(flow_state.boards[0].place_unit(c02_unit,ATK,1))
	var search_cost:CardData = CardDatabase.get_card("M1-08")
	var search_hit:CardData = CardDatabase.get_card("S12-C05")
	flow_state.hand[0].append(search_cost)
	flow_state.deck[0] = [search_hit]
	arena.inspected_zone = "field"
	arena._preview(c02_field,0)
	arena._refresh_inspector_actions(c02_field,"field")
	var search_button := button_containing(arena.activation_panel,"检视顶")
	assert(search_button != null,"C02 activation must be listed in its detail panel")
	await click_control(search_button)
	assert(search_cost not in flow_state.removed[0],"C02 cost is held until both players pass")
	await pass_response(arena,1)
	await pass_response(arena,0)
	assert(arena.effect_choice_open,"C02 must move into its required target selection")
	await save_frame("/tmp/ew-s12-06-c02-target-choice.png")
	var hit_button := button_containing(arena,"展示并加入手牌")
	assert(hit_button != null,"C02 target card must appear as a clickable choice")
	await click_control(hit_button)
	assert(search_cost in flow_state.removed[0] and search_hit in flow_state.hand[0])
	assert(arena.selected_attacker_slot == null,"effect target selection must not arm an attack")

	print("PASS S12 UI mouse flow: hand/grave C01, copied C04 response, C02 target choice, no attack leakage")
	quit()
