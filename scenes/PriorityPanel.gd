extends PanelContainer

## 同一个操作条显示当前持权方的实卡。无权执行的手牌只解释原因，绝不发出让过。
signal selected(action: Dictionary)

const Responses = preload("res://core/PrintResponse.gd")
const ScanArt = preload("res://scenes/ScanArt.gd")
const CARD_WIDTH := 204
const GAP := 12

var _status := Label.new()
var _list := HBoxContainer.new()
var _scroll := ScrollContainer.new()

func show_priority(s: GameState,player: int,title: String,summary: String) -> void:
	var actions := Responses.options(s,player)
	var effects := Responses.activated_effect_options(s,player)
	var count := actions.size() + effects.size()
	var prompt := "点亮起的牌使用" if count else "当前没有可用的牌或效果"
	_setup("%s    P%d 优先    %s" % [title,player,prompt],summary,true)
	var playable := {}
	for card: CardData in actions:
		playable[card] = true
		var entering := card.card_type in [Enums.CardType.BATTLE_SPIRIT,Enums.CardType.VEHICLE]
		_add_card(card,card.card_name+" · 瞬间",{"card":card,"source":"hand","options":actions[card],"entering":entering})
	for effect: Dictionary in effects:
		if effect.source == "hand": playable[effect.card] = true
		_add_card(effect.card,effect.label,effect)
	# 保留每种暂不可用的手牌，方便触屏查询。可执行的选项排在最前面。
	if s.is_turn_window() and s.print_mode:
		for card: CardData in s.hand[player]:
			if playable.has(card): continue
			playable[card] = true
			_add_card(card,card.card_name+" · 查看原因",{},Responses.unavailable_reason(s,player,card))

func show_adjustment(s: GameState) -> void:
	var player := s.active_player_id
	var excess := s.hand[player].size() - GameState.HAND_LIMIT
	_setup("P%d 回合结束    请选择要舍弃的手牌（还需 %d 张）" % [player,excess],
		"手牌上限 %d 张 · 手牌调整不会触发舍弃效果" % GameState.HAND_LIMIT,false)
	for i in s.hand[player].size():
		var card: CardData = s.hand[player][i]
		_add_card(card,card.card_name+" · 舍弃",{"index":i})

func _setup(title: String,summary: String,can_pass: bool) -> void:
	name = "InstantResponse" if can_pass else "HandAdjustment"
	z_index = 30
	focus_behavior_recursive = FOCUS_BEHAVIOR_ENABLED
	if not can_pass:
		set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
		anchor_top = 0.72
	grow_vertical = GROW_DIRECTION_BEGIN
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color("081725")
	skin.border_width_top = 2
	skin.border_color = Color("cfa766")
	add_theme_stylebox_override("panel",skin)
	var stack := VBoxContainer.new()
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(stack)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation",24)
	stack.add_child(row)
	var hint := Label.new()
	hint.text = title
	hint.add_theme_font_size_override("font_size",24)
	row.add_child(hint)
	if can_pass:
		var skip := Button.new()
		skip.name = "PassPriority"
		skip.text = "让过优先权"
		skip.custom_minimum_size = Vector2(200,66)
		skip.add_theme_font_size_override("font_size",23)
		skip.pressed.connect(select_action.bind({}))
		row.add_child(skip)
	_status.name = "PriorityStatus"
	_status.text = summary
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_status.tooltip_text = summary
	_status.add_theme_font_size_override("font_size",21)
	_status.add_theme_color_override("font_color",Color("e9c878"))
	stack.add_child(_status)
	var strip := HBoxContainer.new()
	stack.add_child(strip)
	for direction in [-1,1]:
		var arrow := Button.new()
		arrow.name = "PreviousCards" if direction < 0 else "NextCards"
		arrow.text = "‹" if direction < 0 else "›"
		arrow.add_theme_font_size_override("font_size",44)
		arrow.custom_minimum_size.x = 84
		arrow.pressed.connect(func() -> void: _scroll.scroll_horizontal += direction * (CARD_WIDTH + GAP))
		strip.add_child(arrow)
		arrow.hide()
		_list.minimum_size_changed.connect(func() -> void:
			arrow.visible = _list.get_combined_minimum_size().x > strip.size.x
		)
		strip.resized.connect(func() -> void:
			arrow.visible = _list.get_combined_minimum_size().x > strip.size.x
		)
	_scroll.name = "ResponseScroll"
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.custom_minimum_size.y = 182
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.follow_focus = true
	strip.add_child(_scroll)
	strip.move_child(_scroll,1)
	_list.name = "Responses"
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.alignment = BoxContainer.ALIGNMENT_CENTER
	_list.add_theme_constant_override("separation",GAP)
	_scroll.add_child(_list)

func _add_card(card: CardData,label: String,action: Dictionary,reason: String = "") -> void:
	var button := Button.new()
	button.text = label.replace(" · ","\n")
	button.tooltip_text = card.id+" · "+card.effect_text if reason.is_empty() else reason
	button.icon = CardDatabase.get_art_texture(card)
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	button.clip_text = true
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.custom_minimum_size = Vector2(CARD_WIDTH,158)
	button.add_theme_font_size_override("font_size",19)
	button.set_meta("card_id",card.id)
	_list.add_child(button)
	if not button.icon and card.has_archive_art:
		button.set_meta("keep_scan_text",true)
		ScanArt.render(button,card.id,true)
	if not reason.is_empty():
		button.modulate = Color("a6afbb")
		button.pressed.connect(func() -> void: _status.text = card.card_name+" · "+reason+"    |    "+_status.tooltip_text)
	else:
		button.add_theme_color_override("font_color",Color("ffe49b"))
		button.pressed.connect(select_action.bind(action))

func select_action(action: Dictionary) -> void:
	if not is_visible_in_tree(): return
	hide()
	selected.emit(action)
