extends ColorRect
## 触摸 OptionButton 时改用可滚动的选择面板。键鼠沿用原生菜单。
## host 为上层全屏 Control。若它自行处理 _input，弹层存在期间需略过该处理。

const UI := preload("res://core/UITheme.gd")
const Frame := preload("res://scenes/SafeFrame.gd")
const Motion := preload("res://scenes/ScreenMotion.gd")
const DRAG_THRESHOLD := 12
const MOUSE_POINTER := -2
const BOUND := &"_touch_choices_bound"

var _option: OptionButton
var _frame := Frame.new()
var _panel := PanelContainer.new()
var _close_button := Button.new()
var _scroll := ScrollContainer.new()
var _grid := GridContainer.new()
var _selection: Button
var _choices: Array[Button] = []

static func bind(host: Control, option: OptionButton, title: String, columns: int = 2) -> void:
	if option.has_meta(BOUND):
		return
	option.set_meta(BOUND, true)
	var touch := {"finger": -1, "origin": Vector2.ZERO, "moved": false}
	option.gui_input.connect(func(event: InputEvent) -> void:
		if option.disabled or not is_instance_valid(host) or not host.is_inside_tree():
			return
		if event is InputEventMouseButton and event.device == InputEvent.DEVICE_ID_EMULATION:
			# 浏览器的模拟鼠标先到，避免原生 PopupMenu 抢到手势。
			option.accept_event()
		elif event is InputEventScreenTouch:
			option.accept_event()
			if event.pressed and touch.finger < 0:
				touch.finger = event.index
				touch.origin = event.position
				touch.moved = false
			elif not event.pressed and touch.finger == event.index:
				touch.finger = -1
				if not touch.moved and not event.canceled and Rect2(Vector2.ZERO, option.size).has_point(event.position):
					_open.call_deferred(host, option, title, columns)
		elif event is InputEventScreenDrag and event.index == touch.finger:
			if event.position.distance_to(touch.origin) >= 12.0:
				touch.moved = true
	)

static func _open(host: Control, option: OptionButton, title: String, columns: int) -> void:
	if not is_instance_valid(host) or not is_instance_valid(option) or not option.is_visible_in_tree():
		return
	if host.has_node("TouchChoices") or option.disabled or option.item_count == 0:
		return
	var layer := new()
	layer.name = "TouchChoices"
	layer.color = Color(0.02, 0.04, 0.08, 0.77)
	layer.z_index = 220
	layer._option = option
	host.add_child(layer)
	layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	layer._build(title, columns)
	Motion.reveal(layer._panel, 0.74)

func _build(title: String, columns: int) -> void:
	var pal := UI.get_palette()
	add_child(_frame)
	var center := CenterContainer.new()
	center.mouse_filter = MOUSE_FILTER_IGNORE
	_frame.add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_panel.add_theme_stylebox_override("panel", UI._box(pal.panel_bg, pal.border, 2, 12, Vector2(22, 18)))
	_panel.mouse_filter = MOUSE_FILTER_STOP
	center.add_child(_panel)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	_panel.add_child(body)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	body.add_child(row)
	var heading := Label.new()
	heading.text = title
	heading.add_theme_font_size_override("font_size", 36)
	heading.add_theme_color_override("font_color", pal.accent_bright)
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(heading)
	_close_button.name = "CloseChoices"
	_close_button.text = "取消"
	_close_button.theme_type_variation = "Ghost"
	_close_button.add_theme_font_size_override("font_size", 30)
	_close_button.pressed.connect(_close)
	row.add_child(_close_button)
	_scroll.name = "ChoicesScroll"
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	enable_touch_scroll(_scroll)
	body.add_child(_scroll)
	_grid.name = "ChoicesGrid"
	_grid.columns = clampi(columns, 1, mini(4, _option.item_count))
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 10)
	_grid.size_flags_horizontal = SIZE_EXPAND_FILL
	_scroll.add_child(_grid)
	for index in _option.item_count:
		var choice := Button.new()
		choice.name = "Choice%d" % index
		choice.text = _option.get_item_text(index)
		choice.tooltip_text = _option.get_item_tooltip(index)
		choice.icon = _option.get_item_icon(index)
		choice.disabled = _option.is_item_disabled(index) or _option.is_item_separator(index)
		choice.size_flags_horizontal = SIZE_EXPAND_FILL
		choice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		choice.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		choice.clip_text = true
		choice.add_theme_font_size_override("font_size", 28)
		if index == _option.selected and not choice.disabled:
			choice.theme_type_variation = "Primary"
			choice.add_theme_color_override("font_focus_color", pal.primary_text)
			choice.accessibility_description = "已选中"
			_selection = choice
		on_list_tap(choice, _select.bind(index))
		_grid.add_child(choice)
		_choices.append(choice)
	_frame.item_rect_changed.connect(_fit)
	get_viewport().size_changed.connect(_fit)
	get_viewport().gui_focus_changed.connect(_focus_changed)
	_fit()
	_focus_selected.call_deferred()

func _fit() -> void:
	var height := maxf(96.0, Frame.touch_target(get_viewport()))
	var area := _frame.size
	var rows := ceili(float(_choices.size()) / _grid.columns)
	var width := maxf(870.0, 490.0 * _grid.columns)
	_panel.custom_minimum_size = Vector2(minf(area.x * 0.92, width), minf(area.y * 0.92, 54.0 + height + rows * (height + 10.0)))
	_close_button.custom_minimum_size = Vector2(maxf(174, height), height)
	for button: Button in _choices:
		button.custom_minimum_size = Vector2(height, height)

func _focus_selected() -> void:
	if not is_visible_in_tree():
		return
	if is_instance_valid(_selection):
		_selection.grab_focus()
		_scroll.ensure_control_visible(_selection)
	else:
		_close_button.grab_focus()

func _focus_changed(control: Control) -> void:
	if is_visible_in_tree() and not is_ancestor_of(control):
		_close_button.grab_focus.call_deferred()

func _select(index: int) -> void:
	_close()
	if not is_instance_valid(_option) or index >= _option.item_count or _option.disabled:
		return
	if _option.is_item_disabled(index) or _option.get_item_text(index) != _choices[index].text:
		return
	if index != _option.selected or _option.allow_reselect:
		_option.select(index)
		_option.item_selected.emit(index)

func _close() -> void:
	hide()
	if is_instance_valid(_option) and _option.is_visible_in_tree():
		_option.grab_focus()
	queue_free()

func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and not event.canceled:
		accept_event()
		_close()

## 按下处可以是选项或间隙。按起点计算位移，避免触屏与模拟鼠标重复滚动。
static func enable_touch_scroll(scroller: ScrollContainer) -> void:
	scroller.follow_focus = true
	scroller.scroll_deadzone = DRAG_THRESHOLD
	var horizontal := scroller.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED
	var axis := Vector2.AXIS_X if horizontal else Vector2.AXIS_Y
	var drag := {"pointer": -1, "origin": Vector2.ZERO, "offset": 0, "active": false}
	scroller.gui_input.connect(func(event: InputEvent) -> void:
		if event.device == InputEvent.DEVICE_ID_EMULATION: return
		var mouse := event is InputEventMouseButton or event is InputEventMouseMotion
		if not mouse and not (event is InputEventScreenTouch or event is InputEventScreenDrag): return
		if event is InputEventMouseButton and event.button_index != MOUSE_BUTTON_LEFT: return
		var pointer: int = MOUSE_POINTER if mouse else event.index
		if event is InputEventScreenTouch or event is InputEventMouseButton:
			if event.pressed and (drag.pointer == -1 or drag.pointer == pointer):
				drag.pointer = pointer
				drag.origin = event.position
				drag.offset = scroller.scroll_horizontal if horizontal else scroller.scroll_vertical
				drag.active = false
			elif not event.pressed and drag.pointer == pointer:
				drag.pointer = -1
			return
		if drag.pointer != pointer: return
		if event is InputEventMouseMotion and not (event.button_mask & MOUSE_BUTTON_MASK_LEFT): return
		var motion: Vector2 = drag.origin - event.position
		if not drag.active and absf(motion[axis]) < maxf(DRAG_THRESHOLD, absf(motion[1 - axis])): return
		drag.active = true
		var offset := int(drag.offset) + roundi(motion[axis])
		if horizontal: scroller.scroll_horizontal = offset
		else: scroller.scroll_vertical = offset
		scroller.accept_event()
	)

## 拖动后即使回到原按钮，也不能把松手解释为选择。下一次点击和键盘操作独立。
static func on_list_tap(button: Button, action: Callable) -> void:
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	var tap := {"start": Vector2.ZERO, "skip": false, "previous": null}
	button.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventKey or event is InputEventJoypadButton:
			tap.skip = false
			return
		if event.device == InputEvent.DEVICE_ID_EMULATION: return
		if event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
			var pos: Vector2 = button.get_global_transform_with_canvas() * event.position
			if event.pressed:
				tap.start = pos
				tap.skip = false
				if button.button_group:
					tap.previous = button.button_group.get_pressed_button()
			elif event.canceled or pos.distance_to(tap.start) >= DRAG_THRESHOLD:
				tap.skip = true
		elif event is InputEventScreenDrag or (event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT):
			var pos: Vector2 = button.get_global_transform_with_canvas() * event.position
			if pos.distance_to(tap.start) >= DRAG_THRESHOLD: tap.skip = true
	)
	button.pressed.connect(func() -> void:
		if not tap.skip:
			action.call()
		elif is_instance_valid(tap.previous):
			# 牌堆按钮会先切换选中态，再发出 pressed。拖动时恢复原卡的高亮。
			tap.previous.button_pressed = true
	)
