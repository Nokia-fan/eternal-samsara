extends RefCounted
## 剧情选关、援助和战斗结算共用的控件。卡面只读，取景不改实卡。
const Palette := preload("res://core/UITheme.gd")
const Settings := preload("res://core/GameSettings.gd")
const SafeFrame := preload("res://scenes/SafeFrame.gd")
const Prints := preload("res://scenes/PrintShowcase.gd")
const INK := Color("071522")
const ICE := Color("8cecff")
const GOLD := Color("ffd791")
const WHITE := Color("f4f8ff")
const SOFT := Color("bfdbeb")

class AppPause extends Node:
	var prior_rate := -1
	var prior_pause := false

	func _notification(what: int) -> void:
		if what == NOTIFICATION_APPLICATION_PAUSED and is_inside_tree() and prior_rate < 0:
			prior_rate = Engine.max_fps
			prior_pause = get_tree().paused
			Engine.max_fps = 1
			get_tree().paused = true
		elif what in [NOTIFICATION_APPLICATION_RESUMED,NOTIFICATION_EXIT_TREE] and prior_rate >= 0:
			Engine.max_fps = prior_rate
			prior_rate = -1
			if is_inside_tree(): get_tree().paused = prior_pause

static func handle_pause(host: Control) -> void:
	if OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios"):
		var listener := AppPause.new()
		listener.process_mode = Node.PROCESS_MODE_ALWAYS
		host.add_child(listener)

static func fill(parent: Control, node: Control) -> void:
	parent.add_child(node)
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

static func row(parent: Control, gap := 16) -> HBoxContainer:
	var result := HBoxContainer.new()
	parent.add_child(result)
	result.add_theme_constant_override("separation", gap)
	return result

static func column(parent: Control, gap := 12) -> VBoxContainer:
	var result := VBoxContainer.new()
	parent.add_child(result)
	result.add_theme_constant_override("separation", gap)
	return result

static func label(parent: Control, value: String, points: int, color := WHITE, wrap := false) -> Label:
	var result := Label.new()
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.text = value
	result.add_theme_font_size_override("font_size", points)
	result.add_theme_color_override("font_color", color)
	result.add_theme_color_override("font_shadow_color", Color("020914aa"))
	result.add_theme_constant_override("shadow_offset_y", 2)
	result.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if wrap: result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(result)
	return result

static func button(parent: Control, id: String, caption: String, action: Callable, target: float, primary := false) -> Button:
	var b := Button.new()
	b.name = id
	b.text = caption
	b.custom_minimum_size = Vector2(target, target)
	b.add_theme_font_size_override("font_size", 29 if target > 94 else 25)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	decorate(b,primary)
	b.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			b.set_meta("cancelled", event.canceled)
		elif event is InputEventMouseButton and event.pressed:
			b.set_meta("cancelled", false)
	)
	b.pressed.connect(func() -> void:
		if not b.is_queued_for_deletion() and not b.get_meta("cancelled",false): action.call()
		if b.has_meta("cancelled"): b.remove_meta("cancelled")
	)
	parent.add_child(b)
	return b

static func decorate(b: Button, primary: bool) -> void:
	var fg := INK if primary else WHITE
	var bg := Color("91eaf6") if primary else Color("0a1d30df")
	var line := ICE if primary else Color("6594ad9e")
	b.add_theme_color_override("font_color",fg)
	b.add_theme_color_override("font_hover_color",fg)
	b.add_theme_color_override("font_pressed_color",fg)
	b.add_theme_color_override("font_focus_color",fg)
	b.add_theme_stylebox_override("normal",Palette._box(bg,line,2 if primary else 1,7))
	b.add_theme_stylebox_override("hover",Palette._box(bg.lightened(0.13),ICE,2,7))
	b.add_theme_stylebox_override("pressed",Palette._box(bg.darkened(0.13),ICE,2,7))
	b.add_theme_stylebox_override("focus",Palette._box(Color.TRANSPARENT,GOLD,2,7))

static func reveal(control: Control) -> void:
	if Settings.get_val("reduce_motion",false): return
	var fade := control.create_tween()
	fade.tween_property(control,"modulate:a",1.0,0.24 * Settings.get_anim_scale()).from(0.12)

static func scan(parent: Control, id: String, width: float, thumb := false) -> TextureRect:
	var picture := TextureRect.new()
	picture.custom_minimum_size.x = width
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(picture)
	Prints.render_card(picture,id,thumb)
	return picture

## 实际覆盖节点是独立的 Control，底层战场不再接收点击或键盘焦点。
static func modal(parent: Control, id: String, title: String, image_id := "") -> VBoxContainer:
	var shade := ColorRect.new()
	shade.name = id
	shade.color = Color("010917db")
	shade.z_index = 120
	shade.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	fill(parent,shade)
	var old_focus := parent.focus_behavior_recursive
	parent.get_viewport().gui_release_focus()
	parent.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	shade.tree_exiting.connect(func() -> void:
		if is_instance_valid(parent): parent.focus_behavior_recursive = old_focus
	,CONNECT_ONE_SHOT)
	var safe := SafeFrame.new()
	shade.add_child(safe)
	var panel := PanelContainer.new()
	panel.name = "Card"
	panel.add_theme_stylebox_override("panel",Palette._box(Color("091c2dfd"),Color("589aae"),2,12,Vector2(44,35)))
	safe.add_child(panel)
	panel.set_anchor_and_offset(SIDE_RIGHT,0.875,0)
	panel.set_anchor_and_offset(SIDE_BOTTOM,0.888,0)
	panel.set_anchor_and_offset(SIDE_LEFT,0.125,0)
	panel.set_anchor_and_offset(SIDE_TOP,0.112,0)
	var split := row(panel,48)
	if not image_id.is_empty(): scan(split,image_id,408)
	var body := column(split,20)
	body.name = "Text"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	if not title.is_empty(): label(body,title,46)
	Palette.apply_to(shade,"mecha")
	reveal(shade)
	return body

static func dismiss(parent: Control, id: String) -> void:
	var layer := parent.get_node_or_null(id)
	if layer:
		parent.remove_child(layer)
		layer.queue_free()
