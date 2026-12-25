class_name UITheme
extends RefCounted

const GameSettingsRef = preload("res://core/GameSettings.gd")

const THEME_ORDER: Array[String] = [
	"samsara",
	"rebel",
	"sanctuary",
	"mecha",
	"genki",
	"phantom",
]

const THEMES: Dictionary = {
	"samsara": {
		"id": "samsara",
		"name": "映界星穹",
		"faction": "永恒之轮 · 经典星轨",
		"desc": "深海星蓝与圣典鎏金，重现映界轮回的经典视觉基调。",
		"sample_card": "M1-01",
		"bg_deep": Color("06101c"),
		"panel_bg": Color(0.043, 0.086, 0.137, 0.90),
		"panel_elevated": Color(0.068, 0.128, 0.196, 0.96),
		"input_bg": Color(0.032, 0.065, 0.106, 0.96),
		"btn_bg": Color(0.086, 0.155, 0.225, 0.96),
		"btn_hover": Color(0.135, 0.245, 0.335, 1.0),
		"btn_pressed": Color(0.055, 0.105, 0.155, 1.0),
		"border": Color(0.32, 0.47, 0.56, 0.72),
		"accent": Color("e4b96b"),
		"accent_bright": Color("ffe2a4"),
		"accent_soft": Color(0.89, 0.73, 0.42, 0.26),
		"secondary": Color("69c4d6"),
		"text": Color("edf3f7"),
		"text_muted": Color("9ab2c2"),
		"primary_text": Color("141008"),
		"danger": Color("d94f4f"),
		"success": Color("54d17a"),
		"shader_dark": Color(0.032, 0.063, 0.100),
		"shader_light": Color(0.110, 0.230, 0.280),
		"shader_top": Color(0.320, 0.085, 0.025),
		"shader_bottom": Color(0.040, 0.120, 0.150),
		"shader_ring": Color(0.340, 0.210, 0.065),
		"bar_bg": Color("081321d9"),
		"side_bg": Color("091321"),
		"footer_bg": Color("060f19bb"),
	},
	"rebel": {
		"id": "rebel",
		"name": "反抗军 · 赤炎鬼莲",
		"faction": "鬼莲小队 · 萨卡与赤炎战团",
		"desc": "曜石赤黑配烈焰熔金，炽热凌厉的反抗军战旗风格。",
		"sample_card": "M1-07",
		"bg_deep": Color("15080a"),
		"panel_bg": Color(0.118, 0.047, 0.055, 0.91),
		"panel_elevated": Color(0.168, 0.068, 0.075, 0.96),
		"input_bg": Color(0.085, 0.032, 0.039, 0.96),
		"btn_bg": Color(0.185, 0.078, 0.082, 0.96),
		"btn_hover": Color(0.285, 0.118, 0.105, 1.0),
		"btn_pressed": Color(0.115, 0.045, 0.048, 1.0),
		"border": Color(0.62, 0.27, 0.22, 0.78),
		"accent": Color("f08a4b"),
		"accent_bright": Color("ffd09e"),
		"accent_soft": Color(0.94, 0.54, 0.29, 0.28),
		"secondary": Color("ff6b57"),
		"text": Color("faeee9"),
		"text_muted": Color("c9a299"),
		"primary_text": Color("1a0a06"),
		"danger": Color("ff5757"),
		"success": Color("6bd985"),
		"shader_dark": Color(0.095, 0.032, 0.038),
		"shader_light": Color(0.260, 0.092, 0.078),
		"shader_top": Color(0.450, 0.145, 0.040),
		"shader_bottom": Color(0.180, 0.045, 0.055),
		"shader_ring": Color(0.480, 0.220, 0.060),
		"bar_bg": Color("17090cd9"),
		"side_bg": Color("14080a"),
		"footer_bg": Color("100608bb"),
	},
	"sanctuary": {
		"id": "sanctuary",
		"name": "希望圣域 · 天使",
		"faction": "希望圣域 · 圣童与九大天使长",
		"desc": "圣堂靛蓝与晨曦白金，庄严通透的神圣光辉质感。",
		"sample_card": "M1-80",
		"bg_deep": Color("0c1322"),
		"panel_bg": Color(0.082, 0.114, 0.185, 0.90),
		"panel_elevated": Color(0.118, 0.160, 0.248, 0.96),
		"input_bg": Color(0.060, 0.086, 0.145, 0.96),
		"btn_bg": Color(0.130, 0.178, 0.270, 0.96),
		"btn_hover": Color(0.195, 0.260, 0.375, 1.0),
		"btn_pressed": Color(0.085, 0.118, 0.185, 1.0),
		"border": Color(0.58, 0.68, 0.84, 0.74),
		"accent": Color("f5dc93"),
		"accent_bright": Color("fff6d1"),
		"accent_soft": Color(0.96, 0.86, 0.58, 0.28),
		"secondary": Color("8fd0ff"),
		"text": Color("f6f8fc"),
		"text_muted": Color("b5c4db"),
		"primary_text": Color("141720"),
		"danger": Color("e86464"),
		"success": Color("6ce096"),
		"shader_dark": Color(0.068, 0.095, 0.165),
		"shader_light": Color(0.175, 0.245, 0.360),
		"shader_top": Color(0.360, 0.310, 0.145),
		"shader_bottom": Color(0.095, 0.175, 0.280),
		"shader_ring": Color(0.460, 0.400, 0.210),
		"bar_bg": Color("0e1628d9"),
		"side_bg": Color("0d1424"),
		"footer_bg": Color("0a101dbb"),
	},
	"mecha": {
		"id": "mecha",
		"name": "星武装机",
		"faction": "M8 星武装机 · 苍穹铁翼",
		"desc": "深空钛黑配能源青电与战术琥珀，冷峻精密的机甲 HUD。",
		"sample_card": "M8-03",
		"bg_deep": Color("050e17"),
		"panel_bg": Color(0.036, 0.082, 0.125, 0.92),
		"panel_elevated": Color(0.056, 0.125, 0.185, 0.97),
		"input_bg": Color(0.025, 0.058, 0.092, 0.97),
		"btn_bg": Color(0.068, 0.145, 0.210, 0.96),
		"btn_hover": Color(0.100, 0.235, 0.325, 1.0),
		"btn_pressed": Color(0.042, 0.095, 0.140, 1.0),
		"border": Color(0.22, 0.68, 0.82, 0.78),
		"accent": Color("47daf5"),
		"accent_bright": Color("b3f5ff"),
		"accent_soft": Color(0.28, 0.85, 0.96, 0.24),
		"secondary": Color("f5aa3c"),
		"text": Color("e9f7fc"),
		"text_muted": Color("8db6c7"),
		"primary_text": Color("04141c"),
		"danger": Color("ff5c6c"),
		"success": Color("45e39e"),
		"shader_dark": Color(0.024, 0.058, 0.095),
		"shader_light": Color(0.075, 0.205, 0.275),
		"shader_top": Color(0.055, 0.240, 0.330),
		"shader_bottom": Color(0.040, 0.115, 0.185),
		"shader_ring": Color(0.120, 0.380, 0.460),
		"bar_bg": Color("05101cd9"),
		"side_bg": Color("06111c"),
		"footer_bg": Color("040c15bb"),
	},
	"genki": {
		"id": "genki",
		"name": "元气幻兽",
		"faction": "翡翠森境 · 灵兽与自然之风",
		"desc": "幽林苍翠与晨露琥珀，生机盎然的灵兽秘境氛围。",
		"sample_card": "M1-50",
		"bg_deep": Color("071510"),
		"panel_bg": Color(0.047, 0.112, 0.086, 0.90),
		"panel_elevated": Color(0.072, 0.160, 0.122, 0.96),
		"input_bg": Color(0.034, 0.082, 0.062, 0.96),
		"btn_bg": Color(0.085, 0.185, 0.138, 0.96),
		"btn_hover": Color(0.130, 0.275, 0.198, 1.0),
		"btn_pressed": Color(0.055, 0.122, 0.090, 1.0),
		"border": Color(0.32, 0.64, 0.45, 0.76),
		"accent": Color("eab952"),
		"accent_bright": Color("ffe59e"),
		"accent_soft": Color(0.92, 0.73, 0.32, 0.26),
		"secondary": Color("6be39b"),
		"text": Color("eef9f2"),
		"text_muted": Color("99c2aa"),
		"primary_text": Color("101708"),
		"danger": Color("e8615a"),
		"success": Color("64e38e"),
		"shader_dark": Color(0.032, 0.088, 0.065),
		"shader_light": Color(0.098, 0.245, 0.165),
		"shader_top": Color(0.280, 0.215, 0.045),
		"shader_bottom": Color(0.045, 0.180, 0.120),
		"shader_ring": Color(0.320, 0.270, 0.080),
		"bar_bg": Color("071711d9"),
		"side_bg": Color("081611"),
		"footer_bg": Color("05110cbb"),
	},
	"phantom": {
		"id": "phantom",
		"name": "幻典战灵",
		"faction": "秘境星纹 · 幻典与魔导书",
		"desc": "暮夜靛紫配星辰秘金，优雅神秘的魔导典籍美学。",
		"sample_card": "M8-29",
		"bg_deep": Color("0e0819"),
		"panel_bg": Color(0.088, 0.055, 0.145, 0.91),
		"panel_elevated": Color(0.128, 0.082, 0.205, 0.96),
		"input_bg": Color(0.062, 0.038, 0.105, 0.96),
		"btn_bg": Color(0.142, 0.092, 0.230, 0.96),
		"btn_hover": Color(0.215, 0.142, 0.335, 1.0),
		"btn_pressed": Color(0.092, 0.058, 0.155, 1.0),
		"border": Color(0.56, 0.39, 0.78, 0.78),
		"accent": Color("dfb4ff"),
		"accent_bright": Color("f6e4ff"),
		"accent_soft": Color(0.87, 0.71, 1.0, 0.26),
		"secondary": Color("f0c775"),
		"text": Color("f5effc"),
		"text_muted": Color("b8a2d4"),
		"primary_text": Color("170b24"),
		"danger": Color("f05b78"),
		"success": Color("6ce0a6"),
		"shader_dark": Color(0.065, 0.038, 0.115),
		"shader_light": Color(0.185, 0.115, 0.295),
		"shader_top": Color(0.280, 0.120, 0.360),
		"shader_bottom": Color(0.095, 0.075, 0.215),
		"shader_ring": Color(0.360, 0.220, 0.420),
		"bar_bg": Color("0f081cd9"),
		"side_bg": Color("0d0718"),
		"footer_bg": Color("0a0513bb"),
	},
}

static var _theme_cache: Dictionary = {}
static var _font: Font = null

static func get_palette(theme_id: String = "") -> Dictionary:
	var id := theme_id if not theme_id.is_empty() else GameSettingsRef.get_theme_id()
	if not THEMES.has(id):
		id = "samsara"
	return THEMES[id]

static func _get_font() -> Font:
	if _font == null:
		if ResourceLoader.exists("res://subset.ttf"):
			_font = load("res://subset.ttf") as Font
		if _font == null:
			var sf := SystemFont.new()
			sf.font_names = PackedStringArray(["Noto Sans CJK SC", "Microsoft YaHei", "PingFang SC", "WenQuanYi Micro Hei"])
			sf.font_weight = 500
			_font = sf
	return _font

static func build_theme(theme_id: String = "") -> Theme:
	var p := get_palette(theme_id)
	var id: String = p.id
	if _theme_cache.has(id):
		return _theme_cache[id]

	var t := Theme.new()
	t.default_font = _get_font()
	t.default_font_size = 17

	var accent: Color = p.accent
	var accent_bright: Color = p.accent_bright
	var border: Color = p.border
	var text_col: Color = p.text
	var muted_col: Color = p.text_muted

	# Panel & PanelContainer
	var panel_sb := _box(p.panel_bg, border, 1, 10, Vector2(12, 10), Color(0, 0, 0, 0.35), 8)
	panel_sb.border_width_top = 2
	panel_sb.border_color = Color(accent, 0.55)
	t.set_stylebox("panel", "Panel", panel_sb)
	t.set_stylebox("panel", "PanelContainer", panel_sb)

	var card_sb := _box(p.panel_elevated, Color(accent, 0.45), 1, 12, Vector2(14, 12), Color(0, 0, 0, 0.42), 12)
	t.set_type_variation("CardPanel", "PanelContainer")
	t.set_stylebox("panel", "CardPanel", card_sb)

	# Standard Button
	var btn_normal := _box(p.btn_bg, border, 1, 8, Vector2(14, 8), Color(0, 0, 0, 0.22), 4)
	var btn_hover := _box(p.btn_hover, accent, 2, 8, Vector2(14, 8), Color(accent, 0.22), 6)
	var btn_pressed := _box(p.btn_pressed, accent_bright, 2, 8, Vector2(14, 8))
	var btn_disabled := _box(Color(p.btn_bg, 0.42), Color(border, 0.32), 1, 8, Vector2(14, 8))
	var btn_focus := _box(Color(0, 0, 0, 0), accent_bright, 2, 8, Vector2(0, 0))
	t.set_stylebox("normal", "Button", btn_normal)
	t.set_stylebox("hover", "Button", btn_hover)
	t.set_stylebox("pressed", "Button", btn_pressed)
	t.set_stylebox("disabled", "Button", btn_disabled)
	t.set_stylebox("focus", "Button", btn_focus)
	t.set_color("font_color", "Button", text_col)
	t.set_color("font_hover_color", "Button", accent_bright)
	t.set_color("font_pressed_color", "Button", accent_bright)
	t.set_color("font_disabled_color", "Button", Color(muted_col, 0.55))

	# Primary Button
	t.set_type_variation("Primary", "Button")
	var pri_normal := _box(accent, accent_bright, 1, 8, Vector2(16, 9), Color(accent, 0.25), 6)
	pri_normal.border_width_top = 2
	var pri_hover := _box(accent_bright, Color.WHITE, 2, 8, Vector2(16, 9), Color(accent, 0.38), 8)
	var pri_pressed := _box(accent.darkened(0.15), accent_bright, 2, 8, Vector2(16, 9))
	t.set_stylebox("normal", "Primary", pri_normal)
	t.set_stylebox("hover", "Primary", pri_hover)
	t.set_stylebox("pressed", "Primary", pri_pressed)
	t.set_color("font_color", "Primary", p.primary_text)
	t.set_color("font_hover_color", "Primary", p.primary_text)
	t.set_color("font_pressed_color", "Primary", p.primary_text)

	# Danger Button
	t.set_type_variation("Danger", "Button")
	var dng_normal := _box(Color(p.danger, 0.22), Color(p.danger, 0.78), 1, 8, Vector2(12, 7))
	var dng_hover := _box(Color(p.danger, 0.42), p.danger, 2, 8, Vector2(12, 7))
	t.set_stylebox("normal", "Danger", dng_normal)
	t.set_stylebox("hover", "Danger", dng_hover)
	t.set_stylebox("pressed", "Danger", dng_hover)
	t.set_color("font_color", "Danger", Color("ffd4d4"))
	t.set_color("font_hover_color", "Danger", Color.WHITE)

	# Ghost Button
	t.set_type_variation("Ghost", "Button")
	var ghost_normal := _box(Color(p.panel_bg, 0.35), Color(border, 0.45), 1, 8, Vector2(12, 7))
	var ghost_hover := _box(Color(p.btn_hover, 0.72), Color(accent, 0.75), 1, 8, Vector2(12, 7))
	t.set_stylebox("normal", "Ghost", ghost_normal)
	t.set_stylebox("hover", "Ghost", ghost_hover)
	t.set_stylebox("pressed", "Ghost", btn_pressed)

	# OptionButton & PopupMenu
	t.set_stylebox("normal", "OptionButton", btn_normal)
	t.set_stylebox("hover", "OptionButton", btn_hover)
	t.set_stylebox("pressed", "OptionButton", btn_pressed)
	t.set_color("font_color", "OptionButton", text_col)
	t.set_color("font_hover_color", "OptionButton", accent_bright)

	var popup_sb := _box(p.panel_elevated, Color(accent, 0.65), 1, 8, Vector2(8, 8), Color(0, 0, 0, 0.55), 12)
	var popup_hover := _box(p.accent_soft, accent, 1, 6, Vector2(8, 5))
	t.set_stylebox("panel", "PopupMenu", popup_sb)
	t.set_stylebox("hover", "PopupMenu", popup_hover)
	t.set_color("font_color", "PopupMenu", text_col)
	t.set_color("font_hover_color", "PopupMenu", accent_bright)

	# LineEdit & TextEdit
	var input_normal := _box(p.input_bg, Color(border, 0.85), 1, 8, Vector2(12, 8))
	var input_focus := _box(p.input_bg, accent, 2, 8, Vector2(12, 8), Color(accent, 0.18), 5)
	for cls_name: String in ["LineEdit", "TextEdit"]:
		t.set_stylebox("normal", cls_name, input_normal)
		t.set_stylebox("focus", cls_name, input_focus)
		t.set_color("font_color", cls_name, text_col)
		t.set_color("font_placeholder_color", cls_name, Color(muted_col, 0.72))
		t.set_color("caret_color", cls_name, accent_bright)
		t.set_color("selection_color", cls_name, Color(accent, 0.35))

	# TabContainer
	var tab_panel := _box(Color(p.panel_bg, 0.76), Color(border, 0.55), 1, 8, Vector2(8, 8))
	var tab_selected := _box(p.panel_elevated, accent, 1, 6, Vector2(16, 8))
	tab_selected.border_width_bottom = 0
	tab_selected.border_width_top = 3
	var tab_unselected := _box(Color(p.btn_bg, 0.55), Color(border, 0.4), 1, 6, Vector2(14, 8))
	t.set_stylebox("panel", "TabContainer", tab_panel)
	t.set_stylebox("tab_selected", "TabContainer", tab_selected)
	t.set_stylebox("tab_unselected", "TabContainer", tab_unselected)
	t.set_stylebox("tab_hovered", "TabContainer", btn_hover)
	t.set_color("font_selected_color", "TabContainer", accent_bright)
	t.set_color("font_unselected_color", "TabContainer", muted_col)

	# ScrollBars
	var scroll_track := _box(Color(p.input_bg, 0.45), Color(0, 0, 0, 0), 0, 5, Vector2(2, 2))
	var scroll_grab := _box(Color(border, 0.72), Color(0, 0, 0, 0), 0, 5, Vector2(3, 3))
	var scroll_grab_hl := _box(Color(accent, 0.88), Color(0, 0, 0, 0), 0, 5, Vector2(3, 3))
	for scls: String in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", scls, scroll_track)
		t.set_stylebox("grabber", scls, scroll_grab)
		t.set_stylebox("grabber_highlight", scls, scroll_grab_hl)
		t.set_stylebox("grabber_pressed", scls, scroll_grab_hl)

	# HSlider & ProgressBar
	var slider_bg := _box(p.input_bg, Color(border, 0.65), 1, 5, Vector2(0, 4))
	var slider_fill := _box(accent, accent_bright, 0, 5, Vector2(0, 4))
	t.set_stylebox("slider", "HSlider", slider_bg)
	t.set_stylebox("grabber_area", "HSlider", slider_fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", slider_fill)

	var prog_bg := _box(p.input_bg, Color(border, 0.65), 1, 6, Vector2(0, 0))
	var prog_fill := _box(accent, accent_bright, 0, 6, Vector2(0, 0))
	t.set_stylebox("background", "ProgressBar", prog_bg)
	t.set_stylebox("fill", "ProgressBar", prog_fill)

	# Labels & RichTextLabel & Separators
	t.set_color("font_color", "Label", text_col)
	t.set_color("default_color", "RichTextLabel", text_col)
	t.set_font_size("normal_font_size", "RichTextLabel", 17)
	var sep := StyleBoxLine.new()
	sep.color = Color(accent, 0.35)
	sep.thickness = 1
	t.set_stylebox("separator", "HSeparator", sep)

	_theme_cache[id] = t
	return t

static func apply_to(control: Control, theme_id: String = "") -> void:
	if not is_instance_valid(control):
		return
	control.theme = build_theme(theme_id)

static func _box(
	bg: Color,
	border: Color,
	border_w: int = 1,
	radius: int = 8,
	pad: Vector2 = Vector2(10, 6),
	shadow: Color = Color(0, 0, 0, 0),
	shadow_size: int = 0
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad.x
	sb.content_margin_right = pad.x
	sb.content_margin_top = pad.y
	sb.content_margin_bottom = pad.y
	if shadow_size > 0 and shadow.a > 0.0:
		sb.shadow_color = shadow
		sb.shadow_size = shadow_size
		sb.shadow_offset = Vector2(0, 3)
	return sb
