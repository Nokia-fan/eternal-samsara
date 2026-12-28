extends SceneTree
## 只使用内存中的 ConfigFile，不读写真实收藏。

const Album := preload("res://scenes/AlbumBrowser.gd")
const Shows := preload("res://scenes/PrintShowcase.gd")
const Scans := preload("res://scenes/ScanArt.gd")
const Catalog := preload("res://scenes/PackCatalog.gd")
const Index := preload("res://scenes/PrintIndex.gd")
const DB := preload("res://data/cards/CardDatabase.gd")

var _book: Album
var _button: Button
var _data := ConfigFile.new()

func _init() -> void:
	_run.call_deferred()

func _layout() -> void:
	await process_frame
	await process_frame
	await process_frame

func _press(target: Control, key: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var center := target.get_global_rect().get_center()
	for state: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = center
		event.global_position = center
		event.button_index = key
		event.pressed = state
		root.push_input(event, true)

func _swipe(cancel: bool) -> void:
	var from := (_book._grid.get_child(1) as Button).get_global_rect().get_center()
	var touch := InputEventScreenTouch.new()
	touch.position = from
	touch.pressed = true
	root.push_input(touch, true)
	var motion := InputEventScreenDrag.new()
	motion.relative = Vector2(-130, 0)
	motion.position = from + motion.relative
	root.push_input(motion, true)
	touch.position = motion.position
	touch.pressed = false
	touch.canceled = cancel
	root.push_input(touch, true)

func _action(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	root.push_input(event, true)

func _search(query: String) -> void:
	_book._search.text = query
	_book._search.text_changed.emit(query)
	await _layout()

func _shot(name: String) -> void:
	var dir := OS.get_environment("EW_DECK_SHOTS")
	if dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	await create_timer(0.22).timeout
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(dir.path_join(name + ".png")) == OK)

func _check_layout() -> void:
	var bounds := _book.get_global_rect().grow(2)
	for node: Control in [_book._grid, _book._dismiss, _book._series_select, _book._search, _book._next, _book._large, _book._pin, _book._title]:
		if node.is_visible_in_tree():
			assert(bounds.encloses(node.get_global_rect()), str(node.name))
	if _book._grid.visible:
		for tile: Control in _book._grid.get_children():
			assert(_book._grid.get_global_rect().grow(1).encloses(tile.get_global_rect()))
			var image := tile.get_node_or_null("Print") as TextureRect
			if image:
				assert(image.texture != null and image.texture != Album.BACK, str(tile.name))
				if tile.has_meta("id"):
					assert(image.material == _book._portrait.material and image.material is ShaderMaterial)
				assert(image.size.y > 100)
	assert(not _book._search.get_global_rect().intersects(_book._series_select.get_global_rect()))

func _check_index() -> void:
	assert(_book._scope == 1 and _book._results.size() == 12)
	assert(_book._owned["ST2-60"] == 6)
	assert(not _book._owned.has("ST1-60"))
	assert(_book._owned.has("旧号测试") and not _book._rows["旧号测试"].image)
	assert(_book._rows.has("M1-149") and not _book._rows.has("EL-G1-01"))
	for id: String in Catalog.ARCHIVE_TITLES:
		assert(_book._rows.has(id) and _book._rows[id].image)
	Scans.setup()
	for series: String in Scans.packs:
		for id: String in Scans.packs[series]:
			assert(_book._rows.has(Album.OLD_IDS.get(id, id)))
	for row: CardData in DB.get_all_playable_cards():
		if row.series_code != "MS":
			assert(_book._rows.has(Album.OLD_IDS.get(row.id, row.id)))
	assert(not _book._rows.has("MS-FIRE") and _book._rows["M13-79"].image)
	assert(_book._grid.get_child_count() == Album.PAGE_SIZE)
	assert(_book._portrait.texture != null and _book._portrait.texture != Album.BACK)
	assert(_book._title.text == Shows.printed_title(_book._selected))
	assert(_book._header.text.contains("12"))
	_check_layout()

func _check_pages() -> void:
	_press(_book._tabs[0])
	await _layout()
	assert(_book._results.size() == _book._rows.size())
	assert(_book._page == 0 and _book._prev.disabled)
	assert(_book._grid.get_child_count() == Album.PAGE_SIZE)
	await _shot("all")
	var before := _book._selected
	_press(_book._grid, MOUSE_BUTTON_WHEEL_DOWN)
	await _layout()
	assert(_book._page == 1 and _book._selected != before)
	assert(_book._portrait.get_meta("scan") == _book._selected)
	_swipe(true)
	await _layout()
	assert(_book._page == 1 and not _book.has_node("PrintShowcase"))
	_swipe(false)
	await _layout()
	assert(_book._page == 2 and not _book.has_node("PrintShowcase"))
	_action(&"ui_page_up")
	await _layout()
	assert(_book._page == 1)
	_press(_book._prev)
	await _layout()
	assert(_book._page == 0)
	var second := _book._grid.get_child(1) as Button
	_press(second)
	await _layout()
	assert(_book._selected == second.get_meta("id"))
	_press(second)
	await _layout()
	assert(_book.has_node("PrintShowcase"))
	_action(&"ui_cancel")
	await _layout()
	assert(not _book.has_node("PrintShowcase"))
	assert(root.gui_get_focus_owner() == second)

func _check_filters() -> void:
	_press(_book._tabs[3])
	await _layout()
	assert(_book._scope == 3)
	for id: String in _book._results:
		assert(_book._owned[id] > 1)
	var point := _book._order.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.position = point
		touch.pressed = pressed
		root.push_input(touch, true)
	await _layout()
	assert(_book.has_node("TouchChoices") and not _book._order.get_popup().visible)
	_action(&"ui_page_down")
	assert(_book._page == 0)
	_press(_book.get_node("TouchChoices")._choices[1])
	await _layout()
	assert(not _book.has_node("TouchChoices") and _book._order.selected == 1)
	assert(root.gui_get_focus_owner() == _book._order)
	assert(_book._selected == "ST2-60")
	await _search("st1-60")
	assert(_book._results == ["ST2-60"] and _book._traits.text.contains("ST1-60"))
	_press(_book._tabs[2])
	await _layout()
	assert(_book._results.is_empty() and _book._empty.visible)
	assert(_book._portrait.texture == null and _book._selected.is_empty() and _book._large.disabled)
	await _shot("empty")
	_press(_book._empty.get_node("ShowAll"))
	await _layout()
	assert(_book._scope == 0 and _book._order.selected == 0)
	await _search("旧号测试")
	assert(_book._large.disabled and _book._pin.disabled and not _book._portrait.texture)
	await _search("QX-108")
	assert(_book._selected == "QX-108" and _book._portrait.texture != null)
	await _search("S6-07")
	assert(_book._selected == "S6-07" and _book._title.text.contains("99%"))
	await _search("M1-149 萨卡 反抗军")
	assert(_book._results == ["M1-149"] and _book._title.text == "萨卡")
	assert(_book._grid.has_node("ViewSeries"))
	await _shot("series")
	_press(_book._grid.get_node("ViewSeries"))
	await _layout()
	assert(_book._search.text.is_empty() and _book._results.size() > Album.PAGE_SIZE)
	for id: String in _book._results:
		assert(_book._rows[id].series == "M1")
	_book._reset()
	await _search("异画")
	assert(_book._results.has("M1-34") and _book._results.has("M1-34SP"))
	for base: String in ["M5-25", "M5-65", "M5-66", "M5-67", "M7-34"]:
		assert(base in _book._results and base + "v1" in _book._results)
	assert(_book._rows["M1-34SP"].alternate == "M1-34")
	assert(_book._rows["C1-12"].alternate == "C1-12ALT")
	await _search("同号版本")
	assert(_book._results.size() == 50)
	for id: String in _book._results:
		var row: Dictionary = _book._rows[id]
		var other: Dictionary = _book._rows[row.alternate]
		assert(row.image and other.image and other.alternate == id)
		assert(other.relation == row.relation and not row.relation.is_empty())
	assert(_book._rows["S10-26"].alternate == "S10-26SP" and not _book._results.has("S10-01SP"))
	await _search("GG　同图")
	assert(_book._results.size() == 6 and "GG2015-04v2" in _book._results)
	await _search("日文 红心女王")
	assert(_book._results == ["M6-68"] and _book._portrait.get_meta("scan") == "M6-68")
	assert(_book._rows["M6-68"].relation == "异语版" and _book._edition.text == "中日对照")
	assert(_book._title.text == "ハートの女王—エレン" and _book._rows["M6-68v1"].name == "红心女王—艾伦")
	_press(_book._edition)
	await _layout()
	var bilingual := _book._pair.find_children("Print", "TextureRect", true, false)
	assert(bilingual.size() == 2 and bilingual[0].get_meta("scan") == "M6-68" and bilingual[1].get_meta("scan") == "M6-68v1")
	await _shot("bilingual")
	_action(&"ui_cancel")
	await _layout()
	await _search("同号异卡")
	assert(_book._results.size() == 20 and "S8-78" in _book._results and "S8-80v1" in _book._results)
	assert(_book._rows["SS-31"].name == "虚宿" and _book._rows["SS-31-ALT1"].name == "危宿")
	assert(_book._rows["SS-31"].alternate == "SS-31-ALT1" and _book._rows["SS-31"].relation == "同号异卡")
	assert(Index.deck_art_id("SS-31") == "SS-31" and Index.deck_art_id("SS-31-ALT1") == "SS-31-ALT1")
	assert(_book._rows["S8-78"].name == "大法师—梅林" and _book._rows["S8-78v1"].name == "樱花剑客")
	assert(_book._rows["S8-80"].name == "圆桌骑士—加雷思" and _book._rows["S8-80v1"].name == "古柏巨像")
	await _search("M4-55 忍者")
	assert(_book._results == ["M4-55"] and _book._title.text == "飞鸢—加藤")
	await _search("M4-5 安桃丝 植物")
	assert("M4-53" in _book._results and "M4-55" not in _book._results)
	await _search("S8-71 埃及艳后")
	assert(_book._results == ["S8-71"] and _book._edition.text == "同号异卡")
	_press(_book._edition)
	await _layout()
	var variants := _book._pair.find_children("Print", "TextureRect", true, false)
	assert(variants[0].get_meta("scan") == "S8-71" and variants[1].get_meta("scan") == "S8-71v1")
	await _shot("other-card")
	_action(&"ui_cancel")
	await _layout()
	await _search("S8-80 加雷恩")
	assert(_book._results == ["S8-80"] and _book._title.text.ends_with("加雷思"))
	assert(Index.deck_art_id("S8-80v1") == "S8-80")
	await _search("M1-34")
	assert(_book._edition.visible)
	_check_layout()
	_press(_book._edition)
	await _layout()
	assert(_book._pair and _book._pair.visible)
	var photos := _book._pair.find_children("Print", "TextureRect", true, false)
	assert(photos.size() == 2 and photos[0].get_meta("scan") == "M1-34" and photos[1].get_meta("scan") == "M1-34SP")
	await _shot("editions")
	_action(&"ui_cancel")
	await _layout()
	assert(not _book._pair and _book._pinned.is_empty())

func _check_comparison() -> void:
	await _search("M1-149")
	_press(_book._pin)
	await _layout()
	assert(_book._pinned == "M1-149")
	await _search("S7-02")
	assert(_book._selected == "M1-149" and _book._results == ["S7-02"])
	await _shot("pinned")
	var tile := _book._grid.get_child(0) as Button
	_press(tile)
	await _layout()
	assert(_book._pair and _book._pair.is_visible_in_tree())
	var photos := _book._pair.find_children("Print", "TextureRect", true, false)
	assert(photos.size() == 2)
	assert(photos[0].get_meta("scan") == "M1-149" and photos[1].get_meta("scan") == "S7-02")
	assert(photos[0].texture and photos[1].texture)
	await _shot("compare")
	_press(photos[1])
	await _layout()
	var face := _book.get_node("PrintShowcase") as Shows
	assert(face._ids == ["M1-149", "S7-02"] and face._index == 1)
	_action(&"ui_cancel")
	await _layout()
	assert(not _book.has_node("PrintShowcase") and _book._pair)
	_action(&"ui_cancel")
	await _layout()
	assert(not _book._pair and root.gui_get_focus_owner() == tile)
	_action(&"ui_cancel")
	await _layout()
	assert(_book._pinned.is_empty() and _book._selected == "S7-02")

func _run() -> void:
	var host := Control.new()
	root.add_child(host)
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_button = Button.new()
	host.add_child(_button)
	_button.grab_focus()
	var test_counts := {"M1-149": 2, "M1-80": 1, "M1-82": 1, "M1-83": 1, "M1-76": 1, "M1-78": 1, "M1-79": 1, "S7-02": 1, "S7-03": 1, "G1-40": 3, "ST1-60": 2, "ST2-60": 4, "旧号测试": 2, "M8-01": 0, "M8-02": -2, "M8-03": "x2"}
	for code: String in test_counts:
		_data.set_value("owned", code, test_counts[code])
	var original := _data.encode_to_text()
	assert(Album.owned_types(_data) == 12)
	_book = Album.open(host, _data) as Album
	await _layout()
	assert(_book == Album.open(host, _data) and host.get_child_count() == 2)
	await _layout()
	_check_index()
	await _shot("owned")
	await _check_pages()
	await _check_filters()
	await _check_comparison()
	assert(_data.encode_to_text() == original)
	_data.clear()
	_data.set_value("owned", "MS-FIRE", 2)
	_book.refresh_album()
	await _search("法力石 MS-FIRE")
	assert(_book._results == ["MS-FIRE"] and _book._owned["MS-FIRE"] == 2)
	assert(_book._large.disabled and _book._pin.disabled and not _book._rows["MS-FIRE"].image)
	assert(_book._portrait.texture == DB.get_art_texture(DB.get_card("MS-FIRE")))
	_data.clear()
	_book.refresh_album()
	await _layout()
	assert(_book._owned.is_empty() and not _book._rows.has("旧号测试") and not _book._rows.has("MS-FIRE"))
	assert(_book._scope == 0 and _book._subtitle.text.contains("0 张"))
	_action(&"ui_cancel")
	await _layout()
	assert(not host.has_node("AlbumBrowser") and root.gui_get_focus_owner() == _button)
	host.queue_free()
	await process_frame
	print("PASS collection index, legacy aliases, paging, search, real scans, comparison, nested focus, reset")
	quit()
