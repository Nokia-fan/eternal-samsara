extends Control

@export var catalog := false
const UIThemeRef := preload("res://core/UITheme.gd")
const MAT := preload("res://assets/ui/table.gdshader")

var _paper_mat: ShaderMaterial
var _palette: Dictionary = {}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var crop_material := ShaderMaterial.new()
	crop_material.shader = load("res://assets/ui/art_corners.gdshader")
	material = crop_material
	var paper := ColorRect.new()
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.show_behind_parent = true
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_paper_mat = ShaderMaterial.new()
	_paper_mat.shader = MAT
	_paper_mat.set_shader_parameter("catalog", catalog)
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
	, 0.0, 0.29, 0.38)

func _draw() -> void:
	var p := _palette if not _palette.is_empty() else UIThemeRef.get_palette()
	var gold: Color = p.accent
	var gold_bright: Color = p.accent_bright
	var bar_bg: Color = p.bar_bg
	var side_bg: Color = p.side_bg
	var footer_bg: Color = p.footer_bg

	draw_set_transform(Vector2.ZERO, 0, size / Vector2(1920, 1080))
	if portrait and not catalog:
		var crop := preload("res://scenes/ArtFraming.gd").region(portrait, "background")
		draw_texture_rect_region(portrait, Rect2(0, 68, 1464, 681), crop, Color(1, 1, 1, glow))
	for side in 2:
		var art := fields[side]
		if not art or strength[side] <= 0:
			continue
		# 横版阵型卡上方插画。只取中央带，避免卡角标进入场地背景。
		var area := Rect2(0, 432 if side == 0 else 68, 1464, 317)
		area.position.y = 409 + (area.position.y - 409) * projection
		area.size.y *= projection
		var width := art.get_width() * (0.75 if art.get_width() > art.get_height() else 0.66)
		var crop := Rect2(art.get_width() * 0.17, art.get_height() * 0.018, width, width * area.size.y / area.size.x)
		draw_texture_rect_region(art, area, crop, Color(1, 1, 1, strength[side]))
	var pivot := Vector2(735, 409)
	var bronze := Color(gold, 0.29 if not catalog else 0.08)
	# 透视模式下将星轨圆盘沿中心压扁为立体椭圆
	var ring_scale_y := projection if not catalog else 1.0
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
	if catalog:
		draw_rect(Rect2(0, 0, 1920, 66), bar_bg)
		draw_line(Vector2(0, 66), Vector2(1920, 66), Color(gold, 0.60), 2)
		return
	for y: float in [0., 749.]:
		draw_rect(Rect2(0, y, 1465, 68), bar_bg)
		for line in [y, y + 68]:
			draw_line(Vector2(0, line), Vector2(1460, line), Color(gold, 0.55), 1.5, true)
	draw_rect(Rect2(0, 818, 1465, 262), footer_bg)
	draw_rect(Rect2(1464, 0, 456, 1080), side_bg)
	draw_line(Vector2(1464, 0), Vector2(1464, 1080), Color(gold, 0.65), 2)
	for x in [30, 840]:
		draw_line(Vector2(x, 409), Vector2(x + 600, 409), Color(gold, 0.8), 2, true)
	for x in [630, 840]:
		draw_colored_polygon(PackedVector2Array([Vector2(x - 11, 409), Vector2(x, 403), Vector2(x + 11, 409), Vector2(x, 415)]), gold)
	if projection >= 0.92:
		draw_string(ThemeDB.fallback_font, Vector2(637, 418), "永  恒  之  轮", HORIZONTAL_ALIGNMENT_CENTER, 196, 24, gold_bright)
	else:
		draw_string(ThemeDB.fallback_font, Vector2(637, 414), "永 恒 之 轮", HORIZONTAL_ALIGNMENT_CENTER, 196, 16, Color(gold_bright, 0.65))
