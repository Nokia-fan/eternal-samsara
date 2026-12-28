extends ColorRect
## Independent of the settings tabs. Choosing an illustration commits once and returns to Home.

signal picked(id: String)
signal dismissed(hide_focus: bool)

const UI := preload("res://core/UITheme.gd")
const Settings := preload("res://core/GameSettings.gd")
const Art := preload("res://scenes/Illustration.gd")
const Frame := preload("res://scenes/SafeFrame.gd")
const Emblem := preload("res://scenes/EmblemButton.gd")
const GOLD := Color("f0cea0")
var _grid := GridContainer.new()
var _panel := PanelContainer.new()
var _current: Button
var _closing := false


class Tile extends Button:
	var painting: Texture2D
	var badge: Texture2D
	var title := ""
	var active := false
	var ink := Color.WHITE
	var accent := Color.WHITE
	var _light := 0.0:
		set(value):
			_light = value
			queue_redraw()
	var _glow: Tween

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		flat = true
		mouse_default_cursor_shape = CURSOR_POINTING_HAND
		for state: String in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		for event: Signal in [focus_entered, focus_exited, mouse_entered, mouse_exited]:
			event.connect(_focus_changed)

	func _focus_changed() -> void:
		var end := 1.0 if is_hovered() or has_focus(true) else 0.0
		if _glow:
			_glow.kill()
		if Settings.get_val("reduce_motion", false):
			_light = end
		else:
			_glow = create_tween()
			_glow.tween_property(self, "_light", end, 0.14 * Settings.get_anim_scale())

	func _draw() -> void:
		var width := size.x
		var height := size.y
		var band := minf(87, height * 0.27)
		var edge := accent.lerp(Color.WHITE, _light * 0.58)
		draw_rect(Rect2(Vector2.ZERO, size), ink)
		if painting:
			var area := Vector2(width, height - band)
			var sampled := painting.get_size()
			var visible_part := area / maxf(area.x / sampled.x, area.y / sampled.y)
			var source := Rect2((sampled - visible_part) * Vector2(0.79, 0.27), visible_part)
			var brightness := 0.94 + _light * 0.12
			draw_texture_rect_region(painting, Rect2(Vector2.ZERO, area), source, Color(brightness, brightness, brightness))
		var base := height - band
		draw_line(Vector2(0, base), Vector2(width, base), Color(edge, 0.65), 2)
		draw_rect(Rect2(0, base, width, band), Color(edge, _light * 0.075 + (0.075 if active else 0.02)))
		if badge:
			var side := band * 0.86
			draw_texture_rect(badge, Rect2(Vector2(21, base + (band - side) * 0.5), Vector2.ONE * side), false)
		var font := get_theme_font("font")
		var pts := 34
		var y := base + (band + font.get_ascent(pts) - font.get_descent(pts)) * 0.5
		draw_string(font, Vector2(band + 28, y), title, HORIZONTAL_ALIGNMENT_LEFT, width - band - 55, pts, edge if active else Color("fcf6ec"))
		draw_rect(Rect2(Vector2.ONE * 2, size - Vector2.ONE * 4), edge if active or has_focus(true) else Color(edge, 0.45 + _light * 0.5), false, 4 if active else 2)
		if active:
			var pennant := PackedVector2Array([Vector2(14,0), Vector2(72,0), Vector2(72,73), Vector2(43,61), Vector2(14,73)])
			draw_colored_polygon(pennant, accent)
			draw_polyline(PackedVector2Array([Vector2(27,31), Vector2(40,44), Vector2(61,20)]), ink, 6, true)
		if has_focus(true):
			draw_rect(Rect2(Vector2.ONE * 8, size - Vector2.ONE * 16), Color("fff8ec"), false, 2)


func _ready() -> void:
	name = "ThemePicker"
	z_index = 45
	color = Color("030817cd")
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var safe := Frame.new()
	add_child(safe)
	safe.add_child(_panel)
	_panel.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_panel.anchor_left = 0.067
	_panel.anchor_right = 0.933
	_panel.anchor_top = 0.063
	_panel.anchor_bottom = 0.937
	_panel.mouse_filter = MOUSE_FILTER_STOP
	_panel.add_theme_stylebox_override("panel", UI._box(Color("0a1424fb"), Color("c6ac7baf"), 2, 10, Vector2(38, 26)))
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 22)
	_panel.add_child(body)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 28)
	body.add_child(header)
	var title := Label.new()
	title.text = "大厅主题"
	title.add_theme_font_size_override("font_size", 47)
	title.add_theme_color_override("font_color", GOLD)
	header.add_child(title)
	var rule := HSeparator.new()
	rule.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(rule)
	var back := Emblem.make(header, "Dismiss", "返回", "return", Emblem.Kind.TOOL, _close, Vector2(189, maxf(84, Frame.touch_target(get_viewport()))))
	_grid.name = "Choices"
	_grid.columns = 4
	_grid.size_flags_vertical = SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 21)
	_grid.add_theme_constant_override("v_separation", 22)
	body.add_child(_grid)
	var current_id := str(UI.get_palette().id)
	for id: String in UI.THEME_ORDER:
		var tile := Tile.new()
		var pal: Dictionary = UI.THEMES[id]
		tile.name = "Theme_" + id
		tile.active = id == current_id
		tile.title = pal.name
		tile.accessibility_name = tile.title + ("，当前使用" if tile.active else "")
		tile.ink = pal.bg_deep
		tile.accent = pal.accent_bright
		tile.painting = load("res://assets/ui/hall/" + id + "-preview.webp") as Texture2D
		tile.size_flags_horizontal = SIZE_EXPAND_FILL
		tile.size_flags_vertical = SIZE_EXPAND_FILL
		tile.pressed.connect(_close.bind(id))
		_grid.add_child(tile)
		Art.bind_art(tile, "crests/" + id, func(tex: Texture2D) -> void:
			tile.badge = tex
			tile.queue_redraw()
		)
		if tile.active:
			_current = tile
	back.focus_next = back.get_path_to(_grid.get_child(0))
	_grid.get_child(0).focus_previous = _grid.get_child(0).get_path_to(back)
	back.focus_previous = back.get_path_to(_grid.get_child(-1))
	_grid.get_child(-1).focus_next = _grid.get_child(-1).get_path_to(back)
	_current.grab_focus(true)
	if not Settings.get_val("reduce_motion", false):
		create_tween().tween_property(self, "modulate:a", 1.0, 0.17 * Settings.get_anim_scale()).from(0.0)


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _gui_input(event: InputEvent) -> void:
	var touch: bool = event is InputEventScreenTouch and event.pressed
	var mouse: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if (touch or mouse) and not _panel.get_global_rect().has_point(get_global_transform() * event.position):
		accept_event()
		_close()


func _close(id: String = "") -> void:
	if _closing:
		return
	_closing = true
	var focused := get_viewport().gui_get_focus_owner()
	var hide_focus := not focused or not focused.has_focus(true)
	hide()
	if not id.is_empty():
		picked.emit(id)
	dismissed.emit(hide_focus)
	queue_free()
