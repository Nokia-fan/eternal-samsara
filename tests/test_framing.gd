extends SceneTree

const Frame := preload("res://scenes/ArtFraming.gd")

func _init() -> void:
	run.call_deferred()

func run() -> void:
	var ui := load("res://scenes/DeckBuilder.tscn").instantiate() as DeckBuilder
	root.add_child(ui)
	await create_timer(0.4).timeout
	var c := CardDatabase.get_card("M1-04")
	ui._inspect_card(c)
	var tex := ui.preview.texture
	var slot := Frame.region(tex,"slot")
	assert(slot.position.y < tex.get_height()*0.05)
	ui._inspect_card(CardDatabase.get_card("M8-01"))
	var star_wheel_slot := Frame.region(ui.preview.texture,"slot")
	assert(CardDatabase.get_card("M8-01").art_path.ends_with("M8-01.webp"))
	assert(star_wheel_slot.position.x >= ui.preview.texture.get_width()*0.17-0.01)
	assert(star_wheel_slot.end.x <= ui.preview.texture.get_width()*0.83+0.01)
	assert(is_equal_approx(star_wheel_slot.size.x,ui.preview.texture.get_width()*0.66))
	assert(is_equal_approx(star_wheel_slot.size.y,ui.preview.texture.get_height()*0.56))
	assert(star_wheel_slot.position.y >= -0.01)
	assert(star_wheel_slot.end.y <= ui.preview.texture.get_height()*0.61+0.01)
	var loaded_frame_config := Frame.config
	Frame.config = ConfigFile.new()
	Frame.config.set_value("slot","M8-01",Vector2.ZERO)
	var clamped_star_wheel_slot := Frame.region(ui.preview.texture,"slot")
	assert(clamped_star_wheel_slot.position.x >= ui.preview.texture.get_width()*0.17-0.01)
	assert(clamped_star_wheel_slot.end.x <= ui.preview.texture.get_width()*0.83+0.01)
	Frame.config = loaded_frame_config
	var star_wheel_background := Frame.region(ui.preview.texture,"background")
	assert(star_wheel_background.position.x >= ui.preview.texture.get_width()*0.17)
	assert(star_wheel_background.end.x <= ui.preview.texture.get_width()*0.83)
	var whale := CardDatabase.get_card("M8-28")
	assert(whale.art_path.ends_with("M8-28.webp"))
	var whale_tex := load(whale.art_path) as Texture2D
	var whale_slot := Frame.region(whale_tex,"slot")
	assert(whale_slot.position.y > whale_tex.get_height()*0.15)
	assert(whale_slot.end.y > whale_tex.get_height()*0.38)
	ui._inspect_card(c)
	Frame.path = "user://test-framing.cfg"
	Frame.config = ConfigFile.new()
	var original := Frame.region(tex,"background")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	ui.preview.gui_input.emit(click)
	var editor := ui.get_child(-1).get_child(-1) as Frame
	editor._choose("战位取景")
	await capture("focus")
	editor._gui_input(click)
	var drag := InputEventMouseMotion.new()
	drag.relative = Vector2(12,60)
	editor._gui_input(drag)
	editor._choose("保存位置")
	Frame.config = ConfigFile.new()
	assert(Frame.config.load(Frame.path) == OK)
	assert(Frame.region(tex,"slot").position.y > slot.position.y)
	assert(Frame.region(tex,"background") == original)
	editor._choose("战位取景")
	editor._choose("恢复默认")
	assert(Frame.region(tex,"slot") == slot)
	editor._choose("关闭")
	ui._inspect_card(CardDatabase.get_card("M8-01"))
	assert(ui.insp_flavor.text.contains("童年"))
	await capture("lore")
	ui.queue_free()
	await process_frame
	var arena: DuelArena = load("res://scenes/DuelArena.tscn").instantiate()
	root.add_child(arena)
	TurnSteps.keep_opening(arena)
	await process_frame
	var zone := Enums.ZoneType.ATTACK_ZONE
	for i in 6:
		var owner := i / 3
		var card := CardDatabase.get_card(["M1-04","M1-20","M8-01","M1-149","M8-03","M1-54"][i])
		assert(arena.game_state.boards[owner].place_unit(UnitInstance.new(card,owner,i%3,zone),zone,i%3))
	arena._refresh_ui()
	var board_star_slot := arena.p0_atk_slots[2]
	assert(board_star_slot.art.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	assert(board_star_slot.portrait_backdrop.visible)
	board_star_slot.occupying_unit.has_attacked_this_turn = true
	board_star_slot.update_visuals()
	assert(board_star_slot.art.modulate == Color.WHITE)
	board_star_slot.occupying_unit.has_attacked_this_turn = false
	var star_wheel := CardDatabase.get_card("M8-01")
	arena._preview(star_wheel)
	var star_wheel_tex := load(star_wheel.art_path) as Texture2D
	arena.arena_mat.spotlight(star_wheel_tex)
	await create_timer(0.5).timeout
	assert((arena.p0_atk_slots[2].art.texture as AtlasTexture).region == star_wheel_slot)
	arena.arena_mat.spotlight(null)
	await create_timer(0.45).timeout
	await capture("table-focus")
	print("FRAMING PASS")
	quit()

func capture(id: String) -> void:
	if DisplayServer.get_name() != "headless":
		await create_timer(0.3).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/ew-"+id+".png")
