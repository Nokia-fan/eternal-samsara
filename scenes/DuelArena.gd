class_name DuelArena
extends Control

signal defense_response_selected(unit: UnitInstance)
signal chain_effect_done

const Enums = preload("res://core/Enums.gd")
const Shift := preload("res://core/PrintShift.gd")
const S12 := preload("res://core/PrintS12.gd")
const Responses := preload("res://core/PrintResponse.gd")
signal response_done
const CardData = preload("res://core/CardData.gd")
const UnitInstance = preload("res://core/UnitInstance.gd")
const BoardState = preload("res://core/BoardState.gd")
const GameState = preload("res://core/GameState.gd")
const ActionValidator = preload("res://core/ActionValidator.gd")
const CombatResolver = preload("res://core/CombatResolver.gd")
const CardDatabase = preload("res://data/cards/CardDatabase.gd")
const DeckManager = preload("res://core/DeckManager.gd")

const CardViewScene = preload("res://scenes/CardView.tscn")
const BoardSlotScene = preload("res://scenes/BoardSlot.tscn")
const CardView = preload("res://scenes/CardView.gd")
const BoardSlot = preload("res://scenes/BoardSlot.gd")
const BattleAI = preload("res://core/BattleAI.gd")

var game_state: GameState
var effect_choice_open := false
var leave_trigger_window_open := false
var damage_trigger_window_open := false
var response_window_running := false

# 交互状态
var selected_hand_card: CardView = null
var selected_attacker_slot: BoardSlot = null
var attack_drag_source: BoardSlot = null
var attack_drag_started := false
var attack_drag_origin := Vector2.ZERO
var attack_drag_line: Line2D

# 节点引用
@onready var p1_hp_label: Label = $TopBar/P1Info/P1HPLabel
@onready var player_attack_target: Button = $TopBar/P1Info/PlayerAttackTarget
@onready var p1_mana_label: Label = $TopBar/P1Info/P1ManaLabel
@onready var p0_hp_label: Label = $BottomBar/P0Info/P0HPLabel
@onready var p0_mana_label: Label = $BottomBar/P0Info/P0ManaLabel

@onready var turn_label: Label = $TopBar/TurnInfo/TurnLabel
@onready var phase_label: Label = $TopBar/TurnInfo/PhaseLabel
@onready var ai_opponent_toggle: CheckButton = $TopBar/TurnInfo/AiOpponentToggle
@onready var btn_deck_builder: Button = $TopBar/TurnInfo/BtnDeckBuilder

@onready var p1_defense_row: HBoxContainer = $MainBattlefield/CenterBoard/P1DefenseRow
@onready var p1_attack_row: HBoxContainer = $MainBattlefield/CenterBoard/P1AttackRow
@onready var p0_attack_row: HBoxContainer = $MainBattlefield/CenterBoard/P0AttackRow
@onready var p0_defense_row: HBoxContainer = $MainBattlefield/CenterBoard/P0DefenseRow

@onready var p1_formation_label: Label = $MainBattlefield/LeftWing/P1FormationPanel/Label
@onready var p1_mana_panel_label: Label = $MainBattlefield/LeftWing/P1ManaPanel/Label
@onready var p0_mana_panel: Panel = $MainBattlefield/LeftWing/P0ManaPanel
@onready var p0_mana_panel_label: Label = $MainBattlefield/LeftWing/P0ManaPanel/Label
@onready var p0_formation_panel: Panel = $MainBattlefield/LeftWing/P0FormationPanel
@onready var p0_formation_label: Label = $MainBattlefield/LeftWing/P0FormationPanel/Label

@onready var p1_magic_panel_label: Label = $MainBattlefield/RightWing/P1MagicPanel/Label
@onready var p1_grave_panel_label: Label = $MainBattlefield/RightWing/P1GravePanel/Label
@onready var p0_grave_panel_label: Label = $MainBattlefield/RightWing/P0GravePanel/Label
@onready var p0_magic_panel_label: Label = $MainBattlefield/RightWing/P0MagicPanel/Label

@onready var hand_container: HBoxContainer = $BottomArea/HandScroll/HandContainer
@onready var drag_overlay: Control = $DragOverlay
@onready var log_text: RichTextLabel = $SidePanel/LogText

@onready var btn_charge_mana: Button = $ActionControls/TopActions/BtnChargeMana
@onready var btn_hand_to_mana: Button = $ActionControls/TopActions/BtnHandToMana
@onready var btn_draw_card: Button = $ActionControls/TopActions/BtnDrawCard
@onready var btn_direct_attack: Button = $ActionControls/TopActions/BtnDirectAttack
@onready var btn_auto_play: Button = $ActionControls/BottomActions/BtnAutoPlay
@onready var btn_story_demo: Button = $ActionControls/BottomActions/BtnStoryDemo
@onready var btn_end_turn: Button = $ActionControls/BottomActions/BtnEndTurn

@onready var story_banner: Panel = $StoryBanner
@onready var speaker_label: Label = $StoryBanner/SpeakerLabel
@onready var dialogue_label: Label = $StoryBanner/DialogueLabel

var p0_atk_slots: Array[BoardSlot] = []
var p0_def_slots: Array[BoardSlot] = []
var p1_atk_slots: Array[BoardSlot] = []
var p1_def_slots: Array[BoardSlot] = []
var is_running_story: bool = false

var preview := TextureRect.new()
var discarding := false
var ai_busy := false

func _strike(start: Vector2,finish: Vector2,amount: int) -> void:
	var beam := Line2D.new()
	beam.z_index = 24
	beam.default_color = Color("ffda8b")
	beam.width = 6
	beam.begin_cap_mode = Line2D.LINE_CAP_ROUND
	beam.end_cap_mode = Line2D.LINE_CAP_ROUND
	add_child(beam)
	beam.points = PackedVector2Array([start,start])
	var trail := beam.create_tween()
	trail.tween_method(func(t:float) -> void:
		beam.points = PackedVector2Array([start.lerp(finish,maxf(0,t*1.6-0.6)),start.lerp(finish,t)])
	,0.0,1.0,0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	trail.tween_callback(beam.queue_free)
	var hit := Label.new()
	hit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hit.z_index = 25
	hit.text = "−%d" % amount if amount else "0"
	hit.add_theme_color_override("font_color",Color("ffdb8f"))
	hit.add_theme_color_override("font_outline_color",Color("471113"))
	hit.add_theme_constant_override("outline_size",11)
	hit.add_theme_font_size_override("font_size",52)
	add_child(hit)
	hit.position = finish - hit.get_minimum_size()*0.5
	hit.modulate.a = 0
	var impact := hit.create_tween()
	impact.tween_interval(0.22)
	impact.tween_property(hit,"modulate:a",1.0,0.09)
	impact.parallel().tween_property(hit,"position:y",hit.position.y-42,0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	impact.tween_property(hit,"modulate:a",0.0,0.2)
	impact.tween_callback(hit.queue_free)

func _fly_card(card: CardData,origin: Vector2,slot: BoardSlot) -> void:
	var face := TextureRect.new()
	face.texture = CardDatabase.get_art_texture(card)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.size = Vector2(135,191)
	face.pivot_offset = face.size/2
	face.position = origin - face.pivot_offset
	face.z_index = 22
	add_child(face)
	var fly := face.create_tween()
	fly.tween_property(face,"position",slot.get_global_rect().get_center()-face.pivot_offset,0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	fly.parallel().tween_property(face,"scale",Vector2.ONE*0.75,0.36)
	fly.tween_property(face,"modulate:a",0.0,0.17)
	fly.tween_callback(face.queue_free)


var details := RichTextLabel.new()
var activation_panel := VBoxContainer.new()
var inspected_card: CardData
var inspected_zone := ""
var inspected_owner_id := 0

func _preview(c: CardData, owner_id: int = 0) -> void:
	if game_state.print_mode and c:
		inspected_card = c
		inspected_owner_id = owner_id
		preview.texture = CardDatabase.get_art_texture(c)
		$SidePanel/PanelTitle.text = "%s    ·    %s%s" % [c.id,c.card_name,("    /    "+_zone_label(inspected_zone)) if not inspected_zone.is_empty() else ""]
		details.clear()
		for line: String in [_card_header(c),"  ◆  ".join(c.subtypes),c.effect_text]:
			if not line.is_empty():
				details.add_text(line+"\n")
		if not c.flavor_text.is_empty():
			details.push_color(Color("ebcd93"))
			details.add_text(c.flavor_text)
			details.pop()
		details.scroll_to_line(0)
		preview.show()
		preview.modulate = Color.WHITE
		btn_draw_card.disabled = preview.texture == null
		details.show()
		log_text.hide()
		activation_panel.show()
		preview.tooltip_text = c.id + " " + PrintDuel.support(c)
		_refresh_inspector_actions(c,inspected_zone,inspected_owner_id)

func _card_header(card: CardData) -> String:
	var kind: String = "卡牌"
	match card.card_type:
		Enums.CardType.BATTLE_SPIRIT: kind = "战魂"
		Enums.CardType.VEHICLE: kind = "载具"
		Enums.CardType.SPELL: kind = "魔法"
		Enums.CardType.CONTINUOUS_SPELL: kind = "持续魔法"
		Enums.CardType.FORMATION: kind = "阵型"
		Enums.CardType.MANA_STONE: kind = "法力石"
	var stats := ""
	if card.card_type in [Enums.CardType.BATTLE_SPIRIT,Enums.CardType.VEHICLE]:
		stats = "  ·  攻 %d / 防 %d" % [card.attack_power,card.defense_power]
	var traits := " / ".join(card.subtypes)
	return "%s  ·  %s%s%s" % [kind,_format_card_threshold_requirement(card),stats,"  ·  "+traits if not traits.is_empty() else ""]

func _zone_label(zone: String) -> String:
	match zone:
		"hand": return "手牌"
		"field": return "战场"
		"graveyard": return "墓地"
		"removed": return "移出游戏"
		_: return zone

func _hide_inspector() -> void:
	inspected_card = null
	inspected_zone = ""
	inspected_owner_id = 0
	preview.hide()
	if game_state and game_state.print_mode:
		btn_draw_card.disabled = true
	details.hide()
	activation_panel.hide()
	log_text.show()
	$SidePanel/PanelTitle.text = "对战记录"

func _zone_activation_options(card: CardData, zone: String, owner_id: int = 0) -> Dictionary:
	if not game_state or not game_state.print_mode or owner_id != 0 or discarding or card == null:
		return {}
	return PrintDuel.zone_activation_options(game_state,owner_id,card,zone)

func _pile_zone_key(title: String) -> String:
	match title:
		"墓地": return "graveyard"
		"移出游戏": return "removed"
		_: return ""

func _add_inspector_action(label: String, action: Callable) -> void:
	var button := Button.new()
	button.text = label
	button.custom_minimum_size.y = 48
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	activation_panel.add_child(button)
	button.pressed.connect(func() -> void: action.call())

func _refresh_inspector_actions(card: CardData, zone: String, owner_id: int = 0) -> void:
	for child: Node in activation_panel.get_children():
		activation_panel.remove_child(child)
		child.queue_free()
	var options := _zone_activation_options(card,zone,owner_id)
	var can_offer_hand_action := zone == "hand" and owner_id == 0 and selected_hand_card and selected_hand_card.card_data == card
	var status_text := ""
	if zone == "field" and card.id.begins_with("S12-") and owner_id >= 0 and owner_id <= 1:
		for unit:UnitInstance in game_state.boards[owner_id].get_attack_units()+game_state.boards[owner_id].get_guard_units():
			if unit.card_data == card:
				status_text = S12.status_text(game_state,unit)
				break
	if options.is_empty() and not can_offer_hand_action and status_text.is_empty():
		activation_panel.hide()
		return
	activation_panel.show()
	if not status_text.is_empty():
		var status := Label.new()
		status.text = status_text
		status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		status.add_theme_color_override("font_color",Color("8de2ae"))
		status.add_theme_font_size_override("font_size",15)
		activation_panel.add_child(status)
	if not options.is_empty():
		var caption := Label.new()
		caption.text = "可起动效果"
		caption.add_theme_color_override("font_color",Color("e8c27d"))
		caption.add_theme_font_size_override("font_size",17)
		activation_panel.add_child(caption)
	if zone == "hand" and selected_hand_card and selected_hand_card.card_data == card:
		var shifts := Shift.choices(game_state,0,card)
		if not shifts.is_empty():
			_add_inspector_action("变幻  ·  选择场上同名单位",Callable(self,"_on_direct_attack_pressed"))
		elif PrintDuel.has_menu(card):
			_add_inspector_action("卡面效果  ·  施放/起动",Callable(self,"_on_direct_attack_pressed"))
		elif card.card_type == Enums.CardType.SPELL:
			var spell_choices := PrintDuel.player_choices(game_state,0,card,null)
			if not spell_choices.is_empty():
				_add_inspector_action("施放魔法  ·  选择目标",func() -> void: _choose_effect(card,spell_choices,true,Callable(),false,null,false,true,0,"hand"))
			elif card.id == PrintDuel.FIRE and PrintDuel.Spells.legal(game_state,0,card):
				_add_inspector_action("施放魔法",Callable(self,"_cast_selected").bind(null))
	if options.is_empty():
		return
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	activation_panel.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",5)
	scroll.add_child(list)
	for option: Variant in options.keys():
		var button := Button.new()
		button.text = str(option)
		button.custom_minimum_size.y = 48
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_child(button)
		button.pressed.connect(func() -> void:
			if effect_choice_open: return
			var preserve_details := inspected_card == card
			var chain_action := zone != "hand" and card.id != "S12-C01"
			if chain_action:
				_queue_chain_callable(card,str(option),options[option],0,zone,preserve_details)
				return
			var follow: Dictionary = PrintDuel.resolve(options[option])
			_add_log(card.card_name + " · " + str(option))
			_clear_attack_selection_for_effect()
			_resolve_zone_action_followup(card,follow,preserve_details)
		)

func _restore_inspector(card: CardData, owner_id: int, fallback_zone: String) -> void:
	if card == null:
		return
	# A hand action can move its source card onto the field. Keep the detail view
	# attached to the card's new zone so its field activations remain available.
	var board := game_state.boards[owner_id]
	for unit: UnitInstance in board.get_attack_units() + board.get_guard_units():
		if unit.card_data == card:
			inspected_zone = "field"
			_preview(card,owner_id)
			return
	if card in game_state.hand[owner_id]:
		inspected_zone = "hand"
	elif card in game_state.graveyard[owner_id]:
		inspected_zone = "graveyard"
	elif card in game_state.removed[owner_id]:
		inspected_zone = "removed"
	else:
		inspected_zone = fallback_zone
	_preview(card,owner_id)

func _resolve_zone_action_followup(card:CardData,follow:Dictionary,preserve_inspector:bool = false) -> void:
	var restore_zone := inspected_zone
	var restore_owner := inspected_owner_id
	if not follow.is_empty():
		_choose_effect(card,follow,not card.id.begins_with("S12-"),Callable(),false,null,preserve_inspector)
		return
	if not game_state.pending_unit_damage_triggers.is_empty():
		var damage_options := PrintDuel.damage_trigger_options(game_state,0)
		if not damage_options.is_empty():
			_choose_effect(card,damage_options,false,Callable(),false,null,preserve_inspector)
			return
	if not game_state.pending_leave_triggers.is_empty():
		_finish_effect_choice.call_deferred(card,Callable(),false,null,preserve_inspector)
		return
	_refresh_ui()
	if preserve_inspector:
		_restore_inspector(card,restore_owner,restore_zone)

func _clear_attack_selection_for_effect() -> void:
	selected_attacker_slot = null
	attack_drag_source = null
	attack_drag_started = false
	if is_instance_valid(attack_drag_line):
		attack_drag_line.queue_free()
		attack_drag_line = null
	_clear_slot_highlights()
	btn_direct_attack.visible = false
	_sync_player_attack_target()

@onready var foundations: Array[Label] = [p0_formation_label,p1_formation_label]

@onready var hand_hint: Label = $BottomBar/HandHint

const FIELD_ART := ["M1-144", "M1-145", "M1-146"]
var field_samples: Array[int] = [-1, -1]
@onready var arena_mat: Control = $Background

func _cycle_field(side: int) -> void:
	var active := game_state.boards[side].formation_slot
	if active:
		inspected_zone = "field"
		_preview(active,side)
		return
	field_samples[side] += 1
	if field_samples[side] >= FIELD_ART.size():
		field_samples[side] = -1
	_refresh_wing_panels()

var pile_buttons: Array[Button] = []
const PILES := ["墓地","移出游戏","副卡组"]
@onready var battlefield: Control = $MainBattlefield

func _tilt(enabled: bool) -> void:
	battlefield.pivot_offset = battlefield.size * 0.5
	var factor := cos(PI/4) if enabled else 1.0
	battlefield.scale.y = factor
	# Narrow the distant ranks while keeping each hit target in its own Control.
	var ranks := [p1_defense_row,p1_attack_row,p0_attack_row,p0_defense_row]
	for i in ranks.size():
		var row: Control = ranks[i]
		row.pivot_offset = row.size * 0.5
		row.scale.x = 0.79 + i*0.07 if enabled else 1.0
	arena_mat.projection = factor
	arena_mat.queue_redraw()

func _fan_hand() -> void:
	var cards := hand_container.get_children().filter(func(node: Node) -> bool: return not node.is_queued_for_deletion())
	var count := cards.size()
	if count == 0:
		return
	var arc := Curve2D.new()
	arc.add_point(Vector2(0,13),Vector2.ZERO,Vector2(320,-26))
	arc.add_point(Vector2(960,13),Vector2(-320,-26))
	for i in count:
		var t := (i+0.5)/count
		var card: CardView = cards[i]
		card.rotation_degrees = (t-0.5)*8.0
		card.position.y += arc.sample_baked(arc.get_baked_length()*t).y

func _build_hud() -> void:
	if not pile_buttons.is_empty(): return
	for zone_label: Label in [p0_mana_panel_label,p1_mana_panel_label,p0_magic_panel_label,p1_magic_panel_label]:
		var wash := StyleBoxFlat.new()
		wash.bg_color = Color("07172544")
		wash.border_color = Color("d7bc773e")
		wash.border_width_bottom = 1
		zone_label.get_parent().add_theme_stylebox_override("panel",wash)
	hand_container.sort_children.connect(_fan_hand)
	var home := Button.new()
	home.text = "主菜单"
	home.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/Home.tscn"))
	$TopBar/TurnInfo.add_child(home)
	var angle := Button.new()
	angle.text = "45°"
	angle.toggle_mode = true
	angle.toggled.connect(_tilt)
	angle.tooltip_text = "平铺 / 45° 俯视"
	$BottomBar.add_child(angle)
	for p in 2:
		var grave: Label = [p0_grave_panel_label,p1_grave_panel_label][p]
		grave.hide()
		var row := HBoxContainer.new()
		grave.get_parent().add_child(row)
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.anchor_top = 0.15
		row.anchor_bottom = 0.85
		grave.get_parent().add_theme_stylebox_override("panel",StyleBoxEmpty.new())
		for k in 3:
			var icon := preload("res://scenes/PileButton.gd").new()
			icon.kind = k
			icon.tooltip_text = PILES[k]
			icon.accessibility_name = PILES[k]
			icon.tooltip_text = PILES[k] + " · 点按查看卡牌"
			icon.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			icon.pressed.connect(_show_pile.bind(p,false,PILES[k]))
			if k == 2:
				icon.modulate = Color(0.78,0.78,0.78,0.62)
			var tally := Label.new()
			icon.add_child(tally)
			tally.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			tally.anchor_top = 0.61
			tally.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tally.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			tally.add_theme_font_size_override("font_size",20)
			tally.add_theme_color_override("font_color",Color("e7ddd0"))
			tally.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(icon)
			pile_buttons.append(icon)
		var label := foundations[p]
		label.offset_left = 94
		label.get_parent().add_theme_stylebox_override("panel",StyleBoxEmpty.new())
		var field_button := Button.new()
		field_button.name = "FieldPreview"
		field_button.flat = true
		field_button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		field_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		field_button.pressed.connect(_cycle_field.bind(p))
		label.add_child(field_button)
		for i in 3:
			var back := TextureRect.new()
			back.texture = preload("res://assets/ui/back.png")
			back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			back.mouse_filter = Control.MOUSE_FILTER_IGNORE
			label.get_parent().add_child(back)
			back.position = Vector2(25-i*4,29-i*4)
			back.size = Vector2(72,101)
			back.modulate = Color.WHITE if i==2 else Color("b5a994")
	ai_opponent_toggle.toggled.connect(func(enabled: bool) -> void:
		if game_state and game_state.print_mode and not game_state.is_game_over:
			phase_label.text = "实卡" if enabled else "练习"
	)
	ai_opponent_toggle.add_theme_font_size_override("font_size",18)
	log_text.add_theme_constant_override("line_separation",4)

func _ready() -> void:
	_build_hud()
	if not preview.get_parent(): $SidePanel.add_child(preview)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	preview.offset_top = 44
	preview.offset_bottom = 490
	if not details.get_parent():
		$SidePanel.add_child(details)
		details.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
		details.offset_left = 16
		details.offset_right = -16
		details.offset_top = 500
		details.offset_bottom = 640
		details.add_theme_font_size_override("normal_font_size",21)
		details.add_theme_color_override("default_color",Color("ffdda1"))
		var inset := StyleBoxFlat.new()
		inset.bg_color = Color("102233")
		inset.set_content_margin_all(10)
		inset.border_color = Color("ac8951")
		inset.border_width_top = 2
		details.add_theme_stylebox_override("normal",inset)
	activation_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	activation_panel.offset_left = 14
	activation_panel.offset_right = -14
	activation_panel.offset_top = 650
	activation_panel.offset_bottom = -14
	activation_panel.add_theme_constant_override("separation",5)
	if not activation_panel.get_parent(): $SidePanel.add_child(activation_panel)
	activation_panel.hide()
	preview.hide()
	details.hide()
	_init_board_slots()
	_init_new_game()
	_wire_buttons()
	btn_charge_mana.text = "起动技能" if game_state.print_mode else "额外充能"
	btn_charge_mana.tooltip_text = "选中己方场上单位后起动其技能" if game_state.print_mode else "从额外卡组充能一张法力石"
	p1_hp_label.mouse_filter = Control.MOUSE_FILTER_STOP
	p1_hp_label.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	p1_hp_label.tooltip_text = "选中己方单位后点击这里，或把单位拖到这里，直接攻击玩家"
	if not p1_hp_label.gui_input.is_connected(_on_player_target_input):
		p1_hp_label.gui_input.connect(_on_player_target_input)
	if not player_attack_target.pressed.is_connected(_on_direct_attack_pressed):
		player_attack_target.pressed.connect(_on_direct_attack_pressed)
	player_attack_target.tooltip_text = "选中己方单位后，点击或拖到这里攻击对方玩家；敌方护卫会按规则拦截"
	_sync_player_attack_target()
	if game_state.print_mode:
		_bind_pile(p0_mana_panel_label,0,true)
		_bind_pile(p1_mana_panel_label,1,true)


func _init_board_slots() -> void:
	p1_def_slots.clear()
	p1_atk_slots.clear()
	p0_atk_slots.clear()
	p0_def_slots.clear()
	
	# 绑定 P1 槽位
	for i in range(3):
		var slot: BoardSlot = p1_defense_row.get_child(i) as BoardSlot
		slot.zone_type = Enums.ZoneType.DEFENSE_ZONE
		slot.slot_index = i
		slot.slot_owner_id = 1
		if not slot.slot_clicked.is_connected(_on_slot_clicked):
			slot.slot_clicked.connect(_on_slot_clicked)
		p1_def_slots.append(slot)
		
		var atk_slot: BoardSlot = p1_attack_row.get_child(i) as BoardSlot
		atk_slot.zone_type = Enums.ZoneType.ATTACK_ZONE
		atk_slot.slot_index = i
		atk_slot.slot_owner_id = 1
		if not atk_slot.slot_clicked.is_connected(_on_slot_clicked):
			atk_slot.slot_clicked.connect(_on_slot_clicked)
		p1_atk_slots.append(atk_slot)
	
	# 绑定 P0 槽位
	for i in range(3):
		var atk_slot: BoardSlot = p0_attack_row.get_child(i) as BoardSlot
		atk_slot.zone_type = Enums.ZoneType.ATTACK_ZONE
		atk_slot.slot_index = i
		atk_slot.slot_owner_id = 0
		if not atk_slot.slot_clicked.is_connected(_on_slot_clicked):
			atk_slot.slot_clicked.connect(_on_slot_clicked)
		p0_atk_slots.append(atk_slot)
		
		var def_slot: BoardSlot = p0_defense_row.get_child(i) as BoardSlot
		def_slot.zone_type = Enums.ZoneType.DEFENSE_ZONE
		def_slot.slot_index = i
		def_slot.slot_owner_id = 0
		if not def_slot.slot_clicked.is_connected(_on_slot_clicked):
			def_slot.slot_clicked.connect(_on_slot_clicked)
		p0_def_slots.append(def_slot)

func _init_new_game() -> void:
	discarding = false
	CardDatabase.initialize()
	field_samples.fill(-1)
	arena_mat.spotlight(null)
	game_state = GameState.new()
	details.hide()
	
	# 检查玩家是否在卡组构筑器指定了出战卡组
	var active_deck_info: Dictionary = DeckManager.load_deck_from_file("__active_duel_deck__")
	var saved: bool = active_deck_info.success and DeckManager.validate_deck(active_deck_info.main,active_deck_info.extra).is_legal
	if not is_running_story and (not saved or CardData.is_print_id(str(active_deck_info.main[0]))):
		var ids: Array = active_deck_info.main if saved else DeckManager.get_preset_decks()["M1 · 赤炎"].main
		var rival := PrintDuel.start(game_state,ids)
		for id: String in (active_deck_info.extra if saved else DeckManager.get_preset_decks()["M1 · 赤炎"].extra):
			game_state.extra_deck[0].append(CardDatabase.get_card(id))
		btn_charge_mana.text = "起动技能"
		btn_draw_card.text = "查看大图"
		btn_story_demo.text = "重新开局"
		ai_opponent_toggle.button_pressed = get_tree().get_meta("auto_rival",true) if is_inside_tree() else true
		details.show()
		log_text.offset_top = 657
		_add_log("实卡练习 · 对手 " + rival)
		if not ai_opponent_toggle.button_pressed:
			_add_log("单机练习 · 对手回合按 AI 代打，或按结束回合让对手跳过行动。")
		_add_log("先选手牌充为魂石，再点空位部署。仅结算选牌提示列出的效果。")
		_preview(game_state.hand[0][0])
		_refresh_ui()
		return
	if saved and not is_running_story:
		_add_log("[color=cyan]🎴 成功挂载自定义构筑卡组: 【%s】 (主卡: %d 张 / 额外: %d 张)[/color]" % [
			active_deck_info.deck_name, active_deck_info.main.size(), active_deck_info.extra.size()
		])
		for id_v in active_deck_info.main:
			var c: CardData = CardDatabase.get_card(str(id_v))
			if c != null: game_state.deck[0].append(c)
		for id_v in active_deck_info.extra:
			var c: CardData = CardDatabase.get_card(str(id_v))
			if c != null: game_state.extra_deck[0].append(c)
		game_state.deck[0].shuffle()
	else:
		# 默认使用鬼莲破阵预设卡组
		var presets: Dictionary = DeckManager.get_preset_decks()
		var rebel_p: Dictionary = presets["鬼莲破阵战团"]
		for id_v in rebel_p.main:
			var c: CardData = CardDatabase.get_card(str(id_v))
			if c != null: game_state.deck[0].append(c)
		for id_v in rebel_p.extra:
			var c: CardData = CardDatabase.get_card(str(id_v))
			if c != null: game_state.extra_deck[0].append(c)
		game_state.deck[0].shuffle()
	
	# 对手 P1 配置坏灭血战霸权预设卡组
	var all_presets: Dictionary = DeckManager.get_preset_decks()
	var ruin_p: Dictionary = all_presets["坏灭血战霸权"]
	for id_v in ruin_p.main:
		var c: CardData = CardDatabase.get_card(str(id_v))
		if c != null: game_state.deck[1].append(c)
	for id_v in ruin_p.extra:
		var c: CardData = CardDatabase.get_card(str(id_v))
		if c != null: game_state.extra_deck[1].append(c)
	game_state.deck[1].shuffle()
	
	# 初始各抽 5 张手牌
	for p in range(2):
		for i in range(5):
			game_state.draw_card(p)
	
	# P0 预设 2 张火法力石，P1 预设 2 张地法力石 (便于首回合演示试刀)
	game_state.mana_zone[0] = [Enums.Element.FIRE, Enums.Element.FIRE]
	game_state.mana_zone[1] = [Enums.Element.EARTH, Enums.Element.EARTH]
	
	# P1 预设防守区放置 1 个单位 (钢多，展示护卫屏障机制)
	var gando_card: CardData = CardDatabase.get_card("EL-G1-BS-003")
	var gando_unit := UnitInstance.new(gando_card, 1, 1, Enums.ZoneType.DEFENSE_ZONE)
	game_state.boards[1].place_unit(gando_unit, Enums.ZoneType.DEFENSE_ZONE, 1)
	p1_def_slots[1].set_unit(gando_unit)
	
	_add_log("[color=yellow]=== 《永恒之轮》数字化对决开始！===[/color]")
	_add_log("双方初始生命值: 30 点 | 对手防守区已部署【鬼王·钢多】护卫屏障")
	game_state.start_turn()
	_refresh_ui()

func _wire_buttons() -> void:
	if not btn_charge_mana.pressed.is_connected(_on_charge_mana_pressed):
		btn_charge_mana.pressed.connect(_on_charge_mana_pressed)
	if not btn_hand_to_mana.pressed.is_connected(_on_hand_to_mana_pressed):
		btn_hand_to_mana.pressed.connect(_on_hand_to_mana_pressed)
	if not btn_draw_card.pressed.is_connected(_on_draw_card_pressed):
		btn_draw_card.pressed.connect(_on_draw_card_pressed)
	if not btn_direct_attack.pressed.is_connected(_on_direct_attack_pressed):
		btn_direct_attack.pressed.connect(_on_direct_attack_pressed)
	if not btn_auto_play.pressed.is_connected(_on_auto_play_pressed):
		btn_auto_play.pressed.connect(_on_auto_play_pressed)
	if not btn_story_demo.pressed.is_connected(_on_story_demo_pressed):
		btn_story_demo.pressed.connect(_on_story_demo_pressed)
	if not btn_end_turn.pressed.is_connected(_on_end_turn_pressed):
		btn_end_turn.pressed.connect(_on_end_turn_pressed)
	if btn_deck_builder != null and not btn_deck_builder.pressed.is_connected(_on_deck_builder_pressed):
		btn_deck_builder.pressed.connect(_on_deck_builder_pressed)

func _on_deck_builder_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/DeckBuilder.tscn")

func _refresh_ui(keep_attacker: UnitInstance = null) -> void:
	selected_hand_card = null
	selected_attacker_slot = null
	_hide_inspector()
	btn_charge_mana.text = "起动技能" if game_state.print_mode else "额外充能"
	btn_charge_mana.tooltip_text = "选中己方场上单位后起动其技能" if game_state.print_mode else "从额外卡组充能一张法力石"
	btn_end_turn.text = "跳过对手" if game_state.print_mode and game_state.active_player_id == 1 and not ai_opponent_toggle.button_pressed else "结束回合"
	hand_hint.text = "手牌  %d    /    牌库  %d" % [game_state.hand[0].size(),game_state.deck[0].size()]
	p0_hp_label.text = "己方  ·  生命 %d / 30" % game_state.player_hp[0]
	p1_hp_label.text = "对手  ·  生命 %d / 30" % game_state.player_hp[1]
	
	p0_mana_label.text = "法力石  %d" % game_state.mana_zone[0].size()
	p1_mana_label.text = "法力石  %d" % game_state.mana_zone[1].size()
	
	turn_label.text = "回合 %d (%s)" % [game_state.current_turn, "己方行动" if game_state.active_player_id == 0 else "对手行动"]
	phase_label.text = "行动阶段"
	if game_state.print_mode:
		phase_label.text = "实卡" if ai_opponent_toggle.button_pressed else "练习"
		if game_state.is_game_over:
			phase_label.text = "胜利" if game_state.winner_id == 0 else "战败"
			_add_log(phase_label.text + " · " + game_state.game_over_reason)
	
	# 刷新手牌
	for child in hand_container.get_children():
		child.queue_free()
	
	for card in game_state.hand[0]:
		var card_view: CardView = CardViewScene.instantiate()
		hand_container.add_child(card_view)
		card_view.setup_card(card)
		card_view.drag_layer = drag_overlay
		card_view.card_pressed.connect(_on_hand_card_selected)
		card_view.card_dropped.connect(_on_hand_card_dropped)
	
	# 刷新棋盘槽位与护卫高亮
	for i in range(3):
		for slot: BoardSlot in [p0_atk_slots[i],p0_def_slots[i]]:
			var u: UnitInstance = game_state.boards[0].attack_slots[i] if slot == p0_atk_slots[i] else game_state.boards[0].defense_slots[i]
			var check := ActionValidator.can_declare_attack(game_state,u,Enums.TargetType.PLAYER,0)
			slot.ready_to_attack = check in [Enums.ActionResult.SUCCESS,Enums.ActionResult.FAIL_GUARD_BLOCKED]
		p0_atk_slots[i].set_unit(game_state.boards[0].attack_slots[i])
		p0_def_slots[i].set_unit(game_state.boards[0].defense_slots[i])
		p1_atk_slots[i].set_unit(game_state.boards[1].attack_slots[i])
		p1_def_slots[i].set_unit(game_state.boards[1].defense_slots[i])
	
	# 刷新两翼专属区域（法力区/阵型区/魔法区/墓地额外）
	_refresh_wing_panels()
	
	_update_guard_highlights()
	_sync_player_attack_target()
	if keep_attacker:
		for candidate: BoardSlot in p0_atk_slots + p0_def_slots:
			if candidate.occupying_unit == keep_attacker:
				selected_attacker_slot = candidate
				break
	if selected_attacker_slot and selected_attacker_slot.occupying_unit:
		_highlight_valid_attack_targets()

func _refresh_wing_panels() -> void:
	# 1. 法力区各属性统计
	var p0_mana_summary: String = _format_mana_summary(game_state.mana_zone[0])
	var p1_mana_summary: String = _format_mana_summary(game_state.mana_zone[1])
	if p0_mana_panel_label != null:
		p0_mana_panel_label.text = "◇  %d  ·  %s" % [game_state.mana_zone[0].size(), p0_mana_summary]
	if p1_mana_panel_label != null:
		p1_mana_panel_label.text = "◇  %d  ·  %s" % [game_state.mana_zone[1].size(), p1_mana_summary]
	
	# 2. 阵型区状态
	if p0_formation_label != null:
		var f0: CardData = game_state.boards[0].formation_slot
		p0_formation_label.text = "己方【阵型区】\n%s" % ("【" + f0.card_name + "】" if f0 != null else "(空置)")
	if p1_formation_label != null:
		var f1: CardData = game_state.boards[1].formation_slot
		p1_formation_label.text = "对手【阵型区】\n%s" % ("【" + f1.card_name + "】" if f1 != null else "(空置)")
	
	# 3. 持续魔法区状态
	if p0_magic_panel_label != null:
		var m0_count: int = 0
		var m0_names := PackedStringArray()
		for m in game_state.boards[0].magic_slots:
			if m != null:
				m0_count += 1
				m0_names.append(m.card_name)
		var m0_summary := " · " + " / ".join(m0_names) if not m0_names.is_empty() else ""
		p0_magic_panel_label.text = "✧  %d / 3%s" % [m0_count,m0_summary]
		p0_magic_panel_label.tooltip_text = "己方持续魔法区 · 在场 %d / 3%s" % [m0_count,m0_summary]
		p0_magic_panel_label.modulate = Color(1,1,1,0.68)
	if p1_magic_panel_label != null:
		var m1_count: int = 0
		var m1_names := PackedStringArray()
		for m in game_state.boards[1].magic_slots:
			if m != null:
				m1_count += 1
				m1_names.append(m.card_name)
		var m1_summary := " · " + " / ".join(m1_names) if not m1_names.is_empty() else ""
		p1_magic_panel_label.text = "✧  %d / 3%s" % [m1_count,m1_summary]
		p1_magic_panel_label.tooltip_text = "对手持续魔法区 · 在场 %d / 3%s" % [m1_count,m1_summary]
		p1_magic_panel_label.modulate = Color(1,1,1,0.68)
	
	for p in foundations.size():
		for k in 3:
			var pile: Array = [game_state.graveyard[p],game_state.removed[p],game_state.extra_deck[p]][k]
			var tally := pile_buttons[p*3+k].get_child(0) as Label
			tally.text = str(pile.size())
		var form := game_state.boards[p].formation_slot
		if form:
			field_samples[p] = -1
		var shown := form
		if not form and field_samples[p] >= 0:
			shown = CardDatabase.get_card(FIELD_ART[field_samples[p]])
		var texture: Texture2D = null
		if shown and shown.id in FIELD_ART:
			texture = CardDatabase.get_art_texture(shown)
		arena_mat.set_field(p, texture)
		var caption := "阵型预览 ›"
		if shown:
			caption = ("" if form else "试看·") + shown.card_name
		foundations[p].text = "牌库  %d\n手牌  %d\n%s" % [game_state.deck[p].size(),game_state.hand[p].size(),caption]
		var button := foundations[p].get_node("FieldPreview") as Button
		button.tooltip_text = "查看场上阵型" if form else "循环试看三张阵型背景，再点恢复。只改变画面。"
	if game_state.print_mode and not game_state.pending_leave_triggers.is_empty() and not effect_choice_open and not leave_trigger_window_open:
		call_deferred("_resolve_leave_trigger_window")

func _format_mana_summary(mana_arr: Array) -> String:
	if mana_arr.is_empty():
		return "(空)"
	var counts: Dictionary = {}
	for elem in mana_arr:
		var e: int = elem as int
		counts[e] = counts.get(e, 0) + 1
	var parts: Array[String] = []
	for e in counts:
		var name: String = "黑"
		match e:
			Enums.Element.FIRE: name = "红"
			Enums.Element.WATER: name = "蓝"
			Enums.Element.WIND: name = "绿"
			Enums.Element.EARTH: name = "黄"
			Enums.Element.LIGHT: name = "白"
			Enums.Element.DARK: name = "紫"
			Enums.Element.NEUTRAL: name = "黑"
		parts.append("%s:%d" % [name, counts[e]])
	return "[ " + " ".join(parts) + " ]"

func _get_element_name(elem: Enums.Element) -> String:
	match elem:
		Enums.Element.FIRE: return "火(红)"
		Enums.Element.WATER: return "水(蓝)"
		Enums.Element.WIND: return "风(绿)"
		Enums.Element.EARTH: return "地(黄)"
		Enums.Element.LIGHT: return "光(白)"
		Enums.Element.DARK: return "暗(紫)"
		_: return "无(黑)"

func _format_card_threshold_requirement(card: CardData) -> String:
	if card.variable_cost: return "X"
	if card.total_cost <= 0:
		return "0 费"
	var parts: Array[String] = []
	var specific_total: int = 0
	for elem_key in card.element_cost:
		var elem: int = elem_key as int
		var count: int = card.element_cost[elem_key]
		specific_total += count
		parts.append("%d%s" % [count, _get_element_name(elem as Enums.Element)])
	var neutral: int = card.total_cost - specific_total
	if neutral > 0:
		parts.append("%d黑(任意)" % neutral)
	return "[" + " + ".join(parts) + " / 共需%d张]" % card.total_cost

func _explain_missing_mana(card: CardData, mana_zone: Array) -> String:
	var counts: Dictionary = {}
	for elem in mana_zone:
		var e: int = elem as int
		counts[e] = counts.get(e, 0) + 1
	
	var missing: Array[String] = []
	if mana_zone.size() < card.total_cost:
		missing.append("总法力还缺 %d 张" % (card.total_cost - mana_zone.size()))
	
	for req_key in card.element_cost:
		var req_elem: int = req_key as int
		var req_num: int = card.element_cost[req_key]
		var current_have: int = counts.get(req_elem, 0)
		if current_have < req_num:
			missing.append("缺失 %d 张【%s】属性魂石" % [req_num - current_have, _get_element_name(req_elem as Enums.Element)])
	
	return "；".join(missing)

func _update_guard_highlights() -> void:
	var p1_has_guard: bool = game_state.boards[1].has_guard_units()
	for slot in p1_def_slots:
		if slot.occupying_unit != null:
			slot.update_visuals("GUARD_ACTIVE")
		else:
			slot.update_visuals("NORMAL")
	
	btn_direct_attack.visible = (not p1_has_guard and selected_attacker_slot != null)
	_sync_player_attack_target()

func _sync_player_attack_target() -> void:
	if not is_instance_valid(player_attack_target) or not game_state:
		return
	var ready := false
	if selected_attacker_slot and selected_attacker_slot.occupying_unit:
		var check := CombatResolver.preview_attack(game_state,selected_attacker_slot.occupying_unit,Enums.TargetType.PLAYER,0)
		ready = check.success
	player_attack_target.disabled = not ready
	if ready:
		var forecast := CombatResolver.preview_attack(game_state,selected_attacker_slot.occupying_unit,Enums.TargetType.PLAYER,0)
		player_attack_target.text = "直击 · %d" % forecast.damage_dealt
	else:
		player_attack_target.text = "玩家直击"
	player_attack_target.modulate = Color("ffb56d") if ready else Color("9ca8b1")

func _on_charge_mana_pressed() -> void:
	if game_state.print_mode:
		if selected_hand_card and selected_hand_card.card_data:
			var hand_card := selected_hand_card.card_data
			var hand_options := PrintDuel.zone_activation_options(game_state,0,hand_card,"hand")
			if not hand_options.is_empty():
				var preserve_details := inspected_card == hand_card
				_clear_attack_selection_for_effect()
				_choose_effect(hand_card,hand_options,true,Callable(),false,null,preserve_details,false,0,"hand")
				return
			if hand_card.card_type in [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL] or PrintDuel.has_menu(hand_card):
				var spell_options := PrintDuel.player_choices(game_state,0,hand_card,null)
				if not spell_options.is_empty():
					_choose_effect(hand_card,spell_options,true,Callable(),false,null,false,true,0,"hand")
				elif hand_card.id == PrintDuel.FIRE and PrintDuel.Spells.legal(game_state,0,hand_card):
					_cast_selected(null)
				else:
					_add_log("这张手牌当前没有合法的施放目标或起动选项")
				return
			_add_log("这张手牌当前没有可起动效果")
			return
		var unit: UnitInstance = selected_attacker_slot.occupying_unit if selected_attacker_slot else null
		if unit == null:
			_add_log("先选中己方场上一张卡牌，再起动它的效果")
			return
		var choices := PrintDuel.activation_options(game_state,unit)
		var preserve_details := inspected_card == unit.card_data
		var previous_zone := inspected_zone
		var previous_owner := inspected_owner_id
		_clear_attack_selection_for_effect()
		if not choices.is_empty():
			_choose_effect(unit.card_data,choices,true,Callable(),false,null,preserve_details,true,0,"field")
			return
		_add_log(PrintDuel.activate(game_state,unit))
		_refresh_ui()
		if preserve_details:
			_restore_inspector(unit.card_data,previous_owner,previous_zone)
		return
	if game_state.place_mana(0, Enums.Element.FIRE):
		_add_log("[color=orange]己方从额外卡组充能 1 张【赤炎法力石】进入法力区 (当前 %d 张)[/color]" % game_state.mana_zone[0].size())
		_refresh_ui()
	else:
		_add_log("[color=red]每回合限充能 1 张法力石！[/color]")

func _on_hand_to_mana_pressed() -> void:
	if game_state.has_placed_mana_this_turn:
		_add_log("[color=red]每回合限充能 1 张法力石！[/color]")
		return
	
	if selected_hand_card == null or selected_hand_card.card_data == null:
		_add_log("[color=yellow]请先在手牌中选中要作为魂石充能的卡牌！[/color]")
		return
	
	var card_to_charge: CardData = selected_hand_card.card_data
	if game_state.place_card_as_mana(0, card_to_charge):
		var elem_name: String = _get_element_name(card_to_charge.primary_element)
		_add_log("[color=orange]⚡ [魂石充能] 成功将手牌【%s】作为【%s属性魂石】垫入法力区！[/color]" % [
			card_to_charge.card_name, elem_name
		])
		selected_hand_card = null
		_clear_slot_highlights()
		_refresh_ui()

func _on_draw_card_pressed() -> void:
	if game_state.print_mode:
		if preview.texture == null:
			_add_log("先点选一张卡牌，再查看大图")
			return
		var panel := Button.new()
		add_child(panel)
		panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		panel.icon = preview.texture
		panel.expand_icon = true
		panel.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		panel.pressed.connect(panel.queue_free)
		return
	var drawn: CardData = game_state.draw_card(0)
	if drawn != null:
		_add_log("己方抽牌: 【%s】" % drawn.card_name)
		_refresh_ui()
	else:
		_add_log("[color=red]牌库已空！[/color]")

func _on_hand_card_selected(card_view: CardView) -> void:
	if game_state.print_mode:
		btn_charge_mana.text = "施放 / 起动"
		btn_charge_mana.tooltip_text = "对选中的手牌起动、施放或进入目标选择"
		inspected_zone = "hand"
		_preview(card_view.card_data,0)
		if discarding:
			game_state.discard_card(0,card_view.card_data)
			discarding = game_state.hand[0].size() > 7
			_refresh_ui()
			await _resolve_leave_trigger_window()
			if not discarding: _on_end_turn_pressed()
			return
		if game_state.active_player_id != 0 or game_state.is_game_over: return
	for child: CardView in hand_container.get_children():
		child.mark_selected(child == card_view)
	selected_hand_card = card_view
	selected_attacker_slot = null
	_clear_slot_highlights()
	_refresh_inspector_actions(card_view.card_data,"hand")
	
	var cost_desc: String = _format_card_threshold_requirement(card_view.card_data)
	_add_log("选中手牌: 【%s】 (门槛需求: %s)" % [card_view.card_data.card_name, cost_desc])
	
	# 提示手牌既可部署，亦可拖入法力区转化为法力石
	if not game_state.has_placed_mana_this_turn:
		_add_log("[color=cyan]💡 提示：亦可将此卡直接拖拽至左翼【法力区】(或点击'手牌充为魂石')，转化为 1 张【%s】属性魂石！[/color]" % _get_element_name(card_view.card_data.primary_element))
	
	# 高亮己方合法的空槽位
	if game_state.print_mode:
		_add_log(PrintDuel.support(card_view.card_data))
		var shifting := not Shift.choices(game_state,0,card_view.card_data).is_empty()
		btn_direct_attack.visible = shifting or PrintDuel.has_menu(card_view.card_data)
		btn_direct_attack.text = "变幻" if shifting else ("施放魔法" if btn_direct_attack.visible else "直接攻击")
		for slot: BoardSlot in p0_atk_slots + p0_def_slots:
			if ActionValidator.can_play_card(game_state,0,card_view.card_data,slot.zone_type,slot.slot_index) == Enums.ActionResult.SUCCESS:
				slot.update_visuals("DROP_VALID")
		return
	if ActionValidator.check_mana_threshold(card_view.card_data, game_state.mana_zone[0]):
		for slot in p0_atk_slots:
			if slot.occupying_unit == null:
				slot.update_visuals("DROP_VALID")
		for slot in p0_def_slots:
			if slot.occupying_unit == null:
				slot.update_visuals("DROP_VALID")
	else:
		var missing_info: String = _explain_missing_mana(card_view.card_data, game_state.mana_zone[0])
		_add_log("[color=red]属性法力门槛不足！(%s)[/color]" % missing_info)

func _on_hand_card_dropped(card_view: CardView, drop_pos: Vector2) -> void:
	if discarding or game_state.is_game_over or game_state.active_player_id != 0:
		card_view.return_home()
		return
	# 核心机制 1: 拖拽到己方法力区转化为法力石
	if p0_mana_panel != null and p0_mana_panel.get_global_rect().has_point(drop_pos):
		if game_state.has_placed_mana_this_turn:
			_add_log("[color=red]每回合限充能 1 张法力石！[/color]")
		else:
			var card_to_charge: CardData = card_view.card_data
			if game_state.place_card_as_mana(0, card_to_charge):
				var elem_name: String = _get_element_name(card_to_charge.primary_element)
				_add_log("[color=orange]⚡ [法力充能] 将手牌【%s】转化为【%s属性法力石】置入法力区！[/color]" % [
					card_to_charge.card_name, elem_name
				])
				selected_hand_card = null
				_clear_slot_highlights()
				_refresh_ui()
				return
	
	# 核心机制 2: 拖拽到战场单位槽位
	var target_slot: BoardSlot = null
	
	# 检查释放位置落在哪个己方有效槽位
	var candidate_slots: Array[BoardSlot] = []
	candidate_slots.append_array(p0_atk_slots)
	candidate_slots.append_array(p0_def_slots)
	
	for slot in candidate_slots:
		if slot.get_global_rect().has_point(drop_pos):
			target_slot = slot
			break
	
	if target_slot != null and target_slot.occupying_unit == null:
		var result: Enums.ActionResult = ActionValidator.can_play_card(
			game_state, 0, card_view.card_data, target_slot.zone_type, target_slot.slot_index
		)
		if result == Enums.ActionResult.SUCCESS:
			_deploy_card_to_slot(card_view.card_data, target_slot)
			return
		elif result == Enums.ActionResult.FAIL_LIMIT_REACHED:
			_add_log("[color=red]每回合手牌限部署 1 张战魂！[/color]")
		elif result == Enums.ActionResult.FAIL_MANA_INSUFFICIENT:
			_add_log("[color=red]法力门槛不足，无法打出！[/color]")
		else:
			_add_log("[color=red]目标槽位不可用 (错误码: %d)[/color]" % result)
	
	# 未命中或不合法则平滑弹回原位
	card_view.return_home()
	_clear_slot_highlights()
	selected_hand_card = null

func _on_slot_clicked(slot: BoardSlot) -> void:
	if game_state.print_mode:
		btn_charge_mana.text = "起动技能"
		btn_charge_mana.tooltip_text = "选中己方场上单位后起动其技能"
		if slot.occupying_unit:
			inspected_zone = "field"
			_preview(slot.occupying_unit.card_data,slot.slot_owner_id)
			arena_mat.spotlight(preview.texture)
		if discarding or game_state.active_player_id != 0 or game_state.is_game_over: return
		if selected_hand_card and selected_hand_card.card_data.id in PrintDuel.SPELLS and slot.occupying_unit:
			_cast_selected(slot.occupying_unit)
			return
		btn_direct_attack.text = "直接攻击"
	# 场景 1: 从手牌部署单位到己方空槽位
	if selected_hand_card != null and slot.slot_owner_id == 0 and slot.occupying_unit == null:
		_deploy_card_to_slot(selected_hand_card.card_data, slot)
		return
	
	# 场景 2: 选定己方攻击区单位发起攻击
	if slot.slot_owner_id == 0 and (game_state.print_mode or slot.zone_type == Enums.ZoneType.ATTACK_ZONE) and slot.occupying_unit != null:
		selected_hand_card = null
		if selected_attacker_slot == slot:
			selected_attacker_slot = null
			_clear_slot_highlights()
			_sync_player_attack_target()
			return
		selected_attacker_slot = slot
		_clear_slot_highlights()
		_add_log("[color=yellow]选定进攻单位: 【%s】 (AP:%d / DP:%d)[/color]" % [
			slot.occupying_unit.card_data.card_name,
			slot.occupying_unit.current_ap,
			slot.occupying_unit.current_dp
		])
		_highlight_valid_attack_targets()
		return
	
	# 场景 3: 选定敌方单位作为攻击目标
	if selected_attacker_slot != null and slot.slot_owner_id == 1 and slot.occupying_unit != null:
		_execute_attack_on_slot(selected_attacker_slot, slot)
		return

func _deploy_card_to_slot(card: CardData, slot: BoardSlot) -> void:
	if game_state.print_mode:
		var source := selected_hand_card.get_global_rect().get_center() if selected_hand_card else hand_container.get_global_rect().get_center()
		var action := func() -> Dictionary:
			if not PrintDuel.deploy(game_state,0,card,slot.zone_type,slot.slot_index,true): return {}
			_fly_card(card,source,slot)
			_add_log("部署 " + card.card_name + " · " + PrintDuel.support(card))
			var slots:Array = game_state.boards[0].attack_slots if slot.zone_type == Enums.ZoneType.ATTACK_ZONE else game_state.boards[0].defense_slots
			return PrintDuel.entry_options(game_state,slots[slot.slot_index] as UnitInstance)
		if ActionValidator.can_play_card(game_state,0,card,slot.zone_type,slot.slot_index) == Enums.ActionResult.SUCCESS:
			_queue_chain_callable(card,"部署至%s区 %d" % ["攻击" if slot.zone_type == Enums.ZoneType.ATTACK_ZONE else "防守",slot.slot_index+1],action,0,"hand")
		else:
			_add_log("无法部署，请检查卡类、门槛、唯一与回合次数")
		return
	var result: Enums.ActionResult = ActionValidator.can_play_card(game_state, 0, card, slot.zone_type, slot.slot_index)
	if result == Enums.ActionResult.SUCCESS:
		var unit := UnitInstance.new(card, 0, slot.slot_index, slot.zone_type)
		game_state.boards[0].place_unit(unit, slot.zone_type, slot.slot_index)
		game_state.hand[0].erase(card)
		if not card.has_flash:
			game_state.has_summoned_spirit_this_turn = true
		_add_log("[color=green]部署成功！【%s】进入己方%s%s[/color]" % [
			card.card_name,
			"攻击区" if slot.zone_type == Enums.ZoneType.ATTACK_ZONE else "防守区",
			"（【闪现】不占用出魂次数）" if card.has_flash else ""
		])
		selected_hand_card = null
		_clear_slot_highlights()
		_refresh_ui()
	elif result == Enums.ActionResult.FAIL_LIMIT_REACHED:
		_add_log("[color=red]每回合手牌限部署 1 张战魂！(非闪现)[/color]")
	elif result == Enums.ActionResult.FAIL_UNIQUE_RESTRICTION:
		_add_log("[color=red]【场上唯一】限制：己方战场已有同名卡，无法再次部署！[/color]")
	else:
		_add_log("[color=red]部署不合法 (错误码: %d)[/color]" % result)

func _highlight_valid_attack_targets() -> void:
	if selected_attacker_slot == null or selected_attacker_slot.occupying_unit == null:
		return
	var attacker_unit: UnitInstance = selected_attacker_slot.occupying_unit
	var direct := CombatResolver.preview_attack(game_state, attacker_unit, Enums.TargetType.PLAYER, 0)
	btn_direct_attack.visible = direct.success
	if direct.success:
		btn_direct_attack.text = "直击 · %d" % direct.damage_dealt
	var available: bool = direct.success
	for slot: BoardSlot in p1_atk_slots + p1_def_slots:
		if not slot.occupying_unit:
			continue
		var kind := Enums.TargetType.DEFENSE_ZONE if slot.zone_type == Enums.ZoneType.DEFENSE_ZONE else Enums.TargetType.ATTACK_ZONE
		var result := CombatResolver.preview_attack(game_state, attacker_unit, kind, slot.slot_index)
		if result.success:
			available = true
			slot.show_forecast(result)
		elif result.error_code == Enums.ActionResult.FAIL_GUARD_BLOCKED:
			slot.status_label.show()
			slot.status_label.text = "护卫保护中"
	if available:
		selected_attacker_slot.update_visuals("ATTACKER")
		selected_attacker_slot.status_label.text = "再点取消"
	else:
		var reason := "无法攻击"
		if direct.error_code == Enums.ActionResult.FAIL_ALREADY_ATTACKED:
			reason = "已攻击"
		elif direct.error_code == Enums.ActionResult.FAIL_LIMIT_REACHED:
			reason = "首回合禁攻"
		elif attacker_unit.current_zone == Enums.ZoneType.DEFENSE_ZONE:
			reason = "防守中"
		selected_attacker_slot.status_label.show()
		selected_attacker_slot.status_label.text = reason
		_add_log(reason + " · 仍可查看卡面")
	_sync_player_attack_target()

func _execute_attack_on_slot(attacker_slot: BoardSlot, target_slot: BoardSlot, skip_trigger: bool = false) -> void:
	var atk_unit: UnitInstance = attacker_slot.occupying_unit
	if game_state.print_mode and not skip_trigger and atk_unit:
		var target_kind := Enums.TargetType.DEFENSE_ZONE if target_slot.zone_type == Enums.ZoneType.DEFENSE_ZONE else Enums.TargetType.ATTACK_ZONE
		var legal := CombatResolver.preview_attack(game_state,atk_unit,target_kind,target_slot.slot_index)
		if legal.success:
			var triggers := PrintDuel.attack_trigger_options(game_state,atk_unit)
			if not triggers.is_empty():
				_choose_effect(atk_unit.card_data,triggers,false,Callable(self,"_continue_slot_attack").bind(attacker_slot,target_slot),false,atk_unit)
				return
	var report: Dictionary = CombatResolver.resolve_combat(
		game_state,
		atk_unit,
		Enums.TargetType.DEFENSE_ZONE if target_slot.zone_type == Enums.ZoneType.DEFENSE_ZONE else Enums.TargetType.ATTACK_ZONE,
		target_slot.slot_index
	)
	
	if report.success:
		var actual_target := target_slot
		if report.get("target_unit"):
			actual_target = (p1_def_slots if report.target_unit.current_zone == Enums.ZoneType.DEFENSE_ZONE else p1_atk_slots)[report.target_unit.slot_index]
		_strike(attacker_slot.get_global_rect().get_center(),actual_target.get_global_rect().get_center(),report.damage_to_defender)
		if report.get("target_unit"):
			_add_log("🛡️ 【%s】发动防守，攻击转向自身" % report.target_unit.card_data.card_name)
		_add_log("[color=yellow]⚔️ 战斗结算: 造成 %d 点伤害，承受 %d 点反击！[/color]" % [
			report.damage_to_defender,
			report.counter_damage_to_attacker
		])
		if report.get("piercing_damage_dealt", 0) > 0:
			_add_log("[color=orange]⚡ 【烈刃穿透】突破！溢出造成 %d 点穿透直伤！对手剩余 HP: %d[/color]" % [
				report.piercing_damage_dealt,
				report.opponent_remaining_hp
			])
		if report.defender_destroyed:
			_add_log("[color=red]💥 敌方单位被击破！[/color]")
		if report.attacker_destroyed:
			_add_log("[color=red]💥 己方单位被击破！[/color]")
		elif atk_unit != null and atk_unit.can_attack():
			_add_log("[color=cyan]⚔️ 【%s】具备连击能力，本回合仍可发起攻击！[/color]" % atk_unit.card_data.card_name)
	else:
		_add_log("请先攻击防守区护卫" if report.error_code == Enums.ActionResult.FAIL_GUARD_BLOCKED else "当前目标不可攻击")
		return
	
	selected_attacker_slot = null
	_clear_slot_highlights()
	_refresh_ui()
	_resolve_damage_trigger_window()

func _continue_slot_attack(attacker_slot: BoardSlot, target_slot: BoardSlot) -> void:
	if not is_instance_valid(attacker_slot) or not attacker_slot.occupying_unit:
		return
	_execute_attack_on_slot(attacker_slot,target_slot,true)

func _cast_selected(u: UnitInstance) -> void:
	var c := selected_hand_card.card_data
	var choices := PrintDuel.player_choices(game_state,0,c,u)
	if not choices.is_empty():
		_choose_effect(c,choices,true,Callable(),false,null,false,true,0,"hand")
		return
	if not u:
		_add_log("无法施放，请检查法力门槛、战区空位及可选目标")
		return
	_queue_chain_callable(c,"施放并指定目标 · "+u.card_name,PrintDuel.cast.bind(game_state,0,c,u),0,"hand")

func _on_direct_attack_pressed(skip_trigger: bool = false) -> void:
	if game_state.print_mode and selected_hand_card:
		var card := selected_hand_card.card_data
		var shifts := Shift.choices(game_state,0,card)
		if not shifts.is_empty():
			_choose_effect(card,shifts,true,Callable(),true)
		else:
			_cast_selected(null)
		return
	if selected_attacker_slot == null:
		return
	var attacker: UnitInstance = selected_attacker_slot.occupying_unit
	if game_state.print_mode and not skip_trigger and attacker:
		var legal := CombatResolver.preview_attack(game_state,attacker,Enums.TargetType.PLAYER,0)
		if legal.success:
			var triggers := PrintDuel.attack_trigger_options(game_state,attacker)
			if not triggers.is_empty():
				_choose_effect(attacker.card_data,triggers,false,Callable(self,"_continue_direct_attack").bind(selected_attacker_slot),false,attacker)
				return
	
	var report: Dictionary = CombatResolver.resolve_combat(
		game_state,
		selected_attacker_slot.occupying_unit,
		Enums.TargetType.PLAYER,
		0
	)
	
	if report.success:
		if report.get("target_unit"):
			var target: BoardSlot = (p1_def_slots if report.target_unit.current_zone == Enums.ZoneType.DEFENSE_ZONE else p1_atk_slots)[report.target_unit.slot_index]
			_strike(selected_attacker_slot.get_global_rect().get_center(),target.get_global_rect().get_center(),report.damage_to_defender)
			_add_log("🛡️ 【%s】发动防守，拦截了直击" % report.target_unit.card_data.card_name)
		else:
			_strike(selected_attacker_slot.get_global_rect().get_center(),p1_hp_label.get_global_rect().get_center(),report.damage_dealt)
			_add_log("[color=red]🔥 直接攻击对手本体！造成 %d 点伤害！对手剩余 HP: %d[/color]" % [report.damage_dealt,report.opponent_remaining_hp])
		if game_state.is_game_over:
			_add_log("[color=green]🏆 游戏胜利！达成胜负条件: 对手生命归零！[/color]")
	
	selected_attacker_slot = null
	_clear_slot_highlights()
	_refresh_ui()
	_resolve_damage_trigger_window()

func _continue_direct_attack(attacker_slot: BoardSlot) -> void:
	if not is_instance_valid(attacker_slot) or not attacker_slot.occupying_unit:
		return
	selected_attacker_slot = attacker_slot
	_on_direct_attack_pressed(true)

func _on_player_target_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if selected_attacker_slot:
			_on_direct_attack_pressed()
		else:
			_add_log("先选一张己方单位，再点对手生命值发动直击")

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			attack_drag_source = _own_slot_at(event.position)
			attack_drag_started = false
			attack_drag_origin = event.position
		elif attack_drag_source:
			if attack_drag_started:
				_handle_attack_drop(event.position)
			if attack_drag_line:
				attack_drag_line.queue_free()
				attack_drag_line = null
			attack_drag_source = null
			attack_drag_started = false
	elif event is InputEventMouseMotion and attack_drag_source and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		if not attack_drag_started and event.position.distance_to(attack_drag_origin) >= 22.0:
			attack_drag_started = true
			attack_drag_line = Line2D.new()
			attack_drag_line.z_index = 30
			attack_drag_line.width = 5
			attack_drag_line.default_color = Color("ffcf6b")
			add_child(attack_drag_line)
		if attack_drag_line:
			attack_drag_line.points = PackedVector2Array([attack_drag_source.get_global_rect().get_center(),event.position])
	elif event is InputEventScreenTouch:
		if event.pressed:
			attack_drag_source = _own_slot_at(event.position)
			attack_drag_started = false
			attack_drag_origin = event.position
		elif attack_drag_source:
			if attack_drag_started:
				_handle_attack_drop(event.position)
			if attack_drag_line:
				attack_drag_line.queue_free()
				attack_drag_line = null
			attack_drag_source = null
			attack_drag_started = false
	elif event is InputEventScreenDrag and attack_drag_source:
		if not attack_drag_started and event.position.distance_to(attack_drag_origin) >= 22.0:
			attack_drag_started = true
			attack_drag_line = Line2D.new()
			attack_drag_line.z_index = 30
			attack_drag_line.width = 5
			attack_drag_line.default_color = Color("ffcf6b")
			add_child(attack_drag_line)
		if attack_drag_line:
			attack_drag_line.points = PackedVector2Array([attack_drag_source.get_global_rect().get_center(),event.position])

func _own_slot_at(pos: Vector2) -> BoardSlot:
	for slot: BoardSlot in p0_atk_slots + p0_def_slots:
		if slot.occupying_unit and slot.get_global_rect().has_point(pos):
			return slot
	return null

func _handle_attack_drop(pos: Vector2) -> void:
	if not attack_drag_source or not attack_drag_source.occupying_unit:
		return
	for slot: BoardSlot in p1_atk_slots + p1_def_slots:
		if slot.occupying_unit and slot.get_global_rect().has_point(pos):
			_execute_attack_on_slot(attack_drag_source,slot)
			return
	if p1_hp_label.get_global_rect().has_point(pos) or player_attack_target.get_global_rect().has_point(pos):
		selected_attacker_slot = attack_drag_source
		_on_direct_attack_pressed()
		return
	_add_log("攻击未执行 · 将单位拖到对方可攻击的卡牌或生命值上")

func _on_end_turn_pressed() -> void:
	if game_state.print_mode:
		if game_state.active_player_id == 1 and not ai_opponent_toggle.button_pressed and not game_state.is_game_over:
			while game_state.hand[1].size() > 7:
				game_state.discard_card(1,game_state.hand[1].back())
			PrintDuel.resolve_ai_leave_triggers(game_state,0)
			game_state.next_turn()
			_refresh_ui()
			return
		if game_state.active_player_id != 0 or game_state.is_game_over: return
		if game_state.hand[0].size() > 7:
			selected_attacker_slot = null
			selected_hand_card = null
			_clear_slot_highlights()
			discarding = true
			_add_log("结束阶段 · 请点击手牌弃至七张")
			return
	if game_state.is_game_over:
		return
	
	game_state.next_turn()
	var active_name: String = "己方 (P0)" if game_state.active_player_id == 0 else "对手 (P1)"
	_add_log("[color=gray]--- 移交回合，轮到【%s】行动 (第 %d 回合) ---[/color]" % [active_name, game_state.current_turn])
	_refresh_ui()
	
	# 如果轮到对手 P1，且启用了人机对手，自动触发 AI 决策
	if game_state.active_player_id == 1 and ai_opponent_toggle != null and ai_opponent_toggle.button_pressed:
		_add_log("[color=orange]🤖 轮到人机对手行动中...[/color]")
		# 短暂微延迟模拟人机思考，给予玩家平滑视觉反馈
		get_tree().create_timer(0.6).timeout.connect(func():
			if game_state.active_player_id == 1 and not game_state.is_game_over and ai_opponent_toggle.button_pressed:
				_run_ai_turn(1)
		)

func _on_auto_play_pressed() -> void:
	if discarding: return
	if game_state.is_game_over:
		_add_log("[color=yellow]对局已结束！[/color]")
		return
	
	var current_p: int = game_state.active_player_id
	_run_ai_turn(current_p)

func _run_ai_turn(player_id: int) -> void:
	if ai_busy or game_state.is_game_over or game_state.active_player_id != player_id:
		return
	var p_title: String = "己方 (P0)" if player_id == 0 else "对手 (P1)"
	_add_log("[color=cyan]🤖 【%s】AI 正在组织战术...[/color]" % p_title)
	
	var logs: Array[String] = []
	var ai_blocker: Control = null
	if game_state.print_mode:
		ai_busy = true
		ai_blocker = Control.new()
		ai_blocker.name = "AITurnBlocker"
		ai_blocker.mouse_filter = Control.MOUSE_FILTER_STOP
		# Keep the board inert during AI animation while allowing defense/instant prompts above it.
		ai_blocker.z_index = 20
		add_child(ai_blocker)
		ai_blocker.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		get_viewport().gui_release_focus()
		var before := game_state.boards[player_id].attack_slots + game_state.boards[player_id].defense_slots
		PrintDuel.prepare(game_state,player_id,logs,int(get_tree().get_meta("difficulty",1)))
		_refresh_ui()
		await _resolve_damage_trigger_window()
		var allies: Array = (p0_atk_slots + p0_def_slots) if player_id == 0 else (p1_atk_slots + p1_def_slots)
		for slot: BoardSlot in allies:
			if slot.occupying_unit and not slot.occupying_unit in before:
				_preview(slot.occupying_unit.card_data,player_id)
				_fly_card(slot.occupying_unit.card_data,foundations[player_id].get_global_rect().get_center(),slot)
		for message: String in logs:
			_add_log(message)
		logs.clear()
		await get_tree().create_timer(0.62).timeout
		if player_id == 1 and not BattleAI.choose_attack(game_state,player_id,1).is_empty():
			await _response_window("对方即将攻击")
		while not game_state.is_game_over:
			var move := BattleAI.choose_attack(game_state,player_id,int(get_tree().get_meta("difficulty",1)))
			if move.is_empty():
				break
			var u: UnitInstance = move.unit
			var from_slot: BoardSlot = allies[u.slot_index + (3 if u.current_zone == Enums.ZoneType.DEFENSE_ZONE else 0)]
			var end := (p0_hp_label if player_id == 1 else p1_hp_label).get_global_rect().get_center()
			if move.kind != Enums.TargetType.PLAYER:
				var enemies: Array = (p1_atk_slots+p1_def_slots) if player_id == 0 else (p0_atk_slots+p0_def_slots)
				end = enemies[move.slot+(3 if move.kind == Enums.TargetType.DEFENSE_ZONE else 0)].get_global_rect().get_center()
			_preview(u.card_data,player_id)
			arena_mat.spotlight(preview.texture)
			var defense_choices := CombatResolver.defense_candidates(game_state,u,move.kind,move.slot)
			var defender_choice: UnitInstance = null
			var manual_defense := player_id == 1 and not defense_choices.is_empty()
			if manual_defense:
				defender_choice = await _choose_defense_response(u,move,defense_choices)
			var report := BattleAI.execute_attack(game_state,move,logs,defender_choice,manual_defense)
			if not report.success:
				break
			if report.get("target_unit"):
				var redirected_slots: Array = (p1_def_slots if report.target_unit.owner_id == 1 and report.target_unit.current_zone == Enums.ZoneType.DEFENSE_ZONE else p1_atk_slots if report.target_unit.owner_id == 1 else p0_def_slots if report.target_unit.current_zone == Enums.ZoneType.DEFENSE_ZONE else p0_atk_slots)
				end = redirected_slots[report.target_unit.slot_index].get_global_rect().get_center()
			_strike(from_slot.get_global_rect().get_center(),end,report.get("damage_dealt",report.get("damage_to_defender",0)))
			await get_tree().create_timer(0.26).timeout
			_refresh_ui()
			_add_log(logs.pop_back())
			await _resolve_damage_trigger_window()
			await get_tree().create_timer(0.59).timeout
		if player_id == 1 and not game_state.is_game_over:
			game_state.current_phase = Enums.Phase.END
			await _response_window("对方结束阶段")
	else:
		logs = BattleAI.take_ai_turn(game_state, player_id)
	for l in logs:
		_add_log(l)
	
	# AI 回合行动完毕，自动移交回合
	if not game_state.is_game_over:
		_add_log("[color=gray]🤖 【%s】行动完毕，自动交移回合...[/color]" % p_title)
		if game_state.print_mode:
			while game_state.hand[player_id].size() > 7:
				game_state.discard_card(player_id,game_state.hand[player_id].back())
			PrintDuel.resolve_ai_leave_triggers(game_state,0)
			if player_id == 0:
				_on_end_turn_pressed()
				_refresh_ui()
				if ai_blocker and is_instance_valid(ai_blocker): ai_blocker.queue_free()
				ai_busy = false
				return
		game_state.next_turn()
		var next_name: String = "己方 (P0)" if game_state.active_player_id == 0 else "对手 (P1)"
		_add_log("[color=gray]--- 轮到【%s】行动 (第 %d 回合) ---[/color]" % [next_name, game_state.current_turn])
	
	_refresh_ui()
	if ai_blocker and is_instance_valid(ai_blocker):
		ai_blocker.queue_free()
	ai_busy = false

func _choose_defense_response(attacker: UnitInstance, move: Dictionary, defenders: Array[UnitInstance]) -> UnitInstance:
	var overlay := ColorRect.new()
	overlay.color = Color("07111eea")
	overlay.z_index = 42
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var center := CenterContainer.new()
	overlay.add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(620,0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("142535")
	style.border_color = Color("e2b566")
	style.set_border_width_all(2)
	style.set_content_margin_all(28)
	panel.add_theme_stylebox_override("panel",style)
	center.add_child(panel)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation",12)
	panel.add_child(list)
	var title := Label.new()
	var aim := "玩家" if move.kind == Enums.TargetType.PLAYER else "战场单位"
	title.text = "%s 攻击%s · 选择是否发动【防守】" % [attacker.card_data.card_name,aim]
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",25)
	list.add_child(title)
	var selected: UnitInstance = null
	for defender: UnitInstance in defenders:
		var button := Button.new()
		button.text = "拦截 · %s  %d / %d" % [defender.card_data.card_name,defender.current_ap,defender.current_dp]
		button.custom_minimum_size.y = 58
		button.add_theme_font_size_override("font_size",22)
		list.add_child(button)
		button.pressed.connect(func() -> void:
			selected = defender
			overlay.queue_free()
			defense_response_selected.emit(selected)
		)
	var pass_button := Button.new()
	pass_button.text = "不发动 · 保持原目标"
	pass_button.custom_minimum_size.y = 58
	pass_button.add_theme_font_size_override("font_size",22)
	list.add_child(pass_button)
	pass_button.pressed.connect(func() -> void:
		overlay.queue_free()
		defense_response_selected.emit(null)
	)
	return await defense_response_selected

func _clear_slot_highlights() -> void:
	if not selected_hand_card:
		for child: CardView in hand_container.get_children():
			child.mark_selected(false)
	for slot in p0_atk_slots: slot.update_visuals("NORMAL")
	for slot in p0_def_slots: slot.update_visuals("NORMAL")
	for slot in p1_atk_slots: slot.update_visuals("NORMAL")
	for slot in p1_def_slots: slot.update_visuals("NORMAL")
	_update_guard_highlights()

func _add_log(msg: String) -> void:
	if log_text != null:
		log_text.append_text(msg.replace("🤖","").replace("💥","").replace("🔥","").replace("⚡","").replace("💡","").replace("🎯","").replace("☠️","") + "\n")

func _on_story_demo_pressed() -> void:
	if game_state.print_mode:
		get_tree().reload_current_scene()
		return
	if is_running_story:
		return
	play_story_showcase()

func _show_story_dialogue(speaker: String, text: String, color_hex: String = "#ffd700") -> void:
	if story_banner == null:
		return
	speaker_label.text = speaker
	speaker_label.set("theme_override_colors/font_color", Color.from_string(color_hex, Color.YELLOW))
	dialogue_label.text = text
	story_banner.visible = true
	story_banner.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(story_banner, "modulate:a", 1.0, 0.25)
	_add_log("[color=%s]%s: %s[/color]" % [color_hex, speaker, text])

func _hide_story_dialogue() -> void:
	if story_banner == null or not story_banner.visible:
		return
	var tween := create_tween()
	tween.tween_property(story_banner, "modulate:a", 0.0, 0.2)
	tween.tween_callback(func(): story_banner.visible = false)

func play_story_showcase() -> void:
	is_running_story = true
	btn_story_demo.disabled = true
	
	# 重置并预备战局场景 (剧情专用定制初始盘面)
	_init_new_game()
	# 清空预设单位，由剧情推进实时召唤
	game_state.boards[1].defense_slots[1] = null
	p1_def_slots[1].set_unit(null)
	
	# 手牌装配：萨卡、乌玛、钢多、圣光裁决
	game_state.hand[0].clear()
	var saka_c: CardData = CardDatabase.get_card("EL-G1-BS-001")
	var uma_c: CardData = CardDatabase.get_card("EL-G1-BS-002")
	var gando_c: CardData = CardDatabase.get_card("EL-G1-BS-003")
	var spell_c: CardData = CardDatabase.get_card("EL-G1-SP-040")
	game_state.hand[0].append_array([saka_c, uma_c, gando_c, spell_c])
	game_state.mana_zone[0] = [Enums.Element.FIRE] # 初始1火
	_refresh_ui()
	
	# 序幕
	_show_story_dialogue("【序幕 · 映界古渊废墟】", "反抗军鬼莲小队遭遇坏灭军团统帅【怒帝·李玄飞】！", "#00ffff")
	await get_tree().create_timer(2.2).timeout
	
	_show_story_dialogue("【怒帝 · 李玄飞】", "鬼莲的蝼蚁，也配妄图扭转永恒之轮的覆灭轨迹？赐汝等永寂！", "#ff5555")
	await get_tree().create_timer(2.5).timeout
	
	_show_story_dialogue("【反抗军队长 · 萨卡】", "李玄飞！只要火种还在，希望圣域的意志就绝不会熄灭！", "#ffaa33")
	await get_tree().create_timer(2.5).timeout
	
	# 第一幕：充能法力 (手牌化为魂石)
	_show_story_dialogue("【战术指令 · 手牌充为魂石】", "萨卡将手中的【死神·乌玛】转化为法力石！法力区充入火魂石！", "#44ddff")
	var uma_in_hand: CardData = game_state.hand[0][1]
	game_state.place_card_as_mana(0, uma_in_hand)
	_refresh_ui()
	await get_tree().create_timer(2.2).timeout
	
	# 第二幕：召唤战魂萨卡
	_show_story_dialogue("【萨卡】", "【鬼莲见习战士·萨卡】出击！突破敌阵前哨！", "#ff7744")
	var saka_in_hand: CardData = game_state.hand[0][0]
	var saka_unit := UnitInstance.new(saka_in_hand, 0, 1, Enums.ZoneType.ATTACK_ZONE)
	game_state.boards[0].place_unit(saka_unit, Enums.ZoneType.ATTACK_ZONE, 1)
	game_state.hand[0].erase(saka_in_hand)
	game_state.has_summoned_spirit_this_turn = true
	_refresh_ui()
	await get_tree().create_timer(2.2).timeout
	
	# 第三幕：钢多筑起护卫防线
	_show_story_dialogue("【鬼王 · 钢多】", "吼！队长退后，撼岳巨盾展开！【防守区护卫】在此，休想伤人！", "#ffff44")
	var gando_in_hand: CardData = game_state.hand[0][0]
	var gando_unit := UnitInstance.new(gando_in_hand, 0, 1, Enums.ZoneType.DEFENSE_ZONE)
	game_state.boards[0].place_unit(gando_unit, Enums.ZoneType.DEFENSE_ZONE, 1)
	game_state.hand[0].erase(gando_in_hand)
	_refresh_ui()
	await get_tree().create_timer(2.5).timeout
	
	_show_story_dialogue("【规则解说 · 护卫屏障】", "防守区已部署单位！对手绝对禁止直接攻击我方攻击区与玩家本体！", "#55ff55")
	await get_tree().create_timer(2.2).timeout
	
	# 结束回合移交对手
	_hide_story_dialogue()
	game_state.next_turn()
	_refresh_ui()
	await get_tree().create_timer(1.2).timeout
	
	# 第四幕：李玄飞召唤撕裂者并攻打
	_show_story_dialogue("【怒帝 · 李玄飞】", "冥顽不灵的破盾！【坏灭狂暴撕裂者】——给我撕碎他！", "#ff3333")
	var tearer_c: CardData = CardDatabase.get_card("EL-G1-BS-005")
	var tearer_unit := UnitInstance.new(tearer_c, 1, 1, Enums.ZoneType.ATTACK_ZONE)
	game_state.boards[1].place_unit(tearer_unit, Enums.ZoneType.ATTACK_ZONE, 1)
	_refresh_ui()
	await get_tree().create_timer(2.2).timeout
	
	# 撕裂者攻击钢多
	_show_story_dialogue("【战斗交锋】", "撕裂者暴击钢多！钢多展开坚毅装甲进行沉重反击！", "#ffaa00")
	var report: Dictionary = CombatResolver.resolve_combat(game_state, tearer_unit, Enums.TargetType.DEFENSE_ZONE, 1)
	_refresh_ui()
	await get_tree().create_timer(2.5).timeout
	
	_show_story_dialogue("【战斗结算】", "钢多承受 2 点伤害屹立不倒 (剩余 3 防)！撕裂者反被反伤击破送入墓地！", "#ffff44")
	await get_tree().create_timer(2.2).timeout
	
	# 移交回萨卡
	_hide_story_dialogue()
	game_state.next_turn()
	_refresh_ui()
	await get_tree().create_timer(1.2).timeout
	
	# 第五幕：绝杀反击
	_show_story_dialogue("【萨卡】", "李玄飞，防线已开！接下这一记映界火种的怒火——【直接攻击】！", "#ff5533")
	await get_tree().create_timer(2.0).timeout
	
	var saka_attacker: UnitInstance = game_state.boards[0].attack_slots[1]
	var direct_rep: Dictionary = CombatResolver.resolve_combat(game_state, saka_attacker, Enums.TargetType.PLAYER, 0)
	_refresh_ui()
	await get_tree().create_timer(2.0).timeout
	
	_show_story_dialogue("【怒帝 · 李玄飞】", "呃啊啊！区区虫豸……永恒之轮的齿轮，绝不会停滞……！", "#ff2222")
	await get_tree().create_timer(2.5).timeout
	
	_show_story_dialogue("【大获全胜 · 首战告捷】", "鬼莲小队成功破袭坏灭统帅！萨卡篇第一阶段演示圆满达成！", "#00ff77")
	await get_tree().create_timer(3.0).timeout
	_hide_story_dialogue()
	
	is_running_story = false
	btn_story_demo.disabled = false

func _queue_chain_callable(source:CardData,label:String,effect:Callable,player:int,source_zone:String,preserve_inspector:bool = false,done:Callable = Callable()) -> bool:
	if source == null or not effect.is_valid(): return false
	var was_in_priority_window := game_state.response_player >= 0
	if not game_state.queue_chain_effect(player,source,source_zone,label,effect,was_in_priority_window):
		_add_log("无法加入连锁 · 优先权或牌面状态已变化")
		return false
	_add_log("[color=yellow]宣言 %s · 进入连锁[/color]" % label)
	if selected_hand_card and selected_hand_card.card_data == source:
		selected_hand_card = null
	_clear_attack_selection_for_effect()
	_refresh_ui()
	if preserve_inspector:
		_restore_inspector(source,inspected_owner_id,inspected_zone)
	if done.is_valid(): done.call_deferred()
	if not was_in_priority_window:
		_response_window.call_deferred("响应 · "+source.card_name)
	return true

func _choose_effect(source: CardData, options: Dictionary, optional: bool = true, done: Callable = Callable(), entering: bool = false, keep_attacker: UnitInstance = null, preserve_inspector: bool = false, chain_action: bool = false, action_player: int = -1, chain_source_zone: String = "field") -> void:
	if options.is_empty(): return
	var card_to_restore: CardData = inspected_card if preserve_inspector else null
	var zone_to_restore := inspected_zone
	var owner_to_restore := inspected_owner_id
	effect_choice_open = true
	var overlay := ColorRect.new()
	overlay.z_index = 32
	overlay.color = Color(0.02,0.04,0.08,0.85)
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",64)
	center.add_child(row)
	var art := TextureRect.new()
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.custom_minimum_size = Vector2(510,724)
	art.texture = CardDatabase.get_art_texture(source)
	row.add_child(art)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation",12)
	row.add_child(column)
	var heading := Label.new()
	heading.text = source.id + "    /    " + source.card_name
	heading.add_theme_font_size_override("font_size",34)
	heading.modulate = Color("#ffdb94")
	column.add_child(heading)
	var hint := Label.new()
	hint.text = "选择效果目标" if optional else "继续选择目标完成结算"
	hint.add_theme_font_size_override("font_size",23)
	hint.modulate = Color("#b8cbe2")
	column.add_child(hint)
	overlay.create_tween().tween_property(row,"modulate:a",1.0,0.16).from(0.0)
	var list := column
	if options.size() > 10:
		var scroll := ScrollContainer.new()
		scroll.custom_minimum_size = Vector2(670,600)
		column.add_child(scroll)
		list = VBoxContainer.new()
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(list)
	var labels := options.keys()
	var has_decline_choice := false
	for option_label: String in options.keys():
		if option_label.begins_with("不发动 · "): has_decline_choice = true
	if optional and not has_decline_choice:
		labels.append("放弃")
	for label: String in labels:
		var button := Button.new()
		if options.has(label): list.add_child(button)
		else: column.add_child(button)
		button.text = label
		button.custom_minimum_size = Vector2(605,68)
		button.add_theme_font_size_override("font_size",24)
		if not options.has(label): button.modulate = Color("#c3c9d5")
		button.pressed.connect(func() -> void:
			if overlay.is_queued_for_deletion(): return
			if chain_action and options.has(label):
				var player := action_player if action_player >= 0 else (game_state.response_player if game_state.response_player >= 0 else game_state.active_player_id)
				_queue_chain_callable(source,str(label),options[label],player,chain_source_zone,preserve_inspector,done)
				effect_choice_open = false
				overlay.queue_free()
				return
			var follow := PrintDuel.resolve(options[label]) if options.has(label) else {}
			effect_choice_open = false
			if follow.is_empty() and not game_state.pending_unit_damage_triggers.is_empty():
				follow = PrintDuel.damage_trigger_options(game_state,0)
			_add_log(source.card_name + " · " + label)
			overlay.queue_free()
			_refresh_ui(keep_attacker)
			if card_to_restore:
				_restore_inspector(card_to_restore,owner_to_restore,zone_to_restore)
			if not follow.is_empty():
				_choose_effect(source,follow,entering and source.id not in ["M1-52","M1-08"],done,entering,keep_attacker,preserve_inspector)
			elif not game_state.pending_leave_triggers.is_empty():
				_finish_effect_choice.call_deferred(source,done,entering,keep_attacker,preserve_inspector)
			elif not entering and "梦" in source.card_name:
				var resolution_triggers := PrintDuel.resolution_trigger_options(game_state,game_state.active_player_id,source)
				if not resolution_triggers.is_empty():
					_choose_effect(source,resolution_triggers,true,done,true,keep_attacker,preserve_inspector)
					return
				elif done.is_valid():
					done.call_deferred()
			elif done.is_valid():
				done.call_deferred()
		)

func _finish_effect_choice(source:CardData,done:Callable,entering:bool,keep_attacker:UnitInstance,preserve_inspector:bool = false) -> void:
	await _resolve_leave_trigger_window()
	if not entering and "梦" in source.card_name:
		var triggers := PrintDuel.resolution_trigger_options(game_state,game_state.active_player_id,source)
		if not triggers.is_empty():
			_choose_effect(source,triggers,true,done,true,keep_attacker,preserve_inspector)
			return
	if done.is_valid(): done.call_deferred()

func _resolve_damage_trigger_window() -> void:
	if damage_trigger_window_open: return
	damage_trigger_window_open = true
	await _resolve_leave_trigger_window()
	var options := PrintDuel.damage_trigger_options(game_state,0)
	if options.is_empty():
		damage_trigger_window_open = false
		return
	_choose_effect(CardDatabase.get_card("M1-03"),options,false,response_done.emit)
	await response_done
	damage_trigger_window_open = false

func _resolve_leave_trigger_window() -> void:
	if leave_trigger_window_open or not game_state.print_mode: return
	leave_trigger_window_open = true
	while not game_state.pending_leave_triggers.is_empty():
		var trigger: Dictionary = game_state.pending_leave_triggers[0]
		var owner: int = trigger.owner_id
		if owner != 0:
			var before := game_state.pending_leave_triggers.size()
			PrintDuel.resolve_ai_leave_triggers(game_state,0)
			if game_state.pending_leave_triggers.size() >= before: break
			continue
		var options := PrintDuel.leave_trigger_options(game_state)
		if options.is_empty():
			game_state.pending_leave_triggers.pop_front()
			continue
		_choose_effect(trigger.card,options,false,response_done.emit)
		await response_done
	leave_trigger_window_open = false
	_refresh_ui()
	if not damage_trigger_window_open and not game_state.pending_unit_damage_triggers.is_empty():
		await _resolve_damage_trigger_window()

func _bind_pile(label: Label,p: int,mana: bool) -> void:
	if label.has_meta("pile"): return
	label.set_meta("pile",true)
	label.mouse_filter = Control.MOUSE_FILTER_STOP
	label.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	label.tooltip_text = "点击查看法力区" if mana else "点击查看墓地与移出游戏的卡"
	label.gui_input.connect(func(event: InputEvent) -> void:
		if event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed):
			_show_pile(p,mana)
	)

func _show_pile(p: int,mana: bool,zone: String = "") -> void:
	var layer := ColorRect.new()
	layer.color = Color("#101322")
	layer.modulate.a = 0.0
	add_child(layer)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layout := HBoxContainer.new()
	layer.add_child(layout)
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.set_anchor_and_offset(SIDE_LEFT,0.045,0)
	layout.set_anchor_and_offset(SIDE_RIGHT,0.955,0)
	layout.set_anchor_and_offset(SIDE_TOP,0.06,0)
	layout.set_anchor_and_offset(SIDE_BOTTOM,0.94,0)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.65
	left.add_theme_constant_override("separation",12)
	layout.add_child(left)
	var header := Label.new()
	header.text = ("己方" if p == 0 else "对手") + ("  /  法力区" if mana else ("  /  " + zone if not zone.is_empty() else "  /  墓地与移出游戏"))
	header.add_theme_font_size_override("font_size",32)
	left.add_child(header)
	var piles := {"法力石":game_state.stones[p]} if mana else {"墓地":game_state.graveyard[p],"移出游戏":game_state.removed[p]}
	if not zone.is_empty():
		piles["副卡组"] = game_state.extra_deck[p]
		piles = {zone:piles[zone]}
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 410
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation",8)
	layout.add_child(right)
	var detail := TextureRect.new()
	detail.custom_minimum_size.y = 400
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	detail.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	right.add_child(detail)
	var detail_title := Label.new()
	detail_title.add_theme_font_size_override("font_size",23)
	detail_title.add_theme_color_override("font_color",Color("edc882"))
	right.add_child(detail_title)
	var detail_text := RichTextLabel.new()
	detail_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_text.bbcode_enabled = false
	detail_text.fit_content = false
	detail_text.add_theme_font_size_override("normal_font_size",17)
	right.add_child(detail_text)
	var action_area := VBoxContainer.new()
	action_area.custom_minimum_size.y = 130
	right.add_child(action_area)
	var right_actions := ScrollContainer.new()
	right_actions.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_actions.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	action_area.add_child(right_actions)
	var action_list := VBoxContainer.new()
	action_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_actions.add_child(action_list)
	var show_detail := func(card: CardData,source_zone: String) -> void:
		detail.texture = CardDatabase.get_art_texture(card)
		detail_title.text = "%s  ·  %s" % [card.id,card.card_name]
		detail_text.clear()
		for line: String in [_card_header(card),"  ◆  ".join(card.subtypes),card.effect_text,card.flavor_text]:
			if not line.is_empty(): detail_text.add_text(line+"\n")
		for child: Node in action_list.get_children():
			action_list.remove_child(child)
			child.queue_free()
		var options := _zone_activation_options(card,source_zone,p)
		if options.is_empty(): return
		for option: Variant in options.keys():
			var action := Button.new()
			action.text = str(option)
			action.custom_minimum_size.y = 48
			action_list.add_child(action)
			action.pressed.connect(func() -> void:
				layer.queue_free()
				var follow: Dictionary = PrintDuel.resolve(options[option])
				_add_log(card.card_name + " · " + str(option))
				_resolve_zone_action_followup(card,follow)
			)
	for title: String in piles:
		var caption := Label.new()
		caption.text = "%s    %d 张    ·    横向滑动查看" % [title,piles[title].size()]
		caption.modulate = Color("#efc481")
		caption.add_theme_font_size_override("font_size",24)
		left.add_child(caption)
		var scroll := ScrollContainer.new()
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.custom_minimum_size.y = 240
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		left.add_child(scroll)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation",10)
		scroll.add_child(row)
		for idx in piles[title].size():
			var card: CardData = piles[title][idx]
			var button := Button.new()
			button.expand_icon = true
			button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			var card_texture := CardDatabase.get_art_texture(card)
			if card_texture:
				button.icon = card_texture
			else:
				button.text = card.card_name
			button.custom_minimum_size = Vector2(150,214)
			button.tooltip_text = card.id + " · " + card.card_name
			row.add_child(button)
			button.pressed.connect(func() -> void: show_detail.call(card,_pile_zone_key(title)))
			if mana and p == 0 and not discarding:
				var choices := PrintDuel.stone_options(game_state,p,idx)
				if not choices.is_empty():
					var activate := Button.new()
					activate.text = "起动灵石   ·   " + card.card_name + "   " + str(idx+1)
					activate.custom_minimum_size.y = 62
					activate.theme_type_variation = "Primary"
					left.add_child(activate)
					activate.pressed.connect(func() -> void:
						layer.queue_free()
						_choose_effect(card,choices)
					)
	var close := Button.new()
	close.text = "返回对局"
	close.custom_minimum_size.y = 68
	close.pressed.connect(layer.queue_free)
	left.add_child(close)
	for title: String in piles:
		if not piles[title].is_empty():
			var initial_card: CardData = piles[title][0] as CardData
			show_detail.call(initial_card,_pile_zone_key(title))
			break
	var reveal := layer.create_tween()
	reveal.tween_property(layer,"modulate:a",1.0,0.2)
	reveal.parallel().tween_property(layout,"position:y",0.0,0.24).from(20.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _response_window(title: String) -> void:
	if response_window_running or game_state.is_game_over: return
	response_window_running = true
	if not game_state.effect_chain.is_open and not game_state.begin_priority_window(game_state.active_player_id):
		response_window_running = false
		return
	while not game_state.is_game_over and game_state.response_player >= 0:
		var player := game_state.response_player
		if _is_ai_priority_player(player):
			var choice := BattleAI.choose_response(game_state,player,int(get_tree().get_meta("difficulty",1)))
			if choice.is_empty():
				if game_state.pass_response_priority(player): await _resolve_effect_chain()
				continue
			var chain_label := str(choice.get("source_label",choice.get("source","hand")))+" · "+str(choice.label)
			if game_state.queue_chain_effect(player,choice.card,str(choice.source),chain_label,choice.effect,true):
				_add_log("[color=orange]AI 响应 · %s · 进入连锁[/color]" % chain_label)
				_refresh_ui()
			else:
				if game_state.pass_response_priority(player): await _resolve_effect_chain()
			continue

		var actions := Responses.options(game_state,player)
		var activated_actions := Responses.activated_effect_options(game_state,player)
		var panel := PanelContainer.new()
		panel.name = "InstantResponse"
		panel.z_index = 30
		var skin := StyleBoxFlat.new()
		skin.bg_color = Color("081725")
		skin.border_width_top = 2
		skin.border_color = Color("cfa766")
		panel.add_theme_stylebox_override("panel",skin)
		add_child(panel)
		panel.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
		panel.anchor_top = 0.77
		panel.anchor_right = 0.79
		var stack := VBoxContainer.new()
		stack.alignment = BoxContainer.ALIGNMENT_CENTER
		panel.add_child(stack)
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		stack.add_child(row)
		var hint := Label.new()
		hint.text = "%s · P%d 优先 · %s" % [title,player,"选择响应或让过"]
		row.add_child(hint)
		var chain_status := Label.new()
		chain_status.text = _effect_chain_summary()
		chain_status.add_theme_color_override("font_color",Color("e9c878"))
		stack.add_child(chain_status)
		var skip := Button.new()
		skip.text = "让过优先权"
		skip.custom_minimum_size = Vector2(175,58)
		row.add_child(skip)
		var list := HBoxContainer.new()
		list.alignment = BoxContainer.ALIGNMENT_CENTER
		list.add_theme_constant_override("separation",12)
		stack.add_child(list)
		for card: CardData in actions:
			var btn := Button.new()
			btn.icon = CardDatabase.get_art_texture(card)
			btn.expand_icon = true
			btn.custom_minimum_size = Vector2(107,154)
			btn.tooltip_text = card.card_name
			list.add_child(btn)
			btn.pressed.connect(func() -> void:
				if not panel.visible: return
				panel.hide()
				_choose_effect(card,actions[card],true,response_done.emit,card.card_type <= 1,null,false,true,player,"hand")
			)
		for action: Dictionary in activated_actions:
			var card: CardData = action.card
			var choices: Dictionary = action.options
			var source_zone := str(action.source)
			var btn := Button.new()
			btn.text = str(action.label)
			btn.icon = CardDatabase.get_art_texture(card)
			btn.expand_icon = true
			btn.custom_minimum_size = Vector2(235,62)
			btn.tooltip_text = card.id+" · "+card.effect_text
			list.add_child(btn)
			btn.pressed.connect(func() -> void:
				if not panel.visible: return
				panel.hide()
				var preserve_details := inspected_card == card
				var uses_chain := source_zone == "field" and card.id != "S12-C01"
				_choose_effect(card,choices,true,response_done.emit,false,null,preserve_details,uses_chain,player,source_zone)
			)
		skip.pressed.connect(func() -> void:
			game_state.pass_response_priority(player)
			response_done.emit()
		)
		await response_done
		if is_instance_valid(panel):
			remove_child(panel)
			panel.queue_free()
		if game_state.effect_chain.is_resolving:
			await _resolve_effect_chain()
	if not game_state.effect_chain.is_resolving and game_state.effect_chain.is_open and game_state.effect_chain.items.is_empty():
		game_state.finish_chain_resolution()
	response_window_running = false

func _is_ai_priority_player(player: int) -> bool:
	return player == 1 and ai_opponent_toggle != null and ai_opponent_toggle.button_pressed

func _effect_chain_summary() -> String:
	if not game_state.effect_chain or game_state.effect_chain.items.is_empty(): return "连锁为空 · 通过后结算当前动作"
	var links:PackedStringArray = []
	for index in game_state.effect_chain.items.size():
		var item:Dictionary = game_state.effect_chain.items[index]
		var card:CardData = item.get("card") as CardData
		var card_name := card.card_name if card else "效果"
		links.append("%d · %s" % [index+1,card_name])
	return "当前连锁（依序加入，逆序结算）："+"  ←  ".join(links)

func _resolve_effect_chain() -> void:
	if not game_state.effect_chain.is_resolving: return
	var guard := 0
	while not game_state.effect_chain.items.is_empty() and not game_state.is_game_over and guard < EffectChain.MAX_ITEMS:
		guard += 1
		var item := game_state.pop_chain_effect()
		var source: CardData = item.get("card") as CardData
		var effect: Callable = item.get("effect",Callable())
		if not effect.is_valid(): continue
		var link_controller := int(item.get("controller",-1))
		_add_log("[color=yellow]连锁结算 %d · %s · %s[/color]" % [game_state.effect_chain.items.size()+1,source.card_name if source else "效果",str(item.get("label",""))])
		var follow := PrintDuel.resolve(effect)
		_refresh_ui()
		var choice_guard := 0
		while not follow.is_empty() and source and choice_guard < EffectChain.MAX_ITEMS and not game_state.is_game_over:
			choice_guard += 1
			if _is_ai_priority_player(link_controller):
				var ai_choice := BattleAI.choose_resolution_option(link_controller,follow)
				if ai_choice.is_empty(): break
				_add_log("AI 结算选择 · %s" % str(ai_choice.label))
				follow = PrintDuel.resolve(ai_choice.effect)
			else:
				_choose_effect(source,follow,false,chain_effect_done.emit)
				await chain_effect_done
				follow = {}
		await _resolve_leave_trigger_window()
		if not game_state.pending_unit_damage_triggers.is_empty(): await _resolve_damage_trigger_window()
	game_state.finish_chain_resolution()
	_refresh_ui()
