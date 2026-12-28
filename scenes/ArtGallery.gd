extends ColorRect
## 原种异画与静态图册。原卡署名仅对应右侧两张印刷图。

const Illustration := preload("res://scenes/AlphaArt.gd")
const SafeFrame := preload("res://scenes/SafeFrame.gd")
const Prints := preload("res://scenes/PrintShowcase.gd")
const UI := preload("res://core/UITheme.gd")
const Settings := preload("res://core/GameSettings.gd")
const SOURCES := [preload("res://assets/ui/CB-01-reference.png"), preload("res://assets/ui/M2-52-reference.png")]
const CODES := ["CB-01", "M2-52", "G2-117", "PN-11"]
var artwork := Illustration.new()
var paused := false
var return_caption := "返回对局"
var _toggle := Button.new()
var _prior: WeakRef
var _focus: Array[Button] = []
var _area: HBoxContainer
var _album: VBoxContainer
var _entry := Button.new()
var _diy_entry := Button.new()
var _diy := false
var _diy_page := 0
const DIY_AUTHOR := "王小刚教了一个神"
const DIY_PAGES := [
	["SP-162", "超世之杰—曹操"],
	["SP-163", "乱世奸雄—曹操"],
	["SP-164", "魏武之强"],
	["SP-165", "天下无双—吕布"],
	["SP-166", "虎牢关"],
]
var _picture := TextureRect.new()
var _caption: Label
var _page := 0
const PAGES := [
	["pair", "黄金守卫　·　黑日与红月"],
	["moon", "黄金守卫　·　红月"],
	["S8-117", "S8-117　黄金守卫—红月　·　卡面参考"],
	["C1-01", "莉萝·艾"],
	["C1-03", "夜莱"],
	["C1-06", "血腥夜愿·VII·战车"],
	["C1-07", "血腥夜愿·节制"],
	["C1-08", "血腥夜愿·链死枪庭院"],
	["C1-09", "血腥夜愿·倒吊男"],
]

func _ready() -> void:
	var focused := get_viewport().gui_get_focus_owner()
	if focused:
		_prior = weakref(focused)
	color = Color("06171c")
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	UI.apply_to(self)
	var safe := SafeFrame.new()
	add_child(safe)
	var area := HBoxContainer.new()
	_area = area
	safe.add_child(area)
	area.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	area.anchor_left = 0.047
	area.anchor_right = 0.953
	area.add_theme_constant_override("separation", 49)
	var menu := _column(area)
	menu.add_theme_constant_override("separation", 14)
	_text(menu, "异画鉴赏     /     CB-01", 25, "edc987")
	_text(menu, "原 种 之 影", 57, "fff3d5")
	_text(menu, "执刃—阿尔法（原种）", 31, "fff1d5")
	_text(menu, "「所有的阿尔法，都克隆于她。」", 26, "ffddab")
	menu.add_child(HSeparator.new())
	_text(menu, "她伸手点向莲池。水面下，另一个阿尔法正向她抬起眼睛。", 28, "dce9e8")
	_text(menu, "本作异画   ·   水中相遇为创作情节", 23, "acc6c5")
	_toggle.name = "Playback"
	_bind(menu, _toggle, _toggle_pause)
	_entry.name = "OpenAlbum"
	_entry.text = "图册　·　黄金守卫与血族"
	_bind(menu, _entry, _open_album)
	_diy_entry.name = "ThreeKingdomsDIY"
	_diy_entry.text = "三国 DIY　·　" + DIY_AUTHOR
	_bind(menu, _diy_entry, _open_album.bind(true))
	var back := Button.new()
	back.name = "CloseArt"
	back.text = return_caption
	back.theme_type_variation = &"Primary"
	_bind(menu, back, _close)
	artwork.size_flags_horizontal = SIZE_EXPAND_FILL
	artwork.size_flags_stretch_ratio = 1.64
	area.add_child(artwork)
	var sources := _column(area)
	sources.add_theme_constant_override("separation", 12)
	_text(sources, "印刷参照    /    点按查看实卡", 24, "d7e8e2").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for i in SOURCES.size():
		var button := Button.new()
		var id: String = CODES[i]
		button.name = "Ref_" + id
		button.accessibility_name = "展开 " + id
		_bind(sources, button, _open_card.bind(id))
		button.size_flags_vertical = SIZE_SHRINK_CENTER
		button.custom_minimum_size.y = 360
		button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		var face := TextureRect.new()
		button.add_child(face)
		face.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		face.texture = SOURCES[i]
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		face.mouse_filter = MOUSE_FILTER_IGNORE
		var desc := _text(sources, ["CB-01    原种     /     易飘扬", "M2-52    执刃—阿尔法"][i], 23, "e3c591")
		desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for i in _focus.size():
		var b := _focus[i]
		b.focus_previous = b.get_path_to(_focus[i - 1])
		b.focus_next = b.get_path_to(_focus[(i + 1) % _focus.size()])
		b.focus_neighbor_top = b.focus_previous
		b.focus_neighbor_bottom = b.focus_next
		b.focus_neighbor_left = b.focus_previous
		b.focus_neighbor_right = b.focus_next
	paused = bool(Settings.get_val("reduce_motion", false))
	_refresh_toggle()
	back.grab_focus()
	if not paused:
		create_tween().tween_property(self, "modulate:a", 1.0, 0.22 * Settings.get_anim_scale()).from(0.1)

func _open_album(diy: bool = false) -> void:
	_diy = diy
	artwork.animation.pause()
	_area.hide()
	color = Color("171512")
	if not _album:
		_album = VBoxContainer.new()
		_area.get_parent().add_child(_album)
		_album.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		_album.anchor_left = 0.035
		_album.anchor_right = 0.965
		_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_picture.size_flags_vertical = SIZE_EXPAND_FILL
		_album.add_child(_picture)
		_caption = _text(_album, "", 30, "ffe1a3")
		_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var row := HBoxContainer.new()
		row.name = "Navigation"
		_album.add_child(row)
		for item: Array in [
			["Previous", "上一张", _show_page.bind(-1)],
			["Next", "下一张", _show_page.bind(1)],
			["Series", "血族", _switch_series],
			["Return", "返回异画", _leave_album],
		]:
			var button := Button.new()
			button.name = item[0]
			button.text = item[1]
			button.size_flags_horizontal = SIZE_EXPAND_FILL
			button.custom_minimum_size.y = maxf(96, SafeFrame.touch_target(get_viewport()))
			row.add_child(button)
			button.pressed.connect(item[2])
	(_album.get_node("Navigation/Series") as Button).visible = not _diy
	_album.show()
	_show_page(0)
	_album.get_node("Navigation/Next").grab_focus()

func _show_page(step: int) -> void:
	if _diy:
		_diy_page = posmod(_diy_page + step, DIY_PAGES.size())
		var card: Array = DIY_PAGES[_diy_page]
		_picture.texture = load("res://assets/illustrations/diy_wxg/%s.jpg" % card[0]) as Texture2D
		_caption.text = "%02d / %02d　 %s　%s　｜　三国 DIY · 非官方　　作者　%s" % [
			_diy_page + 1, DIY_PAGES.size(), card[0], card[1], DIY_AUTHOR]
		return
	_page = posmod(_page + step, PAGES.size())
	_picture.texture = load("res://assets/illustrations/guards/%s.jpg" % PAGES[_page][0]) as Texture2D
	var title: String = PAGES[_page][1]
	var blood := str(PAGES[_page][0]).begins_with("C1-")
	if blood:
		title = "%s　%s　·　2025 玩家交流版" % [PAGES[_page][0], title]
	_caption.text = "%02d / %02d　　 %s" % [_page + 1, PAGES.size(), title]
	(_album.get_node("Navigation/Series") as Button).text = "黄金守卫" if blood else "血族"

func _switch_series() -> void:
	_page = 0 if str(PAGES[_page][0]).begins_with("C1-") else 3
	_show_page(0)

func _leave_album() -> void:
	_album.hide()
	_picture.texture = null
	color = Color("06171c")
	_area.show()
	(_diy_entry if _diy else _entry).grab_focus()
	_refresh_toggle()

func _column(area: HBoxContainer) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	area.add_child(column)
	return column

func _bind(host: Container, button: Button, callback: Callable) -> void:
	button.custom_minimum_size.y = maxf(96, SafeFrame.touch_target(get_viewport()))
	button.add_theme_font_size_override("font_size", 28)
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	host.add_child(button)
	button.pressed.connect(callback)
	_focus.append(button)

func _toggle_pause() -> void:
	paused = not paused
	_refresh_toggle()

func _refresh_toggle() -> void:
	if paused:
		artwork.animation.pause()
	else:
		artwork.animation.play()
	_toggle.text = "播放动效" if paused else "暂停动效"

func _open_card(id: String) -> void:
	if not has_node("PrintShowcase"):
		Prints.open(self, id, CODES)
		artwork.animation.pause()
		get_node("PrintShowcase").tree_exited.connect(_refresh_toggle, CONNECT_ONE_SHOT)

func _text(parent: Container, caption: String, points: int, ink: String) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text = caption
	label.modulate = Color(ink)
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_constant_override("line_spacing", 5)
	parent.add_child(label)
	return label

func _input(event: InputEvent) -> void:
	if not has_node("PrintShowcase") and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _album and _album.visible:
			_leave_album()
		else:
			_close()

func _close() -> void:
	if _prior:
		var focus := _prior.get_ref() as Control
		if focus and focus.is_visible_in_tree():
			focus.grab_focus()
	hide()
	queue_free()
