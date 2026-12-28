extends Control
## AI 预组。筛选与保存使用原始预组数据，列表只在进入可视范围后请求封面。

const UIThemeRef := preload("res://core/UITheme.gd")
const DeckManagerRef := preload("res://core/DeckManager.gd")
const CardDatabaseRef := preload("res://data/cards/CardDatabase.gd")
const SafeFrame := preload("res://scenes/SafeFrame.gd")
const Showcase := preload("res://scenes/PrintShowcase.gd")
const Workspace := preload("res://scenes/DeckWorkspace.gd")
const Index := preload("res://scenes/PrintIndex.gd")

var _presets: Array[Dictionary] = []
var _filtered: Array[Dictionary] = []
var _selected_elem := "全部"
var _search_query := ""
var _selected_preset: Dictionary = {}
var _search_terms: Dictionary = {}
var _card_terms: Dictionary = {}
var _left_scroll := ScrollContainer.new()
var _list_scroll := ScrollContainer.new()
var _grid := GridContainer.new()
var _search_edit := LineEdit.new()
var _filter_buttons: Dictionary = {}
var _card_panels: Dictionary = {}
var _card_titles: Dictionary = {}
var _pending_covers: Dictionary = {}
var _count_label := Label.new()
var _empty := VBoxContainer.new()
var _details := PanelContainer.new()
var _cover_rect := TextureRect.new()
var _zoom := Button.new()
var _detail_title := Label.new()
var _detail_meta := Label.new()
var _detail_strategy := Label.new()
var _card_list_box := VBoxContainer.new()
var _card_preview_label := RichTextLabel.new()
var _toast_label := Label.new()
var _btn_add_deck := Button.new()
var _btn_play_now := Button.new()
var _card_ids: Array[String] = []
var _reader_ids: Array[String] = []
var _current_id := ""
var _rows: Dictionary = {}

func _ready() -> void:
	if _grid.get_parent() == null:
		CardDatabaseRef.initialize()
		UIThemeRef.apply_to(self)
		_load_presets()
		_build_ui()
		_build_tiles()
		_apply_filter("全部")
	# 预组检查可在进入场景树前预建牌表，此时尚无视口。
	if is_inside_tree():
		preload("res://scenes/WebTouchCancel.gd").install(self)
		_resize_touch()
		if not get_viewport().size_changed.is_connected(_resize_touch):
			get_viewport().size_changed.connect(_resize_touch)

func _resize_touch() -> void:
	Workspace.measure(get_viewport())
	Workspace.resize_rows(self)
	_search_edit.custom_minimum_size.y = Workspace.row_height()
	var short := Workspace.short_screen()
	_search_edit.add_theme_font_size_override("font_size", 26 if short else 24)
	_detail_meta.add_theme_font_size_override("font_size", 24 if short else 22)
	_detail_strategy.add_theme_font_size_override("font_size", 24 if short else 22)
	_card_preview_label.add_theme_font_size_override("normal_font_size", 24 if short else 21)
	_load_visible_covers.call_deferred()

func _load_presets() -> void:
	_presets.clear()
	var path := "res://data/cards/ai_presets.json"
	if not FileAccess.file_exists(path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Array:
		for p: Variant in parsed:
			if p is Dictionary:
				_presets.append(p)
				var terms := PackedStringArray([p.name, p.category, p.strategy])
				var seen := {}
				for id: String in p.main + p.extra:
					if seen.has(id):
						continue
					seen[id] = true
					terms.append(id)
					var card := CardDatabaseRef.get_card(id)
					if card:
						var name_terms := Index.deck_names(card)
						terms.append(name_terms)
						_card_terms[id] = (id + " " + name_terms).to_lower()
				_search_terms[p.id] = " ".join(terms).to_lower()

func _label(parent: Control, caption: String, points: int, ink: Color) -> Label:
	var label := Label.new()
	label.text = caption
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", ink)
	label.add_theme_font_size_override("font_size", points)
	parent.add_child(label)
	return label

func _action(parent: Control, button: Button, caption: String, action: Callable, variant: String = "Ghost") -> void:
	button.text = caption
	button.theme_type_variation = variant
	button.pressed.connect(action)
	Workspace.button_style(button, 24)
	parent.add_child(button)

func _build_ui() -> void:
	var pal := UIThemeRef.get_palette()
	var base := ColorRect.new()
	base.color = pal.bg_deep
	add_child(base)
	base.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	Workspace.backdrop(self)
	var safe := SafeFrame.new()
	add_child(safe)
	var content := VBoxContainer.new()
	safe.add_child(content)
	content.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	content.anchor_left = 0.025
	content.anchor_right = 0.975
	content.anchor_top = 0.02
	content.anchor_bottom = 0.974
	content.add_theme_constant_override("separation", 18)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 18)
	content.add_child(top)
	_action(top, Button.new(), "返回大厅", func() -> void: get_tree().change_scene_to_file("res://scenes/Home.tscn"))
	Workspace.crest(top)
	_label(top, "AI 预组库", 34, pal.accent_bright)
	_count_label.add_theme_font_size_override("font_size", 23)
	_count_label.add_theme_color_override("font_color", pal.text)
	top.add_child(_count_label)
	_toast_label.size_flags_horizontal = SIZE_EXPAND_FILL
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_toast_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_toast_label.add_theme_font_size_override("font_size", 22)
	top.add_child(_toast_label)
	_action(top, Button.new(), "前往卡组构筑", func() -> void: get_tree().change_scene_to_file("res://scenes/DeckBuilder.tscn"))

	var filters := HBoxContainer.new()
	filters.add_theme_constant_override("separation", 14)
	content.add_child(filters)
	_search_edit.placeholder_text = "搜索预组、主题、卡名或卡号"
	_search_edit.clear_button_enabled = true
	_search_edit.custom_minimum_size.y = Workspace.row_height()
	_search_edit.size_flags_horizontal = SIZE_EXPAND_FILL
	_search_edit.text_changed.connect(func(txt: String) -> void:
		_search_query = txt.strip_edges()
		_apply_filter(_selected_elem)
	)
	Workspace.bind_web_search(_search_edit)
	filters.add_child(_search_edit)
	_label(filters, "主色", 23, pal.text)
	for el: String in ["全部", "火", "水", "风", "地", "光", "暗"]:
		var fb := Button.new()
		fb.custom_minimum_size.x = 114
		_action(filters, fb, el, _apply_filter.bind(el))
		_filter_buttons[el] = fb

	var body := HBoxContainer.new()
	body.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 24)
	content.add_child(body)
	_left_scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	_left_scroll.size_flags_stretch_ratio = 1.0
	_left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	Workspace.enable_touch_scroll(_left_scroll)
	body.add_child(_left_scroll)
	_grid.columns = 2
	_grid.size_flags_horizontal = SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 14)
	_left_scroll.add_child(_grid)
	_grid.sort_children.connect(_load_visible_covers, CONNECT_DEFERRED)
	_left_scroll.get_v_scroll_bar().value_changed.connect(_load_visible_covers)
	_build_details(body)

	body.add_child(_empty)
	_empty.size_flags_horizontal = SIZE_EXPAND_FILL
	_empty.alignment = BoxContainer.ALIGNMENT_CENTER
	_empty.add_theme_constant_override("separation", 24)
	_label(_empty, "没有匹配的预组", 34, pal.text).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var reset := Button.new()
	_action(_empty, reset, "清除搜索和筛选", func() -> void:
		_search_query = ""
		_search_edit.clear()
		_apply_filter("全部")
		_search_edit.grab_focus()
	)
	reset.size_flags_horizontal = SIZE_SHRINK_CENTER

func _build_details(body: HBoxContainer) -> void:
	var pal := UIThemeRef.get_palette()
	_details.size_flags_horizontal = SIZE_EXPAND_FILL
	_details.size_flags_stretch_ratio = 1.04
	_details.theme_type_variation = "CardPanel"
	_details.add_theme_stylebox_override("panel", UIThemeRef._box(pal.panel_bg, pal.border, 1, 8, Vector2(24, 20)))
	body.add_child(_details)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	_details.add_child(col)
	_detail_title.add_theme_font_size_override("font_size", 34)
	_detail_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_title.add_theme_color_override("font_color", pal.accent_bright)
	col.add_child(_detail_title)
	_detail_meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_meta.add_theme_color_override("font_color", pal.secondary)
	col.add_child(_detail_meta)
	_detail_strategy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_strategy.add_theme_constant_override("line_spacing", 4)
	col.add_child(_detail_strategy)
	col.add_child(HSeparator.new())

	var interior := HBoxContainer.new()
	interior.size_flags_vertical = SIZE_EXPAND_FILL
	interior.add_theme_constant_override("separation", 18)
	col.add_child(interior)
	_list_scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	_list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	Workspace.enable_touch_scroll(_list_scroll)
	interior.add_child(_list_scroll)
	_card_list_box.size_flags_horizontal = SIZE_EXPAND_FILL
	_card_list_box.add_theme_constant_override("separation", 6)
	_list_scroll.add_child(_card_list_box)

	var preview := VBoxContainer.new()
	preview.size_flags_horizontal = SIZE_EXPAND_FILL
	preview.size_flags_stretch_ratio = 0.85
	preview.add_theme_constant_override("separation", 12)
	interior.add_child(preview)
	_zoom.size_flags_vertical = SIZE_EXPAND_FILL
	_zoom.size_flags_stretch_ratio = 1.8
	_zoom.tooltip_text = "查看实卡与卡底小字"
	_zoom.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_zoom.flat = true
	_zoom.pressed.connect(func() -> void:
		var id := Index.deck_art_id(_current_id)
		if not id.is_empty() and not has_node("PrintShowcase"):
			Showcase.open(self, id, _reader_ids)
	)
	preview.add_child(_zoom)
	_cover_rect.material = Workspace.print_material()
	_cover_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cover_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_cover_rect.mouse_filter = MOUSE_FILTER_IGNORE
	_zoom.add_child(_cover_rect)
	_cover_rect.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_card_preview_label.size_flags_vertical = SIZE_EXPAND_FILL
	_card_preview_label.add_theme_constant_override("line_separation", 4)
	_card_preview_label.bbcode_enabled = false
	_card_preview_label.focus_mode = FOCUS_ALL
	preview.add_child(_card_preview_label)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 16)
	col.add_child(actions)
	_action(actions, _btn_add_deck, "加入我的卡组", _on_add_to_my_decks)
	_action(actions, _btn_play_now, "设为出战并开战", _on_play_now, "Primary")
	_btn_add_deck.size_flags_horizontal = SIZE_EXPAND_FILL
	_btn_play_now.size_flags_horizontal = SIZE_EXPAND_FILL

func _apply_filter(el: String) -> void:
	_selected_elem = el
	for key: String in _filter_buttons:
		Workspace.filter_style(_filter_buttons[key], key == el)
	_filtered.clear()
	var words := Index.words(_search_query)
	for p: Dictionary in _presets:
		var matched: bool = (el == "全部" or el in p.elements) and Index.matches(_search_terms[p.id], words)
		_card_panels[p.id].visible = matched
		if matched:
			_filtered.append(p)
	_count_label.text = "%d / %d 套" % [_filtered.size(), _presets.size()]
	_toast_label.text = ""
	_left_scroll.scroll_vertical = 0
	_empty.visible = _filtered.is_empty()
	_left_scroll.visible = not _empty.visible
	_details.visible = not _empty.visible
	if _filtered.is_empty():
		if not _selected_preset.is_empty():
			_set_tile_selected(_selected_preset.id, false)
		_selected_preset = {}
		_current_id = ""
		Showcase.render_card(_cover_rect, "")
		_card_preview_label.text = ""
	elif _selected_preset not in _filtered:
		_select_preset(_filtered[0])
	else:
		_preview_match()
	_load_visible_covers.call_deferred()

func _build_tiles() -> void:
	var pal := UIThemeRef.get_palette()
	for p: Dictionary in _presets:
		var button := Button.new()
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.custom_minimum_size = Vector2(0, 184)
		button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		button.accessibility_name = p.name
		Workspace.on_list_tap(button, _select_preset.bind(p))
		_grid.add_child(button)
		var row := HBoxContainer.new()
		row.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 16)
		button.add_child(row)
		row.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		row.offset_left = 16
		row.offset_right = -12
		var thumb := TextureRect.new()
		thumb.custom_minimum_size = Vector2(110, 152)
		thumb.material = Workspace.print_material()
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		thumb.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_child(thumb)
		var details := VBoxContainer.new()
		details.size_flags_horizontal = SIZE_EXPAND_FILL
		details.alignment = BoxContainer.ALIGNMENT_CENTER
		details.add_theme_constant_override("separation", 9)
		details.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_child(details)
		var title := _label(details, p.name, 25, pal.text)
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var colors := " / ".join(p.elements)
		_label(details, "%s    ·    %s" % [colors, p.difficulty], 21, pal.text_muted)
		_label(details, "主卡 %d    额外 %d" % [p.main.size(), p.extra.size()], 20, pal.secondary)
		_card_panels[p.id] = button
		_card_titles[p.id] = title
		_pending_covers[p.id] = thumb
		_set_tile_selected(p.id, false)

func _load_visible_covers(_value: float = 0.0) -> void:
	if _pending_covers.is_empty() or not _left_scroll.is_visible_in_tree():
		return
	var bounds := _left_scroll.get_global_rect().grow(190)
	for p: Dictionary in _filtered:
		if not _pending_covers.has(p.id):
			continue
		var panel: Button = _card_panels[p.id]
		if panel.size.x <= 0 or not bounds.intersects(panel.get_global_rect()):
			continue
		Showcase.render_card(_pending_covers[p.id], Index.deck_art_id(p.cover_id), true)
		_pending_covers.erase(p.id)

func _set_tile_selected(id: String, selected: bool) -> void:
	var pal := UIThemeRef.get_palette()
	var button: Button = _card_panels[id]
	var title: Label = _card_titles[id]
	var fill: Color = pal.panel_elevated if selected else pal.panel_bg
	var ink: Color = pal.accent if selected else Color(pal.border, 0.45)
	var flat := UIThemeRef._box(fill, ink, 1, 6)
	flat.border_width_left = 5 if selected else 1
	button.add_theme_stylebox_override("normal", flat)
	button.add_theme_stylebox_override("hover", UIThemeRef._box(pal.btn_hover, pal.accent, 1, 6))
	button.add_theme_stylebox_override("pressed", UIThemeRef._box(pal.btn_pressed, pal.accent, 2, 6))
	title.add_theme_color_override("font_color", pal.accent_bright if selected else pal.text)
	button.accessibility_description = "已选中" if selected else ""

func _select_preset(p: Dictionary) -> void:
	if not _selected_preset.is_empty():
		_set_tile_selected(_selected_preset.id, false)
	_selected_preset = p
	_set_tile_selected(p.id, true)
	_toast_label.text = ""
	_detail_title.text = p.name
	_detail_meta.text = "%s     /     %s     /     %s     ·     主卡 %d     额外 %d" % [
		p.category, " / ".join(p.elements), p.difficulty, p.main.size(), p.extra.size()
	]
	_detail_strategy.text = p.strategy
	_rebuild_card_list(p.main, p.extra)
	_preview_match()
	Workspace.reveal(_details, 0.78)

func _preview_match() -> void:
	# 套牌名、卡号可混搜。命中单张牌时直接定位至该行，精确卡号优先。
	var words := Index.words(_search_query)
	var selected: String = _selected_preset.cover_id
	var score := 0
	if not words.is_empty():
		for id: String in _card_ids:
			var hits := 0
			var terms: String = _card_terms[id]
			for word: String in words:
				if terms.contains(word):
					hits += 1
			if id.to_lower() in words:
				hits += words.size()
			if hits > score:
				selected = id
				score = hits
	_show_card_preview(CardDatabaseRef.get_card(selected))
	if score > 0:
		_scroll_to_card.call_deferred(selected)
	else:
		_list_scroll.scroll_vertical = 0

func _scroll_to_card(id: String) -> void:
	if id == _current_id and _rows.has(id) and _list_scroll.is_visible_in_tree():
		_list_scroll.ensure_control_visible(_rows[id])

func _rebuild_card_list(main: Array, extra: Array) -> void:
	_list_scroll.scroll_vertical = 0
	for child: Node in _card_list_box.get_children():
		_card_list_box.remove_child(child)
		child.queue_free()
	_card_ids.clear()
	_reader_ids.clear()
	_rows.clear()
	_append_section("主卡组", main)
	if not extra.is_empty():
		_append_section("额外卡组", extra)

func _append_section(title: String, ids: Array) -> void:
	var pal := UIThemeRef.get_palette()
	_label(_card_list_box, "%s    /    %d 张" % [title, ids.size()], 22, pal.accent_bright)
	var counts := {}
	for id: String in ids:
		counts[id] = int(counts.get(id, 0)) + 1
	for id: String in counts:
		var card := CardDatabaseRef.get_card(id)
		if not card:
			continue
		var button := Button.new()
		button.tooltip_text = id + "  " + card.card_name
		button.accessibility_name = "%s，%d 张" % [card.card_name, counts[id]]
		button.theme_type_variation = "Ghost"
		Workspace.on_list_tap(button, _show_card_preview.bind(card))
		Workspace.button_style(button)
		_card_list_box.add_child(button)
		var row := HBoxContainer.new()
		row.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 12)
		button.add_child(row)
		row.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		row.offset_left = 15
		row.offset_right = -16
		var threshold := _label(row, "X" if card.variable_cost else str(card.total_cost), 23, pal.accent_bright)
		threshold.custom_minimum_size.x = 30
		threshold.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var name_label := _label(row, card.card_name, 23, pal.text)
		name_label.size_flags_horizontal = SIZE_EXPAND_FILL
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_label.max_lines_visible = 2
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_label(row, "×%d" % counts[id], 23, pal.secondary)
		_card_ids.append(id)
		_rows[id] = button
		var art_id := Index.deck_art_id(id)
		if not art_id.is_empty() and art_id not in _reader_ids:
			_reader_ids.append(art_id)

func _show_card_preview(card: CardData) -> void:
	if not card:
		return
	if _rows.has(_current_id):
		_rows[_current_id].remove_theme_stylebox_override("normal")
	_current_id = card.id
	if _rows.has(card.id):
		var pal := UIThemeRef.get_palette()
		_rows[card.id].add_theme_stylebox_override("normal", UIThemeRef._box(pal.btn_bg, pal.accent, 1, 6))
	var art_id := Index.deck_art_id(card.id)
	Showcase.render_card(_cover_rect, art_id)
	_zoom.disabled = art_id.is_empty()
	_zoom.text = "同号异卡 · 构筑图待补" if _zoom.disabled else ""
	_zoom.tooltip_text = "同号图档与构筑卡不符" if _zoom.disabled else "查看实卡与卡底小字"
	_zoom.accessibility_name = _zoom.text if _zoom.disabled else "查看实卡 " + card.card_name
	var art_hint := "   ·   图档 " + art_id if art_id != card.id and not art_id.is_empty() else ""
	if card.data_status in ["ocr", "missing"]:
		art_hint += "   ·   文字待核"
	if not art_id.is_empty():
		var printed := Showcase.printed_title(art_id)
		if printed != card.card_name:
			art_hint += "\n实印名    " + printed
	var stats := "    攻 %d    防 %d" % [card.attack_power, card.defense_power] if card.card_type in [Enums.CardType.BATTLE_SPIRIT, Enums.CardType.VEHICLE] else ""
	var cost := "X" if card.variable_cost else str(card.total_cost)
	_card_preview_label.text = "%s  %s%s\n门槛 %s%s    %s\n%s" % [card.id, card.card_name, art_hint, cost, stats, " / ".join(card.subtypes), card.effect_text]
	_card_preview_label.scroll_to_line(0)
	Workspace.reveal(_cover_rect)

func _save_preset() -> bool:
	if _selected_preset.is_empty():
		return false
	var p := _selected_preset
	var saved := DeckManagerRef.save_deck_to_file("AI · " + str(p.name), p.main, p.extra)
	var pal := UIThemeRef.get_palette()
	_toast_label.text = "已加入我的卡组    " + str(p.name) if saved else "保存失败，请重试"
	_toast_label.add_theme_color_override("font_color", pal.success if saved else pal.danger)
	Workspace.reveal(_toast_label)
	return saved

func _on_add_to_my_decks() -> void:
	_save_preset()

func _on_play_now() -> void:
	if not _save_preset():
		return
	var p := _selected_preset
	if not DeckManagerRef.save_deck_to_file("__active_duel_deck__", p.main, p.extra):
		_toast_label.text = "卡组已保存，设为出战失败"
		_toast_label.add_theme_color_override("font_color", UIThemeRef.get_palette().danger)
		return
	GameSettings.set_val("active_deck_name", "AI · " + str(p.name))
	get_tree().set_meta("auto_rival", true)
	get_tree().change_scene_to_file("res://scenes/DuelArena.tscn")
