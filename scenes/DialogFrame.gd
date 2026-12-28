extends "res://scenes/SafeFrame.gd"
## 系统设置与规则速查共用安全区、标签样式、翻页和焦点管理。

signal close_requested

const Palette := preload("res://core/UITheme.gd")
const Illustration := preload("res://scenes/Illustration.gd")
const Settings := preload("res://core/GameSettings.gd")
const STACK := &"wheel_dialog_frames"

var panel := PanelContainer.new()
var row_height := 72.0
var _tabs: TabContainer
var _close: Button
var _previous_focus: WeakRef
var _crest := TextureRect.new()
var _pulse: Tween


func _ready() -> void:
	super()
	var target := touch_target(get_viewport())
	if target > 0.0:
		row_height = maxf(112.0, target)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group(STACK)
	var focus := get_viewport().gui_get_focus_owner()
	if focus:
		_previous_focus = weakref(focus)
	panel.theme_type_variation = "CardPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(panel)
	panel.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	panel.anchor_left = 0.045
	panel.anchor_top = 0.01 if row_height >= 112 else 0.035
	panel.anchor_right = 0.955
	panel.anchor_bottom = 1.0 - panel.anchor_top


func install(tabs: TabContainer, close: Button, header: HBoxContainer) -> void:
	_tabs = tabs
	_close = close
	_close.name = "Dismiss"
	_close.custom_minimum_size = Vector2(192, row_height)
	_close.add_theme_font_size_override("font_size", 26)
	_close.pressed.connect(dismiss)
	_crest.name = "ThemeCrest"
	_crest.custom_minimum_size = Vector2(92, 92)
	_crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	header.add_child(_crest)
	header.move_child(_crest, 0)
	tabs.get_tab_bar().focus_mode = FOCUS_ALL
	refresh_theme()
	get_viewport().gui_focus_changed.connect(_keep_focus)
	_close.grab_focus()
	if not Settings.get_val("reduce_motion", false):
		panel.pivot_offset_ratio = Vector2(0.5, 0.5)
		var appear := create_tween().set_parallel()
		appear.tween_property(self, "modulate:a", 1.0, 0.16).from(0.0)
		appear.tween_property(panel, "scale", Vector2.ONE, 0.2).from(Vector2(0.97, 0.97)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func refresh_theme() -> void:
	var p := Palette.get_palette()
	var previous := str(_crest.get_meta(&"illustration_key", ""))
	var key := "crests/" + str(p.id)
	Illustration.show_on(_crest, key)
	if not previous.is_empty() and previous != key:
		if _pulse and _pulse.is_valid():
			_pulse.kill()
		_crest.scale = Vector2.ONE
		if not Settings.get_val("reduce_motion", false):
			_crest.pivot_offset_ratio = Vector2(0.5, 0.5)
			_pulse = _crest.create_tween()
			_pulse.tween_property(_crest, "scale", Vector2.ONE, 0.18).from(Vector2(0.8, 0.8)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_close.add_theme_color_override("font_focus_color", p.primary_text)
	var bar := _tabs
	var padding := Vector2(30, (row_height - 36) * 0.5)
	bar.add_theme_font_size_override("font_size", 25)
	bar.add_theme_color_override("font_selected_color", p.accent_bright)
	bar.add_theme_color_override("font_unselected_color", p.text_muted)
	bar.add_theme_stylebox_override("tab_selected", Palette._box(p.panel_elevated, p.accent, 2, 8, padding))
	bar.add_theme_stylebox_override("tab_unselected", Palette._box(p.btn_bg, p.border, 1, 8, padding))
	bar.add_theme_stylebox_override("tab_hovered", Palette._box(p.btn_hover, p.accent, 1, 8, padding))


func dismiss() -> void:
	if not is_visible_in_tree():
		return
	hide()
	if _previous_focus:
		var focus := _previous_focus.get_ref() as Control
		if focus and focus.is_visible_in_tree():
			focus.grab_focus()
	close_requested.emit()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouse and panel.get_rect().has_point(event.position):
		return
	if event is InputEventScreenTouch and panel.get_rect().has_point(event.position):
		return
	if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or (event is InputEventScreenTouch and event.pressed):
		accept_event()
		dismiss()


func _keep_focus(control: Control) -> void:
	if not is_ancestor_of(control) and _is_frontmost():
		_restore_focus.call_deferred()


func _is_frontmost() -> bool:
	if not is_visible_in_tree() or is_queued_for_deletion():
		return false
	var frames := get_tree().get_nodes_in_group(STACK)
	frames.reverse()
	for frame: Control in frames:
		if frame.get_viewport() == get_viewport() and frame.is_visible_in_tree() and not frame.is_queued_for_deletion():
			return frame == self
	return false


func _restore_focus() -> void:
	if _is_frontmost():
		var current := get_viewport().gui_get_focus_owner()
		if not current or not is_ancestor_of(current):
			_close.grab_focus()


func _input(event: InputEvent) -> void:
	if has_node("TouchChoices") or not event.is_pressed() or not _is_frontmost():
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		dismiss()
	elif event.is_action_pressed(&"ui_page_up", true) or event.is_action_pressed(&"ui_page_down", true):
		var page := _tabs.get_current_tab_control()
		var view := page as ScrollContainer
		if not view:
			view = page.find_child("Sections", true, false) as ScrollContainer
		if view:
			var dir := -1 if event.is_action_pressed(&"ui_page_up", true) else 1
			view.scroll_vertical += roundi(view.size.y * 0.8) * dir
			get_viewport().set_input_as_handled()
