class_name PackOpener
extends ColorRect

const UIThemeRef := preload("res://core/UITheme.gd")
const CardDatabaseRef := preload("res://data/cards/CardDatabase.gd")
const ScanArtRef := preload("res://scenes/ScanArt.gd")
const IllustrationRef := preload("res://scenes/Illustration.gd")
const PrintShowcaseRef := preload("res://scenes/PrintShowcase.gd")
const AlbumBrowserRef := preload("res://scenes/AlbumBrowser.gd")
const RevealCard := preload("res://scenes/PackRevealCard.gd")
const Deal := preload("res://scenes/PackDeal.gd")
const ContentsRef := preload("res://scenes/PackContents.gd")
const SafeFrameRef := preload("res://scenes/SafeFrame.gd")
const GameSettingsRef := preload("res://core/GameSettings.gd")
const TouchChoices := preload("res://scenes/TouchChoices.gd")
const Motion := preload("res://scenes/ScreenMotion.gd")
const CARD_BACK := preload("res://assets/ui/back.png")

# 供页面、测试与独立图录使用。保留原有公共目录接口。
const Catalog := preload("res://scenes/PackCatalog.gd")
const PACK_CATALOG: Array[Dictionary] = Catalog.PACK_CATALOG


# 独立包装供图录和商品陈列调用。传入原图可跳过运行时压缩图加载。
# 推荐 1200 × 2000。无关窗口大小，无动画、存档读取或抽卡副作用。
static func create_package(series: String, artwork: Texture2D = null) -> Control:
	var key := series.strip_edges().to_lower()
	for pack: Dictionary in PACK_CATALOG:
		if key != str(pack.id).to_lower() and key != str(pack.art).get_file() and not (pack.mode == "series" and key == str(pack.code).to_lower()):
			continue
		var package := BoosterFoil.new()
		package.name = "Package_" + str(pack.art).get_file()
		package.pack_info = pack
		package.cover_tex = artwork
		package.mouse_filter = MOUSE_FILTER_IGNORE
		return package
	return null


# 封绘与材质分层，静止时保留绘制命令。只在换图、扫光、拆封和缩放时重绘。
class BoosterFoil extends Control:
	signal cover_ready

	const RATIO := 0.60
	# 正面宽高中的题字中心、印字倍率。按封绘键选择，预组分册也按自己的构图排版。
	const UPPER_RIGHT := Vector3(0.748, 0.087, 0.665)
	const UPPER_LEFT := Vector3(0.252, 0.087, 0.665)
	const HIGH_CENTER := Vector3(0.5, 0.089, 0.685)
	const BRAND_LAYOUT := {
		"packs/m1": UPPER_LEFT, "packs/m2": Vector3(0.754, 0.081, 0.618),
		"packs/m4": Vector3(0.776, 0.083, 0.61),
		"packs/m5": HIGH_CENTER, "packs/m7": HIGH_CENTER,
		"packs/m8": Vector3(0.776, 0.083, 0.61),
		"packs/m9": UPPER_RIGHT, "packs/m10": Vector3(0.776, 0.083, 0.61),
		"packs/m11": Vector3(0.786, 0.081, 0.56),
		"packs/m12": HIGH_CENTER, "packs/m13": HIGH_CENTER,
		"packs/m14": Vector3(0.232, 0.082, 0.60), "packs/g1": UPPER_RIGHT, "packs/g2": UPPER_LEFT,
		"packs/p1": HIGH_CENTER, "packs/p3": HIGH_CENTER,
		"packs/s2": UPPER_LEFT, "packs/s3": UPPER_LEFT, "packs/s5": HIGH_CENTER,
		"packs/s6": UPPER_LEFT, "packs/s7": Vector3(0.59, 0.092, 0.67),
		"packs/s8": UPPER_LEFT, "packs/s9": HIGH_CENTER,
		"packs/s11": Vector3(0.389, 0.096, 0.70),
		"packs/s12": Vector3(0.589, 0.09, 0.66), "packs/s13": UPPER_LEFT,
		"packs/sa": HIGH_CENTER, "packs/as": Vector3(0.653, 0.082, 0.63),
		"packs/df": HIGH_CENTER, "packs/fh": HIGH_CENTER,
		"packs/qx": Vector3(0.793, 0.079, 0.54),
		"packs/mr": UPPER_RIGHT, "packs/gt": UPPER_RIGHT, "packs/st": HIGH_CENTER,
		"packs/st2": UPPER_LEFT,
		"packs/phantom": Vector3(0.743, 0.084, 0.65), "packs/fable": HIGH_CENTER,
		"packs/s7_fire": UPPER_LEFT, "packs/s7_water": UPPER_LEFT,
		"packs/s7_dark": UPPER_LEFT,
	}
	# 画面两侧都有盔角、冠羽等细节时，预留一段同色铝膜。只从下方裁去等量余景。
	const TOP_INSET := {
		"packs/m5": 0.078, "packs/m7": 0.056, "packs/m12": 0.13, "packs/m13": 0.084,
		"packs/p1": 0.103, "packs/s3": 0.084, "packs/s5": 0.084, "packs/fh": 0.099, "packs/st": 0.113,
	}
	var pack_info: Dictionary
	var cover_tex: Texture2D
	var interactive_tear := false
	var tear_progress := 0.0:
		set(value):
			tear_progress = value
			queue_redraw()
	var _shine := 0.0:
		set(value):
			_shine = value
			queue_redraw()
	var _sweep: Tween

	func _ready() -> void:
		if not cover_tex:
			IllustrationRef.bind_art(self, str(pack_info.art), _set_cover)

	func _set_cover(tex: Texture2D) -> void:
		cover_tex = tex
		queue_redraw()
		cover_ready.emit()

	func shimmer() -> void:
		if GameSettingsRef.get_val("reduce_motion", false) or (_sweep and _sweep.is_running()):
			return
		_sweep = Motion.tween(self)
		_sweep.tween_property(self, "_shine", 1.0, 0.65).from(0.0)

	static func source_region(source: Vector2, target: Vector2, align_top: bool = false) -> Rect2:
		var crop := target * minf(source.x / target.x, source.y / target.y)
		var offset := (source - crop) * 0.5
		if align_top:
			offset.y = 0.0
		return Rect2(offset, crop)

	func _draw() -> void:
		if size.x < 4.0 or size.y < 4.0:
			return
		var box := bool(pack_info.get("box", false))
		var top: Color = pack_info.foil_top
		var bot: Color = pack_info.foil_bot
		var accent: Color = pack_info.accent
		var front := Rect2(0, size.y * 0.05, size.x, size.y * 0.9)
		if box:
			front.size.x *= 0.907
			front.size.y *= 0.983
			_draw_box(front, top, bot, accent)
		draw_rect(front, bot)
		var art_rect := front
		var inset: float = TOP_INSET.get(pack_info.art, 0.0)
		var wash_color := top
		if inset > 0.0:
			wash_color = top.lerp(bot, 0.35)
			_fade(Rect2(front.position, front.size * Vector2(1, inset)), top, wash_color)
			art_rect.position.y += front.size.y * inset
			art_rect.size.y -= front.size.y * inset
		if cover_tex:
			var region := source_region(cover_tex.get_size(), art_rect.size, inset > 0.0)
			draw_texture_rect_region(cover_tex, art_rect, region)
		else:
			_fade(front, top, bot)
			_text(front, str(pack_info.code), 0.54, 0.24, accent)
		var high_subject := BRAND_LAYOUT.has(pack_info.art)
		var wash_depth := 0.18 if high_subject else 0.27
		var opacity := 0.48 if high_subject else 0.98
		if inset > 0.0:
			wash_depth = 0.095
			opacity = 1.0
		_fade(Rect2(art_rect.position, front.size * Vector2(1, wash_depth)), Color(wash_color, opacity), Color(wash_color, 0))
		var lower := 0.776 if pack_info.art in ["packs/g1", "packs/s12", "packs/m9", "packs/m11", "packs/m13"] else 0.66
		_fade(Rect2(front.position + front.size * Vector2(0, lower), front.size * Vector2(1, 1 - lower)), Color(bot, 0), Color(bot, 0.98))
		if box:
			_draw_frame(front, accent)
		else:
			_draw_folds(front)
		_draw_print(front, accent, box)
		if _shine > 0.0 and _shine < 1.0:
			_draw_shine(front)
		if not box:
			var seam := size.y * 0.05
			_draw_top_seal(seam, top, accent)
			_draw_crimp(Rect2(0, size.y - seam, size.x, seam), bot, accent, false)
		if interactive_tear and tear_progress < 0.95:
			var y := front.position.y * 1.30
			var line := maxf(1.2, front.size.x * 0.0035)
			draw_dashed_line(Vector2(front.size.x * 0.03, y), Vector2(front.size.x * 0.97, y), Color("fff1c6"), line, size.x * 0.022)
			draw_line(Vector2(0, y), Vector2(front.size.x * tear_progress, y), Color("180e10"), line * 1.5)

	func _draw_brand(r: Rect2) -> void:
		var w := r.size.x
		var center := r.position + r.size * Vector2(0.5, 0.103)
		var gold := Color("ffe4a0")
		var stroke := maxf(1.0, w * 0.004)
		# 标识外圈与轴心独立，避免把新图案误认作卡面的法力符号。
		draw_circle(center, w * 0.125, Color("12101b9a"))
		for radius: float in [0.109, 0.124]:
			draw_arc(center, w * radius, 0, TAU, 48, Color(gold, 0.85), stroke, true)
		for i in range(12):
			var angle := float(i) * PI / 6.0
			var dir := Vector2.from_angle(angle)
			var point := center + dir * w * 0.115
			var ray := dir * w * (0.032 if i % 3 == 0 else 0.016)
			var cross := dir.orthogonal() * w * 0.009
			draw_colored_polygon(PackedVector2Array([point - ray, point - cross, point + ray, point + cross]), gold)
		_text(r, "永恒之轮", 0.133, 0.146, Color("fff4cb"), UIThemeRef.title_font())

	func _draw_print(r: Rect2, accent: Color, box: bool) -> void:
		var w := r.size.x
		var h := r.size.y
		var layout: Vector3 = BRAND_LAYOUT.get(pack_info.art, Vector3(0.5, 0.098, 0.84))
		var brand_scale := layout.z
		var brand_center := Vector2(layout.x, layout.y)
		var origin := r.position + r.size * (brand_center - Vector2(0.5, 0.103) * brand_scale)
		_draw_brand(Rect2(origin, r.size * brand_scale))
		# 编号与系列名分排。小货架仍以系列名为主，底印标明项目模拟类型。
		var tag := str(pack_info.code)
		# 下方的扶地手、茶点和书本也是实卡识别线索，留出独立的编号空间。
		var code_rect := r
		var label_rect := r
		var label_base := 0.922
		if pack_info.art in ["packs/m1", "packs/g1", "packs/st", "packs/st2", "packs/fable"]:
			code_rect.position.x += w * 0.555
			code_rect.size.x = w * 0.42
			if pack_info.art == "packs/g1":
				code_rect.position += Vector2(-w * 0.042, h * 0.045)
				label_rect.position.x += w * 0.385
				label_rect.size.x = w * 0.615
				label_base = 0.942
		elif pack_info.art == "packs/m9":
			# Both luminous cuffs are on the lower left.
			code_rect.position.x += w * 0.28
			code_rect.size.x = w * 0.71
			label_rect = code_rect
			label_base = 0.917
		elif pack_info.art == "packs/s12":
			code_rect.size.x = w * 0.365
			label_rect.position.x += w * 0.12
			label_rect.size.x = w * 0.76
			label_base = 0.945
		elif pack_info.art not in ["packs/m7", "packs/s4", "packs/as"]:
			_draw_number_lines(r, accent, tag.length())
		_text(code_rect, tag, 0.811, 0.087 * w / code_rect.size.x, accent.lightened(0.28))
		_text(label_rect, str(pack_info.label), label_base, 0.165, Color("fff3ce"))
		if w > 310.0:
			var edition := "项目画题  ·  新绘" if str(pack_info.group).contains("项目画题") else "项目封绘"
			if box:
				var kind := "起始包" if str(pack_info.group).begins_with("起始包") else "预组系列"
				edition = kind + ("  ·  项目封绘" if pack_info.get("preview_only", false) else "  ·  项目混抽")
			_text(r, edition, 0.979, 0.031, accent.lightened(0.22), null, false)

	func _draw_number_lines(r: Rect2, accent: Color, length: int) -> void:
		var w := r.size.x
		var y := r.position.y + r.size.y * 0.789
		var gap := maxf(0.135, float(length) * 0.036)
		for sign_dir: float in [-1.0, 1.0]:
			var edge := Vector2(w * (0.5 + sign_dir * gap), y)
			var outer := edge + Vector2(sign_dir * w * 0.245, 0.0)
			draw_line(edge, outer, Color(accent, 0.95), maxf(1.0, w * 0.004), true)
			var dx := Vector2(w * 0.019, 0)
			var dy := Vector2(0, w * 0.012)
			draw_colored_polygon(PackedVector2Array([edge - dx, edge - dy, edge + dx, edge + dy]), accent)

	func _text(r: Rect2, content: String, baseline: float, factor: float, ink: Color, font: Font = null, bevel: bool = true) -> void:
		if not font:
			font = UIThemeRef._get_font()
		var fs := maxi(1, roundi(r.size.x * factor))
		var width := font.get_string_size(content, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if width > r.size.x * 0.86:
			fs = maxi(1, floori(fs * r.size.x * 0.86 / width))
		var pos := r.position + Vector2(0, r.size.y * baseline)
		var rim := maxi(1, roundi(fs * 0.12))
		if bevel:
			var shade := pos + Vector2(0, rim * 0.6)
			draw_string_outline(font, shade, content, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, rim + 1, Color("110b17"))
			draw_string_outline(font, pos, content, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, rim, Color("87562b"))
			draw_string_outline(font, pos, content, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, maxi(1, rim / 2), Color("2c1e19"))
		draw_string(font, pos, content, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, ink)

	func _fade(r: Rect2, first: Color, last: Color, across: bool = false) -> void:
		var points := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
		draw_polygon(points, PackedColorArray([first, last, last, first]) if across else PackedColorArray([first, first, last, last]))

	func _draw_folds(r: Rect2) -> void:
		var w := r.size.x
		# 窄折边与压合处的浅折痕随包装大小等比绘制。
		for left: bool in [true, false]:
			var sign_x := 1.0 if left else -1.0
			var x := r.position.x if left else r.end.x
			_fade(Rect2(x, r.position.y, w * 0.085 * sign_x, r.size.y), Color(0, 0, 0, 0.65), Color.TRANSPARENT, true)
			_fade(Rect2(x + w * 0.012 * sign_x, r.position.y, w * 0.027 * sign_x, r.size.y), Color(1, 1, 1, 0.38), Color(1, 1, 1, 0), true)
			_fade(Rect2(x + w * 0.034 * sign_x, r.position.y, w * 0.014 * sign_x, r.size.y), Color(0, 0, 0, 0.22), Color.TRANSPARENT, true)
			for dir: float in [-1.0, 1.0]:
				var end := r.end.y if dir < 0 else r.position.y
				var tip := Vector2(x + sign_x * w * 0.021, end + dir * w * 0.355)
				for i in 4:
					var a := Vector2(x + sign_x * w * (0.02 + float(i) * 0.057), end)
					var b := a + Vector2(w * sign_x * 0.026, 0)
					var p := tip.lerp(a, 0.08 + i * 0.15)
					var c := Color(1, 1, 1, 0.21) if i % 2 == 0 else Color(0, 0, 0, 0.26)
					draw_polygon(PackedVector2Array([a, b, p]), PackedColorArray([Color(c, 0), c, Color(c, 0)]))
		_fade(Rect2(w * 0.738, r.position.y, w * 0.105, r.size.y), Color(1, 1, 1, 0), Color(1, 1, 1, 0.09), true)
		_fade(Rect2(w * 0.843, r.position.y, w * 0.065, r.size.y), Color(1, 1, 1, 0.09), Color(1, 1, 1, 0), true)

	func _draw_shine(r: Rect2) -> void:
		var start := Vector2(r.size.x * lerpf(-0.3, 1.5, _shine), r.position.y)
		var width := Vector2(r.size.x * 0.21, 0)
		var slope := Vector2(-0.44 * r.size.x, r.size.y)
		var band := PackedVector2Array([start, start + width, start + width + slope, start + slope])
		var bounds := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
		for poly: PackedVector2Array in Geometry2D.intersect_polygons(bounds, band):
			if poly.size() >= 3:
				draw_colored_polygon(poly, Color(1, 1, 1, 0.14))

	func _draw_top_seal(seam: float, base: Color, accent: Color) -> void:
		# Only the part behind the tear lifts. The remaining foil stays attached.
		var cut := minf(1.0, tear_progress) * size.x
		var detached := smoothstep(1.0, 1.2, tear_progress)
		if size.x - cut > 0.5:
			_draw_crimp(Rect2(cut, 0, size.x - cut, seam), base, accent, true)
		if cut > 0.5 and detached < 1.0:
			var hinge := Vector2(cut + detached * size.x * 0.08, seam * (1.0 - detached))
			draw_set_transform(hinge, 0.055, Vector2(1, (1.0 - detached) * (1.0 - 0.42 * cut / size.x)))
			_draw_crimp(Rect2(-cut, -seam, cut, seam), base.lightened(0.12), accent, true)
			draw_set_transform(Vector2.ZERO)

	func _draw_crimp(r: Rect2, base: Color, accent: Color, upper: bool) -> void:
		var metal := base.lerp(accent, 0.32)
		var d := -1.0 if upper else 1.0
		var seam := r.end.y if upper else r.position.y
		var edge := seam + d * r.size.y * 0.875
		var tip := seam + d * r.size.y
		var stripe := Rect2(r.position.x, seam, r.size.x, edge - seam)
		_fade(stripe, base.darkened(0.45), metal.lightened(0.18))
		var count := maxi(1, roundi((56 if size.x >= 540.0 else 36) * r.size.x / size.x))
		var stride := r.size.x / float(count)
		for i in count:
			var x := r.position.x + stride * i
			var hi := Color(1, 1, 1, 0.35)
			var lo := Color(0, 0, 0, 0.32)
			_fade(Rect2(x, seam, stride * 0.55, edge - seam), lo, hi, true)
			_fade(Rect2(x + stride * 0.55, seam, stride * 0.45, edge - seam), hi, lo, true)
			draw_polygon(PackedVector2Array([Vector2(x, edge), Vector2(x + stride * 0.55, tip), Vector2(x + stride, edge)]), PackedColorArray([metal, metal.lightened(0.48), metal.darkened(0.43)]))
		for pos: float in [0.035, 0.165, 0.72]:
			var at := seam + d * r.size.y * pos
			var line := maxf(0.8, r.size.x * 0.002)
			draw_line(Vector2(r.position.x, at), Vector2(r.end.x, at), Color(accent, 0.85), line)
			draw_line(Vector2(r.position.x, at + line), Vector2(r.end.x, at + line), Color(0, 0, 0, 0.54), line)

	func _draw_box(front: Rect2, top: Color, bot: Color, accent: Color) -> void:
		# 盒盖、书脊与正面独立。抽取时掀开纸盖，不绘齿形铝封。
		var a := front.position
		var b := Vector2(front.end.x, a.y)
		var c := front.end
		var side := Vector2(size.x - front.size.x, -size.y * 0.044)
		draw_polygon(PackedVector2Array([b, b + side, c + side, c]), PackedColorArray([top, top.darkened(0.53), bot.darkened(0.25), bot]))
		var opening := side + Vector2(0, -size.y * tear_progress * 0.17)
		draw_polygon(PackedVector2Array([a, b, b + opening, a + opening]), PackedColorArray([top, top, top.lightened(0.36), top.lightened(0.65)]))
		var line := maxf(1.0, size.x * 0.0025)
		draw_line(b, c, Color(accent, 0.83), line * 2.0)
		draw_line(b + side, c + side, Color(accent, 0.48), line)
		for f: float in [0.07, 0.08, 0.91, 0.92]:
			var at := b.lerp(c, f)
			draw_line(at, at + side, Color(accent, 0.65), line)
		var label := "永恒之轮   ·   %s   %s" % [pack_info.code, pack_info.label]
		draw_set_transform((b + c + side) * 0.5, PI * 0.5)
		draw_string(UIThemeRef._get_font(), Vector2(-front.size.y * 0.35, size.x * 0.018), label, HORIZONTAL_ALIGNMENT_CENTER, front.size.y * 0.70, roundi(size.x * 0.045), accent)
		draw_set_transform(Vector2.ZERO)

	func _draw_frame(r: Rect2, accent: Color) -> void:
		var line := maxf(0.8, r.size.x * 0.002)
		draw_rect(r.grow(-r.size.x * 0.012), Color(accent, 0.83), false, line * 1.7)
		draw_rect(r.grow(-r.size.x * 0.02), Color(accent, 0.47), false, line)
		_fade(Rect2(r.position, r.size * Vector2(1, 0.016)), Color(1, 1, 1, 0.21), Color(1, 1, 1, 0))


class CoverViewer extends ColorRect:
	const MAX_ZOOM := 3.5
	var source: Button
	var _pane := Control.new()
	var _image := TextureRect.new()
	var _zoom := 1.0
	var _zoom_button := Button.new()
	var _ratio := Label.new()
	var _fingers: Dictionary[int, Vector2] = {}
	var _origin: Vector2
	var _moved := false

	func display(texture: Texture2D, origin: Button) -> void:
		source = origin
		name = "CoverViewer"
		color = Color("060a12")
		z_index = 120
		set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		var frame := SafeFrameRef.new()
		add_child(frame)
		_pane.name = "ArtSurface"
		_pane.clip_contents = true
		_pane.gui_input.connect(_handle_art)
		frame.add_child(_pane)
		_pane.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		_image.name = "Painting"
		_image.texture = texture
		_image.mouse_filter = MOUSE_FILTER_IGNORE
		_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_image.pivot_offset_ratio = Vector2(0.5, 0.5)
		_pane.add_child(_image)
		_image.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		_pane.resized.connect(_reset)
		var tools := VBoxContainer.new()
		tools.add_theme_constant_override("separation", 16)
		frame.add_child(tools)
		tools.position = Vector2(34, 24)
		var close := Button.new()
		close.name = "ReturnToPack"
		close.text = "返回卡包"
		close.pressed.connect(_close)
		_zoom_button.name = "ZoomCover"
		_zoom_button.pressed.connect(func() -> void: _toggle_at(_pane.size * 0.5))
		for control: Button in [close, _zoom_button]:
			control.custom_minimum_size = Vector2(222, maxf(100.0, origin.size.y))
			control.add_theme_font_size_override("font_size", 26)
			tools.add_child(control)
			for side: int in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
				control.set_focus_neighbor(side, ^".")
		close.focus_next = close.get_path_to(_zoom_button)
		close.focus_previous = close.focus_next
		_zoom_button.focus_next = _zoom_button.get_path_to(close)
		_zoom_button.focus_previous = _zoom_button.focus_next
		_ratio.add_theme_font_size_override("font_size", 23)
		_ratio.add_theme_color_override("font_shadow_color", Color.BLACK)
		_ratio.add_theme_color_override("font_outline_color", Color("060a12"))
		_ratio.add_theme_constant_override("outline_size", 6)
		_ratio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_ratio.mouse_filter = MOUSE_FILTER_IGNORE
		tools.add_child(_ratio)
		_reset()
		close.grab_focus()
		Motion.reveal(self)

	func _fit_size() -> Vector2:
		var native := _image.texture.get_size()
		var fit := _pane.size / native
		return native * minf(fit.x, fit.y)

	func _reset() -> void:
		_fingers.clear()
		_zoom_to(1.0, _pane.size * 0.5)

	func _pan_to(pos: Vector2) -> void:
		var bounds := ((_fit_size() * _zoom - _pane.size) * 0.5).max(Vector2.ZERO)
		_image.position = pos.clamp(-bounds, bounds)

	func _zoom_to(value: float, point: Vector2) -> void:
		var anchor := point - _pane.size * 0.5
		var prev := _zoom
		_zoom = clampf(value, 1.0, MAX_ZOOM)
		_image.scale = Vector2.ONE * _zoom
		_pan_to(anchor + (_image.position - anchor) * (_zoom / prev))
		_zoom_button.text = "还原全图" if _zoom > 1.0 else "放大画面"
		_ratio.text = "%d%%\n%s" % [roundi(_zoom * 100.0), "拖动查看细节" if _zoom > 1.0 else "滚轮或双指缩放"]
		_pane.mouse_default_cursor_shape = CURSOR_DRAG if _zoom > 1.0 else CURSOR_POINTING_HAND

	func _toggle_at(point: Vector2) -> void:
		if _zoom > 1.0:
			_reset()
		else:
			_zoom_to(2.0, point)

	func _input(ev: InputEvent) -> void:
		if not is_visible_in_tree() or not ev.is_pressed():
			return
		if ev.is_action_pressed(&"ui_cancel"):
			_close()
		elif ev.is_action_pressed(&"ui_page_up", true):
			_zoom_to(_zoom * 1.25, _pane.size * 0.5)
		elif ev.is_action_pressed(&"ui_page_down", true):
			_zoom_to(_zoom / 1.25, _pane.size * 0.5)
		elif _zoom > 1.0 and ev.is_action_pressed(&"ui_up", true):
			_pan_to(_image.position + Vector2.DOWN * 100)
		elif _zoom > 1.0 and ev.is_action_pressed(&"ui_down", true):
			_pan_to(_image.position + Vector2.UP * 100)
		elif _zoom > 1.0 and ev.is_action_pressed(&"ui_left", true):
			_pan_to(_image.position + Vector2.RIGHT * 100)
		elif _zoom > 1.0 and ev.is_action_pressed(&"ui_right", true):
			_pan_to(_image.position + Vector2.LEFT * 100)
		else:
			return
		get_viewport().set_input_as_handled()

	func _handle_art(ev: InputEvent) -> void:
		if ev.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if ev is InputEventScreenTouch:
			_pointer(ev.index, ev.position, ev.pressed, ev.canceled)
		elif ev is InputEventScreenDrag:
			_move(ev.index, ev.position)
		elif ev is InputEventMouseButton:
			if ev.button_index == MOUSE_BUTTON_LEFT:
				_pointer(-1, ev.position, ev.pressed, ev.canceled)
			elif ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
				_zoom_to(_zoom * (1.2 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.2), ev.position)
		elif ev is InputEventMouseMotion and _fingers.has(-1):
			_move(-1, ev.position)
		elif ev is InputEventMagnifyGesture:
			_zoom_to(_zoom * ev.factor, ev.position)
		else:
			return
		_pane.accept_event()

	func _pointer(index: int, point: Vector2, pressed: bool, canceled: bool) -> void:
		if pressed:
			if _fingers.size() >= 2:
				return
			_moved = not _fingers.is_empty()
			_origin = point
			_fingers[index] = point
		elif _fingers.erase(index) and _fingers.is_empty() and not canceled and not _moved and point.distance_to(_origin) < 14.0:
			var displayed := _fit_size() * _zoom
			if Rect2((_pane.size - displayed) * 0.5 + _image.position, displayed).has_point(point):
				_toggle_at(point)
			else:
				_close()

	func _move(index: int, point: Vector2) -> void:
		if not _fingers.has(index):
			return
		var previous: Vector2 = _fingers[index]
		_fingers[index] = point
		if _fingers.size() == 2:
			var keys := _fingers.keys()
			var other: Vector2 = _fingers[keys[0] if keys[1] == index else keys[1]]
			_zoom_to(_zoom * point.distance_to(other) / maxf(1.0, previous.distance_to(other)), (previous + other) * 0.5)
			_pan_to(_image.position + (point - previous) * 0.5)
		elif point.distance_to(_origin) > 14.0 or _moved:
			_moved = true
			_pan_to(_image.position + point - previous)

	func _close() -> void:
		hide()
		queue_free()
		if is_instance_valid(source) and source.is_visible_in_tree():
			source.grab_focus()


# 只给当前页绑定图片。目录扩展只需追加资料，无需手填页数。
const PAGE_SIZE := 4
const GROUPS := {
	"all": "全部",
	"M": "M 主线",
	"G": "G 系列",
	"P": "P 专题",
	"S": "S 系列",
	"classic": "经典",
	"gold": "黄金",
	"theme": "跨系列",
}

var _filter := "all"
var _page := 0
var _available: Array[Dictionary] = []
var _shelf_clip: Control
var _page_index: OptionButton
var _page_prev: Button
var _page_next: Button
var _pager: HBoxContainer
var _rack: HBoxContainer
var _slide: Tween
var _tracking_page := false
var _tracking_index := -1
var _tracking_start := Vector2.ZERO
var _tap_target: Button


var _album: ConfigFile
var _album_path: String
var _on_album_changed: Callable
var _on_reset_requested: Callable
var _on_box: Callable
var _previous_focus: WeakRef

var _selected_pack: Dictionary = PACK_CATALOG[0]
var _cards_per_pack: int = 8 # 模拟规格，不代表各期实物配比
var _stage_container: Control
var _deal: Deal
var _pack_body: HBoxContainer
var _count_label: Button
var _pack_size_btn: Button
var _dragging_tear := false
var _touch_index := -1
var _rewind: Tween
var _button_height := 64.0
var _tear_start := Vector2.ZERO
var _active_foil: BoosterFoil = null
var _tear_hint: Label = null
var _drawn_items: Array = []
var _pool: Array = []
var _supplements: Array[String] = []
var _series_counts: Dictionary = {}
var _contents: ContentsRef
var _contents_button: Button
var _flipped_flags: Array[bool] = []
var _card_tiles: Array[RevealCard] = []
var _reveal_hint: Label
var _revealed_count := 0
var _btn_flip_all: Button = null
var _btn_again: Button = null

static func open(parent: Node, album_ref: ConfigFile, album_path_val: String, on_changed: Callable, on_reset: Callable, on_box: Callable = Callable()) -> ColorRect:
	var existing := parent.get_node_or_null("PackOpenerOverlay") as ColorRect
	if existing:
		existing.queue_free()
	var opener := new()
	opener.name = "PackOpenerOverlay"
	opener._album = album_ref
	opener._album_path = album_path_val
	opener._on_album_changed = on_changed
	opener._on_reset_requested = on_reset
	opener._on_box = on_box
	parent.add_child(opener)
	return opener

func _ready() -> void:
	CardDatabaseRef.initialize()
	for card: CardData in CardDatabaseRef.get_all_cards():
		var prefix := card.id.get_slice("-", 0)
		_series_counts[prefix] = int(_series_counts.get(prefix, 0)) + 1
	ScanArtRef.setup()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	color = UIThemeRef.get_palette().bg_deep
	z_index = 50
	UIThemeRef.apply_to(self)
	var focus := get_viewport().gui_get_focus_owner()
	if focus:
		_previous_focus = weakref(focus)

	var target := SafeFrameRef.touch_target(get_viewport())
	if target > 0.0:
		_button_height = maxf(112.0, target)
	var safe := SafeFrameRef.new()
	add_child(safe)
	var root_box := VBoxContainer.new()
	root_box.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	root_box.offset_left = 34
	root_box.offset_top = 18
	root_box.offset_right = -34
	root_box.offset_bottom = -24
	root_box.add_theme_constant_override("separation", 16)
	safe.add_child(root_box)

	# 顶部栏
	var top := HBoxContainer.new()
	top.custom_minimum_size.y = 48
	top.add_theme_constant_override("separation", 12)
	root_box.add_child(top)

	var btn_back := Button.new()
	btn_back.text = "返回大厅"
	btn_back.custom_minimum_size = Vector2(150, _button_height)
	btn_back.add_theme_font_size_override("font_size", 24)
	btn_back.pressed.connect(_dismiss)
	top.add_child(btn_back)

	var title := Label.new()
	title.text = "映界卡包"
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", UIThemeRef.get_palette().accent_bright)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(title)

	_count_label = Button.new()
	_count_label.name = "OpenCollection"
	_count_label.custom_minimum_size = Vector2(254, _button_height)
	_count_label.add_theme_font_size_override("font_size", 24)
	_count_label.add_theme_color_override("font_color", UIThemeRef.get_palette().secondary)
	_count_label.pressed.connect(func() -> void:
		if not has_node("AlbumBrowser") and _album:
			_count_label.grab_focus()
			AlbumBrowserRef.open(self, _album)
	)
	top.add_child(_count_label)

	_pack_size_btn = Button.new()
	_pack_size_btn.text = "每包 8 张  ·  切换"
	_pack_size_btn.theme_type_variation = "Ghost"
	_pack_size_btn.add_theme_font_size_override("font_size", 24)
	_pack_size_btn.add_theme_color_override("font_disabled_color", UIThemeRef.get_palette().text_muted)
	_pack_size_btn.custom_minimum_size = Vector2(202, _button_height)
	_pack_size_btn.pressed.connect(func() -> void:
		if _pack_size_btn.disabled:
			return
		_cards_per_pack = 5 if _cards_per_pack == 8 else 8
		_update_size_button(false)
	)
	top.add_child(_pack_size_btn)

	var btn_reset := Button.new()
	btn_reset.text = "重置收藏"
	btn_reset.theme_type_variation = "Danger"
	btn_reset.add_theme_font_size_override("font_size", 24)
	btn_reset.custom_minimum_size = Vector2(maxf(136, _button_height), _button_height)
	btn_reset.pressed.connect(func() -> void:
		if _on_reset_requested.is_valid():
			_on_reset_requested.call()
	)
	top.add_child(btn_reset)

	root_box.add_child(HSeparator.new())

	# 主舞台区
	_stage_container = Control.new()
	_stage_container.size_flags_vertical = SIZE_EXPAND_FILL
	root_box.add_child(_stage_container)

	_refresh_count()
	_show_shelf()
	Motion.reveal(self, 0.12)

func _dismiss() -> void:
	hide()
	if _previous_focus:
		var previous := _previous_focus.get_ref() as Control
		if previous and previous.is_visible_in_tree():
			previous.grab_focus()
	queue_free()


func _refresh_count() -> void:
	var total := AlbumBrowserRef.owned_types(_album)
	if _count_label:
		_count_label.text = "收藏册    ·    %d 种" % total
		_count_label.disabled = not _album
		_count_label.accessibility_name = "查看收藏册，已收藏 %d 种" % total
	var browser := get_node_or_null("AlbumBrowser") as AlbumBrowserRef
	if browser and not browser.is_queued_for_deletion():
		browser.refresh_album()

func _clear_stage(carry: Deal = null) -> void:
	if is_instance_valid(_deal) and _deal != carry:
		_deal.finish()
	_deal = carry
	_pack_body = null
	_card_tiles.clear()
	_flipped_flags.clear()
	_reveal_hint = null
	_revealed_count = 0
	_btn_flip_all = null
	for c: Control in _stage_container.get_children():
		if c == carry:
			continue
		c.hide()
		c.queue_free()
	_active_foil = null
	_dragging_tear = false
	_touch_index = -1
	_tear_hint = null
	_shelf_clip = null
	_rack = null
	_tracking_page = false
	_tap_target = null
	_btn_again = null
	_contents = null
	_contents_button = null

func _caption(parent: Control, value: String, points: int, tint: Color) -> Label:
	var caption := Label.new()
	caption.text = value
	caption.add_theme_font_size_override("font_size", points)
	caption.add_theme_color_override("font_color", tint)
	caption.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(caption)
	return caption

func _preview(parent: Control, id: String) -> TextureRect:
	var image := TextureRect.new()
	image.name = "Sample_" + id
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(image)
	image.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	PrintShowcaseRef.render_card(image, id, true)
	if not image.texture:
		image.texture = CARD_BACK
	return image

func _art_button(parent: Control, accent: Color) -> Button:
	var button := Button.new()
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.size_flags_vertical = SIZE_EXPAND_FILL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.flat = true
	var halo := UIThemeRef._box(Color(accent, 0.08), Color(accent, 0.65), 2, 10, Vector2.ZERO)
	for state: String in ["hover", "pressed", "focus"]:
		button.add_theme_stylebox_override(state, halo)
	parent.add_child(button)
	return button

static func _group(pack: Dictionary) -> String:
	if pack.mode == "theme":
		return "theme"
	var code := str(pack.code)
	if code in ["ST", "ST1", "ST2", "ST3"]:
		return "gold"
	if code.length() >= 2 and code.substr(1).is_valid_int() and code.left(1) in ["M", "G", "P", "S"]:
		return code.left(1)
	return "classic"


func _show_shelf() -> void:
	_clear_stage()
	_pool = []
	_supplements.clear()
	_update_size_button(false)
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	column.add_theme_constant_override("separation", 12)
	_stage_container.add_child(column)
	var filters := HBoxContainer.new()
	filters.name = "PackCategories"
	filters.add_theme_constant_override("separation", 12)
	column.add_child(filters)
	var counts := {"all": PACK_CATALOG.size()}
	for pack: Dictionary in PACK_CATALOG:
		var category := _group(pack)
		counts[category] = int(counts.get(category, 0)) + 1
	var choices := ButtonGroup.new()
	for id: String in GROUPS:
		if not counts.has(id):
			continue
		var btn := Button.new()
		btn.name = "Category_" + id
		btn.add_theme_font_size_override("font_size", 24)
		btn.size_flags_horizontal = SIZE_EXPAND_FILL
		btn.text = "%s   %d" % [GROUPS[id], counts[id]]
		btn.toggle_mode = true
		btn.button_group = choices
		btn.custom_minimum_size.y = _button_height
		btn.button_pressed = _filter == id
		btn.pressed.connect(_show_group.bind(id))
		filters.add_child(btn)
	_shelf_clip = Control.new()
	_shelf_clip.name = "PackRack"
	_shelf_clip.size_flags_vertical = SIZE_EXPAND_FILL
	_shelf_clip.clip_contents = true
	column.add_child(_shelf_clip)
	var bar := HBoxContainer.new()
	_pager = bar
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 18)
	column.add_child(bar)
	_page_prev = Button.new()
	_page_prev.name = "PagePrevious"
	_page_prev.text = "上一页"
	_page_prev.custom_minimum_size = Vector2(180, _button_height)
	_page_prev.pressed.connect(_step_page.bind(-1))
	bar.add_child(_page_prev)
	_page_index = OptionButton.new()
	_page_index.name = "PageIndex"
	_page_index.custom_minimum_size.x = 242
	_page_index.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_page_index.item_selected.connect(_show_page)
	var page_menu := _page_index.get_popup()
	page_menu.add_theme_font_size_override("font_size", 24)
	page_menu.add_theme_constant_override("v_separation", int(_button_height) - 34)
	bar.add_child(_page_index)
	TouchChoices.bind(self, _page_index, "选择货架页", 3)
	_page_next = Button.new()
	_page_next.name = "PageNext"
	_page_next.text = "下一页"
	_page_next.custom_minimum_size.x = 180
	_page_next.pressed.connect(_step_page.bind(1))
	bar.add_child(_page_next)
	for button: Button in [_page_prev, _page_index, _page_next]:
		button.add_theme_font_size_override("font_size", 24)
	var hint := _caption(column, "滑动翻页，点选卡包查看封绘与实卡    ·    包装为项目新绘，开包为随机模拟", 21, UIThemeRef.get_palette().text_muted)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_show_group(_filter, true)


func _show_group(id: String, restore: bool = false) -> void:
	_filter = id
	_available.clear()
	for pack: Dictionary in PACK_CATALOG:
		if _filter == "all" or _group(pack) == _filter:
			_available.append(pack)
	_page_index.clear()
	var n := ceili(float(_available.size()) / PAGE_SIZE)
	for i in n:
		_page_index.add_item("第 %d / %d 页" % [i + 1, n])
	_pager.visible = n > 1
	var target := _available.find(_selected_pack) if restore else 0
	_show_page(maxi(0, target) / PAGE_SIZE, false)


func _step_page(step: int) -> void:
	_show_page(_page + step)


func _show_page(index: int, animate: bool = true) -> void:
	_tracking_page = false
	_tap_target = null
	if not is_instance_valid(_shelf_clip) or index < 0 or index >= _page_index.item_count:
		return
	var previous := _page
	_page = index
	_page_index.select(_page)
	_page_prev.disabled = _page == 0
	_page_next.disabled = _page == _page_index.item_count - 1
	if _slide and _slide.is_valid():
		_slide.kill()
	if is_instance_valid(_rack):
		_rack.hide()
		_shelf_clip.remove_child(_rack)
		_rack.queue_free()
	_rack = HBoxContainer.new()
	_rack.name = "PackShelf"
	_rack.add_theme_constant_override("separation", 16)
	_rack.alignment = BoxContainer.ALIGNMENT_CENTER
	_shelf_clip.add_child(_rack)
	_rack.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var focus: Button
	var visible_count := mini(PAGE_SIZE, _available.size() - _page * PAGE_SIZE)
	_add_bookend(visible_count)
	for idx in range(_page * PAGE_SIZE, _page * PAGE_SIZE + visible_count):
		var pack := _available[idx]
		var slot := _shelf_item(pack)
		if not focus or pack == _selected_pack:
			focus = slot
	_add_bookend(visible_count)
	if focus:
		focus.grab_focus()
	if animate and previous != _page and not GameSettingsRef.get_val("reduce_motion", false):
		_slide = Motion.tween(_rack).set_parallel()
		_slide.tween_property(_rack, "position:x", 0.0, 0.21).from(signf(_page - previous) * _shelf_clip.size.x * 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_slide.tween_property(_rack, "modulate:a", 1.0, 0.16).from(0.34)


func _add_bookend(visible_count: int) -> void:
	if visible_count < PAGE_SIZE:
		var margin := Control.new()
		margin.mouse_filter = MOUSE_FILTER_IGNORE
		margin.size_flags_horizontal = SIZE_EXPAND_FILL
		margin.size_flags_stretch_ratio = (PAGE_SIZE - visible_count) * 0.5
		_rack.add_child(margin)


func _shelf_item(pack: Dictionary) -> Button:
	var slot := _art_button(_rack, pack.accent)
	slot.name = "Select_" + str(pack.art).get_file()
	slot.accessibility_name = "%s %s · %s" % [pack.code, pack.label, pack.group]
	var wrap := AspectRatioContainer.new()
	wrap.ratio = 0.794
	wrap.mouse_filter = MOUSE_FILTER_IGNORE
	slot.add_child(wrap)
	wrap.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	wrap.anchor_bottom = 0.91
	var spread := Control.new()
	spread.mouse_filter = MOUSE_FILTER_IGNORE
	wrap.add_child(spread)
	var sample := _preview(spread, pack.examples[0])
	sample.anchor_left = 0.51
	sample.anchor_right = 0.94
	sample.anchor_top = 0.225
	sample.anchor_bottom = 0.765
	sample.pivot_offset_ratio = Vector2(0.5, 0.5)
	sample.rotation_degrees = 9.0
	var foil := BoosterFoil.new()
	foil.name = "Foil"
	foil.pack_info = pack
	foil.mouse_filter = MOUSE_FILTER_IGNORE
	foil.anchor_left = 0.055
	foil.anchor_right = foil.anchor_left + 0.904 * BoosterFoil.RATIO / wrap.ratio
	foil.anchor_top = 0.048
	foil.anchor_bottom = 0.952
	spread.add_child(foil)
	var note := "%s   %s" % [pack.examples[0], PrintShowcaseRef.printed_title(str(pack.examples[0]))]
	var count := int(_series_counts.get(pack.id, 0)) if pack.mode == "series" else 8
	if pack.get("preview_only", false) or count < 5:
		note = "收录 %d 张  ·  仅供欣赏" % count
	elif count < 8:
		note = "项目模拟  ·  每包 5 张"
	elif pack.get("box", false):
		note = "预组  ·  项目混抽"
	elif pack.mode == "theme":
		note = "跨系列  ·  %s" % pack.id
	var caption := _caption(slot, note, 23, pack.accent)
	caption.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	caption.anchor_top = 0.88
	caption.anchor_bottom = 0.97
	caption.anchor_left = 0.04
	caption.anchor_right = 0.96
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	slot.focus_entered.connect(foil.shimmer)
	slot.mouse_entered.connect(foil.shimmer)
	slot.pressed.connect(_select_pack.bind(pack))
	return slot


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or has_node("PrintShowcase") or has_node("CoverViewer") or has_node("BoxDisplay") or has_node("AlbumBrowser") or has_node("TouchChoices"):
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		if is_instance_valid(_shelf_clip):
			_dismiss()
		elif is_instance_valid(_contents):
			_back_from_contents()
		elif _active_foil or is_instance_valid(_btn_again):
			_show_shelf()
		return
	if is_instance_valid(_contents):
		_contents.navigate(event)
		return
	if not is_instance_valid(_shelf_clip):
		return
	if event.is_action_pressed(&"ui_page_down") or event.is_action_pressed(&"ui_page_up"):
		_step_page(1 if event.is_action_pressed(&"ui_page_down") else -1)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch:
		if _tracking_page and _tracking_index != event.index:
			get_viewport().set_input_as_handled()
		elif event.pressed and not _tracking_page and _shelf_clip.get_global_rect().has_point(event.position):
			_start_swipe(event.position, event.index)
		elif not event.pressed and _tracking_page and event.index == _tracking_index:
			_finish_swipe(event.position, event.canceled)
	elif event is InputEventScreenDrag and _tracking_page and event.index == _tracking_index:
		_swipe(event.position)
	elif event is InputEventMouseButton:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			if _shelf_clip.get_global_rect().has_point(event.position):
				get_viewport().set_input_as_handled()
			return
		if event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and _tracking_page and _tracking_index == -1:
			_finish_swipe(event.position, event.canceled)
		elif event.pressed and _shelf_clip.get_global_rect().has_point(event.position):
			if event.button_index == MOUSE_BUTTON_LEFT:
				_start_swipe(event.position, -1)
			elif event.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_RIGHT, MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_LEFT]:
				_step_page(1 if event.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_RIGHT] else -1)
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _tracking_page and _tracking_index == -1:
		_swipe(event.position)


func _start_swipe(pos: Vector2, index: int) -> void:
	get_viewport().set_input_as_handled()
	_tracking_page = true
	_tracking_index = index
	_tracking_start = pos
	_tap_target = null
	for slot: Control in _rack.get_children():
		if slot is Button and slot.get_global_rect().has_point(pos):
			_tap_target = slot
			break


func _swipe(pos: Vector2) -> void:
	get_viewport().set_input_as_handled()
	var delta := pos - _tracking_start
	if delta.length() >= 18:
		_tap_target = null
	if GameSettingsRef.get_val("reduce_motion", false):
		return
	if _slide and _slide.is_valid():
		_slide.kill()
	_rack.modulate.a = 1.0
	_rack.position.x = clampf(delta.x * 0.44, -240.0, 240.0)


func _finish_swipe(pos: Vector2, canceled: bool) -> void:
	get_viewport().set_input_as_handled()
	_tracking_page = false
	var delta := pos - _tracking_start
	if not canceled and absf(delta.x) > maxf(66.0, absf(delta.y) * 1.25):
		var direction := -1 if delta.x > 0 else 1
		if _page + direction >= 0 and _page + direction < _page_index.item_count:
			_step_page(direction)
			return
	elif not canceled and delta.length() < 18 and is_instance_valid(_tap_target) and _tap_target.get_global_rect().has_point(pos):
		_tap_target.pressed.emit()
		return
	if _rack.position.x != 0.0:
		if GameSettingsRef.get_val("reduce_motion", false):
			_rack.position.x = 0.0
		else:
			_slide = Motion.tween(_rack)
			_slide.tween_property(_rack, "position:x", 0.0, 0.12)

func _select_pack(pack: Dictionary) -> void:
	_selected_pack = pack
	_show_tear_stage()


# 只准备候选池的引用。确认拆封前不洗牌、不登记收藏。
func _prepare_pool() -> void:
	_supplements.clear()
	if _selected_pack.mode == "theme":
		_pool = ScanArtRef.related(str(_selected_pack.id))
		return
	var prefix := str(_selected_pack.id) + "-"
	_pool = []
	for card: CardData in CardDatabaseRef.get_all_cards():
		if card.id.begins_with(prefix):
			_pool.append(card)
	# 登记表、长尾图鉴和仅有扫描图的编号各自分开，只有原抽取池可以登记收藏。
	for card: CardData in CardDatabaseRef.get_catalog_cards():
		if card.id.begins_with(prefix):
			_supplements.append(card.id)
	for id: String in Catalog.ARCHIVE_TITLES:
		if id.begins_with(prefix) and not CardDatabaseRef.get_card(id):
			_supplements.append(id)


func _draw_count() -> int:
	if _selected_pack.get("preview_only", false) or _pool.size() < 5:
		return 0
	return 5 if _pool.size() < 8 else _cards_per_pack


func _update_size_button(in_detail: bool) -> void:
	_pack_size_btn.disabled = in_detail and (_pool.size() < 8 or _selected_pack.get("preview_only", false))
	if _pack_size_btn.disabled:
		_pack_size_btn.text = "本期仅供欣赏" if _draw_count() == 0 else "本期每包 5 张"
	else:
		_pack_size_btn.text = "每包 %d 张  ·  切换" % _cards_per_pack


func _show_tear_stage() -> void:
	_clear_stage()
	_prepare_pool()
	_update_size_button(true)
	var can_open := _draw_count() > 0
	var palette := UIThemeRef.get_palette()
	var accent: Color = _selected_pack.accent
	var body := HBoxContainer.new()
	_pack_body = body
	body.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	body.anchor_left = 0.04
	body.anchor_right = 0.96
	body.anchor_top = 0.016 if _button_height > 100 else 0.035
	body.anchor_bottom = 1.0 - body.anchor_top
	body.add_theme_constant_override("separation", 60)
	_stage_container.add_child(body)
	var frame := AspectRatioContainer.new()
	frame.ratio = BoosterFoil.RATIO
	frame.size_flags_horizontal = SIZE_EXPAND_FILL
	frame.size_flags_stretch_ratio = 0.65
	body.add_child(frame)
	_active_foil = BoosterFoil.new()
	_active_foil.name = "SelectedFoil"
	_active_foil.pack_info = _selected_pack
	_active_foil.interactive_tear = can_open
	_active_foil.pivot_offset_ratio = Vector2(0.5, 0.5)
	if can_open:
		_active_foil.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_active_foil.gui_input.connect(_on_foil_input)
	frame.add_child(_active_foil)
	if not GameSettingsRef.get_val("reduce_motion", false):
		_active_foil.shimmer()
		var pop := Motion.tween(_active_foil)
		pop.tween_property(_active_foil, "scale", Vector2.ONE, 0.26).from(Vector2(0.88, 0.88)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override("separation", 10 if _button_height > 100 else 16)
	body.add_child(info)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 20)
	info.add_child(heading)
	var names := VBoxContainer.new()
	names.size_flags_horizontal = SIZE_EXPAND_FILL
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	heading.add_child(names)
	var heading_title := _caption(names, "%s    /    %s" % [_selected_pack.code, _selected_pack.group], 24, accent)
	heading_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_contents_button = Button.new()
	_contents_button.name = "ViewContents"
	_contents_button.text = "项目收录   %d" % (_pool.size() + _supplements.size())
	_contents_button.accessibility_name = "查看本项目收录的 %d 张卡" % (_pool.size() + _supplements.size())
	_contents_button.custom_minimum_size = Vector2(236, _button_height)
	_contents_button.size_flags_vertical = SIZE_SHRINK_CENTER
	_contents_button.add_theme_font_size_override("font_size", 24)
	_contents_button.pressed.connect(_open_contents)
	heading.add_child(_contents_button)
	var title := "%s 补充包" % _selected_pack.code if _selected_pack.label == "补充包" else str(_selected_pack.label)
	_caption(names, title, 56, palette.text)
	_caption(info, _selected_pack.subtitle, 26, palette.text_muted).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(HSeparator.new())
	_caption(info, "封绘参考卡    ·    点按查看卡面与小字", 23, accent)
	var examples := HBoxContainer.new()
	examples.name = "PrintSamples"
	examples.size_flags_vertical = SIZE_EXPAND_FILL
	examples.add_theme_constant_override("separation", 26)
	info.add_child(examples)
	for card_id: String in _selected_pack.examples:
		var button := _art_button(examples, accent)
		button.name = "View_" + card_id
		button.accessibility_name = card_id
		_preview(button, card_id)
		button.pressed.connect(_open_sample.bind(card_id))

	var note := "项目按编号随机混抽，不等同于固定预组清单。" if _selected_pack.get("box", false) else "每包随机抽取，展示的卡牌不保证获得。"
	if not can_open:
		note = "本期收录 %d 张，暂时只开放欣赏。" % _pool.size()
	elif _pool.size() < 8:
		note = "项目模拟从 %d 张候选卡中随机抽取 5 张。" % _pool.size()
	if not _supplements.is_empty():
		var locked: Array[String] = []
		for id: String in _selected_pack.examples:
			if id in _supplements:
				locked.append(id)
		if locked:
			note = "从 %d 张中随机抽取。%s 仅供欣赏。" % [_pool.size(), "、".join(locked)]
		else:
			note = "从 %d 张中随机抽取，另有 %d 张仅供欣赏。" % [_pool.size(), _supplements.size()]
			if _pool.size() < 8:
				note = "项目模拟从 %d 张中抽 5 张，另有 %d 张仅供欣赏。" % [_pool.size(), _supplements.size()]
	_caption(info, note, 22, palette.text_muted).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(HSeparator.new())
	var boxed := bool(_selected_pack.get("box", false))
	var hint := "向右滑动盒盖，或点按盒身开启。" if boxed else "向右滑动封口，或点按卡包撕开。"
	if not can_open:
		hint = "查看卡面和封绘不会改动收藏。"
	_tear_hint = _caption(info, hint, 23, palette.text)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 16)
	info.add_child(actions)
	var change_pack := Button.new()
	change_pack.name = "ChangePack"
	change_pack.text = "更换卡包"
	change_pack.custom_minimum_size = Vector2(196, maxf(_button_height, 80.0))
	change_pack.add_theme_font_size_override("font_size", 24)
	change_pack.pressed.connect(_show_shelf)
	actions.add_child(change_pack)
	var artwork := Button.new()
	artwork.name = "ViewCover"
	artwork.text = "欣赏封绘"
	artwork.custom_minimum_size.x = 196
	artwork.add_theme_font_size_override("font_size", 24)
	artwork.disabled = not _active_foil.cover_tex
	if artwork.disabled:
		_active_foil.cover_ready.connect(artwork.set_disabled.bind(false), CONNECT_ONE_SHOT)
	artwork.pressed.connect(_open_cover.bind(artwork))
	actions.add_child(artwork)
	var linked_case := str(_selected_pack.get("display_case", ""))
	if _on_box.is_valid() and not linked_case.is_empty():
		var display := Button.new()
		display.name = "ViewBox"
		display.text = {"ANN": "二周年纪念包", "GODDESS": "起始套装"}.get(linked_case, "看陈列盒")
		display.custom_minimum_size.x = 196
		display.add_theme_font_size_override("font_size", 24)
		display.pressed.connect(func() -> void:
			if _active_foil and _on_box.is_valid():
				display.grab_focus()
				_on_box.call(self, linked_case)
		)
		actions.add_child(display)
	var tear := Button.new()
	tear.name = "TearPack"
	tear.text = "开启盒装" if boxed else "撕开卡包"
	if not can_open:
		tear.text = "仅供欣赏"
		tear.add_theme_color_override("font_disabled_color", palette.text_muted)
		tear.disabled = true
	tear.theme_type_variation = "Primary"
	tear.size_flags_horizontal = SIZE_EXPAND_FILL
	tear.add_theme_font_size_override("font_size", 26)
	tear.pressed.connect(_trigger_tear_open)
	actions.add_child(tear)
	change_pack.grab_focus()
	Motion.reveal(info)

func _open_contents() -> void:
	if not _active_foil:
		return
	_clear_stage()
	_contents = ContentsRef.new()
	_stage_container.add_child(_contents)
	_contents.back_pressed.connect(_back_from_contents)
	_contents.card_requested.connect(func(id: String, sequence: Array[String]) -> void:
		PrintShowcaseRef.open(self, id, sequence)
	)
	_contents.populate(_selected_pack, _pool, _supplements, _button_height)
	Motion.reveal(_contents)


func _back_from_contents() -> void:
	_show_tear_stage()
	_contents_button.grab_focus()


func _open_cover(origin: Button) -> void:
	if _active_foil and _active_foil.cover_tex:
		var viewer := CoverViewer.new()
		add_child(viewer)
		viewer.display(_active_foil.cover_tex, origin)

func _open_sample(card_id: String) -> void:
	if _active_foil:
		var brief: String = _selected_pack.get("brief", _selected_pack.subtitle)
		var excluded: Array[String] = []
		for id: String in _selected_pack.examples:
			if id in _supplements:
				excluded.append(id)
		if excluded:
			brief += "\n\n%s 仅供欣赏，未加入本期模拟抽取。" % "、".join(excluded)
		PrintShowcaseRef.open(self, card_id, _selected_pack.examples, brief, str(_selected_pack.art))

func _on_foil_input(ev: InputEvent) -> void:
	if not _active_foil or ev.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if ev is InputEventScreenTouch:
		if ev.pressed and not _dragging_tear:
			_touch_index = ev.index
			_begin_tear(ev.position)
		elif not ev.pressed and ev.index == _touch_index:
			_end_tear(ev.position, ev.canceled)
	elif ev is InputEventScreenDrag and ev.index == _touch_index:
		_drag_tear(ev.position.x)
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and _touch_index < 0:
		if ev.pressed:
			_begin_tear(ev.position)
		else:
			_end_tear(ev.position, ev.canceled)
	elif ev is InputEventMouseMotion and _touch_index < 0:
		_drag_tear(ev.position.x)

func _begin_tear(point: Vector2) -> void:
	if _rewind and _rewind.is_valid():
		_rewind.kill()
	_dragging_tear = true
	_tear_start = point
	_active_foil.tear_progress = 0.0

func _drag_tear(x: float) -> void:
	if _dragging_tear:
		_active_foil.tear_progress = clampf((x - _tear_start.x) / maxf(_active_foil.size.x * 0.65, 1.0), 0.0, 1.0)
		# Commit on release. The OS may cancel even after a full swipe.

func _end_tear(point: Vector2, canceled: bool) -> void:
	if not _dragging_tear:
		return
	_dragging_tear = false
	_touch_index = -1
	if not canceled and (_active_foil.tear_progress >= 0.45 or point.distance_to(_tear_start) < 12.0):
		_trigger_tear_open()
	elif GameSettingsRef.get_val("reduce_motion", false):
		_active_foil.tear_progress = 0.0
	else:
		_rewind = Motion.tween(_active_foil)
		_rewind.tween_property(_active_foil, "tear_progress", 0.0, 0.16)

func _trigger_tear_open() -> void:
	if _active_foil == null or _draw_count() == 0:
		return
	if _rewind and _rewind.is_valid():
		_rewind.kill()
	var foil := _active_foil
	_pack_size_btn.disabled = true
	_dragging_tear = false
	_touch_index = -1
	_active_foil = null
	if GameSettingsRef.get_val("reduce_motion", false):
		_roll_and_show_reveal()
		return
	if _tear_hint:
		_tear_hint.text = "正在开启盒装……" if _selected_pack.get("box", false) else "卡包已撕开……"
	_deal = Deal.new()
	_stage_container.add_child(_deal)
	_deal.start(foil, _selected_pack.accent)
	var tw := Motion.tween(foil)
	tw.tween_property(foil, "tear_progress", 1.2, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(_deal.lift, 0.0, 1.0, 0.36)
	tw.parallel().tween_property(_pack_body, "modulate:a", 0.0, 0.19).set_delay(0.17)
	tw.tween_callback(_roll_and_show_reveal.bind(_deal))

# 阶段 3：抽卡并展示逐张翻牌舞台
func _roll_and_show_reveal(carry: Deal = null) -> void:
	var count := _draw_count()
	if count == 0:
		return
	_clear_stage(carry)
	_drawn_items.clear()

	var new_flags: Array[bool] = []
	_pool.shuffle()
	for item: Variant in _pool.slice(0, count):
		var cid: String = item.id if item is CardData else str(item)
		var prev_cnt := int(_album.get_value("owned", cid, 0)) if _album else 0
		new_flags.append(prev_cnt == 0)
		if _album:
			_album.set_value("owned", cid, prev_cnt + 1)
		_drawn_items.append(item)
		_flipped_flags.append(false)

	if _album and not _album_path.is_empty():
		_album.save(_album_path)
	if _on_album_changed.is_valid():
		_on_album_changed.call()
	_refresh_count()
	_update_size_button(true)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	vbox.add_theme_constant_override("separation", 16)
	_stage_container.add_child(vbox)

	_reveal_hint = _caption(vbox, "%s  ·  点按卡背翻开，点按卡面查看实卡" % str(_selected_pack.label),
		23 if _button_height > 100 else 22, UIThemeRef.get_palette().accent_bright)
	_reveal_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var grid := GridContainer.new()
	grid.columns = 4 if _drawn_items.size() > 5 else 5
	grid.size_flags_vertical = SIZE_EXPAND_FILL
	grid.size_flags_horizontal = SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 14)
	vbox.add_child(grid)

	for i in _drawn_items.size():
		var item: Variant = _drawn_items[i]
		var id: String = item.id if item is CardData else str(item)
		var copies := int(_album.get_value("owned", id, 1)) if _album else 1
		var tile := RevealCard.new()
		grid.add_child(tile)
		_card_tiles.append(tile)
		tile.prepare(i, id, ContentsRef.has_image(id), new_flags[i], copies, _button_height > 100)
		tile.activated.connect(_on_tile.bind(i))
		tile.turned.connect(_turned)

	var bar := HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 16)
	vbox.add_child(bar)

	var btn_shelf := Button.new()
	btn_shelf.text = "返回卡包货架"
	btn_shelf.custom_minimum_size = Vector2(200, _button_height)
	btn_shelf.pressed.connect(_show_shelf)
	bar.add_child(btn_shelf)

	_btn_flip_all = Button.new()
	_btn_flip_all.text = "全部翻开"
	_btn_flip_all.theme_type_variation = "Primary"
	_btn_flip_all.custom_minimum_size = Vector2(220, _button_height)
	_btn_flip_all.pressed.connect(_flip_all)
	bar.add_child(_btn_flip_all)

	_btn_again = Button.new()
	_btn_again.text = "再来一包"
	_btn_again.custom_minimum_size = Vector2(220, _button_height)
	_btn_again.pressed.connect(_show_tear_stage)
	bar.add_child(_btn_again)
	for action: Button in [btn_shelf, _btn_flip_all, _btn_again]:
		action.add_theme_font_size_override("font_size", 25 if _button_height > 100 else 22)
	_btn_flip_all.grab_focus()
	if carry:
		_stage_container.move_child(carry, -1)
		carry.deal(_card_tiles, _reveal_hint)

func _on_tile(idx: int) -> void:
	if has_node("PrintShowcase") or idx >= _card_tiles.size():
		return
	if not _flipped_flags[idx]:
		_flip_one(idx)
		return
	var tile := _card_tiles[idx]
	if not tile.face_up or not tile.has_image:
		return
	# Only cards that have actually turned may appear in the detail carousel.
	var revealed: Array[String] = []
	for other: RevealCard in _card_tiles:
		if other.face_up and other.has_image:
			revealed.append(other.print_id)
	PrintShowcaseRef.open(self, tile.print_id, revealed)


func _turned() -> void:
	if not is_instance_valid(_reveal_hint):
		return
	_revealed_count += 1
	if _revealed_count == _card_tiles.size():
		var added := 0
		for tile: RevealCard in _card_tiles:
			if tile.is_new:
				added += 1
		_reveal_hint.text = "%s  ·  共 %d 张  ·  新收录 %d 种  ·  点按卡面查看实卡" % [
			_selected_pack.label, _revealed_count, added]
		_btn_again.theme_type_variation = "Primary"
		Motion.reveal(_reveal_hint)


func _flip_one(idx: int) -> void:
	if idx < 0 or idx >= _flipped_flags.size() or _flipped_flags[idx]:
		return
	if is_instance_valid(_deal):
		_deal.finish()
	_flipped_flags[idx] = true
	if not _flipped_flags.has(false):
		_btn_flip_all.disabled = true
	_card_tiles[idx].flip()


func _flip_all() -> void:
	if _btn_flip_all.has_focus():
		_btn_again.grab_focus()
	_btn_flip_all.disabled = true
	var delay_idx := 0
	for i in _flipped_flags.size():
		if _flipped_flags[i]:
			continue
		if GameSettingsRef.get_val("reduce_motion", false):
			_flip_one(i)
		else:
			# 离开翻牌舞台时同步取消尚未执行的翻牌，避免串到下一包。
			var flip := Motion.tween(_card_tiles[i])
			flip.tween_callback(_flip_one.bind(i)).set_delay(delay_idx * 0.07)
			delay_idx += 1
