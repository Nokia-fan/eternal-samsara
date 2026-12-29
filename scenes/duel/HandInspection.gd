extends ColorRect

const Style := preload("res://scenes/duel/DuelStyle.gd")
const Scan := preload("res://scenes/DuelArt.gd")
const Choices := preload("res://scenes/TouchChoices.gd")

var _art: TextureRect
var _summary: RichTextLabel

func present(cards: Array, bounds: Rect2, touch_size: float) -> Button:
	name = "HandInspection"
	z_index = 54
	color = Color("020a14f5")
	focus_behavior_recursive = FOCUS_BEHAVIOR_ENABLED
	mouse_filter = MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)

	var frame := PanelContainer.new()
	add_child(frame)
	frame.position = bounds.position + bounds.size * Vector2(0.06,0.055)
	frame.size = bounds.size * Vector2(0.88,0.89)
	Style.dialog(frame,36)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",12)
	frame.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	var title := Label.new()
	title.text = "我的手牌 · %d 张" % cards.size()
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size",32)
	header.add_child(title)
	var close := Button.new()
	close.name = "CloseHandInspection"
	close.text = "返回原选择"
	close.custom_minimum_size = Vector2(220,touch_size)
	Style.command(close,23)
	header.add_child(close)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",22)
	column.add_child(body)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.x = 300
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Choices.enable_touch_scroll(scroll)
	body.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",8)
	scroll.add_child(list)

	_art = TextureRect.new()
	_art.name = "HandCardArt"
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_art.size_flags_stretch_ratio = 1.5
	body.add_child(_art)
	_summary = RichTextLabel.new()
	_summary.name = "HandCardText"
	_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_summary.add_theme_font_size_override("normal_font_size",24)
	body.add_child(_summary)
	var group := ButtonGroup.new()
	for i in cards.size():
		var card: CardData = cards[i]
		var option := Button.new()
		option.text = "%d · %s" % [i+1,card.card_name]
		option.tooltip_text = card.id + " · " + card.card_name
		option.set_meta("card_id",card.id)
		option.custom_minimum_size.y = touch_size
		option.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		Style.command(option,22)
		option.toggle_mode = true
		option.button_group = group
		list.add_child(option)
		Choices.on_list_tap(option,_show_card.bind(card))
		if i == 0:
			option.set_pressed_no_signal(true)
			_show_card(card)
	if cards.is_empty():
		_summary.text = "当前没有手牌"
	return close

func _show_card(card: CardData) -> void:
	_art.set_meta("scan","")
	_art.texture = Scan.get_art_texture(card)
	if not _art.texture: Scan.render(_art,card.id,false)
	_summary.text = "%s · %s\n\n%s" % [card.id,card.card_name,card.effect_text]
	_summary.scroll_to_line(0)
