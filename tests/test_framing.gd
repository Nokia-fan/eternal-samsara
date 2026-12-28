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
	GameSettings.set_val("duel_full_cards",false,false)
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
	assert((board_star_slot.art.texture as AtlasTexture).region == star_wheel_slot)
	GameSettings.set_val("duel_full_cards",true,false)
	var full := board_star_slot.art.texture as AtlasTexture
	assert(full.atlas == star_wheel_tex and full.region == Rect2(Vector2.ZERO,star_wheel_tex.get_size()))
	arena.arena_mat.spotlight(null)
	await create_timer(0.45).timeout
	await capture("table-focus")
	await _check_battle_faces(arena)
	print("FRAMING PASS")
	quit()

func capture(id: String) -> void:
	if DisplayServer.get_name() != "headless":
		await create_timer(0.3).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/ew-"+id+".png")

func _check_battle_faces(arena: DuelArena) -> void:
	# 在不改变战场容器的前提下测试最小战位和宽屏战位。
	var probe := load("res://scenes/BoardSlot.tscn").instantiate() as BoardSlot
	root.add_child(probe)
	probe.set_full_cards(true)
	var test_card := CardDatabase.get_card("M1-07")
	for extent: Vector2 in [Vector2(172,108),Vector2(260,150),Vector2(360,170)]:
		probe.size = extent
		for zone: Enums.ZoneType in [Enums.ZoneType.ATTACK_ZONE,Enums.ZoneType.DEFENSE_ZONE]:
			probe.zone_type = zone
			probe.set_unit(UnitInstance.new(test_card,0,0,zone))
			for tilt: float in [0.0,1.0]:
				probe.set_perspective(tilt,0.105,1.0)
				var rect := probe.art.get_transform() * Rect2(Vector2.ZERO,probe.art.size)
				assert(Rect2(Vector2.ZERO,extent).grow(0.5).encloses(rect))
				assert(not rect.intersects(probe.badge.get_rect()))
				assert(not rect.intersects(probe._caption.get_rect()))
				assert(not rect.intersects(probe._attribute.get_rect()))
				assert((rect.size.x > rect.size.y) == (zone == Enums.ZoneType.DEFENSE_ZONE))
	Frame.config.set_value("slot",test_card.id,Vector2(0.1,0.15))
	probe.set_full_cards(false)
	probe.clear_slot()
	probe.set_unit(UnitInstance.new(test_card,0,0,Enums.ZoneType.DEFENSE_ZONE))
	var cropped := probe.art.texture as AtlasTexture
	assert(probe.art.rotation == 0 and cropped.region == Frame.region(cropped.atlas,"slot",Vector2.ZERO,test_card.id))
	probe.set_full_cards(true)
	assert(is_equal_approx(probe.art.rotation,PI * 0.5))
	probe.set_full_cards(false)
	assert((probe.art.texture as AtlasTexture).region == cropped.region)
	probe.set_full_cards(true)
	Frame.config.erase_section_key("slot",test_card.id)
	probe.clear_slot()
	probe.set_unit(UnitInstance.new(test_card,0,0,Enums.ZoneType.DEFENSE_ZONE))
	assert(is_equal_approx(probe.art.rotation,PI * 0.5))
	probe.set_unit(UnitInstance.new(CardDatabase.get_card("M1-25"),0,0,Enums.ZoneType.DEFENSE_ZONE))
	assert(probe.art.rotation == 0 and probe.art.anchor_right == 1 and probe.art.material == probe._tilt_mat)
	probe.queue_free()
	var source := arena.p0_atk_slots[0]
	var guard := arena.p1_def_slots[1]
	var card := source.occupying_unit.card_data
	var unit := UnitInstance.new(card,1,1,Enums.ZoneType.DEFENSE_ZONE)
	guard.set_unit(unit)
	for tilt: float in [0.0,1.0]:
		arena._apply_tilt_frame(tilt)
		for slot: BoardSlot in [source,guard]:
			var face := slot.art
			var tex := face.texture as AtlasTexture
			assert(tex.region == Rect2(Vector2.ZERO,tex.atlas.get_size()))
			var bounds := face.get_transform() * Rect2(Vector2.ZERO,face.size)
			assert(Rect2(Vector2.ZERO,slot.size).grow(0.5).encloses(bounds))
			assert((bounds.size.x > bounds.size.y) == (slot == guard))
			assert(is_equal_approx(face.size.aspect(),tex.get_size().aspect()))
			assert(slot._caption.rotation == 0 and slot.badge.rotation == 0)
			assert(not bounds.intersects(slot.badge.get_rect()))
			assert(not bounds.intersects(slot._caption.get_rect()))
			assert(not bounds.intersects(slot._attribute.get_rect()))
	arena._apply_tilt_frame(0.0)
	unit.face_down = true
	guard.set_unit(unit)
	assert(guard.art.texture == BoardSlot.CARD_BACK and guard.art.rotation == 0.0)
	assert(not guard.badge.visible and not guard._caption.visible)
	unit.face_down = false
	guard.set_unit(unit)
	assert(is_equal_approx(guard.art.rotation,PI * 0.5))
	GameSettings.set_val("duel_full_cards",false,false)
	assert(guard.art.rotation == 0 and guard.occupying_unit == unit)
	assert(guard.art.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	await capture("artwork")
	if DisplayServer.get_name() != "headless":
		(arena.get_node("SidePanel/Toolbar/BtnSettings") as Button).pressed.emit()
		var dialog := arena.get_node("SettingsDialogOverlay")
		var tabs := dialog.find_children("*","TabContainer",true,false)[0] as TabContainer
		tabs.current_tab = 1
		await capture("card-style")
		(dialog.find_child("Dismiss",true,false) as Button).pressed.emit()
		await create_timer(0.4).timeout
	GameSettings.set_val("duel_full_cards",true,false)
	assert(is_equal_approx(guard.art.rotation,PI * 0.5))
	await capture("guard")
	var before := source.get_global_rect()
	var hp: int = unit.current_dp
	GameSettings.set_val("reduce_motion",false,false)
	arena._strike(source,guard,3,source.occupying_unit)
	var fx := arena._combat_motion
	fx.timeline.pause()
	assert(fx.attacker and fx.defender)
	assert(source.art.self_modulate.a == 0 and guard.art.self_modulate.a == 0)
	assert(fx.attacker.position.is_equal_approx(fx.origin) and not fx._hit.visible)
	fx._sample(fx.WINDUP)
	assert(fx.attacker.scale.x > 1.0 and fx.attacker.position.distance_to(fx.goal) > fx.origin.distance_to(fx.goal))
	fx._sample(fx.contact - 0.001)
	assert(not fx._hit.visible)
	fx._sample(fx.contact)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/ew-strike.png")
	var contact_point := fx.attacker.position
	assert(fx._hit.visible and fx._hit.text == "−3")
	assert(contact_point.distance_to(fx.goal) < 0.28 * fx.origin.distance_to(fx.goal))
	fx._sample(fx.contact + fx.freeze * 0.8)
	assert(fx.attacker.position.is_equal_approx(contact_point))
	assert((fx.defender.position - fx.goal).dot(fx.goal - fx.origin) > 0.0)
	assert(source.get_global_rect() == before and unit.current_dp == hp)
	fx._sample(fx.contact + fx.freeze + fx.RETURN + 0.001)
	assert(fx.attacker.position.is_equal_approx(fx.origin))
	assert(guard.art.self_modulate.a == 1 and source.art.self_modulate.a == 1)
	# 直击提示消失后，生命数字会横移。命中点必须与它的新位置一致。
	arena._strike(source,arena.p1_hp_label,7)
	fx = arena._combat_motion
	fx.timeline.pause()
	assert(fx.attacker and not fx.defender)
	arena.p1_hp_label.position.x += 24
	fx._sample(fx.contact)
	assert(fx.goal.is_equal_approx(arena.p1_hp_label.get_global_rect().get_center()))
	assert(fx.attacker.position.distance_to(fx.goal) < 0.28 * fx.origin.distance_to(fx.goal))
	arena.p1_hp_label.position.x -= 24
	arena._strike(source,guard,4)
	fx = arena._combat_motion
	fx.timeline.pause()
	guard.clear_slot()
	fx._sample(fx.contact)
	assert(fx.defender.modulate.a == 1.0)
	fx._sample(fx.contact + 0.25)
	assert(fx.defender.modulate.a == 0.0)
	guard.set_unit(unit)
	assert(guard.art.self_modulate.a == 1.0)
	arena._clear_combat_motion()
	assert(source.art.self_modulate.a == 1.0)
	arena._strike(guard,source,5)
	fx = arena._combat_motion
	assert(fx.attacker and fx.defender)
	await create_timer(1.0 * GameSettings.get_anim_scale() + 0.2).timeout
	assert(not is_instance_valid(fx) and guard.art.self_modulate.a == 1.0)
	arena._strike(source,guard,0,unit)
	assert(not arena._combat_motion.attacker)
	GameSettings.set_val("reduce_motion",true,false)
	arena._strike(guard,arena.p0_hp_label,0)
	fx = arena._combat_motion
	assert(fx.get_child_count() == 1 and fx.get_child(0) is Label)
	assert(fx.get_child(0).text == "0" and fx.get_child(0).mouse_filter == Control.MOUSE_FILTER_IGNORE)
	await create_timer(0.8 * GameSettings.get_anim_scale() + 0.2).timeout
	assert(not is_instance_valid(fx))
	guard.clear_slot()
	assert(guard.art.rotation == 0.0 and not guard.art.visible)
