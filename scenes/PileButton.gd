extends Button

var kind := 0

func _draw() -> void:
	var tint: Color = [Color("97d6d1"),Color("e6acac"),Color("f2cb82")][kind]
	tint.a = 0.72
	var c := Vector2(size.x/2, size.y*0.38)
	var r := minf(size.x*0.27,size.y*0.24)
	draw_set_transform(c,0,Vector2.ONE*r)
	var w := 2.0/r
	match kind:
		0:
			draw_arc(Vector2(0,-0.38),0.69,PI,TAU,28,tint,w,true)
			draw_polyline(PackedVector2Array([Vector2(-.69,-.38),Vector2(-.69,.8),Vector2(.69,.8),Vector2(.69,-.38)]),tint,w,true)
			draw_line(Vector2(-1,.84),Vector2(1,.84),tint,w,true)
			draw_line(Vector2(0,-.57),Vector2(0,.49),tint,w,true)
			draw_line(Vector2(-.34,-.22),Vector2(.34,-.22),tint,w,true)
		1:
			draw_arc(Vector2.ZERO,.94,0,TAU,40,tint,w,true)
			draw_line(Vector2(-.67,.67),Vector2(.67,-.67),tint,w,true)
		2:
			for i in 3:
				var y := -.52+i*.5
				draw_polyline(PackedVector2Array([Vector2(-1,y),Vector2(0,y+.46),Vector2(1,y)]),tint,w,true)
			draw_polyline(PackedVector2Array([Vector2(-1,-.52),Vector2(0,-.98),Vector2(1,-.52)]),tint,w,true)
