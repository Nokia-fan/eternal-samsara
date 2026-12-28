extends ColorRect
## Old product photos give the format, the front and top use new paintings.
## The display case has actual width, height and depth. Its three visible faces
## use an orthographic camera so foil and typography share exactly the same projection.

const Credits := preload("res://scenes/ArtCredits.gd")
const LinkedCases := preload("res://scenes/LinkedCases.gd")
const Motion := preload("res://scenes/ScreenMotion.gd")
const Art := preload("res://scenes/Illustration.gd")
const Frame := preload("res://scenes/SafeFrame.gd")
const UI := preload("res://core/UITheme.gd")
const Settings := preload("res://core/GameSettings.gd")
const Showcase := preload("res://scenes/PrintShowcase.gd")
const CREAM := Color("fff3d7")
const GOLD := Color("eec880")
const SETS := {
	"M9": {
		"title": "幻典战灵", "accent": Color("ffb7dc"), "date": "2014.07.31", "count": 104,
		"ids": ["M9-17","M9-19","M9-18","M9-78","M9-79","M9-81","SP-50"],
		"caption": "一边是重新找回快乐的莫怜，一边是被迫觉醒的实验体。中间的贯索以发丝为武器。盒绘把她的两段经历放在了一起。",
	},
	"M10": {
		"title": "元气幻兽", "accent": Color("ffb497"), "date": "2014.09.30", "count": 104,
		"ids": ["M10-52","M10-02","M10-20","M10-55","M10-95","M10-96","M10-97","SP-73"],
		"caption": "左起是孙悟空·天地古猿皇、林黛玉·繁花圣母和德古拉。转到盒顶，黑甲双角、红色目镜与黄绿色光刃都指向地劫。",
	},
	"M11": {
		"title": "英灵盛宴", "accent": Color("ffe083"), "date": "2015.01.05", "count": 84,
		"ids": ["M11-14","M11-15","M11-13"],
		"caption": "晴明的式神分立两侧。前鬼借天照之力，身后排开日轮的金光。后鬼挟月读之力，银月下展开一双冷蓝色的翼。",
	},
	"M12": {
		"title": "二重命运", "accent": Color("a3dbff"), "date": "2015.04.22", "count": 84,
		"ids": ["M12-35","M12-18","M12-48","M12-32"],
		"caption": "戴金冠的奥丁、额上有日轮的卑弥呼和撑伞的艾伦来自不同故事。沿用旧盒的三人排列，另画群星汇聚的一瞬。",
	},
	"FIRST": {
		"title": "一周年纪念包", "accent": Color("ffdfa6"), "date": "2009.12.28",
		"badge": "壹", "group": "纪念系列",
		"layout": "预告上市日    ·    八仙与四象",
		"url": "https://web.archive.org/web/20101018034549id_/http://www.eltcg.cn/showtopic-1064.aspx",
		"ids": ["BX-07", "BX-06", "BX-04", "BX-05", "SS-03", "SS-25", "SS-26", "GG2014-02", "SS-09"],
		"caption": "韩湘子吹箫，吕洞宾并指，何仙姑俯看白莲，蓝采和仰望飞鸟。转到盒顶，可见青龙、玄武、白虎和朱雀。",
		"note": "一周年公告提到八仙拼图次年陆续推出，另有四象介绍。盒型和合景为新绘。下列含后期参照卡，不能当成当年包内清单。",
		"mate": "ANN", "link": "看二周年",
	},
	"ANN": {
		"title": "二周年纪念包", "accent": Color("ffd880"), "date": "2011.01.15",
		"badge": "贰", "group": "纪念系列",
		"mate": "FIRST", "link": "看一周年",
		"layout": "预告发售日    ·    9 包与 2 张烫金 SP",
		"url": "https://web.archive.org/web/20120630031940id_/http://www.cncgcg.com/el/article/524288",
		"ids": ["G2-16","G2-50","M1-21","G2-49","G2-10"],
		"caption": "魔幻律法、钢铁洪流、新的世界各三包。两张赠卡是沉寂怒帝与时空方舟·无限冒险号。原公告的图片暂不可读，盒面根据同名再录卡设计，盒顶另绘舰长达克尔。",
	},
	"GODDESS": {
		"title": "新生女神篇", "accent": Color("ffcf90"), "date": "2010.10",
		"badge": "神", "group": "起始套装",
		"layout": "三副起始卡组    ·    六属性",
		"url": "https://web.archive.org/web/20110128033625id_/http://www.eltcg.cn/showtopic-3058.aspx",
		"ids": ["S4-01", "S5-01", "S5-02", "S6-08", "SD-01"],
		"caption": "从左到右，天马骑士艾娜丝、两位女武神和迪亚波罗分别代表天空颂歌、女神呼唤和魔神觉醒。套装还附赠三个八部众卡盒。",
		"note": "月份据旧产品表。套装组成据官网及配套论坛帖。三副卡组的封绘、外盒和盒顶均为项目新绘。",
		"mate": "SD", "link": "看拼盒",
	},
	"SD": {
		"title": "八部众 · 走马灯", "accent": Color("a9e2dd"), "date": "2010.09",
		"badge": "合", "group": "起始套装赠品",
		"layout": "官网预告    ·    三个塑料卡盒",
		"url": "https://web.archive.org/web/20110127072247id_/http://www.cncgcg.com:80/el/article/327680",
		"ids": ["SD-03", "SD-01", "SD-06", "SD-08", "SD-02", "SD-04", "SD-05", "SD-07"],
		"caption": "三个卡盒的背面连成一幅图。帝释天坐在莲台中央，龙自左上穿云，迦楼罗从下方掠过。点开实卡可逐一辨认八位成员。",
		"note": "三盒拼图取自新生女神篇公告。原图附件未见，人物按 SD 系列另绘。盒形、站位与拼合方式均为创作。",
		"mate": "GODDESS", "link": "看套装",
	},
}

class DisplayCase extends Control:
	signal artwork_ready
	const W := 1120.0
	const H := 630.0
	const D := 668.0
	const REST := Vector2(0.51, 0.355)
	var pose := REST:
		set(value):
			pose = value.clamp(Vector2(0, 0), Vector2(1.13, 1.02))
			queue_redraw()
	var series := "M10"
	var front: Texture2D
	var lid: Texture2D
	var is_print := false
	# A single reversible timeline keeps the chosen angle at zero, the
	# unfolded front at +1 and the upright lid painting at -1.
	const LID_FACE_ON := 0.64
	var flat := false
	var on_lid := false
	var _sheet_motion: Tween
	var _spread := 0.0:
		set(value):
			_spread = value
			queue_redraw()
	var _turn: Tween
	var _finger := -1
	var _start := Vector2.ZERO
	var _angle := Vector2.ZERO

	static func lid_art(id: String) -> String:
		return Credits.lid_art(id)

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		mouse_default_cursor_shape = CURSOR_DRAG
		accessibility_name = "拖动转动陈列盒"

	func change(value: String, full: Texture2D = null, top: Texture2D = null) -> void:
		if _sheet_motion:
			_sheet_motion.kill()
		if value == "SD" and on_lid:
			on_lid = false
			flat = false
		_spread = (-1.0 if on_lid else 1.0) if flat else 0.0
		series = value
		front = full
		lid = top
		_finger = -1
		if _turn:
			_turn.kill()
		pose = REST
		if not front:
			Art.bind_art(self, "boxes/" + value.to_lower(), _front_ready.bind(value))
		if series == "SD":
			lid = front
		elif not lid:
			# The lid and front are independent requests and must have distinct recipients.
			var target := get_node_or_null("Lid") as Control
			if not target:
				target = Control.new()
				target.name = "Lid"
				target.mouse_filter = MOUSE_FILTER_IGNORE
				add_child(target)
			Art.bind_art(target, lid_art(value), _lid_ready.bind(value))
		queue_redraw()

	func _front_ready(tex: Texture2D, id: String) -> void:
		if id == series:
			front = tex
			if id == "SD":
				lid = tex
			if lid:
				artwork_ready.emit()
			queue_redraw()

	func _lid_ready(tex: Texture2D, id: String) -> void:
		if id == series:
			lid = tex
			if front:
				artwork_ready.emit()
			queue_redraw()

	func rotate_to(target: Vector2) -> void:
		if _turn:
			_turn.kill()
		if Settings.get_val("reduce_motion", false):
			pose = target
			return
		_turn = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_turn.tween_property(self, "pose", target, 0.38 * Settings.get_anim_scale())

	func show_art(enabled: bool, top: bool = false) -> void:
		flat = enabled
		on_lid = enabled and top and series != "SD"
		_finger = -1
		if _turn:
			_turn.kill()
		if _sheet_motion:
			_sheet_motion.kill()
		var target := (-1.0 if on_lid else 1.0) if enabled else 0.0
		if Settings.get_val("reduce_motion", false):
			_spread = target
			return
		_sheet_motion = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_sheet_motion.tween_property(self, "_spread", target, 0.42 * absf(_spread - target) * Settings.get_anim_scale())

	func _gui_input(event: InputEvent) -> void:
		if flat or event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if event is InputEventScreenTouch:
			if event.canceled and event.index == _finger:
				rotate_to(_angle)
			_contact(event.index, event.position, event.pressed and not event.canceled)
			accept_event()
		elif event is InputEventScreenDrag and event.index == _finger:
			_drag(event.position)
			accept_event()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if _finger < 0:
				_contact(-2, event.position, event.pressed)
				accept_event()
		elif event is InputEventMouseMotion and _finger == -2:
			_drag(event.position)
			accept_event()

	func _contact(index: int, point: Vector2, down: bool) -> void:
		if down and _finger == -1:
			if _turn:
				_turn.kill()
			_start = point
			_angle = pose
			_finger = index
			mouse_default_cursor_shape = CURSOR_MOVE
		elif not down and _finger == index:
			_finger = -1
			mouse_default_cursor_shape = CURSOR_DRAG

	func _drag(point: Vector2) -> void:
		var delta := (point - _start) / size
		pose = _angle + Vector2(-delta.x * 2.3, delta.y * 1.75)

	func _draw() -> void:
		if size.x <= 0 or size.y <= 0:
			return
		if not front or (_spread < 0.0 and not lid):
			var caption := "正在展开盒绘…"
			draw_string(UI._get_font(), Vector2(0, size.y / 2), caption, HORIZONTAL_ALIGNMENT_CENTER, size.x, 30, GOLD)
			return
		if _spread <= -LID_FACE_ON:
			_present_lid(inverse_lerp(LID_FACE_ON, 1.0, -_spread))
			return
		if _spread >= 1.0:
			var image_size := front.get_size()
			var scale_factor := minf(size.x / image_size.x, size.y / image_size.y)
			draw_texture_rect(front, Rect2((size - image_size * scale_factor) * 0.5, image_size * scale_factor), false)
			return
		if series == "SD":
			LinkedCases.draw(self, front, pose, _spread, is_print)
			return
		# Local x runs along the cover, y downwards and z into the box.
		# Rotate the box face-on and fade the printing off the same plane.
		# Preserve the user's angle so a reverse transition ends exactly there.
		var top := maxf(-_spread, 0.0) / LID_FACE_ON
		var angle := pose.lerp(Vector2(0, PI * 0.5), top) if top > 0.0 else pose * (1.0 - _spread)
		var x_axis := Vector2(cos(angle.x), sin(angle.x) * sin(angle.y))
		var y_axis := Vector2(0, cos(angle.y))
		var z_axis := Vector2(sin(angle.x), -cos(angle.x) * sin(angle.y))
		var bounds := x_axis.abs() * W + y_axis * H + z_axis.abs() * D
		var zoom := minf(size.x / bounds.x, size.y / bounds.y) * (0.966 if is_print else lerpf(0.93, 1.0, maxf(_spread, top)))
		var origin := size * 0.5 - (x_axis * W + y_axis * H + z_axis * D) * zoom * 0.5
		var x := x_axis * zoom
		var y := y_axis * zoom
		var z := z_axis * zoom
		if not is_print and top < 0.99:
			draw_set_transform_matrix(Transform2D(Vector2(zoom,0), Vector2(0,zoom * 0.13), Vector2(size.x * 0.5, size.y * 0.932)))
			for i in 9:
				draw_circle(Vector2.ZERO, 360.0 + 30.0 * i, Color(Color("01040a"), 0.086 * (1.0 - maxf(_spread, top))), true, -1.0, true)
		if angle.y > 0.004:
			draw_set_transform_matrix(Transform2D(x, -z, origin + z * D))
			var top_basis := Transform2D(x, -z, origin + z * D)
			_lid(top_basis)
			if top > 0.48 and lid:
				_lid_picture(top_basis, smoothstep(0.48, 0.98, top))
		if angle.x > 0.004:
			draw_set_transform_matrix(Transform2D(z, y, origin + x * W))
			_spine()
		if angle.y > PI * 0.5 - 0.001:
			draw_set_transform_matrix(Transform2D.IDENTITY)
			return
		draw_set_transform_matrix(Transform2D(x, y, origin))
		_face()
		if _spread > 0.25:
			draw_texture_rect(front, Rect2(0, 0, W, H), false, Color(Color.WHITE, smoothstep(0.25, 0.9, _spread)))
		draw_set_transform_matrix(Transform2D.IDENTITY)

	func _ramp(rect: Rect2, left: Color, right: Color, horizontal: bool = true) -> void:
		var a := rect.position
		var b := rect.end
		var vertices := PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)])
		draw_polygon(vertices, PackedColorArray([left, right if horizontal else left, right, left if horizontal else right]))

	func _word(text: String, point: Vector2, w: float, height: int, color: Color, serif: bool = false, line: int = 0) -> void:
		var f := UI.title_font() if serif else UI._get_font()
		if line > 0:
			draw_string_outline(f, point, text, HORIZONTAL_ALIGNMENT_CENTER, w, height, line, Color("130f1e"))
		draw_string(f, point, text, HORIZONTAL_ALIGNMENT_CENTER, w, height, color)

	func _face() -> void:
		var item: Dictionary = SETS[series]
		var accent: Color = item.accent
		draw_texture_rect(front, Rect2(0, 0, W, H), false)
		_ramp(Rect2(0, H * 0.63, W, H * 0.37), Color("09081700"), Color("040710e8"), false)
		draw_rect(Rect2(0, 0, W, H), Color("ffefd2a6"), false, 2.5)
		_word("永恒之轮", Vector2(0, H - 132), W, 42, CREAM, true, 11)
		_word(item.title, Vector2(0, H - 42), W, 78, accent, false, 16)
		draw_line(Vector2(W * 0.24, H - 149), Vector2(W * 0.4, H - 149), CREAM, 2)
		draw_line(Vector2(W * 0.60, H - 149), Vector2(W * 0.76, H - 149), CREAM, 2)
		# Keep both of the experiment subject's bracelets visible on M9.
		var badge_top := 25.0 if series == "M9" else H - 100.0
		draw_rect(Rect2(W - 139, badge_top, 109, 75), Color("fff6e5"))
		_word(item.get("badge", series), Vector2(W - 139, badge_top + 53.0), 109, 47, Color("201e28"))
		_word(item.get("group", "核心系列"), Vector2(15, H - 45), 175, 30, CREAM)
		var gloss := Color("fff2e2")
		_ramp(Rect2(0, 0, 19, H), Color(gloss, 0.17), Color(gloss, 0))
		_ramp(Rect2(W - 26, 0, 26, H), Color(gloss, 0), Color(gloss, 0.13))

	func _lid_picture(basis: Transform2D, opacity: float = 1.0) -> void:
		var color := Color(Color.WHITE, opacity)
		draw_rect(Rect2(0, 0, W, D), Color(Color("152236"), opacity))
		if not lid:
			return
		if lid.get_width() > lid.get_height():
			var band := W * lid.get_height() / lid.get_width()
			draw_texture_rect(lid, Rect2(0, (D-band)*0.5, W, band), false, color)
		else:
			draw_set_transform_matrix(basis * Transform2D(Vector2.DOWN, Vector2.LEFT, Vector2(W, 0)))
			var span := D * lid.get_height() / lid.get_width()
			draw_texture_rect(lid, Rect2(0, (W-span)*0.5, D, span), false, color)
			draw_set_transform_matrix(basis)

	func _present_lid(progress: float) -> void:
		# Once the lid is square to the camera, turn a portrait painting
		# upright, fitting its rotated bounds at every intermediate angle.
		var extent := lid.get_size()
		var portrait := extent.y >= extent.x
		var turn := PI * 0.5 * (1.0 - progress) if portrait else 0.0
		var c := absf(cos(turn))
		var s := absf(sin(turn))
		var bounds := Vector2(c * extent.x + s * extent.y, s * extent.x + c * extent.y)
		var initial := minf(size.x / W, size.y / D)
		var start_scale := initial * (D if portrait else W) / extent.x
		var fit := minf(size.x / bounds.x, size.y / bounds.y)
		var scale_factor := minf(fit, lerpf(start_scale, fit, smoothstep(0.0, 0.42, progress)))
		if progress < 0.42:
			var plane := Vector2(W, D) * initial
			draw_rect(Rect2((size - plane) * 0.5, plane), Color(Color("152236"), 1.0 - progress / 0.42))
		draw_set_transform(size * 0.5, turn, Vector2.ONE * scale_factor)
		draw_texture_rect(lid, Rect2(-extent * 0.5, extent), false)
		draw_set_transform_matrix(Transform2D.IDENTITY)

	func _lid(basis: Transform2D) -> void:
		_lid_picture(basis)
		_ramp(Rect2(0,0,W,D), Color("000b1c2a"), Color("fff3e812"), false)
		draw_rect(Rect2(0,0,W,D), Color("fff4d9cb"), false, 3.5)
		_word("永恒之轮", Vector2(265 if series == "M9" else 10, 91), W * 0.32, 60, CREAM, true, 12)
		_word(SETS[series].get("badge", series), Vector2(W - 191, D - 48), 178, 55, CREAM, false, 11)

	func _spine() -> void:
		var center := Vector2(D * 0.5, H * 0.485)
		var stamp := Color("334356")
		var metal := Color("aa8658")
		_ramp(Rect2(0,0,D,H), Color("e7e4da"), Color("a3a6af"))
		for r: float in [172,185,211]:
			draw_arc(center, r, 0, TAU, 116, metal, 4.0 if r == 185 else 2.0, true)
		for i in 36:
			var ray := Vector2.from_angle(i * TAU / 36.0)
			var major := i % 3 == 0
			draw_line(center + ray * 186, center + ray * (215 if major else 200), stamp, 4 if major else 2, true)
		for i in 4:
			var dir := Vector2.from_angle(i * TAU / 4.0)
			draw_colored_polygon(PackedVector2Array([center + dir * 263, center + dir * 200 + dir.orthogonal() * 15, center + dir * 164, center + dir * 200 - dir.orthogonal() * 15]), metal)
		_word("永恒之轮", Vector2(0, center.y + 12), D, 79, stamp, true)
		_word("ETERNAL  SAMSARA", Vector2(0, center.y + 67), D, 25, stamp)
		_word(str(SETS[series].get("badge", series)) + "    /    数字新绘", Vector2(0, H - 21), D, 24, stamp)
		draw_rect(Rect2(0,0,D,H), Color("6b6057"), false, 2)

var _target := 0.0
var _case := DisplayCase.new()
var _backdrop := TextureRect.new()
var _series := ""
var _heading := Label.new()
var _meta := Label.new()
var _summary := Label.new()
var _hint := Label.new()
var _card_bar := HBoxContainer.new()
var _mate: Button
var _flat: Button
var _top: Button
var _reset: Button
var _prior: WeakRef
var _focus: Array[Button] = []
var _timer := Timer.new()
var _disclaimer := Label.new()

static func open(parent: Control, series: String) -> Control:
	if not SETS.has(series) or parent.has_node("BoxDisplay"):
		return null
	var view := new()
	view._series = series
	view.name = "BoxDisplay"
	var prior := parent.get_viewport().gui_get_focus_owner()
	if prior:
		view._prior = weakref(prior)
	parent.add_child(view)
	return view

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_target = Frame.touch_target(get_viewport())
	color = Color("080f20")
	z_index = 110
	UI.apply_to(self)
	add_child(_backdrop)
	_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_backdrop.modulate = Color(0.5, 0.58, 0.66, 0.14)
	_backdrop.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_backdrop.mouse_filter = MOUSE_FILTER_IGNORE
	var safe := Frame.new()
	add_child(safe)
	var area := VBoxContainer.new()
	safe.add_child(area)
	area.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	area.anchor_left = 0.037
	area.anchor_top = 0.035
	area.anchor_right = 0.963
	area.anchor_bottom = 0.965
	area.add_theme_constant_override("separation", 22)
	var header := HBoxContainer.new()
	area.add_child(header)
	header.add_theme_constant_override("separation", 18)
	var title := Label.new()
	_text(header, title, 34, CREAM)
	title.text = "陈列盒   /   数字新绘"
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	_button(header, "上一盒", _step.bind(-1))
	_button(header, "下一盒", _step.bind(1))
	_button(header, "返回卡包", _close).name = "CloseBox"
	var content := HBoxContainer.new()
	content.size_flags_vertical = SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 36)
	area.add_child(content)
	var stage := VBoxContainer.new()
	stage.size_flags_horizontal = SIZE_EXPAND_FILL
	stage.add_theme_constant_override("separation", 14)
	content.add_child(stage)
	_case.name = "Case"
	_case.size_flags_vertical = SIZE_EXPAND_FILL
	stage.add_child(_case)
	var base := HBoxContainer.new()
	stage.add_child(base)
	base.add_theme_constant_override("separation", 20)
	_text(base, _hint, 25, Color("c6d7e3"))
	_hint.size_flags_horizontal = SIZE_EXPAND_FILL
	_reset = _button(base, "复位", _reset_pose)
	_flat = _button(base, "看盒绘", _toggle)
	var note := VBoxContainer.new()
	note.custom_minimum_size.x = 592
	note.alignment = BoxContainer.ALIGNMENT_CENTER
	note.add_theme_constant_override("separation", 18)
	content.add_child(note)
	_text(note, _heading, 55, CREAM)
	_text(note, _meta, 25, Color("cbd6df"))
	note.add_child(HSeparator.new())
	_text(note, _summary, 30, CREAM)
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary.add_theme_constant_override("line_spacing", 8)
	var sub := Label.new()
	_text(note, sub, 23, GOLD)
	sub.text = "对照实卡"
	note.add_child(_card_bar)
	_card_bar.add_theme_constant_override("separation", 14)
	_text(note, _disclaimer, 21, Color("c4cdd7"))
	_disclaimer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_timer)
	_timer.one_shot = true
	_timer.timeout.connect(_offer_retry)
	_case.artwork_ready.connect(_ready_to_view)
	_top = _button(base, "看盒顶", _toggle_lid)
	_top.name = "ViewLid"
	base.move_child(_top, 2)
	_mate = _button(header, "", func() -> void:
		_select(SETS[_series].mate)
	)
	header.move_child(_mate, 1)
	_select(_series)
	_focus[2].grab_focus()
	Motion.reveal(self, 0.16)

func _button(host: Control, label: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = label
	button.custom_minimum_size = Vector2(162, maxf(96, _target))
	button.add_theme_font_size_override("font_size", 27)
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.pressed.connect(action)
	host.add_child(button)
	_focus.append(button)
	return button

func _text(host: Control, label: Label, points: int, tint: Color) -> void:
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", tint)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	host.add_child(label)

func _select(id: String) -> void:
	_series = id
	var set_data: Dictionary = SETS[id]
	_heading.text = str(set_data.title) if set_data.has("badge") else id + "  " + str(set_data.title)
	_heading.add_theme_color_override("font_color", set_data.accent)
	if set_data.has("layout"):
		_meta.text = str(set_data.date) + "    " + str(set_data.layout)
		_disclaimer.text = "规格据千智桌游公告。下列为同角色、同名卡面的对照图。纪念盒仅供鉴赏，未改变开包内容。"
	else:
		_meta.text = "%s    ·    共 %d 种    ·    每包 8 张" % [set_data.date, set_data.count]
		_disclaimer.text = "规格与日期据官网商品页。人物按实卡重新绘制，盒顶、侧印与排字为项目设计。"
	if set_data.has("note"):
		_disclaimer.text = set_data.note
	var was_focused := get_viewport().gui_get_focus_owner()
	_top.visible = id != "SD"
	_mate.visible = set_data.has("mate")
	if (was_focused == _top and not _top.visible) or (was_focused == _mate and not _mate.visible) or (was_focused and _card_bar.is_ancestor_of(was_focused)):
		_focus[2].grab_focus()
	_mate.text = set_data.get("link", "")
	_summary.text = set_data.caption
	_backdrop.texture = null
	Art.show_on(_backdrop, "boxes/" + id.to_lower())
	_start_loading()
	_focus.resize(5)
	if _top.visible:
		_focus.append(_top)
	if _mate.visible:
		_focus.append(_mate)
	for old: Node in _card_bar.get_children():
		_card_bar.remove_child(old)
		old.queue_free()
	var ids: Array = set_data.ids
	for i in mini(4, ids.size()):
		var key: String = ids[i]
		var button := _button(_card_bar, "", _show_card.bind(key))
		button.name = "Reference_" + key
		button.custom_minimum_size = Vector2(maxf(135, _target), 185)
		button.tooltip_text = key + "  " + Showcase.printed_title(key)
		button.accessibility_name = button.tooltip_text
		var picture := TextureRect.new()
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.mouse_filter = MOUSE_FILTER_IGNORE
		button.add_child(picture)
		picture.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		picture.offset_left = 5
		picture.offset_right = -5
		picture.offset_top = 5
		picture.offset_bottom = -5
		Showcase.render_card(picture, key, true)
	for i in _focus.size():
		_focus[i].focus_next = _focus[i].get_path_to(_focus[(i + 1) % _focus.size()])
		_focus[i].focus_previous = _focus[i].get_path_to(_focus[i - 1])
		_focus[i].focus_neighbor_top = _focus[i].focus_previous
		_focus[i].focus_neighbor_bottom = _focus[i].focus_next

func _show_card(id: String) -> void:
	Showcase.open(self, id, SETS[_series].ids, "", "boxes/" + _series.to_lower())

func _step(direction: int) -> void:
	var keys := SETS.keys()
	_select(str(keys[posmod(keys.find(_series) + direction, keys.size())]))

func _set_hint() -> void:
	_reset.text = "复位"
	_top.text = "看陈列盒" if _case.on_lid else "看盒顶"
	_top.disabled = not _case.lid
	_flat.text = "看陈列盒" if _case.flat and not _case.on_lid else "看盒绘"
	_hint.text = "完整盒绘" if _case.flat else "拖动盒子查看盒顶和侧面"
	if _case.on_lid:
		_hint.text = "完整盒顶原画"
	if _series == "SD":
		_flat.text = "看三个盒" if _case.flat else "拼合原画"
		_hint.text = "三盒背面连作一幅" if _case.flat else "拖动转盒，点「拼合原画」看全景"
	_reset.disabled = _case.flat
	_case.mouse_default_cursor_shape = CURSOR_ARROW if _case.flat else CURSOR_DRAG

func _start_loading() -> void:
	_timer.start(6.0)
	_case.change(_series)
	_set_hint()
	Motion.reveal(_case, 0.52)
	_flat.disabled = not _case.front

func _ready_to_view() -> void:
	_timer.stop()
	_flat.disabled = false
	_set_hint()

func _offer_retry() -> void:
	if not _case.front or not _case.lid:
		_reset.text = "重新加载"
		_hint.text = "盒绘还没有载入完成"
		_reset.disabled = false
		_flat.disabled = not _case.front

func _toggle_lid() -> void:
	_case.show_art(not _case.on_lid, true)
	_set_hint()

func _toggle() -> void:
	_case.show_art(not _case.flat or _case.on_lid)
	_set_hint()
	_offer_retry()

func _reset_pose() -> void:
	if _case.front and _case.lid:
		_case.rotate_to(DisplayCase.REST)
	else:
		_start_loading()

func _input(event: InputEvent) -> void:
	if is_queued_for_deletion() or has_node("PrintShowcase"):
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		get_viewport().set_input_as_handled()
		_step(-1 if event.is_action_pressed("ui_left") else 1)

func _close() -> void:
	if _prior:
		var target := _prior.get_ref() as Control
		if target and target.is_visible_in_tree():
			target.grab_focus()
	hide()
	queue_free()
