class_name DuelArena
extends Control

signal defense_response_selected(unit: UnitInstance)
signal chain_effect_done
signal priority_choice_done

const Enums = preload("res://core/Enums.gd")
const Shift := preload("res://core/PrintShift.gd")
const S12 := preload("res://core/PrintS12.gd")
const PriorityPanel = preload("res://scenes/PriorityPanel.gd")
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
const UIThemeRef = preload("res://core/UITheme.gd")
const GameSettingsRef = preload("res://core/GameSettings.gd")
const SettingsDialogRef = preload("res://scenes/SettingsDialog.gd")
const RulesHelpDialogRef = preload("res://scenes/RulesHelpDialog.gd")
const ScanArtRef = preload("res://scenes/ScanArt.gd")
const OpeningHand = preload("res://scenes/OpeningHand.gd")

var game_state: GameState
var opening_panel: OpeningHand
var effect_choice_open := false
var leave_trigger_window_open := false
var damage_trigger_window_open := false
var response_window_running := false
var _free_mana_btn: Button = null

# 交互状态
var selected_hand_card: CardView = null
var selected_attacker_slot: BoardSlot = null
var attack_drag_source: BoardSlot = null
var attack_drag_started := false
var attack_drag_origin := Vector2.ZERO
var attack_drag_line: Line2D
var attack_drag_glow: Line2D
var attack_drag_head: Polygon2D
var _tilt_progress: float = 0.0
var _tilt_tween: Tween = null
var _hero_target_btn: Button = null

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
var ai_busy := false
var _p0_hp_bar: ProgressBar = null
var _p1_hp_bar: ProgressBar = null

func _strike(start: Vector2,finish: Vector2,amount: int) -> void:
	var spd := GameSettingsRef.get_anim_scale()
	var beam := Line2D.new()
	beam.z_index = 24
	beam.default_color = UIThemeRef.get_palette().accent_bright
	beam.width = 6
	beam.begin_cap_mode = Line2D.LINE_CAP_ROUND
	beam.end_cap_mode = Line2D.LINE_CAP_ROUND
	add_child(beam)
	beam.points = PackedVector2Array([start,start])
	var trail := beam.create_tween()
	trail.tween_method(func(t:float) -> void:
		beam.points = PackedVector2Array([start.lerp(finish,maxf(0,t*1.6-0.6)),start.lerp(finish,t)])
	,0.0,1.0,0.26 * spd).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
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
	impact.tween_interval(0.22 * spd)
	impact.tween_property(hit,"modulate:a",1.0,0.09 * spd)
	impact.parallel().tween_property(hit,"position:y",hit.position.y-42,0.55 * spd).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	impact.tween_property(hit,"modulate:a",0.0,0.2 * spd)
	impact.tween_callback(hit.queue_free)

func _fly_card(card: CardData,origin: Vector2,slot: BoardSlot,covered: bool = false) -> void:
	var spd := GameSettingsRef.get_anim_scale()
	var face := TextureRect.new()
	var face_tex := BoardSlot.CARD_BACK if covered else CardDatabase.get_art_texture(card)
	if face_tex != null:
		face.texture = face_tex
	else:
		ScanArtRef.render(face, card.id, true)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.size = Vector2(135,191)
	face.pivot_offset = face.size/2
	face.position = origin - face.pivot_offset
	face.z_index = 22
	add_child(face)
	var fly := face.create_tween()
	fly.tween_property(face,"position",slot.get_global_rect().get_center()-face.pivot_offset,0.36 * spd).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	fly.parallel().tween_property(face,"scale",Vector2.ONE*0.75,0.36 * spd)
	fly.tween_property(face,"modulate:a",0.0,0.17 * spd)
	fly.tween_callback(face.queue_free)


var details := RichTextLabel.new()
var activation_scroll := ScrollContainer.new()
var activation_panel := VBoxContainer.new()
var inspected_card: CardData
var inspected_zone := ""
var inspected_owner_id := 0
var _inspected_unit: UnitInstance
var _inspect_after_chain: UnitInstance

func _preview(c: CardData, owner_id: int = 0) -> void:
	if game_state.print_mode and c:
		inspected_card = c
		inspected_owner_id = owner_id
		preview.set_meta("scan","")
		var tex := CardDatabase.get_art_texture(c)
		if tex != null:
			preview.texture = tex
		else:
			preview.texture = null
			ScanArtRef.render(preview, c.id, false)
		$SidePanel/PanelTitle.text = "%s    ·    %s%s" % [c.id,c.card_name,("    /    "+_zone_label(inspected_zone)) if not inspected_zone.is_empty() else ""]
		details.clear()
		for line: String in [_card_header(c),c.effect_text]:
			if not line.is_empty():
				details.add_text(line+"\n")
		if not c.flavor_text.is_empty():
			details.push_color(Color("ebcd93"))
			details.add_text(c.flavor_text)
			details.pop()
		details.scroll_to_line(0)
		preview.show()
		preview.modulate = Color.WHITE
		btn_draw_card.disabled = false
		details.show()
		log_text.hide()
		activation_scroll.show()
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
		if card.has_soul_arm:
			stats += " (武装 +%d/+%d)" % [card.arm_ap_bonus, card.arm_dp_bonus]
	var traits := " / ".join(card.subtypes)
	return "%s  ·  %s%s%s" % [kind,_format_card_threshold_requirement(card),stats,"  ·  "+traits if not traits.is_empty() else ""]

func _zone_label(zone: String) -> String:
	match zone:
		"hand": return "手牌"
		"field": return "战场"
		"graveyard": return "墓地"
		"removed": return "移出游戏"
		"mana": return "法力区"
		_: return zone

func _hide_inspector() -> void:
	inspected_card = null
	_inspected_unit = null
	inspected_zone = ""
	inspected_owner_id = 0
	# Web 卡图可能在手调、选牌或切回战报之后才到达。
	preview.set_meta("scan","")
	preview.hide()
	if game_state and game_state.print_mode:
		btn_draw_card.disabled = true
	details.hide()
	activation_panel.hide()
	activation_scroll.hide()
	log_text.show()
	$SidePanel/PanelTitle.text = "对战记录"

func _zone_activation_options(card: CardData, zone: String, owner_id: int = 0, index: int = -1) -> Dictionary:
	if not game_state or not game_state.print_mode or owner_id != 0 or game_state.normal_actions_blocked() or card == null:
		return {}
	return PrintDuel.zone_activation_options(game_state,owner_id,card,zone,index)

func _pile_zone_key(title: String) -> String:
	match title:
		"墓地": return "graveyard"
		"移出游戏": return "removed"
		"魔法区": return "field"
		"法力石": return "mana"
		"额外卡组": return "extra"
		_: return ""

func _add_inspector_action(label: String, action: Callable) -> void:
	var button := Button.new()
	button.text = label
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.custom_minimum_size.y = 44
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	activation_panel.add_child(button)
	button.pressed.connect(func() -> void: action.call())

func _gui_input(event: InputEvent) -> void:
	_dismiss_inspector_if_blank(event)

func _unhandled_input(event: InputEvent) -> void:
	_dismiss_inspector_if_blank(event)

func _dismiss_inspector_if_blank(event: InputEvent) -> void:
	if inspected_card == null or effect_choice_open or response_window_running:
		return
	var clicked: bool = (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or (event is InputEventScreenTouch and event.pressed)
	if not clicked:
		return
	var pos: Vector2 = event.global_position if event is InputEventMouseButton else event.position
	if $SidePanel.get_global_rect().has_point(pos) or $ActionControls.get_global_rect().has_point(pos):
		return
	selected_hand_card = null
	selected_attacker_slot = null
	for child: Node in hand_container.get_children():
		if child is CardView:
			child.mark_selected(false)
	_clear_slot_highlights()
	_hide_inspector()
	if game_state and game_state.print_mode:
		btn_charge_mana.text = "起动技能"
		btn_charge_mana.tooltip_text = "选中己方场上单位后起动其技能"

func _refresh_inspector_actions(card: CardData, zone: String, owner_id: int = 0) -> void:
	for child: Node in activation_panel.get_children():
		activation_panel.remove_child(child)
		child.queue_free()
	var options := _zone_activation_options(card,zone,owner_id)
	if zone == "field" and _inspected_unit and _inspected_unit.card_data == card and _inspected_unit.owner_id == 0 and owner_id == 0 and not game_state.normal_actions_blocked():
		options = PrintDuel.activation_options(game_state,_inspected_unit)
	var can_offer_hand_action := zone == "hand" and owner_id == 0 and selected_hand_card and selected_hand_card.card_data == card
	var status_text := ""
	if zone == "field" and card.id.begins_with("S12-") and owner_id >= 0 and owner_id <= 1:
		for unit:UnitInstance in game_state.boards[owner_id].get_attack_units()+game_state.boards[owner_id].get_guard_units():
			if unit.card_data == card:
				status_text = S12.status_text(game_state,unit)
				break
	activation_scroll.show()
	activation_panel.show()
	if options.is_empty() and not can_offer_hand_action and status_text.is_empty():
		return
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
	for option: Variant in options.keys():
		var button := Button.new()
		button.text = str(option)
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.custom_minimum_size.y = 80 if _inspected_unit and _inspected_unit.face_down else 46
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		activation_panel.add_child(button)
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
	for unit: UnitInstance in board.face_up_units():
		if unit.card_data == card:
			_inspected_unit = unit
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
const PILES := ["墓地","移出游戏","额外卡组"]
@onready var battlefield: Control = $MainBattlefield

func _tilt(enabled: bool) -> void:
	var target := 1.0 if enabled else 0.0
	if _tilt_tween:
		_tilt_tween.kill()
	if DisplayServer.get_name() == "headless":
		_apply_tilt_frame(target)
		return
	_tilt_tween = create_tween()
	_tilt_tween.tween_method(_apply_tilt_frame, _tilt_progress, target, 0.28 * GameSettingsRef.get_anim_scale()).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _apply_tilt_frame(t: float) -> void:
	_tilt_progress = clampf(t, 0.0, 1.0)
	battlefield.pivot_offset = battlefield.size * 0.5
	var y_factor := lerpf(1.0, 0.78, _tilt_progress)
	battlefield.scale.y = y_factor
	# 远排更窄更靠内，近排更宽，配合每张卡牌自身的梯形单点透视 Shader
	var ranks := [p1_defense_row, p1_attack_row, p0_attack_row, p0_defense_row]
	var row_scales := [0.76, 0.85, 0.95, 1.05]
	var depth_biases := [0.22, 0.18, 0.14, 0.10]
	for i in ranks.size():
		var row: Control = ranks[i]
		row.pivot_offset = row.size * 0.5
		row.scale.x = lerpf(1.0, row_scales[i], _tilt_progress)
		row.scale.y = lerpf(1.0, 0.88 + i * 0.045, _tilt_progress)
		for s_idx in row.get_child_count():
			var slot := row.get_child(s_idx) as BoardSlot
			if slot:
				var lane := float(s_idx - 1) # -1 左, 0 中, +1 右
				slot.set_perspective(_tilt_progress, depth_biases[i], lane)
	arena_mat.projection = y_factor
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
	for p in 2:
		var m_lbl: Label = [p0_magic_panel_label, p1_magic_panel_label][p]
		m_lbl.mouse_filter = Control.MOUSE_FILTER_STOP
		m_lbl.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		m_lbl.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
				_show_pile(p, false, "魔法区")
		)
	hand_container.sort_children.connect(_fan_hand)
	var home := Button.new()
	home.text = "主菜单"
	home.pressed.connect(func() -> void:
		_confirm_leave_duel("返回主菜单", "当前对局尚未结束，确定要退出并返回主菜单吗？", func() -> void:
			get_tree().change_scene_to_file("res://scenes/Home.tscn")
		)
	)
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
	GameSettingsRef.load_settings()
	UIThemeRef.apply_to(self)
	var bus := get_node_or_null("/root/EventBus") if is_inside_tree() else null
	if bus and bus.has_signal("theme_changed"):
		bus.theme_changed.connect(func(tid: String) -> void:
			UIThemeRef.apply_to(self, tid)
			_apply_arena_details_style()
		)
	_build_hud()
	_setup_arena_polish()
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
	activation_scroll.anchor_left = activation_panel.anchor_left
	activation_scroll.anchor_right = activation_panel.anchor_right
	activation_scroll.anchor_top = activation_panel.anchor_top
	activation_scroll.anchor_bottom = activation_panel.anchor_bottom
	activation_scroll.offset_left = 14
	activation_scroll.offset_right = -14
	activation_scroll.offset_top = 650
	activation_scroll.offset_bottom = -14
	activation_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	activation_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	activation_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	activation_panel.add_theme_constant_override("separation",5)
	if not activation_scroll.get_parent():
		$SidePanel.add_child(activation_scroll)
		activation_scroll.add_child(activation_panel)
	activation_scroll.hide()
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
		_bind_pile(p0_mana_label,0,true)
		_bind_pile(p1_mana_label,1,true)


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
	_close_opening_panel()
	_inspect_after_chain = null
	CardDatabase.initialize()
	field_samples.fill(-1)
	arena_mat.spotlight(null)
	game_state = GameState.new()
	var m_mode := str(GameSettingsRef.get_val("mana_rule_mode", "standard"))
	game_state.allow_free_mana = (m_mode == "free_mana")
	game_state.allow_extra_stone = (m_mode == "extra_stone")
	details.hide()
	ai_opponent_toggle.button_pressed = get_tree().get_meta("auto_rival",true) if is_inside_tree() else true
	
	# 检查玩家是否在卡组构筑器指定了出战卡组
	var active_deck_info: Dictionary = DeckManager.load_deck_from_file("__active_duel_deck__")
	var saved: bool = active_deck_info.success and DeckManager.validate_deck(active_deck_info.main,active_deck_info.extra).is_legal
	if not is_running_story and (not saved or CardData.is_print_id(str(active_deck_info.main[0]))):
		var ids: Array = active_deck_info.main if saved else DeckManager.get_preset_decks()["M1 · 赤炎"].main
		var rival := PrintDuel.start(game_state,ids,GameSettingsRef.opening_hand_preference())
		for id: String in (active_deck_info.extra if saved else DeckManager.get_preset_decks()["M1 · 赤炎"].extra):
			game_state.extra_deck[0].append(CardDatabase.get_card(id))
		btn_charge_mana.text = "起动技能"
		btn_draw_card.text = "查看大图"
		btn_story_demo.text = "重新开局"
		details.show()
		log_text.offset_top = 52
		_add_log("实卡练习 · 对手 " + rival)
		if not ai_opponent_toggle.button_pressed:
			_add_log("单机练习 · 对手回合按 AI 代打，或按结束回合让对手跳过行动。")
		_add_log("先选手牌充为魂石，再点空位部署。仅结算选牌提示列出的效果。")
		_show_opening_panel()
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
	if is_running_story:
		# 剧情将自行装配固定手牌，不能被交互提示打断。
		for p in 2:
			for i in 5: game_state.draw_card(p)
		game_state.start_turn()
		_show_turn_start()
	else:
		game_state.deal_opening_hands(5)
		_show_opening_panel()

func _show_opening_panel() -> void:
	if game_state.is_game_over:
		_refresh_ui()
		return
	_hide_inspector()
	hand_container.hide()
	_refresh_wing_panels()
	turn_label.text = "对局准备"
	phase_label.text = "起手换牌"
	focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED
	opening_panel = OpeningHand.new()
	add_child(opening_panel)
	opening_panel.decided.connect(_on_opening_decision)
	opening_panel.player_ready.connect(_on_opening_ready)
	opening_panel.show_hand(0, game_state.hand[0])

func _on_opening_decision(player: int, redraw: bool) -> void:
	if not opening_panel or not game_state.choose_opening_hand(player, redraw): return
	_log_opening_decision(player, redraw)
	if player == 0 and ai_opponent_toggle.button_pressed:
		var ai_redraw := BattleAI.wants_opening_redraw(game_state.hand[1])
		game_state.choose_opening_hand(1, ai_redraw)
		_log_opening_decision(1, ai_redraw)
		_on_opening_ready(0)
	elif redraw:
		opening_panel.show_hand(player, game_state.hand[player], true)
	else:
		opening_panel.handoff(1 - player)

func _log_opening_decision(player: int, redraw: bool) -> void:
	_add_log(("先手" if player == 0 else "后手") + ("整手重抽" if redraw else "保留手牌"))

func _on_opening_ready(player: int) -> void:
	if player == 1:
		opening_panel.show_hand(1, game_state.hand[1])
		return
	_close_opening_panel()
	_show_turn_start()

## 先完成回合开始触发，再开放抽牌前响应。剧情双方按脚本让过。
func _show_turn_start() -> void:
	if game_state.is_game_over:
		_refresh_ui()
		return
	if game_state.current_phase != Enums.Phase.TURN_START or response_window_running: return
	if is_running_story:
		while not game_state.pending_turn_start.is_empty() and not game_state.is_game_over:
			BattleAI.resolve_turn_start_effect(game_state)
		game_state.pass_response_priority(game_state.active_player_id)
		game_state.pass_response_priority(1-game_state.active_player_id)
		_refresh_ui()
		return
	_clear_slot_highlights()
	_refresh_ui()
	var blocker := _block_turn_input("TurnStartBlocker")
	if not game_state.pending_leave_triggers.is_empty() or not game_state.pending_unit_damage_triggers.is_empty():
		await _resolve_damage_trigger_window()
	while not game_state.pending_turn_start.is_empty() and not game_state.is_game_over:
		var event := game_state.pending_turn_start[0]
		if _is_ai_priority_player(event.owner_id):
			BattleAI.resolve_turn_start_effect(game_state)
		else:
			_choose_effect(event.card,game_state.turn_start_options(),false,chain_effect_done.emit)
			await chain_effect_done
		if not game_state.pending_leave_triggers.is_empty() and not game_state.is_game_over:
			await _resolve_leave_trigger_window()
		_add_log("P%d 回合开始 · %s 已处理" % [event.owner_id,event.card.card_name])
		_refresh_ui()
	await _response_window("回合开始 · 抽牌前")
	_release_turn_input(blocker)
	if not game_state.is_game_over:
		_add_log("先手首回合不抽牌" if game_state.skips_turn_draw() else "P%d 通常抽牌 1 张" % game_state.active_player_id)
	_refresh_ui()

func _close_opening_panel() -> void:
	if not opening_panel: return
	remove_child(opening_panel)
	opening_panel.queue_free()
	opening_panel = null
	focus_behavior_recursive = FOCUS_BEHAVIOR_INHERITED
	hand_container.show()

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

func _confirm_leave_duel(title_txt: String, msg_txt: String, on_confirm: Callable) -> void:
	if game_state == null or game_state.is_game_over:
		on_confirm.call()
		return
	var dlg := ConfirmationDialog.new()
	dlg.title = title_txt
	dlg.dialog_text = msg_txt
	dlg.ok_button_text = "确定离开"
	dlg.cancel_button_text = "继续对局"
	dlg.confirmed.connect(func() -> void:
		dlg.queue_free()
		on_confirm.call()
	)
	dlg.canceled.connect(func() -> void: dlg.queue_free())
	add_child(dlg)
	dlg.popup_centered()

func _on_deck_builder_pressed() -> void:
	_confirm_leave_duel("前往卡组构筑", "当前对局尚未结束，确定要离开并前往卡组构筑吗？", func() -> void:
		get_tree().change_scene_to_file("res://scenes/DeckBuilder.tscn")
	)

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
	if _p0_hp_bar:
		_p0_hp_bar.value = clampi(game_state.player_hp[0], 0, 30)
	if _p1_hp_bar:
		_p1_hp_bar.value = clampi(game_state.player_hp[1], 0, 30)
	
	p0_mana_label.text = "法力区  %d" % game_state.mana_zone[0].size()
	p1_mana_label.text = "法力区  %d" % game_state.mana_zone[1].size()
	
	turn_label.text = "回合 %d (%s)" % [game_state.current_turn, "己方行动" if game_state.active_player_id == 0 else "对手行动"]
	phase_label.text = "行动阶段"
	if game_state.print_mode:
		var is_story_mode := is_inside_tree() and str(get_tree().get_meta("game_mode", "free")) == "story"
		phase_label.text = "剧情 · 序章" if is_story_mode else ("自由 · 人机" if ai_opponent_toggle.button_pressed else "自由 · 沙盒")
	match game_state.current_phase:
		Enums.Phase.TURN_START: phase_label.text = "抽牌前"
		Enums.Phase.END, Enums.Phase.END_EFFECTS: phase_label.text = "结束阶段"
		Enums.Phase.HAND_ADJUST: phase_label.text = "手牌调整"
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
		var f0_tag := "  (自由+%d)" % game_state.free_mana_count[0] if game_state.allow_free_mana and game_state.free_mana_count[0] > 0 else ""
		var has_stone_act := false
		for si in game_state.stones[0].size():
			if not PrintDuel.stone_options(game_state, 0, si).is_empty():
				has_stone_act = true
				break
		p0_mana_label.text = "法力区  %d%s" % [game_state.mana_zone[0].size(),"  ·  可起动" if has_stone_act else ""]
		var sa_tag := "\n点选灵石起动" if has_stone_act else ""
		p0_mana_panel_label.text = "◇  %d  ·  %s%s%s" % [game_state.mana_zone[0].size(), p0_mana_summary, f0_tag, sa_tag]
	if p1_mana_panel_label != null:
		var f1_tag := "  (自由+%d)" % game_state.free_mana_count[1] if game_state.allow_free_mana and game_state.free_mana_count[1] > 0 else ""
		p1_mana_panel_label.text = "◇  %d  ·  %s%s" % [game_state.mana_zone[1].size(), p1_mana_summary, f1_tag]
	if _free_mana_btn != null:
		if game_state.allow_free_mana:
			_free_mana_btn.visible = true
			_free_mana_btn.text = "挑选法力"
			_free_mana_btn.tooltip_text = "任选一种属性增加 1 点法力，与手牌充能共享每回合 1 次。"
			_free_mana_btn.disabled = not game_state.can_use_free_mana(0)
		elif game_state.allow_extra_stone:
			_free_mana_btn.visible = true
			var s_cnt := game_state.get_extra_mana_stones(0).size()
			_free_mana_btn.text = "额外下石 (%d)" % s_cnt
			_free_mana_btn.tooltip_text = "从额外卡组放置纯法力石，与手牌充能共享每回合 1 次。" if s_cnt > 0 else "请先在构筑中把纯法力石加入额外卡组。本局仍可以手牌充能。"
			_free_mana_btn.disabled = not game_state.can_use_extra_stone(0)
		else:
			_free_mana_btn.visible = false
	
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
		var ds0 := "  ·  命运之海 %d" % game_state.destiny_sea[0].size() if (game_state.destiny_sea_active[0] or not game_state.destiny_sea[0].is_empty()) else ""
		p0_magic_panel_label.text = "魔法  %d / 3%s%s" % [m0_count,m0_summary,ds0]
		p0_magic_panel_label.tooltip_text = "己方持续魔法区（点击查看/起动） · 在场 %d / 3%s%s" % [m0_count,m0_summary,ds0]
		p0_magic_panel_label.modulate = Color(1,1,1,0.68)
	if p1_magic_panel_label != null:
		var m1_count: int = 0
		var m1_names := PackedStringArray()
		for m in game_state.boards[1].magic_slots:
			if m != null:
				m1_count += 1
				m1_names.append(m.card_name)
		var m1_summary := " · " + " / ".join(m1_names) if not m1_names.is_empty() else ""
		var ds1 := "  ·  命运之海 %d（非公开）" % game_state.destiny_sea[1].size() if (game_state.destiny_sea_active[1] or not game_state.destiny_sea[1].is_empty()) else ""
		p1_magic_panel_label.text = "魔法  %d / 3%s%s" % [m1_count,m1_summary,ds1]
		p1_magic_panel_label.tooltip_text = "对手持续魔法区 · 在场 %d / 3%s%s" % [m1_count,m1_summary,ds1]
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
	if game_state.print_mode and not game_state.normal_actions_blocked() and not game_state.pending_leave_triggers.is_empty() and not game_state.effect_chain.is_resolving and not effect_choice_open and not leave_trigger_window_open:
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
	var active_attacker: UnitInstance = null
	if selected_attacker_slot and selected_attacker_slot.occupying_unit:
		active_attacker = selected_attacker_slot.occupying_unit
	elif attack_drag_source and attack_drag_source.occupying_unit:
		active_attacker = attack_drag_source.occupying_unit
	var ready := false
	var dmg := 0
	var guard_blocked := false
	if active_attacker:
		var check := CombatResolver.preview_attack(game_state, active_attacker, Enums.TargetType.PLAYER, 0)
		ready = check.success
		if ready:
			dmg = int(check.damage_dealt)
		else:
			guard_blocked = not game_state.boards[1].get_guard_units().is_empty()
	player_attack_target.disabled = not ready
	if ready:
		player_attack_target.text = "直击 · %d" % dmg
	else:
		player_attack_target.text = "玩家直击"
	player_attack_target.modulate = Color("ffb56d") if ready else Color("9ca8b1")
	if is_instance_valid(_hero_target_btn):
		var hp1 := game_state.player_hp[1]
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(12)
		if ready:
			_hero_target_btn.disabled = false
			_hero_target_btn.text = "直接攻击对手  ·  预计 -%d HP  (当前 %d/30)" % [dmg, hp1]
			sb.bg_color = Color(0.55, 0.14, 0.10, 0.94)
			sb.border_color = Color("ffd36e")
			sb.set_border_width_all(3)
			sb.shadow_color = Color(1.0, 0.42, 0.18, 0.55)
			sb.shadow_size = 12
			_hero_target_btn.add_theme_color_override("font_color", Color("fff2c6"))
		elif guard_blocked:
			_hero_target_btn.disabled = true
			_hero_target_btn.text = "对手受防守区护卫保护  ·  HP %d / 30" % hp1
			sb.bg_color = Color(0.08, 0.16, 0.26, 0.88)
			sb.border_color = Color("5aa8e8")
			sb.set_border_width_all(2)
			_hero_target_btn.add_theme_color_override("font_color", Color("a8d4f5"))
		else:
			_hero_target_btn.disabled = true
			_hero_target_btn.text = "对手领袖区  ·  HP %d / 30" % hp1
			sb.bg_color = Color(0.07, 0.11, 0.18, 0.78)
			sb.border_color = Color(UIThemeRef.get_palette().accent, 0.45)
			sb.set_border_width_all(1)
			_hero_target_btn.add_theme_color_override("font_color", UIThemeRef.get_palette().text_muted)
		_hero_target_btn.add_theme_stylebox_override("normal", sb)
		_hero_target_btn.add_theme_stylebox_override("disabled", sb)
		var hover_sb := sb.duplicate() as StyleBoxFlat
		hover_sb.bg_color = sb.bg_color.lightened(0.14)
		_hero_target_btn.add_theme_stylebox_override("hover", hover_sb)

func _on_charge_mana_pressed() -> void:
	if game_state.normal_actions_blocked(): return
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
		if unit == null and inspected_zone == "field" and _inspected_unit and _inspected_unit.owner_id == 0:
			unit = _inspected_unit
		if unit == null and inspected_card != null and inspected_owner_id == 0:
			if inspected_zone == "field":
				for cand: UnitInstance in game_state.boards[0].get_attack_units() + game_state.boards[0].get_guard_units():
					if cand.card_data == inspected_card or cand.card_data.id == inspected_card.id:
						unit = cand
						break
				if unit == null:
					var magic_opts := PrintDuel.zone_activation_options(game_state, 0, inspected_card, "field")
					if not magic_opts.is_empty():
						_choose_effect(inspected_card, magic_opts, true, Callable(), false, null, true, true, 0, "field")
						return
			elif inspected_zone in ["hand", "graveyard", "removed"]:
				var z_opts := PrintDuel.zone_activation_options(game_state, 0, inspected_card, inspected_zone)
				if not z_opts.is_empty():
					_choose_effect(inspected_card, z_opts, true, Callable(), false, null, true, inspected_zone != "hand", 0, inspected_zone)
					return
		if unit == null:
			_add_log("先选中己方场上一张卡牌，再起动它的效果")
			$SidePanel/PanelTitle.text = "请先点击己方场上单位再起动技能"
			return
		var choices := PrintDuel.activation_options(game_state,unit)
		var preserve_details := inspected_card == unit.card_data
		var previous_zone := inspected_zone
		var previous_owner := inspected_owner_id
		_clear_attack_selection_for_effect()
		if not choices.is_empty():
			_choose_effect(unit.card_data,choices,true,Callable(),false,null,preserve_details,true,0,"field")
			return
		if unit.face_down:
			_add_log("埋伏须在进场回合之后，于己方行动阶段且连锁为空时翻开。")
			return
		var act_msg := PrintDuel.activate(game_state,unit)
		_add_log(act_msg)
		_refresh_ui()
		if preserve_details:
			_restore_inspector(unit.card_data,previous_owner,previous_zone)
			if not act_msg.is_empty():
				$SidePanel/PanelTitle.text = act_msg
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
	
	_place_stone(selected_hand_card.card_data)

func _place_stone(card: CardData, from_extra: bool = false) -> void:
	if not game_state.print_mode:
		if game_state.place_card_as_mana(0,card): _refresh_ui()
		return
	var action := game_state.mana_placement(0,card,from_extra)
	if not action.is_valid() or game_state.normal_actions_blocked():
		_add_log("需在己方行动阶段、连锁为空且本回合未充能时放置法力石。")
		return
	var label := "额外卡组放石" if from_extra else "手牌充为灵石"
	_queue_chain_callable(card,label+" · "+_get_element_name(card.primary_element),action,0,"extra_stone" if from_extra else "hand_stone")

func _on_draw_card_pressed() -> void:
	if game_state.normal_actions_blocked(): return
	if game_state.print_mode:
		if inspected_card == null and preview.texture == null:
			_add_log("先点选一张卡牌，再查看大图")
			return
		var panel := Button.new()
		panel.z_index = 40
		add_child(panel)
		panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if preview.texture != null:
			panel.icon = preview.texture
		elif inspected_card != null:
			ScanArtRef.render(panel, inspected_card.id, false)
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
	if game_state.normal_actions_blocked() or response_window_running: return
	if game_state.print_mode:
		btn_charge_mana.text = "施放 / 起动"
		btn_charge_mana.tooltip_text = "对选中的手牌起动、施放或进入目标选择"
		inspected_zone = "hand"
		_preview(card_view.card_data,0)
		if game_state.active_player_id != 0 or game_state.is_game_over: return
	for child: CardView in hand_container.get_children():
		child.mark_selected(child == card_view)
	selected_hand_card = card_view
	selected_attacker_slot = null
	_clear_slot_highlights()
	_refresh_inspector_actions(card_view.card_data,"hand")
	
	var private_selection := game_state.print_mode and card_view.card_data.has_ambush
	if not private_selection:
		var cost_desc: String = _format_card_threshold_requirement(card_view.card_data)
		_add_log("选中手牌: 【%s】 (门槛需求: %s)" % [card_view.card_data.card_name, cost_desc])
	
	# 提示手牌既可部署，亦可拖入法力区转化为法力石
	if not game_state.has_placed_mana_this_turn and not private_selection:
		_add_log("[color=cyan]也可拖至左翼法力区，或点「手牌充能」放置一张%s属性法力石。[/color]" % _get_element_name(card_view.card_data.primary_element))
	
	# 高亮己方合法的空槽位
	if game_state.print_mode:
		if not private_selection: _add_log(PrintDuel.support(card_view.card_data))
		var shifting := not Shift.choices(game_state,0,card_view.card_data).is_empty()
		btn_direct_attack.visible = shifting or PrintDuel.has_menu(card_view.card_data)
		btn_direct_attack.text = "变幻" if shifting else ("施放魔法" if btn_direct_attack.visible else "直接攻击")
		for slot: BoardSlot in p0_atk_slots + p0_def_slots:
			if _can_deploy(card_view.card_data,slot):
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
	if game_state.normal_actions_blocked() or game_state.is_game_over or game_state.active_player_id != 0:
		card_view.return_home()
		return
	# 核心机制 1: 拖拽到己方法力区转化为法力石
	if p0_mana_panel != null and p0_mana_panel.get_global_rect().has_point(drop_pos):
		if game_state.has_placed_mana_this_turn:
			_add_log("[color=red]每回合限充能 1 张法力石！[/color]")
		else:
			card_view.return_home()
			_place_stone(card_view.card_data)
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
		if result == Enums.ActionResult.SUCCESS or _can_cover_here(card_view.card_data,target_slot):
			card_view.return_home()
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
		if slot.occupying_unit and slot.occupying_unit.face_down and slot.slot_owner_id == 1:
			_hide_inspector()
			arena_mat.spotlight(null)
			if selected_attacker_slot and not game_state.normal_actions_blocked() and game_state.active_player_id == 0:
				_execute_attack_on_slot(selected_attacker_slot,slot)
			else:
				_add_log("对方埋伏 · 盖放期间不能查看或指定为普通效果的目标。")
			return
		if slot.occupying_unit:
			_inspected_unit = slot.occupying_unit
			inspected_zone = "field"
			_preview(slot.occupying_unit.card_data,slot.slot_owner_id)
			arena_mat.spotlight(preview.texture)
			if slot.occupying_unit.face_down:
				selected_hand_card = null
				_clear_attack_selection_for_effect()
				var can_flip := PrintDuel.Ambush.can_flip(game_state,slot.occupying_unit)
				btn_charge_mana.text = "翻开埋伏" if can_flip else "已盖放"
				btn_charge_mana.tooltip_text = "进场回合之后，可在己方行动阶段且连锁为空时翻开。"
				if not can_flip: details.add_text("\n\n"+btn_charge_mana.tooltip_text)
				return
		if game_state.normal_actions_blocked() or game_state.active_player_id != 0 or game_state.is_game_over: return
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

func _can_cover_here(card: CardData, slot: BoardSlot) -> bool:
	return card.has_ambush and ActionValidator.can_play_card(game_state,0,card,slot.zone_type,slot.slot_index,true) == Enums.ActionResult.SUCCESS

func _can_deploy(card: CardData, slot: BoardSlot) -> bool:
	return ActionValidator.can_play_card(game_state,0,card,slot.zone_type,slot.slot_index) == Enums.ActionResult.SUCCESS or _can_cover_here(card,slot)

func _resolve_deployment(card: CardData, slot: BoardSlot, origin: Vector2, covered: bool) -> Dictionary:
	if not PrintDuel.deploy(game_state,0,card,slot.zone_type,slot.slot_index,true,[],covered):
		_add_log("部署条件已改变，卡牌留在手牌。")
		return {}
	_fly_card(card,origin,slot,covered)
	if covered: return {}
	_add_log("部署 " + card.card_name + " · " + PrintDuel.support(card))
	var board := game_state.boards[0]
	var row := board.attack_slots if slot.zone_type == Enums.ZoneType.ATTACK_ZONE else board.defense_slots
	return PrintDuel.entry_options(game_state,row[slot.slot_index])

func _deploy_card_to_slot(card: CardData, slot: BoardSlot) -> void:
	if game_state.print_mode:
		var source := selected_hand_card.get_global_rect().get_center() if selected_hand_card else hand_container.get_global_rect().get_center()
		var dest := "%s区 %d" % ["攻击" if slot.zone_type == Enums.ZoneType.ATTACK_ZONE else "防守",slot.slot_index+1]
		var choices := {}
		if ActionValidator.can_play_card(game_state,0,card,slot.zone_type,slot.slot_index) == Enums.ActionResult.SUCCESS:
			choices["部署至"+dest] = _resolve_deployment.bind(card,slot,source,false)
		if _can_cover_here(card,slot):
			choices["埋伏盖放 · "+dest] = _resolve_deployment.bind(card,slot,source,true)
		if choices.is_empty():
			_add_log("无法部署，请检查卡类、门槛、唯一与回合次数")
		elif card.has_ambush:
			_choose_effect(card,choices,true,Callable(),false,null,false,true,0,"hand")
		else:
			_queue_chain_callable(card,choices.keys()[0],choices.values()[0],0,"hand")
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

func _battle_stone_response(attacker: UnitInstance, kind: Enums.TargetType, slot: int, interceptor: UnitInstance = null, automatic: bool = true) -> bool:
	var state := game_state
	if not PrintDuel.Stones.Legacy.begin_battle(state,attacker,kind,slot,interceptor,automatic): return true
	var original: UnitInstance = null
	if kind != Enums.TargetType.PLAYER:
		var other := state.boards[1-attacker.owner_id]
		original = other.defense_slots[slot] if kind == Enums.TargetType.DEFENSE_ZONE else other.attack_slots[slot]
	await _response_window("战斗响应 · " + attacker.card_data.card_name + " 正在攻击")
	if state != game_state: return false
	if PrintDuel.Stones.Legacy.end_battle(state,kind,slot,original): return true
	_add_log("战斗对象已变化，本次攻击结束。")
	_refresh_ui()
	return false

func _execute_attack_on_slot(attacker_slot: BoardSlot, target_slot: BoardSlot, skip_trigger: bool = false) -> void:
	var atk_unit: UnitInstance = attacker_slot.occupying_unit
	if not atk_unit: return
	var target_kind := Enums.TargetType.DEFENSE_ZONE if target_slot.zone_type == Enums.ZoneType.DEFENSE_ZONE else Enums.TargetType.ATTACK_ZONE
	if game_state.print_mode and not skip_trigger and atk_unit:
		var legal := CombatResolver.preview_attack(game_state,atk_unit,target_kind,target_slot.slot_index)
		if legal.success:
			var triggers := PrintDuel.attack_trigger_options(game_state,atk_unit)
			if not triggers.is_empty():
				_choose_effect(atk_unit.card_data,triggers,false,Callable(self,"_continue_slot_attack").bind(attacker_slot,target_slot),false,atk_unit)
				return
	if not await _battle_stone_response(atk_unit,target_kind,target_slot.slot_index): return
	var report: Dictionary = CombatResolver.resolve_combat(
		game_state,
		atk_unit,
		target_kind,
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
	var origin := selected_attacker_slot
	var attacker: UnitInstance = origin.occupying_unit
	if not attacker: return
	if game_state.print_mode and not skip_trigger and attacker:
		var legal := CombatResolver.preview_attack(game_state,attacker,Enums.TargetType.PLAYER,0)
		if legal.success:
			var triggers := PrintDuel.attack_trigger_options(game_state,attacker)
			if not triggers.is_empty():
				_choose_effect(attacker.card_data,triggers,false,Callable(self,"_continue_direct_attack").bind(selected_attacker_slot),false,attacker)
				return
	
	if not await _battle_stone_response(attacker,Enums.TargetType.PLAYER,0): return
	var report: Dictionary = CombatResolver.resolve_combat(
		game_state,
		attacker,
		Enums.TargetType.PLAYER,
		0
	)
	
	if report.success:
		if report.get("target_unit"):
			var target: BoardSlot = (p1_def_slots if report.target_unit.current_zone == Enums.ZoneType.DEFENSE_ZONE else p1_atk_slots)[report.target_unit.slot_index]
			_strike(origin.get_global_rect().get_center(),target.get_global_rect().get_center(),report.damage_to_defender)
			_add_log("🛡️ 【%s】发动防守，拦截了直击" % report.target_unit.card_data.card_name)
		else:
			_strike(origin.get_global_rect().get_center(),p1_hp_label.get_global_rect().get_center(),report.damage_dealt)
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
	if opening_panel or (game_state and game_state.normal_actions_blocked()): return
	if not game_state or ai_busy or effect_choice_open or response_window_running or get_node_or_null("PileView") != null: return
	if has_node("FreeManaPickerOverlay") or has_node("ExtraStonePickerOverlay"): return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var mpos: Vector2 = event.position
		if event.pressed:
			attack_drag_source = _own_slot_at(mpos)
			attack_drag_started = false
			attack_drag_origin = mpos
		elif attack_drag_source:
			if attack_drag_started:
				_handle_attack_drop(mpos)
			_clear_attack_drag_visuals()
			attack_drag_source = null
			attack_drag_started = false
			_sync_player_attack_target()
	elif event is InputEventMouseMotion and attack_drag_source:
		var mpos: Vector2 = event.position
		if not attack_drag_started and mpos.distance_to(attack_drag_origin) >= 16.0:
			_begin_attack_drag(attack_drag_source)
		if attack_drag_started:
			_update_attack_drag_visuals(mpos)
	elif event is InputEventScreenTouch:
		if event.pressed:
			attack_drag_source = _own_slot_at(event.position)
			attack_drag_started = false
			attack_drag_origin = event.position
		elif attack_drag_source:
			if attack_drag_started:
				_handle_attack_drop(event.position)
			_clear_attack_drag_visuals()
			attack_drag_source = null
			attack_drag_started = false
			_sync_player_attack_target()
	elif event is InputEventScreenDrag and attack_drag_source:
		if not attack_drag_started and event.position.distance_to(attack_drag_origin) >= 22.0:
			_begin_attack_drag(attack_drag_source)
		if attack_drag_started:
			_update_attack_drag_visuals(event.position)

func _own_slot_at(pos: Vector2) -> BoardSlot:
	for slot: BoardSlot in p0_atk_slots + p0_def_slots:
		if slot.occupying_unit and not slot.occupying_unit.face_down and slot.get_global_rect().has_point(pos):
			return slot
	return null

func _handle_attack_drop(pos: Vector2) -> void:
	if not attack_drag_source or not attack_drag_source.occupying_unit:
		return
	for slot: BoardSlot in p1_atk_slots + p1_def_slots:
		if slot.occupying_unit and slot.get_global_rect().has_point(pos):
			_execute_attack_on_slot(attack_drag_source,slot)
			return
	if p1_hp_label.get_global_rect().has_point(pos) or player_attack_target.get_global_rect().has_point(pos) or (is_instance_valid(_hero_target_btn) and _hero_target_btn.get_global_rect().has_point(pos)):
		selected_attacker_slot = attack_drag_source
		_on_direct_attack_pressed()
		return

func _begin_attack_drag(source: BoardSlot) -> void:
	attack_drag_started = true
	selected_attacker_slot = source
	_highlight_valid_attack_targets()
	_sync_player_attack_target()
	attack_drag_glow = Line2D.new()
	attack_drag_glow.z_index = 29
	attack_drag_glow.width = 14
	attack_drag_glow.default_color = Color(1.0, 0.55, 0.18, 0.34)
	attack_drag_glow.begin_cap_mode = Line2D.LINE_CAP_ROUND
	attack_drag_glow.end_cap_mode = Line2D.LINE_CAP_ROUND
	add_child(attack_drag_glow)
	attack_drag_line = Line2D.new()
	attack_drag_line.z_index = 30
	attack_drag_line.width = 5
	attack_drag_line.default_color = Color("ffda73")
	attack_drag_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	attack_drag_line.end_cap_mode = Line2D.LINE_CAP_ROUND
	add_child(attack_drag_line)
	attack_drag_head = Polygon2D.new()
	attack_drag_head.z_index = 31
	attack_drag_head.polygon = PackedVector2Array([Vector2(18, 0), Vector2(-10, -11), Vector2(-4, 0), Vector2(-10, 11)])
	attack_drag_head.color = Color("ffda73")
	add_child(attack_drag_head)

func _update_attack_drag_visuals(end_pos: Vector2) -> void:
	if not attack_drag_source or not is_instance_valid(attack_drag_line):
		return
	var start_pos := attack_drag_source.get_global_rect().get_center()
	var hovering_target := false
	if (is_instance_valid(_hero_target_btn) and _hero_target_btn.get_global_rect().has_point(end_pos)) or player_attack_target.get_global_rect().has_point(end_pos) or p1_hp_label.get_global_rect().has_point(end_pos):
		hovering_target = true
	else:
		for s: BoardSlot in p1_atk_slots + p1_def_slots:
			if s.occupying_unit and s.get_global_rect().has_point(end_pos):
				hovering_target = true
				break
	var col := Color("ff5947") if hovering_target else Color("ffda73")
	var glow_col := Color(1.0, 0.28, 0.20, 0.48) if hovering_target else Color(1.0, 0.55, 0.18, 0.34)
	attack_drag_line.default_color = col
	attack_drag_line.points = PackedVector2Array([start_pos, end_pos])
	if is_instance_valid(attack_drag_glow):
		attack_drag_glow.default_color = glow_col
		attack_drag_glow.points = PackedVector2Array([start_pos, end_pos])
	if is_instance_valid(attack_drag_head):
		attack_drag_head.color = col
		attack_drag_head.position = end_pos
		attack_drag_head.rotation = (end_pos - start_pos).angle()

func _clear_attack_drag_visuals() -> void:
	if is_instance_valid(attack_drag_line):
		attack_drag_line.queue_free()
	attack_drag_line = null
	if is_instance_valid(attack_drag_glow):
		attack_drag_glow.queue_free()
	attack_drag_glow = null
	if is_instance_valid(attack_drag_head):
		attack_drag_head.queue_free()
	attack_drag_head = null
	_add_log("攻击未执行 · 将单位拖到对方可攻击的卡牌或生命值上")

func _block_turn_input(node_name: String) -> Control:
	var blocker := Control.new()
	blocker.name = node_name
	blocker.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(blocker)
	blocker.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	get_viewport().gui_release_focus()
	focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED
	return blocker

func _release_turn_input(blocker: Control) -> void:
	remove_child(blocker)
	blocker.queue_free()
	focus_behavior_recursive = FOCUS_BEHAVIOR_INHERITED

## 不论谁请求结束，均先处理 504.2。关闭这次响应后才能处理 504.3 和下一回合。
func _play_end_phase() -> void:
	var player := game_state.active_player_id
	game_state.next_turn()
	if game_state.current_phase != Enums.Phase.END: return
	if is_running_story:
		game_state.pass_response_priority(player)
		game_state.pass_response_priority(1-player)
		return
	_clear_slot_highlights()
	_refresh_ui()
	var blocker := _block_turn_input("TurnEndBlocker")
	await _response_window("结束阶段 · 自由时机")
	if game_state.current_phase == Enums.Phase.END_EFFECTS and not game_state.is_game_over:
		await _resolve_leave_trigger_window()
		game_state.complete_end_effects()
	while game_state.current_phase == Enums.Phase.HAND_ADJUST and not game_state.is_game_over:
		var index := game_state.hand[player].size()-1
		if not _is_ai_priority_player(player):
			_refresh_ui()
			var panel := PriorityPanel.new()
			add_child(panel)
			panel.show_adjustment(game_state)
			var selection: Dictionary = await panel.selected
			index = selection.index
			remove_child(panel)
			panel.queue_free()
		if not game_state.adjust_hand(player,index): break
	_release_turn_input(blocker)
	if game_state.is_game_over: _refresh_ui()

func _on_end_turn_pressed() -> void:
	if opening_panel or game_state.normal_actions_blocked() or response_window_running or game_state.effect_chain.is_open: return
	if game_state.is_game_over or ai_busy or effect_choice_open or leave_trigger_window_open or damage_trigger_window_open: return
	if game_state.print_mode and _is_ai_priority_player(game_state.active_player_id): return
	await _play_end_phase()
	if game_state.is_game_over or game_state.current_phase != Enums.Phase.TURN_START: return
	var active_name: String = "己方 (P0)" if game_state.active_player_id == 0 else "对手 (P1)"
	_add_log("[color=gray]--- 移交回合，轮到【%s】行动 (第 %d 回合) ---[/color]" % [active_name, game_state.current_turn])
	await _show_turn_start()
	if game_state.is_game_over: return
	
	# 如果轮到对手 P1，且启用了人机对手，自动触发 AI 决策
	if game_state.active_player_id == 1 and ai_opponent_toggle != null and ai_opponent_toggle.button_pressed:
		_add_log("[color=orange]🤖 轮到人机对手行动中...[/color]")
		# 短暂微延迟模拟人机思考，给予玩家平滑视觉反馈
		get_tree().create_timer(0.6).timeout.connect(func():
			if game_state.active_player_id == 1 and not game_state.is_game_over and ai_opponent_toggle.button_pressed:
				_run_ai_turn(1)
		)

func _on_auto_play_pressed() -> void:
	if game_state.normal_actions_blocked(): return
	if game_state.is_game_over:
		_add_log("[color=yellow]对局已结束！[/color]")
		return
	
	var current_p: int = game_state.active_player_id
	_run_ai_turn(current_p)

func _run_ai_turn(player_id: int) -> void:
	if opening_panel or game_state.normal_actions_blocked() or response_window_running or ai_busy or game_state.is_game_over or game_state.active_player_id != player_id:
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
				if not slot.occupying_unit.face_down: _preview(slot.occupying_unit.card_data,player_id)
				_fly_card(slot.occupying_unit.card_data,foundations[player_id].get_global_rect().get_center(),slot,slot.occupying_unit.face_down)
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
			if not await _battle_stone_response(u,move.kind,move.slot,defender_choice,not manual_defense): continue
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
	else:
		logs = BattleAI.take_ai_turn(game_state, player_id)
	for l in logs:
		_add_log(l)
	
	# AI 回合行动完毕，自动移交回合
	if not game_state.is_game_over:
		_add_log("[color=gray]🤖 【%s】行动完毕，自动交移回合...[/color]" % p_title)
		if game_state.print_mode and player_id == 0:
			if is_instance_valid(ai_blocker): ai_blocker.queue_free()
			ai_busy = false
			await _on_end_turn_pressed()
			return
		await _play_end_phase()
		if not game_state.is_game_over:
			_add_log("P%d 回合开始" % game_state.active_player_id)
			await _show_turn_start()
	else:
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
		_confirm_leave_duel("重新开局", "当前对局尚未结束，确定要放弃本局并重新开始吗？", func() -> void:
			get_tree().reload_current_scene()
		)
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
	await _play_end_phase()
	_show_turn_start()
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
	await _play_end_phase()
	_show_turn_start()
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

func _queue_chain_callable(source:CardData,label:String,effect:Callable,player:int,source_zone:String,preserve_inspector:bool = false,done:Callable = Callable(),source_unit:UnitInstance = null) -> bool:
	if source == null or not effect.is_valid(): return false
	var was_in_priority_window := game_state.response_player >= 0
	if not game_state.queue_chain_effect(player,source,source_zone,label,effect,was_in_priority_window,source_unit):
		_add_log("无法加入连锁 · 优先权或牌面状态已变化")
		if done.is_valid(): done.call_deferred()
		return false
	_add_log("[color=yellow]宣言 %s · 进入连锁[/color]" % EffectChain.public_label(label))
	var owner_to_restore := inspected_owner_id
	var zone_to_restore := inspected_zone
	var unit_to_restore := _inspected_unit
	if preserve_inspector and unit_to_restore and unit_to_restore.card_data == source:
		_inspect_after_chain = unit_to_restore
	if selected_hand_card and selected_hand_card.card_data == source:
		selected_hand_card = null
	_clear_attack_selection_for_effect()
	_refresh_ui()
	if preserve_inspector:
		_restore_inspector(source,owner_to_restore,zone_to_restore)
	if done.is_valid(): done.call_deferred()
	if not was_in_priority_window:
		_response_window.call_deferred("响应 · "+EffectChain.public_name(source,label))
	return true

func _choose_effect(source: CardData, options: Dictionary, optional: bool = true, done: Callable = Callable(), entering: bool = false, keep_attacker: UnitInstance = null, preserve_inspector: bool = false, chain_action: bool = false, action_player: int = -1, chain_source_zone: String = "field", source_unit: UnitInstance = null) -> void:
	if options.is_empty(): return
	var card_to_restore: CardData = inspected_card if preserve_inspector else null
	var zone_to_restore := inspected_zone
	var owner_to_restore := inspected_owner_id
	effect_choice_open = true
	var overlay := ColorRect.new()
	overlay.focus_behavior_recursive = FOCUS_BEHAVIOR_ENABLED
	overlay.name = "EffectPicker"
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
	var src_tex := CardDatabase.get_art_texture(source)
	if src_tex != null:
		art.texture = src_tex
	else:
		ScanArtRef.render(art, source.id, false)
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
	var start_event: bool = not game_state.pending_turn_start.is_empty() and game_state.pending_turn_start[0].card == source
	var private_choice: bool = start_event and bool(game_state.pending_turn_start[0].get("private",false))
	if start_event:
		var event := game_state.pending_turn_start[0]
		var origin: String = {"hand":"手牌","graveyard":"墓地","extra_deck":"额外卡组"}.get(event.get("zone",""),"")
		hint.text = "P%d · 回合开始效果  %s" % [event.owner_id,origin]
	hint.add_theme_font_size_override("font_size",23)
	hint.modulate = Color("#b8cbe2")
	column.add_child(hint)
	overlay.create_tween().tween_property(row,"modulate:a",1.0,0.16).from(0.0)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(650, mini(540, maxi(180, options.size() * 68 + 16)))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	var labels := options.keys()
	var has_decline_choice := false
	for option_label: String in options.keys():
		if option_label.begins_with("不发动 · "): has_decline_choice = true
	if optional and not has_decline_choice:
		labels.append("放弃")
	for label: String in labels:
		var button := Button.new()
		if options.has(label) and not str(label).begins_with("不发动 · "):
			list.add_child(button)
		else:
			column.add_child(button)
		button.text = label
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size = Vector2(600, 56)
		button.add_theme_font_size_override("font_size", 21)
		if not options.has(label): button.modulate = Color("#c3c9d5")
		button.pressed.connect(func() -> void:
			if overlay.is_queued_for_deletion(): return
			if chain_action and options.has(label):
				var more := EffectChain.additional_choices(options[label])
				if not more.is_empty():
					overlay.queue_free()
					_choose_effect(source,more,optional,done,entering,keep_attacker,preserve_inspector,true,action_player,chain_source_zone,source_unit)
					return
				if not EffectChain.is_immediate_rule(options[label]):
					var player := action_player if action_player >= 0 else (game_state.response_player if game_state.response_player >= 0 else game_state.active_player_id)
					_queue_chain_callable(source,str(label),options[label],player,chain_source_zone,preserve_inspector,done,source_unit)
					effect_choice_open = false
					overlay.queue_free()
					return
			var follow := PrintDuel.resolve(options[label]) if options.has(label) else {}
			effect_choice_open = false
			if follow.is_empty() and not game_state.pending_unit_damage_triggers.is_empty():
				follow = PrintDuel.damage_trigger_options(game_state,0)
			if not private_choice and options.has(label): _add_log(EffectChain.public_name(source,label) + " · " + EffectChain.public_label(label))
			overlay.queue_free()
			_refresh_ui(keep_attacker)
			if card_to_restore:
				_restore_inspector(card_to_restore,owner_to_restore,zone_to_restore)
			if not follow.is_empty():
				_choose_effect(source,follow,entering and source.id not in ["M1-52","M1-08"],done,entering,keep_attacker,preserve_inspector)
			elif not game_state.pending_leave_triggers.is_empty():
				_finish_effect_choice.call_deferred(source,done,entering,keep_attacker,preserve_inspector)
			elif not entering and not game_state.effect_chain.is_resolving and "梦" in source.card_name:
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
	if not entering and not game_state.effect_chain.is_resolving and "梦" in source.card_name:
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
	if leave_trigger_window_open or effect_choice_open or not game_state.print_mode: return
	leave_trigger_window_open = true
	while not game_state.pending_leave_triggers.is_empty():
		var trigger: Dictionary = game_state.pending_leave_triggers[0]
		var owner: int = trigger.owner_id
		var manual_window := game_state.is_turn_window() or game_state.current_phase == Enums.Phase.END_EFFECTS
		if owner != 0 and (not manual_window or _is_ai_priority_player(owner)):
			PrintDuel.resolve_ai_leave_triggers(game_state,0)
			if game_state.is_game_over or (not game_state.pending_leave_triggers.is_empty() and is_same(game_state.pending_leave_triggers[0],trigger)): break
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
		if event.is_action_pressed("ui_accept") or (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed):
			label.accept_event()
			_show_pile(p,mana)
	)

func _show_pile(p: int,mana: bool,zone: String = "") -> void:
	if get_node_or_null("PileView") or effect_choice_open: return
	var layer := ColorRect.new()
	layer.name = "PileView"
	layer.z_index = 34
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
	if mana:
		var info := Label.new()
		info.add_theme_font_size_override("font_size",21)
		info.text = "法力总数  %d    /    实体卡  %d    /    自由法力  %d" % [game_state.mana_zone[p].size(),game_state.stones[p].size(),game_state.free_mana_count[p]]
		left.add_child(info)
		var tip := Label.new()
		tip.text = "点选一张实体卡，查看卡文与起动条件。"
		if game_state.stones[p].is_empty():
			tip.text = "法力区还没有实体卡。自由法力只提供属性，无法选择或起动。"
		tip.add_theme_font_size_override("font_size",20)
		tip.modulate = Color("#a9c6df")
		left.add_child(tip)
	var piles := {"法力石":game_state.stones[p]} if mana else {"墓地":game_state.graveyard[p],"移出游戏":game_state.removed[p]}
	if not zone.is_empty():
		piles["额外卡组"] = game_state.extra_deck[p]
		if zone == "魔法区":
			var active_magics: Array = []
			for m_card in game_state.boards[p].magic_slots:
				if m_card != null:
					active_magics.append(m_card)
			piles["魔法区"] = active_magics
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
	var group := ButtonGroup.new()
	var show_detail := func(card: CardData,source_zone: String,index: int) -> void:
		detail.set_meta("scan","")
		var d_tex := CardDatabase.get_art_texture(card)
		if d_tex != null:
			detail.texture = d_tex
		else:
			detail.texture = null
			ScanArtRef.render(detail, card.id, false)
		detail_title.text = ("第 %d 张  /  " % (index+1) if mana else "") + "%s  ·  %s" % [card.id,card.card_name]
		detail_text.clear()
		for line: String in [_card_header(card),card.effect_text,card.flavor_text]:
			if not line.is_empty(): detail_text.add_text(line+"\n")
		for child: Node in action_list.get_children():
			action_list.remove_child(child)
			child.queue_free()
		var options := _zone_activation_options(card,source_zone,p,index)
		if mana:
			if p != 0 or game_state.normal_actions_blocked() or options.is_empty():
				var reason := Label.new()
				reason.name = "StoneHint"
				reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				reason.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				reason.add_theme_font_size_override("font_size",21)
				reason.modulate = Color("#e9c878")
				reason.text = PrintDuel.Stones.hint(game_state,p,index)
				if p != 0: reason.text = "对方法力区 · 仅可查看。"
				elif game_state.normal_actions_blocked(): reason.text = "弃牌期间不能起动。"
				action_list.add_child(reason)
				return
			var activate := Button.new()
			activate.name = "ActivateStone"
			activate.text = ("灵石规则 · 立即结算  ·  " if EffectChain.is_immediate_rule(options.values()[0]) else "起动灵石  ·  ") + card.card_name
			activate.custom_minimum_size.y = 88
			activate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			activate.theme_type_variation = "Primary"
			activate.add_theme_font_size_override("font_size",23)
			action_list.add_child(activate)
			var serial := game_state.stone_id(p,index)
			activate.pressed.connect(func() -> void:
				if layer.is_queued_for_deletion(): return
				var slot := game_state.stone_index(p,serial)
				var choices := _zone_activation_options(card,"mana",p,slot) if slot >= 0 else {}
				layer.queue_free()
				if choices.is_empty():
					_add_log("灵石或可选目标已变化，请重新选择。")
					return
				if response_window_running:
					var panel := get_node_or_null("InstantResponse") as PriorityPanel
					if panel and game_state.has_priority(p):
						panel.select_action({"card":card,"source":"mana","options":choices})
					return
				_choose_effect(card,choices,true,Callable(),false,null,false,true,p,"mana")
			)
			return
		if source_zone == "extra" and p == 0 and card.card_type == Enums.CardType.MANA_STONE and game_state.can_use_extra_stone(p) and not game_state.normal_actions_blocked():
			var place := Button.new()
			place.name = "PlaceExtraStone"
			place.text = "放入法力区  ·  " + card.card_name
			place.custom_minimum_size.y = 88
			place.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			place.theme_type_variation = "Primary"
			action_list.add_child(place)
			place.pressed.connect(func() -> void:
				if layer.is_queued_for_deletion(): return
				layer.queue_free()
				_place_stone(card,true)
			)
			return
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
		caption.text = "%s    %d 张" % [title,piles[title].size()]
		if piles[title].size() > (5 if mana else 6): caption.text += "    ·    横向滑动查看"
		caption.modulate = Color("#efc481")
		caption.add_theme_font_size_override("font_size",24)
		left.add_child(caption)
		var scroll := ScrollContainer.new()
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.custom_minimum_size.y = (336 if mana else 240) if not piles[title].is_empty() else 0
		scroll.scroll_deadzone = 14
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		left.add_child(scroll)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation",10)
		scroll.add_child(row)
		for idx in piles[title].size():
			var card: CardData = piles[title][idx]
			var button := Button.new()
			button.name = "PileCard%d" % idx
			button.toggle_mode = true
			button.button_group = group
			button.expand_icon = true
			button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP if mana else VERTICAL_ALIGNMENT_CENTER
			var card_texture := CardDatabase.get_art_texture(card)
			if card_texture: button.icon = card_texture
			var can_activate := mana and p == 0 and not game_state.normal_actions_blocked() and not PrintDuel.stone_options(game_state,p,idx).is_empty()
			if mana:
				button.set_meta("keep_scan_text",true)
				button.text = "%02d  ·  %s" % [idx+1,"可起动" if can_activate else _get_element_name(card.primary_element)]
				button.add_theme_font_size_override("font_size",21)
				if can_activate: button.add_theme_color_override("font_color",Color("#8de2ae"))
			elif not card_texture: button.text = card.card_name
			button.custom_minimum_size = Vector2(200,300) if mana else Vector2(150,214)
			button.tooltip_text = card.id + " · " + card.card_name
			var selected_style := StyleBoxFlat.new()
			selected_style.bg_color = Color("#393124")
			selected_style.border_color = Color("#edc882")
			selected_style.set_border_width_all(4)
			selected_style.set_corner_radius_all(10)
			selected_style.set_content_margin_all(8)
			button.add_theme_stylebox_override("pressed",selected_style)
			button.add_theme_stylebox_override("hover_pressed",selected_style)
			row.add_child(button)
			if card_texture == null: ScanArtRef.render(button,card.id,true)
			button.pressed.connect(func() -> void: show_detail.call(card,_pile_zone_key(title),idx))
			if not group.get_pressed_button():
				button.button_pressed = true
				show_detail.call(card,_pile_zone_key(title),idx)
	var close := Button.new()
	close.name = "ClosePile"
	close.text = "返回对局"
	close.custom_minimum_size.y = 88 if mana else 68
	close.pressed.connect(layer.queue_free)
	left.add_child(close)
	var reveal := layer.create_tween()
	reveal.tween_property(layer,"modulate:a",1.0,0.2)
	reveal.parallel().tween_property(layout,"position:y",layout.position.y,0.24).from(layout.position.y+20.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _response_window(title: String) -> void:
	if response_window_running or game_state.is_game_over: return
	response_window_running = true
	var window_phase := game_state.current_phase
	if not game_state.effect_chain.is_open and not game_state.begin_priority_window(game_state.active_player_id):
		response_window_running = false
		return
	while not game_state.is_game_over and game_state.current_phase == window_phase and game_state.response_player >= 0:
		var player := game_state.response_player
		if _is_ai_priority_player(player):
			var choice := BattleAI.choose_response(game_state,player,int(get_tree().get_meta("difficulty",1)))
			if choice.is_empty():
				if game_state.pass_response_priority(player): await _resolve_effect_chain()
				continue
			var chain_label := str(choice.get("source_label",choice.get("source","hand")))+" · "+str(choice.label)
			if choice.get("immediate",false):
				_add_log("AI 规则效果 · " + chain_label)
				var follow := PrintDuel.resolve(choice.effect)
				while not follow.is_empty() and not game_state.is_game_over:
					var next := BattleAI.choose_resolution_option(player,follow)
					if next.is_empty(): break
					follow = PrintDuel.resolve(next.effect)
				await _resolve_damage_trigger_window()
				continue
			if game_state.queue_chain_effect(player,choice.card,str(choice.source),chain_label,choice.effect,true,choice.get("unit")):
				_add_log("[color=orange]AI 响应 · %s · 进入连锁[/color]" % EffectChain.public_label(chain_label))
				_refresh_ui()
			else:
				if game_state.pass_response_priority(player): await _resolve_effect_chain()
			continue

		var panel := PriorityPanel.new()
		add_child(panel)
		panel.show_priority(game_state,player,title,_effect_chain_summary())
		var action: Dictionary = await panel.selected
		remove_child(panel)
		panel.queue_free()
		if not game_state.has_priority(player): continue
		if action.is_empty():
			game_state.pass_response_priority(player)
		else:
			var card: CardData = action.card
			var uses_chain := not bool(action.get("immediate",false))
			_choose_effect(card,action.options,true,priority_choice_done.emit,action.get("entering",false),null,
				inspected_card == card,uses_chain,player,action.source,action.get("unit"))
			await priority_choice_done
		if game_state.effect_chain.is_resolving:
			await _resolve_effect_chain()
	# 最后一次让过可能已开启下一回合的抽牌前窗口，不能把它一并关闭。
	if game_state.is_game_over and game_state.effect_chain.is_open:
		game_state.finish_chain_resolution()
	response_window_running = false

func _is_ai_priority_player(player: int) -> bool:
	return player == 1 and ai_opponent_toggle != null and ai_opponent_toggle.button_pressed

func _effect_chain_summary() -> String:
	if game_state.is_turn_window() and game_state.effect_chain.items.is_empty():
		var result := "进入行动阶段（先手首回合不抽牌）" if game_state.skips_turn_draw() else "P%d 抽一张牌" % game_state.active_player_id
		if game_state.current_phase == Enums.Phase.END: result = "结算回合结束效果并调整手牌"
		var passes := "双方连续让过后" if game_state.effect_chain.consecutive_passes == 0 else "对方已让过，再让过则"
		return "连锁为空 · " + passes + result
	if not game_state.effect_chain or game_state.effect_chain.items.is_empty(): return "连锁为空 · 通过后结算当前动作"
	var links:PackedStringArray = []
	for index in game_state.effect_chain.items.size():
		var item:Dictionary = game_state.effect_chain.items[index]
		var card:CardData = item.get("card") as CardData
		var card_name := EffectChain.public_name(card,str(item.label))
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
		_add_log("[color=yellow]连锁结算 %d · %s · %s[/color]" % [game_state.effect_chain.items.size()+1,EffectChain.public_name(source,str(item.label)),EffectChain.public_label(str(item.label))])
		var follow := PrintDuel.resolve(effect)
		_refresh_ui()
		var choice_guard := 0
		while not follow.is_empty() and source and choice_guard < EffectChain.MAX_ITEMS and not game_state.is_game_over:
			choice_guard += 1
			if _is_ai_priority_player(link_controller):
				var ai_choice := BattleAI.choose_resolution_option(link_controller,follow)
				if ai_choice.is_empty(): break
				_add_log("AI 结算选择 · %s" % EffectChain.public_label(str(ai_choice.label)))
				follow = PrintDuel.resolve(ai_choice.effect)
			else:
				_choose_effect(source,follow,false,chain_effect_done.emit)
				await chain_effect_done
				follow = {}
		await _resolve_leave_trigger_window()
		if not game_state.pending_unit_damage_triggers.is_empty(): await _resolve_damage_trigger_window()
		# 非回合玩家也能使用「梦」牌。交给实际控制者处理结算后的规则效果。
		if not game_state.is_game_over and source and item.source_zone == "hand" and "梦" in source.card_name:
			var triggers := PrintDuel.resolution_trigger_options(game_state,link_controller,source)
			if not triggers.is_empty():
				if _is_ai_priority_player(link_controller):
					PrintDuel.resolve(BattleAI.choose_resolution_option(link_controller,triggers).effect)
				else:
					_choose_effect(source,triggers,true,chain_effect_done.emit,true)
					await chain_effect_done
	game_state.finish_chain_resolution()
	_refresh_ui()
	var restore_unit := _inspect_after_chain
	_inspect_after_chain = null
	if restore_unit and restore_unit.owner_id == 0 and restore_unit in game_state.boards[0].face_up_units():
		_inspected_unit = restore_unit
		inspected_zone = "field"
		_preview(restore_unit.card_data)

func _setup_arena_polish() -> void:
	# 顶部增加对局内设置按钮
	var turn_info := $TopBar/TurnInfo
	$TopBar.add_theme_constant_override("separation",10)
	$TopBar/P1Info.add_theme_constant_override("separation",10)
	turn_info.add_theme_constant_override("separation",8)
	$BottomBar.add_theme_constant_override("separation",12)
	if turn_info and turn_info.get_node_or_null("BtnSettings") == null:
		var btn_set := Button.new()
		btn_set.name = "BtnSettings"
		btn_set.text = "设置"
		btn_set.theme_type_variation = "Ghost"
		btn_set.custom_minimum_size = Vector2(76, 36)
		btn_set.pressed.connect(func() -> void: SettingsDialogRef.open(self))
		turn_info.add_child(btn_set)
	if turn_info and turn_info.get_node_or_null("BtnRulesHelp") == null:
		var btn_help := Button.new()
		btn_help.name = "BtnRulesHelp"
		btn_help.text = "规则"
		btn_help.theme_type_variation = "Ghost"
		btn_help.custom_minimum_size = Vector2(72, 36)
		btn_help.pressed.connect(func() -> void: RulesHelpDialogRef.open(self))
		turn_info.add_child(btn_help)
	if not $BottomBar.get_node_or_null("BtnBattleLog"):
		var btn_log := Button.new()
		btn_log.name = "BtnBattleLog"
		btn_log.text = "战报"
		btn_log.theme_type_variation = "Ghost"
		btn_log.custom_minimum_size = Vector2(72, 36)
		btn_log.pressed.connect(func() -> void:
			selected_hand_card = null
			_clear_slot_highlights()
			_hide_inspector()
		)
		$BottomBar.add_child(btn_log)
	if turn_info and _free_mana_btn == null:
		_free_mana_btn = Button.new()
		_free_mana_btn.name = "BtnFreeMana"
		_free_mana_btn.text = "挑选法力"
		_free_mana_btn.theme_type_variation = "Primary"
		_free_mana_btn.custom_minimum_size = Vector2(180, 55)
		_free_mana_btn.tooltip_text = "双通道自由法力规则：直接挑选 1 点属性法力，或仍可把任意手牌倒置作法力石（共享每回合 1 次）"
		_free_mana_btn.pressed.connect(_open_free_mana_picker)
		$BottomBar/P0Info.add_child(_free_mana_btn)
		var bus := get_node_or_null("/root/EventBus")
		if bus and bus.has_signal("settings_changed") and not bus.settings_changed.is_connected(_sync_mana_rule_mode):
			bus.settings_changed.connect(_sync_mana_rule_mode)

	# 对手生命进度条
	var p1_info := $TopBar/P1Info
	if p1_info and _p1_hp_bar == null:
		_p1_hp_bar = ProgressBar.new()
		_p1_hp_bar.min_value = 0
		_p1_hp_bar.max_value = 30
		_p1_hp_bar.value = 30
		_p1_hp_bar.show_percentage = false
		_p1_hp_bar.custom_minimum_size = Vector2(128, 16)
		_p1_hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var fill_p1 := StyleBoxFlat.new()
		fill_p1.bg_color = Color("e05858")
		fill_p1.set_corner_radius_all(5)
		_p1_hp_bar.add_theme_stylebox_override("fill", fill_p1)
		p1_info.add_child(_p1_hp_bar)
		p1_info.move_child(_p1_hp_bar, 1)

	# 己方生命进度条
	var p0_info := $BottomBar/P0Info
	if p0_info and _p0_hp_bar == null:
		_p0_hp_bar = ProgressBar.new()
		_p0_hp_bar.min_value = 0
		_p0_hp_bar.max_value = 30
		_p0_hp_bar.value = 30
		_p0_hp_bar.show_percentage = false
		_p0_hp_bar.custom_minimum_size = Vector2(140, 16)
		_p0_hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var fill_p0 := StyleBoxFlat.new()
		fill_p0.bg_color = Color("52d17a")
		fill_p0.set_corner_radius_all(5)
		_p0_hp_bar.add_theme_stylebox_override("fill", fill_p0)
		p0_info.add_child(_p0_hp_bar)
		p0_info.move_child(_p0_hp_bar, 1)

	# 将「对手领袖直击靶区」放入 TopBar 居中黄金位，隐藏旧版小灰按钮腾出空间
	if is_instance_valid(player_attack_target):
		player_attack_target.visible = false
	var top_bar := $TopBar
	if top_bar and _hero_target_btn == null:
		_hero_target_btn = Button.new()
		_hero_target_btn.name = "HeroDirectTarget"
		_hero_target_btn.custom_minimum_size = Vector2(220, 48)
		_hero_target_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_hero_target_btn.add_theme_font_size_override("font_size", 15)
		_hero_target_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_hero_target_btn.tooltip_text = "选中己方单位或直接拖拽到此区域，向对手玩家发起直击"
		_hero_target_btn.pressed.connect(_on_direct_attack_pressed)
		top_bar.add_child(_hero_target_btn)
		top_bar.move_child(_hero_target_btn, 1)

	_apply_arena_details_style()

func _apply_arena_details_style() -> void:
	if details == null:
		return
	var pal := UIThemeRef.get_palette()
	var inset := StyleBoxFlat.new()
	inset.bg_color = pal.input_bg
	inset.set_content_margin_all(10)
	inset.border_color = pal.accent
	inset.border_width_top = 2
	inset.set_corner_radius_all(6)
	details.add_theme_stylebox_override("normal", inset)
	details.add_theme_color_override("default_color", pal.accent_bright)

func _sync_mana_rule_mode() -> void:
	if game_state == null:
		return
	var m_mode := str(GameSettingsRef.get_val("mana_rule_mode", "standard"))
	var next_free := (m_mode == "free_mana")
	var next_extra := (m_mode == "extra_stone")
	if game_state.allow_free_mana != next_free or game_state.allow_extra_stone != next_extra:
		game_state.allow_free_mana = next_free
		game_state.allow_extra_stone = next_extra
		var label := "双通道自由法力" if next_free else ("额外法力石 + 手牌（必须用卡当灵石）" if next_extra else "标准实卡（仅手牌作灵石）")
		_add_log("已切换法力规则：%s" % label)
		_refresh_wing_panels()

func _open_free_mana_picker() -> void:
	if game_state == null:
		return
	if game_state.allow_extra_stone:
		_open_extra_stone_picker()
		return
	if not game_state.can_use_free_mana(0):
		_add_log("当前不可直接挑选法力（需为双通道规则、己方回合且本回合尚未充能）")
		return
	var existing := get_node_or_null("FreeManaPickerOverlay")
	if existing:
		existing.queue_free()
	var overlay := ColorRect.new()
	overlay.name = "FreeManaPickerOverlay"
	overlay.z_index = 45
	overlay.color = Color(0.02, 0.04, 0.08, 0.78)
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 260)
	panel.theme_type_variation = "CardPanel"
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	var title := Label.new()
	title.text = "自由法力充能 · 选择 1 个属性 +1（不消耗手牌）"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	box.add_child(title)
	var sub := Label.new()
	sub.text = "与「将手牌倒置作法力石」共享每回合 1 次充能机会"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 14)
	sub.modulate = Color(0.8, 0.85, 0.92, 0.85)
	box.add_child(sub)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	box.add_child(grid)
	var entries := [
		["火 (红)", Enums.Element.FIRE, Color("c84634")],
		["水 (蓝)", Enums.Element.WATER, Color("2e75b8")],
		["风 (绿)", Enums.Element.WIND, Color("3c9a63")],
		["地 (黄)", Enums.Element.EARTH, Color("b89632")],
		["光 (白)", Enums.Element.LIGHT, Color("c8c09c")],
		["暗 (紫)", Enums.Element.DARK, Color("7e4fa8")],
	]
	for entry: Array in entries:
		var btn := Button.new()
		btn.text = str(entry[0])
		btn.custom_minimum_size = Vector2(160, 52)
		var sb := StyleBoxFlat.new()
		sb.bg_color = entry[2]
		sb.set_corner_radius_all(8)
		btn.add_theme_stylebox_override("normal", sb)
		var elem_val: Enums.Element = entry[1]
		var elem_label: String = str(entry[0])
		btn.pressed.connect(func() -> void:
			if game_state.place_mana(0, elem_val):
				_add_log("[color=orange]⚡ 自由法力 +1 · 【%s】（未消耗手牌）[/color]" % elem_label)
				_refresh_ui()
			overlay.queue_free()
		)
		grid.add_child(btn)
	var cancel := Button.new()
	cancel.text = "取消"
	cancel.custom_minimum_size = Vector2(140, 42)
	cancel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cancel.pressed.connect(func() -> void: overlay.queue_free())
	box.add_child(cancel)

func _open_extra_stone_picker() -> void:
	if game_state == null or not game_state.can_use_extra_stone(0):
		_add_log("当前无法从额外卡组下法力石（额外卡组无纯法力石或本回合已充能；可用手牌充灵石）")
		return
	var stones := game_state.get_extra_mana_stones(0)
	var grouped := {}
	for st: CardData in stones:
		if not grouped.has(st.id):
			grouped[st.id] = {"card": st, "count": 0}
		grouped[st.id].count = int(grouped[st.id].count) + 1
	var overlay := ColorRect.new()
	overlay.name = "ExtraStonePickerOverlay"
	overlay.z_index = 45
	overlay.color = Color(0.02, 0.04, 0.08, 0.78)
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 260)
	panel.theme_type_variation = "CardPanel"
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var title := Label.new()
	title.text = "从额外卡组置入纯法力石（与手牌充灵石共享每回合 1 次）"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 19)
	box.add_child(title)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	box.add_child(grid)
	for sid: String in grouped:
		var info: Dictionary = grouped[sid]
		var st_card: CardData = info.card
		var b := Button.new()
		b.text = "%s (余 %d)" % [st_card.card_name, int(info.count)]
		b.icon = CardDatabase.get_art_texture(st_card)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.expand_icon = true
		b.custom_minimum_size = Vector2(240, 272)
		b.pressed.connect(func() -> void:
			overlay.queue_free()
			_place_stone(st_card,true)
		)
		grid.add_child(b)
	var cancel_btn := Button.new()
	cancel_btn.text = "取消"
	cancel_btn.theme_type_variation = "Ghost"
	cancel_btn.custom_minimum_size = Vector2(140, 40)
	cancel_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cancel_btn.pressed.connect(overlay.queue_free)
	box.add_child(cancel_btn)
