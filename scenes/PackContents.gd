extends VBoxContainer
## 只读收录页。引用编号不同的版本放在附页，不加入抽取列表。

signal back_pressed
signal card_requested(id: String, sequence: Array[String])

const Palette := preload("res://core/UITheme.gd")
const Showcase := preload("res://scenes/PrintShowcase.gd")
const CARD_BACK := preload("res://assets/ui/back.png")
const PAGE_SIZE := 12

var _pool: Array[String] = []
var _supplements: Array[String] = []
var _related: Array[String] = []
var _related_note := ""
var _matches: Array[String] = []
var _images: Array[String] = []
var _page := 0
var _accent: Color
var _height: float
var _search := LineEdit.new()
var _related_button: Button
var _grid := GridContainer.new()
var _status := Label.new()
var _notice := Label.new()
var _prev := Button.new()
var _next := Button.new()
var _empty := Label.new()


static func has_image(id: String) -> bool:
	var card := CardDatabase.get_card(id)
	# 跨系列条目也可来自尚未载入规则表的原卡扫描目录。
	return not card or card.art_source != "archive" or card.has_archive_art


func populate(info: Dictionary, candidates: Array, extras_by_id: Array[String], touch_height: float) -> void:
	name = "PackContents"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_theme_constant_override("separation", 16)
	_accent = info.accent
	_height = touch_height
	for item: Variant in candidates:
		_pool.append(item.id if item is CardData else str(item))
	_supplements.assign(extras_by_id)
	_pool.append_array(_supplements)
	var extras: Array = info.get("related_series", [])
	_related_note = str(info.get("related_note", "附见旧库异号实卡，沿用资料库编号，不计入本期抽取。"))
	if not extras.is_empty():
		for card: CardData in CardDatabase.get_all_cards():
			if card.id.get_slice("-", 0) in extras:
				_related.append(card.id)
	_pool.sort_custom(_by_number)
	_related.sort_custom(_by_number)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 22)
	add_child(head)
	var back := Button.new()
	_add_button(head, back, "BackToPack", "返回卡包", back_pressed.emit)
	var caption := Label.new()
	caption.name = "ContentsTitle"
	caption.text = "%s   %s     /     已收录 %d 张" % [info.code, info.label, _pool.size()]
	if not _supplements.is_empty():
		caption.text += "，其中 %d 张参与抽取" % candidates.size()
	caption.add_theme_color_override("font_color", _accent)
	caption.add_theme_font_size_override("font_size", 29)
	caption.size_flags_horizontal = SIZE_EXPAND_FILL
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head.add_child(caption)
	if not _related.is_empty():
		_related_button = Button.new()
		_add_button(head, _related_button, "RelatedPrints", "附见异号卡  %d" % _related.size(), _toggle_related)
		_related_button.toggle_mode = true
	_search.name = "SearchPrints"
	_search.custom_minimum_size = Vector2(430, _height)
	_search.add_theme_font_size_override("font_size", 25)
	_search.placeholder_text = "输入卡号或卡名"
	_search.clear_button_enabled = true
	_search.text_changed.connect(_filter)
	head.add_child(_search)
	_grid.name = "ContentsGrid"
	_grid.columns = PAGE_SIZE / 2
	_grid.size_flags_vertical = SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 12)
	add_child(_grid)
	_empty.name = "NoResults"
	_empty.text = "没有找到相符的卡牌，请试试其他卡名或编号。"
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty.size_flags_vertical = SIZE_EXPAND_FILL
	_empty.add_theme_font_size_override("font_size", 29)
	add_child(_empty)
	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 18)
	add_child(nav)
	_notice.name = "ContentsNotice"
	_notice.text = "轻点已收录的卡图查看原卡。浏览不会改变收藏。"
	_notice.add_theme_font_size_override("font_size", 23)
	_notice.add_theme_color_override("font_color", Palette.get_palette().text_muted)
	_notice.size_flags_horizontal = SIZE_EXPAND_FILL
	nav.add_child(_notice)
	_add_button(nav, _prev, "PreviousPrints", "上一页", _step.bind(-1))
	_status.name = "PrintsPage"
	_status.custom_minimum_size.x = 258
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.add_theme_font_size_override("font_size", 24)
	nav.add_child(_status)
	_add_button(nav, _next, "NextPrints", "下一页", _step.bind(1))
	_filter("")
	back.grab_focus()


func _add_button(parent: Control, btn: Button, id: String, caption: String, action: Callable) -> void:
	btn.name = id
	btn.text = caption
	btn.custom_minimum_size = Vector2(176, _height)
	btn.add_theme_font_size_override("font_size", 24)
	btn.pressed.connect(action)
	parent.add_child(btn)


func _by_number(a: String, b: String) -> bool:
	return a.naturalnocasecmp_to(b) < 0


func _toggle_related() -> void:
	if _related_button.button_pressed:
		_related_button.text = "返回本期收录"
		_notice.text = _related_note
	else:
		_related_button.text = "附见异号卡  %d" % _related.size()
		_notice.text = "轻点已收录的卡图查看原卡。浏览不会改变收藏。"
	_search.text = ""
	_filter("")


func _filter(query: String) -> void:
	var term := query.strip_edges().to_lower()
	_matches.clear()
	_images.clear()
	var source := _related if _related_button and _related_button.button_pressed else _pool
	for id: String in source:
		if term.is_empty() or term in id.to_lower() or term in Showcase.printed_title(id).to_lower():
			_matches.append(id)
			if has_image(id):
				_images.append(id)
	_display(0)


func navigate(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_page_down") or event.is_action_pressed(&"ui_page_up"):
		_step(1 if event.is_action_pressed(&"ui_page_down") else -1)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and _grid.get_global_rect().has_point(event.position):
		if event.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP]:
			_step(1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
			get_viewport().set_input_as_handled()


func _step(direction: int) -> void:
	var page := _page + direction
	if page >= 0 and page * PAGE_SIZE < _matches.size():
		var focus := get_viewport().gui_get_focus_owner()
		var adjust := focus and (_grid.is_ancestor_of(focus) or focus == _prev or focus == _next)
		_display(page)
		if adjust:
			var first := _grid.get_child(0) as Button
			if not first.disabled:
				first.grab_focus()
			else:
				_search.grab_focus()


func _display(page: int) -> void:
	_page = page
	var count := _matches.size()
	_prev.disabled = page < 1
	_next.disabled = (page + 1) * PAGE_SIZE >= count
	_status.text = "%d 张    ·    %d / %d" % [count, 0 if count == 0 else page + 1, ceili(float(count) / PAGE_SIZE)]
	_grid.visible = count > 0
	_empty.visible = count == 0
	for old: Control in _grid.get_children():
		_grid.remove_child(old)
		old.queue_free()
	if not count:
		return
	var start := page * PAGE_SIZE
	var end := mini(count, start + PAGE_SIZE)
	var visible_count := end - start
	# 只有一行时居中放大，补齐末行空位以保持多行卡片等宽。
	_grid.columns = mini(visible_count, PAGE_SIZE / 2)
	for i in range(start, end):
		_add_print(_matches[i])
	for i in range(visible_count, PAGE_SIZE if visible_count > _grid.columns else visible_count):
		var blank := Control.new()
		blank.mouse_filter = MOUSE_FILTER_IGNORE
		blank.size_flags_vertical = SIZE_EXPAND_FILL
		blank.size_flags_horizontal = SIZE_EXPAND_FILL
		_grid.add_child(blank)


func _add_print(id: String) -> void:
	var title := Showcase.printed_title(id)
	var tile := Button.new()
	tile.name = "Print_" + id
	tile.accessibility_name = "%s  %s" % [id, title]
	if id in _supplements:
		tile.accessibility_name = "仅看 · " + tile.accessibility_name
	tile.tooltip_text = tile.accessibility_name
	tile.size_flags_vertical = SIZE_EXPAND_FILL
	tile.size_flags_horizontal = SIZE_EXPAND_FILL
	tile.flat = true
	var rim := Palette._box(Color(_accent, 0.07), Color(_accent, 0.65), 2, 10, Vector2.ZERO)
	for state: String in ["hover", "pressed", "focus"]:
		tile.add_theme_stylebox_override(state, rim)
	_grid.add_child(tile)
	var label := Label.new()
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.text = tile.accessibility_name
	if id in _supplements:
		label.add_theme_color_override("font_color", _accent)
	label.add_theme_font_size_override("font_size", 21)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tile.add_child(label)
	label.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if not has_image(id):
		tile.disabled = true
		tile.add_theme_stylebox_override("disabled", Palette._box(Color(_accent, 0.04), Color(_accent, 0.38), 1, 10, Vector2.ZERO))
		label.add_theme_font_size_override("font_size", 32 if _grid.columns < 5 else 22)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.text = "%s\n%s\n原图待补" % [id, title]
		if id in _supplements:
			label.text += "\n不参与抽取"
		label.add_theme_color_override("font_color", Palette.get_palette().text_muted)
		return
	label.anchor_top = 1.0
	label.offset_top = -42
	var image := TextureRect.new()
	image.name = "Thumb"
	image.mouse_filter = MOUSE_FILTER_IGNORE
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tile.add_child(image)
	image.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	image.offset_top = 8
	image.offset_bottom = -44
	Showcase.render_card(image, id, true)
	if not image.texture:
		image.texture = CARD_BACK
	tile.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	tile.pressed.connect(func() -> void:
		tile.grab_focus()
		card_requested.emit(id, _images)
	)
