extends ColorRect

## 只展示当前玩家的手牌。点卡看大图，不支持单张选换或拖动。
signal decided(player: int, redraw: bool)
signal player_ready(player: int)

var rule_title := ""
var _column := VBoxContainer.new()
var _row: HBoxContainer
var _buttons: HBoxContainer

func _ready() -> void:
	name = "OpeningHand"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	color = Color("061320ed")
	z_index = 40
	mouse_filter = MOUSE_FILTER_STOP
	focus_behavior_recursive = FOCUS_BEHAVIOR_ENABLED
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	center.add_child(_column)
	_column.alignment = BoxContainer.ALIGNMENT_CENTER
	_column.add_theme_constant_override("separation", 28)

func _reset(title: String, hint: String) -> void:
	# 移交设备前立即移除上一手牌，避免残留的卡面或焦点泄露信息。
	for node in _column.get_children():
		_column.remove_child(node)
		node.queue_free()
	_label(_column, title, 52, Color("ffdb93"))
	_label(_column, hint, 29, Color("d3e6ef"))
	_row = HBoxContainer.new()
	_row.name = "Cards"
	_column.add_child(_row)
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", 16)
	_buttons = HBoxContainer.new()
	_buttons.name = "Actions"
	_column.add_child(_buttons)
	_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_buttons.add_theme_constant_override("separation", 36)

func _label(parent: Control, value: String, points: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", tint)
	parent.add_child(label)
	return label

func _action(id: String, caption: String, primary: bool, callback: Callable) -> void:
	var button := Button.new()
	button.name = id
	button.text = caption
	button.custom_minimum_size = Vector2(360, 112)
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 34)
	_buttons.add_child(button)
	button.pressed.connect(callback, CONNECT_ONE_SHOT)
	if primary:
		button.theme_type_variation = "Primary"
		if button.is_inside_tree(): button.grab_focus()

func show_hand(player: int, cards: Array, redrawn: bool = false) -> void:
	var side := "先手" if player == 0 else "后手"
	var title := "换牌完成" if redrawn else "起手换牌"
	var hint := "点按卡牌可放大查看" if redrawn else "将全部 %d 张手牌洗回卡组，再抽 %d 张。每人每局限一次。" % [cards.size(), cards.size()]
	if not rule_title.is_empty(): title = rule_title + "  ·  " + title
	_reset("%s  ·  %s" % [side, title], hint)
	for card: CardData in cards:
		_add_card(card, minf(282.0, 1620.0 / cards.size()))
	if redrawn:
		_action("Done", "完成", true, handoff.bind(1 - player))
	else:
		_action("Redraw", "整手重抽", false, decided.emit.bind(player, true))
		_action("Keep", "保留手牌", true, decided.emit.bind(player, false))

func handoff(player: int) -> void:
	var side := "先手" if player == 0 else "后手"
	_reset("请将设备交给%s玩家" % side, "双方的手牌已隐藏")
	_row.hide()
	_action("Continue", "进入对局" if player == 0 else "查看起手牌", true, player_ready.emit.bind(player))

func _add_card(card: CardData, width: float) -> void:
	var tile := VBoxContainer.new()
	_row.add_child(tile)
	tile.add_theme_constant_override("separation", 10)
	var face := Button.new()
	face.custom_minimum_size = Vector2(width, width * 1.4)
	face.icon = CardDatabase.get_art_texture(card)
	face.expand_icon = true
	face.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	face.accessibility_name = card.card_name + "，查看卡牌"
	face.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	if not face.icon:
		face.text = "%s\n\n费用 %d\n%s" % [card.card_name, card.total_cost, card.effect_text]
		face.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		face.clip_text = true
	tile.add_child(face)
	face.pressed.connect(_inspect.bind(card, face))
	var caption := _label(tile, card.card_name, 24, Color("f8edd6"))
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	caption.clip_text = true
	tile.modulate.a = 0.0
	tile.create_tween().tween_property(tile, "modulate:a", 1.0, 0.22).set_delay(tile.get_index() * 0.025)

func _inspect(card: CardData, face: Button) -> void:
	var zoom := Button.new()
	zoom.name = "CardDetail"
	zoom.icon = face.icon
	zoom.expand_icon = true
	zoom.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	zoom.accessibility_name = "关闭大图"
	if not zoom.icon:
		zoom.text = "%s    费用 %d\n\n%s" % [card.card_name, card.total_cost, card.effect_text]
		zoom.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		zoom.add_theme_font_size_override("font_size", 36)
	add_child(zoom)
	zoom.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_column.hide()
	zoom.grab_focus()
	zoom.pressed.connect(func() -> void:
		zoom.queue_free()
		_column.show()
		face.grab_focus()
	, CONNECT_ONE_SHOT)
