extends RefCounted
## Project reconstruction of three clear storage cases. The panorama is one
## continuous painting. The thirds are projected from a common 3D basis.
const TINT := [Color("175879"), Color("82542a"), Color("294e47")]

static func _quad(canvas: Control, r: Rect2, a: Color, b: Color, up: bool = false) -> void:
	var p := r.position
	var x := Vector2(r.size.x, 0.0)
	var y := Vector2(0.0, r.size.y)
	canvas.draw_polygon(PackedVector2Array([p, p + x, r.end, p + y]),
		PackedColorArray([a, a, b, b]) if up else PackedColorArray([a, b, b, a]))

static func _rim(canvas: Control, rect: Rect2, delta: float, light: Color, dark: Color) -> void:
	canvas.draw_rect(rect, dark, false, 2.0 * delta, true)
	canvas.draw_line(rect.position, rect.position + Vector2(rect.size.x, 0), light, 1.8 * delta, true)
	canvas.draw_line(rect.position, rect.position + Vector2(0, rect.size.y), light, 1.8 * delta, true)

static func draw(canvas: Control, art: Texture2D, pose: Vector2, spread: float, export_image: bool) -> void:
	var t := 1.0 - spread
	var image := art.get_size()
	var w := image.x / 3.0
	var h := image.y
	var edge := h * 0.023 * t
	var width := w + 2.0 * edge
	var height := h + 2.0 * edge
	var depth := h * 0.234 * t
	var gap := w * 0.113 * t
	var yaw := pose.x * 0.52 * t
	var pitch := pose.y * 0.57 * t
	var x := Vector2(cos(yaw), sin(yaw) * sin(pitch))
	var y := Vector2(0, cos(pitch))
	var z := Vector2(sin(yaw), -cos(yaw) * sin(pitch))
	var total := 3.0 * width + 2.0 * gap
	var bounds := x * total + y * height + z.abs() * depth
	var zoom := minf(canvas.size.x / bounds.x, canvas.size.y / bounds.y) * (1.0 - (0.032 if export_image else 0.064) * t)
	x *= zoom
	y *= zoom
	z *= zoom
	var origin := (canvas.size - x * total - y * height - z * depth) * 0.5
	var gloss := Color(0.93, 0.99, 1, 0.85 * t)
	var dark := Color(0.06, 0.13, 0.18, 0.82 * t)
	# Work from the far right to the closest left box. Adjacent case sides
	# may overlap on an oblique view, but must never cover the nearer face.
	for i in range(2, -1, -1):
		var p := origin + x * (width + gap) * i
		var glass: Color = TINT[i]
		var sheen := glass.lightened(0.74)
		if depth > 0.4 and pitch > 0.002:
			canvas.draw_set_transform_matrix(Transform2D(x, -z, p + z * depth))
			_quad(canvas, Rect2(0, 0, width, depth), sheen, glass, true)
			_rim(canvas, Rect2(1, 1, width - 2, depth - 2), t, gloss, dark)
			canvas.draw_line(Vector2(0, depth * 0.62), Vector2(width, depth * 0.62), dark, 4.0, true)
			canvas.draw_line(Vector2(0, depth * 0.62 + 4), Vector2(width, depth * 0.62 + 4), gloss, 1.8, true)
			_quad(canvas, Rect2(width * 0.4, depth * 0.54, width * 0.2, depth * 0.18), sheen, glass.darkened(0.36), true)
		if depth > 0.4 and yaw > 0.002:
			canvas.draw_set_transform_matrix(Transform2D(z, y, p + x * width))
			_quad(canvas, Rect2(0, 0, depth, height), glass.darkened(0.32), glass.lightened(0.28))
			_rim(canvas, Rect2(1, 1, depth - 2, height - 2), t, gloss, dark)
			canvas.draw_line(Vector2(depth * 0.38, 0), Vector2(depth * 0.38, height), dark, 4.0, true)
			canvas.draw_line(Vector2(depth * 0.38 + 3, 0), Vector2(depth * 0.38 + 3, height), gloss, 2.0, true)
			_quad(canvas, Rect2(0, 0, depth, 0.43 * height), Color(sheen, 0.44), Color(sheen, 0.0), true)
		canvas.draw_set_transform_matrix(Transform2D(x, y, p))
		var cover := Rect2(0, 0, width, height)
		var inset := Rect2(edge, edge, w, h)
		_quad(canvas, cover, sheen, glass.darkened(0.58), true)
		canvas.draw_texture_rect_region(art, inset, Rect2(i * w, 0, w, h))
		if edge > 0.3:
			_rim(canvas, cover.grow(-2), t, gloss, dark)
			_rim(canvas, inset, t, dark, gloss)
			_quad(canvas, Rect2(edge, edge, w * 0.055, h), Color(gloss, 0.22 * t), Color(gloss, 0.0))
			var stroke := h * 0.009
			for j in 3:
				var grip := Vector2(width * 0.41, height - edge * (0.27 + j * 0.23))
				canvas.draw_line(grip, grip + Vector2(width * 0.18, 0), gloss, stroke * 0.24 * t, true)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)
