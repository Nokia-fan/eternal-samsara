extends Control
## A short-lived bridge from the foil seam to the real grid. This overlay
## draws only public card backs. It has no album, random rolls or print IDs.

const Motion := preload("res://scenes/ScreenMotion.gd")
const Tile := preload("res://scenes/PackRevealCard.gd")
const BACK := preload("res://assets/ui/back.png")

var _edge := Vector2.ZERO
var _span := 0.0
var _tint := Color.WHITE
var _opening := 0.0
var _travel := 0.0
var _tiles: Array[Tile] = []
var _caption: Label
var _flight: Tween


func start(foil: Control, accent: Color) -> void:
	name = "PackDeal"
	mouse_filter = MOUSE_FILTER_STOP
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_tint = accent.lerp(Color("fff7c7"), 0.25)
	var seam := foil.get_global_transform() * (foil.size * Vector2(0.5, 0.065))
	var frame := get_global_transform().affine_inverse()
	_edge = (frame * seam) / size.max(Vector2.ONE)
	_span = (frame * foil.get_global_transform()).x.length() * foil.size.x / maxf(1.0, size.x)


func lift(amount: float) -> void:
	_opening = amount
	queue_redraw()


func deal(tiles: Array[Tile], caption: Label) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_caption = caption
	_tiles.assign(tiles)
	for tile: Tile in _tiles:
		tile.modulate.a = 0.0
	_flight = Motion.tween(self)
	_flight.tween_method(_move, 0.0, 1.0, 0.55)
	_flight.tween_callback(finish)


func finish() -> void:
	if is_queued_for_deletion():
		return
	if _flight and _flight.is_running():
		_flight.kill()
	for tile: Tile in _tiles:
		if is_instance_valid(tile):
			tile.modulate.a = 1.0
	_tiles.clear()
	hide()
	queue_free()


func _time(index: int) -> float:
	var delay := 0.34 * index / maxf(_tiles.size() - 1, 1.0)
	return clampf((_travel - delay) / 0.66, 0.0, 1.0)


func _move(amount: float) -> void:
	_travel = amount
	for i in _tiles.size():
		_tiles[i].modulate.a = smoothstep(0.82, 1.0, _time(i))
	queue_redraw()


func _draw() -> void:
	var seam := size * _edge
	var width := size.x * _span
	if width < 1.0:
		return
	var up := smoothstep(0.32, 1.0, _opening)
	var light := smoothstep(0.0, 0.52, _opening) * (1.0 - smoothstep(0.0, 0.56, _travel))
	var head := seam + Vector2(width * (smoothstep(0.0, 0.7, _opening) - 0.5), 0.0)
	if light > 0.0:
		# The light travels along the seal, without covering the other controls.
		var left := seam - Vector2(width * 0.5, 0.0)
		for spread in [0.16, 0.075, 0.032, 0.01]:
			var thickness: float = width * spread
			draw_line(left, head, Color(_tint, light * (0.01 / spread)), thickness, true)
		for i in 15:
			var phase := clampf(_opening * 0.7 + _travel - 0.031 * i, 0.0, 1.0)
			var direction := Vector2(cos(i * 1.9), -sin(i * 2.3))
			var point := left.lerp(head, (i + 1.0) / 16.0) + direction * width * 0.22 * phase
			var radius := width * (0.006 + 0.003 * (i % 3)) * sin(phase * PI)
			if radius <= 0.2:
				continue
			draw_set_transform(point, phase * 0.8)
			var x := Vector2.RIGHT * radius
			var y := Vector2.DOWN * radius * 1.7
			draw_colored_polygon(PackedVector2Array([-x, -y, x, y]), Color(_tint, light))
	var aspect := BACK.get_size() / BACK.get_height()
	var stack_size := aspect * size.y * 0.32
	var origin := seam + Vector2(0.0, stack_size.y * (0.33 + 0.19 * up))
	if _tiles.is_empty():
		if up > 0.0:
			_card(origin, stack_size * (0.68 + up * 0.32), -0.08, up)
		return
	# Re-read the layout while travelling so resizing never moves a landing
	# card over another slot. The slot itself stays in its GridContainer.
	var frame := get_global_transform().affine_inverse()
	var caption_bottom := (frame * _caption.get_global_rect()).end.y + 5.0
	for i in range(_tiles.size() - 1, -1, -1):
		var t := _time(i)
		if t >= 1.0:
			continue
		var area := frame * _tiles[i].back_rect()
		if not area.has_area():
			_card(origin, stack_size, -0.08, 1.0)
			continue
		var end_size := aspect * minf(area.size.y, area.size.x / aspect.x)
		var target := area.get_center()
		var arc := sin(t * PI)
		var pos := origin.lerp(target, 1.0 - pow(1.0 - t, 2.3))
		var card_size := stack_size.lerp(end_size, smoothstep(0, 1, t))
		var twist := -0.08 * (1.0 - t) + arc * 0.23 * (target.x - origin.x) / size.x
		var radius := (absf(sin(twist)) * card_size.x + cos(twist) * card_size.y) * 0.5
		pos.y = maxf(minf(target.y, caption_bottom + radius), pos.y - arc * size.y * 0.085)
		_card(pos, card_size, twist, 1.0 - _tiles[i].modulate.a)


func _card(center: Vector2, extent: Vector2, angle: float, alpha: float) -> void:
	draw_set_transform(center, angle)
	draw_texture_rect(BACK, Rect2(-extent * 0.5, extent), false, Color(Color.WHITE, alpha))
