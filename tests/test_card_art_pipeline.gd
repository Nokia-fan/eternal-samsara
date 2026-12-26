extends SceneTree

const UnitInstance := preload("res://core/UnitInstance.gd")

func _init() -> void:
	run.call_deferred()

func run() -> void:
	CardDatabase.initialize()
	var arena: DuelArena = load("res://scenes/DuelArena.tscn").instantiate()
	root.add_child(arena)
	TurnSteps.keep_opening(arena)
	await process_frame
	arena.game_state.print_mode = true
	arena.game_state.current_turn = 3
	arena.game_state.current_phase = Enums.Phase.ACTION
	arena.game_state.active_player_id = 0
	var card := CardDatabase.get_card("M1-08")
	var unit := UnitInstance.new(card,0,1,Enums.ZoneType.ATTACK_ZONE)
	assert(arena.game_state.boards[0].place_unit(unit,Enums.ZoneType.ATTACK_ZONE,1))
	arena._refresh_ui()
	arena.inspected_zone = "field"
	arena._preview(card,0)
	arena.arena_mat.spotlight(null)
	await create_timer(0.4).timeout
	var source := CardDatabase.get_art_texture(card)
	var slot := arena.p0_atk_slots[1]
	var field_crop := slot.art.texture as AtlasTexture
	assert(field_crop != null)
	assert(is_same(field_crop.atlas,source), "battlefield crop must use the inspector's exact source texture")
	assert(is_same(arena.preview.texture,source), "inspector must use the same source texture")
	assert(slot.art.modulate == Color.WHITE, "field art must keep source colors")
	assert(slot.art.self_modulate == Color.WHITE, "field art must not add a color tint")
	assert(arena.preview.modulate == Color.WHITE, "inspector art must not be caught in a color fade")
	print("M1-08 same texture ", card.art_path, " region ", field_crop.region)
	print("BOARD_RECT ", slot.art.get_global_rect(), " PREVIEW_RECT ", arena.preview.get_global_rect())
	await RenderingServer.frame_post_draw
	var screen_image := root.get_texture().get_image()
	screen_image.save_png("/tmp/ew-m1-08-same-card-full.png")
	var source_image := source.get_image()
	var fitted_scale: float = minf(arena.preview.size.x/source.get_width(),arena.preview.size.y/source.get_height())
	var fitted_origin: Vector2 = arena.preview.global_position+(arena.preview.size-Vector2(source.get_size())*fitted_scale)*0.5
	for sample: Vector2 in [Vector2(0.25,0.25),Vector2(0.5,0.5),Vector2(0.75,0.5),Vector2(0.5,0.75)]:
		var sx: int = int(field_crop.region.position.x+sample.x*field_crop.region.size.x)
		var sy: int = int(field_crop.region.position.y+sample.y*field_crop.region.size.y)
		var board_pixel := Vector2i(roundi(slot.art.global_position.x+sample.x*slot.art.size.x),roundi(slot.art.global_position.y+sample.y*slot.art.size.y))
		var detail_pixel := Vector2i(roundi(fitted_origin.x+sx*fitted_scale),roundi(fitted_origin.y+sy*fitted_scale))
		var field_color := screen_image.get_pixelv(board_pixel)
		var detail_color := screen_image.get_pixelv(detail_pixel)
		assert(absf(field_color.r-detail_color.r)<0.08 and absf(field_color.g-detail_color.g)<0.08 and absf(field_color.b-detail_color.b)<0.08, "same source region should render at matching color in the field and inspector")
		print("COLOR_SAMPLE ",sample," source ",source_image.get_pixel(sx,sy)," field ",field_color," detail ",detail_color)
	var card_origin := fitted_origin
	var card_size := Vector2(source.get_size())*fitted_scale
	var card_rect := Rect2i(Vector2i(card_origin),Vector2i(card_size))
	var slot_rect := Rect2i(Vector2i(slot.get_global_position()),Vector2i(slot.size))
	var compare_size := Vector2i(slot_rect.size.x+card_rect.size.x+40,card_rect.size.y+40)
	screen_image.convert(Image.FORMAT_RGBA8)
	var comparison := Image.create(compare_size.x,compare_size.y,false,Image.FORMAT_RGBA8)
	comparison.fill(Color("101923"))
	comparison.blit_rect(screen_image,slot_rect,Vector2i(20,(compare_size.y-slot_rect.size.y)/2))
	comparison.blit_rect(screen_image,card_rect,Vector2i(20+slot_rect.size.x+20,20))
	comparison.save_png("/tmp/ew-m1-08-color-compare.png")
	print("PASS same-card art source and color pipeline")
	quit()
