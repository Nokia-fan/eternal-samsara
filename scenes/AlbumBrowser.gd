extends ColorRect
## 只读收藏册。按现用收藏号计数，同名再录和已区分的图档版本各自保留。

const UI := preload("res://core/UITheme.gd")
const Workspace := preload("res://scenes/DeckWorkspace.gd")
const Choices := preload("res://scenes/TouchChoices.gd")
const SafeFrame := preload("res://scenes/SafeFrame.gd")
const Index := preload("res://scenes/PrintIndex.gd")
const Prints := preload("res://scenes/PrintShowcase.gd")
const Art := preload("res://scenes/Illustration.gd")
const DB := preload("res://data/cards/CardDatabase.gd")
const OLD_IDS := Index.OLD_IDS
const SCOPES := ["全部", "已收藏", "未收藏", "多张"]
const PAGE_SIZE := 10
const BACK := preload("res://assets/ui/back.png")


var _album: ConfigFile
var _owned: Dictionary = {}
var _rows: Dictionary = {}
var _series: Array[String] = []
var _results: Array[String] = []
var _page := 0
var _scope := 0
var _selected := ""
var _pinned := ""
var _previous: WeakRef
var _palette: Dictionary
var _header := Label.new()
var _tabs: Array[Button] = []
var _search := LineEdit.new()
var _series_select := OptionButton.new()
var _order := OptionButton.new()
var _grid := GridContainer.new()
var _status := Label.new()
var _page_number := Label.new()
var _prev: Button
var _next: Button
var _empty := VBoxContainer.new()
var _empty_message := Label.new()
var _portrait := TextureRect.new()
var _inspect: Button
var _placeholder := Label.new()
var _title := Label.new()
var _subtitle := Label.new()
var _traits := Label.new()
var _pin: Button
var _edition: Button
var _large: Button
var _dismiss: Button
var _pair: ColorRect
var _pair_source: WeakRef
var _touch_index := -1
var _touch_start := Vector2.ZERO

static func _quantities(album: ConfigFile) -> Dictionary:
	var counts := {}
	if album and album.has_section("owned"):
		for code: String in album.get_section_keys("owned"):
			var value: Variant = album.get_value("owned", code, 0)
			if not (value is int or value is float or (value is String and value.is_valid_int())):
				continue
			var count := int(value)
			if count > 0 and not code.is_empty():
				var id := str(OLD_IDS.get(code, code))
				counts[id] = int(counts.get(id, 0)) + count
	return counts

static func owned_types(album: ConfigFile) -> int:
	return _quantities(album).size()

static func open(parent: Control, album: ConfigFile) -> Control:
	var active := parent.get_node_or_null("AlbumBrowser")
	if active and not active.is_queued_for_deletion():
		active._album = album
		active.refresh_album()
		return active as Control
	var layer := new()
	layer.name = "AlbumBrowser"
	layer._album = album
	layer._palette = UI.get_palette()
	layer.color = layer._palette.bg_deep
	layer.z_index = 125
	layer.mouse_filter = MOUSE_FILTER_STOP
	if parent.is_inside_tree():
		var focus := parent.get_viewport().gui_get_focus_owner()
		if focus:
			layer._previous = weakref(focus)
	parent.add_child(layer)
	layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	UI.apply_to(layer)
	layer._build()
	layer.get_viewport().size_changed.connect(layer._resize_touch)
	layer._scope = 1 if owned_types(album) > 0 else 0
	layer.refresh_album()
	layer._dismiss.grab_focus()
	layer.get_viewport().gui_focus_changed.connect(layer._focus_changed)
	Workspace.reveal(layer, 0.76)
	return layer

func _index() -> void:
	Index.setup()
	_rows = Index.rows.duplicate()
	_series.assign(Index.series_order)
	# 旧收藏中未登记的号码保留计数，只做文本显示，不能拼入读图路径。
	for id: String in _owned:
		if not _rows.has(id):
			var card := DB.get_card(id)
			var icon := card != null and card.series_code == "MS"
			var title := card.card_name if icon else "旧存档卡号"
			_rows[id] = {"name": title, "series": "旧存档", "image": false, "icon": icon, "traits": "构筑用法力石图标" if icon else "", "terms": (id + " " + title).to_lower()}
			if not _series.has("旧存档"):
				_series.append("旧存档")
	_series_select.clear()
	_series_select.add_item("全部系列")
	for series: String in _series:
		var txt := "%s  %s" % [series, str(Index.series_titles.get(series, ""))]
		_series_select.add_item(txt.strip_edges())

func refresh_album() -> void:
	if is_instance_valid(_pair):
		_close_pair()
	_owned = _quantities(_album)
	var copies := 0
	for count: int in _owned.values():
		copies += count
	_header.text = "已收藏 %d 种   ·   共 %d 张" % [_owned.size(), copies]
	_index()
	_pinned = ""
	_search.text = ""
	_series_select.select(0)
	_order.select(0)
	if _owned.is_empty() and _scope in [1, 3]:
		_scope = 0
	_apply()

func _matches_scope(amount: int) -> bool:
	match _scope:
		1: return amount > 0
		2: return amount == 0
		3: return amount > 1
	return true


func _apply(_unused: Variant = null) -> void:
	for i in _tabs.size():
		Workspace.filter_style(_tabs[i], _scope == i)
	var group := _series[_series_select.selected - 1] if _series_select.selected > 0 else ""
	var words := Index.words(_search.text)
	_results.clear()
	for code: String in _rows:
		var row: Dictionary = _rows[code]
		if not group.is_empty() and row.series != group:
			continue
		if _matches_scope(int(_owned.get(code, 0))) and Index.matches(row.terms, words):
			_results.append(code)
	if _order.selected == 1:
		_results.sort_custom(func(a: String, b: String) -> bool:
			var left := int(_owned.get(a, 0))
			var right := int(_owned.get(b, 0))
			return left > right if left != right else a.naturalnocasecmp_to(b) < 0
		)
	_display(0)

func _set_scope(index: int) -> void:
	_scope = index
	_apply()

func _reset() -> void:
	_search.clear()
	_order.select(0)
	_series_select.select(0)
	_set_scope(0)

func _build() -> void:
	var safe := SafeFrame.new()
	add_child(safe)
	Workspace.backdrop(self)
	move_child(safe, -1)
	var body := VBoxContainer.new()
	body.name = "AlbumBody"
	body.add_theme_constant_override("separation", 15)
	safe.add_child(body)
	body.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	body.anchor_left = 0.032
	body.anchor_right = 0.968
	body.anchor_top = 0.03
	body.anchor_bottom = 0.97
	var bar := _row(body, 14)
	Workspace.crest(bar)
	var title := Label.new()
	_label(bar, title, 42, _palette.text)
	title.text = "映界收藏册"
	_label(bar, _header, 25, _palette.accent_bright)
	_header.name = "CollectionTotals"
	_header.size_flags_horizontal = SIZE_EXPAND_FILL
	_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for i in SCOPES.size():
		var button := _button(bar, "Scope%d" % i, SCOPES[i], _set_scope.bind(i), 147)
		_tabs.append(button)
	_dismiss = _button(bar, "CloseAlbum", "返回", _close, 140)
	_dismiss.theme_type_variation = "Ghost"
	body.add_child(HSeparator.new())
	var panels := _row(body, 30)
	panels.size_flags_vertical = SIZE_EXPAND_FILL
	_build_preview(panels)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 14)
	panels.add_child(right)
	_build_filters(right)
	_grid.name = "AlbumGrid"
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 13)
	_grid.size_flags_vertical = SIZE_EXPAND_FILL
	right.add_child(_grid)
	_empty.name = "NoCards"
	_empty.size_flags_vertical = SIZE_EXPAND_FILL
	_empty.alignment = BoxContainer.ALIGNMENT_CENTER
	_empty.add_theme_constant_override("separation", 30)
	right.add_child(_empty)
	_label(_empty, _empty_message, 31, _palette.text)
	_empty_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var all_button := _button(_empty, "ShowAll", "浏览全部卡牌", _reset, 248)
	all_button.size_flags_horizontal = SIZE_SHRINK_CENTER
	var nav := _row(right, 16)
	_label(nav, _status, 24, _palette.text_muted)
	_status.size_flags_horizontal = SIZE_EXPAND_FILL
	_prev = _button(nav, "PreviousPage", "上一页", _step.bind(-1), 155)
	_label(nav, _page_number, 27, _palette.text)
	_page_number.custom_minimum_size.x = 160
	_page_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_next = _button(nav, "NextPage", "下一页", _step.bind(1), 155)

func _build_filters(parent: Control) -> void:
	var tools := _row(parent, 12)
	_search.name = "Search"
	_search.placeholder_text = "搜索卡名、编号、系列或特征"
	_search.clear_button_enabled = true
	_search.size_flags_horizontal = SIZE_EXPAND_FILL
	_search.add_theme_font_size_override("font_size", 26)
	_search.text_changed.connect(_apply)
	Workspace.bind_web_search(_search)
	tools.add_child(_search)
	_series_select.custom_minimum_size.x = 305
	_order.custom_minimum_size.x = 185
	for button: OptionButton in [_series_select, _order]:
		button.fit_to_longest_item = false
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		Workspace.button_style(button, 25)
		button.item_selected.connect(_apply)
		button.get_popup().add_theme_font_size_override("font_size", 29)
		tools.add_child(button)
	_series_select.name = "Series"
	_order.name = "Sort"
	_order.add_item("系列编号")
	_order.add_item("持有量优先")
	Choices.bind(self, _series_select, "选择系列", 3)
	Choices.bind(self, _order, "排序")
	_button(tools, "ResetFilters", "清除筛选", _reset, 145).theme_type_variation = "Ghost"
	_resize_touch()

func _resize_touch() -> void:
	Workspace.measure(get_viewport())
	Workspace.resize_rows(self)
	_search.custom_minimum_size.y = Workspace.row_height()
	for button: OptionButton in [_series_select, _order]:
		button.get_popup().add_theme_constant_override("v_separation", Workspace.row_height() - 34 if Workspace.compact() else 16)

func _build_preview(parent: Control) -> void:
	var panel := PanelContainer.new()
	panel.name = "Inspection"
	panel.size_flags_horizontal = SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = 0.48
	panel.add_theme_stylebox_override("panel", UI._box(_palette.panel_bg, _palette.border, 1, 13, Vector2(25, 19)))
	parent.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	_label(col, _subtitle, 26, _palette.accent_bright)
	_subtitle.name = "ActiveNumber"
	_subtitle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_inspect = _image_button(col, "CardFace", _show_print)
	_inspect.size_flags_vertical = SIZE_EXPAND_FILL
	_place_image(_inspect, _portrait)
	_label(_inspect, _placeholder, 28, _palette.text_muted)
	_placeholder.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_placeholder.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_placeholder.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label(col, _title, 34, _palette.text)
	_title.name = "ActiveTitle"
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label(col, _traits, 24, _palette.text_muted)
	_traits.name = "CardDetails"
	_traits.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_traits.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var actions := _row(col, 14)
	_pin = _button(actions, "Pin", "对比卡面", _toggle_pin)
	_pin.size_flags_horizontal = SIZE_EXPAND_FILL
	_edition = _button(actions, "Edition", "版本对照", _compare_edition)
	_edition.size_flags_horizontal = SIZE_EXPAND_FILL
	_edition.hide()
	_large = _button(actions, "ReadPrint", "查看原卡", _show_print)
	_large.theme_type_variation = "Primary"
	_large.size_flags_horizontal = SIZE_EXPAND_FILL

func _row(parent: Control, gap: int) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", gap)
	parent.add_child(line)
	return line

func _label(parent: Control, label: Label, points: int, ink: Color) -> void:
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", ink)
	parent.add_child(label)

func _button(parent: Control, key: String, caption: String, action: Callable, width: int = 0) -> Button:
	var button := Button.new()
	button.name = key
	button.text = caption
	button.custom_minimum_size.x = width
	Workspace.button_style(button, 26)
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _image_button(parent: Control, key: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = key
	button.flat = true
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	var rim := UI._box(Color(_palette.accent, 0.08), _palette.accent_bright, 2, 10, Vector2.ZERO)
	for state: String in ["hover", "focus", "pressed"]:
		button.add_theme_stylebox_override(state, rim)
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _place_image(holder: Control, image: TextureRect) -> void:
	image.name = "Print"
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = MOUSE_FILTER_IGNORE
	holder.add_child(image)
	image.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func _display(index: int) -> void:
	_page = index
	for old: Control in _grid.get_children():
		_grid.remove_child(old)
		old.queue_free()
	var start := index * PAGE_SIZE
	var total := _results.size()
	var end := mini(start + PAGE_SIZE, total)
	var companion := ""
	if total in [1, 2]:
		var series := str(_rows[_results[0]].series)
		if Index.series_art.has(series) and _rows[_results.back()].series == series and _series_select.selected == 0:
			companion = series
	_grid.columns = clampi(total + (0 if companion.is_empty() else 1), 1, PAGE_SIZE / 2)
	_grid.visible = total > 0
	_empty.visible = total == 0
	_empty_message.text = "还没有收藏卡牌" if _scope == 1 and _owned.is_empty() else "未找到符合条件的卡牌"
	_prev.disabled = index <= 0
	_next.disabled = end >= total
	_page_number.text = "%d  /  %d" % [index + 1 if total else 0, ceili(float(total) / PAGE_SIZE)]
	_status.text = "%s    ·    %d 条" % [SCOPES[_scope], total]
	for i in range(start, end):
		_add_tile(_results[i])
	# 少量搜索结果单排放大。多页时保持末页卡位和前页一致。
	if total:
		var slots := PAGE_SIZE if total > _grid.columns else total
		for i in range(end - start, slots):
			var spacer := Control.new()
			spacer.size_flags_vertical = SIZE_EXPAND_FILL
			spacer.size_flags_horizontal = SIZE_EXPAND_FILL
			spacer.mouse_filter = MOUSE_FILTER_IGNORE
			_grid.add_child(spacer)
		if not companion.is_empty():
			_add_series_face(companion)
		Workspace.reveal(_grid, 0.75)
	_select(_pinned if not _pinned.is_empty() else (_results[start] if total else ""))

func _add_series_face(series: String) -> void:
	var button := Button.new()
	button.name = "ViewSeries"
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.size_flags_vertical = SIZE_EXPAND_FILL
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.accessibility_name = "浏览 %s 全系列" % series
	_grid.add_child(button)
	Workspace.on_list_tap(button, _view_series.bind(series))
	var art := TextureRect.new()
	_place_image(button, art)
	art.offset_top = 10
	art.offset_bottom = -76
	Art.show_on(art, Index.series_art[series])
	var label := Label.new()
	_label(button, label, 24, _palette.accent_bright)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.text = "%s  %s\n浏览全系列" % [series, Index.series_titles[series]]
	label.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	label.offset_top = -71
	label.offset_bottom = -4

func _view_series(series: String) -> void:
	_search.text = ""
	_series_select.select(_series.find(series) + 1)
	_set_scope(0)
	_series_select.grab_focus()

func _add_tile(id: String) -> void:
	var row: Dictionary = _rows[id]
	var amount := int(_owned.get(id, 0))
	var button := Button.new()
	button.name = "Card%d" % _grid.get_child_count()
	button.set_meta("id", id)
	button.accessibility_name = _caption(id)
	button.tooltip_text = button.accessibility_name
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.size_flags_vertical = SIZE_EXPAND_FILL
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	_grid.add_child(button)
	Workspace.on_list_tap(button, _choose.bind(id))
	var rim := UI._box(Color(_palette.btn_hover, 0.92), _palette.accent_bright, 2, 9, Vector2.ZERO)
	for state: String in ["hover", "pressed", "focus"]:
		button.add_theme_stylebox_override(state, rim)
	if row.image or row.get("icon", false):
		var image := TextureRect.new()
		_place_image(button, image)
		image.offset_top = 10
		image.offset_bottom = -76
		_load_scan(image, id, _results.size() > 2)
	else:
		var notice := Label.new()
		_label(button, notice, 25, _palette.text_muted)
		notice.text = "原图待补"
		notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		notice.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		notice.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		notice.offset_bottom = -70
	var title := Label.new()
	_label(button, title, 23, _palette.text)
	title.text = row.name
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	title.offset_top = -69
	title.offset_bottom = -37
	title.offset_left = 9
	title.offset_right = -9
	var counter := Label.new()
	_label(button, counter, 21, _palette.accent_bright if amount else _palette.text_muted)
	counter.text = "%s    %s" % [id, "×%d" % amount if amount else "未收"]
	counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	counter.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	counter.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	counter.offset_top = -38
	counter.offset_bottom = -6
	counter.offset_left = 8
	counter.offset_right = -8

func _caption(id: String) -> String:
	return "%s   %s   ·   持有 %d 张" % [id, _rows[id].name, int(_owned.get(id, 0))]

func _choose(id: String) -> void:
	if not _pinned.is_empty():
		if id == _pinned:
			_toggle_pin()
		elif _rows[id].image:
			_compare(id)
		elif _rows[id].get("icon", false):
			_traits.text = "法力石图标无法对比，请另选一张"
		else:
			_traits.text = "这张卡的原图待补，请另选一张"
	elif id == _selected and _rows[id].image:
		_show_print()
	else:
		_select(id)

func _select(id: String) -> void:
	_selected = id
	var pinned := not _pinned.is_empty()
	var printable := not id.is_empty() and bool(_rows[id].image)
	var show_art := printable or (not id.is_empty() and bool(_rows[id].get("icon", false)))
	_inspect.disabled = not printable
	_large.disabled = not printable
	_pin.disabled = not printable
	_pin.text = "取消对比" if pinned else "对比卡面"
	var alternate := str(_rows[id].get("alternate", "")) if show_art else ""
	_edition.visible = not pinned and _rows.has(alternate) and _rows[alternate].image
	_edition.text = "版本对照"
	if _edition.visible:
		match _rows[id].relation:
			"同号异卡": _edition.text = "同号异卡"
			"异语版": _edition.text = "中日对照"
	_placeholder.visible = not show_art
	_placeholder.text = "原图待补" if not id.is_empty() else "选择卡牌查看"
	_inspect.accessibility_name = _caption(id) if not id.is_empty() else "尚未选择"
	for item: Control in _grid.get_children():
		if item is Button and item.has_meta("id"):
			var current: bool = item.get_meta("id") == id
			var bg: Color = _palette.accent_soft if current else _palette.panel_bg
			var stroke: Color = _palette.accent if current else _palette.border
			item.add_theme_stylebox_override("normal", UI._box(bg, stroke, 3 if current else 1, 9, Vector2.ZERO))
	_load_scan(_portrait, id if show_art else "")
	_subtitle.text = ""
	_title.text = ""
	_traits.text = ""
	if id.is_empty():
		return
	_subtitle.text = "%s    ·    持有 %d 张" % [id, int(_owned.get(id, 0))]
	_title.text = _rows[id].name
	_traits.text = _rows[id].traits if not str(_rows[id].traits).is_empty() else "收录系列   " + str(_rows[id].series)
	if pinned:
		_traits.text = "已固定此卡，请从右侧选择另一张"
	elif OLD_IDS.values().has(id):
		_traits.text = "合并旧号 %s 的持有量" % str(OLD_IDS.find_key(id))
	Workspace.reveal(_portrait, 0.66)

func _load_scan(image: TextureRect, id: String, thumb: bool = false) -> void:
	if not id.is_empty() and image.get_meta(&"scan", "") == id and image.texture and image.texture != BACK:
		return
	image.material = Workspace.print_material()
	if not id.is_empty() and _rows[id].get("icon", false):
		image.set_meta(&"scan", id)
		image.tooltip_text = "构筑用法力石图标"
		image.texture = DB.get_art_texture(DB.get_card(id))
		return
	Prints.render_card(image, id, thumb)
	if not id.is_empty() and not image.texture:
		image.texture = BACK

func _toggle_pin() -> void:
	_pinned = _selected if _pinned.is_empty() else ""
	if _pinned.is_empty() and not _selected in _results.slice(_page * PAGE_SIZE, (_page + 1) * PAGE_SIZE):
		_select(_results[_page * PAGE_SIZE] if _results.size() else "")
	else:
		_select(_selected)

func _show_print() -> void:
	if has_node("PrintShowcase") or _selected.is_empty() or not _rows[_selected].image:
		return
	var ids: Array[String] = []
	for i in range(_page * PAGE_SIZE, mini((_page + 1) * PAGE_SIZE, _results.size())):
		if _rows[_results[i]].image:
			ids.append(_results[i])
	if _selected not in ids:
		ids = [_selected]
	Prints.open(self, _selected, ids)

func _compare_edition() -> void:
	_compare(_rows[_selected].alternate)

func _compare(id: String) -> void:
	if is_instance_valid(_pair):
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus:
		_pair_source = weakref(focus)
	_pair = ColorRect.new()
	_pair.name = "Comparison"
	_pair.color = _palette.bg_deep
	_pair.z_index = 2
	add_child(_pair)
	_pair.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var safe := SafeFrame.new()
	_pair.add_child(safe)
	var body := VBoxContainer.new()
	safe.add_child(body)
	body.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	body.anchor_left = 0.055
	body.anchor_right = 0.945
	body.anchor_top = 0.033
	body.anchor_bottom = 0.97
	body.add_theme_constant_override("separation", 15)
	var heading := _row(body, 18)
	var title := Label.new()
	_label(heading, title, 36, _palette.accent_bright)
	title.text = "卡面对比"
	if _rows[_selected].get("alternate", "") == id:
		match _rows[_selected].relation:
			"同号异卡": title.text = "同号异卡"
			"异画": title.text = "同名异画"
			"同图": title.text = "同图版本"
			"异语版": title.text = "中日版本对照"
	var hint := Label.new()
	_label(heading, hint, 25, _palette.text_muted)
	hint.text = "选择任一卡面阅读原卡"
	hint.size_flags_horizontal = SIZE_EXPAND_FILL
	var back := _button(heading, "Return", "返回收藏册", _close_pair, 210)
	var panels := _row(body, 40)
	panels.size_flags_vertical = SIZE_EXPAND_FILL
	var keys: Array[String] = [_selected, id]
	for code: String in keys:
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 16)
		column.size_flags_horizontal = SIZE_EXPAND_FILL
		panels.add_child(column)
		var view := _image_button(column, "CompareCard", _read_pair.bind(code, keys))
		view.accessibility_name = _caption(code)
		view.size_flags_vertical = SIZE_EXPAND_FILL
		var art := TextureRect.new()
		_place_image(view, art)
		_load_scan(art, code)
		var label := Label.new()
		_label(column, label, 28, _palette.text)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.text = _caption(code)
	back.grab_focus()
	Workspace.reveal(_pair, 0.75)

func _read_pair(code: String, ids: Array[String]) -> void:
	if not has_node("PrintShowcase"):
		Prints.open(self, code, ids)

func _close_pair() -> void:
	if not is_instance_valid(_pair):
		return
	_pair.hide()
	_pair.queue_free()
	_pair = null
	if _pair_source:
		var previous := _pair_source.get_ref() as Control
		if previous and previous.is_visible_in_tree():
			previous.grab_focus()
			return
	_pin.grab_focus()

func _step(delta: int) -> void:
	var index := _page + delta
	if index >= 0 and index * PAGE_SIZE < _results.size():
		var owner := get_viewport().gui_get_focus_owner()
		var move := owner and (_grid.is_ancestor_of(owner) or owner == _prev or owner == _next)
		_display(index)
		if move:
			(_grid.get_child(0) as Button).grab_focus()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or is_queued_for_deletion() or has_node("PrintShowcase"):
		return
	if has_node("TouchChoices") or _series_select.get_popup().visible or _order.get_popup().visible:
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		if is_instance_valid(_pair):
			_close_pair()
		elif not _pinned.is_empty():
			_toggle_pin()
		elif _search.has_focus() and not _search.text.is_empty():
			_search.clear()
			_apply()
		else:
			_close()
	elif is_instance_valid(_pair):
		return
	elif event.is_action_pressed(&"ui_page_down") or event.is_action_pressed(&"ui_page_up"):
		get_viewport().set_input_as_handled()
		_step(1 if event.is_action_pressed(&"ui_page_down") else -1)
	elif event is InputEventMouseButton and event.pressed and _grid.get_global_rect().has_point(event.position):
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			get_viewport().set_input_as_handled()
			_step(1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
	elif event is InputEventScreenTouch:
		if event.pressed and _touch_index < 0 and _grid.visible and _grid.get_global_rect().has_point(event.position):
			_touch_start = event.position
			_touch_index = event.index
		elif not event.pressed and event.index == _touch_index:
			_touch_index = -1
			var offset: Vector2 = event.position - _touch_start
			if not event.canceled and absf(offset.x) > maxf(65.0, absf(offset.y) * 1.2):
				_step(1 if offset.x < 0.0 else -1)

func _close() -> void:
	hide()
	if _previous:
		var target := _previous.get_ref() as Control
		if target and target.is_visible_in_tree():
			target.grab_focus()
	queue_free()

func _focus_changed(control: Control) -> void:
	if not is_visible_in_tree() or is_queued_for_deletion() or has_node("PrintShowcase"):
		return
	if is_instance_valid(_pair) and _pair.visible:
		if not _pair.is_ancestor_of(control):
			(_pair.find_child("Return", true, false) as Button).grab_focus.call_deferred()
	elif not is_ancestor_of(control):
		_dismiss.grab_focus.call_deferred()
