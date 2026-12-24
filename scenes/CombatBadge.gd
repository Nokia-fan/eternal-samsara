extends Control

var power := 0
var defense := 0

func set_stats(ap: int, dp: int) -> void:
	power = ap
	defense = dp
	queue_redraw()

func _draw() -> void:
	var font := get_theme_default_font()
	var ink := Color("191918")
	var w := size.x
	var h := size.y
	var plate := PackedVector2Array([Vector2(13,2),Vector2(w-14,2),Vector2(w-2,h/2),Vector2(w-14,h-2),Vector2(13,h-2),Vector2(2,h/2)])
	draw_colored_polygon(plate,Color("fffef7"))
	plate.append(plate[0])
	draw_polyline(plate,ink,3,true)
	draw_line(Vector2(w/2+5,2),Vector2(w/2-5,h-2),ink,2,true)
	for i in 2:
		var value := str(power if i == 0 else defense)
		var fs := 30 if value.length() < 3 else 21
		var baseline := (h + font.get_ascent(fs) - font.get_descent(fs))/2
		draw_string(font,Vector2(10+i*(w/2-10),baseline),value,HORIZONTAL_ALIGNMENT_CENTER,w/2-10,fs,ink)
