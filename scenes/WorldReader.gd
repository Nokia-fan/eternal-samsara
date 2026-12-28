extends ColorRect
## 图文索引。叙述、图中身份和印刷小字分开显示，图像可以单独查看。
const SafeFrame := preload("res://scenes/SafeFrame.gd")
const UI := preload("res://core/UITheme.gd")
const Settings := preload("res://core/GameSettings.gd")
const Motion := preload("res://scenes/ScreenMotion.gd")
const Paint := preload("res://scenes/Illustration.gd")
const Credits := preload("res://scenes/ArtCredits.gd")
const Prints := preload("res://scenes/PrintShowcase.gd")
const Emblem := preload("res://scenes/EmblemButton.gd")
const DIRECTORY_COLUMNS := 6
# The prose occupies the left side. Protect the important details in a spread
# without changing the full, unmasked painting in the inspection view.
const INSET_WIDTH := {
	"molly": 0.55, "fates": 0.77, "ark": 0.68, "swordmaster": 0.72,
	"sd": 0.50, "goddess": 0.50, "eva": 0.83, "apocalypse": 0.66,
	"reader": 0.70, "rift": 0.69, "sword": 0.81, "dream": 0.80,
	"hatter": 0.80, "hunter": 0.78, "seal": 0.69, "zhou": 0.68,
	"valley": 0.68, "bamboo": 0.76, "warform": 0.65, "rin": 0.61,
	"trio": 0.74, "awake": 0.82, "rivals": 0.86,
}
const BOOK := "res://data/cards/story_book.json"
const BANNERS := "res://data/cards/story_banners.json"
const GOLD := Color("f7d698")
const IVORY := Color("fff8e9")
const PALE := Color("d5e2ee")
const INK := Color("060f1c")
var _target := 0.0
var _pages: Array = []
var _page := 0
var _previous_focus: WeakRef
var _previous := TextureRect.new()
var _painting := TextureRect.new()
var _controls := Control.new()
var _safe := SafeFrame.new()
var _toolbar := HBoxContainer.new()
var _prose := VBoxContainer.new()
var _scroll := ScrollContainer.new()
var _caption := Label.new()
var _heading := Label.new()
var _body := Label.new()
var _closing := Label.new()
var _note := Label.new()
var _cards := HBoxContainer.new()
var _series := Label.new()
var _counter := Label.new()
var _credit_mode := false
var _credit_btn: Button
var _view_btn: Button
var _toc_btn: Button
var _prev_btn: Button
var _next_btn: Button
var _back_btn: Button
var _view := Button.new()
var _toc := ColorRect.new()
var _toc_links: Array[Button] = []
var _retry := Button.new()
var _watch := Timer.new()
var _blend: Tween
var _fade: Tween
var _motion := true
var _touch_index := -1
var _touch_origin := Vector2.ZERO
var _inset := ShaderMaterial.new()

static func open(parent: Control, page_id: String = "") -> Control:
	if parent.has_node("WorldReader"):
		return parent.get_node("WorldReader") as Control
	var book := new()
	book.name = "WorldReader"
	book.z_index = 80
	var focus := parent.get_viewport().gui_get_focus_owner()
	if focus:
		book._previous_focus = weakref(focus)
	book._pages = JSON.parse_string(FileAccess.get_file_as_string(BOOK)) as Array
	for i in book._pages.size():
		if book._pages[i].id == page_id:
			book._page = i
			break
	parent.add_child(book)
	return book

func _ready() -> void:
	_target = SafeFrame.touch_target(get_viewport())
	color = INK
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	UI.apply_to(self)
	_motion = not bool(Settings.get_val("reduce_motion", false))
	for art: TextureRect in [_previous, _painting]:
		add_child(art)
		art.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.mouse_filter = MOUSE_FILTER_IGNORE
	_painting.name = "Illustration"
	_inset.shader = preload("res://assets/ui/story_edge.gdshader")
	add_child(_controls)
	_controls.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_gradient(Vector2.RIGHT, [0, 0.32, 0.445, 0.491, 0.57, 0.70], ["030b17fa","071323e6","061322cc","061322a8","07101b30","06101d00"])
	_gradient(Vector2.DOWN, [0, 0.16, 0.58, 0.76, 1], ["03091987","07132200","07132200","07101b87","030a16fe"])
	_controls.add_child(_safe)
	_build_toolbar()
	_build_text()
	_build_footer()
	_build_contents()
	_view.name = "ReturnToStory"
	_view.accessibility_name = "返回图文"
	_view.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for state: String in ["normal", "hover", "focus", "pressed"]:
		_view.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_view.pressed.connect(_clean.bind(false))
	add_child(_view)
	_view.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_view.hide()
	_watch.one_shot = true
	_watch.wait_time = 6.0
	_watch.timeout.connect(_retry.show)
	add_child(_watch)
	_open_page(_page)
	_toc_btn.grab_focus()
	Motion.reveal(self, 0.1)

func _gradient(to: Vector2, offsets: PackedFloat32Array, colors: Array) -> void:
	var tone := GradientTexture2D.new()
	tone.width = 768 if to.x else 4
	tone.height = 4 if to.x else 512
	tone.fill_to = to
	tone.gradient = Gradient.new()
	tone.gradient.offsets = offsets
	var values := PackedColorArray()
	for code: String in colors:
		values.append(Color(code))
	tone.gradient.colors = values
	var veil := TextureRect.new()
	veil.texture = tone
	veil.mouse_filter = MOUSE_FILTER_IGNORE
	veil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_controls.add_child(veil)
	veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func _place(c: Control, l: float, t: float, r: float, b: float) -> void:
	_safe.add_child(c)
	c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	c.anchor_left = l
	c.anchor_top = t
	c.anchor_right = r
	c.anchor_bottom = b

func _label(parent: Container, label: Label, points: int, ink: Color) -> Label:
	parent.add_child(label)
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", ink)
	label.add_theme_color_override("font_shadow_color", Color("000713b0"))
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label

func _build_toolbar() -> void:
	_place(_toolbar, 0.045, 0.01 if _target > 115 else 0.025, 0.522, 0.112)
	_toolbar.add_theme_constant_override("separation", 18)
	_back_btn = _button(_toolbar, "Return", "‹  大厅", _close, 154)
	_toc_btn = Emblem.make(_toolbar, "Contents", "目录", "book", Emblem.Kind.TOOL, _toggle_contents, Vector2(169, 90))
	var masthead := _label(_toolbar, Label.new(), 25, GOLD)
	masthead.text = "世 界 档 案"
	masthead.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	masthead.size_flags_horizontal = SIZE_EXPAND_FILL
	_credit_btn = _button(_toolbar, "Details", "画中人", _toggle_credits, 164)
	_view_btn = Emblem.make(_toolbar, "View", "看原画", "view", Emblem.Kind.TOOL, _clean.bind(true), Vector2(194, 90))
	_view_btn.tooltip_text = "隐藏图文，点击画面返回"
	_place(_retry, 0.68, 0.46, 0.88, 0.55)
	_retry.text = "重新载入插画"
	_retry.pressed.connect(_load_art)
	_retry.hide()

func _build_text() -> void:
	_place(_prose, 0.051, 0.165 if _target > 115 else 0.145, 0.486, 0.743)
	_prose.add_theme_constant_override("separation", 10)
	_label(_prose, _caption, 25, GOLD)
	_label(_prose, _heading, 63, IVORY)
	_heading.name = "Title"
	_heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var line := HBoxContainer.new()
	_prose.add_child(line)
	line.add_theme_constant_override("separation", 12)
	for shade: Color in [GOLD, Color("edd19e62")]:
		var bar := ColorRect.new()
		line.add_child(bar)
		bar.color = shade
		bar.custom_minimum_size = Vector2(113, 3)
		if shade != GOLD:
			bar.size_flags_horizontal = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.follow_focus = true
	_prose.add_child(_scroll)
	var lines := VBoxContainer.new()
	_scroll.add_child(lines)
	lines.size_flags_horizontal = SIZE_EXPAND_FILL
	lines.add_theme_constant_override("separation", 17)
	_label(lines, _body, 32, IVORY)
	_label(lines, _closing, 32, IVORY)
	_label(lines, _note, 27, GOLD)
	_body.name = "Narrative"
	_note.name = "Evidence"
	for label: Label in [_body, _closing, _note]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_constant_override("line_spacing", 6)

func _build_footer() -> void:
	_place(_series, 0.051, 0.75, 0.69, 0.793)
	_series.add_theme_font_size_override("font_size", 24)
	_series.add_theme_color_override("font_color", PALE)
	_series.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(_cards, 0.014 if _target > 135 else 0.048, 0.802, 0.699, 0.973)
	_cards.add_theme_constant_override("separation", 2 if _target > 120 else 16)
	_cards.name = "Prints"
	var nav := HBoxContainer.new()
	_place(nav, 0.706, 0.832, 0.958, 0.939)
	nav.add_theme_constant_override("separation", 11)
	_prev_btn = _button(nav, "Previous", "‹  上一篇", _move.bind(-1), 154)
	_label(nav, _counter, 25, IVORY)
	_counter.size_flags_horizontal = SIZE_EXPAND_FILL
	_counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_next_btn = _button(nav, "Next", "下一篇  ›", _move.bind(1), 154)

func _button(parent: Container, marker: String, caption: String, action: Callable, width: int) -> Button:
	var button := Button.new()
	button.name = marker
	button.text = caption
	button.custom_minimum_size = Vector2(width, maxf(90, _target))
	button.add_theme_stylebox_override("normal", UI._box(Color("091525d6"), Color("dbc49178"), 1, 7, Vector2(12, 6)))
	button.add_theme_font_size_override("font_size", 28)
	button.add_theme_color_override("font_color", IVORY)
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _build_contents() -> void:
	_toc.name = "Directory"
	_toc.color = Color("050d1bf5")
	add_child(_toc)
	_toc.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var safe := SafeFrame.new()
	_toc.add_child(safe)
	var stack := VBoxContainer.new()
	safe.add_child(stack)
	stack.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	stack.anchor_left = 0.055
	stack.anchor_top = 0.014 if _target > 120 else 0.058
	stack.anchor_right = 0.945
	stack.anchor_bottom = 1.0 - stack.anchor_top
	stack.add_theme_constant_override("separation", 8 if _target > 120 else 34)
	var head := HBoxContainer.new()
	stack.add_child(head)
	head.add_theme_constant_override("separation", 18)
	var title := _label(head, Label.new(), 48, IVORY)
	title.text = "世界档案   /   目录"
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	var sources := _button(head, "Banners", "旧官网题图考证", _show_banners, 298)
	var close := _button(head, "Back", "收起目录", _toggle_contents, 208)
	var grid := GridContainer.new()
	stack.add_child(grid)
	grid.size_flags_vertical = SIZE_EXPAND_FILL
	grid.columns = DIRECTORY_COLUMNS
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 6 if _target > 120 else 20)
	for i in _pages.size():
		var page: Dictionary = _pages[i]
		var link := _button(grid, str(page.id), "%02d   %s\n%s" % [i+1, page.section, page.title], _select_page.bind(i), 0)
		link.size_flags_horizontal = SIZE_EXPAND_FILL
		link.size_flags_vertical = SIZE_EXPAND_FILL
		link.add_theme_font_size_override("font_size", 27)
		link.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		link.add_theme_constant_override("line_spacing", 9)
		_toc_links.append(link)
	var controls: Array[Button] = [sources, close]
	controls.append_array(_toc_links)
	_focus_cycle(controls, true)
	_toc.hide()

func _show_banners() -> void:
	if has_node("PrintShowcase"):
		return
	var entries := JSON.parse_string(FileAccess.get_file_as_string(BANNERS)) as Dictionary
	var ids: Array[String] = []
	var captions := {}
	for entry: Dictionary in entries.values():
		ids.append(entry.id)
		captions[entry.id] = "旧官网题图   /   %s\n%s" % [entry.section, entry.detail]
	if not ids.is_empty():
		Prints.open(self, ids[0], ids, "", "", captions)

func _toggle_contents() -> void:
	_toc.visible = not _toc.visible
	if _toc.visible:
		_toc_links[_page].grab_focus()
		Motion.reveal(_toc, 0.28)
	else:
		_toc_btn.grab_focus()

func _select_page(i: int) -> void:
	_toggle_contents()
	_open_page(i)

func _move(delta: int) -> void:
	_open_page(posmod(_page + delta, _pages.size()))

func _open_page(index: int) -> void:
	_page = index
	_credit_mode = false
	_counter.text = "%02d / %02d" % [index + 1, _pages.size()]
	_toc_links[index].add_theme_color_override("font_color", GOLD)
	for i in _toc_links.size():
		if i != index:
			_toc_links[i].remove_theme_color_override("font_color")
	_set_text()
	_load_art()
	if _motion:
		if _fade and _fade.is_valid():
			_fade.kill()
		_fade = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
		_fade.tween_property(_prose, "modulate:a", 1.0, 0.21 * Settings.get_anim_scale()).from(0.24)

func _set_text() -> void:
	var page: Dictionary = _pages[_page]
	_caption.text = "%02d    /    %s      ·      %s" % [_page + 1, page.section, page.source]
	_heading.text = page.title
	_credit_btn.text = "读故事" if _credit_mode else "画中人"
	var paragraphs := str(page.body).split("\n\n", true, 1)
	_body.text = paragraphs[0]
	_closing.text = paragraphs[1] if paragraphs.size() > 1 else ""
	_closing.visible = not _credit_mode and not _closing.text.is_empty()
	_note.text = page.note
	var ids: Array = page.cards.duplicate()
	if _credit_mode:
		_heading.text = "画面与实卡"
		var lines := PackedStringArray()
		for entry: Dictionary in Credits.entries(page.art):
			var source := ("    ·    " + str(entry.id)) if entry.id else ""
			lines.append("%s  /  %s%s\n%s" % [entry.where, entry.who, source, entry.detail])
		_body.text = "\n\n".join(lines)
		_note.text = "本作新绘。画面中的组合与动作属于创作，相关材料见下方实卡。"
		ids = Credits.references(page.art)
		for id: String in page.cards:
			if not ids.has(id):
				ids.append(id)
	_body.add_theme_font_size_override("font_size", 29 if _credit_mode else 32)
	_scroll.scroll_vertical = 0
	_show_prints(ids, page.art)

func _toggle_credits() -> void:
	_credit_mode = not _credit_mode
	_set_text()
	Motion.reveal(_scroll)

func _show_prints(ids: Array, key: String) -> void:
	var focused := get_viewport().gui_get_focus_owner()
	if focused and _cards.is_ancestor_of(focused):
		_next_btn.grab_focus()
	for child: Node in _cards.get_children():
		_cards.remove_child(child)
		child.queue_free()
	_series.text = "关联实卡     /     %d 张      ·      点按查看卡面与小字" % ids.size()
	var controls: Array[Button] = [_back_btn, _toc_btn, _credit_btn, _view_btn]
	var width := minf(119.0, (1200.0 - (ids.size() - 1) * 16) / ids.size())
	for id: String in ids:
		var button := _button(_cards, id, "", _inspect.bind(id, ids, key), 0)
		button.custom_minimum_size.x = maxf(width, _target)
		button.tooltip_text = id + "    " + Prints.printed_title(id)
		button.accessibility_name = button.tooltip_text
		button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		var face := TextureRect.new()
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		face.mouse_filter = MOUSE_FILTER_IGNORE
		button.add_child(face)
		face.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		Prints.render_card(face, id, true)
		controls.append(button)
	controls.append(_prev_btn)
	controls.append(_next_btn)
	_focus_cycle(controls, false)

func _focus_cycle(items: Array[Button], grid: bool) -> void:
	for i in items.size():
		var button := items[i]
		button.focus_previous = button.get_path_to(items[i-1])
		button.focus_next = button.get_path_to(items[(i + 1) % items.size()])
		var step := DIRECTORY_COLUMNS if grid else 1
		button.focus_neighbor_top = button.get_path_to(items[maxi(0, i-step)])
		button.focus_neighbor_bottom = button.get_path_to(items[i + step] if i + step < items.size() else items[0])
		button.focus_neighbor_left = button.focus_previous
		button.focus_neighbor_right = button.focus_next

func _inspect(id: String, ids: Array, key: String) -> void:
	if not has_node("PrintShowcase"):
		Prints.open(self, id, ids, "", key)

func _load_art() -> void:
	if _blend and _blend.is_valid():
		_blend.kill()
	_previous.texture = _painting.texture
	_previous.material = _painting.material
	_previous.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_previous.anchor_left = _painting.anchor_left
	_previous.anchor_top = _painting.anchor_top
	_previous.anchor_bottom = _painting.anchor_bottom
	_previous.modulate.a = 1.0
	_painting.texture = null
	_painting.modulate.a = 1.0
	_view_btn.disabled = true
	_retry.hide()
	_watch.start()
	if _motion and _previous.texture:
		_blend = create_tween()
		_blend.tween_property(_previous, "modulate:a", 0.0, 0.20 * Settings.get_anim_scale())
	else:
		_previous.texture = null
	Paint.bind_art(_painting, _pages[_page].art, _display)

func _display(picture: Texture2D) -> void:
	_watch.stop()
	_retry.hide()
	_view_btn.disabled = false
	_painting.texture = picture
	_frame_art()
	if _blend and _blend.is_valid():
		_blend.kill()
	if _motion:
		_blend = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
		_blend.tween_property(_painting, "modulate:a", 1.0, 0.35 * Settings.get_anim_scale()).from(0.0)
		_blend.tween_callback(_clear_previous)
	else:
		_clear_previous()

func _clear_previous() -> void:
	_previous.texture = null

func _frame_art() -> void:
	# Group portraits need room for the leftmost figure. The clean viewer
	# always displays the whole composition at its native aspect ratio.
	_painting.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_painting.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_painting.material = null
	if _view.visible:
		return
	var width := float(INSET_WIDTH.get(_pages[_page].id, 0.0))
	if width <= 0.0:
		_painting.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		return
	_painting.anchor_left = 1.0 - width
	_painting.anchor_top = (0.93 - width) * 0.5
	_painting.anchor_bottom = _painting.anchor_top + width
	_painting.material = _inset

func _clean(enabled: bool) -> void:
	_view.visible = enabled
	_controls.visible = not enabled
	_frame_art()
	if enabled:
		_view.grab_focus()
	else:
		_view_btn.grab_focus()
		Motion.reveal(_controls, 0.0)

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or is_queued_for_deletion() or has_node("PrintShowcase"):
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _toc.visible:
			_toggle_contents()
		elif _view.visible:
			_clean(false)
		else:
			_close()
		return
	if _toc.visible:
		return
	if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		get_viewport().set_input_as_handled()
		_move(-1 if event.is_action_pressed("ui_left") else 1)
	elif event is InputEventScreenTouch and not _view.visible:
		var touch := event as InputEventScreenTouch
		if touch.pressed and _touch_index < 0 and touch.position.y > size.y * 0.14 and touch.position.y < size.y * 0.743:
			_touch_index = touch.index
			_touch_origin = touch.position
		elif not touch.pressed and touch.index == _touch_index:
			_touch_index = -1
			var delta := touch.position - _touch_origin
			if not touch.canceled and absf(delta.x) > maxf(size.x * 0.07, absf(delta.y) * 1.7):
				_move(1 if delta.x < 0 else -1)
				get_viewport().set_input_as_handled()

func _close() -> void:
	if _previous_focus:
		var focus := _previous_focus.get_ref() as Control
		if focus and focus.is_visible_in_tree():
			focus.grab_focus()
	hide()
	queue_free()
