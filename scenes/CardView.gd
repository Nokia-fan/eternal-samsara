class_name CardView
extends Control

signal card_pressed(card_view)
signal card_dragged(card_view, global_pos: Vector2)
signal card_dropped(card_view, global_pos: Vector2)

const Enums = preload("res://core/Enums.gd")
const CardData = preload("res://core/CardData.gd")
const CardDatabase = preload("res://data/cards/CardDatabase.gd")
const DuelArtRef := preload("res://scenes/DuelArt.gd")

@export var card_data: CardData

var is_dragging: bool = false
var _drag_finger := -1
var _return_motion: Tween
var drag_start_pos: Vector2 = Vector2.ZERO
var home_position: Vector2 = Vector2.ZERO
var original_z_index: int = 0
var drag_layer: Control = null
var drag_proxy: Control = null

@onready var background_panel: Panel = $Panel
@onready var name_label: Label = $Panel/VBoxContainer/TopRow/NameLabel
@onready var cost_label: Label = $Panel/VBoxContainer/TopRow/CostLabel
@onready var type_label: Label = $Panel/VBoxContainer/TypeLabel
@onready var effect_label: Label = $Panel/VBoxContainer/EffectLabel
@onready var stats_row: HBoxContainer = $Panel/VBoxContainer/StatsRow
@onready var ap_label: Label = $Panel/VBoxContainer/StatsRow/APLabel
@onready var dp_label: Label = $Panel/VBoxContainer/StatsRow/DPLabel

func _ready() -> void:
	custom_minimum_size = Vector2(144, 210)
	pivot_offset = custom_minimum_size / 2.0
	if card_data != null:
		setup_card(card_data)

func _exit_tree() -> void:
	_cleanup_proxy()

func _cleanup_proxy() -> void:
	if drag_proxy != null and is_instance_valid(drag_proxy):
		drag_proxy.queue_free()
		drag_proxy = null

func setup_card(data: CardData) -> void:
	card_data = data
	if CardData.is_print_id(data.id) and is_inside_tree():
		$Panel/VBoxContainer.hide()
		var art := TextureRect.new()
		art.material = preload("res://assets/duel/hand_card.tres")
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		background_panel.add_child(art)
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		art.texture = DuelArtRef.get_art_texture(data)
		if art.texture == null and (data.art_source != "archive" or data.has_archive_art):
			DuelArtRef.render(art, data.id, true)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tooltip_text = data.id + " " + data.card_name + "\n" + PrintDuel.support(data)
		return
	if not is_inside_tree():
		return
	
	name_label.text = data.card_name
	cost_label.text = _format_cost_display(data)
	
	var type_name: String = "战魂"
	match data.card_type:
		Enums.CardType.BATTLE_SPIRIT: type_name = "战魂"
		Enums.CardType.VEHICLE: type_name = "载具"
		Enums.CardType.SPELL: type_name = "魔法"
		Enums.CardType.CONTINUOUS_SPELL: type_name = "持续魔法"
		Enums.CardType.FORMATION: type_name = "阵型"
		Enums.CardType.MANA_STONE: type_name = "法力石"
	type_label.text = "[%s]" % type_name
	
	effect_label.text = data.effect_text
	
	if data.card_type == Enums.CardType.BATTLE_SPIRIT or data.card_type == Enums.CardType.VEHICLE:
		stats_row.visible = true
		ap_label.text = "攻 %d" % data.attack_power
		dp_label.text = "防 %d" % data.defense_power
	else:
		stats_row.visible = false
	
	_apply_element_style(data.primary_element)

func _format_cost_display(data: CardData) -> String:
	if data.total_cost <= 0:
		return "0费"
	
	var parts: Array[String] = []
	var specific_total: int = 0
	
	for elem_key in data.element_cost:
		var elem: int = elem_key as int
		var count: int = data.element_cost[elem_key]
		specific_total += count
		var char_name: String = "黑"
		match elem:
			Enums.Element.FIRE: char_name = "红"
			Enums.Element.WATER: char_name = "蓝"
			Enums.Element.WIND: char_name = "绿"
			Enums.Element.EARTH: char_name = "黄"
			Enums.Element.LIGHT: char_name = "白"
			Enums.Element.DARK: char_name = "紫"
			_: char_name = "黑"
		parts.append("%d%s" % [count, char_name])
	
	var neutral_remaining: int = data.total_cost - specific_total
	if neutral_remaining > 0:
		parts.append("%d黑" % neutral_remaining)
	
	return "[" + " ".join(parts) + "]"

func _apply_element_style(elem: Enums.Element) -> void:
	var style_box := StyleBoxFlat.new()
	style_box.corner_radius_top_left = 10
	style_box.corner_radius_top_right = 10
	style_box.corner_radius_bottom_left = 10
	style_box.corner_radius_bottom_right = 10
	style_box.border_width_left = 2
	style_box.border_width_top = 2
	style_box.border_width_right = 2
	style_box.border_width_bottom = 2
	
	match elem:
		Enums.Element.FIRE:
			style_box.bg_color = Color(0.24, 0.08, 0.08, 0.95)
			style_box.border_color = Color(0.95, 0.35, 0.25, 1.0)
		Enums.Element.WATER:
			style_box.bg_color = Color(0.08, 0.16, 0.26, 0.95)
			style_box.border_color = Color(0.25, 0.65, 0.95, 1.0)
		Enums.Element.WIND:
			style_box.bg_color = Color(0.08, 0.22, 0.14, 0.95)
			style_box.border_color = Color(0.35, 0.85, 0.45, 1.0)
		Enums.Element.EARTH:
			style_box.bg_color = Color(0.22, 0.18, 0.08, 0.95)
			style_box.border_color = Color(0.90, 0.75, 0.30, 1.0)
		Enums.Element.LIGHT:
			style_box.bg_color = Color(0.25, 0.25, 0.18, 0.95)
			style_box.border_color = Color(1.0, 0.95, 0.60, 1.0)
		Enums.Element.DARK:
			style_box.bg_color = Color(0.18, 0.08, 0.24, 0.95)
			style_box.border_color = Color(0.70, 0.35, 0.90, 1.0)
		_:
			style_box.bg_color = Color(0.14, 0.14, 0.14, 0.95)
			style_box.border_color = Color(0.60, 0.60, 0.60, 1.0)
	
	background_panel.add_theme_stylebox_override("panel", style_box)

func _gui_input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_start_drag(get_global_mouse_position())
	elif event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st.pressed:
			_start_drag(get_global_transform() * st.position, st.index)

func _input(event: InputEvent) -> void:
	if not is_dragging or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseMotion and _drag_finger == -1:
		_update_drag(get_global_mouse_position())
	elif event is InputEventMouseButton and _drag_finger == -1:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			_end_drag(get_global_mouse_position(), mb.canceled)
	elif event is InputEventScreenDrag and event.index == _drag_finger:
		var sd: InputEventScreenDrag = event as InputEventScreenDrag
		_update_drag(sd.position)
	elif event is InputEventScreenTouch and event.index == _drag_finger:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if not st.pressed:
			_end_drag(st.position, st.canceled)

func _start_drag(input_pos: Vector2, finger: int = -1) -> void:
	if is_dragging: return
	# A prior snap-back must not clean up a new proxy on a second grab.
	if _return_motion and _return_motion.is_valid():
		_return_motion.kill()
	_drag_finger = finger
	is_dragging = true
	drag_start_pos = input_pos
	home_position = global_position
	
	# 原卡牌保持在手牌槽位占位，半透明防布局坍塌且确保不丢失鼠标Grab
	modulate.a = 0.35
	
	# 在置顶拖拽层生成无遮挡的拖拽替身 (DragProxy)
	_cleanup_proxy()
	if drag_layer != null and is_instance_valid(drag_layer):
		var proxy_scene: PackedScene = load("res://scenes/CardView.tscn")
		var proxy: CardView = proxy_scene.instantiate()
		proxy.mouse_filter = Control.MOUSE_FILTER_IGNORE
		drag_layer.add_child(proxy)
		proxy.setup_card(card_data)
		proxy.global_position = global_position
		proxy.scale = Vector2(1.08, 1.08)
		drag_proxy = proxy
	
	card_pressed.emit(self)

func _update_drag(input_pos: Vector2) -> void:
	var target_pos: Vector2 = home_position + (input_pos - drag_start_pos)
	if drag_proxy != null and is_instance_valid(drag_proxy):
		drag_proxy.global_position = target_pos
	card_dragged.emit(self, input_pos)

func _end_drag(input_pos: Vector2, canceled: bool = false) -> void:
	if not is_dragging:
		return
	is_dragging = false
	_drag_finger = -1
	if canceled or input_pos.distance_to(drag_start_pos) < 10:
		return_home()
		return
	card_dropped.emit(self, input_pos)

## 平滑弹回原位 (未消费时弹回并清理替身)
func return_home() -> void:
	if _return_motion and _return_motion.is_valid():
		_return_motion.kill()
	if GameSettings.get_val("reduce_motion", false):
		_cleanup_proxy()
		modulate.a = 1.0
		return
	if drag_proxy != null and is_instance_valid(drag_proxy):
		var tween := create_tween()
		_return_motion = tween
		tween.set_parallel(true)
		tween.tween_property(drag_proxy, "global_position", home_position, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(drag_proxy, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.chain().tween_callback(func():
			_cleanup_proxy()
			modulate.a = 1.0
		)
	else:
		modulate.a = 1.0

var marked := false

func mark_selected(active: bool) -> void:
	if not card_data or not CardData.is_print_id(card_data.id) or active == marked: return
	marked = active
	var rim := StyleBoxFlat.new()
	rim.bg_color = Color("121a23")
	rim.shadow_color = Color("eba740bd" if active else "00000080")
	rim.shadow_size = 13 if active else 3
	rim.border_color = Color("ffdd80" if active else "5d7386")
	rim.set_border_width_all(3 if active else 1)
	rim.set_expand_margin_all(3 if active else 0)
	background_panel.add_theme_stylebox_override("panel",rim)
	z_index = 5 if active else 0
	create_tween().tween_property(background_panel,"position:y",-21.0 if active else 0.0,0.2)
