extends Control

const UIThemeRef := preload("res://core/UITheme.gd")
const GameSettingsRef := preload("res://core/GameSettings.gd")
const SettingsDialogRef := preload("res://scenes/SettingsDialog.gd")
const RulesHelpDialogRef := preload("res://scenes/RulesHelpDialog.gd")
const PackOpenerRef := preload("res://scenes/PackOpener.gd")
const Scans := preload("res://scenes/ScanArt.gd")
const HomeArtwork := preload("res://scenes/HomeArtwork.gd")
const Emblem := preload("res://scenes/EmblemButton.gd")
const ThemePicker := preload("res://scenes/HallThemePicker.gd")
const SafeFrame := preload("res://scenes/SafeFrame.gd")
const Showcase := preload("res://scenes/PrintShowcase.gd")
const BoxDisplay := preload("res://scenes/BoxDisplay.gd")
const AlbumBrowser := preload("res://scenes/AlbumBrowser.gd")
const WorldReader := preload("res://scenes/WorldReader.gd")
const Online := preload("res://scenes/OnlineGateway.gd")
const GOLD := Color("edcc8e")
const LIGHT := Color("fef8e9")

# These groups follow the prints, without implying that the people crossed paths.
const STUDIES := {
	"samsara": ["M1-149", "M1-80", "M1-82", "M1-83", "M1-133", "SP-148"],
	"rebel": ["M1-80", "M1-79", "G2-114", "M1-78", "M1-76"],
	"sanctuary": ["M2-51", "G2-116", "M1-150", "M2-96", "M10-93", "SP-14"],
	"mecha": ["M8-03", "M8-01", "M8-02", "M8-04", "M8-06", "M8-66", "M8-29", "M9-17", "M10-52"],
	"genki": ["M10-47", "M10-46", "M10-48"],
	"phantom": ["M8-18", "M8-74", "M8-20", "M9-83", "M9-27"],
}
const LANDSCAPES := {
	"samsara": ["映界星穹", "命运轮转 · 意象参考", "SP-148"],
	"rebel": ["荒原狙击", "圣骸兵装 · 业火", "M1-79"],
	"sanctuary": ["云巅圣堂", "希望圣域", "M10-93"],
	"mecha": ["天海夜航", "星武装机", "M8-06"],
	"genki": ["菌伞小径", "元气幻兽", "M10-47"],
	"phantom": ["卷中月", "幻想阅读器", "M8-74"],
}

var album_path := "user://album.cfg"
var album := ConfigFile.new()
var results: HBoxContainer
var count: Label
var series := "M1"
var difficulty := Level.new()

var _art := HomeArtwork.new()
var _safe := SafeFrame.new()
var _tools := HBoxContainer.new()
var _pages := VBoxContainer.new()
var _deck_chip := Label.new()
var _home_deck_name := ""
var _album_chip: Emblem
var _start: Emblem
var _info := Button.new()
var _hero := Label.new()
var _source := Label.new()
var _print := TextureRect.new()
var _retry := Button.new()
var _theme_menu: Emblem
var _branches: Array[Button] = []
var _dock := HBoxContainer.new()
var _applied_skin := ""
var _landscape_toggle: Button
var _view_button: Button
var _clean := Button.new()
var _visible_key := ""
var _theme_id := ""
var _motion := true
var _navigating := false
const COLLECTIONS := {"ronia": 2, "blades": 3}
const EDICT_MARK := preload("res://assets/ui/edict.webp")
const STAR_SETS := [
	["heroes/mecha", "chapters/sortie", "realms/mecha"],
	["stories/dijie", "stories/chalk", "stories/liyin", "stories/huanluo"],
	["stories/nightstar", "stories/edict"],
	["stories/origin", "stories/oga", "stories/clone"]
]
const BRANCH_LOGOS := [
	preload("res://assets/ui/tiankui.webp"), preload("res://assets/ui/dijie.webp"),
	preload("res://assets/ui/ronia.webp"), preload("res://assets/ui/origin.webp")
]
const STAR_CAPTIONS := {
	"stories/nightstar": ["罗尼亚", "永夜星辉", "M1-93"],
	"stories/edict": ["罗尼亚", "执刃", "M2-53"],
	"stories/origin": ["阿尔法（原种）", "执刃", "CB-01"],
	"stories/oga": ["奥迦", "执刃", "G1-46"],
	"stories/clone": ["阿尔法", "执刃", "M2-52"],
	"heroes/mecha": ["轩辕星轮", "S·E·R·S", "M8-03"],
	"chapters/sortie": ["天魁", "S·E·R·S", "M8-04"],
	"realms/mecha": LANDSCAPES.mecha,
	"stories/dijie": ["地劫", "I·N", "M10-52"],
	"stories/chalk": ["阎沙华", "I·N", "SP-128"],
	"stories/liyin": ["离音", "I·N", "M10-50"],
	"stories/huanluo": ["幻罗", "I·N", "M10-51"]
}
const DARK_PRINTS := ["M10-52", "SP-128", "M10-50", "M10-51", "M10-95"]
var _star_controls := HBoxContainer.new()
var _star_logo := TextureRect.new()
var _star_pause: Button
var _rotation := Timer.new()
var _wing := -1
var _frame_index := 0
var _last_landscape := false
const HALL_MARKS := {
	"samsara": preload("res://assets/ui/samsara.webp"),
	"rebel": preload("res://assets/ui/rebel.webp"),
	"sanctuary": preload("res://assets/ui/sanctuary.webp")
}

# Keep the native menu and the touch picker, including keyboard navigation.
class Level extends OptionButton:
	var skin := ""

	func _ready() -> void:
		var empty := StyleBoxEmpty.new()
		for key: String in ["normal", "hover", "focus", "pressed", "disabled", "hover_pressed"]:
			add_theme_stylebox_override(key, empty)
		for key: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
			add_theme_color_override(key, Color.TRANSPARENT)
		var clear := AtlasTexture.new()
		clear.atlas = Emblem.ICONS
		clear.region = Rect2(0, 0, 1, 1)
		add_theme_icon_override("arrow", clear)

	func _draw() -> void:
		if selected < 0:
			return
		var active := is_hovered() or has_focus(true) or is_pressed()
		var gold := Color.WHITE if active else Emblem.accent(skin)
		var ink := Emblem.enamel(skin).darkened(0.10 if active else 0.42)
		var x := size.x
		var y := size.y * 0.5
		var cut := 19.0
		var half := minf(43, y - 1)
		var frame := PackedVector2Array([Vector2(0,y), Vector2(cut,y-half), Vector2(x-cut,y-half),
			Vector2(x,y), Vector2(x-cut,y+half), Vector2(cut,y+half), Vector2(0,y)])
		var top := ink.lerp(gold, 0.19)
		draw_polygon(frame.slice(0, 6), PackedColorArray([ink, top, top, ink, ink, ink]))
		draw_polyline(frame, Color(gold, 1 if active else 0.6), 2.2, true)
		var font := get_theme_font("font")
		var pts := 32
		var label_y := y + 8 + (font.get_ascent(pts) - font.get_descent(pts)) * 0.5
		draw_string(font, Vector2(0, label_y), get_item_text(selected), HORIZONTAL_ALIGNMENT_CENTER, x - 15, pts, LIGHT)
		for i in 3:
			var pos := Vector2(x * 0.5 - 8 + (i - 1) * 22, y - 21)
			var gem := PackedVector2Array([pos + Vector2.UP * 7, pos + Vector2.RIGHT * 6,
				pos + Vector2.DOWN * 7, pos + Vector2.LEFT * 6])
			draw_colored_polygon(gem, Color(gold, 1 if i <= selected else 0.29))
		var tip := Vector2(x - 42, y + 4)
		draw_polyline(PackedVector2Array([tip - Vector2(10, 5), tip + Vector2(0, 5), tip + Vector2(10, -5)]), gold, 4, true)

func _ready() -> void:
	preload("res://scenes/WebTouchCancel.gd").install(self)
	GameSettingsRef.load_settings()
	CardDatabase.initialize()
	Scans.setup()
	UIThemeRef.apply_to(self)
	var profile := _read_web_profile()
	if profile.is_empty():
		album.load(album_path)
	else:
		album_path = _album_path_for_profile(profile)
		var owned: Dictionary = JSON.parse_string(str(JavaScriptBridge.eval("JSON.stringify(window.ewAlbum || {})")))
		for code: String in owned:
			album.set_value("owned", code, int(owned[code]))

	_art.name = "Backdrop"
	add_child(_art)
	_art.displayed.connect(_set_caption)
	_art.unavailable.connect(_offer_retry)
	_safe.name = "Hall"
	add_child(_safe)
	_rotation.one_shot = true
	add_child(_rotation)
	_rotation.timeout.connect(_advance_star.bind(true))
	_build_top_bar()
	_build_actions()
	_build_attribution()
	_build_dock()
	_build_clean_view()
	_fit_touch_targets()
	get_viewport().size_changed.connect(_fit_touch_targets)
	_refresh_status_chips()
	var bus := get_node_or_null("/root/EventBus")
	if bus:
		bus.settings_changed.connect(_settings_changed)
	_settings_changed()
	if Online.available() and Online.invited():
		_open_online.call_deferred("lobby")
	if _motion:
		_safe.create_tween().tween_property(_safe, "modulate:a", 1.0, 0.28 * GameSettingsRef.get_anim_scale()).from(0.16)

func _place(node: Control, left: float, top: float, right: float, bottom: float) -> void:
	_safe.add_child(node)
	node.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	node.anchor_left = left
	node.anchor_top = top
	node.anchor_right = right
	node.anchor_bottom = bottom

func _build_top_bar() -> void:
	_tools.name = "Utilities"
	_place(_tools, 0.045, 0.012, 0.961, 0.113)
	_tools.draw.connect(_draw_header)
	_tools.sort_children.connect(_tools.queue_redraw)
	_tools.add_theme_constant_override("separation", 16)
	var stat := HBoxContainer.new()
	stat.mouse_filter = MOUSE_FILTER_IGNORE
	stat.size_flags_horizontal = SIZE_EXPAND_FILL
	stat.add_theme_constant_override("separation", 20)
	_tools.add_child(stat)
	_label(stat, "出战", 24, GOLD)
	_deck_chip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_deck_chip.add_theme_font_size_override("font_size", 25)
	_deck_chip.add_theme_color_override("font_color", LIGHT)
	_shadow(_deck_chip)
	_deck_chip.size_flags_horizontal = SIZE_EXPAND_FILL
	_deck_chip.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	stat.add_child(_deck_chip)
	_album_chip = Emblem.make(stat, "Collection", "收藏册", "collection", Emblem.Kind.TOOL, _open_collection, Vector2(243, 82)) as Emblem
	_album_chip.tooltip_text = "查看收藏册和异画"
	var gutter := Control.new()
	gutter.custom_minimum_size.x = 18
	_tools.add_child(gutter)
	if Online.available():
		Emblem.make(_tools, "Nickname", "昵称", "portrait", Emblem.Kind.TOOL, _open_online.bind("profile"), Vector2(146, 80))
	Emblem.make(_tools, "Rules", "规则", "book", Emblem.Kind.TOOL, _rules, Vector2(150, 80))
	Emblem.make(_tools, "Settings", "设置", "settings", Emblem.Kind.TOOL, _settings, Vector2(150, 80))

	_view_button = Emblem.make(_tools, "CleanView", "欣赏原画", "view", Emblem.Kind.LINK, _clean_mode.bind(true), Vector2(94, 85))
	_view_button.tooltip_text = "隐藏界面，点击画面或按 Esc 返回"

func _build_actions() -> void:
	_pages.name = "Play"
	_place(_pages, 0.05, 0.147, 0.39, 0.8)
	_pages.add_theme_constant_override("separation", 19)
	_pages.alignment = BoxContainer.ALIGNMENT_CENTER
	var banner := VBoxContainer.new()
	banner.add_theme_constant_override("separation", -4)
	banner.name = "Banner"
	_pages.add_child(banner)
	_star_logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_star_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_star_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_star_logo.custom_minimum_size.y = 212
	_star_logo.mouse_filter = MOUSE_FILTER_IGNORE
	_pages.add_child(_star_logo)
	var title := _label(banner, "永恒之轮", 123, LIGHT)
	title.name = "Title"
	title.add_theme_font_override("font", UIThemeRef.title_font())
	_shadow(title, 10)
	var sub := _label(banner, "E T E R N A L    S A M S A R A", 26, GOLD)
	_shadow(sub)
	var rule := Control.new()
	banner.add_child(rule)
	rule.custom_minimum_size.y = 82
	rule.draw.connect(_draw_rule.bind(rule))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	_pages.add_child(row)
	_start = Emblem.make(row, "Start", "人机对战", "swords", Emblem.Kind.FILL, _play.bind(true), Vector2(364, 121)) as Emblem
	_start.size_flags_horizontal = SIZE_EXPAND_FILL
	difficulty.name = "Difficulty"
	difficulty.custom_minimum_size = Vector2(203, 108)
	difficulty.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	difficulty.accessibility_name = "对手难度"
	difficulty.tooltip_text = "更改人机对战难度"
	difficulty.add_theme_font_size_override("font_size", 30)
	difficulty.alignment = HORIZONTAL_ALIGNMENT_CENTER
	for text: String in ["入门", "标准", "进阶"]:
		difficulty.add_item(text)
	var popup := difficulty.get_popup()
	popup.add_theme_font_size_override("font_size", 29)
	popup.add_theme_constant_override("v_separation", 35)
	difficulty.item_selected.connect(_difficulty_changed)
	row.add_child(difficulty)
	preload("res://scenes/TouchChoices.gd").bind(self, difficulty, "对手难度", 3)
	var lower := HBoxContainer.new()
	lower.add_theme_constant_override("separation", 16)
	_pages.add_child(lower)
	if Online.available():
		var online := Emblem.make(lower, "Multiplayer", "多人模式", "party", Emblem.Kind.PLATE, _open_online.bind("lobby"), Vector2(200, 96))
		online.size_flags_horizontal = SIZE_EXPAND_FILL
	var story := Emblem.make(lower, "Story", "剧情章节", "story", Emblem.Kind.PLATE, _go.bind("StoryMode"), Vector2(200, 96))
	var local := Emblem.make(lower, "Practice", "双控练习", "practice", Emblem.Kind.PLATE, _play.bind(false), Vector2(200, 96))
	story.size_flags_horizontal = SIZE_EXPAND_FILL
	local.size_flags_horizontal = SIZE_EXPAND_FILL
	_star_controls.name = "PaintingControls"
	_star_controls.add_theme_constant_override("separation", 6)
	_pages.add_child(_star_controls)
	for i in 2:
		var pick := Emblem.make(_star_controls, ["FirstView", "SecondView"][i], ["天魁", "地劫"][i], "", Emblem.Kind.VIEW, _pick_view.bind(i == 1), Vector2(126, 82))
		_branches.append(pick)
	_landscape_toggle = Emblem.make(_star_controls, "SwitchPainting", "下一幅", "next", Emblem.Kind.VIEW, _swap, Vector2(150, 82))
	_star_pause = Emblem.make(_star_controls, "Rotation", "暂停轮播", "pause", Emblem.Kind.VIEW, _toggle_auto, Vector2(154, 82))
	for node: Button in _star_controls.get_children():
		node.size_flags_horizontal = SIZE_EXPAND_FILL

func _draw_rule(line: Control) -> void:
	var y := line.size.y * 0.48
	var x := line.size.x
	line.draw_line(Vector2(0,y), Vector2(x * 0.74, y), Color(GOLD, 0.7), 1.8, true)
	var gem := Vector2(x * 0.77, y)
	line.draw_colored_polygon(PackedVector2Array([gem + Vector2.UP * 9, gem + Vector2.RIGHT * 11, gem + Vector2.DOWN * 9, gem + Vector2.LEFT * 11]), GOLD)
	line.draw_line(Vector2(x * 0.8, y), Vector2(x, y), Color(GOLD, 0.55), 1.6, true)

func _build_attribution() -> void:
	_info.name = "StudyCards"
	_place(_info, 0.573, 0.635, 0.958, 0.796)
	_info.flat = true
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		_info.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var underlay := TextureRect.new()
	underlay.mouse_filter = MOUSE_FILTER_IGNORE
	underlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var tint := GradientTexture2D.new()
	tint.width = 512
	tint.height = 220
	tint.fill = GradientTexture2D.FILL_RADIAL
	tint.fill_from = Vector2(0.5, 0.5)
	tint.fill_to = Vector2(1.0, 0.5)
	tint.gradient = Gradient.new()
	tint.gradient.offsets = PackedFloat32Array([0, 0.34, 0.60, 0.83, 1])
	tint.gradient.colors = PackedColorArray([Color("06101ecc"),Color("06101eab"),Color("06101e65"),Color("06101e10"),Color("06101e00")])
	underlay.texture = tint
	_info.add_child(underlay)
	underlay.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	underlay.offset_left = -38
	underlay.offset_right = 100
	underlay.offset_top = -65
	underlay.offset_bottom = 60
	_info.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_info.pressed.connect(_open_study)
	_info.hide()
	var list := HBoxContainer.new()
	_info.add_child(list)
	list.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	list.alignment = BoxContainer.ALIGNMENT_END
	list.add_theme_constant_override("separation", 19)
	var lines := VBoxContainer.new()
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	list.add_child(lines)
	for label: Label in [_hero, _source]:
		lines.add_child(label)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		label.add_theme_font_size_override("font_size", 45 if label == _hero else 24)
		label.add_theme_color_override("font_color", LIGHT if label == _hero else GOLD)
		_shadow(label)
	_print.name = "Reference"
	_print.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_print.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_print.custom_minimum_size.x = 112
	list.add_child(_print)
	for node: Control in [list, lines, _hero, _source, _print]:
		node.mouse_filter = MOUSE_FILTER_IGNORE
	_place(_retry, 0.787, 0.689, 0.96, 0.781)
	_retry.name = "RetryArt"
	_retry.text = "重新载入插画"
	_retry.add_theme_font_size_override("font_size", 27)
	_retry.pressed.connect(_retry_art)
	_retry.hide()

func _build_dock() -> void:
	_dock.name = "Dock"
	_place(_dock, 0.032, 0.832, 0.968, 0.976)
	_dock.add_theme_constant_override("separation", 0)
	_dock.draw.connect(_draw_dock)
	_dock.sort_children.connect(_dock.queue_redraw)
	for item: Array in [
		["Deck", "卡组构筑", "deck", _go.bind("DeckBuilder")],
		["Presets", "AI 预组", "presets", _go.bind("AIPresets")],
		["Packs", "开包收藏", "pack", _open_pack_simulator],
		["Worlds", "世界档案", "archive", _open_world],
		["Gallery", "异画鉴赏", "gallery", _open_gallery],
	]:
		var link := Emblem.make(_dock, item[0], item[1], item[2], Emblem.Kind.DOCK, item[3], Vector2(202, 116))
		link.size_flags_horizontal = SIZE_EXPAND_FILL
	_theme_menu = Emblem.make(_dock, "ChooseTheme", "主题", "samsara", Emblem.Kind.THEME, _open_themes, Vector2(248, 116)) as Emblem
	_theme_menu.size_flags_horizontal = SIZE_EXPAND_FILL

func _draw_header() -> void:
	var ink := Emblem.enamel(_applied_skin).darkened(0.62)
	var edge := Emblem.accent(_applied_skin)
	var width := _tools.size.x
	var y := _tools.size.y * 0.5
	var end := width + 4
	var clear := Color(ink, 0)
	var fill := Color(ink, 0.81)
	_tools.draw_polygon(PackedVector2Array([Vector2(-38,y-39), Vector2(end-39,y-39), Vector2(end,y),
		Vector2(end-39,y+39), Vector2(-38,y+39)]), PackedColorArray([clear, fill, fill, fill, clear]))
	_tools.draw_polyline(PackedVector2Array([Vector2(0,y+39), Vector2(end-39,y+39), Vector2(end,y),
		Vector2(end-39,y-39), Vector2(end-138,y-39)]), Color(edge, 0.63), 1.8, true)
	for i in range(2, _tools.get_child_count()):
		var x := (_tools.get_child(i) as Control).position.x - 8.0
		_tools.draw_line(Vector2(x,y-17), Vector2(x,y+17), Color(edge, 0.54), 2.0, true)


func _draw_dock() -> void:
	var edge := Emblem.accent(_applied_skin)
	var ink := Emblem.enamel(_applied_skin).darkened(0.69)
	var w := _dock.size.x
	var h := _dock.size.y
	var middle := h * 0.5
	var shine := ink.lerp(edge, 0.135)
	var cut := h * 0.23
	var border := PackedVector2Array([Vector2(0,middle), Vector2(cut,5), Vector2(w-cut,5), Vector2(w,middle),
		Vector2(w-cut,h-5), Vector2(cut,h-5)])
	_dock.draw_polygon(border, PackedColorArray([ink, shine, shine, ink, ink, ink]))
	_dock.draw_polyline(border.slice(0, 4), Color(edge, 0.92), 2.8, true)
	_dock.draw_polyline(PackedVector2Array([border[3], border[4], border[5], border[0]]), Color(edge, 0.52), 2.2, true)
	for sign_x: int in [-1, 1]:
		var origin := Vector2(w if sign_x == -1 else 0.0, middle)
		for sign_y: int in [-1, 1]:
			var corner := origin + Vector2(sign_x * (cut + 8), sign_y * (middle - 14))
			_dock.draw_polyline(PackedVector2Array([origin + Vector2(sign_x * 12,0), corner,
				corner + Vector2(sign_x * w * 0.19, 0)]), Color(edge, 0.48), 2.0, true)
		_gem(_dock, origin + Vector2(sign_x * 13, 0), edge, 10)
	for i in range(1, _dock.get_child_count()):
		var x := (_dock.get_child(i) as Control).position.x
		var point := Vector2(x, middle)
		for direction: int in [-1, 1]:
			var axis := Vector2(0, direction)
			_dock.draw_line(point + axis * 13, point + axis * h * 0.28, Color(edge, 0.49), 2.0, true)
		_gem(_dock, point, edge, 5)


func _gem(layer: Control, point: Vector2, edge: Color, radius: float) -> void:
	var up := Vector2(0, radius * 1.5)
	var side := Vector2(radius, 0)
	layer.draw_polygon(PackedVector2Array([point - up, point + side, point + up, point - side]),
		PackedColorArray([LIGHT, edge, edge.darkened(0.53), edge]))


func _open_themes() -> void:
	if has_node("ThemePicker") or _clean.visible or _navigating:
		return
	_rotation.stop()
	var picker := ThemePicker.new()
	picker.picked.connect(_choose_theme)
	picker.dismissed.connect(_close_themes)
	_safe.focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED
	add_child(picker)

func _close_themes(hide_focus: bool) -> void:
	_safe.focus_behavior_recursive = FOCUS_BEHAVIOR_INHERITED
	_theme_menu.grab_focus(hide_focus)
	_schedule_star()

func _fit_touch_targets() -> void:
	var target := SafeFrame.touch_target(get_viewport())
	for control: Node in _safe.find_children("*", "BaseButton", true, false):
		var button := control as BaseButton
		if not button.has_meta("design_minimum"):
			button.set_meta("design_minimum", button.custom_minimum_size)
		var original: Vector2 = button.get_meta("design_minimum")
		button.custom_minimum_size = original.max(Vector2.ONE * target)
	difficulty.get_popup().add_theme_constant_override("v_separation", maxi(35, int(target) - 32))

func _build_clean_view() -> void:
	_clean.name = "RestoreInterface"
	_clean.accessibility_name = "返回大厅"
	_clean.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_clean.pressed.connect(_clean_mode.bind(false))
	for state: String in ["normal", "hover", "focus", "pressed"]:
		_clean.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	add_child(_clean)
	_clean.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_clean.hide()

func _clean_mode(enabled: bool) -> void:
	_safe.visible = not enabled
	_art.clean(enabled)
	_clean.visible = enabled
	if enabled:
		_clean.grab_focus()
	else:
		_view_button.grab_focus()

func _input(event: InputEvent) -> void:
	if _clean.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_clean_mode(false)

func _shadow(label: Label, radius: int = 5) -> void:
	label.add_theme_color_override("font_shadow_color", Color("03070cce"))
	label.add_theme_constant_override("shadow_outline_size", radius)
	label.add_theme_constant_override("shadow_offset_y", 3)
	label.add_theme_constant_override("shadow_offset_x", 0)

func _settings_changed() -> void:
	difficulty.select(clampi(int(GameSettingsRef.get_val("default_difficulty", 1)), 0, 2))
	var motion := not bool(GameSettingsRef.get_val("reduce_motion", false))
	if _motion != motion:
		_motion = motion
		_art.set_motion()
	var p := UIThemeRef.get_palette()
	var landscape := bool(GameSettingsRef.get_val("lobby_landscape", false))
	var key := ("realms/" if landscape else "heroes/") + str(p.id)
	var changed := _theme_id != str(p.id)
	if changed:
		_theme_id = p.id
		UIThemeRef.apply_to(self, _theme_id)
		_theme_menu.set_badge(_theme_id)
		_theme_menu.accessibility_name = "切换主题，当前" + str(p.name)
		_theme_menu.tooltip_text = _theme_menu.accessibility_name
	var star := _theme_id == "mecha"
	var wing := int(bool(GameSettingsRef.get_val("star_dijie", false))) if star else int(COLLECTIONS.get(_theme_id, -1))
	var paired := HALL_MARKS.has(_theme_id)
	var illustrated := wing >= 0 or paired
	_tools.anchor_right = (0.66 if Online.available() else 0.575) if illustrated else 0.961
	_star_logo.visible = illustrated
	_pages.get_node("Banner").visible = not illustrated
	_star_pause.visible = illustrated and _motion
	if changed or wing != _wing:
		_wing = wing
		_frame_index = 0
		if wing >= 0:
			var remembered := int(GameSettingsRef.get_val(_theme_id + "_frame", -1)) if COLLECTIONS.has(_theme_id) else -1
			if remembered >= 0 and remembered < STAR_SETS[wing].size():
				_frame_index = remembered
			elif _motion and _auto_enabled():
				_frame_index = randi_range(0, 1 if wing == 0 else STAR_SETS[wing].size() - 1)
	elif paired and landscape == _last_landscape:
		key = _visible_key
		landscape = key.begins_with("realms/")
	if wing >= 0:
		if wing == 0 and landscape != _last_landscape:
			_frame_index = 2 if landscape else 0
		key = STAR_SETS[wing][_frame_index]
	for i in _branches.size():
		_branches[i].visible = star
		_branches[i].set("selected", i == wing)
	_star_pause.set("caption", ("暂停" if star else "暂停轮播") if _auto_enabled() else ("轮播" if star else "自动轮播"))
	_star_pause.set("mark", "pause" if _auto_enabled() else "resume")
	_last_landscape = bool(GameSettingsRef.get_val("lobby_landscape", false))
	_landscape_toggle.set("caption", "下一幅" if wing >= 0 else "看人物" if landscape else "看场景")
	_landscape_toggle.set("mark", "next" if wing >= 0 else "portrait" if landscape else "scene")
	_schedule_star()
	_present(key)

func _apply_painting_skin(key: String) -> void:
	var skin := _theme_id
	if _wing >= 0:
		skin = ["tiankui", "dijie", "ronia", "origin"][_wing]
		if key == "stories/edict":
			skin = "edict"
	if _applied_skin == skin:
		return
	_applied_skin = skin
	difficulty.skin = skin
	difficulty.queue_redraw()
	if skin in ["rebel", "genki", "phantom", "dijie"]:
		_start.set_badge(_theme_id)
	if _wing >= 0:
		_star_logo.texture = EDICT_MARK if skin == "edict" else BRANCH_LOGOS[_wing]
	else:
		_star_logo.texture = HALL_MARKS.get(_theme_id)
	for node: Node in _safe.find_children("*", "Button", true, false):
		if node is Emblem:
			node.hall_skin = skin
			node.queue_redraw()
	_tools.queue_redraw()
	_dock.queue_redraw()

func _present(key: String) -> void:
	if key != _visible_key:
		_visible_key = key
		_info.hide()
		_retry.hide()
		if _art.current_key.is_empty():
			_apply_painting_skin(key)
		_art.present(key)

func _set_caption(key: String) -> void:
	if key != _visible_key:
		return
	var p := UIThemeRef.get_palette()
	_apply_painting_skin(key)
	var scene: Array = LANDSCAPES.get(_theme_id, [])
	var landscape := key.begins_with("realms/")
	if _wing >= 0:
		scene = STAR_CAPTIONS[key]
		landscape = true
		_schedule_star()
	var name_parts := str(p.faction).split(" · ")
	var id := str(scene[2] if landscape else p.sample_card)
	var study := COLLECTIONS.has(_theme_id)
	_info.anchor_left = 0.778 if study else 0.573
	_info.anchor_right = 0.976 if study else 0.958
	_info.anchor_top = 0.033 if study else 0.635
	_info.anchor_bottom = 0.169 if study else 0.796
	_print.custom_minimum_size.x = 95 if study else 112
	_hero.add_theme_font_size_override("font_size", 32 if study else 45)
	_hero.text = scene[0] if landscape else name_parts[-1]
	if study:
		if _theme_id == "ronia":
			_hero.text = str(scene[1]) + "—罗尼亚"
		_source.text = id + "  查看实卡  ›"
	else:
		_source.text = "%s    /    %s    查看实卡  ›" % [scene[1] if landscape else name_parts[0], id]
	_info.accessibility_name = _hero.text + " · 查看实卡 " + id
	_info.set_meta("number", id)
	_info.show()
	_retry.hide()
	# Root may still be busy adding Home when a bundled painting is ready.
	_render_reference.call_deferred(id)
	if _motion:
		_info.create_tween().tween_property(_info, "modulate:a", 1.0, 0.25 * GameSettingsRef.get_anim_scale()).from(0.0)

func _render_reference(id: String) -> void:
	if is_inside_tree() and _info.get_meta("number", "") == id:
		Showcase.render_card(_print, id, true)

func _offer_retry(key: String) -> void:
	if key == _visible_key and _art.current_key != key:
		_retry.show()

func _retry_art() -> void:
	_retry.hide()
	_art.present(_visible_key, true)

func _open_study() -> void:
	if not _info.visible or has_node("PrintShowcase"):
		return
	var p := UIThemeRef.get_palette()
	if _wing >= 0:
		var groups := [STUDIES.mecha, DARK_PRINTS, ["M1-93", "M2-53", "M1-92"], ["CB-01", "G1-46", "M2-52", "M2-53"]]
		Showcase.open(self, _info.get_meta("number"), groups[_wing], "", _visible_key)
		return
	Showcase.open(self, _info.get_meta("number"), STUDIES[p.id], "" if _visible_key.begins_with("realms/") else p.desc, _visible_key)

func _choose_theme(id: String) -> void:
	if id != _theme_id:
		GameSettingsRef.set_val("theme_id", id)

func _pick_view(second: bool) -> void:
	if _theme_id == "mecha":
		GameSettingsRef.set_val("star_dijie", second)
	elif _wing < 0:
		_present(("realms/" if second else "heroes/") + _theme_id)
		GameSettingsRef.set_val("lobby_landscape", second)

func _auto_key() -> String:
	return _theme_id + "_auto" if COLLECTIONS.has(_theme_id) else "star_auto"

func _auto_enabled() -> bool:
	return bool(GameSettingsRef.get_val(_auto_key(), true))

func _toggle_auto() -> void:
	if _auto_enabled() and COLLECTIONS.has(_theme_id):
		GameSettingsRef.set_val(_theme_id + "_frame", _frame_index, false)
	GameSettingsRef.set_val(_auto_key(), not _auto_enabled())

func _themes_open() -> bool:
	var picker := get_node_or_null("ThemePicker") as Control
	return picker != null and picker.visible

func _schedule_star() -> void:
	_rotation.stop()
	if _star_logo.visible and _motion and _auto_enabled() and not _themes_open():
		_rotation.start(randf_range(12.0, 18.0))

func _advance_star(automatic: bool) -> void:
	if not _star_logo.visible:
		return
	_schedule_star()
	if automatic:
		if not _motion or not _auto_enabled() or _clean.visible or not is_visible_in_tree() or _navigating:
			return
		for layer: Node in get_children():
			if layer is Control and layer.visible and layer != _art and layer != _safe:
				return
	if _wing < 0:
		_present(("heroes/" if _visible_key.begins_with("realms/") else "realms/") + _theme_id)
		_settings_changed()
		return
	var choices: Array = STAR_SETS[_wing]
	_frame_index = (_frame_index + 1) % (2 if automatic and _wing == 0 else choices.size())
	if not automatic and COLLECTIONS.has(_theme_id):
		GameSettingsRef.set_val(_theme_id + "_frame", _frame_index)
	else:
		_present(choices[_frame_index])

func _swap() -> void:
	if _wing < 0 and HALL_MARKS.has(_theme_id):
		_pick_view(_visible_key.begins_with("heroes/"))
		return
	if _wing >= 0:
		_advance_star(false)
		return
	GameSettingsRef.set_val("lobby_landscape", not bool(GameSettingsRef.get_val("lobby_landscape", false)))

func _difficulty_changed(idx: int) -> void:
	GameSettingsRef.set_val("default_difficulty", idx)

func _refresh_status_chips() -> void:
	_album_chip.caption = "收藏册  %d 种" % AlbumBrowser.owned_types(album)
	var preferred := str(GameSettingsRef.get_val("active_deck_name", "")).strip_edges()
	_home_deck_name = DeckManager.resolve_saved_deck_name(preferred)
	var selected := _home_deck_name if not _home_deck_name.is_empty() else "M1 · 赤炎"
	if not _home_deck_name.is_empty() and not DeckManager.is_playable_save(DeckManager.load_deck_from_file(_home_deck_name)):
		selected = "M1 · 赤炎（所选卡组不可用）"
	_deck_chip.text = selected.replace("\n", " ")
	_deck_chip.tooltip_text = selected

func _rules() -> void:
	RulesHelpDialogRef.open(self)

func _open_online(page: String) -> void:
	if _navigating or not Online.available(): return
	Online.open(self, page, _home_deck_name, _motion)

func _settings() -> void:
	SettingsDialogRef.open(self)

func _go(screen: String) -> void:
	if _navigating:
		return
	_navigating = true
	if _motion:
		var veil := ColorRect.new()
		veil.color = Color("060e1c")
		add_child(veil)
		veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		await veil.create_tween().tween_property(veil, "modulate:a", 1.0, 0.14 * GameSettingsRef.get_anim_scale()).from(0.0).finished
		veil.queue_free()
	var status := get_tree().change_scene_to_file("res://scenes/" + screen + ".tscn")
	if status != OK:
		if screen == "DuelArena" and get_tree().has_meta("home_duel_deck"):
			get_tree().remove_meta("home_duel_deck")
		_navigating = false
		push_warning("无法打开场景 " + screen)

func _play(auto: bool) -> void:
	if _navigating:
		return
	get_tree().set_meta("home_duel_deck", _home_deck_name)
	get_tree().set_meta("game_mode", "free")
	get_tree().set_meta("difficulty", difficulty.selected)
	get_tree().set_meta("auto_rival", auto)
	_go("DuelArena")

func _open_pack_simulator() -> void:
	if has_node("PackOpenerOverlay"):
		return
	PackOpenerRef.open(
		self,
		album,
		album_path,
		func() -> void:
			_sync_album()
			_refresh_status_chips(),
		_confirm_reset_album,
		BoxDisplay.open
	)

func _open_world() -> void:
	if not has_node("WorldReader"):
		WorldReader.open(self)

func _open_collection() -> void:
	AlbumBrowser.open(self, album)

func _open_gallery() -> void:
	if has_node("ArtGallery"):
		return
	var gallery := preload("res://scenes/ArtGallery.gd").new()
	gallery.name = "ArtGallery"
	gallery.z_index = 40
	gallery.return_caption = "返回大厅"
	add_child(gallery)

func _label(parent: Control, title: String, points: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = title
	label.modulate = tint
	label.add_theme_font_size_override("font_size", points)
	parent.add_child(label)
	return label

func _button(parent: Control, title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size = Vector2(180, 62)
	button.add_theme_font_size_override("font_size", 22)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _packs() -> void:
	var p := UIThemeRef.get_palette()
	var layer := ColorRect.new()
	layer.color = Color(p.bg_deep, 0.96)
	layer.z_index = 45
	add_child(layer)
	layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	layer.add_child(box)
	box.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	box.anchor_left = 0.05
	box.anchor_right = 0.95
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 28)
	count = _label(box, "", 38, p.accent_bright)
	results = HBoxContainer.new()
	results.custom_minimum_size.y = 485
	results.add_theme_constant_override("separation", 18)
	box.add_child(results)
	_label(box, "免费模拟   /   主题包收录跨系列关联牌   ·   可对战卡请查看构筑", 20, p.text_muted)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	box.add_child(bar)
	_button(bar, "M1  开包", _draw_pack.bind("M1"))
	_button(bar, "M8  开包", _draw_pack.bind("M8"))
	for topic: String in Scans.THEMES:
		_button(bar, topic, _draw_pack.bind(topic))
	_button(bar, "返回大厅", layer.queue_free)
	_button(bar, "重置收藏", _confirm_reset_album)
	_display([])

func _read_web_profile() -> String:
	if not OS.has_feature("web"):
		return ""
	var value: Variant = JavaScriptBridge.eval("window.ewProfile || ''")
	var profile := str(value).to_lower()
	return profile if profile.length() == 32 and profile.is_valid_hex_number(false) else ""

static func _album_path_for_profile(profile: String) -> String:
	return "user://album_%s.cfg" % profile if profile.length() == 32 and profile.is_valid_hex_number(false) else "user://album.cfg"

func _confirm_reset_album() -> void:
	var confirm := ConfirmationDialog.new()
	confirm.title = "重置本账号收藏？"
	confirm.dialog_text = "将清空当前账号的收藏记录。已保存的卡组不会改变。"
	confirm.ok_button_text = "重置收藏"
	confirm.confirmed.connect(_reset_album)
	add_child(confirm)
	confirm.visibility_changed.connect(func() -> void:
		if not confirm.visible: confirm.queue_free()
	)
	confirm.popup_centered()

func _reset_album() -> void:
	if FileAccess.file_exists(album_path):
		var remove_error: Error = DirAccess.remove_absolute(ProjectSettings.globalize_path(album_path))
		if remove_error != OK:
			if is_instance_valid(count):
				count.text = "收藏重置失败 · 请稍后重试"
			else:
				var error := AcceptDialog.new()
				error.dialog_text = "收藏重置失败，请稍后重试。"
				error.confirmed.connect(error.queue_free)
				error.close_requested.connect(error.queue_free)
				add_child(error)
				error.popup_centered()
			return
	album.clear()
	_sync_album()
	if is_instance_valid(results) and is_instance_valid(count):
		_display([])
	var opener := get_node_or_null("PackOpenerOverlay")
	if opener and opener.has_method("_refresh_count"):
		opener.call("_refresh_count")
	_refresh_status_chips()

func _sync_album() -> void:
	if _read_web_profile().is_empty(): return
	var owned := {}
	if album.has_section("owned"):
		for key: String in album.get_section_keys("owned"):
			owned[key] = album.get_value("owned", key)
	JavaScriptBridge.get_interface("window").ewSave(JSON.stringify(owned))

func _draw_pack(set_id: String) -> void:
	series = set_id
	if series in Scans.THEMES:
		var found := Scans.related(series)
		if found.size() < 5:
			count.text = "此主题未收齐五张，暂不抽取"
			return
		found.shuffle()
		var selected := found.slice(0, 5)
		for code: String in selected:
			album.set_value("owned", code, album.get_value("owned", code, 0) + 1)
		_sync_album()
		_display(selected)
		if album.save(album_path) != OK:
			count.text += "  ·  保存失败"
		_refresh_status_chips()
		return
	var pool: Array[CardData] = []
	for c: CardData in CardDatabase.get_all_cards():
		if c.id.begins_with(series + "-"):
			pool.append(c)
	pool.shuffle()
	var cards := pool.slice(0, 5)
	for c: CardData in cards:
		album.set_value("owned", c.id, album.get_value("owned", c.id, 0) + 1)
	_sync_album()
	_display(cards)
	if album.save(album_path) != OK:
		count.text += "  ·  保存失败"
	_refresh_status_chips()

func _display(cards: Array) -> void:
	for child in results.get_children():
		results.remove_child(child)
		child.queue_free()
	var total := AlbumBrowser.owned_types(album)
	count.text = "映界收藏    ·    已收集 %d 种" % total
	if not cards.is_empty():
		count.text += "      /      " + series
	for i in 5:
		var tile := VBoxContainer.new()
		tile.size_flags_horizontal = SIZE_EXPAND_FILL
		results.add_child(tile)
		var art := TextureRect.new()
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.size_flags_vertical = SIZE_EXPAND_FILL
		tile.add_child(art)
		art.texture = preload("res://assets/ui/back.png")
		if not cards.is_empty():
			var item: Variant = cards[i]
			var id: String = item.id if item is CardData else str(item)
			var title: String = item.card_name if item is CardData else id
			_label(tile, "%s   × %d" % [title, album.get_value("owned", id)], 20, GOLD).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			var flip := tile.create_tween()
			flip.tween_interval(0.20 + i * 0.17)
			flip.tween_callback(func() -> void: art.pivot_offset = art.size * 0.5)
			flip.tween_property(art, "scale:x", 0.02, 0.16)
			flip.tween_callback(func() -> void:
				if item is CardData:
					art.texture = CardDatabase.get_art_texture(item)
				else:
					Scans.render(art, id)
			)
			flip.tween_property(art, "scale:x", 1.0, 0.27).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tile.modulate.a = 0
		tile.create_tween().tween_property(tile, "modulate:a", 1.0, 0.28).set_delay(i * 0.09)
