extends Button
## The painted surfaces stay smaller than the actual touch targets.
## Input, focus, accessibility and shortcuts still use native Buttons.

const Settings := preload("res://core/GameSettings.gd")
const Paintings := preload("res://scenes/Illustration.gd")
const Palette := preload("res://core/UITheme.gd")
const PLAQUE := preload("res://assets/ui/menu-plaque.png")
const ICONS := preload("res://assets/ui/hall/icons.webp")
const PRIMARY := preload("res://assets/ui/hall/actions.webp")
const SAKA := preload("res://assets/ui/saka.webp")
const SORTIE := preload("res://assets/ui/sortie.webp")
const ICON_INDEX := {
	"deck": 0, "presets": 1, "pack": 2, "archive": 3, "gallery": 4,
	"collection": 5, "story": 6, "practice": 7, "settings": 8,
}
# Separate the four sculpted frames at their transparent gutters.
const FRAMES := {
	"ronia": Rect2(22, 0, 1211, 326),
	"edict": Rect2(22, 327, 1211, 294),
	"origin": Rect2(22, 622, 1211, 313),
	"sanctuary": Rect2(22, 937, 1211, 317),
}
const PAPER := Color("fff6e4")
enum Kind { FILL, PLATE, TOOL, DOCK, LINK, THEME, VIEW }
var hall_skin := ""
var kind := Kind.PLATE
var mark := ""
var caption := "":
	set(value):
		caption = value
		accessibility_name = value
		queue_redraw()
var selected := false:
	set(value):
		selected = value
		queue_redraw()
var badge: Texture2D
var _hot := 0.0:
	set(value):
		_hot = value
		queue_redraw()
var _hover_motion: Tween
var _streak := 0.0:
	set(value):
		_streak = value
		queue_redraw()
var _press_motion: Tween

static func make(parent: Control, key: String, title: String, glyph: String, style: Kind,
		action: Callable, minimum: Vector2) -> Button:
	var item := new()
	item.name = key
	item.kind = style
	item.caption = title
	item.mark = glyph
	item.custom_minimum_size = minimum
	item.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	item.pressed.connect(action)
	parent.add_child(item)
	return item


static func accent(skin: String) -> Color:
	match skin:
		"ronia": return Color("ffcfc5")
		"edict": return Color("ffe4a1")
		"origin": return Color("ffdc80")
		"tiankui": return Color("86eaff")
		"dijie": return Color("ff9b97")
		_: return Palette.get_palette().accent_bright


static func enamel(skin: String) -> Color:
	match skin:
		"ronia": return Color("4b1238")
		"edict": return Color("173666")
		"origin": return Color("014444")
		"tiankui": return Color("062f52")
		"dijie": return Color("4a1129")
		"sanctuary": return Color("252451")
		"rebel": return Color("5c2213")
		_: return Palette.get_palette().btn_bg


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var clear := StyleBoxEmpty.new()
	for state: String in ["normal", "hover", "focus", "pressed", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(state, clear)
	for event: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited]:
		event.connect(_highlight)
	button_down.connect(_compress.bind(true))
	button_up.connect(_compress.bind(false))
	if kind == Kind.FILL and not Settings.get_val("reduce_motion"):
		create_tween().tween_property(self, "_streak", 1.0, 0.82 * Settings.get_anim_scale()).set_delay(0.44)


func set_badge(key: String) -> void:
	mark = key
	badge = null
	Paintings.bind_art(self, "crests/" + key, func(tex: Texture2D) -> void:
		badge = tex
		queue_redraw()
	)


func _compress(down: bool) -> void:
	if _press_motion:
		_press_motion.kill()
	if Settings.get_val("reduce_motion"):
		scale = Vector2.ONE
		return
	pivot_offset = size * 0.5
	_press_motion = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_press_motion.tween_property(self, "scale", Vector2.ONE * (0.957 if down else 1.0),
		(0.065 if down else 0.135) * Settings.get_anim_scale())


func _highlight() -> void:
	var target := 1.0 if has_focus(true) or is_hovered() else 0.0
	if _hover_motion:
		_hover_motion.kill()
	if Settings.get_val("reduce_motion"):
		_hot = target
	else:
		_hover_motion = create_tween()
		_hover_motion.tween_property(self, "_hot", target, 0.13 * Settings.get_anim_scale()).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	var tint := accent(hall_skin)
	var lit := 0.0 if disabled else _hot
	var hot := tint.lerp(Color.WHITE, lit * 0.7)
	var light := (0.82 if is_pressed() else 1.0) + lit * 0.17
	var gain := Color(light, light, light)
	match kind:
		Kind.FILL: _primary(gain)
		Kind.PLATE: _secondary(gain)
		Kind.DOCK, Kind.THEME, Kind.VIEW: _navigation(hot, lit)
		Kind.TOOL, Kind.LINK: _utility(hot, lit)
	if has_focus(true):
		_line([6, size.y - 22, 6, size.y - 7, 22, size.y - 7], PAPER, 4)
		_line([size.x - 22, 7, size.x - 6, 7, size.x - 6, 22], PAPER, 4)


func _text(at: Vector2, points: int, ink: Color) -> void:
	var font := get_theme_font("font")
	var extent := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, points)
	var offset := Vector2(-extent.x * 0.5, (font.get_ascent(points) - font.get_descent(points)) * 0.5)
	var origin := (at + offset).round()
	draw_string_outline(font, origin, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, points, 5, Color("030919bb"))
	draw_string(font, origin, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, points, ink)


func _primary(gain: Color) -> void:
	var at := size * Vector2(0.58, 0.5)
	if FRAMES.has(hall_skin):
		var frame: Rect2 = FRAMES[hall_skin]
		var src := Rect2(frame.position * PRIMARY.get_size() / 1254.0, frame.size * PRIMARY.get_size() / 1254.0)
		var extent := Vector2(size.x * 1.035, minf(size.y + 6, size.x * 0.29))
		draw_texture_rect_region(PRIMARY, Rect2((size - extent) * 0.5, extent), src, gain)
		at.y += extent.y * (0.074 if hall_skin == "ronia" else 0.024)
	elif hall_skin == "samsara" or hall_skin == "tiankui":
		var h := minf(size.y + 10, size.x * 0.333)
		draw_texture_rect(SAKA if hall_skin == "samsara" else SORTIE, Rect2(0, (size.y - h) * 0.5, size.x, h), false, gain)
		at.x = size.x * 0.603
	else:
		_plate(Rect2(24, (size.y - 99) * 0.5, size.x - 24, 99), gain)
		var edge := minf(size.y + 12, 133.0)
		if badge:
			draw_texture_rect(badge, Rect2(Vector2(67, at.y) - Vector2.ONE * edge * 0.5, Vector2.ONE * edge), false, gain)
		else:
			_icon(Vector2(67, at.y), edge * 0.82, "practice", Color.WHITE)
	if _streak > 0.0 and _streak < 1.0 and not Settings.get_val("reduce_motion"):
		var glint := Vector2(size.x * lerpf(0.35, 0.81, _streak), at.y + 23)
		var power := sin(PI * _streak)
		var tint := Color(PAPER, power * 0.89)
		draw_line(glint - Vector2(23, 0), glint + Vector2(23, 0), tint, 2.1, true)
		draw_line(glint - Vector2(0, 8), glint + Vector2(0, 8), tint, 2.7, true)
	_text(at, 41, PAPER)


func _plate(area: Rect2, gain: Color) -> void:
	var source := PLAQUE.get_size()
	draw_texture_rect_region(PLAQUE, area,
		Rect2(0, source.y * 0.231, source.x, source.y * 0.508), gain)
	# Tinge only the enamel. Keep the gold rims and stones their original colour.
	var tone := enamel(hall_skin) * gain
	var span := Rect2(area.position + area.size * Vector2(0.096, 0.135), area.size * Vector2(0.808, 0.73))
	_wash(span, Color(tone, 0.9))


func _secondary(gain: Color) -> void:
	var h := minf(92.0, size.y - 2.0)
	_plate(Rect2(0, (size.y - h) * 0.5, size.x, h), gain)
	if size.x < 250.0:
		_icon(size * Vector2(0.207, 0.5), 40.0, mark, accent(hall_skin) * gain)
		_text(size * Vector2(0.605, 0.5), 27, PAPER)
		return
	_icon(size * Vector2(0.285, 0.5), 65.0, mark, gain)
	_text(size * Vector2(0.605, 0.5), 32, PAPER)


# Horizontal fade keeps utility buttons from forming a wall of opaque boxes.
func _wash(area: Rect2, ink: Color) -> void:
	var left := area.position
	var right := Vector2(area.end.x, area.position.y)
	var height := Vector2(0, area.size.y)
	var step := Vector2(area.size.x * 0.24, 0)
	var clear := Color(ink, 0)
	draw_polygon(PackedVector2Array([left, left + step, left + step + height, left + height]),
		PackedColorArray([clear, ink, ink, clear]))
	draw_rect(Rect2(left + step, area.size - 2 * step), ink)
	draw_polygon(PackedVector2Array([right - step, right, right + height, right - step + height]),
		PackedColorArray([ink, clear, clear, ink]))


func _navigation(hot: Color, lit: float) -> void:
	var theme_link := kind == Kind.THEME
	var quiet := kind == Kind.VIEW
	var font := get_theme_font("font")
	var height := 30 if quiet else 34
	var side := 0.0 if mark.is_empty() else (36.0 if quiet else (87.0 if theme_link else 82.0))
	var gap := 0.0 if side == 0 else (10.0 if quiet else 12.0)
	var advance := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, height).x
	if advance + side + gap + 10 > size.x:
		height = 26
		advance = font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, height).x
	var start := (size.x - advance - side - gap - (33 if theme_link else 0)) * 0.5
	var y := size.y * 0.5
	var opacity := (0.16 if selected else (0.07 if theme_link else 0.0)) + lit * (0.27 if is_pressed() else 0.13)
	if opacity > 0.001:
		_wash(Rect2(0, y - 0.36 * size.y, size.x, 0.72 * size.y), Color(hot, opacity))
	if quiet or lit > 0.0:
		var rail := y + minf(41, size.y * 0.44) if quiet else size.y - 15
		var shine := 0.92 if selected else (0.47 + lit * 0.43 if quiet else lit)
		_wash(Rect2(8, rail, size.x - 16, 2.6), Color(hot, shine))
		if selected:
			_diamond(Vector2(size.x * 0.5, rail), 6, PAPER)
	if theme_link:
		if badge:
			draw_texture_rect(badge, Rect2(Vector2(start, y - side * 0.5), Vector2.ONE * side), false)
		var x := start + advance + side + gap + 21
		_line([x - 9, y + 4, x, y - 5, x + 9, y + 4], hot, 3.5)
	elif side > 0:
		var lift := 0.0 if Settings.get_val("reduce_motion") else lit * 4.0
		_icon(Vector2(start + side * 0.5, y - lift), side, mark, hot)
	var ink := hot if quiet or theme_link else Color("f8f1e5")
	_text(Vector2(start + side + gap + advance * 0.5, y), height, ink)


func _utility(hot: Color, lit: float) -> void:
	var y := size.y * 0.5
	var tone := enamel(hall_skin)
	var bare := kind == Kind.LINK
	if lit > 0.0 or hall_skin == "":
		_wash(Rect2(0, y - 36, size.x, 72), Color(tone.lerp(hot, lit * 0.24), 0.84))
	if bare:
		_icon(size * 0.5, 46, mark, hot)
		return
	var side := 53.0 if ICON_INDEX.has(mark) else 41.0
	var points := 26 if mark == "collection" else 28
	var width := get_theme_font("font").get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	if width + side + 12 > size.x:
		points = 23
		width = get_theme_font("font").get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	_icon(Vector2((size.x - width - 10) * 0.5, y), side, mark, hot)
	_text(Vector2((size.x + side + 10) * 0.5, y), points, PAPER)
	if lit > 0.01 or hall_skin == "":
		_wash(Rect2(2, y + 33, size.x - 4, 2.0), Color(hot, 0.6 + lit * 0.4))


func _diamond(at: Vector2, radius: float, ink: Color) -> void:
	draw_colored_polygon(PackedVector2Array([at + Vector2.UP * radius, at + Vector2.RIGHT * radius,
		at + Vector2.DOWN * radius, at + Vector2.LEFT * radius]), ink)


func _line(data: Array, c: Color, thickness: float = 2.7) -> void:
	var pts := PackedVector2Array()
	for i in range(0, data.size(), 2):
		pts.append(Vector2(data[i], data[i + 1]))
	draw_polyline(pts, c, thickness, true)


func _icon(at: Vector2, extent: float, key: String, ink: Color) -> void:
	if ICON_INDEX.has(key):
		var index: int = ICON_INDEX[key]
		var tile := ICONS.get_size() / 3.0
		var cell := Vector2(index % 3, floorf(index / 3.0))
		var gain := 0.82 if is_pressed() else 1.0 + _hot * 0.16
		draw_texture_rect_region(ICONS, Rect2((at - Vector2.ONE * extent * 0.5).round(), Vector2.ONE * extent),
			Rect2(cell * tile, tile), Color(gain, gain, gain))
		return
	draw_set_transform(at - Vector2.ONE * extent * 0.5, 0, Vector2.ONE * extent / 48.0)
	match key:
		"book":
			_line([24,39,14,34,3,34,3,9,14,9,24,14,34,9,45,9,45,34,34,34,24,39,24,14], ink)
			_line([9,17,14,17,19,20], ink, 2)
			_line([9,24,14,24,19,27], ink, 2)
			_diamond(Vector2(34,22), 5, ink)
		"view":
			_line([4,16,4,6,15,6], ink)
			_line([33,6,44,6,44,16], ink)
			_line([4,32,4,42,15,42], ink)
			_line([44,32,44,42,33,42], ink)
			_diamond(Vector2(24,24), 5, ink)
		"return":
			_line([21,8,5,24,21,40], ink, 3.5)
			_line([6,24,42,24], ink, 3.5)
		"next":
			_line([6,7,31,24,6,41,6,7], ink, 3.5)
			_line([39,7,39,41], ink, 4)
		"pause":
			_line([15,6,15,42], ink, 6)
			_line([33,6,33,42], ink, 6)
		"resume":
			draw_colored_polygon(PackedVector2Array([Vector2(11,5), Vector2(41,24), Vector2(11,43)]), ink)
		"scene":
			_line([3,39,18,12,33,39,3,39], ink)
			_line([25,24,32,17,45,39,31,39], ink)
			draw_circle(Vector2(33,9), 4, ink, true, -1, true)
		"portrait":
			draw_arc(Vector2(24,16), 10, 0, TAU, 40, ink, 3, true)
			_line([10,29,5,35,5,42,43,42,43,35,38,29], ink)
		"party":
			draw_arc(Vector2(17,16), 8, 0, TAU, 32, ink, 3, true)
			draw_arc(Vector2(33,14), 7, -2.0, 1.88, 28, ink, 3, true)
			_line([3,41,3,36,7,30,17,28,27,30,31,36,31,41,3,41], ink, 3)
			_line([31,25,39,27,45,34,45,39,37,39], ink, 3)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
