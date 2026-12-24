extends Control

const ART := preload("res://assets/alternate/CB-01.png")
const LENGTH := 5.0
const CANVAS := Vector2(1024,1536)
const EDGES := [
	[Vector2(30,214),Vector2(112,105)], [Vector2(81,109),Vector2(211,23)],
	[Vector2(315,268),Vector2(460,50)], [Vector2(567,16),Vector2(618,122)],
	[Vector2(500,300),Vector2(592,312)], [Vector2(753,358),Vector2(812,427)],
	[Vector2(843,510),Vector2(834,588)], [Vector2(816,602),Vector2(762,693)],
	[Vector2(76,724),Vector2(282,677)], [Vector2(494,688),Vector2(565,812)]
]
var water := ShaderMaterial.new()
@export var autoplay := true
var animation: Tween
var phase := 0.0:
	set(value):
		phase = fposmod(value,1.0)
		water.set_shader_parameter("phase",phase)
		queue_redraw()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	water.shader = preload("res://assets/alternate/pond.gdshader")
	var pond := TextureRect.new()
	pond.texture = ART
	pond.material = water
	pond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pond.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pond.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pond.show_behind_parent = true
	add_child(pond)
	pond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if autoplay:
		animation = create_tween().set_loops()
		animation.tween_property(self,"phase",1.0,LENGTH).from(0.0)

func _draw() -> void:
	var k := minf(size.x/CANVAS.x,size.y/CANVAS.y)
	draw_set_transform((size-CANVAS*k)*0.5,0,Vector2.ONE*k)
	_spark(Vector2(569,819),24+14*cos(phase*TAU*2),phase*TAU)
	for i in EDGES.size():
		var t := fposmod(phase-float(i)/EDGES.size(),1.0)
		if t < 0.28:
			t /= 0.28
			var start: Vector2 = EDGES[i][0]
			var end: Vector2 = EDGES[i][1]
			var pos := start.lerp(end,t)
			var a := sin(PI*t)
			draw_line(pos,pos.lerp(start,0.6),Color(1,1,0.8,a*0.75),4,true)
			_spark(pos,a*21,0.12+t*0.55)
	for i in 5:
		_petal(i)

func _spark(pos: Vector2,r: float,angle: float) -> void:
	if r < 1: return
	draw_circle(pos,r*0.6,Color(1,0.93,0.58,0.27))
	for j in 4:
		var d := Vector2.from_angle(angle+j*PI/2)
		var n := d.orthogonal()*r*0.11
		draw_colored_polygon(PackedVector2Array([pos-n,pos+d*r,pos+n,pos-d*r*0.12]),Color("fffce1"))

# Bent petal mesh with a rotating normal and perspective projection.
func _petal(i: int) -> void:
	var t := fposmod(phase+i*0.38197,1.0)
	var theta := TAU*t+i*2.25
	var x := 120.0+50*sin(i*9.1)+55*sin(theta)+28*sin(2*theta)
	if i != 0: x = 1024-x
	var y := 12+t*805.0+28*sin(2*theta)
	var z := 180*sin(theta)
	var basis := Basis.from_euler(Vector3(theta*2,theta,0.7*sin(theta*3)+i))
	var normal := basis*Vector3.BACK
	var light := 0.5+0.5*normal.dot(Vector3(0.2,-0.8,0.56))
	var scale_factor := 0.38+0.105*(i%5)
	var alpha := smoothstep(0.0,0.12,t)*smoothstep(0.0,0.12,1.0)
	for half in [-1,1]:
		var color := Color("ec6989").lerp(Color("ffefdd"),clampf(light*0.77+half*0.18,0,1))
		color.a = alpha
		var points := PackedVector2Array()
		for j in 15:
			var u := j/14.0
			var v := sin(u*PI)
			var local := Vector3(half*19*v,65*(u-0.5),15*v-5*u)
			var q: Vector3 = basis*local*scale_factor
			points.append(Vector2(x,y)+Vector2(q.x,q.y)*700.0/(780.0-z-q.z))
		for j in range(2,15):
			if absf((points[j-1]-points[0]).cross(points[j]-points[0])) > 0.25:
				draw_colored_polygon(PackedVector2Array([points[0],points[j-1],points[j]]),color)
