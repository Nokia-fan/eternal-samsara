extends SceneTree

func _init() -> void:
	_run.call_deferred()

func _click(button: Button, touch: bool = false) -> void:
	assert(button and button.is_visible_in_tree() and not button.disabled)
	var pos := button.get_global_rect().get_center()
	for down: bool in [true,false]:
		if touch:
			var finger := InputEventScreenTouch.new()
			finger.pressed = down
			finger.position = pos
			root.push_input(finger,true)
		else:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.position = pos
			click.global_position = pos
			click.pressed = down
			root.push_input(click,true)
		await process_frame
	await process_frame

func _run() -> void:
	assert(change_scene_to_file("res://scenes/DuelArena.tscn") == OK)
	await scene_changed
	await process_frame
	var arena := current_scene as DuelArena
	var old := arena.game_state
	assert(old.print_mode)
	TurnSteps.keep_opening(arena)
	await process_frame
	old.player_hp[0] = 18
	await _click(arena.btn_story_demo)
	assert(arena.has_node("LeaveDuelConfirm"))
	await _click(arena.find_child("KeepPlaying",true,false) as Button)
	assert(not arena.has_node("LeaveDuelConfirm") and arena.game_state == old and old.player_hp[0] == 18)
	for touch: bool in [false,true]:
		old = arena.game_state
		await _click(arena.btn_story_demo,touch)
		assert(arena.has_node("LeaveDuelConfirm"))
		await _click(arena.find_child("ConfirmLeave",true,false) as Button,touch)
		for i in 6: await process_frame
		arena = current_scene as DuelArena
		assert(arena and arena.game_state != old and arena.game_state.player_hp[0] == 30)
		assert(not arena.has_node("LeaveDuelConfirm") and not arena.effect_choice_open and not arena.ai_busy)
		assert(arena.game_state.can_mulligan())
		await _click(arena.opening_panel.find_child("Keep",true,false) as Button,touch)
		assert(not arena.game_state.can_mulligan() and not arena.opening_panel)
		TurnSteps.pass_start_ui(arena)
	old = arena.game_state
	old.trigger_loss(1,"重开回归")
	arena._refresh_ui()
	await _click(arena.btn_story_demo)
	for i in 6: await process_frame
	arena = current_scene as DuelArena
	assert(arena and arena.game_state != old and not arena.game_state.is_game_over)
	assert(arena.game_state.can_mulligan() and not arena.has_node("LeaveDuelConfirm"))
	print("PASS restart via mouse and touch, cancellation, opening controls and completed duel")
	quit()
