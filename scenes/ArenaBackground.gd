extends Control

@export var catalog := false
const UIThemeRef := preload("res://core/UITheme.gd")
const MAT := preload("res://assets/ui/table.gdshader")

var _paper_mat: ShaderMaterial
var _palette: Dictionary = {}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if catalog:
		var crop_material := ShaderMaterial.new()
		crop_material.shader = load("res://assets/ui/art_corners.gdshader")
		material = crop_material
	var paper := ColorRect.new()
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.show_behind_parent = true
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_paper_mat = ShaderMaterial.new()
	_paper_mat.shader = MAT
	_paper_mat.set_shader_parameter("catalog",catalog)
	paper.material = _paper_mat
	add_child(paper)
	apply_theme()
	var bus := get_node_or_null("/root/EventBus")
	if bus and bus.has_signal("theme_changed"):
		bus.theme_changed.connect(apply_theme)
	resized.connect(queue_redraw)
	queue_redraw()

func apply_theme(theme_id: String = "") -> void:
	_palette = UIThemeRef.get_palette(theme_id)
	if _paper_mat:
		var dark_c: Color = _palette.shader_dark
		var light_c: Color = _palette.shader_light
		var top_c: Color = _palette.shader_top
		var bot_c: Color = _palette.shader_bottom
		var ring_c: Color = _palette.shader_ring
		_paper_mat.set_shader_parameter("base_dark", Vector3(dark_c.r, dark_c.g, dark_c.b))
		_paper_mat.set_shader_parameter("base_light", Vector3(light_c.r, light_c.g, light_c.b))
		_paper_mat.set_shader_parameter("top_tint", Vector3(top_c.r, top_c.g, top_c.b))
		_paper_mat.set_shader_parameter("bottom_tint", Vector3(bot_c.r, bot_c.g, bot_c.b))
		_paper_mat.set_shader_parameter("ring_tint", Vector3(ring_c.r, ring_c.g, ring_c.b))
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
		# 浅色阵型下也保留原桌布底色，兼顾两侧的牌库和魔法位文字。
		fade.tween_method(_set_strength.bind(side), 0.0, 0.39, 0.32)

var portrait: Texture2D
var glow := 0.0
var reveal: Tween

func spotlight(texture: Texture2D) -> void:
	portrait = texture
	if reveal:
		reveal.kill()
	if texture == null:
		glow = 0.0
		queue_redraw()
		return
	reveal = create_tween()
	reveal.tween_method(func(alpha:float) -> void:
		glow = alpha
		queue_redraw()
	, 0.0, 0.085, 0.38)

const Style := preload("res://scenes/duel/DuelStyle.gd")
var _play := Rect2()
var _ranks := Rect2()
var _hand_count := 0
var _self_turn := true

func arrange(play: Rect2, ranks: Rect2) -> void:
	_play = play
	_ranks = ranks
	queue_redraw()

func update_turn(own_turn: bool, rival_cards: int) -> void:
	_self_turn = own_turn
	_hand_count = rival_cards
	queue_redraw()

func _draw() -> void:
	if catalog:
		_draw_catalog()
		return
	if not _play.has_area(): return
	var center := _ranks.get_center()
	var bar_x := _play.end.x
	var p := _palette
	_draw_fields()
	# 按实际的半场和安全区域画分隔，阵型仍只影响所属的半场。
	var rim := Color("7091a04d")
	var foot_y := _ranks.end.y+12
	Style.gradient(self,Rect2(_play.position.x,foot_y,bar_x-_play.position.x,size.y-foot_y),
		Color(p.footer_bg,0.69),p.footer_bg)
	draw_line(Vector2(_play.position.x,foot_y),Vector2(bar_x,foot_y),rim,1.4,true)
	draw_rect(Rect2(bar_x,0,size.x-bar_x,size.y),p.side_bg)
	draw_line(Vector2(bar_x,0),Vector2(bar_x,size.y),rim,2,true)
	_draw_opponent_hand()
	_draw_horizon(center)

func _draw_fields() -> void:
	var pivot := _ranks.get_center().y
	if portrait and glow > 0:
		var focus := preload("res://scenes/ArtFraming.gd").region(portrait,"background")
		var center := _ranks.get_center()
		var uv := focus.get_center()/portrait.get_size()
		var radius := focus.size*0.5
		var scale_to_fit := minf(_play.size.x/focus.size.x,_ranks.size.y/focus.size.y)
		var fades := PackedColorArray([Color(1,1,1,glow),Color(1,1,1,0),Color(1,1,1,0)])
		for i in 24:
			var a := Vector2.from_angle(i*TAU/24)*radius
			var b := Vector2.from_angle((i+1)*TAU/24)*radius
			var points := PackedVector2Array([center,center+a*scale_to_fit,center+b*scale_to_fit])
			var coords := PackedVector2Array([uv,uv+a/portrait.get_size(),uv+b/portrait.get_size()])
			draw_polygon(points,fades,coords,portrait)
	for side in 2:
		var art := fields[side]
		if not art or strength[side] <= 0: continue
		var h := (_ranks.size.y*0.5-32)*projection
		var area := Rect2(_play.position.x,pivot+(32*projection if side==0 else -h-32*projection),_play.size.x,h)
		var width := art.get_width()*(0.75 if art.get_width()>art.get_height() else 0.66)
		var crop := Rect2(art.get_width()*0.17,art.get_height()*0.018,width,width*area.size.y/area.size.x)
		draw_texture_rect_region(art,area,crop,Color(1,1,1,strength[side]))

func _draw_opponent_hand() -> void:
	# 仅消费公开张数。多手牌重叠时仍显示精确计数。
	var amount := mini(_hand_count,14)
	var card_h := minf(108,_ranks.position.y-_play.position.y-10)
	var span := Style.CARD_BACK.get_size()*card_h/Style.CARD_BACK.get_height()
	var step := minf(span.x+5,_ranks.size.x*0.72/maxi(amount,1))
	var mid := Vector2(_ranks.get_center().x,_play.position.y+card_h/2+3)
	var rect := Rect2(-span/2,span)
	for i in amount:
		var t := i-(amount-1)*0.5
		draw_set_transform(mid+Vector2(t*step,-0.22*t*t),PI-t*0.018)
		draw_texture_rect(Style.CARD_BACK,rect,false)
	draw_set_transform(Vector2.ZERO,0)
	var count_x := mid.x+step*amount/2+63
	Style.caption(self,"手牌  %d" % _hand_count,Vector2(count_x,mid.y),21,Color("d0dbe2"),116)

func _draw_horizon(center: Vector2) -> void:
	var tint := Style.CYAN if _self_turn else Style.CORAL
	for direction: float in [-1.0,1.0]:
		var axis := Vector2(direction,0)
		var a := center+axis*151
		var b := center+axis*(_ranks.size.x*0.5)
		draw_line(a,b,Color(tint,0.38),1.5,true)
		draw_line(a,a+axis*38,Color(tint,0.95),2,true)

func _draw_catalog() -> void:
	var gold: Color = _palette.accent
	var bar_bg: Color = _palette.bar_bg
	var pivot := Vector2(735, 409)
	var bronze := Color(gold, 0.08)
	# 透视模式下将星轨圆盘沿中心压扁为立体椭圆
	var ring_scale_y := 1.0
	draw_set_transform(Vector2(0, pivot.y * (1.0 - ring_scale_y)) * (size / Vector2(1920, 1080)), 0, Vector2(size.x / 1920.0, size.y / 1080.0 * ring_scale_y))
	for radius: float in [72., 153., 270., 284., 340., 352., 372., 426., 432.]:
		draw_arc(pivot, radius, 0, TAU, 220, bronze, 1.6, true)
	for i in 144:
		var d := Vector2.RIGHT.rotated(i * TAU / 144)
		draw_line(pivot + d * 352, pivot + d * (372 if i % 6 == 0 else 360), bronze, 2, true)
		if i % 12 == 0:
			draw_line(pivot + d * 72, pivot + d * 340, bronze, 1, true)
			draw_line(pivot + d * 340, pivot + d.rotated(TAU / 3) * 340, bronze, 1.5, true)
			draw_arc(pivot + d * 352, 15, 0, TAU, 48, bronze, 2, true)
	draw_set_transform(Vector2.ZERO, 0, size / Vector2(1920, 1080))
	draw_rect(Rect2(0, 0, 1920, 66), bar_bg)
	draw_line(Vector2(0, 66), Vector2(1920, 66), Color(gold, 0.60), 2)
