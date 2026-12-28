class_name BoardSlot
extends Control

signal slot_clicked(slot)

const Enums = preload("res://core/Enums.gd")
const CardDatabase = preload("res://data/cards/CardDatabase.gd")
const UnitInstance = preload("res://core/UnitInstance.gd")

@export var zone_type: Enums.ZoneType = Enums.ZoneType.ATTACK_ZONE
@export var slot_index: int = 0
@export var slot_owner_id: int = 0

const Style := preload("res://scenes/duel/DuelStyle.gd")
const CARD_BACK := Style.CARD_BACK
var _showing_back := false
var _shown_card: CardData
var ready_to_attack := false
var occupying_unit: UnitInstance = null
var _display_state: GameState
@onready var art: TextureRect = $Panel/UnitContainer/ArtRect

@onready var panel: Panel = $Panel
@onready var title_label: Label = $Panel/TitleLabel
@onready var unit_container: VBoxContainer = $Panel/UnitContainer
@onready var unit_name_label: Label = $Panel/UnitContainer/UnitNameLabel
@onready var stats_label: Label = $Panel/UnitContainer/StatsLabel
@onready var status_label: Label = $Panel/UnitContainer/StatusLabel

var badge := preload("res://scenes/CombatBadge.gd").new()
var _caption := Label.new()
var _attribute := TextureRect.new()
var _right_tag := false
var portrait_backdrop := ColorRect.new()
const CARD_FILTER := preload("res://assets/duel/hand_card.tres")
const TILT_SHADER := preload("res://assets/ui/perspective_tilt.gdshader")
var _tilt_mat: ShaderMaterial = null
var _tilt_amount: float = 0.0
var _tilt_depth: float = 0.14
var _tilt_lane: float = 0.0
var _cur_bg_col: Color = Color(0.11, 0.17, 0.21, 0.72)
var _cur_border_col: Color = Color(0.55, 0.65, 0.72, 0.65)
var _cur_border_w: float = 2.0
var _empty_panel_sb: StyleBoxEmpty = StyleBoxEmpty.new()
var _flat_panel: StyleBoxFlat

func set_perspective(amount: float, depth_bias: float = 0.14, lane_offset: float = 0.0) -> void:
	_tilt_amount = clampf(amount, 0.0, 1.0)
	_tilt_depth = depth_bias
	_tilt_lane = lane_offset
	if _tilt_amount <= 0.005:
		if art:
			art.material = CARD_FILTER if _shown_card else null
		if panel and _flat_panel:
			panel.add_theme_stylebox_override("panel",_flat_panel)
		_update_caption()
		_position_status()
		queue_redraw()
		return
	if _tilt_mat == null:
		_tilt_mat = ShaderMaterial.new()
		_tilt_mat.shader = TILT_SHADER
	_tilt_mat.set_shader_parameter("tilt_amount", _tilt_amount)
	_tilt_mat.set_shader_parameter("depth_bias", _tilt_depth)
	_tilt_mat.set_shader_parameter("lane_offset", _tilt_lane)
	_update_caption()
	_sync_tilt_size()
	if art:
		art.material = CARD_FILTER if _uses_full_face() else _tilt_mat
	if panel:
		panel.add_theme_stylebox_override("panel", _empty_panel_sb)
	queue_redraw()

func _sync_tilt_size() -> void:
	if _tilt_mat and _tilt_amount > 0.005:
		_tilt_mat.set_shader_parameter("rect_size",art.size)
	_position_status()

func _position_status() -> void:
	var lane := _tilt_lane*0.04
	var right_align := _right_tag or (_uses_full_face() and art.texture != null)
	var inset := size.x*(_tilt_depth+(lane if right_align else -lane))*_tilt_amount
	status_label.position.x = maxf(6 + inset,size.x - 6 - inset - status_label.size.x) if right_align else 6 + inset

var _full_cards := false

func _uses_full_face() -> bool:
	return _full_cards and _shown_card != null and _shown_card.card_type == Enums.CardType.BATTLE_SPIRIT

func set_full_cards(enabled: bool) -> void:
	if _full_cards == enabled:
		return
	_full_cards = enabled
	if not _shown_card or _shown_card.card_type != Enums.CardType.BATTLE_SPIRIT:
		return
	# 复用已加载的原图。仍在加载中的卡图由原回调按新样式排版。
	_set_art_fit()
	if art.texture is AtlasTexture:
		_apply_slot_texture((art.texture as AtlasTexture).atlas)
	else:
		_update_caption()
	_sync_tilt_size()

func _set_art_fit() -> void:
	var portrait := _uses_full_face() or _shown_card.id == "M8-01"
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if portrait else TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait_backdrop.visible = portrait

# 只旋转卡面。战位本身仍是原来的点击与拖放区域，文字和实时攻防保持正向。
func _layout_spirit() -> void:
	portrait_backdrop.visible = _tilt_amount <= 0.005
	var sideways := zone_type == Enums.ZoneType.DEFENSE_ZONE
	var inset := ceilf(size.x * (_tilt_depth + absf(_tilt_lane) * 0.04) * _tilt_amount)
	var margin := 6.0 + inset
	var room := size.x - 2.0 * margin
	var info_w := clampf(roundf(room * 0.40), minf(room * 0.5, 96), 132)
	var bounds := Vector2(maxf(1, room - info_w - 6), maxf(1, size.y - 12))
	var native := art.texture.get_size()
	var oriented := Vector2(native.y, native.x) if sideways else native
	var fit := minf(bounds.x / oriented.x, bounds.y / oriented.y)
	art.set_anchors_preset(Control.PRESET_TOP_LEFT)
	art.size = native * fit
	art.pivot_offset = art.size * 0.5
	art.rotation = PI * 0.5 if sideways else 0.0
	art.position = Vector2(margin + bounds.x * 0.5, size.y * 0.5) - art.pivot_offset
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.material = CARD_FILTER
	var left := size.x - margin - info_w
	var span := minf(info_w, 123)
	var base := roundf(span * 0.35)
	badge.offset_right = -margin
	badge.offset_left = -margin - span
	badge.offset_top = -base - 6
	badge.offset_bottom = -6
	var icon := clampf(info_w * 0.22, 18, 28)
	var mid := minf(size.y * 0.50, size.y - base - 23)
	_attribute.offset_left = left
	_attribute.offset_right = left + icon
	_attribute.offset_top = mid - size.y - icon * 0.5
	_attribute.offset_bottom = mid - size.y + icon * 0.5
	_caption.offset_left = left + icon + 3
	_caption.offset_right = -margin
	_caption.offset_top = mid - size.y - 16
	_caption.offset_bottom = mid - size.y + 16
	_caption.add_theme_font_size_override("font_size",clampi(roundi(info_w * 0.17),16,22))
	_caption.visible = true

func _update_caption() -> void:
	var visible_card := _shown_card != null
	_attribute.texture = Style.attribute(_shown_card.primary_element) if visible_card else null
	_attribute.visible = _attribute.texture != null
	if _uses_full_face() and art.texture:
		_layout_spirit()
		return
	if art and art.anchor_right == 0.0:
		art.rotation = 0
		art.pivot_offset = Vector2.ZERO
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		art.offset_left = 6
		art.offset_top = 6
		art.offset_right = -6
		art.offset_bottom = -6
		badge.offset_right = -4
		badge.offset_bottom = -4
		_attribute.offset_left = 4
		_attribute.offset_bottom = -4
		_caption.offset_bottom = -4
		if _tilt_amount > 0.005:
			art.material = _tilt_mat
	_caption.visible = visible_card and art.texture != null and size.x >= 232
	if not visible_card: return
	var span := clampf(roundf(size.x*0.38),96,129)
	var base := roundf(span*0.34)
	badge.offset_left = -span-4
	badge.offset_top = -base-4
	_attribute.offset_right = base+10
	_attribute.offset_top = -base-10
	_caption.offset_left = base+11
	_caption.offset_right = -span-6
	_caption.offset_top = -base-4
	var available := _caption.size.x
	var text := _shown_card.card_name
	var font := get_theme_default_font()
	var fs := clampi(roundi(size.x*0.069),19,23)
	while fs > 17 and font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x+6 > available:
		fs -= 1
	_caption.add_theme_font_size_override("font_size",fs)

func _draw() -> void:
	if _tilt_amount <= 0.005:
		return
	var w := size.x
	var h := size.y
	if w <= 2.0 or h <= 2.0:
		return
	var t := _tilt_amount
	var top_inset := w * _tilt_depth * t
	var shear_px := -_tilt_lane * w * 0.04 * t
	var tl := Vector2(top_inset + shear_px, 2.0)
	var tr := Vector2(w - top_inset + shear_px, 2.0)
	var br := Vector2(w-1, h-2)
	var bl := Vector2(1, h-2)
	# 接地立体阴影
	var sh := PackedVector2Array([
		bl + Vector2(4, 7),
		br + Vector2(4, 7),
		br + Vector2(2, 1),
		bl + Vector2(2, 1),
	])
	draw_colored_polygon(sh, Color(0, 0, 0, 0.36 * t))
	# 梯形槽位底板
	var poly := PackedVector2Array([tl, tr, br, bl])
	draw_colored_polygon(poly, _cur_bg_col)
	# 顶部微亮高光边 + 完整透视边框
	var loop := PackedVector2Array([tl, tr, br, bl, tl])
	draw_polyline(loop, _cur_border_col, _cur_border_w + 0.6, true)
	draw_line(bl, br, Color(_cur_border_col.r, _cur_border_col.g, _cur_border_col.b, minf(1.0, _cur_border_col.a + 0.25)), _cur_border_w + 1.2, true)

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	custom_minimum_size = Vector2(172, 108)
	unit_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	unit_container.offset_left = 6
	unit_container.offset_right = -6
	unit_container.alignment = BoxContainer.ALIGNMENT_CENTER
	art.reparent(panel,false)
	art.custom_minimum_size = Vector2.ZERO
	art.resized.connect(_sync_tilt_size)
	resized.connect(_update_caption)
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
	status_label.resized.connect(_position_status)
	status_label.add_theme_color_override("font_color",Color.WHITE)
	var backing := StyleBoxFlat.new()
	backing.bg_color = Color("091322ee")
	backing.set_content_margin_all(6)
	status_label.add_theme_stylebox_override("normal",backing)
	panel.add_child(badge)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	badge.offset_right = -4
	badge.offset_bottom = -4
	panel.add_child(_attribute)
	_attribute.name = "Attribute"
	_attribute.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_attribute.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_attribute.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_attribute.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_attribute.offset_left = 4
	_attribute.offset_bottom = -4
	panel.add_child(_caption)
	_caption.name = "BattleName"
	_caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_caption.offset_bottom = -4
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption.clip_text = true
	_caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption.add_theme_color_override("font_color",Color.WHITE)
	_caption.add_theme_color_override("font_outline_color",Color("0b0b0be8"))
	_caption.add_theme_constant_override("outline_size",6)
	for label: Label in [title_label,unit_name_label,stats_label,status_label]:
		label.add_theme_font_size_override("font_size",19 if label != stats_label else 23)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	unit_name_label.clip_text = true
	title_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title_label.add_theme_color_override("font_color",Color("bad3df97"))
	update_visuals()

const DuelArtRef := preload("res://scenes/DuelArt.gd")

func _apply_slot_texture(source_texture: Texture2D) -> void:
	if not is_instance_valid(art) or source_texture == null:
		return
	var crop := AtlasTexture.new()
	crop.atlas = source_texture
	var card_id := _shown_card.id if _shown_card else ""
	if _uses_full_face():
		crop.region = Rect2(Vector2.ZERO, source_texture.get_size())
	else:
		crop.region = preload("res://scenes/ArtFraming.gd").region(crop.atlas,"slot",Vector2.ZERO,card_id)
	art.texture = crop
	art.visible = true
	_update_caption()
	if is_instance_valid(unit_container):
		unit_container.visible = false

func set_unit(unit: UnitInstance, state: GameState = null) -> void:
	_display_state = state
	var covered := unit != null and unit.face_down
	var next_card := unit.card_data if unit and not covered else null
	var changed := unit != occupying_unit or covered != _showing_back or next_card != _shown_card
	_shown_card = next_card
	_showing_back = covered
	occupying_unit = unit
	if changed and art:
		# 旧战魂仍可能在回位，新单位或盖牌不继承它的临时隐藏状态。
		art.self_modulate.a = 1.0
		if _tilt_amount <= 0.005:
			art.material = CARD_FILTER if _shown_card else null
		art.set_meta("scan","")
		art.set_meta("on_tex_loaded",Callable())
	if covered:
		portrait_backdrop.visible = false
		art.texture = CARD_BACK
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.modulate = Color.WHITE
		update_visuals()
		return
	if unit == null:
		portrait_backdrop.visible = false
		if art:
			art.texture = null
			art.set_meta("on_tex_loaded", Callable())
		update_visuals()
		return
	if art and (changed or art.texture == null):
		art.texture = null
		art.set_meta("on_tex_loaded", Callable())
		_set_art_fit()
		art.modulate = Color.WHITE
		var source_texture := DuelArtRef.get_art_texture(unit.card_data)
		if source_texture and (unit.card_data.art_path.begins_with("res://assets/prints/") or unit.card_data.art_source == "archive"):
			_apply_slot_texture(source_texture)
		elif source_texture:
			art.texture = source_texture
		else:
			var expected_id := unit.card_data.id
			art.set_meta("on_tex_loaded", func(loaded_tex: Texture2D) -> void:
				if occupying_unit != null and not occupying_unit.face_down and occupying_unit.card_data.id == expected_id:
					_apply_slot_texture(loaded_tex)
			)
			DuelArtRef.render(art, expected_id, true)
	update_visuals()

func clear_slot() -> void:
	set_unit(null)

func update_visuals(highlight_type: String = "NORMAL") -> void:
	if not is_inside_tree():
		return
	
	var is_attack_zone: bool = (zone_type == Enums.ZoneType.ATTACK_ZONE)
	var default_title: String = ("攻击   /   0%d" if is_attack_zone else "防守   /   0%d") % (slot_index + 1)
	title_label.text = default_title
	
	badge.visible = occupying_unit != null
	_update_caption()
	_caption.text = _shown_card.card_name if _shown_card else ""
	tooltip_text = ""
	status_label.hide()
	if occupying_unit == null:
		art.hide()
		unit_container.visible = false
		title_label.visible = true
		var allowed := highlight_type in ["DROP_VALID","MOVE_VALID"]
		title_label.text = ("可移动" if highlight_type == "MOVE_VALID" else "可放置") if allowed else default_title
		title_label.add_theme_color_override("font_color",Style.CYAN if allowed else Color("cadae0a8"))
		tooltip_text = default_title + (" · 可移动" if highlight_type == "MOVE_VALID" else "")
		accessibility_name = tooltip_text
	elif occupying_unit.face_down:
		art.show()
		title_label.hide()
		unit_container.hide()
		unit_name_label.text = ""
		stats_label.text = ""
		badge.hide()
		tooltip_text = "埋伏 · 战斗伤害结算时翻开"
		accessibility_name = default_title + "  " + tooltip_text
		status_label.show()
		status_label.text = "埋伏"
		status_label.modulate = Color("#ffe29a")
	else:
		art.visible = art.texture != null
		unit_container.visible = not art.visible
		tooltip_text = occupying_unit.card_data.card_name
		stats_label.hide()
		var stats := Vector2i(occupying_unit.current_ap,occupying_unit.current_dp)
		if _display_state and _display_state.print_mode:
			stats = preload("res://core/FantasyDamage.gd").combat_stats(_display_state,occupying_unit)
		badge.set_stats(stats.x,stats.y)
		title_label.visible = false
		unit_name_label.text = occupying_unit.card_data.card_name
		stats_label.text = "攻 %d / 防 %d" % [stats.x,stats.y]
		var stealth_status := occupying_unit.has_stealth and highlight_type == "NORMAL"
		var is_veh := occupying_unit.card_data.card_type == Enums.CardType.VEHICLE
		var veh_status := is_veh and highlight_type == "NORMAL"
		var arm_status := (not occupying_unit.attached_arms.is_empty()) and highlight_type == "NORMAL"
		var enchant_status := not occupying_unit.attached_enchantments.is_empty() and highlight_type == "NORMAL"
		for entry: Dictionary in occupying_unit.attached_enchantments:
			tooltip_text += " · 结界 " + entry.card.card_name
		status_label.visible = highlight_type in ["TARGET_VALID","ATTACKER"] or stealth_status or veh_status or arm_status or enchant_status
		var markers := PackedStringArray()
		if occupying_unit.blood_counters: markers.append("鲜血 ×%d" % occupying_unit.blood_counters)
		if occupying_unit.horn_counters: markers.append("角 ×%d" % occupying_unit.horn_counters)
		if not markers.is_empty(): tooltip_text += " · "+" · ".join(markers)
		if not markers.is_empty() and highlight_type == "NORMAL":
			status_label.visible = true
			status_label.text = " · ".join(markers)
			status_label.modulate = Color("ffd97d")
		elif stealth_status:
			status_label.text = "避攻"
			status_label.modulate = Color("91dfff")
		elif veh_status:
			var m_cnt := occupying_unit.mounted_spirits.size()
			var cap := maxi(1, occupying_unit.card_data.boarding_capacity)
			status_label.text = ("载具 0/%d · 需搭载" % cap) if m_cnt == 0 else ("搭载 %d/%d" % [m_cnt, cap])
			status_label.modulate = Color("ffbb70" if m_cnt == 0 else "8df0b8")
		elif enchant_status:
			status_label.text = "结界 ×%d" % occupying_unit.attached_enchantments.size()
			status_label.modulate = Color("89e3cf")
		elif arm_status:
			status_label.text = "武装 ×%d" % occupying_unit.attached_arms.size()
			status_label.modulate = Color("ffd97d")
		else:
			status_label.text = ""
			status_label.modulate = Color("89e3cf")
		if occupying_unit.has_stealth:
			tooltip_text += " · 本回合不能成为攻击对象"
		# 行动状态由 READY 绿框表达；不对卡图整体加灰蓝滤色，保持原画色彩。
		art.modulate = Color.WHITE
		if ready_to_attack and highlight_type == "NORMAL":
			highlight_type = "READY"
		accessibility_name = default_title + "  " + tooltip_text
	_right_tag = highlight_type == "ATTACKER"
	status_label.reset_size()
	_position_status()
	_apply_style(highlight_type, is_attack_zone)
	queue_redraw()

func show_forecast(result: Dictionary) -> void:
	update_visuals("TARGET_VALID")
	if result.get("defender_hidden",false):
		status_label.text = "盖放 · 伤害未知"
		return
	var hit := "击破" if result.defender_destroyed else "伤%d" % result.damage_to_defender
	var player_damage := int(result.get("damage_to_defending_player",0))
	if player_damage > int(result.get("piercing_damage_dealt",0)):
		hit += " 敌方玩家−%d" % player_damage
	elif result.get("piercing_damage_dealt",0)>0: hit += " 溢出%d" % result.piercing_damage_dealt
	var counter := "己方被击破" if result.attacker_destroyed else "反击%d" % result.counter_damage_to_attacker
	if result.get("damage_to_attacking_player",0) > 0: counter = "己方玩家−%d" % result.damage_to_attacking_player
	status_label.text = "双方击破" if result.attacker_destroyed and result.defender_destroyed else "%s %s" % [hit, counter]
	status_label.modulate = Color("ff967e" if result.attacker_destroyed else "ffe29a")

func _apply_style(highlight_type: String, is_attack_zone: bool) -> void:
	var style := StyleBoxFlat.new()
	style.set_border_width_all(2)
	match highlight_type:
		"DROP_VALID","MOVE_VALID":
			style.bg_color = Color(0.1, 0.25, 0.12, 0.85)
			style.border_color = Color(0.3, 1.0, 0.4, 1.0) # 绿色呼吸出牌泛光
			style.set_border_width_all(4)
		"GUARD_ACTIVE":
			style.bg_color = Color(0.08, 0.15, 0.28, 0.85)
			style.border_color = Color(0.3, 0.75, 1.0, 1.0) # 护卫屏障蓝光
			style.set_border_width_all(3)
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
			style.set_border_width_all(4)
		_:
			if is_attack_zone:
				style.bg_color = Color("281b2033")
				style.border_color = Color("d99a725f")
			else:
				style.bg_color = Color("081e3033")
				style.border_color = Color("86bcd966")
	
	style.set_corner_radius_all(7)
	if occupying_unit:
		style.shadow_color = Color("04090ca0")
		if highlight_type == "NORMAL":
			style.border_color = Color("a6bdc7ba")
			style.set_border_width_all(2)
		style.shadow_size = 7
		style.bg_color.a = 0.96
	_cur_bg_col = style.bg_color
	_cur_border_col = style.border_color
	_cur_border_w = float(style.border_width_left)
	_flat_panel = style
	if _tilt_amount > 0.005:
		panel.add_theme_stylebox_override("panel", _empty_panel_sb)
		queue_redraw()
	else:
		panel.add_theme_stylebox_override("panel", style)

func _gui_input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			slot_clicked.emit(self)
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			slot_clicked.emit(self)
