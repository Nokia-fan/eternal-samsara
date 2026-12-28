extends SceneTree
## 开包封绘与只读实卡选览。内存收藏、空存档路径，不依赖玩家进度。

const Opener := preload("res://scenes/PackOpener.gd")
const Settings := preload("res://core/GameSettings.gd")
const Credits := preload("res://scenes/ArtCredits.gd")
const Scans := preload("res://scenes/ScanArt.gd")

var _ui: Opener
var _album := ConfigFile.new()
var _opened := 0
var _last_box := ""


func _init() -> void:
	_run.call_deferred()


func _layout() -> void:
	for i in 2:
		await process_frame


func _button(id: String) -> Button:
	var button := _ui.find_child(id, true, false) as Button
	assert(button and button.is_visible_in_tree(), id)
	assert(button.size.x >= 48 and button.size.y >= 48, id)
	assert(_ui.get_global_rect().encloses(button.get_global_rect()), id)
	return button


func _key(action: StringName) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	root.push_input(ev, true)
	ev.pressed = false
	root.push_input(ev, true)


func _touch(pos: Vector2, pressed: bool, index: int = 0, canceled: bool = false) -> void:
	var ev := InputEventScreenTouch.new()
	ev.position = pos
	ev.pressed = pressed
	ev.canceled = canceled
	ev.index = index
	root.push_input(ev, true)


func _drag(pos: Vector2, index: int) -> void:
	var ev := InputEventScreenDrag.new()
	ev.position = pos
	ev.index = index
	root.push_input(ev, true)


func _count() -> int:
	var total := 0
	if _album.has_section("owned"):
		for key: String in _album.get_section_keys("owned"):
			total += int(_album.get_value("owned", key))
	return total


func _open_box(parent: Control, series: String) -> void:
	assert(parent == _ui)
	_last_box = series
	var preview := Control.new()
	preview.name = "BoxDisplay"
	parent.add_child(preview)


func _check_reflection() -> void:
	# Most shelf checks deliberately turn off animation. Exercise the first
	# material before the renderer has seen a frame, as happens on a fresh draw.
	var face := TextureRect.new()
	root.add_child(face)
	face.texture = Opener.CARD_BACK
	Opener.Motion.new_print(face)
	assert(not face.material, "减少动效时跳过新卡反光")
	Settings.set_val("reduce_motion", false, false)
	var speed: float = Settings.get_val("anim_speed", 1.0)
	Settings.set_val("anim_speed", 1.0, false)
	Opener.Motion.new_print(face)
	var shine := face.material as ShaderMaterial
	assert(shine and shine.get_shader_parameter(&"progress") == 0.0)
	await create_timer(0.4).timeout
	var progress: float = shine.get_shader_parameter(&"progress")
	assert(progress > 0 and progress < 1 and face.material == shine)
	await create_timer(0.55).timeout
	assert(face.material == null and is_equal_approx(shine.get_shader_parameter(&"progress"), 1.0))
	Opener.Motion.new_print(face)
	var replacement := CanvasItemMaterial.new()
	face.material = replacement
	await create_timer(0.9).timeout
	assert(face.material == replacement, "旧反光结束时保留已替换的材质")
	face.queue_free()
	Settings.set_val("anim_speed", speed, false)
	Settings.set_val("reduce_motion", true, false)


func _check_late_faces() -> void:
	# Simulate a thumbnail arriving both before and after turning, as on Web.
	var tile := Opener.RevealCard.new()
	root.add_child(tile)
	tile.prepare(0, "M1-81", true, true, 1, false)
	var texture := tile._front.texture
	assert(texture != null)
	tile._front.texture = null
	tile._front.hide()
	Scans._assign(tile._front, "M1-75", texture)
	assert(not tile._front.texture, "不能把另一张牌的迟到结果写进当前牌位")
	Scans._assign(tile._front, tile.print_id, texture)
	assert(tile._front.texture and not tile._front.is_visible_in_tree() and tile._back.is_visible_in_tree())
	assert(tile.tooltip_text.is_empty() and not tile._badge.visible and not tile._quantity.visible)
	tile._front.texture = null
	tile.flip()
	assert(tile.face_up and tile._pending.is_visible_in_tree() and not tile._front.is_visible_in_tree())
	Settings.set_val("reduce_motion", false, false)
	Scans._assign(tile._front, tile.print_id, texture)
	var first := tile._front.material
	assert(first and tile._front.is_visible_in_tree() and not tile._pending.visible)
	Scans._assign(tile._front, tile.print_id, texture)
	assert(tile._front.material == first, "重复回填不重播反光")
	tile.queue_free()
	Settings.set_val("reduce_motion", true, false)
	var missing := Opener.RevealCard.new()
	root.add_child(missing)
	missing.prepare(1, "SAMPLE-00", false, false, 3, true)
	missing.flip()
	assert(missing._pending.visible and "原图待补" in missing._pending.text)
	assert(not missing._badge.visible and missing._quantity.text == "×3")
	missing.queue_free()
	await _layout()


func _check_print_layout(keys: Array[String]) -> void:
	var supplements: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/cards/s7_portfolio.json"))
	var art_keys := keys.duplicate()
	for carton: Dictionary in supplements:
		assert(not keys.has(carton.art), "S7 展示分册不参与开包")
		art_keys.append(carton.art)
	assert(supplements.size() == 6)
	for key: String in Opener.BoosterFoil.BRAND_LAYOUT:
		assert(key in art_keys, key)
		var layout: Vector3 = Opener.BoosterFoil.BRAND_LAYOUT[key]
		# 字宽约为正面宽的 0.584 倍再乘题字倍率，另给描边和封边留量。
		assert(absf(layout.x - 0.5) + 0.30 * layout.z < 0.475, key)
		assert(layout.y - 0.10 * layout.z >= 0.016, key)
		assert(layout.y + 0.10 * layout.z < 0.182, key)
	for key: String in Opener.BoosterFoil.TOP_INSET:
		var inset: float = Opener.BoosterFoil.TOP_INSET[key]
		assert(key in Opener.BoosterFoil.BRAND_LAYOUT and inset > 0 and inset < 0.15, key)
		var area := Vector2(1200, 1800 * (1.0 - inset))
		var region := Opener.BoosterFoil.source_region(Vector2(1024, 1536), area, true)
		assert(region.position.y == 0.0 and is_equal_approx(region.size.aspect(), area.aspect()), key)
	var horns: Vector3 = Opener.BoosterFoil.BRAND_LAYOUT["packs/m10"]
	assert(horns.x - 0.30 * horns.z > 0.575, "地劫双角必须露出")
	var twins: Vector3 = Opener.BoosterFoil.BRAND_LAYOUT["packs/m2"]
	assert(twins.x - 0.30 * twins.z > 0.55 and twins.y + 0.10 * twins.z < 0.147)


func _check_shelf() -> void:
	assert(_ui._page == 0 and _ui._filter == "all")
	var collection := _button("OpenCollection")
	collection.pressed.emit()
	await _layout()
	assert(_ui.has_node("AlbumBrowser"))
	_key(&"ui_cancel")
	await _layout()
	assert(not _ui.has_node("AlbumBrowser") and collection.has_focus())
	assert(_ui._page_index.item_count == ceili(float(Opener.PACK_CATALOG.size()) / Opener.PAGE_SIZE))
	assert(_ui.find_children("Foil", "", true, false).size() == Opener.PAGE_SIZE)
	var origin := _button("Select_m1").get_global_rect().get_center()
	var slide := origin - Vector2(128, 0)
	_touch(origin, true)
	_drag(slide, 0)
	_touch(slide, false, 0, true)
	assert(_ui._page == 0)
	_touch(origin, true)
	_drag(slide, 0)
	_touch(slide, false)
	await _layout()
	assert(_ui._page == 1 and not _ui._active_foil)
	_key(&"ui_page_up")
	await _layout()
	assert(_ui._page == 0)
	_touch(origin, true)
	_touch(origin, false)
	await _layout()
	assert(_ui._active_foil and _ui._selected_pack.id == "M1")
	_key(&"ui_cancel")
	await _layout()
	assert(_button("Select_m1").has_focus())
	for group: String in Opener.GROUPS:
		var category := _ui.find_child("Category_" + group, true, false) as Button
		if not category:
			continue
		category.button_pressed = true
		category.pressed.emit()
		await _layout()
		assert(_ui._filter == group and _ui._page == 0)
		for pack: Dictionary in _ui._available:
			assert(group == "all" or Opener._group(pack) == group)
	_button("Category_all").button_pressed = true
	_button("Category_all").pressed.emit()
	await _layout()
	assert(not Opener.create_package("unknown-product"))
	assert(_opened == 0 and _count() == 0)


func _check_contents(pack: Dictionary, pool: Array[String]) -> void:
	_button("ViewContents").pressed.emit()
	await _layout()
	var contents := _ui._contents
	var registered := pool.size() + _ui._supplements.size()
	assert(contents and contents._matches.size() == registered and contents._pool.size() == registered)
	for id: String in _ui._supplements:
		assert(id in contents._pool and id not in pool, "仅供查看的牌不能混入抽取 " + id)
	if pack.id == "M13":
		assert("M13-79" in contents._images and "M13-84" in _ui._supplements)
	if pack.id == "GT":
		assert("GT-143" in _ui._supplements and "GT-177" in _ui._supplements)
	if pack.id == "S10":
		assert(registered == 10 and pool.size() == 7 and not contents.has_image("S10-03"))
	assert(_button("BackToPack").has_focus())
	assert(contents._grid.find_children("Thumb", "", true, false).size() <= contents.PAGE_SIZE)
	if pool.size() > contents.PAGE_SIZE:
		_key(&"ui_page_down")
		await _layout()
		assert(contents._page == 1)
		_button("PreviousPrints").pressed.emit()
		await _layout()
		assert(contents._page == 0)
	if pack.id == "ST2":
		var related := _button("RelatedPrints")
		related.button_pressed = true
		related.pressed.emit()
		await _layout()
		assert(contents._matches == ["ST1-60", "ST1-61", "ST1-62"])
		assert(not contents._pool.has("ST1-60"))
		related.button_pressed = false
		related.pressed.emit()
		await _layout()
	elif pack.id == "S11":
		var absent := ""
		for id: String in pool:
			if not contents.has_image(id):
				absent = id
				break
		assert(absent != "")
		contents._search.text_changed.emit(absent)
		await _layout()
		assert(_button("Print_" + absent).disabled)
	var card_id: String = pack.examples[0]
	contents._search.text_changed.emit("NO SUN ON THIS PAGE")
	await _layout()
	assert(contents._matches.is_empty() and contents._empty.visible and not contents._grid.visible)
	contents._search.text_changed.emit(card_id.to_lower())
	await _layout()
	assert(card_id in contents._matches, card_id)
	var original := _button("Print_" + card_id)
	original.pressed.emit()
	await _layout()
	assert(_ui.has_node("PrintShowcase"))
	_key(&"ui_cancel")
	await _layout()
	assert(original.has_focus() and contents.is_visible_in_tree())
	if pack.id == "M1":
		var card := CardDatabase.get_card(card_id)
		contents._search.text_changed.emit(card.card_name)
		assert(card_id in contents._matches)
		_button("BackToPack").pressed.emit()
	else:
		_key(&"ui_cancel")
	await _layout()
	assert(_ui._active_foil and _button("ViewContents").has_focus())


func _check_pack(pack: Dictionary, pool: Array[String]) -> void:
	var opened := _opened
	var before := _count()
	var key: String = pack.art
	var page := Opener.PACK_CATALOG.find(pack) / Opener.PAGE_SIZE
	if _ui._page != page:
		_ui._show_page(page)
		await _layout()
	var slot := _button("Select_" + key.get_file())
	var foil := slot.find_child("Foil", true, false) as Opener.BoosterFoil
	assert(foil.cover_tex and foil.get_meta(&"illustration_key") == key)
	var image_size := foil.cover_tex.get_size()
	assert(absf(image_size.aspect() - 2.0 / 3.0) < 0.01, key)
	assert(absf(foil.size.aspect() - Opener.BoosterFoil.RATIO) < 0.01, key)
	var sample := slot.find_child("Sample_" + pack.examples[0], true, false) as TextureRect
	assert(sample.texture and sample.texture != Opener.CARD_BACK, key)
	var tex := foil.cover_tex
	var product := Opener.create_package(pack.id, tex) as Opener.BoosterFoil
	assert(product and product.cover_tex == tex and product.pack_info.art == pack.art)
	product.size = Vector2(1200, 2000)
	assert(not product.interactive_tear and not product._sweep)
	product.free()
	var alias := Opener.create_package(key.get_file()) as Opener.BoosterFoil
	assert(alias and alias.pack_info == pack)
	alias.free()
	slot.pressed.emit()
	await _layout()
	assert(_ui._active_foil.cover_tex == tex)
	assert(_ui._selected_pack == pack)
	var preference := _ui._cards_per_pack
	var readonly := pool.size() < 5 or bool(pack.get("preview_only", false))
	var locked := pool.size() < 8 or readonly
	assert(_ui._pack_size_btn.disabled == locked)
	assert(_button("TearPack").disabled == readonly and _ui._active_foil.interactive_tear != readonly)
	if not readonly:
		assert(("盒" in _button("TearPack").text) == bool(pack.get("box", false)))
	await _check_contents(pack, pool)
	if pack.code in ["M1", "M9", "M10", "M11", "M12", "S4", "S5", "S6"]:
		_button("ViewBox").pressed.emit()
		assert(_last_box == ("GODDESS" if pack.code in ["S4", "S5", "S6"] else ("ANN" if pack.code == "M1" else pack.code)))
		_key(&"ui_cancel")
		assert(_ui._active_foil, "陈列盒展示时不得穿透至下层")
		_ui.get_node("BoxDisplay").queue_free()
		await _layout()
	else:
		assert(not _ui.find_child("ViewBox", true, false))
	var show := _button("ViewCover")
	assert(not show.disabled)
	show.grab_focus()
	show.pressed.emit()
	await _layout()
	var viewer := _ui.get_node("CoverViewer")
	var painting := viewer.find_child("Painting", true, false) as TextureRect
	assert(painting.texture == tex and painting.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	_key(&"ui_down")
	_key(&"ui_right")
	assert(_button("ReturnToPack").has_focus())
	if pack.id == "M1":
		var center: Vector2 = viewer.get_global_rect().get_center()
		var offset := Vector2(100, 0)
		_touch(center - offset, true)
		_touch(center + offset, true, 1)
		_drag(center + offset * 3, 1)
		_touch(center + offset * 3, false, 1)
		_touch(center - offset, false)
		assert(painting.scale.is_equal_approx(Vector2(2, 2)))
		_touch(center, true)
		_drag(center + Vector2(0, 200), 0)
		_touch(center + Vector2(0, 200), false)
		assert(painting.position.y == 200 and painting.position.x == 0)
		_key(&"ui_down")
		assert(painting.position.y == 100)
		_button("ZoomCover").pressed.emit()
		assert(painting.scale == Vector2.ONE and painting.position == Vector2.ZERO)
		_key(&"ui_page_up")
		assert(painting.scale == Vector2(1.25, 1.25))
		_touch(center, true)
		_touch(center, false)
		assert(painting.scale == Vector2.ONE)
		_touch(center, true)
		_touch(center, false, 0, true)
		assert(painting.scale == Vector2.ONE)
		_touch(center, true)
		_touch(center, false)
		assert(painting.scale == Vector2(2, 2))
	_key(&"ui_cancel")
	await _layout()
	assert(not _ui.has_node("CoverViewer") and show.has_focus())

	for id: String in pack.examples:
		assert(id in pool or id in _ui._supplements, "实卡选览必须属于本期 " + id)
		var button := _button("View_" + id)
		var thumb := button.get_node("Sample_" + id) as TextureRect
		assert(thumb.get_meta(&"scan") == id and thumb.texture and thumb.texture != Opener.CARD_BACK, id)
		button.grab_focus()
		button.pressed.emit()
		await _layout()
		var layer := _ui.get_node("PrintShowcase")
		assert(layer._art_key == key and layer._credit.text == Credits.for_card(key, id))
		var scan := layer.find_child("OriginalCard", true, false) as TextureRect
		assert(scan.get_meta(&"scan") == id and scan.texture and scan.texture != Opener.CARD_BACK, id)
		assert(_button("Close").has_focus())
		_key(&"ui_right")
		assert(scan.get_meta(&"scan") == pack.examples[(pack.examples.find(id) + 1) % pack.examples.size()])
		_key(&"ui_cancel")
		await _layout()
		assert(not _ui.has_node("PrintShowcase") and button.has_focus())

	assert(_opened == opened and _count() == before, "只读预览不能抽卡")
	if readonly:
		_button("TearPack").pressed.emit()
		_ui._roll_and_show_reveal()
		assert(_opened == opened and _count() == before and _ui._cards_per_pack == preference)
		_key(&"ui_cancel")
		await _layout()
		assert(_button("Select_" + key.get_file()).has_focus())
		return
	if pack.id == "M1":
		var rect := _ui._active_foil.get_global_rect()
		var pos := rect.get_center() - Vector2(rect.size.x * 0.25, 0)
		var end := pos + Vector2(rect.size.x * 0.65, 0)
		_touch(pos, true, 1)
		_drag(end, 2)
		_touch(pos, false, 1, true)
		_touch(pos, true, 1)
		_drag(end, 1)
		_touch(end, false, 1, true)
		assert(_opened == opened and _ui._active_foil.tear_progress == 0.0, "系统在滑到底后中断也不能入册")
		_touch(pos, true)
		_touch(pos + Vector2(0, 75), false)
		assert(_opened == opened, "第二指、取消与纵向滑动不能误抽")
		_touch(pos, true)
		_drag(end, 0)
		_touch(end, false)
	else:
		_button("TearPack").pressed.emit()
	_ui._trigger_tear_open()
	await _layout()
	var n := 5 if locked else preference
	assert(_opened == opened + 1 and _count() == before + n)
	assert(_ui._drawn_items.size() == n and n in [5, 8])
	for card: Variant in _ui._drawn_items:
		var id: String = card.id if card is CardData else str(card)
		assert(id in pool)
	for tile: Opener.RevealCard in _ui._card_tiles:
		assert(tile._back.is_visible_in_tree() and not tile._front.is_visible_in_tree())
		assert(not tile._badge.visible and not tile._quantity.visible and tile.tooltip_text.is_empty())
	if pack.id == "M1":
		var tile := _ui._card_tiles[0]
		var at := tile.get_global_rect().get_center()
		_touch(at, true)
		_touch(at, false, 0, true)
		assert(not tile.face_up and not _ui._flipped_flags[0])
		_touch(at, true)
		_touch(at, false)
		assert(tile.face_up and tile._front.is_visible_in_tree())
		_touch(at, true)
		_touch(at, false)
		await _layout()
		var first_print := _ui.get_node("PrintShowcase") as Opener.PrintShowcaseRef
		assert(first_print._ids == [tile.print_id], "详情不应列出背面朝上的卡")
		_key(&"ui_cancel")
		await _layout()
		assert(tile.has_focus())
	_ui._btn_flip_all.pressed.emit()
	await _layout()
	assert(not _ui._flipped_flags.has(false))
	assert(_ui._btn_flip_all.disabled)
	assert(_ui._revealed_count == n and "新收录" in _ui._reveal_hint.text)
	for tile: Opener.RevealCard in _ui._card_tiles:
		assert(tile.face_up and not tile._back.visible)
		assert(tile._badge.visible == tile.is_new and tile._quantity.visible)
		if tile.has_image:
			assert(tile._front.is_visible_in_tree() and tile._front.texture and not tile._pending.visible, tile.print_id)
		else:
			assert(tile._pending.is_visible_in_tree() and not tile._front.is_visible_in_tree())
	if pack.id == "M1":
		_ui._on_tile(0)
		await _layout()
		var carousel := _ui.get_node("PrintShowcase") as Opener.PrintShowcaseRef
		assert(carousel._ids.size() == n)
		_key(&"ui_right")
		await _layout()
		assert(carousel._scan.get_meta(&"scan") == _ui._card_tiles[1].print_id)
		_key(&"ui_cancel")
		await _layout()
		assert(_opened == opened + 1 and _count() == before + n)
	_ui._pack_size_btn.pressed.emit()
	assert(_ui._cards_per_pack == (preference if locked else 13 - n))
	_ui._show_shelf()
	await _layout()
	assert(_ui._page == page and _button("Select_" + key.get_file()).has_focus())


func _run() -> void:
	var previous: bool = Settings.get_val("reduce_motion", false)
	Settings.set_val("reduce_motion", true, false)
	await _check_reflection()
	await _check_late_faces()
	_ui = Opener.open(root, _album, "", func() -> void: _opened += 1, Callable(), _open_box) as Opener
	await _layout()
	assert(_ui._cards_per_pack == 8 and Opener.PACK_CATALOG.size() >= 46)
	assert(Opener.PACK_CATALOG[0].label == "新的世界" and Opener.PACK_CATALOG[1].label == "战云翻涌")
	await _check_shelf()
	assert(Opener.BoosterFoil.source_region(Vector2(120, 80), Vector2.ONE) == Rect2(20, 0, 80, 80))
	assert(Opener.BoosterFoil.source_region(Vector2(80, 120), Vector2.ONE) == Rect2(0, 20, 80, 80))
	var keys: Array[String] = []
	var sample_count := 0
	var expected := 0
	var expected_opened := 0
	for pack: Dictionary in Opener.PACK_CATALOG:
		assert(not keys.has(pack.art))
		var references := Credits.references(pack.art)
		assert(not references.is_empty(), pack.art)
		for id: String in references:
			assert(id in pack.examples, "%s 需要可查看的实卡 %s" % [pack.art, id])
		keys.append(pack.art)
		var pool: Array[String] = []
		if pack.mode == "theme":
			pool = Scans.related(pack.id)
		else:
			for card: CardData in CardDatabase.get_all_cards():
				if card.id.begins_with(pack.id + "-"):
					pool.append(card.id)
		assert(not pool.is_empty(), pack.id)
		if pack.has("pool_size"):
			assert(pool.size() == pack.pool_size, pack.id)
		if pool.size() >= 5 and not pack.get("preview_only", false):
			expected += 5 if pool.size() < 8 else _ui._cards_per_pack
			expected_opened += 1
		await _check_pack(pack, pool)
		sample_count += pack.examples.size()
	assert(_opened == expected_opened and _count() == expected)
	_check_print_layout(keys)
	for n in range(1, 15):
		assert(keys.has("packs/m%d" % n))
	for n in range(1, 14):
		assert(keys.has("packs/s%d" % n))
	for series: String in ["g1", "g2", "p1", "p2", "p3", "sa", "wd", "as", "df", "fh", "qx", "ks", "mr", "gt", "st", "st2", "st3", "phantom", "fable"]:
		assert(keys.has("packs/" + series), series)

	# 缺图仍可抽包。快速返回后，上一个舞台的补间不能翻开下一包。
	var fallback := Opener.PACK_CATALOG[0].duplicate()
	fallback.art = "packs/test_missing"
	_ui._select_pack(fallback)
	await _layout()
	_ui._cards_per_pack = 8
	assert(not _ui._active_foil.cover_tex and _button("ViewCover").disabled)
	Settings.set_val("reduce_motion", false, false)
	var speed: float = Settings.get_val("anim_speed", 1.0)
	Settings.set_val("anim_speed", 1.0, false)
	_ui._trigger_tear_open()
	_ui._trigger_tear_open()
	assert(_ui._deal and _ui._deal.mouse_filter == Control.MOUSE_FILTER_STOP)
	await create_timer(0.65).timeout
	assert(_opened == expected_opened + 1 and _count() == expected + 8)
	assert(is_instance_valid(_ui._deal) and _ui._deal.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	assert(not _ui._flipped_flags.has(true))
	_ui._flip_one(0)
	assert(_ui._deal.is_queued_for_deletion())
	for slot: Opener.RevealCard in _ui._card_tiles:
		assert(slot.modulate.a == 1.0, "提前点牌必须先结束发牌")
	_ui._flip_all()
	_ui._btn_again.pressed.emit()
	await _layout()
	Settings.set_val("reduce_motion", true, false)
	_ui._trigger_tear_open()
	await create_timer(0.6).timeout
	assert(_opened == expected_opened + 2 and _count() == expected + 16 and not _ui._flipped_flags.has(true))
	assert(not is_instance_valid(_ui._deal), "减少动效时直接显示牌背")
	# Let a five-card opening finish at full speed. Only the backs may be visible.
	_ui._btn_again.pressed.emit()
	await _layout()
	_ui._cards_per_pack = 5
	Settings.set_val("anim_speed", 3.0, false)
	Settings.set_val("reduce_motion", false, false)
	_ui._trigger_tear_open()
	await create_timer(0.6).timeout
	assert(_opened == expected_opened + 3 and _count() == expected + 21 and _ui._card_tiles.size() == 5)
	assert(not is_instance_valid(_ui._deal) and not _ui._flipped_flags.has(true))
	for slot: Opener.RevealCard in _ui._card_tiles:
		assert(slot.modulate.a == 1.0 and slot._back.is_visible_in_tree() and not slot._front.is_visible_in_tree())
	Settings.set_val("anim_speed", speed, false)
	_key(&"ui_cancel")
	await _layout()
	assert(_button("Select_m1").has_focus())
	_key(&"ui_cancel")
	await _layout()
	assert(not is_instance_valid(_ui))
	Settings.set_val("reduce_motion", previous, false)
	print("PASS pack art · %d packs · %d print samples · focus, touch, fallback, 5/8 draws" % [keys.size(), sample_count])
	quit()
