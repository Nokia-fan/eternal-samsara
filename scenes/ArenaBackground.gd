extends Control

@export var catalog := false
const GOLD := Color("e2b566")
const MAT := preload("res://assets/ui/table.gdshader")

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var crop_material := ShaderMaterial.new()
	crop_material.shader = load("res://assets/ui/art_corners.gdshader")
	material = crop_material
	var paper := ColorRect.new()
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.show_behind_parent = true
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var ink := ShaderMaterial.new()
	ink.shader = MAT
	ink.set_shader_parameter("catalog",catalog)
	paper.material = ink
	add_child(paper)
	resized.connect(queue_redraw)
	queue_redraw()

var projection := 1.0
var fields: Array[Texture2D] = [null, null]
var fades: Array[Tween] = [null, null]
var strength: Array[float] = [0.0, 0.0]
var requested: Array[Texture2D] = [null, null]

func _set_strength(value: float, side: int) -> void:
	strength[side] = value
	queue_redraw()

func set_field(side: int, texture: Texture2D) -> void:
	if requested[side] == texture:
		return
	requested[side] = texture
	if fades[side]:
		fades[side].kill()
	var fade := create_tween()
	fades[side] = fade
	if strength[side] > 0:
		fade.tween_method(_set_strength.bind(side), strength[side], 0.0, 0.18)
	fade.tween_callback(func() -> void: fields[side] = texture)
	if texture:
		fade.tween_method(_set_strength.bind(side), 0.0, 0.66, 0.32)

var portrait: Texture2D
var glow := 0.0
var reveal: Tween

func spotlight(texture: Texture2D) -> void:
	portrait = texture
	if reveal:
		reveal.kill()
	reveal = create_tween()
	reveal.tween_method(func(alpha:float) -> void:
		glow = alpha
		queue_redraw()
	,0.0,0.29,0.38)

func _draw() -> void:
	draw_set_transform(Vector2.ZERO,0,size/Vector2(1920,1080))
	if portrait and not catalog:
		var crop := preload("res://scenes/ArtFraming.gd").region(portrait,"background")
		draw_texture_rect_region(portrait,Rect2(0,68,1464,681),crop,Color(1,1,1,glow))
	for side in 2:
		var art := fields[side]
		if not art or strength[side] <= 0:
			continue
		# 横版阵型卡上方插画。只取中央带，避免卡角标进入场地背景。
		var area := Rect2(0, 432 if side == 0 else 68, 1464, 317)
		area.position.y = 409 + (area.position.y-409)*projection
		area.size.y *= projection
		var width := art.get_width() * (0.75 if art.get_width() > art.get_height() else 0.66)
		var crop := Rect2(art.get_width() * 0.17, art.get_height() * 0.018, width, width * area.size.y / area.size.x)
		draw_texture_rect_region(art, area, crop, Color(1,1,1,strength[side]))
	var pivot := Vector2(735,409)
	var bronze := Color(GOLD,0.29 if not catalog else 0.065)
	for radius: float in [72.,153.,270.,284.,340.,352.,372.,426.,432.]:
		draw_arc(pivot,radius,0,TAU,220,bronze,1.6,true)
	for i in 144:
		var d := Vector2.RIGHT.rotated(i*TAU/144)
		draw_line(pivot+d*352,pivot+d*(372 if i%6==0 else 360),bronze,2,true)
		if i%12 == 0:
			draw_line(pivot+d*72,pivot+d*340,bronze,1,true)
			draw_line(pivot+d*340,pivot+d.rotated(TAU/3)*340,bronze,1.5,true)
			draw_arc(pivot+d*352,15,0,TAU,48,bronze,2,true)
	if catalog:
		draw_rect(Rect2(0,0,1920,62),Color("0b1724"))
		draw_line(Vector2(0,60),Vector2(1920,60),Color(GOLD,0.55),2)
		return
	for y: float in [0.,749.]:
		draw_rect(Rect2(0,y,1465,68),Color("081321d9"))
		for line in [y,y+68]:
			draw_line(Vector2(0,line),Vector2(1460,line),Color(GOLD,0.55),1.5,true)
	draw_rect(Rect2(0,818,1465,262),Color("060f19bb"))
	draw_rect(Rect2(1464,0,456,1080),Color("091321"))
	draw_line(Vector2(1464,0),Vector2(1464,1080),Color(GOLD,0.65),2)
	for x in [30,840]:
		draw_line(Vector2(x,409),Vector2(x+600,409),Color(GOLD,0.8),2,true)
	for x in [630,840]:
		draw_colored_polygon(PackedVector2Array([Vector2(x-11,409),Vector2(x,403),Vector2(x+11,409),Vector2(x,415)]),GOLD)
	draw_string(ThemeDB.fallback_font,Vector2(637,418),"永  恒  之  轮",HORIZONTAL_ALIGNMENT_CENTER,196,24,Color("ffdc97"))
