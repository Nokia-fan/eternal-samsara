class_name BoardSlot
extends Control

signal slot_clicked(slot)

const Enums = preload("res://core/Enums.gd")
const CardDatabase = preload("res://data/cards/CardDatabase.gd")
const UnitInstance = preload("res://core/UnitInstance.gd")

@export var zone_type: Enums.ZoneType = Enums.ZoneType.ATTACK_ZONE
@export var slot_index: int = 0
@export var slot_owner_id: int = 0

var ready_to_attack := false
var occupying_unit: UnitInstance = null
@onready var art: TextureRect = $Panel/UnitContainer/ArtRect

@onready var panel: Panel = $Panel
@onready var title_label: Label = $Panel/TitleLabel
@onready var unit_container: VBoxContainer = $Panel/UnitContainer
@onready var unit_name_label: Label = $Panel/UnitContainer/UnitNameLabel
@onready var stats_label: Label = $Panel/UnitContainer/StatsLabel
@onready var status_label: Label = $Panel/UnitContainer/StatusLabel

var badge := preload("res://scenes/CombatBadge.gd").new()
var portrait_backdrop := ColorRect.new()

func _ready() -> void:
	custom_minimum_size = Vector2(278, 150)
	unit_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	unit_container.offset_left = 6
	unit_container.offset_right = -6
	unit_container.alignment = BoxContainer.ALIGNMENT_CENTER
	art.reparent(panel,false)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.offset_left = 6
	art.offset_right = -6
	art.offset_top = 6
	art.offset_bottom = -6
	art.stretch_mode = TextureRect.STRETCH_SCALE
	portrait_backdrop.name = "PortraitBackdrop"
	portrait_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_backdrop.color = Color.WHITE
	portrait_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	portrait_backdrop.offset_left = 6
	portrait_backdrop.offset_right = -6
	portrait_backdrop.offset_top = 6
	portrait_backdrop.offset_bottom = -6
	var backdrop_material := ShaderMaterial.new()
	backdrop_material.shader = preload("res://assets/ui/portrait_backdrop.gdshader")
	portrait_backdrop.material = backdrop_material
	panel.add_child(portrait_backdrop)
	panel.move_child(portrait_backdrop,0)
	panel.move_child(art,1)
	status_label.reparent(panel,false)
	status_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	status_label.position = Vector2(6,6)
	status_label.add_theme_color_override("font_color",Color.WHITE)
	var backing := StyleBoxFlat.new()
	backing.bg_color = Color("091322ee")
	backing.set_content_margin_all(6)
	status_label.add_theme_stylebox_override("normal",backing)
	panel.add_child(badge)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	badge.offset_left = -127
	badge.offset_top = -49
	badge.offset_right = -5
	badge.offset_bottom = -5
	for label: Label in [title_label,unit_name_label,stats_label,status_label]:
		label.add_theme_font_size_override("font_size",19 if label != stats_label else 23)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	unit_name_label.clip_text = true
	title_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title_label.add_theme_color_override("font_color",Color("bad3df97"))
	update_visuals()

func set_unit(unit: UnitInstance) -> void:
	if unit == null:
		portrait_backdrop.visible = false
	if art and unit != occupying_unit and unit:
		art.texture = null
		var source_texture := CardDatabase.get_art_texture(unit.card_data)
		if source_texture and unit.card_data.art_path.begins_with("res://assets/prints/"):
			var crop := AtlasTexture.new()
			crop.atlas = source_texture
			crop.region = preload("res://scenes/ArtFraming.gd").region(crop.atlas,"slot")
			art.texture = crop
		elif source_texture:
			art.texture = source_texture
		var portrait := unit.card_data.id == "M8-01"
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if portrait else TextureRect.STRETCH_SCALE
		portrait_backdrop.color = Color.WHITE
		portrait_backdrop.visible = portrait
		art.modulate = Color.WHITE
		if art.texture:
			art.modulate = Color.WHITE
	occupying_unit = unit
	update_visuals()

func clear_slot() -> void:
	occupying_unit = null
	update_visuals()

func update_visuals(highlight_type: String = "NORMAL") -> void:
	if not is_inside_tree():
		return
	
	var is_attack_zone: bool = (zone_type == Enums.ZoneType.ATTACK_ZONE)
	var default_title: String = ("攻击   /   0%d" if is_attack_zone else "防守   /   0%d") % (slot_index + 1)
	title_label.text = default_title
	
	badge.visible = occupying_unit != null
	tooltip_text = ""
	status_label.hide()
	if occupying_unit == null:
		art.hide()
		unit_container.visible = false
		title_label.visible = true
	else:
		art.visible = art.texture != null
		unit_container.visible = not art.visible
		tooltip_text = occupying_unit.card_data.card_name
		stats_label.hide()
		badge.set_stats(occupying_unit.current_ap,occupying_unit.current_dp)
		title_label.visible = false
		unit_name_label.text = occupying_unit.card_data.card_name
		stats_label.text = "攻 %d / 防 %d" % [occupying_unit.current_ap, occupying_unit.current_dp]
		var stealth_status := occupying_unit.has_stealth and highlight_type == "NORMAL"
		status_label.visible = highlight_type in ["TARGET_VALID","ATTACKER"] or stealth_status
		status_label.text = "避攻" if stealth_status else ""
		status_label.modulate = Color("91dfff" if stealth_status else "89e3cf")
		if occupying_unit.has_stealth:
			tooltip_text += " · 本回合不能成为攻击对象"
		# 行动状态由 READY 绿框表达；不对卡图整体加灰蓝滤色，保持原画色彩。
		art.modulate = Color.WHITE
		if ready_to_attack and highlight_type == "NORMAL":
			highlight_type = "READY"
	_apply_style(highlight_type, is_attack_zone)

func show_forecast(result: Dictionary) -> void:
	update_visuals("TARGET_VALID")
	var hit := "击破" if result.defender_destroyed else "伤%d" % result.damage_to_defender
	if result.get("piercing_damage_dealt",0)>0: hit += " 溢出%d" % result.piercing_damage_dealt
	var counter := "己方被击破" if result.attacker_destroyed else "反击%d" % result.counter_damage_to_attacker
	status_label.text = "双方击破" if result.attacker_destroyed and result.defender_destroyed else "%s %s" % [hit, counter]
	status_label.modulate = Color("ff967e" if result.attacker_destroyed else "ffe29a")

func _apply_style(highlight_type: String, is_attack_zone: bool) -> void:
	var style := StyleBoxFlat.new()
	style.corner_radius_top_left = 10
	style.corner_radius_top_right = 10
	style.corner_radius_bottom_left = 10
	style.corner_radius_bottom_right = 10
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	
	match highlight_type:
		"DROP_VALID":
			style.bg_color = Color(0.1, 0.25, 0.12, 0.85)
			style.border_color = Color(0.3, 1.0, 0.4, 1.0) # 绿色呼吸出牌泛光
			style.border_width_left = 4
			style.border_width_top = 4
			style.border_width_right = 4
			style.border_width_bottom = 4
		"GUARD_ACTIVE":
			style.bg_color = Color(0.08, 0.15, 0.28, 0.85)
			style.border_color = Color(0.3, 0.75, 1.0, 1.0) # 护卫屏障蓝光
			style.border_width_left = 3
			style.border_width_top = 3
			style.border_width_right = 3
			style.border_width_bottom = 3
		"READY":
			style.bg_color = Color("102d27")
			style.border_color = Color("62dc93")
			style.set_border_width_all(4)
		"ATTACKER":
			style.bg_color = Color("103637")
			style.border_color = Color("62edd3")
			style.set_border_width_all(4)
		"TARGET_VALID":
			style.bg_color = Color(0.3, 0.1, 0.05, 0.85)
			style.border_color = Color(1.0, 0.4, 0.2, 1.0) # 锁定目标红光
			style.border_width_left = 4
			style.border_width_top = 4
			style.border_width_right = 4
			style.border_width_bottom = 4
		_:
			if is_attack_zone:
				style.bg_color = Color("281b2033")
				style.border_color = Color("d99a725f")
			else:
				style.bg_color = Color("081e3033")
				style.border_color = Color("86bcd966")
	
	style.corner_radius_top_right = 2
	style.corner_radius_bottom_left = 2
	if occupying_unit:
		style.shadow_color = Color("04090ca0")
		if highlight_type == "NORMAL":
			style.border_color = Color("c9ac76")
			style.set_border_width_all(3)
		style.shadow_size = 7
		style.bg_color.a = 0.96
	panel.add_theme_stylebox_override("panel", style)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			slot_clicked.emit(self)
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			slot_clicked.emit(self)
