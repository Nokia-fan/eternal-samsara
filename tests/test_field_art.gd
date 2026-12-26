extends SceneTree

func _init() -> void:
	run.call_deferred()

func run() -> void:
	var arena: DuelArena = load("res://scenes/DuelArena.tscn").instantiate()
	root.add_child(arena)
	TurnSteps.keep_opening(arena)
	await process_frame
	var button := arena.foundations[0].get_node("FieldPreview") as Button
	var mat := arena.arena_mat
	var board: BoardState = arena.game_state.boards[0]
	for i in 3:
		if i == 0:
			for down: bool in [true, false]:
				var click := InputEventMouseButton.new()
				click.position = button.get_global_rect().get_center()
				click.button_index = MOUSE_BUTTON_LEFT
				click.pressed = down
				root.push_input(click, true)
		else:
			button.pressed.emit()
		assert(board.formation_slot == null)
		assert(mat.requested[0].resource_path == CardDatabase.get_card(arena.FIELD_ART[i]).art_path)
	arena._cycle_field(1)
	await create_timer(0.65).timeout
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/field-art.png")
	button.pressed.emit()
	assert(mat.requested[0] == null and mat.requested[1] != null)
	button.pressed.emit()
	board.deploy_formation(CardDatabase.get_card("M1-145"))
	arena._refresh_ui()
	assert(mat.requested[0].resource_path == CardDatabase.get_card("M1-145").art_path)
	board.formation_slot = null
	arena._refresh_ui()
	assert(mat.requested[0] == null)
	arena._init_new_game()
	await create_timer(0.4).timeout
	assert(mat.fields[1] == null and mat.fields[0] == null)
	print("PASS field backgrounds")
	quit()
