class_name DuelArena
extends Control

const Responses := preload("res://core/PrintResponse.gd")
const Layout := preload("res://scenes/duel/DuelLayout.gd")
const Style := preload("res://scenes/duel/DuelStyle.gd")
const ManaWell := preload("res://scenes/duel/ManaWell.gd")
const ManaPicker := preload("res://scenes/duel/ManaPicker.gd")
const PileButton := preload("res://scenes/PileButton.gd")
const MagicZone := preload("res://scenes/duel/MagicZone.gd")
const MagicList := preload("res://scenes/duel/MagicList.gd")
const FieldMagic := preload("res://core/FieldMagic.gd")
const LOG_COLORS := {"yellow":"ffda94","cyan":"91dfdf","orange":"ffc17d","red":"ff998a","green":"89dfae"}
var _old_aspect := -1

signal defense_response_selected(unit: UnitInstance)
signal chain_effect_done
signal priority_choice_done

const Enums = preload("res://core/Enums.gd")
const Choices := preload("res://scenes/TouchChoices.gd")
const EffectOrder := preload("res://scenes/EffectOrder.gd")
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
const DuelArtRef = preload("res://scenes/DuelArt.gd")
const OpeningHand = preload("res://scenes/OpeningHand.gd")
const StarCampaign := preload("res://core/StarCampaign.gd")
const StarBattle := preload("res://core/StarBattle.gd")
const StarDock := preload("res://scenes/StarDock.gd")
var star_dock: StarDock
var _star_difficulty := 1

var game_state: GameState
var _duel_deck_name := "__active_duel_deck__"
var opening_panel: OpeningHand
var effect_choice_open := false
var leave_trigger_window_open := false
var damage_trigger_window_open := false
var response_window_running := false
var _free_mana_btn: Button = null

# 交互状态
var selected_hand_card: CardView = null
var selected_attacker_slot: BoardSlot = null
# 关闭自动对手时，上方战区的移动选择不能进入己方的攻击流程。
var _opponent_move_slot: BoardSlot
var attack_drag_source: BoardSlot = null
var attack_drag_started := false
var _attack_finger := -1
var attack_drag_origin := Vector2.ZERO
var attack_drag_line: Line2D
var attack_drag_glow: Line2D
var attack_drag_head: Polygon2D
var _tilt_progress: float = 0.0
var _tilt_tween: Tween = null
var _hero_target_btn: Button = null

# 节点引用
@onready var p1_hp_label: Label = $MainBattlefield/LeftWing/P1Info/P1HPLabel
@onready var p1_mana_label: Label = $MainBattlefield/LeftWing/P1ManaPanel/P1ManaLabel
@onready var p0_hp_label: Label = $MainBattlefield/LeftWing/P0Info/P0HPLabel
@onready var p0_mana_label: Label = $MainBattlefield/LeftWing/P0ManaPanel/P0ManaLabel

@onready var turn_label: Label = $MainBattlefield/CenterBoard/Divider/TurnLabel
@onready var phase_label: Label = $SidePanel/PhaseLabel
@onready var ai_opponent_toggle: CheckButton = $DuelMenu/Center/Plate/Rows/AiOpponentToggle
@onready var _auto_pass_toggle: CheckButton = $DuelMenu/Center/Plate/Rows/AutoPassEmpty
@onready var btn_deck_builder: Button = $DuelMenu/Center/Plate/Rows/BtnDeckBuilder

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

@onready var magic_zones: Array[MagicZone] = [$MainBattlefield/RightWing/P0MagicPanel,$MainBattlefield/RightWing/P1MagicPanel]

@onready var hand_container: HBoxContainer = $BottomArea/HandScroll/HandContainer
@onready var drag_overlay: Control = $DragOverlay
@onready var log_text: RichTextLabel = $SidePanel/LogText

@onready var btn_charge_mana: Button = $ActionControls/TopActions/BtnChargeMana
@onready var btn_hand_to_mana: Button = $ActionControls/TopActions/BtnHandToMana
@onready var btn_draw_card: Button = $SidePanel/BtnZoom
@onready var legacy_draw: Button = $ActionControls/TopActions/BtnDrawCard
@onready var btn_direct_attack: Button = $ActionControls/TopActions/BtnDirectAttack
@onready var btn_auto_play: Button = $ActionControls/BottomActions/BtnAutoPlay
@onready var btn_story_demo: Button = $ActionControls/BottomActions/BtnStoryDemo
@onready var btn_end_turn: Button = $ActionControls/BtnEndTurn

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

# 结算后的纯表现层。使用战位显示的纹理快照，不移动触控节点，也不等待动画再处理响应。
func _combat_point(target: Control) -> Vector2:
	var slot := target as BoardSlot
	if slot and slot.art.visible and slot.art.texture:
		target = slot.art
	return get_global_transform().affine_inverse() * (target.get_global_transform() * (target.size * 0.5))

func _strike(source: Control, target: Control, amount: int, attacker: UnitInstance = null) -> void:
	var start := _combat_point(source)
	var finish := _combat_point(target)
	var spd := GameSettingsRef.get_anim_scale()
	var reduced := bool(GameSettingsRef.get_val("reduce_motion",false))
	var contact := 0.0 if reduced else 0.18 * spd
	var fx := Node2D.new()
	fx.name = "CombatFeedback"
	fx.set_meta("combat_feedback",true)
	fx.z_index = 24
	add_child(fx)
	if not reduced:
		var direction := start.direction_to(finish)
		var recoil := start - direction * 18.0
		var stop := finish - direction * minf(46, start.distance_to(finish) * 0.25)
		var mover := Node2D.new()
		fx.add_child(mover)
		mover.position = start
		var slot := source as BoardSlot
		var face := slot.art if slot else null
		if attacker and slot and slot.occupying_unit == attacker and not attacker.face_down and face.visible and face.texture:
			var echo := Sprite2D.new()
			echo.texture = face.texture
			echo.material = BoardSlot.CARD_FILTER
			mover.add_child(echo)
			echo.global_transform = face.get_global_transform() * Transform2D(0, face.size * 0.5)
			echo.scale *= face.size / face.texture.get_size()
			echo.modulate.a = 0.86
		var beam := Line2D.new()
		beam.default_color = UIThemeRef.get_palette().accent_bright
		beam.width = 6
		beam.antialiased = true
		beam.end_cap_mode = Line2D.LINE_CAP_ROUND
		fx.add_child(beam)
		var dash := mover.create_tween()
		dash.tween_property(mover,"position",recoil,0.07 * spd).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		dash.parallel().tween_property(mover,"scale",Vector2.ONE * 1.10,0.07 * spd)
		dash.tween_method(func(t: float) -> void:
			mover.position = recoil.lerp(stop,t)
			beam.points = PackedVector2Array([recoil.lerp(finish,maxf(0,t - 0.32)),recoil.lerp(finish,t)])
		,0.0,1.0,0.11 * spd).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		dash.tween_callback(beam.queue_free)
		dash.tween_interval(0.05 * spd)
		dash.tween_property(mover,"position",start,0.15 * spd).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		dash.parallel().tween_property(mover,"modulate:a",0.0,0.15 * spd)
		# 零伤害只提示数值，不给出破防闪光。
		if amount > 0:
			var burst := Node2D.new()
			fx.add_child(burst)
			burst.position = finish
			burst.rotation = direction.angle() + 0.65
			burst.scale = Vector2.ZERO
			for i in 6:
				var ray := Line2D.new()
				ray.rotation = i * TAU / 6.0
				ray.width = 7 if i % 3 == 0 else 4
				ray.default_color = Color("fff4cd") if i % 3 == 0 else Style.GOLD
				ray.points = PackedVector2Array([Vector2.ZERO,Vector2(80 if i % 3 == 0 else 43,0)])
				ray.antialiased = true
				burst.add_child(ray)
			var flash := burst.create_tween()
			flash.tween_interval(contact)
			flash.tween_property(burst,"scale",Vector2.ONE,0.065 * spd).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			flash.tween_property(burst,"modulate:a",0.0,0.11 * spd)
	var hit := Label.new()
	hit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hit.z_index = 1
	hit.text = "−%d" % amount if amount else "0"
	hit.add_theme_color_override("font_color",Color("ffdb8f") if amount else Style.LIGHT)
	hit.add_theme_color_override("font_outline_color",Color("471113"))
	hit.add_theme_constant_override("outline_size",11)
	hit.add_theme_font_size_override("font_size",52)
	fx.add_child(hit)
	var safe := Layout.playable_rect(self).grow(-16)
	var extent := hit.get_minimum_size()
	hit.pivot_offset = extent * 0.5
	hit.position = (finish - hit.pivot_offset).clamp(safe.position,safe.end - extent)
	var impact := fx.create_tween()
	if not reduced:
		hit.modulate.a = 0
		hit.scale = Vector2.ONE * 0.65
		impact.tween_interval(contact)
		impact.tween_callback(hit.set_modulate.bind(Color.WHITE))
		impact.tween_property(hit,"scale",Vector2.ONE * 1.2,0.065 * spd)
		impact.tween_property(hit,"scale",Vector2.ONE,0.10 * spd)
		var to_y := hit.position.y + 42 if hit.position.y < safe.position.y + 42 else hit.position.y - 42
		impact.parallel().tween_property(hit,"position:y",to_y,0.37 * spd).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		impact.tween_interval(0.42 * spd)
	impact.tween_property(hit,"modulate:a",0.0,0.16 * spd)
	impact.tween_callback(fx.queue_free)

func _fly_card(card: CardData,origin: Vector2,slot: BoardSlot,covered: bool = false) -> void:
	var spd := GameSettingsRef.get_anim_scale()
	var face := TextureRect.new()
	var face_tex := BoardSlot.CARD_BACK if covered else DuelArtRef.get_art_texture(card)
	if face_tex != null:
		face.texture = face_tex
	else:
		DuelArtRef.render(face, card.id, true)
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
		var tex := DuelArtRef.get_art_texture(c)
		if tex != null:
			preview.texture = tex
		else:
			preview.texture = null
			DuelArtRef.render(preview, c.id, false)
		$SidePanel/PanelTitle.text = "%s  ·  %s" % [c.id,c.card_name]
		$SidePanel/PanelTitle.tooltip_text = c.id+" "+c.card_name+"   "+_zone_label(inspected_zone)
		details.clear()
		if inspected_zone == "hand" and owner_id == 0:
			var reason := PrintDuel.Spells.hint(game_state,0,c)
			if not reason.is_empty():
				details.push_color(Color("ffd287"))
				details.add_text(reason+"\n")
				details.pop()
		details.push_color(Style.CYAN)
		details.add_text(_card_header(c)+"\n")
		details.pop()
		if inspected_zone == "field" and _inspected_unit and _inspected_unit.card_data == c:
			var host := _inspected_unit
			var shield := game_state.boards[owner_id].shield_value_for(host)
			if shield > 0: details.add_text("当前护盾  %d\n" % shield)
			for entry: Dictionary in host.attached_enchantments:
				details.add_text("结界 · %s%s\n" % [("己方" if entry.owner_id == 0 else "对方"),entry.card.card_name])
		if not c.effect_text.is_empty():
			details.add_text(c.effect_text+"\n")
		if not c.flavor_text.is_empty():
			details.push_color(Color("ebcd93"))
			details.add_text(c.flavor_text)
			details.pop()
		details.scroll_to_line(0)
		preview.show()
		preview.modulate = Color.WHITE
		btn_draw_card.disabled = false
		details.show()
		_show_actions(true)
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
			stats += " (武装 %s)" % card.arm_bonus_label()
	var traits := " / ".join(card.subtypes)
	if card.card_type == Enums.CardType.FORMATION:
		return "阵型  ·  额外卡组  ·  每回合一张"+("\n"+traits if not traits.is_empty() else "")
	var threshold := _format_card_threshold_requirement(card,true)
	if card.id in PrintDuel.Angels.IDS:
		return "%s%s · %s\n额外放置  %s\n卡面费用  %s" % [kind,stats,traits,PrintDuel.Angels.requirement(card),threshold]
	if inspected_zone == "hand" and inspected_card == card and game_state and game_state.print_mode and inspected_owner_id in [0,1]:
		var actual := _cost_text(preload("res://core/HandCost.gd").amounts(game_state,inspected_owner_id,card),card.variable_cost)
		if actual != threshold: threshold = "%s\n卡面费用  %s" % [actual,threshold]
	return "%s%s%s\n门槛  %s" % [kind,stats,"\n"+traits if not traits.is_empty() else "",threshold]

func _zone_label(zone: String) -> String:
	match zone:
		"hand": return "手牌"
		"field": return "战场"
		"formation": return "阵型区"
		"graveyard": return "墓地"
		"removed": return "移出游戏"
		"mana": return "法力区"
		_: return zone

func _hide_inspector() -> void:
	arena_mat.spotlight(null)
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
	_show_actions(false)
	$SidePanel/PanelTitle.text = "星武同行" if star_dock else "对战记录"
	$SidePanel/PanelTitle.tooltip_text = ""

func _may_use_extra(p: int) -> bool:
	if p != 0 or not game_state.has_priority(p): return false
	return not game_state.normal_actions_blocked() or (response_window_running and has_node("InstantResponse"))

func _zone_activation_options(card: CardData, zone: String, owner_id: int = 0, index: int = -1) -> Dictionary:
	if not game_state or not game_state.print_mode or owner_id != 0 or card == null:
		return {}
	var extra := zone == "extra" and (card.id in PrintDuel.Angels.IDS or PrintDuel.Formations.handles(card) or not PrintDuel.extra_magic_source(game_state,owner_id,card).is_empty())
	if game_state.normal_actions_blocked() and not (extra and _may_use_extra(owner_id)):
		return {}
	if zone == "magic":
		if game_state.effect_chain.has_pending(card,"",owner_id,zone,null,index): return {}
		return PrintDuel.EffectRuntime.magic_activation_options(game_state,owner_id,index,card)
	return PrintDuel.zone_activation_options(game_state,owner_id,card,zone,index)

func _pile_zone_key(title: String) -> String:
	match title:
		"墓地": return "graveyard"
		"移出游戏": return "removed"
		"法力石": return "mana"
		"额外卡组": return "extra"
		_: return ""

func _inspector_button(label: String) -> Button:
	var button := Button.new()
	button.text = label
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.custom_minimum_size.y = maxf(80,Layout.touch_span(self))
	Style.command(button,22,true)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	activation_panel.add_child(button)
	return button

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
	activation_scroll.scroll_vertical = 0
	var options := _zone_activation_options(card,zone,owner_id)
	if zone == "field" and _inspected_unit and _inspected_unit.card_data == card and _inspected_unit.owner_id == 0 and owner_id == 0 and not game_state.normal_actions_blocked():
		options = PrintDuel.activation_options(game_state,_inspected_unit)
	if game_state.print_mode and zone == "hand" and owner_id == 0:
		# 变幻和施放只在底部出现一次。卡文下方保留各自独立的起动项。
		var selected := selected_hand_card != null and selected_hand_card.card_data == card
		var shifting := selected and not Shift.choices(game_state,0,card).is_empty()
		var spell := card.card_type in [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL]
		var cast := selected and PrintDuel.has_menu(card)
		if selected and spell and not cast and not options.is_empty():
			cast = not PrintDuel.player_choices(game_state,0,card,null).is_empty()
		btn_direct_attack.visible = shifting or cast
		btn_direct_attack.text = "变幻" if shifting else ("施放魔法" if cast else "直接攻击")
		if cast and not shifting and spell:
			var early := PrintDuel.EarlySpells.handles(card)
			if not game_state.can_pay_hand(0,card) or (early and PrintDuel.player_choices(game_state,0,card,null).is_empty()):
				btn_direct_attack.text = "查看原因"
		btn_charge_mana.visible = selected and spell and options.is_empty() and (not cast or shifting)
	var status_text := ""
	if zone == "field" and card.id.begins_with("S12-") and owner_id >= 0 and owner_id <= 1:
		for unit:UnitInstance in game_state.boards[owner_id].get_attack_units()+game_state.boards[owner_id].get_guard_units():
			if unit.card_data == card:
				status_text = S12.status_text(game_state,unit)
				break
	activation_scroll.show()
	activation_panel.show()
	if options.is_empty() and status_text.is_empty():
		return
	if not status_text.is_empty():
		var status := Label.new()
		status.text = status_text
		status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		status.add_theme_color_override("font_color",Color("8de2ae"))
		activation_panel.add_child(status)
	if not options.is_empty():
		var caption := Label.new()
		caption.text = "可起动效果"
		caption.add_theme_color_override("font_color",Color("e8c27d"))
		activation_panel.add_child(caption)
	if options.is_empty():
		return
	var inspected_source := _inspected_unit if zone == "field" and _inspected_unit and _inspected_unit.card_data == card else null
	for option: Variant in options.keys():
		var button := _inspector_button(str(option))
		Choices.on_list_tap(button, func() -> void:
			if effect_choice_open: return
			var preserve_details := inspected_card == card
			if zone == "extra" and PrintDuel.extra_magic_source(game_state,owner_id,card) == "extra_spell":
				_queue_chain_callable(card,str(option),options[option],owner_id,"extra_spell",preserve_details)
				return
			if zone == "extra" and card.card_type == Enums.CardType.FORMATION:
				_queue_chain_callable(card,str(option),options[option],owner_id,"extra_formation",preserve_details)
				return
			var chain_action := zone not in ["hand","extra"] and card.id != "S12-C01" and not EffectChain.is_immediate_rule(options[option])
			if chain_action:
				_queue_chain_callable(card,str(option),options[option],0,zone,preserve_details,Callable(),inspected_source)
				return
			var follow: Dictionary = PrintDuel.resolve(options[option])
			_add_log(card.card_name + " · " + EffectChain.public_label(str(option)))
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
	if _has_damage_events():
		var damage_options := PrintDuel.damage_trigger_options(game_state,0)
		if not damage_options.is_empty():
			_choose_effect(_damage_trigger_source(),damage_options,false,Callable(),false,null,preserve_inspector)
			return
	if not game_state.pending_leave_triggers.is_empty():
		_finish_effect_choice.call_deferred(Callable())
		return
	_refresh_ui()
	if preserve_inspector:
		_restore_inspector(card,restore_owner,restore_zone)

func _clear_attack_selection_for_effect() -> void:
	selected_attacker_slot = null
	attack_drag_source = null
	attack_drag_started = false
	_attack_finger = -1
	_clear_attack_drag_visuals()
	_clear_slot_highlights()
	btn_direct_attack.visible = false
	_sync_player_attack_target()

@onready var foundations: Array[Label] = [p0_formation_label,p1_formation_label]

@onready var hand_hint: Label = $FooterTools/HandHint

const FIELD_ART := ["M1-144", "M1-145", "M1-146"]
var field_samples: Array[int] = [-1, -1]
@onready var arena_mat: Control = $Background

func _cycle_field(side: int) -> void:
	var active := game_state.boards[side].formation_slot
	if active:
		_inspected_unit = null
		inspected_zone = "formation"
		_preview(active,side)
		return
	field_samples[side] += 1
	if field_samples[side] >= FIELD_ART.size():
		field_samples[side] = -1
	_refresh_wing_panels()

var pile_buttons: Array[PileButton] = []
const PILES := ["墓地","移出游戏","额外卡组"]
@onready var battlefield: Control = $MainBattlefield/CenterBoard

var _tilt_enabled := false
var _show_damage := true

func _sync_view_preference(instant: bool = false) -> void:
	var full_cards: Variant = GameSettingsRef.get_val("duel_full_cards",false)
	for slot: BoardSlot in p0_atk_slots + p0_def_slots + p1_atk_slots + p1_def_slots:
		slot.set_full_cards(full_cards is bool and full_cards)
	var value: Variant = GameSettingsRef.get_val("duel_tilt",false)
	var enabled: bool = value is bool and value
	if instant:
		_tilt_enabled = enabled
		_apply_tilt_frame(1.0 if enabled else 0.0)
	elif _tilt_enabled != enabled:
		_tilt(enabled)
	var preview_pref: Variant = GameSettingsRef.get_val("show_combat_preview",true)
	var show: bool = preview_pref if preview_pref is bool else true
	if _show_damage != show:
		_show_damage = show
		if selected_attacker_slot:
			_highlight_valid_attack_targets()

func _tilt(enabled: bool) -> void:
	_tilt_enabled = enabled
	var target := 1.0 if enabled else 0.0
	if _tilt_tween:
		_tilt_tween.kill()
	if DisplayServer.get_name() == "headless" or GameSettingsRef.get_val("reduce_motion",false):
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
	var depth_biases := [0.105, 0.09, 0.075, 0.06]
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

func _build_hud() -> void:
	_auto_pass_toggle.toggled.connect(_set_auto_pass_empty)
	_sync_auto_pass_empty()
	$SidePanel/Toolbar/BtnMenu.pressed.connect(_show_menu)
	$SidePanel/Toolbar/BtnBattleLog.pressed.connect(_show_journal)
	$SidePanel/Toolbar/BtnSettings.pressed.connect(func() -> void: SettingsDialogRef.open(self))
	$SidePanel/Toolbar/BtnRulesHelp.pressed.connect(func() -> void: RulesHelpDialogRef.open(self))
	$DuelMenu/Center/Plate/Rows/BtnClose.pressed.connect(_close_menu)
	$DuelMenu/Center/Plate/Rows/BtnHome.pressed.connect(func() -> void:
		_confirm_leave_duel("返回主菜单", "当前对局尚未结束，确定要退出并返回主菜单吗？", func() -> void:
			get_tree().change_scene_to_file("res://scenes/Home.tscn")
		)
	)
	$DuelMenu.gui_input.connect(func(event: InputEvent) -> void:
		# 触摸屏可能在按下后补发鼠标事件，等抬手再收起遮罩，避免点到下面的法力区。
		if event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT):
			$DuelMenu.accept_event()
			if event.pressed: return
			_close_menu()
	)
	for p in 2:
		magic_zones[p].view_requested.connect(func(slot: int) -> void:
			_show_pile(p,false,"魔法区",slot)
		)
		var grave := $MainBattlefield/RightWing.get_node("P%dGravePanel" % p) as Panel
		grave.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
		var row := HBoxContainer.new()
		grave.add_child(row)
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.add_theme_constant_override("separation",4)
		for k in 3:
			var icon := PileButton.new()
			icon.kind = k as PileButton.Kind
			icon.name = "P%d%s" % [p,["Grave","Removed","Extra"][k]]
			icon.tooltip_text = PILES[k]+" · 点按查看卡牌"
			icon.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			icon.pressed.connect(_show_pile.bind(p,false,PILES[k]))
			if k == PileButton.Kind.EXTRA:
				$MainBattlefield/RightWing.add_child(icon)
			else:
				row.add_child(icon)
			pile_buttons.append(icon)
		var label := foundations[p]
		var zone := label.get_parent() as Panel
		zone.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
		var field_button := PileButton.new()
		field_button.kind = PileButton.Kind.DECK
		field_button.name = "FieldPreview"
		label.add_child(field_button)
		field_button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		field_button.pressed.connect(_cycle_field.bind(p))
	ai_opponent_toggle.toggled.connect(func(_enabled: bool) -> void:
		if game_state and game_state.print_mode and not game_state.is_game_over:
			_update_mode()
	)

func _supports_auto_pass() -> bool:
	return game_state.print_mode and not is_running_story

func _set_auto_pass_empty(enabled: bool) -> void:
	GameSettingsRef.set_val("auto_pass_empty", enabled)

func _sync_auto_pass_empty() -> void:
	var enabled := bool(GameSettingsRef.get_val("auto_pass_empty", true))
	_auto_pass_toggle.set_pressed_no_signal(enabled)
	var panel := get_node_or_null("InstantResponse") as PriorityPanel
	# 等弹窗关闭再让过，避免遮罩下方已经开始下一次选择。
	if not panel or $DuelMenu.visible: return
	var settings := get_node_or_null("SettingsDialogOverlay")
	if settings:
		if not settings.tree_exited.is_connected(_sync_auto_pass_empty):
			settings.tree_exited.connect(_sync_auto_pass_empty, CONNECT_ONE_SHOT | CONNECT_DEFERRED)
		return
	panel.sync_auto_pass(enabled)

func _show_menu() -> void:
	_auto_pass_toggle.visible = _supports_auto_pass()
	$DuelMenu.move_to_front()
	$DuelMenu.show()
	_web_battle_hud(false)
	$DuelMenu/Center/Plate/Rows/BtnClose.grab_focus()

func _close_menu() -> void:
	$DuelMenu.hide()
	_sync_auto_pass_empty.call_deferred()
	_web_battle_hud(true)

func _web_battle_hud(active: bool) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.dispatchEvent(new CustomEvent('ew-battle-hud',{detail:%s}))" % str(active))

func _show_journal() -> void:
	if inspected_card == null:
		$SidePanel.toggle_log()
		return
	selected_hand_card = null
	selected_attacker_slot = null
	_clear_slot_highlights()
	_hide_inspector()
	_sync_player_attack_target()

func _update_mode() -> void:
	if game_state.is_game_over:
		phase_label.text = "胜利" if game_state.winner_id == 0 else "战败"
	elif game_state.current_phase == Enums.Phase.TURN_START:
		phase_label.text = "抽牌后" if game_state.after_draw_window else "抽牌前"
	elif game_state.current_phase in [Enums.Phase.END,Enums.Phase.END_EFFECTS]:
		phase_label.text = "结束阶段"
	elif game_state.current_phase == Enums.Phase.HAND_ADJUST:
		phase_label.text = "手牌调整"
	elif star_dock or str(get_tree().get_meta("game_mode","free")) == "story":
		phase_label.text = "剧情对战"
	else:
		phase_label.text = "人机对战" if ai_opponent_toggle.button_pressed else "自由练习"

func _show_actions(inspecting: bool) -> void:
	var legacy := game_state and not game_state.print_mode
	var own := inspecting and inspected_owner_id == 0
	# 手牌充能恒居左侧，施放、变幻或备用起动按钮居右。演示局保留原顺序。
	var charge_index := 1 if legacy else 0
	if btn_hand_to_mana.get_index() != charge_index:
		$ActionControls/TopActions.move_child(btn_hand_to_mana,charge_index)
	$ActionControls/TopActions.visible = own or legacy
	$ActionControls/BottomActions.visible = not own or legacy
	btn_hand_to_mana.visible = legacy or inspected_zone == "hand"
	btn_charge_mana.visible = legacy or inspected_owner_id == 0
	legacy_draw.visible = legacy
	$SidePanel.inspect(inspecting)

func _arrange_duel() -> void:
	# 窗口尺寸变更在帧末分发。切换场景后旧战场可能已脱离窗口。
	if not is_inside_tree() or is_queued_for_deletion(): return
	Layout.arrange(self)

func _exit_tree() -> void:
	_web_battle_hud(false)
	if _old_aspect >= 0:
		get_window().content_scale_aspect = _old_aspect as Window.ContentScaleAspect

func _ready() -> void:
	preload("res://scenes/WebTouchCancel.gd").install(self)
	_web_battle_hud(true)
	# 原卡背和银圈属性图标均需要按屏幕尺寸做缩小采样。
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var window := get_window()
	if window.content_scale_size != Vector2i.ZERO and window.size.x >= window.size.y:
		_old_aspect = window.content_scale_aspect
		window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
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
	preview.material = preload("res://assets/duel/hand_card.tres")
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	$SidePanel.add_child(details)
	activation_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	activation_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	activation_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	activation_panel.add_theme_constant_override("separation",5)
	if not activation_scroll.get_parent():
		Choices.enable_touch_scroll(activation_scroll)
		$SidePanel.add_child(activation_scroll)
		activation_scroll.add_child(activation_panel)
	activation_scroll.hide()
	activation_panel.hide()
	preview.hide()
	details.hide()
	$SidePanel.install(preview,details,activation_scroll,btn_draw_card)
	activation_panel.child_order_changed.connect($SidePanel.arrange,CONNECT_DEFERRED)
	resized.connect(_arrange_duel)
	get_window().size_changed.connect(_arrange_duel,CONNECT_DEFERRED)
	_arrange_duel()
	_init_board_slots()
	_sync_view_preference(true)
	if get_tree().has_meta("home_duel_deck"):
		_duel_deck_name = str(get_tree().get_meta("home_duel_deck"))
		get_tree().remove_meta("home_duel_deck")
	_init_new_game()
	_wire_buttons()
	btn_charge_mana.text = "起动技能" if game_state.print_mode else "额外充能"
	btn_charge_mana.tooltip_text = "选中己方场上单位后起动其技能" if game_state.print_mode else "从额外卡组充能一张法力石"
	p1_hp_label.move_to_front()
	p1_hp_label.mouse_filter = Control.MOUSE_FILTER_STOP
	p1_hp_label.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	p1_hp_label.tooltip_text = _hero_target_btn.tooltip_text
	p1_hp_label.gui_input.connect(_on_player_target_input)
	_sync_player_attack_target()
	if game_state.print_mode:
		_bind_mana_panel(p0_mana_panel,0)
		_bind_mana_panel($MainBattlefield/LeftWing/P1ManaPanel,1)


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

func _start_star_battle(request: Dictionary) -> void:
	var run := StarBattle.new()
	if not run.start(game_state, request):
		push_error("无法载入星武装机关卡或牌组")
		get_tree().change_scene_to_file.call_deferred(StarCampaign.OPENING)
		return
	ai_opponent_toggle.button_pressed = true
	ai_opponent_toggle.hide()
	_star_difficulty = clampi(int(GameSettingsRef.get_val("default_difficulty",1)),0,2)
	btn_auto_play.text = "关卡详情"
	btn_story_demo.text = "重新开局"
	btn_deck_builder.text = "返回选关"
	star_dock = StarDock.new()
	star_dock.install(self,run,Layout.touch_span(self))
	$SidePanel.mount_story(star_dock)
	star_dock.leave_requested.connect(_leave_star_battle)
	star_dock.retry_requested.connect(_retry_star_battle)
	star_dock.command_requested.connect(_star_sortie)
	star_dock.aid_requested.connect(_star_aid)
	_add_log("试演 · " + run.stage.title + "   /   " + StarCampaign.opponent(run.stage).name)
	_add_log(game_state.rules.title + " · " + game_state.rules.summary())
	_add_log(run.stage.goal)
	_add_log(run.stage.formation)
	_show_opening_panel()

func _ai_level() -> int:
	return _star_difficulty if star_dock else int(get_tree().get_meta("difficulty",1))

func _leave_star_battle(index: int) -> void:
	_confirm_leave_duel("返回选关","本局进度会重置。已通过的试演仍会保留。",func() -> void:
		var setup := star_dock.battle.setup
		get_tree().set_meta(StarCampaign.BACK,{"index":index,"name":setup.name,"deck_id":setup.deck_id})
		get_tree().change_scene_to_file(StarCampaign.OPENING)
	)

func _retry_star_battle() -> void:
	if StarCampaign.launch(get_tree(),star_dock.battle.setup) != OK:
		_add_log("重试失败，请返回选关。")

func _star_aid(choice: String) -> void:
	if ai_busy or effect_choice_open or response_window_running: return
	var run := star_dock.battle
	if run.play_aid(choice):
		_add_log("剧情援助 · " + run.stage.aid_title + (" · " + run.companion_name() if not choice.is_empty() else ""))
	_refresh_ui()

func _star_sortie(option: Dictionary) -> void:
	if ai_busy or effect_choice_open or response_window_running: return
	_clear_attack_selection_for_effect()
	var run := star_dock.battle
	var origin: Control = star_dock
	var report := run.begin_sortie(option)
	if report.get("awaiting_response",false):
		report = await _combat_responses()
		run.finish_sortie(report)
	if not report.success:
		_add_log("目标已改变，请重新选择。")
	elif report.get("battle_cancelled",false):
		_add_log("本次同行出击已结束。")
	else:
		var endpoint: Control = p1_hp_label
		var defender: UnitInstance = report.get("defender")
		if defender:
			var slots := p1_def_slots if defender.current_zone == Enums.ZoneType.DEFENSE_ZONE else p1_atk_slots
			endpoint = slots[defender.slot_index]
		var amount := int(report.get("damage_dealt",report.get("damage_to_defender",0)))
		_strike(origin,endpoint,amount)
		_add_log("同行 · %s出击，造成 %d 点伤害。" % [run.companion_name(),amount])
		if report.attacker_destroyed: _add_log("同伴被击破，下个己方回合休整。")
	_refresh_ui()
	await _resolve_damage_trigger_window()

func _init_new_game() -> void:
	for node in get_children():
		if node.has_meta("combat_feedback"):
			node.queue_free()
	_close_opening_panel()
	_inspect_after_chain = null
	CardDatabase.initialize()
	field_samples.fill(-1)
	arena_mat.spotlight(null)
	game_state = GameState.new()
	game_state.rules = GameSettingsRef.duel_rules()
	details.hide()
	ai_opponent_toggle.button_pressed = get_tree().get_meta("auto_rival",true) if is_inside_tree() else true
	if is_inside_tree() and get_tree().has_meta(StarCampaign.ROUTE):
		_start_star_battle(StarCampaign.take_setup(get_tree()))
		return
	
	# 重开沿用同一副卡组，每次从原始清单恢复额外法力石的实际数量。
	var active_deck_info := DeckManager.load_deck_from_file(_duel_deck_name) if not _duel_deck_name.is_empty() else {"success":false}
	var saved := DeckManager.is_playable_save(active_deck_info)
	if not is_running_story and (not saved or CardData.is_print_id(str(active_deck_info.main[0]))):
		var ids: Array = active_deck_info.main if saved else DeckManager.get_preset_decks()["M1 · 赤炎"].main
		var rival := PrintDuel.start(game_state,ids)
		for id: String in (active_deck_info.extra if saved else DeckManager.get_preset_decks()["M1 · 赤炎"].extra):
			game_state.extra_deck[0].append(CardDatabase.get_card(id))
		PrintDuel.activate_destiny_sea(game_state,0)
		btn_charge_mana.text = "起动技能"
		btn_story_demo.text = "重新开局"
		details.show()
		if not saved and _duel_deck_name not in ["","__active_duel_deck__"]:
			_add_log("当前卡组无法加载或构筑不合法，本局使用默认实卡预组。")
		_add_log("对手牌组   " + rival)
		if game_state.destiny_sea_active[0]: _add_log("生命之泉 · 命运之海已启用。点选二重命运手牌查看放置条件。")
		if not ai_opponent_toggle.button_pressed:
			_add_log("单机练习 · 对手回合按 AI 代打，或按结束回合让对手跳过行动。")
		_add_log(game_state.rules.title + " · " + game_state.rules.summary())
		_show_opening_panel()
		return
	btn_story_demo.text = "剧情演示"
	_arrange_duel()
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
	if game_state.print_mode: opening_panel.rule_title = game_state.rules.title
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
	if game_state.current_phase != Enums.Phase.TURN_START or response_window_running or has_node("TurnStartBlocker"): return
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
	if not game_state.pending_leave_triggers.is_empty() or _has_damage_events():
		await _resolve_damage_trigger_window()
	while not game_state.pending_turn_start.is_empty() and not game_state.is_game_over:
		game_state.refresh_start_effects()
		if game_state.pending_turn_start.is_empty(): break
		var choosing_player := game_state.turn_start_order_player()
		if choosing_player >= 0:
			if _is_ai_priority_player(choosing_player):
				BattleAI.choose_turn_start_order(game_state)
			else:
				var choices := game_state.turn_start_options()
				var dialog := EffectOrder.new()
				add_child(dialog)
				dialog.present(choosing_player,choices.keys())
				var label: String = await dialog.chosen
				remove_child(dialog)
				dialog.queue_free()
				PrintDuel.resolve(choices[label])
			if not game_state.pending_leave_triggers.is_empty() and not game_state.is_game_over:
				await _resolve_leave_trigger_window()
			_refresh_ui()
			continue
		var event := game_state.pending_turn_start[0]
		if _is_ai_priority_player(event.owner_id):
			BattleAI.resolve_turn_start_effect(game_state)
		else:
			_choose_effect(event.card,game_state.turn_start_options(),false,chain_effect_done.emit)
			await chain_effect_done
		if not game_state.pending_leave_triggers.is_empty() and not game_state.is_game_over:
			await _resolve_leave_trigger_window()
		if event.get("zone","") != "hand" or event.card not in game_state.hand[event.owner_id]:
			_add_log("P%d 回合开始 · %s 已处理" % [event.owner_id,event.card.card_name])
		_refresh_ui()
	await _response_window("抽牌后" if game_state.after_draw_window else "回合开始 · 抽牌前")
	if game_state.current_phase == Enums.Phase.DRAW and not game_state.pending_leave_triggers.is_empty():
		await _resolve_leave_trigger_window()
		if game_state.after_draw_window: await _response_window("抽牌后")
	_release_turn_input(blocker)
	if not game_state.is_game_over:
		if game_state.used.has("turn_draw_replaced"):
			_add_log("P%d 的通常抽牌已替代" % game_state.active_player_id)
		else:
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
	if not legacy_draw.pressed.is_connected(_on_draw_card_pressed):
		legacy_draw.pressed.connect(_on_draw_card_pressed)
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
	if has_node("LeaveDuelConfirm"): return
	if game_state == null or game_state.is_game_over:
		on_confirm.call_deferred()
		return
	# 与战场共用视口，移动端和 Web 不需要额外的独占子窗口。
	var layer := ColorRect.new()
	layer.name = "LeaveDuelConfirm"
	layer.color = Color("07111edb")
	layer.z_index = 100
	add_child(layer)
	layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var center := CenterContainer.new()
	layer.add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var plate := PanelContainer.new()
	Style.dialog(plate,32)
	center.add_child(plate)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",22)
	plate.add_child(stack)
	var title := Label.new()
	title.text = title_txt
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",34)
	title.add_theme_color_override("font_color",Color("f4d497"))
	stack.add_child(title)
	var message := Label.new()
	message.text = msg_txt
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.add_theme_font_size_override("font_size",25)
	stack.add_child(message)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",24)
	stack.add_child(row)
	for confirm: bool in [false,true]:
		var button := Button.new()
		button.name = "ConfirmLeave" if confirm else "KeepPlaying"
		button.text = title_txt if confirm else "继续对局"
		button.custom_minimum_size = Vector2(286,Layout.touch_span(self))
		row.add_child(button)
		if confirm: Style.primary(button,26)
		else: Style.command(button,25,true)
		button.pressed.connect(func() -> void:
			if layer.is_queued_for_deletion(): return
			layer.queue_free()
			if confirm: on_confirm.call_deferred()
		)
		if not confirm: button.grab_focus()

func _on_deck_builder_pressed() -> void:
	if star_dock:
		_leave_star_battle(StarCampaign.STAGES.find(star_dock.battle.stage))
		return
	_confirm_leave_duel("前往卡组构筑", "当前对局尚未结束，确定要离开并前往卡组构筑吗？", func() -> void:
		get_tree().change_scene_to_file("res://scenes/DeckBuilder.tscn")
	)

func _refresh_ui(keep_attacker: UnitInstance = null, schedule_triggers: bool = true) -> void:
	_opponent_move_slot = null
	selected_hand_card = null
	selected_attacker_slot = null
	_hide_inspector()
	btn_charge_mana.text = "起动技能" if game_state.print_mode else "额外充能"
	btn_charge_mana.tooltip_text = "选中己方场上单位后起动其技能" if game_state.print_mode else "从额外卡组充能一张法力石"
	btn_end_turn.text = "跳过对手" if game_state.print_mode and game_state.active_player_id == 1 and not ai_opponent_toggle.button_pressed else "结束回合"
	# 回合、手牌及玩家信息仅展示一次。
	var own := game_state.active_player_id == 0
	hand_hint.text = "手牌    %d" % game_state.hand[0].size()
	$MainBattlefield/LeftWing/P0Info.update_life(game_state.player_hp[0],own)
	$MainBattlefield/LeftWing/P1Info.update_life(game_state.player_hp[1],not own)
	arena_mat.update_turn(own,game_state.hand[1].size())
	var turn := ceili(game_state.current_turn * 0.5) if star_dock else game_state.current_turn
	turn_label.text = "第 %d 回合   ·   %s" % [turn,"己方行动" if own else "对手行动"]
	turn_label.add_theme_color_override("font_color",Style.CYAN if own else Style.CORAL)
	_update_mode()
	if star_dock: star_dock.refresh()
	if game_state.is_game_over:
		turn_label.text = "第 %d 回合   ·   %s" % [turn,phase_label.text]
		_add_log(phase_label.text + " · " + game_state.game_over_reason)

	# 刷新手牌
	for child in hand_container.get_children():
		hand_container.remove_child(child)
		child.queue_free()
	
	for card in game_state.hand[0]:
		var card_view: CardView = CardViewScene.instantiate()
		hand_container.add_child(card_view)
		card_view.setup_card(card)
		card_view.drag_layer = drag_overlay
		card_view.card_pressed.connect(_on_hand_card_selected)
		card_view.card_dropped.connect(_on_hand_card_dropped)
	$BottomArea.fit(Layout.touch_span(self))
	
	# 刷新棋盘槽位与护卫高亮
	for i in range(3):
		for slot: BoardSlot in [p0_atk_slots[i],p0_def_slots[i]]:
			var u: UnitInstance = game_state.boards[0].attack_slots[i] if slot == p0_atk_slots[i] else game_state.boards[0].defense_slots[i]
			if u: ActionValidator.refresh_attack_limit(game_state,u)
			var check := ActionValidator.can_declare_attack(game_state,u,Enums.TargetType.PLAYER,0)
			slot.ready_to_attack = check in [Enums.ActionResult.SUCCESS,Enums.ActionResult.FAIL_GUARD_BLOCKED]
		p0_atk_slots[i].set_unit(game_state.boards[0].attack_slots[i],game_state)
		p0_def_slots[i].set_unit(game_state.boards[0].defense_slots[i],game_state)
		p1_atk_slots[i].set_unit(game_state.boards[1].attack_slots[i],game_state)
		p1_def_slots[i].set_unit(game_state.boards[1].defense_slots[i],game_state)
	
	# 刷新两翼专属区域（法力区/阵型区/魔法区/墓地额外）
	_refresh_wing_panels(schedule_triggers)
	
	_update_guard_highlights()
	_sync_player_attack_target()
	if keep_attacker:
		for candidate: BoardSlot in p0_atk_slots + p0_def_slots:
			if candidate.occupying_unit == keep_attacker:
				selected_attacker_slot = candidate
				break
	if selected_attacker_slot and selected_attacker_slot.occupying_unit:
		_highlight_valid_attack_targets()

func _refresh_wing_panels(schedule_triggers: bool = true) -> void:
	var available := false
	for si in game_state.stones[0].size():
		if not PrintDuel.stone_options(game_state,0,si).is_empty():
			available = true
			break
	for p in 2:
		var well := [p0_mana_panel,p1_mana_panel_label.get_parent()][p] as ManaWell
		var source := game_state.free_mana_count[p] if game_state.allow_free_mana else 0
		well.display(game_state.available_mana(p),source,p==0 and available)
	var guide := "点按手牌查看详情，再点亮起的格子部署。"
	if game_state.is_game_over:
		guide = game_state.game_over_reason
	elif game_state.current_phase == Enums.Phase.OPENING:
		guide = "可保留起手牌，或整手洗回后等量重抽一次。"
	elif game_state.current_phase == Enums.Phase.HAND_ADJUST:
		guide = "请将手牌调整至 %d 张。" % game_state.hand_limit
	elif game_state.is_turn_window():
		guide = "点选可用的卡牌或让过优先权。"
	elif game_state.active_player_id != 0:
		guide = "等待对手行动，有机会响应时会提示你。" if ai_opponent_toggle.button_pressed else "让 AI 代打对手回合，或直接跳过对手。"
	elif available:
		guide = "法力区有可起动的灵石。点开法力区，选中灵石查看效果。"
	elif not game_state.has_placed_mana_this_turn:
		guide = "拖动手牌到左侧法力区，或点选手牌后选择「手牌充能」。"
		if game_state.can_use_extra_stone(0):
			guide = "可用「手牌充能」或「额外下石」，本回合合计一次。"
	$SidePanel.guide(star_dock.guide(guide) if star_dock else guide)
	$SidePanel.show_usage(game_state.active_player_id==0 and not game_state.is_game_over,game_state.has_placed_mana_this_turn,game_state.has_summoned_spirit_this_turn)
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
			_free_mana_btn.tooltip_text = "从额外卡组放置纯法力石，与手牌充能共享每回合 1 次。" if s_cnt > 0 else "额外卡组没有剩余法力石，仍可用手牌充能。"
			_free_mana_btn.disabled = not game_state.can_use_extra_stone(0)
		else:
			_free_mana_btn.visible = false
	
	for p in foundations.size():
		magic_zones[p].display(FieldMagic.overview(game_state,p),p==0)
		for k in 3:
			var pile: Array = [game_state.graveyard[p],game_state.removed[p],game_state.extra_deck[p]][k]
			var caption := ""
			if k == PileButton.Kind.EXTRA and _may_use_extra(p):
				for card: CardData in pile:
					if card.card_type == Enums.CardType.FORMATION and not _zone_activation_options(card,"extra",p).is_empty():
						caption = "可布阵"
						break
					if card.id in PrintDuel.Angels.IDS and PrintDuel.Angels.available(game_state,p,card):
						caption = "可放置"
						break
					if not PrintDuel.extra_magic_source(game_state,p,card).is_empty() and not _zone_activation_options(card,"extra",p).is_empty():
						caption = "可用魔法"
						break
			pile_buttons[p*3+k].display(pile.size(),caption)
		var form := game_state.boards[p].formation_slot
		if form:
			field_samples[p] = -1
		var shown := form
		if not form and field_samples[p] >= 0:
			shown = CardDatabase.get_card(FIELD_ART[field_samples[p]])
		var texture: Texture2D = null
		if shown and (shown.id in FIELD_ART or PrintDuel.Formations.handles(shown)):
			texture = DuelArtRef.get_art_texture(shown)
		arena_mat.set_field(p, texture)
		var caption := "阵型预览 ›"
		var badge := "阵型" if form else ""
		if shown:
			caption = ("" if form else "试看·") + shown.card_name
			if form and PrintDuel.Formations.handles(form) and not PrintDuel.Formations.active(game_state,p):
				caption += " · 失效"
				badge = "失效"
		if form and not _zone_activation_options(form,"formation",p).is_empty():
			caption = "起动 · "+form.card_name
		var button := foundations[p].get_node("FieldPreview") as PileButton
		button.display(game_state.deck[p].size(),caption,badge)
		button.tooltip_text = "查看或起动场上阵型" if form else "循环试看三张阵型背景，再点恢复。只改变画面。"
	if schedule_triggers and game_state.print_mode and not game_state.effect_chain.is_open and not game_state.is_game_over and not game_state.normal_actions_blocked() and not game_state.pending_leave_triggers.is_empty() and not game_state.effect_chain.is_resolving and not effect_choice_open and not leave_trigger_window_open:
		call_deferred("_resolve_leave_trigger_window")

func _get_element_name(elem: Enums.Element) -> String:
	match elem:
		Enums.Element.FIRE: return "火(红)"
		Enums.Element.WATER: return "水(蓝)"
		Enums.Element.WIND: return "风(绿)"
		Enums.Element.EARTH: return "地(黄)"
		Enums.Element.LIGHT: return "光(白)"
		Enums.Element.DARK: return "暗(紫)"
		_: return "无(黑)"

func _stone_name(card: CardData) -> String:
	var actual := card.produced_mana()
	return "无徽章 · 不产法力" if actual < 0 else _get_element_name(actual as Enums.Element)

func _cost_text(cost: Dictionary, variable: bool) -> String:
	var pieces: Array[String] = []
	for elem: int in cost:
		if cost[elem] <= 0: continue
		var name_text := "黑(任意)" if elem == Enums.Element.NEUTRAL else _get_element_name(elem as Enums.Element)
		pieces.append("%d%s" % [cost[elem],name_text])
	if variable: pieces.append("X")
	return "0 费" if pieces.is_empty() else " + ".join(pieces)

func _format_card_threshold_requirement(card: CardData, brief := false) -> String:
	if card.variable_cost:
		var printed := card.element_cost.duplicate()
		var generic := card.total_cost
		for n: int in printed.values(): generic -= n
		printed[Enums.Element.NEUTRAL] = generic
		return _cost_text(printed,true)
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
	if brief: return " + ".join(parts)
	return "[" + " + ".join(parts) + " / 共需%d张]" % card.total_cost

func _explain_missing_mana(card: CardData, mana_zone: Array) -> String:
	var counts: Dictionary = {}
	for elem in mana_zone:
		var e: int = elem as int
		counts[e] = counts.get(e, 0) + 1
	
	var missing: Array[String] = []
	var produced := mana_zone.size()-mana_zone.count(-1)
	if produced < card.total_cost:
		missing.append("总法力还缺 %d 张" % (card.total_cost - produced))
	
	for req_key in card.element_cost:
		var req_elem: int = req_key as int
		var req_num: int = card.element_cost[req_key]
		var current_have: int = counts.get(req_elem, 0)
		if current_have < req_num:
			missing.append("缺失 %d 张【%s】属性魂石" % [req_num - current_have, _get_element_name(req_elem as Enums.Element)])
	
	return "；".join(missing)

func _update_guard_highlights() -> void:
	for slot in p1_def_slots:
		if slot.occupying_unit != null:
			slot.update_visuals("GUARD_ACTIVE")
		else:
			slot.update_visuals("NORMAL")
	
	if selected_attacker_slot and selected_attacker_slot.occupying_unit:
		var attacker: UnitInstance = selected_attacker_slot.occupying_unit
		btn_direct_attack.visible = CombatResolver.preview_attack(game_state,attacker,Enums.TargetType.PLAYER,0).success
	else:
		btn_direct_attack.hide()
	_sync_player_attack_target()

func _sync_player_attack_target() -> void:
	if not is_instance_valid(_hero_target_btn) or not game_state:
		return
	var active_attacker: UnitInstance = null
	if selected_attacker_slot and selected_attacker_slot.occupying_unit:
		active_attacker = selected_attacker_slot.occupying_unit
	elif attack_drag_source and attack_drag_source.occupying_unit:
		active_attacker = attack_drag_source.occupying_unit
	var ready := false
	var dmg := 0
	var guard_blocked := false
	if active_attacker and active_attacker.owner_id == 0:
		var check := CombatResolver.preview_attack(game_state, active_attacker, Enums.TargetType.PLAYER, 0)
		ready = check.success
		if ready:
			dmg = int(check.damage_dealt)
		else:
			guard_blocked = check.error_code == Enums.ActionResult.FAIL_GUARD_BLOCKED
	_hero_target_btn.disabled = not ready
	var hint := "护卫保护中" if guard_blocked else ""
	if ready: hint = "直击  −%d" % dmg if _show_damage else "可直击"
	_hero_target_btn.accessibility_name = hint if not hint.is_empty() else "对手生命条"
	$MainBattlefield/LeftWing/P1Info.show_target(hint,ready)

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
			_choose_effect(unit.card_data,choices,true,Callable(),false,null,preserve_details,true,0,"field",unit)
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
	_queue_chain_callable(card,label+" · "+_stone_name(card),action,0,"extra_stone" if from_extra else "hand_stone")

func _on_draw_card_pressed() -> void:
	if game_state.normal_actions_blocked(): return
	if game_state.print_mode:
		if has_node("CardZoom"): return
		if inspected_card == null:
			_add_log("先点选一张卡牌，再查看大图")
			return
		var panel := Button.new()
		panel.name = "CardZoom"
		panel.accessibility_name = "关闭大图"
		panel.z_index = 40
		var shade := StyleBoxFlat.new()
		shade.bg_color = Color("030b16ef")
		for state: String in ["normal","hover","pressed","focus"]:
			panel.add_theme_stylebox_override(state,shade)
		add_child(panel)
		panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if preview.texture != null:
			panel.icon = preview.texture
		elif inspected_card != null:
			DuelArtRef.render(panel, inspected_card.id, false)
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
	$BottomArea.reveal(card_view)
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
	
	# 实卡局已在右栏展示门槛，不把手牌预览写进对战记录。
	if game_state.print_mode:
		for slot: BoardSlot in p0_atk_slots + p0_def_slots:
			if _can_deploy(card_view.card_data,slot):
				slot.update_visuals("DROP_VALID")
		return
	_add_log("选中 %s  ·  %s" % [card_view.card_data.card_name,_format_card_threshold_requirement(card_view.card_data)])
	if game_state.can_pay_hand(0,card_view.card_data):
		for slot in p0_atk_slots:
			if slot.occupying_unit == null:
				slot.update_visuals("DROP_VALID")
		for slot in p0_def_slots:
			if slot.occupying_unit == null:
				slot.update_visuals("DROP_VALID")
	else:
		var missing_info: String = _explain_missing_mana(card_view.card_data, game_state.available_mana(0))
		_add_log("[color=red]属性法力门槛不足！(%s)[/color]" % missing_info)

func _on_hand_card_dropped(card_view: CardView, drop_pos: Vector2) -> void:
	if game_state.normal_actions_blocked() or response_window_running or effect_choice_open or game_state.is_game_over or game_state.active_player_id != 0:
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

	if game_state.print_mode and card_view.card_data.id in PrintDuel.Runes.ATTACHED:
		for slot: BoardSlot in p0_atk_slots + p0_def_slots + p1_atk_slots + p1_def_slots:
			if slot.occupying_unit and slot.get_global_rect().has_point(drop_pos):
				card_view.return_home()
				if selected_hand_card != card_view: _on_hand_card_selected(card_view)
				if selected_hand_card == card_view: _cast_selected(slot.occupying_unit)
				return
	if game_state.print_mode and card_view.card_data.id in PrintDuel.Runes.PLACED and magic_zones[0].get_global_rect().has_point(drop_pos):
		card_view.return_home()
		if selected_hand_card != card_view: _on_hand_card_selected(card_view)
		if selected_hand_card == card_view: _cast_selected(null)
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

func _manual_field(player: int) -> bool:
	return game_state.print_mode and player == game_state.active_player_id and not _is_ai_priority_player(player) and not ai_busy and not effect_choice_open and not response_window_running

func _field_slots(player: int) -> Array:
	return p0_atk_slots+p0_def_slots if player == 0 else p1_atk_slots+p1_def_slots

func _show_move_targets(source: BoardSlot) -> bool:
	var p := source.slot_owner_id
	if not _manual_field(p): return false
	var found := false
	for target: BoardSlot in _field_slots(p):
		if target.occupying_unit or target.zone_type == source.zone_type: continue
		if game_state.voluntary_move_error(p,source.occupying_unit,target.zone_type,target.slot_index).is_empty():
			target.update_visuals("MOVE_VALID")
			found = true
	return found

func _select_opponent_move(slot: BoardSlot) -> void:
	if not _show_move_targets(slot): return
	_opponent_move_slot = slot
	slot.update_visuals("ATTACKER")
	slot.status_label.text = "选择空位"

func _move_to_slot(source: BoardSlot, target: BoardSlot) -> void:
	var p := source.slot_owner_id
	if not _manual_field(p) or target.slot_owner_id != p: return
	var unit := source.occupying_unit
	var reason := game_state.voluntary_move_error(p,unit,target.zone_type,target.slot_index)
	if not reason.is_empty():
		_add_log(reason)
		return
	if not game_state.move_voluntarily(p,unit,target.zone_type,target.slot_index): return
	var origin := source.get_global_rect().get_center()
	var zone := "攻击" if target.zone_type == Enums.ZoneType.ATTACK_ZONE else "防守"
	_add_log("P%d · %s 移至%s区%d" % [p,unit.card_data.card_name,zone,target.slot_index+1])
	_clear_attack_selection_for_effect()
	_refresh_ui()
	_fly_card(unit.card_data,origin,target)

func _on_slot_clicked(slot: BoardSlot) -> void:
	if game_state.print_mode:
		if selected_hand_card and selected_hand_card.card_data.id in PrintDuel.Runes.ATTACHED and slot.occupying_unit:
			if not game_state.normal_actions_blocked() and not response_window_running: _cast_selected(slot.occupying_unit)
			return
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
		if game_state.normal_actions_blocked() or game_state.is_game_over: return
		if game_state.active_player_id == 1:
			if _opponent_move_slot and not slot.occupying_unit and slot.slot_owner_id == 1:
				_move_to_slot(_opponent_move_slot,slot)
			else:
				var previous := _opponent_move_slot
				_clear_slot_highlights()
				if slot.slot_owner_id == 1 and slot.occupying_unit and previous != slot:
					_select_opponent_move(slot)
			return
		if not slot.occupying_unit and selected_attacker_slot and not selected_hand_card and slot.slot_owner_id == 0:
			_move_to_slot(selected_attacker_slot,slot)
			return
		if selected_hand_card and (selected_hand_card.card_data.id in PrintDuel.SPELLS or selected_hand_card.card_data.id == PrintDuel.Spells.P3.KNIFE) and slot.occupying_unit:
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
		_add_log("部署条件已改变，此次部署失败。")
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
			choices["埋伏盖放 · "+dest] = EffectChain.covered(_resolve_deployment.bind(card,slot,source,true))
		if choices.is_empty():
			_add_log("无法部署，请检查卡类、门槛、唯一与回合次数")
		elif ActionValidator.is_m1_11_special_deploy(game_state,0,card):
			_resolve_zone_action_followup(card,PrintDuel.resolve(choices.values()[0]))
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
	var movable := _show_move_targets(selected_attacker_slot)
	var direct := CombatResolver.preview_attack(game_state, attacker_unit, Enums.TargetType.PLAYER, 0)
	btn_direct_attack.visible = direct.success
	if direct.success:
		btn_direct_attack.text = "直击 · %d" % direct.damage_dealt if _show_damage else "直击对手"
	var available: bool = direct.success
	for slot: BoardSlot in p1_atk_slots + p1_def_slots:
		if not slot.occupying_unit:
			continue
		var kind := Enums.TargetType.DEFENSE_ZONE if slot.zone_type == Enums.ZoneType.DEFENSE_ZONE else Enums.TargetType.ATTACK_ZONE
		var result := CombatResolver.preview_attack(game_state, attacker_unit, kind, slot.slot_index)
		if result.success:
			available = true
			if _show_damage:
				slot.show_forecast(result)
			else:
				slot.update_visuals("TARGET_VALID")
				slot.status_label.text = "可攻击"
		elif result.error_code == Enums.ActionResult.FAIL_GUARD_BLOCKED:
			slot.status_label.show()
			slot.status_label.text = "护卫保护中"
	if available or movable:
		selected_attacker_slot.update_visuals("ATTACKER")
		selected_attacker_slot.status_label.text = "再点取消" if available else "选择空位"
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
	if not atk_unit: return
	var target_kind := Enums.TargetType.DEFENSE_ZONE if target_slot.zone_type == Enums.ZoneType.DEFENSE_ZONE else Enums.TargetType.ATTACK_ZONE
	if game_state.print_mode and not skip_trigger and atk_unit:
		var legal := CombatResolver.preview_attack(game_state,atk_unit,target_kind,target_slot.slot_index)
		if legal.success:
			var triggers := PrintDuel.attack_trigger_options(game_state,atk_unit)
			if not triggers.is_empty():
				_choose_effect(atk_unit.card_data,triggers,false,Callable(self,"_continue_slot_attack").bind(attacker_slot,target_slot),false,atk_unit)
				return
	await _resolve_player_attack(attacker_slot,target_kind,target_slot.slot_index)

func _combat_responses() -> Dictionary:
	var state := game_state
	var blocker := Control.new()
	blocker.name = "CombatBlocker"
	blocker.mouse_filter = Control.MOUSE_FILTER_STOP
	blocker.z_index = 20
	add_child(blocker)
	blocker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_viewport().gui_release_focus()
	var old_focus := focus_behavior_recursive
	focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED
	_refresh_ui()
	var report := {"awaiting_response":true}
	while report.get("awaiting_response",false):
		var attacker: UnitInstance = game_state.pending_combat.attacker
		if not game_state.pending_leave_triggers.is_empty():
			await _resolve_leave_trigger_window()
			if state != game_state or state.is_game_over:
				state.pending_combat.clear()
				state.effect_chain.finish()
				state.response_player = -1
				report = {"success":true,"battle_cancelled":true}
				break
		await _response_window("战斗中 · " + attacker.card_data.card_name)
		if state != game_state:
			report = {"success":false,"error_code":Enums.ActionResult.FAIL_INVALID_TARGET}
			break
		report = CombatResolver.resume_combat(game_state)
		if report.has("retarget"):
			var choices: Dictionary = report.retarget
			var label: String = choices.keys()[0]
			if not _is_ai_priority_player(attacker.owner_id) and choices.size() > 1:
				var dialog := EffectOrder.new()
				add_child(dialog)
				dialog.present(attacker.owner_id,choices.keys(),"重新选择攻击对象")
				label = await dialog.chosen
				remove_child(dialog)
				dialog.queue_free()
			_add_log("重新选择攻击对象 · " + label)
			report = PrintDuel.resolve(choices[label])
	remove_child(blocker)
	blocker.queue_free()
	focus_behavior_recursive = old_focus
	return report

func _settle_combat_protection() -> void:
	if not game_state.pending_leave_triggers.is_empty() and game_state.pending_leave_triggers[0].get("kind") in [CombatResolver.Destruction.EVENT,PrintDuel.DamageWindow.EVENT]:
		await _resolve_leave_trigger_window()

func _resolve_player_attack(attacker_slot: BoardSlot,kind: Enums.TargetType,slot: int) -> void:
	var atk_unit := attacker_slot.occupying_unit
	var report := CombatResolver.resolve_combat(game_state,atk_unit,kind,slot,null,true,true)
	if report.get("awaiting_response",false):
		report = await _combat_responses()
	if not report.success:
		_add_log("请先攻击防守区护卫" if report.error_code == Enums.ActionResult.FAIL_GUARD_BLOCKED else "当前目标不可攻击")
		return
	await _settle_combat_protection()
	if report.get("battle_cancelled",false):
		_add_log("本次攻击结束，未造成战斗伤害。")
	elif report.target_type == "PLAYER":
		_strike(attacker_slot,p1_hp_label,report.damage_dealt,atk_unit)
		_add_log("[color=red]%s 直击 %d 点，对手剩余 %d 生命。[/color]" % [atk_unit.card_data.card_name,report.damage_dealt,report.opponent_remaining_hp])
		if game_state.is_game_over:
			_add_log("[color=green]🏆 游戏胜利！达成胜负条件: 对手生命归零！[/color]")
	else:
		var defender: UnitInstance = report.defender
		var actual_target: BoardSlot = (p1_def_slots if defender.current_zone == Enums.ZoneType.DEFENSE_ZONE else p1_atk_slots)[defender.slot_index]
		_strike(attacker_slot,actual_target,report.damage_to_defender,atk_unit)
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
		var player_damage := int(report.get("damage_to_defending_player",0)) - int(report.get("piercing_damage_dealt",0))
		if player_damage > 0:
			_add_log("对方玩家受到 %d 点伤害，剩余 %d 生命。" % [player_damage,report.opponent_remaining_hp])
		if report.get("damage_to_attacking_player",0) > 0:
			_add_log("我方玩家受到 %d 点伤害，剩余 %d 生命。" % [report.damage_to_attacking_player,game_state.player_hp[0]])
		if report.defender_destroyed:
			_add_log("[color=red]💥 敌方单位被击破！[/color]")
		if report.attacker_destroyed:
			_add_log("[color=red]💥 己方单位被击破！[/color]")
		elif atk_unit != null and atk_unit.can_attack():
			_add_log("[color=cyan]⚔️ 【%s】具备连击能力，本回合仍可发起攻击！[/color]" % atk_unit.card_data.card_name)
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
	if u and c.id in PrintDuel.SPELLS and not PrintDuel.valid_cast_target(game_state,0,c,u):
		_add_log("无法施放，该战魂不能成为这张魔法的对象")
		return
	var choices := PrintDuel.player_choices(game_state,0,c,u)
	if not choices.is_empty():
		_choose_effect(c,choices,true,Callable(),false,null,false,true,0,"hand")
		return
	if not u or c.id not in PrintDuel.SPELLS:
		var reason := PrintDuel.Spells.hint(game_state,0,c)
		if reason.is_empty() and c.id in PrintDuel.Runes.ATTACHED: reason = "该战魂不能成为结界对象"
		if reason.is_empty():
			reason = Responses.unavailable_reason(game_state,0,c) if c.id in PrintDuel.Spells.P3.IDS else "请检查法力门槛、战区空位及可选目标"
		_add_log("无法施放，"+reason)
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
	
	await _resolve_player_attack(origin,Enums.TargetType.PLAYER,0)

func _continue_direct_attack(attacker_slot: BoardSlot) -> void:
	if not is_instance_valid(attacker_slot) or not attacker_slot.occupying_unit:
		return
	selected_attacker_slot = attacker_slot
	_on_direct_attack_pressed(true)

func _on_player_target_input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed) or (event is InputEventScreenTouch and event.pressed):
		p1_hp_label.accept_event()
		if selected_attacker_slot:
			_on_direct_attack_pressed()
		else:
			_add_log("先选一张己方单位，再点对手生命值发动直击")

func _input(event: InputEvent) -> void:
	if star_dock and star_dock.handles_input(event): return
	if has_node("LeaveDuelConfirm"):
		if event.is_action_pressed("ui_cancel"):
			$LeaveDuelConfirm.queue_free()
			get_viewport().set_input_as_handled()
		return
	if opening_panel or (game_state and game_state.normal_actions_blocked()): return
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if attack_drag_source:
		if event is InputEventScreenTouch and event.index != _attack_finger:
			get_viewport().set_input_as_handled()
			return
		# A menu or a response may have appeared between down and cancel.
		if (event is InputEventScreenTouch or event is InputEventMouseButton) and event.canceled:
			_clear_attack_selection_for_effect()
			return
	if has_node("CardZoom"):
		if event.is_action_pressed("ui_cancel"):
			$CardZoom.queue_free()
			get_viewport().set_input_as_handled()
		return
	if $DuelMenu.visible:
		if event.is_action_pressed("ui_cancel"):
			_close_menu()
			get_viewport().set_input_as_handled()
		return
	if has_node("TurnStartBlocker") or has_node("CombatBlocker"): return
	if not game_state or ai_busy or effect_choice_open or response_window_running or get_node_or_null("PileView") != null: return
	if has_node("FreeManaPickerOverlay") or has_node("ExtraStonePickerOverlay"): return
	var mouse: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
	if event is InputEventScreenTouch or mouse:
		var finger: int = event.index if not mouse else -1
		if event.pressed and not attack_drag_source:
			attack_drag_source = _own_slot_at(event.position)
			_attack_finger = finger if attack_drag_source else -1
			attack_drag_started = false
			attack_drag_origin = event.position
		elif not event.pressed and attack_drag_source and finger == _attack_finger:
			if attack_drag_started:
				_handle_attack_drop(event.position)
			_clear_attack_drag_visuals()
			attack_drag_source = null
			_attack_finger = -1
			attack_drag_started = false
			_sync_player_attack_target()
	elif attack_drag_source and ((event is InputEventMouseMotion and _attack_finger == -1) or (event is InputEventScreenDrag and event.index == _attack_finger)):
		var threshold := 16.0 if _attack_finger == -1 else 22.0
		if not attack_drag_started and event.position.distance_to(attack_drag_origin) >= threshold:
			_begin_attack_drag(attack_drag_source)
		if attack_drag_started:
			_update_attack_drag_visuals(event.position)

func _own_slot_at(pos: Vector2) -> BoardSlot:
	var p := game_state.active_player_id if game_state.print_mode else 0
	if game_state.print_mode and not _manual_field(p): return null
	for slot: BoardSlot in _field_slots(p):
		if slot.occupying_unit and not slot.occupying_unit.face_down and slot.get_global_rect().has_point(pos):
			return slot
	return null

func _handle_attack_drop(pos: Vector2) -> void:
	if not attack_drag_source or not attack_drag_source.occupying_unit:
		return
	if game_state.print_mode:
		for target: BoardSlot in _field_slots(attack_drag_source.slot_owner_id):
			if target.get_global_rect().has_point(pos):
				_move_to_slot(attack_drag_source,target)
				return
		if attack_drag_source.slot_owner_id == 1: return
	for slot: BoardSlot in p1_atk_slots + p1_def_slots:
		if slot.occupying_unit and slot.get_global_rect().has_point(pos):
			_execute_attack_on_slot(attack_drag_source,slot)
			return
	if _hero_target_btn.get_global_rect().has_point(pos):
		selected_attacker_slot = attack_drag_source
		_on_direct_attack_pressed()
		return
	_add_log("攻击未执行 · 将单位拖到对方可攻击的卡牌或生命值上")

func _begin_attack_drag(source: BoardSlot) -> void:
	attack_drag_started = true
	if source.slot_owner_id == 1:
		_select_opponent_move(source)
	else:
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
	if _hero_target_btn.get_global_rect().has_point(end_pos):
		hovering_target = true
	else:
		for s: BoardSlot in p1_atk_slots + p1_def_slots:
			if s.occupying_unit and s.get_global_rect().has_point(end_pos):
				hovering_target = true
				break
	var col := Color("ff5947") if hovering_target else Color("ffda73")
	var glow_col := Color(1.0, 0.28, 0.20, 0.48) if hovering_target else Color(1.0, 0.55, 0.18, 0.34)
	if game_state.print_mode:
		var p := attack_drag_source.slot_owner_id
		for target: BoardSlot in _field_slots(p):
			if not target.get_global_rect().has_point(end_pos): continue
			if game_state.voluntary_move_error(p,attack_drag_source.occupying_unit,target.zone_type,target.slot_index).is_empty():
				col = Color("62dc93")
				glow_col = Color(0.3,1.0,0.4,0.4)
			break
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
	var forced := game_state.required_attack()
	if not forced.is_empty():
		_add_log("[color=yellow]请先用【%s】进行攻击。[/color]" % forced.unit.card_data.card_name)
		return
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
	await _handoff_turn()

func _handoff_turn() -> void:
	await _play_end_phase()
	if game_state.is_game_over or game_state.current_phase != Enums.Phase.TURN_START: return
	var active_name: String = "己方 (P0)" if game_state.active_player_id == 0 else "对手 (P1)"
	var display_turn := ceili(game_state.current_turn * 0.5) if star_dock else game_state.current_turn
	_add_log("[color=gray]--- 移交回合，轮到【%s】行动 (第 %d 回合) ---[/color]" % [active_name, display_turn])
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
	if star_dock:
		star_dock.details()
		return
	if game_state.normal_actions_blocked(): return
	if game_state.is_game_over:
		_add_log("[color=yellow]对局已结束！[/color]")
		return
	
	var current_p: int = game_state.active_player_id
	_run_ai_turn(current_p)

func _ai_declaration_window(title: String) -> void:
	_refresh_ui()
	await _response_window(title)

func _run_ai_turn(player_id: int) -> void:
	if not game_state.pending_combat.is_empty(): return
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
		var submit := _ai_declaration_window if _is_ai_priority_player(player_id) else Callable()
		await PrintDuel.prepare(game_state,player_id,logs,_ai_level(),submit)
		_refresh_ui()
		await _resolve_damage_trigger_window()
		var formation := BattleAI.queue_formation(game_state,player_id)
		if formation:
			_refresh_ui()
			await _response_window("响应 · "+formation.card_name)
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
			var move := BattleAI.choose_attack(game_state,player_id,_ai_level())
			if move.is_empty():
				break
			var u: UnitInstance = move.unit
			var from_slot: BoardSlot = allies[u.slot_index + (3 if u.current_zone == Enums.ZoneType.DEFENSE_ZONE else 0)]
			_preview(u.card_data,player_id)
			arena_mat.spotlight(preview.texture)
			var defense_choices := CombatResolver.defense_candidates(game_state,u,move.kind,move.slot)
			var defender_choice: UnitInstance = null
			var manual_defense := player_id == 1 and not defense_choices.is_empty()
			if manual_defense:
				defender_choice = await _choose_defense_response(u,move,defense_choices)
			var report := BattleAI.execute_attack(game_state,move,logs,defender_choice,manual_defense,true)
			if report.get("awaiting_response",false):
				report = await _combat_responses()
			if not report.success:
				break
			await _settle_combat_protection()
			BattleAI.log_attack(u,report,logs)
			if not report.get("battle_cancelled",false):
				var end: Control
				if report.has("defender"):
					var target: UnitInstance = report.defender
					var target_slots := (p0_atk_slots+p0_def_slots) if target.owner_id == 0 else (p1_atk_slots+p1_def_slots)
					end = target_slots[target.slot_index+(3 if target.current_zone == Enums.ZoneType.DEFENSE_ZONE else 0)]
				else:
					end = p0_hp_label if player_id == 1 else p1_hp_label
				_strike(from_slot,end,report.get("damage_dealt",report.get("damage_to_defender",0)),u)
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
	overlay.name = "DefenseResponse"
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
		var stats := PrintDuel.FantasyDamage.combat_stats(game_state,defender)
		button.text = "拦截 · %s  %d / %d" % [defender.card_data.card_name,stats.x,stats.y]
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
	_opponent_move_slot = null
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
		for icon: String in ["🤖","💥","🔥","⚡","💡","🎯","☠️","🛡️","⚔️","🎴"]:
			msg = msg.replace(icon,"")
		for key: String in LOG_COLORS:
			msg = msg.replace("[color="+key+"]","[color=#"+LOG_COLORS[key]+"]")
		log_text.append_text(msg.strip_edges()+"\n")

func _on_story_demo_pressed() -> void:
	if star_dock:
		_confirm_leave_duel("重新开局", "重试本关会重洗双方的牌，同行位与剧情援助也会重置。", _retry_star_battle)
		return
	if game_state.print_mode:
		_confirm_leave_duel("重新开局", "当前对局尚未结束，确定要放弃本局并重新开始吗？", func() -> void:
			# 新场景会重新读取卡组名。空串表示默认预组，取消重开时不传递。
			var tree := get_tree()
			tree.set_meta("home_duel_deck", _duel_deck_name)
			var result := tree.reload_current_scene()
			if result != OK:
				tree.remove_meta("home_duel_deck")
				_add_log("未能重新开局，请重试。")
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
	
	_show_story_dialogue("【规则解说 · 护卫屏障】", "防守区护卫保护攻击区。普通攻击须先打护卫，飞翔可以越过护卫攻击玩家。", "#55ff55")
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

func _queue_chain_callable(source:CardData,label:String,effect:Callable,player:int,source_zone:String,preserve_inspector:bool = false,done:Callable = Callable(),source_unit:UnitInstance = null,source_slot:int = -1) -> bool:
	if source == null or not effect.is_valid(): return false
	var was_in_priority_window := game_state.response_player >= 0
	if not game_state.queue_chain_effect(player,source,source_zone,label,effect,was_in_priority_window,source_unit,source_slot):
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

func _choose_effect(source: CardData, options: Dictionary, optional: bool = true, done: Callable = Callable(), entering: bool = false, keep_attacker: UnitInstance = null, preserve_inspector: bool = false, chain_action: bool = false, action_player: int = -1, chain_source_zone: String = "field", source_unit: UnitInstance = null, source_slot: int = -1, resolution_owner: int = -1) -> void:
	if options.is_empty(): return
	# 选择方可能在一个连锁环内切换。AI 的手牌选项不创建给对方看的按钮，也不写入公开日志。
	var owner := game_state.choice_player(options,resolution_owner)
	var depth := 0
	while _is_ai_priority_player(owner) and not options.is_empty() and depth < EffectChain.MAX_ITEMS and not game_state.is_game_over:
		depth += 1
		var selected := BattleAI.choose_resolution_option(owner,options)
		if selected.is_empty(): break
		options = PrintDuel.resolve(selected.effect)
		_refresh_ui(keep_attacker,false)
		owner = game_state.choice_player(options,resolution_owner)
	if depth > 0 and (options.is_empty() or _is_ai_priority_player(owner) or game_state.is_game_over):
		effect_choice_open = false
		if not game_state.pending_leave_triggers.is_empty(): _finish_effect_choice.call_deferred(done)
		elif done.is_valid(): done.call_deferred()
		return
	var card_to_restore: CardData = inspected_card if preserve_inspector else null
	var zone_to_restore := inspected_zone
	var owner_to_restore := inspected_owner_id
	effect_choice_open = true
	var overlay := ColorRect.new()
	overlay.focus_behavior_recursive = FOCUS_BEHAVIOR_ENABLED
	overlay.name = "EffectPicker"
	overlay.focus_behavior_recursive = FOCUS_BEHAVIOR_ENABLED
	overlay.z_index = 32
	overlay.color = Color(0.02,0.04,0.08,0.85)
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var plate := PanelContainer.new()
	center.add_child(plate)
	Style.dialog(plate,42)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",46)
	plate.add_child(row)
	var target := Layout.touch_span(self)
	var font_size := 29 if target>94 else 22
	var art := TextureRect.new()
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.custom_minimum_size = Vector2(510,724)
	var src_tex := DuelArtRef.get_art_texture(source)
	if src_tex != null:
		art.texture = src_tex
	else:
		DuelArtRef.render(art, source.id, false)
	row.add_child(art)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation",12)
	row.add_child(column)
	var heading := Label.new()
	heading.text = source.id + "    ·    " + source.card_name
	heading.add_theme_font_size_override("font_size",34)
	heading.modulate = Color("#ffdb94")
	column.add_child(heading)
	var hint := Label.new()
	hint.text = "选择效果目标" if optional else "继续选择目标完成结算"
	var grid_placement := false
	if source.id in PrintDuel.Angels.IDS and chain_source_zone == "extra":
		grid_placement = PrintDuel.Angels.choosing_slot(options.values()[0])
		hint.text = "选择战位确认放置，放弃可保留全部材料" if grid_placement else "选择三张材料，再选战位。确认前可放弃。"
	if leave_trigger_window_open and not game_state.pending_leave_triggers.is_empty():
		var trigger: Dictionary = game_state.pending_leave_triggers[0]
		if trigger.card == source:
			match trigger.get("kind"):
				PrintDuel.DamageWindow.EVENT: hint.text = "P%d · 请选择如何处理这次伤害" % trigger.owner_id
				PrintDuel.DamageWindow.COVER: hint.text = "P%d · 是否重新盖放？" % trigger.owner_id
				"sun_exchange": hint.text = "P%d · %s进场，是否发动孙尚香？" % [trigger.owner_id,trigger.entered.card_name]
				"sea": hint.text = "P%d · 是否发动生命之泉？" % trigger.owner_id
				"sea_place":
					grid_placement = true
					hint.text = "P%d · 请选择战区和空位" % trigger.owner_id
	var start_event: bool = not game_state.pending_turn_start.is_empty() and game_state.pending_turn_start[0].card == source
	var choice_owner := game_state.choice_player(options)
	if choice_owner >= 0: hint.text = "P%d · 由你选择，完成本步结算" % choice_owner
	var private_choice: bool = choice_owner >= 0 or (start_event and (game_state.pending_turn_start[0].get("private",false) or game_state.pending_turn_start[0].get("zone","") == "hand"))
	if leave_trigger_window_open and not game_state.pending_leave_triggers.is_empty():
		private_choice = private_choice or game_state.pending_leave_triggers[0].get("kind") == PrintDuel.DamageWindow.EVENT
	if start_event:
		var event := game_state.pending_turn_start[0]
		var origin: String = {"hand":"手牌","graveyard":"墓地","extra_deck":"额外卡组"}.get(event.get("zone",""),"")
		hint.text = "P%d · 回合开始效果  %s" % [event.owner_id,origin]
	hint.add_theme_font_size_override("font_size",font_size)
	hint.modulate = Color("#b8cbe2")
	column.add_child(hint)
	overlay.create_tween().tween_property(row,"modulate:a",1.0,0.16).from(0.0)
	var scroll := ScrollContainer.new()
	scroll.name = "EffectScroll"
	Choices.enable_touch_scroll(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	column.add_child(scroll)
	var list: Container = GridContainer.new() if grid_placement else VBoxContainer.new()
	if grid_placement:
		(list as GridContainer).columns = 3
		list.add_theme_constant_override("h_separation",8)
		list.add_theme_constant_override("v_separation",8)
	else:
		list.add_theme_constant_override("separation",8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var labels := options.keys()
	var has_decline_choice := false
	for option_label: String in options.keys():
		if option_label.begins_with("不发动 · "): has_decline_choice = true
	var target_count := options.size()-int(has_decline_choice)
	if grid_placement:
		# 两行各对应一个战区。已占用的格子留空，其余按钮不挪位。
		target_count = 2
		labels.clear()
		for zone: Enums.ZoneType in [Enums.ZoneType.ATTACK_ZONE,Enums.ZoneType.DEFENSE_ZONE]:
			for slot in 3: labels.append(PrintDuel.placement_label(source,zone,slot))
	if optional and not has_decline_choice:
		labels.append("放弃")
	scroll.custom_minimum_size = Vector2(740, minf(498, maxf(target+20,target_count*(target+14))))
	var prompt := hint.text
	var bar := scroll.get_v_scroll_bar()
	var update_hint := func() -> void:
		hint.text = prompt + ("  ·  上下滑动查看更多" if bar.visible else "")
	bar.visibility_changed.connect(update_hint)
	update_hint.call()
	for label: String in labels:
		if grid_placement and label != "放弃" and not options.has(label):
			var gap := Control.new()
			gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			gap.custom_minimum_size = Vector2(220,target)
			list.add_child(gap)
			continue
		var button := Button.new()
		if options.has(label) and not str(label).begins_with("不发动 · "):
			list.add_child(button)
		else:
			column.add_child(button)
		button.text = str(label).rsplit(" · ",true,1)[-1] if grid_placement else label
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size = Vector2(220 if grid_placement else 600,target)
		Style.command(button,font_size,options.has(label) and not label.begins_with("不发动 · "))
		Choices.on_list_tap(button, func() -> void:
			if overlay.is_queued_for_deletion(): return
			if options.has(label) and (chain_action or EffectChain.is_immediate_rule(options[label])):
				var more := EffectChain.additional_choices(options[label])
				if not more.is_empty():
					remove_child(overlay)
					overlay.queue_free()
					_choose_effect(source,more,optional,done,entering,keep_attacker,preserve_inspector,chain_action,action_player,chain_source_zone,source_unit,source_slot,resolution_owner)
					return
				if chain_action and not EffectChain.is_immediate_rule(options[label]):
					var player := action_player if action_player >= 0 else (game_state.response_player if game_state.response_player >= 0 else game_state.active_player_id)
					if not _queue_chain_callable(source,str(label),options[label],player,chain_source_zone,preserve_inspector,done,source_unit,source_slot) and done.is_valid():
						done.call_deferred()
					effect_choice_open = false
					remove_child(overlay)
					overlay.queue_free()
					return
			if options.has(label) and action_player >= 0 and game_state.has_priority(action_player) and not EffectChain.is_immediate_rule(options[label]):
				game_state.rule_action_resolved(action_player)
			var follow := PrintDuel.resolve(options[label]) if options.has(label) else {}
			effect_choice_open = false
			var placing_sea: bool = not game_state.pending_leave_triggers.is_empty() and game_state.pending_leave_triggers[0].get("kind") == "sea_place"
			var follow_source := source
			if follow.is_empty() and not placing_sea and _has_damage_events():
				follow = PrintDuel.damage_trigger_options(game_state,0)
				if not follow.is_empty(): follow_source = _damage_trigger_source()
			if options.has(label) and not private_choice:
				_add_log(EffectChain.public_label(label) if grid_placement else EffectChain.public_name(source,label) + " · " + EffectChain.public_label(label))
			remove_child(overlay)
			overlay.queue_free()
			# 下方的 _finish_effect_choice 负责排空触发后再交还优先权，刷新时不重复调度。
			_refresh_ui(keep_attacker,false)
			if card_to_restore:
				_restore_inspector(card_to_restore,owner_to_restore,zone_to_restore)
			if not follow.is_empty():
				# 已进入结算，不再额外插入放弃。后续可选部分由效果显式给出。
				_choose_effect(follow_source,follow,false,done,entering,keep_attacker,preserve_inspector,false,-1,"field",null,-1,resolution_owner)
			elif not game_state.pending_leave_triggers.is_empty():
				_finish_effect_choice.call_deferred(done)
			elif done.is_valid():
				done.call_deferred()
		)

func _finish_effect_choice(done: Callable) -> void:
	await _resolve_leave_trigger_window()
	if done.is_valid(): done.call_deferred()

func _has_damage_events() -> bool:
	return not game_state.pending_unit_damage_triggers.is_empty() or not game_state.pending_damage_prevention_triggers.is_empty()

func _damage_trigger_source() -> CardData:
	var events := game_state.pending_damage_prevention_triggers
	if events.is_empty(): events = game_state.pending_unit_damage_triggers
	if events.is_empty(): return null
	var unit: UnitInstance = events.front().get("source")
	if unit: return unit.card_data
	return CardDatabase.get_card(str(events.front().get("card_id","M1-03")))

func _resolve_damage_trigger_window() -> void:
	if damage_trigger_window_open: return
	damage_trigger_window_open = true
	await _resolve_leave_trigger_window()
	# 查询下一项时可能已代办对方的伤害或防止效果。即使没有弹窗也必须同步生命和战区。
	while _has_damage_events() and not game_state.is_game_over:
		var options := PrintDuel.damage_trigger_options(game_state,0)
		_refresh_ui(null,false)
		if options.is_empty():
			if not game_state.pending_leave_triggers.is_empty():
				await _resolve_leave_trigger_window()
				continue
			break
		_choose_effect(_damage_trigger_source(),options,false,response_done.emit)
		await response_done
	damage_trigger_window_open = false

func _resolve_leave_trigger_window() -> void:
	if leave_trigger_window_open or effect_choice_open or not game_state.print_mode: return
	leave_trigger_window_open = true
	while not game_state.is_game_over and not game_state.pending_leave_triggers.is_empty():
		var trigger: Dictionary = game_state.pending_leave_triggers[0]
		var owner: int = trigger.owner_id
		var sea_entry: bool = trigger.get("kind") == "unit_enter" and game_state.used.has("sea_entry:%d" % trigger.unit.get_instance_id())
		var manual_entry: bool = trigger.get("kind") == "unit_enter" and (PrintDuel.Exchange.is_spirit(trigger.card) or trigger.card.id == "M14-19")
		var manual_window: bool = game_state.is_turn_window() or game_state.current_phase == Enums.Phase.END_EFFECTS or sea_entry or manual_entry or trigger.get("kind") in [PrintDuel.DamageWindow.EVENT,PrintDuel.DamageWindow.COVER,"card_event","flip","extra_rule","burrow_attack","zone","sea","sea_place","sun_exchange","fantasy_hit","magic_broken","axe_hand","prevent_destruction"]
		if owner != 0 and (not manual_window or _is_ai_priority_player(owner)):
			PrintDuel.resolve_ai_leave_trigger(game_state)
			if game_state.is_game_over or (not game_state.pending_leave_triggers.is_empty() and is_same(game_state.pending_leave_triggers[0],trigger)): break
			continue
		var options := PrintDuel.leave_trigger_options(game_state)
		if options.is_empty():
			if trigger.get("kind") == "sea_place":
				_add_log("生命之泉 · 翻开的战魂无法进入战区，已还原盖放。")
			game_state.pending_leave_triggers.pop_front()
			continue
		_choose_effect(trigger.card,options,false,response_done.emit)
		await response_done
	leave_trigger_window_open = false
	_refresh_ui()
	if not damage_trigger_window_open and _has_damage_events():
		await _resolve_damage_trigger_window()

func _bind_mana_panel(panel: Panel,p: int) -> void:
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	panel.gui_input.connect(func(event: InputEvent) -> void:
		if event.is_action_pressed("ui_accept") or (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed):
			panel.accept_event()
			_show_pile(p,true)
	)

# 点开详情后，旧的来源可能已经离场。按进区标识复核，沿用响应窗口的起动流程。
func _activate_from_pile(layer: Control, card: CardData, p: int, zone: String, index: int, serial: int) -> void:
	if layer.is_queued_for_deletion(): return
	layer.queue_free()
	var slot := index
	if zone == "mana":
		slot = game_state.stone_index(p,serial)
	elif zone == "magic" and not game_state.boards[p].matches_magic(index,card,serial):
		slot = -1
	var choices := _zone_activation_options(card,zone,p,slot) if slot >= 0 else {}
	if choices.is_empty():
		_add_log(card.card_name + "或可选目标已变化，请重新选择。")
		return
	if response_window_running:
		var panel := get_node_or_null("InstantResponse") as PriorityPanel
		if panel and game_state.has_priority(p):
			panel.select_action({"card":card,"source":zone,"slot":slot,"options":choices})
		return
	_choose_effect(card,choices,true,Callable(),false,null,false,true,p,zone,null,slot if zone == "magic" else -1)

func _pile_hint(list: VBoxContainer, message: String, font_size: int) -> void:
	var hint := Label.new()
	hint.name = "ActionReason"
	hint.text = message
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.add_theme_font_size_override("font_size",font_size)
	hint.modulate = Color("#ffd287")
	list.add_child(hint)

func _show_pile(p: int,mana: bool,zone: String = "",initial_slot: int = -1) -> void:
	if get_node_or_null("PileView") or effect_choice_open: return
	var layer := ColorRect.new()
	layer.name = "PileView"
	layer.z_index = 34
	layer.color = Color("020a14d4")
	layer.modulate.a = 0.0
	add_child(layer)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var target := Layout.touch_span(self)
	var magic := zone == "魔法区"
	var font_size := (34 if magic else 29) if target > 94 else 22
	var panel := PanelContainer.new()
	layer.add_child(panel)
	Style.dialog(panel,42)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var side_inset := 0.09 if magic else 0.05
	panel.set_anchor_and_offset(SIDE_LEFT,side_inset,0)
	panel.set_anchor_and_offset(SIDE_RIGHT,1.0-side_inset,0)
	panel.set_anchor_and_offset(SIDE_TOP,0.048,0)
	panel.set_anchor_and_offset(SIDE_BOTTOM,0.952,0)
	var layout := HBoxContainer.new()
	layout.add_theme_constant_override("separation",42)
	panel.add_child(layout)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.08 if magic else 1.65
	left.add_theme_constant_override("separation",12)
	layout.add_child(left)
	var header := Label.new()
	header.text = ("己方" if p == 0 else "对手") + ("  /  法力区" if mana else ("  /  " + zone if not zone.is_empty() else "  /  墓地与移出游戏"))
	header.add_theme_font_size_override("font_size",font_size+13)
	header.add_theme_font_override("font",Style.DISPLAY)
	header.add_theme_color_override("font_color",Style.LIGHT)
	left.add_child(header)
	if mana:
		var info := Label.new()
		info.add_theme_font_size_override("font_size",font_size)
		info.add_theme_color_override("font_color",Style.CYAN)
		info.text = "法力总数  %d    /    实体卡  %d    /    自由法力  %d" % [game_state.mana_count(p),game_state.stones[p].size(),game_state.free_mana_count[p]]
		left.add_child(info)
		var tip := Label.new()
		tip.text = "点选一张实体卡，查看卡文与起动条件。"
		if game_state.stones[p].is_empty():
			tip.text = "法力区还没有实体卡。自由法力只提供属性，无法选择或起动。"
		tip.add_theme_font_size_override("font_size",font_size)
		tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tip.modulate = Color("#a9c6df")
		left.add_child(tip)
	var piles := {"法力石":game_state.stones[p]} if mana else {"墓地":game_state.graveyard[p],"移出游戏":game_state.removed[p]}
	if magic:
		piles.clear()
	elif not zone.is_empty():
		piles["额外卡组"] = game_state.extra_deck[p]
		piles = {zone:piles[zone]}
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 410
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation",8)
	layout.add_child(right)
	var detail := TextureRect.new()
	detail.material = preload("res://assets/duel/hand_card.tres")
	detail.custom_minimum_size.y = 300 if magic else 400
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	detail.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	right.add_child(detail)
	var detail_title := Label.new()
	detail_title.name = "PileCardTitle"
	detail_title.add_theme_font_size_override("font_size",font_size+1)
	detail_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	detail_title.add_theme_color_override("font_color",Color("edc882"))
	right.add_child(detail_title)
	var detail_text := RichTextLabel.new()
	detail_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_text.bbcode_enabled = false
	detail_text.fit_content = false
	detail_text.add_theme_font_size_override("normal_font_size",font_size)
	detail_text.add_theme_color_override("default_color",Color("e4edf3"))
	detail_text.add_theme_constant_override("line_separation",4)
	var effect_scroll: ScrollContainer
	if magic:
		effect_scroll = ScrollContainer.new()
		effect_scroll.name = "MagicTextScroll"
		effect_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		effect_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		Choices.enable_touch_scroll(effect_scroll)
		right.add_child(effect_scroll)
		detail_text.fit_content = true
		detail_text.scroll_active = false
		detail_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		detail_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		effect_scroll.add_child(detail_text)
	else:
		right.add_child(detail_text)
	var action_area := VBoxContainer.new()
	action_area.custom_minimum_size.y = maxf(116,target)
	right.add_child(action_area)
	var right_actions := ScrollContainer.new()
	right_actions.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_actions.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	Choices.enable_touch_scroll(right_actions)
	action_area.add_child(right_actions)
	var action_list := VBoxContainer.new()
	action_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_actions.add_child(action_list)
	var group := ButtonGroup.new()
	var show_detail := func(card: CardData,source_zone: String,index: int,generation: int = -1) -> void:
		detail.set_meta("scan","")
		var d_tex := _pile_art(card)
		if d_tex != null:
			detail.texture = d_tex
		else:
			detail.texture = null
			DuelArtRef.render(detail, card.id, false)
		var prefix := "第 %d 张  /  " % (index+1) if mana else ""
		if source_zone == "magic": prefix = "#%d  /  " % (index+1)
		if source_zone == "enchant": prefix = "结界  /  "
		detail_title.text = prefix + "%s  ·  %s" % [card.id,card.card_name]
		detail_text.clear()
		if magic: effect_scroll.scroll_vertical = 0
		for line: String in [_card_header(card),card.effect_text,card.flavor_text]:
			if not line.is_empty(): detail_text.add_text(line+"\n")
		right_actions.scroll_vertical = 0
		for child: Node in action_list.get_children():
			action_list.remove_child(child)
			child.queue_free()
		var stale: bool = source_zone == "magic" and not game_state.boards[p].matches_magic(index,card,generation)
		var options := _zone_activation_options(card,source_zone,p,index) if not stale and source_zone != "enchant" else {}
		if source_zone == "extra" and p == 0 and PrintDuel.Formations.handles(card):
			if options.is_empty():
				_pile_hint(action_list,PrintDuel.Formations.unavailable_reason(game_state,p,card),font_size)
			else:
				var use := Button.new()
				use.name = "UseFormation"
				use.text = "使用阵型  ·  "+card.card_name
				use.custom_minimum_size.y = maxf(target,88)
				use.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				use.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				Style.command(use,font_size,true)
				action_list.add_child(use)
				Choices.on_list_tap(use,_activate_from_pile.bind(layer,card,p,source_zone,index,-1))
			return
		if source_zone == "extra" and card.id in PrintDuel.Angels.IDS and p == 0:
			if options.is_empty():
				var why := PrintDuel.Angels.hint(game_state,p,card)
				if game_state.normal_actions_blocked() and not _may_use_extra(p): why = "请在优先权窗口或行动阶段操作"
				_pile_hint(action_list,why,font_size)
			else:
				var deploy := Button.new()
				deploy.name = "PlaceExtraUnit"
				deploy.text = "额外放置  ·  "+PrintDuel.Angels.requirement(card).get_slice(" · ",0)
				deploy.custom_minimum_size.y = maxf(target,88)
				deploy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				deploy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				Style.command(deploy,font_size,true)
				action_list.add_child(deploy)
				Choices.on_list_tap(deploy, _activate_from_pile.bind(layer,card,p,source_zone,index,-1))
			return
		if magic:
			var why := ""
			if stale: why = "此牌已离场，请重新查看。"
			elif options.is_empty() and p == 0 and source_zone == "magic":
				why = PrintDuel.Runes.activation_hint(game_state,p,card,index)
			action_area.visible = not options.is_empty() or not why.is_empty()
			if not why.is_empty(): _pile_hint(action_list,why,font_size)
		if mana:
			if p != 0 or game_state.normal_actions_blocked() or options.is_empty():
				var reason := Label.new()
				reason.name = "StoneHint"
				reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				reason.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				reason.add_theme_font_size_override("font_size",font_size)
				reason.modulate = Color("#e9c878")
				reason.text = PrintDuel.Stones.hint(game_state,p,index)
				if p != 0: reason.text = "对方法力区 · 仅可查看。"
				elif game_state.normal_actions_blocked(): reason.text = "弃牌期间不能起动。"
				action_list.add_child(reason)
				return
		if source_zone in ["magic","mana"] and not options.is_empty():
			var activate := Button.new()
			activate.name = "ActivateStone" if mana else "ActivateMagic"
			activate.text = ("起动灵石  ·  " if mana else "起动魔法  ·  ") + card.card_name
			if mana and EffectChain.is_immediate_rule(options.values()[0]):
				activate.text = "灵石规则 · 立即结算  ·  " + card.card_name
			activate.custom_minimum_size.y = maxf(target,88)
			activate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			activate.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			Style.command(activate,font_size,true)
			action_list.add_child(activate)
			var serial := game_state.stone_id(p,index) if mana else generation
			Choices.on_list_tap(activate, _activate_from_pile.bind(layer,card,p,source_zone,index,serial))
			return
		if source_zone == "extra" and p == 0 and game_state.can_use_extra_stone(p,card):
			var place := Button.new()
			place.name = "PlaceExtraStone"
			place.text = "放入法力区  ·  " + card.card_name
			place.custom_minimum_size.y = maxf(target,88)
			place.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			Style.command(place,font_size,true)
			action_list.add_child(place)
			Choices.on_list_tap(place, func() -> void:
				if layer.is_queued_for_deletion(): return
				layer.queue_free()
				_place_stone(card,true)
			)
			return
		if options.is_empty(): return
		for option: Variant in options.keys():
			var action := Button.new()
			action.text = str(option)
			action.custom_minimum_size.y = target
			action.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			Style.command(action,font_size)
			action_list.add_child(action)
			Choices.on_list_tap(action, func() -> void:
				layer.queue_free()
				if source_zone == "extra" and response_window_running and has_node("InstantResponse"):
					var origin := PrintDuel.extra_magic_source(game_state,p,card)
					if not origin.is_empty():
						var priority_panel := get_node("InstantResponse") as PriorityPanel
						priority_panel.select_action({"card":card,"source":origin,"immediate":origin == "extra","options":{option:options[option]}})
						return
				if source_zone == "extra" and PrintDuel.extra_magic_source(game_state,p,card) == "extra_spell":
					_queue_chain_callable(card,str(option),options[option],p,"extra_spell")
					return
				if source_zone == "extra" and card.card_type == Enums.CardType.FORMATION:
					_queue_chain_callable(card,str(option),options[option],p,"extra_formation")
					return
				var follow: Dictionary = PrintDuel.resolve(options[option])
				_add_log(card.card_name + " · " + EffectChain.public_label(str(option)))
				_resolve_zone_action_followup(card,follow)
			)
	if magic:
		var available := func(card: CardData,source: String,index: int) -> bool:
			return not _zone_activation_options(card,source,p,index).is_empty()
		MagicList.build(left,FieldMagic.overview(game_state,p),group,initial_slot,show_detail,available,target)
	for title: String in piles:
		var caption := Label.new()
		caption.text = "%s    %d 张" % [title,piles[title].size()]
		if piles[title].size() > (5 if mana else 6): caption.text += "    ·    横向滑动查看"
		caption.modulate = Color("#efc481")
		caption.add_theme_font_size_override("font_size",font_size+2)
		left.add_child(caption)
		var scroll := ScrollContainer.new()
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.custom_minimum_size.y = (336 if mana else 240) if not piles[title].is_empty() else 0
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		Choices.enable_touch_scroll(scroll)
		left.add_child(scroll)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation",10)
		scroll.add_child(row)
		var shortcuts := {}
		for idx in piles[title].size():
			var card: CardData = piles[title][idx]
			var button := Button.new()
			button.name = "PileCard%d" % idx
			Style.button(button,font_size)
			button.toggle_mode = true
			button.button_group = group
			button.expand_icon = true
			button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP if mana else VERTICAL_ALIGNMENT_CENTER
			var card_texture := _pile_art(card)
			if card_texture: button.icon = card_texture
			var can_activate := mana and p == 0 and not game_state.normal_actions_blocked() and not PrintDuel.stone_options(game_state,p,idx).is_empty()
			if mana:
				button.set_meta("keep_scan_text",true)
				button.text = "%02d  ·  %s" % [idx+1,"可起动" if can_activate else _stone_name(card)]
				button.add_theme_font_size_override("font_size",font_size)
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
			if card_texture == null: DuelArtRef.render(button,card.id,true)
			var display := show_detail.bind(card,_pile_zone_key(title),idx)
			Choices.on_list_tap(button, display)
			if title == "额外卡组" and p == 0 and card.id in PrintDuel.Angels.IDS and not shortcuts.has(card.id):
				shortcuts[card.id] = true
				var ready := _may_use_extra(p) and PrintDuel.Angels.available(game_state,p,card)
				var shortcut := Button.new()
				shortcut.name = "Extra"+card.id
				shortcut.custom_minimum_size.y = maxf(target,80)
				shortcut.text = "%s   %s · %s" % ["条件满足 · 查看" if ready else "查看条件",card.id,card.card_name]
				shortcut.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				Style.command(shortcut,font_size,ready)
				left.add_child(shortcut)
				shortcut.pressed.connect(func() -> void:
					button.button_pressed = true
					scroll.ensure_control_visible(button)
					display.call()
				)
			if not group.get_pressed_button():
				button.button_pressed = true
				display.call()
	right.visible = group.get_pressed_button() != null
	if not right.visible:
		panel.set_anchor_and_offset(SIDE_LEFT,0.26,0)
		panel.set_anchor_and_offset(SIDE_RIGHT,0.74,0)
		panel.set_anchor_and_offset(SIDE_TOP,0.22,0)
		panel.set_anchor_and_offset(SIDE_BOTTOM,0.78,0)
		var empty := Label.new()
		empty.custom_minimum_size.y = 138
		empty.size_flags_vertical = Control.SIZE_EXPAND_FILL
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		empty.text = "暂无实体卡" if mana else "此区域暂时没有卡牌"
		if magic and FieldMagic.public_sea_count(game_state,p) >= 0:
			empty.text = "命运之海  ·  %d 张暗牌" % FieldMagic.public_sea_count(game_state,p)
		empty.add_theme_font_size_override("font_size",font_size+4)
		empty.add_theme_color_override("font_color",Style.LIGHT)
		left.add_child(empty)
	elif not magic:
		left.add_spacer(false)
	var close := Button.new()
	close.name = "ClosePile"
	close.text = "返回对局"
	close.custom_minimum_size = Vector2(312,maxf(target,88))
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	Style.command(close,font_size)
	close.pressed.connect(layer.queue_free)
	left.add_child(close)
	var reveal := layer.create_tween()
	reveal.tween_property(layer,"modulate:a",1.0,0.2)
	reveal.parallel().tween_property(panel,"position:y",panel.position.y,0.24).from(panel.position.y+20.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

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
			var choice := BattleAI.choose_response(game_state,player,_ai_level())
			if choice.is_empty():
				if game_state.pass_response_priority(player): await _resolve_effect_chain()
				continue
			var chain_label := str(choice.get("source_label",choice.get("source","hand")))+" · "+str(choice.label)
			if game_state.queue_chain_effect(player,choice.card,str(choice.source),chain_label,choice.effect,true,choice.get("source_unit"),int(choice.get("slot",-1)) if str(choice.source) == "magic" else -1):
				_add_log("[color=orange]AI 响应 · %s · 进入连锁[/color]" % EffectChain.public_label(chain_label))
				_refresh_ui()
			else:
				if game_state.pass_response_priority(player): await _resolve_effect_chain()
			continue

		# 每次交接或连锁结算后重新获取候选。灰色的「查看原因」不算可用响应。
		var actions := Responses.options(game_state, player)
		var effects := Responses.activated_effect_options(game_state, player)
		var can_toggle := _supports_auto_pass()
		var automatic := can_toggle and bool(GameSettingsRef.get_val("auto_pass_empty", true))
		var action: Dictionary = {}
		if not automatic or not actions.is_empty() or not effects.is_empty():
			var panel := PriorityPanel.new()
			add_child(panel)
			var caption := "摸卡阶段 · 抽牌后" if game_state.after_draw_window else title
			panel.show_priority(game_state,player,caption,_effect_chain_summary(),actions,effects)
			if can_toggle:
				panel.add_auto_pass_toggle(automatic)
				panel.auto_pass_toggled.connect(_set_auto_pass_empty)
			Layout.position_response(self, panel)
			action = await panel.selected
			remove_child(panel)
			panel.queue_free()
			if not game_state.has_priority(player) or action.get("recheck", false): continue
		# 自动与手动让过走同一条路径，保留双方连续让过和连锁结算。
		if action.is_empty():
			game_state.pass_response_priority(player)
		else:
			var card: CardData = action.card
			var uses_chain := not bool(action.get("immediate",false))
			_choose_effect(card,action.options,true,priority_choice_done.emit,action.get("entering",false),null,
				inspected_card == card,uses_chain,player,action.source,action.get("source_unit"),int(action.get("slot",-1)) if str(action.source) == "magic" else -1)
			await priority_choice_done
		if game_state.effect_chain.is_resolving:
			await _resolve_effect_chain()
	# 最后一次让过可能已开启下一回合的抽牌前窗口，不能把它一并关闭。
	if game_state.is_game_over and game_state.effect_chain.is_open:
		game_state.finish_chain_resolution()
	response_window_running = false
	# 链结算把行动阶段切到结束阶段时，仍给双方结束优先权，再交接回合。
	if window_phase == Enums.Phase.ACTION and game_state.current_phase == Enums.Phase.END and not game_state.is_game_over:
		await _handoff_turn()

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
		links.append("%d · %s" % [item.chain_index,card_name])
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
		_add_log("[color=yellow]连锁结算 %d · %s · %s[/color]" % [item.chain_index,EffectChain.public_name(source,str(item.label)),EffectChain.public_label(str(item.label))])
		var follow := PrintDuel.resolve(effect)
		_refresh_ui()
		var choice_guard := 0
		while not follow.is_empty() and source and choice_guard < EffectChain.MAX_ITEMS and not game_state.is_game_over:
			choice_guard += 1
			var chooser := game_state.choice_player(follow,link_controller)
			if _is_ai_priority_player(chooser):
				var ai_choice := BattleAI.choose_resolution_option(chooser,follow)
				if ai_choice.is_empty(): break
				if game_state.choice_player(follow) < 0:
					_add_log("AI 结算选择 · %s" % EffectChain.public_label(str(ai_choice.label)))
				follow = PrintDuel.resolve(ai_choice.effect)
			else:
				_choose_effect(source,follow,false,chain_effect_done.emit,false,null,false,false,-1,"field",null,-1,link_controller)
				await chain_effect_done
				follow = {}
		await _resolve_leave_trigger_window()
		if _has_damage_events():
			await _resolve_damage_trigger_window()
		var triggers := PrintDuel.complete_link_options(game_state)
		# S3 等卡的时点在魔法成功结算之后，仅清理使用前的队列会将菜单滞留至下一操作。
		if not game_state.pending_leave_triggers.is_empty(): await _resolve_leave_trigger_window()
		if not triggers.is_empty():
			if _is_ai_priority_player(link_controller):
				var trigger_steps := 0
				while not triggers.is_empty() and not game_state.is_game_over and trigger_steps < EffectChain.MAX_ITEMS:
					var choice := BattleAI.choose_resolution_option(link_controller,triggers)
					if choice.is_empty(): break
					triggers = PrintDuel.resolve(choice.effect)
					trigger_steps += 1
			else:
				_choose_effect(source,triggers,true,chain_effect_done.emit,true)
				await chain_effect_done
			if not game_state.pending_leave_triggers.is_empty(): await _resolve_leave_trigger_window()
			if _has_damage_events(): await _resolve_damage_trigger_window()
	game_state.finish_chain_resolution()
	_refresh_ui()
	var restore_unit := _inspect_after_chain
	_inspect_after_chain = null
	if restore_unit and restore_unit.owner_id == 0 and restore_unit in game_state.boards[0].face_up_units():
		_inspected_unit = restore_unit
		inspected_zone = "field"
		_preview(restore_unit.card_data)

func _setup_arena_polish() -> void:
	for b: Button in [btn_charge_mana,btn_hand_to_mana,legacy_draw,btn_direct_attack,btn_auto_play,btn_story_demo]:
		Style.command(b,20,b in [btn_direct_attack,btn_hand_to_mana])
	Style.primary(btn_end_turn,26)
	Style.dialog($DuelMenu/Center/Plate)
	var heading := $DuelMenu/Center/Plate/Rows/Heading as Label
	heading.add_theme_color_override("font_color",Style.LIGHT)
	heading.add_theme_font_override("font",Style.DISPLAY)
	for b: Button in $DuelMenu/Center/Plate/Rows.get_children().filter(func(n: Node) -> bool: return n is Button):
		if b is CheckButton: Style.button(b,23)
		else: Style.command(b,23,b.name=="BtnClose")
	_free_mana_btn = $FooterTools/BtnFreeMana
	Style.command(_free_mana_btn,22,true)
	_free_mana_btn.custom_minimum_size.y = 76
	_free_mana_btn.pressed.connect(_open_free_mana_picker)
	var bus := get_node_or_null("/root/EventBus")
	if bus and bus.has_signal("settings_changed") and not bus.settings_changed.is_connected(_sync_view_preference):
		bus.settings_changed.connect(_sync_view_preference)
		bus.settings_changed.connect(_sync_auto_pass_empty, CONNECT_DEFERRED)
	hand_hint.add_theme_font_size_override("font_size",21)
	hand_hint.add_theme_color_override("font_color",Color("d0dfeb"))
	turn_label.add_theme_color_override("font_color",Style.LIGHT)
	turn_label.add_theme_font_override("font",Style.DISPLAY)
	_hero_target_btn = $MainBattlefield/LeftWing/P1Info/HeroDirectTarget
	for state: String in ["normal","hover","pressed","disabled","focus"]:
		_hero_target_btn.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	_hero_target_btn.tooltip_text = "选择己方单位后点按对手生命条，或将单位拖到这里直击"
	_hero_target_btn.pressed.connect(_on_direct_attack_pressed)
	_apply_arena_details_style()

func _apply_arena_details_style() -> void:
	var pal := UIThemeRef.get_palette()
	var inset := StyleBoxFlat.new()
	inset.bg_color = Color(pal.input_bg,0.68)
	inset.set_content_margin_all(9)
	inset.border_color = Color(pal.accent,0.6)
	inset.border_width_top = 1
	details.add_theme_stylebox_override("normal",inset)
	details.add_theme_color_override("default_color",pal.text)
	details.add_theme_font_size_override("normal_font_size",21)
	details.add_theme_constant_override("line_separation",4)

func _open_free_mana_picker() -> void:
	if game_state == null:
		return
	if game_state.allow_extra_stone:
		_open_extra_stone_picker()
		return
	if not game_state.can_use_free_mana(0):
		_add_log("当前不可直接挑选法力（需为双通道规则、己方回合且本回合尚未充能）")
		return
	if has_node("FreeManaPickerOverlay"): return
	var overlay := ManaPicker.new()
	overlay.name = "FreeManaPickerOverlay"
	add_child(overlay)
	overlay.setup(false,Layout.touch_span(self))
	for element: Enums.Element in [Enums.Element.FIRE,Enums.Element.WATER,Enums.Element.WIND,
		Enums.Element.EARTH,Enums.Element.LIGHT,Enums.Element.DARK]:
		var label := _get_element_name(element).replace("("," (")
		var button := overlay.add_option(label,Style.attribute(element))
		button.pressed.connect(func() -> void:
			if game_state.place_mana(0,element):
				_add_log("[color=orange]自由法力 +1 · %s[/color]" % label)
				_refresh_ui()
			overlay.queue_free()
		)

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
	if has_node("ExtraStonePickerOverlay"): return
	var overlay := ManaPicker.new()
	overlay.name = "ExtraStonePickerOverlay"
	add_child(overlay)
	overlay.setup(true,Layout.touch_span(self))
	for sid: String in grouped:
		var info: Dictionary = grouped[sid]
		var stone: CardData = info.card
		var button := overlay.add_option("%s (余 %d)" % [stone.card_name, int(info.count)],_pile_art(stone))
		button.pressed.connect(func() -> void:
			overlay.queue_free()
			_place_stone(stone,true)
		)

func _pile_art(card: CardData) -> Texture2D:
	# 只替换项目自制的六张纯色占位符，扫描实卡继续显示原图。
	if card.art_path.begins_with("res://assets/ui/stones/"):
		return Style.attribute(card.primary_element)
	return DuelArtRef.get_art_texture(card)
