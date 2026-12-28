extends ColorRect
## Main hall background. Keep both paintings whole, with independent lighting and particles.

signal displayed(key: String)
signal unavailable(key: String)
const Paintings := preload("res://scenes/Illustration.gd")
const Settings := preload("res://core/GameSettings.gd")
const Palette := preload("res://core/UITheme.gd")

var _old := Painting.new()
var _current := Painting.new()
var _shade := Control.new()
var _drift: Tween
var _blend: Tween
var _watchdog: Timer
var _requested := ""
var current_key := ""
var _motes := Dust.new()

# Fit the card composition above the dock. Only the environment at the left
# edge continues under the menu. Keep the previous frame's layout on fades.
class Painting extends Control:
	const CARD_VIEWS := ["stories/origin", "stories/clone", "stories/oga", "stories/edict"]
	var key := ""
	var texture: Texture2D:
		set(value):
			texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if key == "stories/origin" else TEXTURE_FILTER_LINEAR
			texture = value
			queue_redraw()
	var clean_view := false:
		set(value):
			clean_view = value
			queue_redraw()

	func frame() -> Rect2:
		var source := texture.get_size()
		var ratio := size / source
		if clean_view or key not in CARD_VIEWS:
			var factor := minf(ratio.x, ratio.y) if clean_view else maxf(ratio.x, ratio.y)
			var extent := source * factor
			return Rect2((size - extent) * 0.5, extent)
		var fitted := source * ratio.y * (0.827 if key == "stories/origin" else 0.875)
		var left := size.x * 0.153 if key == "stories/origin" else size.x - fitted.x
		return Rect2(Vector2(left, 0), fitted)

	func _draw() -> void:
		if not texture:
			return
		var dest := frame()
		if not clean_view and key in CARD_VIEWS:
			var margin := dest.position.x
			if margin > 0:
				draw_set_transform(Vector2(margin, 0), 0, Vector2(-1, 1))
				draw_texture_rect_region(texture, Rect2(0, 0, margin, dest.size.y),
					Rect2(0, 0, texture.get_width() * margin / dest.size.x, texture.get_height()))
				draw_set_transform(Vector2.ZERO)
		draw_texture_rect(texture, dest, false)

class Dust extends Control:
	var picture := ""
	var tint := Color("fee0a6")
	var time := 0.0:
		set(value):
			time = value
			queue_redraw()

	func _draw() -> void:
		if picture == "stories/nightstar":
			# Stars follow the original purple sky. Keep the hand and face unlit.
			for i in 26:
				var phase := fposmod(i * 0.72 + time * (2 + i % 3), 1.0)
				var star := size * Vector2(0.29 + fposmod(0.179 * i, 0.289), 0.046 + fposmod(i * 0.369, 0.62))
				var shine := pow(sin(phase * PI), 5.0)
				var ink := Color("ffdcf8", 0.74 * shine)
				var reach := 4.0 + 11.0 * shine
				draw_line(star - Vector2(0, reach), star + Vector2(0, reach), ink, 1.9, true)
				draw_line(star - Vector2(reach * 0.52, 0), star + Vector2(reach * 0.52, 0), ink, 1.9, true)
				draw_circle(star, 3.0, Color("ffbd94", shine))
		if picture == "stories/edict":
			for i in 16:
				var t := fposmod(time * 4 + i * 0.417, 1.0)
				var point := size * Vector2(0.58 - 0.35 * t, 0.51 + fposmod(i * 0.267, 0.52) - 0.65 * t)
				var axis := Vector2(0.71, 0.7)
				var span := 18.0 + 7.0 * (i % 4)
				var glint := PackedVector2Array([point - axis * span, point + axis.orthogonal() * 3.0, point + axis * span * 0.35, point - axis.orthogonal() * 3.0])
				draw_colored_polygon(glint, Color("fff3be", 0.72 * sin(PI * t)))
			return
		if picture.ends_with("/samsara"):
			var origin := size * Vector2(0.72, 0.205)
			for i in 3:
				var angle := TAU * (time + float(i) / 3)
				var path := PackedVector2Array()
				for j in 24:
					var a := angle + j * 0.018
					path.append(origin + Vector2(cos(a) * 320, sin(a) * 85).rotated(-0.22))
				draw_polyline(path, Color("edc98073"), 2, true)
				draw_circle(path[-1], 4, Color("ffe8ba"))
		if picture.ends_with("/rebel") or picture.ends_with("/sanctuary") or picture in ["stories/oga", "stories/clone"]:
			var sand := picture.ends_with("/rebel")
			for i in 23:
				var t := fposmod(time * (3 if sand else 1) + i * 0.381, 1.0)
				var h := fposmod(i * 0.619, 1.0)
				var glow := Color(1, 0.79, 0.38, sin(t * PI) * 0.7)
				if sand:
					var pos := size * Vector2(1 - t, 0.43 + 0.53 * h + 0.038 * sin(t * TAU))
					draw_line(pos, pos + Vector2(8 + 21 * h, -3), glow, 2, true)
				else:
					var pos := size * Vector2(h + 0.05 * sin(t * TAU), 1 - t)
					if pos.x > size.x * 0.58 and pos.y < size.y * 0.4:
						continue
					draw_set_transform(pos, t * PI + h, Vector2(4, 12))
					draw_colored_polygon(PackedVector2Array([Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]), glow)
					draw_set_transform(Vector2.ZERO)
			return
		if picture == "heroes/mecha":
			for i in 3:
				var phase := fposmod(time * 5 + i / 3.0, 1.0)
				draw_set_transform(size * Vector2(0.573, 0.75 - phase * 0.045), 0, Vector2(1, 0.17))
				draw_arc(Vector2.ZERO, size.x * (0.03 + phase * 0.054), 0, TAU, 64, Color(0.4, 0.95, 1, sin(phase * PI) * 0.76), 3, true)
			draw_set_transform(Vector2.ZERO)
		if picture in ["chapters/sortie", "stories/dijie", "stories/liyin", "stories/huanluo"]:
			for i in 32:
				var phase := fposmod(time * (3 + i % 4) + i * 0.67, 1.0)
				var point := size * Vector2(fposmod(i * 0.618 + phase * 0.17, 1.0), 1.0 - phase)
				var tail := Vector2(-6, 16) if picture == "stories/huanluo" else Vector2(-74, 54)
				draw_line(point, point + tail, Color(tint, 0.52 * sin(phase * PI)), 1.0 + i % 3, true)
		# Only a few slow points of light in the sky. Leave faces, labels and buttons clear.
		for i in 19:
			var t := fposmod(float(i) * 0.618 + time * (1.0 + i % 2), 1.0)
			var x := fposmod(0.337 * i + 0.11 + 0.014 * sin(t * TAU + i), 1.0)
			if picture == "stories/origin":
				# Leave the figure and the near arc of blades clear on wide phones.
				if x > 0.43 and x < 0.82:
					continue
			elif x > 0.60 and x < 0.90:
				continue
			var point := Vector2(x, 0.84 - t * 0.79) * size
			var power := sin(t * PI)
			var radius := 1.2 + i % 3
			draw_circle(point, radius * 2.7, Color(tint, power * 0.09))
			draw_circle(point, radius, Color(tint, power * 0.86), true, -1, true)
			if i % 3 == 1:
				draw_line(point - Vector2(0, 10), point + Vector2(0, 10), Color(tint, power * 0.5), 1.5, true)
				draw_line(point - Vector2(6, 0), point + Vector2(6, 0), Color(tint, power * 0.4), 1.5, true)

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	color = Color("071425")
	mouse_filter = MOUSE_FILTER_IGNORE
	_old.name = "Previous"
	_current.name = "Illustration"
	for canvas: Control in [_old, _current, _motes, _shade]:
		canvas.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(canvas)
		canvas.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for art: Painting in [_old, _current]:
		art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_watchdog = Timer.new()
	_watchdog.one_shot = true
	_watchdog.timeout.connect(func() -> void: unavailable.emit(_requested))
	add_child(_watchdog)
	_update_shade()
	set_motion()

func _update_shade() -> void:
	for node: Node in _shade.get_children():
		_shade.remove_child(node)
		node.queue_free()
	var p := Palette.get_palette()
	var ink := Color("040d1a").lerp(p.bg_deep, 0.52)
	if current_key == "stories/edict":
		ink = Color("051b33")
	_motes.tint = p.accent_bright
	_ramp(PackedFloat32Array([0, 0.159, 0.23, 0.35, 0.53, 0.68, 1]),
		PackedFloat32Array([0.96, 0.946 if current_key in Painting.CARD_VIEWS else 0.83, 0.79, 0.61, 0.11, 0, 0]), ink, false)
	if current_key == "stories/origin":
		_ramp(PackedFloat32Array([0, 0.13, 0.66, 0.78, 0.801, 0.827, 1]),
			PackedFloat32Array([0.14, 0, 0, 0.03, 0.10, 1, 1]), ink, true)
	elif current_key in Painting.CARD_VIEWS:
		_ramp(PackedFloat32Array([0, 0.13, 0.66, 0.76, 0.813, 0.875, 1]),
			PackedFloat32Array([0.14, 0, 0, 0.05, 0.35, 1, 1]), ink, true)
	else:
		_ramp(PackedFloat32Array([0, 0.16, 0.53, 0.69, 0.82, 0.87, 1]),
			PackedFloat32Array([0.52, 0, 0, 0.13, 0.72, 0.94, 1]), ink, true)

func _ramp(stops: PackedFloat32Array, alpha: PackedFloat32Array, ink: Color, vertical: bool) -> void:
	var shades := PackedColorArray()
	for value: float in alpha:
		shades.append(Color(ink, value))
	var gradient := Gradient.new()
	gradient.offsets = stops
	gradient.colors = shades
	var tex := GradientTexture1D.new()
	tex.width = 512
	tex.gradient = gradient
	var layer := TextureRect.new()
	layer.mouse_filter = MOUSE_FILTER_IGNORE
	layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	if vertical:
		var down := GradientTexture2D.new()
		down.width = 1
		down.height = 512
		down.fill_to = Vector2.DOWN
		down.gradient = gradient
		layer.texture = down
	else:
		layer.texture = tex
	_shade.add_child(layer)
	layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func set_motion() -> void:
	var reduced := bool(Settings.get_val("reduce_motion", false))
	if _drift:
		_drift.kill()
	_motes.visible = not reduced
	if reduced:
		_finish_blend()
	elif _shade.visible:
		_drift = create_tween().set_loops()
		_drift.tween_property(_motes, "time", 1.0, 15.0).from(0.0)

func _finish_blend() -> void:
	if _blend:
		_blend.kill()
	_current.modulate.a = 1
	_old.texture = null
	_old.hide()

func present(key: String, force: bool = false) -> void:
	if key == _requested and not force:
		return
	_requested = key
	_watchdog.start(7.0)
	Paintings.bind_art(_current, key, _show.bind(key))

func _show(tex: Texture2D, key: String) -> void:
	if key != _requested or not is_inside_tree():
		return
	_watchdog.stop()
	_finish_blend()
	_old.key = current_key
	_old.texture = _current.texture
	_old.visible = _old.texture != null
	_current.key = key
	_current.texture = tex
	current_key = key
	_update_shade()
	_motes.picture = key
	match key:
		"stories/dijie", "stories/liyin": _motes.tint = Color("ff4264")
		"stories/huanluo": _motes.tint = Color("ffad48")
		"stories/nightstar": _motes.tint = Color("fc95d8")
		"stories/origin": _motes.tint = Color("ffdf91")
		"stories/chalk": _motes.tint = Color("ffe8ad")
		"chapters/sortie", "heroes/mecha": _motes.tint = Color("83eeff")
	if not Settings.get_val("reduce_motion", false):
		_blend = create_tween()
		_blend.tween_property(_current, "modulate:a", 1.0, 0.42 * Settings.get_anim_scale()).from(0.0).set_trans(Tween.TRANS_SINE)
		_blend.tween_callback(_release_old)
	else:
		_release_old()
	displayed.emit(key)

func _release_old() -> void:
	_old.texture = null
	_old.hide()

func clean(clean_view: bool) -> void:
	_finish_blend()
	_current.clean_view = clean_view
	_shade.visible = not clean_view
	set_motion()
	_motes.visible = _motes.visible and not clean_view
