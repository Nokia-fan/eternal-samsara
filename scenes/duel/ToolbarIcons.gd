extends RefCounted
## 原生按钮保留可访问文字，图标只补充动作含义。
const Style := preload("res://scenes/duel/DuelStyle.gd")

static func setup(button: Button) -> void:
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_color_override("font_color", Color("e1e7ed"))
	button.add_theme_color_override("font_hover_color",Style.LIGHT)
	for state: String in ["normal","hover","pressed","focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("183850") if state != "normal" else Color.TRANSPARENT
		sb.border_color = Style.LIGHT if state != "normal" else Color("4e657666")
		sb.border_width_bottom = 2
		sb.set_content_margin_all(0)
		sb.set_content_margin(SIDE_TOP,32)
		button.add_theme_stylebox_override(state,sb)
	button.draw.connect(_paint.bind(button))

static func _paint(button: Button) -> void:
	var w := button.size.x
	var h := button.size.y
	if w < 5 or h < 5: return
	var c := Vector2(w*0.5,(h-28)*0.5)
	var ink := Style.LIGHT if button.is_hovered() or button.has_focus() else Color("a6becd")
	var s := clampf(h/75.0,1,1.55)
	button.draw_set_transform(c-Vector2(0,(s-1)*12),0,Vector2.ONE*s)
	match button.name:
		&"BtnMenu":
			for i in [-1,0,1]:
				button.draw_line(Vector2(-12,7*i),Vector2(12,7*i),ink,2.5,true)
		&"BtnRulesHelp":
			for i: int in [-1,1]:
				var pts := PackedVector2Array([Vector2.ZERO+Vector2(0,-7),Vector2(6*i,-10),
					Vector2(14*i,-10),Vector2(14*i,8),Vector2(6*i,8),Vector2(0,11)])
				Style.stroke(button,pts,ink,2)
		&"BtnSettings":
			button.draw_circle(Vector2.ZERO,9,ink,false,2,true)
			button.draw_circle(Vector2.ZERO,3.5,ink,false,1.8,true)
			for i in 8:
				var axis := Vector2.from_angle(i*TAU/8)
				button.draw_line(axis*9,axis*13,ink,4,true)
		&"BtnBattleLog":
			if button.text == "战报":
				button.draw_rect(Rect2(-10,-11,20,23),ink,false,2,true)
				for y in [-5,0,5]:
					button.draw_line(Vector2(-6,y),Vector2(6,y),ink,1.7,true)
			else:
				button.draw_polyline(PackedVector2Array([Vector2(-4,-9),Vector2(-13,0),Vector2(-4,9)]),ink,2.5,true)
				button.draw_line(Vector2(-12,0),Vector2(13,0),ink,2.5,true)
	button.draw_set_transform(Vector2.ZERO,0)
