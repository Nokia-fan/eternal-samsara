extends Control
## 沿用实卡右下角的白底黑边和斜分线，数值取当前攻防。

var power := 0
var defense := 0

func set_stats(ap: int, dp: int) -> void:
	if power == ap and defense == dp:
		return
	power = ap
	defense = dp
	queue_redraw()

func _draw() -> void:
	var font := get_theme_default_font()
	var ink := Color("141313")
	var w := size.x
	var h := size.y
	var cut := h*0.37
	var plate := PackedVector2Array([Vector2(cut,2),Vector2(w-cut,2),Vector2(w-2,h/2),
		Vector2(w-cut,h-2),Vector2(cut,h-2),Vector2(2,h/2)])
	var white := Color("fffef8")
	var edge := Color("d6d5d1")
	draw_polygon(plate,PackedColorArray([edge,edge,white,white,white,white]))
	plate.append(plate[0])
	draw_polyline(plate,ink,3.0,true)
	draw_line(Vector2(w/2+5,2),Vector2(w/2-5,h-2),ink,2.5,true)
	for i in 2:
		var value := str(power if i == 0 else defense)
		var fs := roundi(minf(h*0.76,(w*0.5-cut)/(0.62*value.length())))
		var baseline := (h+font.get_ascent(fs)-font.get_descent(fs))/2
		var pos := Vector2((cut*0.62+i*(w/2-cut*0.62)),baseline).round()
		draw_string(font,pos,value,HORIZONTAL_ALIGNMENT_CENTER,w/2-cut*0.62,fs,ink)
