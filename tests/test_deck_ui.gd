extends SceneTree
## 构筑与 AI 组牌界面的输入、卡图与备牌回归。只操作唯一命名的临时卡组。

const Presets := preload("res://scenes/AIPresets.gd")
const Workspace := preload("res://scenes/DeckWorkspace.gd")
const Index := preload("res://scenes/PrintIndex.gd")
const Prints := preload("res://scenes/PrintShowcase.gd")
const Scans := preload("res://scenes/ScanArt.gd")
const LocalPrintQueue := preload("res://scenes/LocalPrintQueue.gd")
var _passed := 0

func _init() -> void:
	_run.call_deferred()

func _click(button: Control) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = button.get_global_rect().get_center()
		event.global_position = event.position
		event.pressed = pressed
		root.push_input(event, true)

func _wheel(control: Control) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_WHEEL_DOWN
	event.position = control.get_global_rect().get_center()
	event.global_position = event.position
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)

func _escape() -> void:
	var event := InputEventAction.new()
	event.action = &"ui_cancel"
	event.pressed = true
	root.push_input(event, true)

func _drag(start: Vector2, end: Vector2, cancel: bool = false) -> void:
	var touch := InputEventScreenTouch.new()
	touch.position = start
	touch.pressed = true
	root.push_input(touch, true)
	var move := InputEventScreenDrag.new()
	move.position = end
	move.relative = end - start
	root.push_input(move, true)
	touch.position = end
	touch.pressed = false
	touch.canceled = cancel
	root.push_input(touch, true)

func _shot(label: String) -> void:
	var folder := OS.get_environment("EW_DECK_SHOTS")
	if folder.is_empty() or DisplayServer.get_name() == "headless":
		return
	await create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image().save_png(folder.path_join(label + ".png"))
	assert(result == OK)

func _check_sides(preset: Dictionary) -> void:
	var key := DeckManager.next_available_deck_name("ui_test_%d" % Time.get_ticks_usec())
	var next := DeckManager.next_available_deck_name(key + "_renamed")
	# 本套预组限定幻典战灵，先验证两张异主题备牌确实会被判为不合法。
	var side := ["M9-05", "M9-51"]
	assert(not DeckManager.validate_deck(preset.main, preset.extra, ["M1-01", "M1-02"]).is_legal)
	assert(DeckManager.validate_deck(preset.main, preset.extra, side).is_legal)
	assert(DeckManager.save_deck_to_file(key, preset.main, preset.extra, side))
	assert(DeckManager.rename_deck_file(key, next))
	var reloaded := DeckManager.load_deck_from_file(next)
	assert(reloaded.success and reloaded.side == side)
	var info := _saved_info(next)
	assert(info.is_legal and info.side_count == 2)
	# 每种两张，前十五张合法。第十六张只触发备牌上限，避免混入同名超量。
	var oversized: Array[String] = []
	for id: String in ["M9-05", "M9-51", "M9-24", "M10-53", "M11-27", "M11-50", "M12-34", "M13-01"]:
		oversized.append_array([id, id])
	var full := oversized.slice(0, DeckManager.MAX_SIDE_DECK_SIZE)
	assert(DeckManager.save_deck_to_file(next, preset.main, preset.extra, full))
	info = _saved_info(next)
	assert(info.is_legal and info.side_count == DeckManager.MAX_SIDE_DECK_SIZE)
	assert(oversized.size() == DeckManager.MAX_SIDE_DECK_SIZE + 1)
	assert(DeckManager.save_deck_to_file(next, preset.main, preset.extra, oversized))
	info = _saved_info(next)
	assert(not info.is_legal and info.side_count == oversized.size())
	assert(DeckManager.delete_deck_file(next))
	assert(not DeckManager.load_deck_from_file(key).success)
	_passed += 1

func _saved_info(key: String) -> Dictionary:
	for item: Dictionary in DeckManager.list_saved_decks_detailed():
		if item.file_key == key:
			return item
	return {}

func _check_presets() -> void:
	var page := preload("res://scenes/AIPresets.tscn").instantiate() as Presets
	root.add_child(page)
	await process_frame
	await process_frame
	await process_frame
	var first := page._presets[0]
	var restricted := page._presets.filter(func(row: Dictionary) -> bool: return row.id == "ai_huandian_1")
	assert(restricted.size() == 1)
	_check_sides(restricted[0])
	assert(page._selected_preset == first)
	assert(page._cover_rect.texture != null and page._cover_rect.get_meta("scan") == first.cover_id)
	assert(page._cover_rect.material == Workspace.print_material())
	assert(page._pending_covers.size() > 0 and page._pending_covers.size() < page._presets.size())
	await _shot("ai")
	var sample := page._card_panels[page._presets[1].id] as Button
	var start := sample.get_global_rect().get_center()
	_drag(start, start - Vector2(0, 78))
	await process_frame
	assert(page._left_scroll.scroll_vertical == 78 and page._selected_preset == first)
	page._left_scroll.scroll_vertical = 0
	await process_frame
	_drag(start, start, true)
	assert(page._selected_preset == first)
	_drag(start, start)
	assert(page._selected_preset == page._presets[1])
	_wheel(page._card_panels[first.id])
	await process_frame
	assert(page._left_scroll.scroll_vertical > 0)
	page._left_scroll.scroll_vertical = 0
	_click(page._filter_buttons["火"])
	await process_frame
	assert(not page._filtered.is_empty() and page._filtered.size() < page._presets.size())
	assert("火" in page._selected_preset.elements)
	page._search_edit.text = "this-preset-does-not-exist"
	page._search_edit.text_changed.emit(page._search_edit.text)
	assert(page._selected_preset.is_empty() and page._empty.visible and not page._details.visible)
	assert(not page._save_preset())
	await _shot("ai-empty")
	page._search_edit.text = "M8-18　未梦"
	page._search_edit.text_changed.emit(page._search_edit.text)
	_click(page._filter_buttons["全部"])
	await process_frame
	await process_frame
	assert(not page._filtered.is_empty() and page._selected_preset in page._filtered)
	assert("M8-18" in page._card_ids and page._current_id == "M8-18")
	assert(page._cover_rect.get_meta("scan") == "M8-18")
	assert(page._list_scroll.get_global_rect().intersects(page._rows["M8-18"].get_global_rect()))
	await _shot("ai-match")
	page._list_scroll.scroll_vertical = 0
	await process_frame
	var id: String = page._card_ids[1]
	_click(page._rows[id])
	assert(page._cover_rect.get_meta("scan") == id)
	assert(page._card_preview_label.text.contains(id))
	_click(page._zoom)
	await process_frame
	assert(page.has_node("PrintShowcase"))
	_escape()
	await process_frame
	assert(not page.has_node("PrintShowcase"))
	assert(root.gui_get_focus_owner() == page._zoom)
	_wheel(page._rows[id])
	await process_frame
	assert(page._list_scroll.scroll_vertical > 0)
	for code: String in ["S8-71", "S8-72", "S8-73", "S8-74", "S8-78", "SS-31-ALT1", "M4-53"]:
		page._search_edit.text = code
		page._search_edit.text_changed.emit(code)
		await process_frame
		await process_frame
		assert(page._current_id == code)
		var source := code + "v1" if code in ["S8-71", "S8-72", "S8-73", "S8-74"] else code
		assert(page._cover_rect.get_meta("scan") == source and page._cover_rect.texture)
		assert(source in page._reader_ids and code in page._card_ids)
		if CardDatabase.get_card(code).data_status == "ocr":
			assert("文字待核" in page._card_preview_label.text)
		if code == "S8-71":
			assert(not code in page._reader_ids)
			_click(page._zoom)
			await process_frame
			var face := page.get_node("PrintShowcase") as Prints
			assert(face._scan.get_meta("scan") == source and face._title.text.contains("王者之剑"))
			_escape()
			await process_frame
	# 现有预组未收加雷思和红心女王。只替换本次测试的预览列表，核对同名检索和实印版。
	page._rebuild_card_list(["S8-80v1", "M6-68"], [])
	var knight := CardDatabase.get_card("S8-80v1")
	assert(Index.matches(Index.deck_names(knight), Index.words("加雷恩 加雷思")))
	page._show_card_preview(knight)
	assert(page._cover_rect.get_meta("scan") == "S8-80" and "S8-80" in page._reader_ids)
	assert("加雷思" in page._card_preview_label.text and "加雷恩" in page._card_preview_label.text)
	page._show_card_preview(CardDatabase.get_card("M6-68"))
	assert(page._cover_rect.get_meta("scan") == "M6-68v1" and "M6-68v1" in page._reader_ids)
	page.queue_free()
	await process_frame
	_passed += 1

func _query(page: DeckBuilder, value: String, series: String = "*") -> void:
	page.series.select(page.indexed.find(series))
	page.search_edit.text = value
	page.filter_search = value
	page._refresh_catalog()
	await process_frame
	await process_frame

func _wait_for_tiles(queue: LocalPrintQueue) -> void:
	var until := Time.get_ticks_msec() + 10000
	while queue._task_id >= 0 and Time.get_ticks_msec() < until:
		await process_frame
	assert(queue._task_id < 0 and queue._pending.is_empty())

func _check_queue(page: DeckBuilder) -> void:
	var queue := page._local_prints
	var button := Button.new()
	page.add_child(button)
	Scans.clear_caches()
	queue.request(button, "SS-31")
	queue.cancel()
	queue.request(button, "SS-31-ALT1")
	await _wait_for_tiles(queue)
	assert(button.icon and button.icon == Scans._thumb_cache["SS-31-ALT1"])
	assert(not Scans._thumb_cache.has("SS-31"))
	button.icon = null
	queue.request(button, "M4-55")
	queue.forget(button)
	await _wait_for_tiles(queue)
	assert(button.icon == null and not Scans._thumb_cache.has("M4-55"))
	queue.request(button, "EL-15")
	await _wait_for_tiles(queue)
	assert(button.get_meta(&"scan") == "EL-15" and button.icon == Scans._thumb_cache["EL-15"])
	button.queue_free()

func _check_catalog(page: DeckBuilder) -> void:
	var original := page.main_deck_ids.duplicate()
	var middle := page.get_node("MainLayout/MiddleCol") as Control
	assert(not page._archive_mode and middle.visible)
	_click(page._mode_switch)
	await process_frame
	await process_frame
	assert(page._archive_mode and not middle.visible)
	assert(page._active_scan_ids.size() == Index.rows.size())
	for id: String in ["M1-149", "S6-07", "EL-15", "QX-108"]:
		assert(id in page._active_scan_ids)
	assert(not "MS-FIRE" in page._active_scan_ids and not "ST1-60" in page._active_scan_ids)
	await _wait_for_tiles(page._local_prints)
	await _shot("archive")
	var first := page.catalog_grid.get_child(0) as Button
	assert(first.icon and page._loaded_tiles.size() < page.BATCH_SIZE)
	assert(first.material == Workspace.print_material() and page.preview.material == first.material)
	var first_tex := first.icon
	page._load_more_btn.pressed.emit()
	await process_frame
	await process_frame
	assert(page.catalog_grid.get_child_count() == page.BATCH_SIZE * 2)
	var last := page.catalog_grid.get_child(page.BATCH_SIZE * 2 - 1) as Button
	assert(last.icon == null)
	page.catalog_scroll.scroll_vertical = int(last.position.y)
	page.catalog_scroll.scroll_vertical = 0
	page.catalog_scroll.scroll_vertical = int(last.position.y)
	await process_frame
	await _wait_for_tiles(page._local_prints)
	assert(last.icon and first.icon == null and first.get_meta("scan") == "")
	Scans._assign(first, first.tooltip_text.get_slice(" ", 0), first_tex)
	assert(first.icon == null)
	page.catalog_scroll.scroll_vertical = 0
	await process_frame
	assert(first.icon and last.icon == null)
	await _query(page, "S6-07")
	assert(page._source_id == "S6-07" and page.insp_name.text.contains("99%"))
	assert(not page.btn_add_main.get_parent().visible and not page._reader.disabled)
	_click(page._reader)
	await process_frame
	var read := page.get_node("PrintShowcase") as Prints
	assert(read._scan.get_meta("scan") == "S6-07" and read._title.text.contains("99%"))
	_escape()
	await process_frame
	assert(page._reader.has_focus() and not page.has_node("PrintShowcase"))
	await _query(page, "S11-D06")
	assert(page._reader.disabled and page._source_id.is_empty() and page.preview.texture == null)
	Scans._assign(page.preview, "S6-07", first_tex)
	assert(page.preview.texture == null)
	await _query(page, "EL-15")
	assert(page._source_id == "EL-15" and page.preview.texture != null)
	await _query(page, "S8-71 政治和男人")
	assert(page._active_scan_ids == ["S8-71"] and page._source_id == "S8-71")
	assert(page.insp_name.text.contains("埃及艳后") and not page.btn_add_main.get_parent().visible)
	assert(page.insp_flavor.text.contains("政治和男人"))
	await _shot("different-print")
	await _query(page, "M6-68 日文")
	assert(page._source_id == "M6-68" and not page.btn_add_main.get_parent().visible)
	await _query(page, "S8-80 加雷恩")
	assert(page._source_id == "S8-80" and "加雷思" in page.insp_name.text)
	assert("加雷恩" in page.insp_type_rarity.text and page.btn_add_main.get_parent().visible)
	await _query(page, "SS-31")
	assert("SS-31" in page._active_scan_ids and "SS-31-ALT1" in page._active_scan_ids)
	await _query(page, "M4-55")
	assert(page._source_id == "M4-55" and "M4-53" in page.insp_effects.text)
	assert(page.insp_name.text == "飞鸢—加藤" and "忍者" in page.insp_subtypes.text)
	assert(not page.btn_add_main.get_parent().visible)
	await _query(page, "M4-55 安桃丝")
	assert(page._active_scan_ids.is_empty())
	_click(page._mode_switch)
	await process_frame
	await process_frame
	assert(not page._archive_mode and middle.visible and page.series.selected == 0)
	for id: String in Index.DATA_ART:
		var card := CardDatabase.get_card(id)
		page._inspect_card(card)
		assert(page.inspected_card == card and page._source_id == Index.DATA_ART[id])
		assert(page.preview.texture and page.preview.get_meta("scan") == page._source_id)
	assert(Index.deck_art_id("M4-55") == "M4-53")
	await _query(page, "加雷思", "")
	assert(CardDatabase.get_card("S8-80") in page._active_cards)
	assert("加雷思" in page.insp_type_rarity.text and "加雷恩" in page.insp_name.text)
	await _query(page, "加雷恩", "")
	assert(CardDatabase.get_card("S8-80") in page._active_cards)
	await _query(page, "S8-71 王者之剑", "")
	assert(page._source_id == "S8-71v1" and page.preview.texture)
	page._drag_card = CardDatabase.get_card("S8-71")
	page._start_visual_drag(Vector2.ZERO)
	var ghost := page._drag_ghost.find_child("GhostArt", true, false) as TextureRect
	assert(ghost.get_meta("scan") == page._source_id and ghost.texture)
	assert(ghost.material == Workspace.print_material())
	page._finish_visual_drag(Vector2.ZERO)
	for series: String in ["EL", "GG", "S11"]:
		await _query(page, "", series)
		for card: CardData in page._active_cards:
			assert(card.series_code == series)
		if series == "EL":
			assert(page._active_cards.size() == 10)
		elif series == "GG":
			assert(CardDatabase.get_card("GG2015-04") in page._active_cards)
		else:
			assert(CardDatabase.get_card("S11C-20") in page._active_cards)
	_click(page._mode_switch)
	await process_frame
	_click(page._mode_switch)
	await process_frame
	assert(page.indexed[page.series.selected] == "S11")
	assert(not page.indexed.has("EL-G1"))
	await _query(page, "", "MS")
	assert(page._active_cards.size() == 6 and page._reader.disabled and page.preview.texture)
	await _query(page, "", "")
	assert(page.main_deck_ids == original)
	_passed += 1

func _check_small_layout(page: DeckBuilder) -> void:
	# 固定设计尺寸下分别对应 844 × 390、640 × 360、960 × 540 的触摸窗口。
	var saved := Workspace._touch_target
	var line := page.main_deck_container.get_child(0) as DeckBuilder.DeckLine
	var first := page.inspected_card
	for target: int in [133, 144, 96]:
		Workspace._touch_target = target
		page._fit_controls()
		await process_frame
		await process_frame
		var short := target > 96
		assert(page.inspected_card == first and line == page.main_deck_container.get_child(0))
		assert(line.cost.visible != short and line.number.visible != short)
		assert(("门槛" in line.title.text) == short)
		assert(page._filter_toggle.visible == short and page._compact_filters.visible != short)
		assert(page._rename_action.get_parent().name == ("Row2" if short else "Row1"))
		assert(page.legality_badge.text.contains("\n") == short)
		assert(page._safe.get_global_rect().encloses(page.inspector_panel.get_global_rect()))
		assert(page.catalog_grid.columns == (4 if short else 5))
		for button: Button in [page.btn_add_side, page._rename_action, page._mode_switch, line.title]:
			assert(minf(button.size.x, button.size.y) >= target)
		for index in page.deck_tabs.get_tab_count():
			var rect := page.deck_tabs.get_tab_bar().get_tab_rect(index)
			assert(minf(rect.size.x, rect.size.y) >= target)
		if short:
			_click(page._filter_toggle)
			await process_frame
			await process_frame
			assert(page._advanced_filters.visible and page._compact_filters.visible)
			assert(not page._load_more_btn.visible and page.catalog_scroll.size.y >= 202)
			_click(page._filter_toggle)
			await process_frame
			assert(not page._advanced_filters.visible and page._load_more_btn.visible)
	Workspace._touch_target = saved
	page._fit_controls()
	await process_frame
	await process_frame

func _check_touch_choices(page: DeckBuilder) -> void:
	var current := page.series.selected
	var point := page.series.get_global_rect().get_center()
	_drag(point, point, true)
	await process_frame
	assert(not page.has_node("TouchChoices") and not page.series.get_popup().visible)
	_drag(point, point)
	await process_frame
	await process_frame
	var choices := page.get_node("TouchChoices") as DeckBuilder.Choices
	assert(choices and choices._choices.size() == page.series.item_count)
	assert(not page.series.get_popup().visible and choices._grid.columns == 3)
	var pos := choices._scroll.get_global_rect().get_center()
	_drag(pos, pos - Vector2(0, 238))
	await process_frame
	assert(page.series.selected == current and choices._scroll.scroll_vertical == 238)
	_escape()
	await process_frame
	assert(not page.has_node("TouchChoices") and root.gui_get_focus_owner() == page.series)
	page.series.select(page.indexed.find("S8"))
	_drag(point, point)
	await process_frame
	await process_frame
	await process_frame
	choices = page.get_node("TouchChoices")
	assert(choices._scroll.scroll_vertical > 0)
	assert(choices._scroll.get_global_rect().intersects(choices._selection.get_global_rect()))
	var chosen := choices._choices[page.indexed.find("S7")]
	choices._scroll.ensure_control_visible(chosen)
	await process_frame
	_click(chosen)
	await process_frame
	assert(not page.has_node("TouchChoices") and page.indexed[page.series.selected] == "S7")
	assert(page._active_cards.size() > 0 and page.inspected_card.id.begins_with("S7-"))
	page.series.select(current)
	page.series.item_selected.emit(current)
	await process_frame
	await process_frame

func _check_builder() -> void:
	var page := preload("res://scenes/DeckBuilder.tscn").instantiate() as DeckBuilder
	root.add_child(page)
	await process_frame
	await process_frame
	assert(page._safe.get_global_rect().encloses(page.inspector_panel.get_global_rect()))
	assert(page._compact_filters.visible == (Workspace.compact() and not Workspace.short_screen()))
	assert(page.preview.texture != null)
	assert(page.deck_tabs.get_tab_count() == 3)
	await _shot("builder")
	await _check_small_layout(page)
	await _check_touch_choices(page)
	await _check_catalog(page)
	var picker: OptionButton = page._pickers[page.element_filter_bar]
	picker.item_selected.emit(2)
	assert(page.filter_element == Enums.Element.WATER)
	picker.item_selected.emit(0)
	assert(page.filter_element == -1)
	page._create_blank_deck_named("UI 回归测试")
	await process_frame
	var tile := page.catalog_grid.get_child(0) as Button
	var start := tile.get_global_rect().get_center()
	var target := (page.get_node("MainLayout/MiddleCol") as Control).get_global_rect().get_center()
	_drag(start, start + Vector2(0, -68))
	await process_frame
	assert(page.catalog_scroll.scroll_vertical == 68 and page.main_deck_ids.is_empty())
	# Web 会先用模拟鼠标改变滚动条。一次手势只按手指实际移动距离计算。
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = Vector2(48, 230)
	page.catalog_scroll.gui_input.emit(touch)
	var move := InputEventScreenDrag.new()
	move.relative = Vector2(0, -80)
	for step in 2:
		page.catalog_scroll.scroll_vertical += 160
		move.position = touch.position + move.relative * (step + 1)
		page.catalog_scroll.gui_input.emit(move)
		assert(page.catalog_scroll.scroll_vertical == 68 + 80 * (step + 1))
	touch.pressed = false
	touch.position = move.position
	page.catalog_scroll.gui_input.emit(touch)
	page.catalog_scroll.scroll_vertical = 0
	_drag(start, target, true)
	assert(page.main_deck_ids.is_empty())
	_drag(start, target)
	await process_frame
	assert(page.main_deck_ids.size() == 1)
	assert(not page._drag_active and not page._drag_ghost.visible)
	_click(page.btn_add_main)
	assert(page.main_deck_ids.size() == 2)
	_click(page.btn_add_side)
	assert(page.side_deck_ids.size() == 1)
	page.import_dialog.show()
	await process_frame
	assert(page._dim_import.visible and page.import_text_edit.has_focus())
	_click(page.btn_add_main)
	assert(page.main_deck_ids.size() == 2)
	_escape()
	await process_frame
	assert(not page._dim_import.visible)
	page._on_load_pressed()
	await process_frame
	assert(page._saved_dialog.is_ancestor_of(root.gui_get_focus_owner()))
	_escape()
	await process_frame
	assert(not is_instance_valid(page._saved_dialog))
	page._on_new_deck_pressed()
	await process_frame
	assert(page._name_dialog.is_ancestor_of(root.gui_get_focus_owner()))
	_escape()
	await process_frame
	assert(page.main_deck_ids.size() == 2)
	assert(page.get_node("MainLayout").focus_behavior_recursive == Control.FOCUS_BEHAVIOR_INHERITED)
	page._show_toast("第一条提示")
	var old := page._toast_tween
	page._show_toast("第二条提示")
	assert(not old.is_valid() and page.toast_label.text == "第二条提示")
	await _check_queue(page)
	var queue := page._local_prints
	page._switch_catalog()
	assert(queue._task_id >= 0)
	root.remove_child(page)
	assert(queue._task_id < 0 and queue._pending.is_empty())
	page.free()
	await process_frame
	_passed += 1

func _run() -> void:
	await _check_presets()
	await _check_builder()
	if _passed != 4:
		quit(1)
		return
	print("PASS deck UI, matching print editions, bounded grid, filters, scroll, focus, touch, side deck")
	quit()
