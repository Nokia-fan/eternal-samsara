extends SceneTree

func _init() -> void:
	run.call_deferred()

func run() -> void:
	var ui := load("res://scenes/DeckBuilder.tscn").instantiate() as DeckBuilder
	root.add_child(ui)
	await create_timer(0.45).timeout
	var grid := ui.catalog_grid
	var scroll := ui.catalog_scroll
	var first_card := grid.get_child(0) as Button
	assert(first_card.icon != null, "print card catalog button must render the card art")
	var first_id := first_card.tooltip_text.get_slice(" ",0)
	assert(is_same(first_card.icon,CardDatabase.get_art_texture(CardDatabase.get_card(first_id))), "catalog tile and inspector must share the exact card texture")
	await RenderingServer.frame_post_draw
	var screenshot := root.get_texture().get_image()
	screenshot.convert(Image.FORMAT_RGBA8)
	var catalog_rect := Rect2i(Vector2i(ui.catalog_scroll.global_position),Vector2i(ui.catalog_scroll.size))
	var inspector_rect := Rect2i(Vector2i(ui.inspector_panel.global_position),Vector2i(ui.inspector_panel.size))
	var compare_size := Vector2i(catalog_rect.size.x+inspector_rect.size.x+24,maxi(catalog_rect.size.y,inspector_rect.size.y)+24)
	var comparison := Image.create(compare_size.x,compare_size.y,false,Image.FORMAT_RGBA8)
	comparison.fill(Color("101923"))
	comparison.blit_rect(screenshot,catalog_rect,Vector2i(8,12))
	comparison.blit_rect(screenshot,inspector_rect,Vector2i(16+catalog_rect.size.x,12))
	comparison.save_png("/tmp/ew-deckbuilder-grid-compare.png")
	print("GRID_RECT ",catalog_rect," INSPECTOR_RECT ",inspector_rect)
	var pos := (grid.get_child(0) as Button).get_global_rect().get_center()
	print("count ",grid.get_child_count()," position ",pos," first ",grid.get_child(0).tooltip_text)
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	root.push_input(motion,true)
	var wheel := InputEventMouseButton.new()
	wheel.position = pos
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	root.push_input(wheel,true)
	await process_frame
	print("wheel ",scroll.scroll_vertical)
	assert(scroll.scroll_vertical > 0)
	var before := scroll.scroll_vertical
	var touch := InputEventScreenTouch.new()
	touch.position = pos + Vector2(0,120)
	touch.pressed = true
	root.push_input(touch,true)
	var drag := InputEventScreenDrag.new()
	drag.relative = Vector2(0,-70)
	drag.position = touch.position + drag.relative
	root.push_input(drag,true)
	touch.position = drag.position
	touch.pressed = false
	root.push_input(touch,true)
	await process_frame
	print("drag ",scroll.scroll_vertical)
	assert(scroll.scroll_vertical > before)
	var expected_prints := 0
	for card: CardData in CardDatabase.get_all_cards():
		if CardData.is_print_id(card.id): expected_prints += 1
	assert(ui._active_cards.size() == expected_prints)
	assert(grid.get_child_count() == ui.BATCH_SIZE and ui._load_more_btn.visible)
	ui._load_more_btn.pressed.emit()
	await process_frame
	assert(grid.get_child_count() == ui.BATCH_SIZE * 2)
	for row in range(0,grid.get_child_count(),5):
		scroll.scroll_vertical = int(grid.get_child(row).position.y)
		await process_frame
		for idx in range(row,mini(row+5,grid.get_child_count())):
			assert(grid.get_child(idx).icon != null)
	ui.series.select(ui.indexed.find("MS"))
	ui._refresh_catalog()
	await create_timer(0.4).timeout
	assert(grid.get_child_count() == 6)
	for card: Button in grid.get_children():
		assert(card.icon != null and card.tooltip_text.begins_with("MS-"))
	ui.series.select(0)
	ui.filter_search = "alpha"
	ui._refresh_catalog()
	for code in ["G2-117","M2-52","CB-01"]:
		assert(CardDatabase.get_card(code) in ui._active_cards)
	ui.series.select(ui.indexed.find("阿尔法"))
	ui.filter_search = ""
	ui._refresh_catalog()
	assert(grid.get_child_count() == 3)
	ui.series.select(ui.indexed.find("*"))
	ui.filter_search = "异画"
	ui._refresh_catalog()
	assert(grid.get_child_count() >= 2)
	ui.filter_search = ""
	ui.series.select(ui.indexed.find("同号版本"))
	ui._refresh_catalog()
	assert(ui._active_scan_ids.size() >= 34 and "M5-25" in ui._active_scan_ids and "M5-25v1" in ui._active_scan_ids)
	print("PASS catalog scroll and faces")
	quit()
