extends ColorRect
## 两种充能方式共用弹窗样式。调用方提供可选项和确认操作，选择器不修改对局数据。
const Style := preload("res://scenes/duel/DuelStyle.gd")
var _grid := GridContainer.new()
var _font_size := 23

func setup(extra: bool, target: float) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 45
	color = Color("030b16d4")
	_font_size = 30 if target > 94 else 23
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	Style.dialog(panel)
	center.add_child(panel)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation",18)
	panel.add_child(rows)
	var title := Label.new()
	title.text = "从额外卡组选择法力石" if extra else "选择法力"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",_font_size+10)
	title.add_theme_font_override("font",Style.DISPLAY)
	title.add_theme_color_override("font_color",Style.LIGHT)
	rows.add_child(title)
	var hint := Label.new()
	hint.text = ("放入一张纯法力石" if extra else "所选属性法力 +1，保留手牌")+"，与手牌充能共享每回合一次的机会。"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size",_font_size)
	hint.add_theme_color_override("font_color",Color("c7dae6"))
	rows.add_child(hint)
	_grid.columns = 3
	_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_grid.add_theme_constant_override("h_separation",14)
	_grid.add_theme_constant_override("v_separation",14)
	rows.add_child(_grid)
	var cancel := Button.new()
	cancel.name = "Cancel"
	cancel.text = "取消"
	cancel.custom_minimum_size = Vector2(264,target)
	cancel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	Style.command(cancel,_font_size)
	cancel.pressed.connect(queue_free)
	rows.add_child(cancel)
	panel.create_tween().tween_property(panel,"modulate:a",1.0,0.16).from(0.0)

func add_option(label: String, image: Texture2D) -> Button:
	var option := Button.new()
	option.text = label
	option.icon = image
	option.expand_icon = true
	option.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	option.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	option.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	option.custom_minimum_size = Vector2(316 if _font_size>=30 else 256,212)
	option.add_theme_constant_override("icon_max_width",140)
	Style.button(option,_font_size,true)
	_grid.add_child(option)
	return option
