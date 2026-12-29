extends ColorRect

const Choices := preload("res://scenes/TouchChoices.gd")
const Style := preload("res://scenes/duel/DuelStyle.gd")
const Layout := preload("res://scenes/duel/DuelLayout.gd")

## 人类玩家只选择引擎给出的顺序。选择控制者时不展示任一方的手牌或牌库。
signal chosen(label: String)

func present(player: int, labels: Array, title: String = "选择结算顺序", inspect_hand: Callable = Callable()) -> void:
	name = "EffectOrder"
	color = Color("06111edb")
	z_index = 32
	focus_behavior_recursive = FOCUS_BEHAVIOR_ENABLED
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	center.add_child(panel)
	Style.dialog(panel)
	var touch := Layout.touch_span(self)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",22)
	panel.add_child(column)
	var heading := Label.new()
	heading.text = "%s  ·  %s" % ["己方（P0）" if player == 0 else "对手（P1）",title]
	heading.add_theme_font_size_override("font_size",36)
	heading.add_theme_color_override("font_color",Style.LIGHT)
	column.add_child(heading)
	if player == 0 and inspect_hand.is_valid():
		var hand := Button.new()
		hand.name = "InspectHand"
		hand.text = "查看手牌"
		hand.custom_minimum_size.y = touch
		Style.command(hand,24)
		hand.pressed.connect(inspect_hand)
		column.add_child(hand)
	var scroll := ScrollContainer.new()
	Choices.enable_touch_scroll(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var viewport_size := get_viewport_rect().size
	scroll.custom_minimum_size = Vector2(viewport_size.x * 0.54,minf(viewport_size.y * 0.6,labels.size() * (touch+14)))
	column.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",12)
	scroll.add_child(list)
	for label: String in labels:
		var button := Button.new()
		button.text = label
		button.custom_minimum_size.y = touch
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		Style.command(button,29 if touch > 94 else 24,true)
		list.add_child(button)
		Choices.on_list_tap(button, _select.bind(label))
		if button.get_index() == 0: button.grab_focus()

func _select(label: String) -> void:
	if not is_visible_in_tree(): return
	hide()
	chosen.emit(label)
