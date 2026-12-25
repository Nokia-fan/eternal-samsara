class_name PackOpener
extends ColorRect

const UIThemeRef := preload("res://core/UITheme.gd")
const CardDatabaseRef := preload("res://data/cards/CardDatabase.gd")
const ScanArtRef := preload("res://scenes/ScanArt.gd")
const CARD_BACK := preload("res://assets/ui/back.png")

const PACK_CATALOG: Array[Dictionary] = [
	{
		"id": "M1",
		"code": "M1",
		"title": "第一弹 · 传说再临",
		"subtitle": "主线补充包 · 赤炎 / 圣骸 / 琉璃",
		"cover_card": "M1-07",
		"foil_top": Color("7a2118"),
		"foil_bot": Color("1f0a0c"),
		"accent": Color("f5b65b"),
		"mode": "series",
	},
	{
		"id": "M2",
		"code": "M2",
		"title": "第二弹 · 宿命黄道",
		"subtitle": "主线补充包 · 阿尔法 / 神键 / 黄道",
		"cover_card": "M2-52",
		"foil_top": Color("1f3c66"),
		"foil_bot": Color("0a1324"),
		"accent": Color("82d4ff"),
		"mode": "series",
	},
	{
		"id": "M8",
		"code": "M8",
		"title": "第八弹 · 星武装机",
		"subtitle": "主线补充包 · 机甲编队 / 昼夜行者",
		"cover_card": "M8-03",
		"foil_top": Color("0e4b5c"),
		"foil_bot": Color("06141f"),
		"accent": Color("4fe3f7"),
		"mode": "series",
	},
	{
		"id": "G1",
		"code": "G1",
		"title": "核心世代 · G1 升龙",
		"subtitle": "经典复刻包 · 柏骥 / 龙王辰轩",
		"cover_card": "G1-01",
		"foil_top": Color("6b4914"),
		"foil_bot": Color("1a1106"),
		"accent": Color("ffe08c"),
		"mode": "series",
	},
	{
		"id": "G2",
		"code": "G2",
		"title": "核心世代 · G2 双色",
		"subtitle": "高阶补充包 · 少年怒帝 / 双色变幻",
		"cover_card": "G2-10",
		"foil_top": Color("521b4f"),
		"foil_bot": Color("140718"),
		"accent": Color("e5a8ff"),
		"mode": "series",
	},
	{
		"id": "S12",
		"code": "S12",
		"title": "主题特装 · 迪亚比露",
		"subtitle": "特别补充包 · 穿镜奇缘 / 连锁秘术",
		"cover_card": "S12-C01",
		"foil_top": Color("2a2066"),
		"foil_bot": Color("0b081f"),
		"accent": Color("c7b0ff"),
		"mode": "series",
	},
	{
		"id": "幻典战灵",
		"code": "SP",
		"title": "主题包 · 幻典战灵",
		"subtitle": "跨系列精选 · 魔导幻典",
		"cover_card": "M8-29",
		"foil_top": Color("3b1a59"),
		"foil_bot": Color("11081c"),
		"accent": Color("dfb4ff"),
		"mode": "theme",
	},
	{
		"id": "童话",
		"code": "SP",
		"title": "主题包 · 童话星辉",
		"subtitle": "跨系列精选 · 童话奇旅",
		"cover_card": "M11-01",
		"foil_top": Color("144f3c"),
		"foil_bot": Color("071a14"),
		"accent": Color("7ae8b0"),
		"mode": "theme",
	},
]

# 程序化绘制逼真铝膜补充包封面的子控件
class BoosterFoil extends Control:
	var pack_info: Dictionary = {}
	var cover_tex: Texture2D = null
	var tear_progress: float = 0.0
	var shimmer_phase: float = 0.0
	var interactive_tear: bool = false

	func _process(delta: float) -> void:
		shimmer_phase = fmod(shimmer_phase + delta * 0.45, 2.4)
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w <= 2.0 or h <= 2.0:
			return
		var top_col: Color = pack_info.get("foil_top", Color("1d3a5c"))
		var bot_col: Color = pack_info.get("foil_bot", Color("09131f"))
		var accent: Color = pack_info.get("accent", Color("e4b96b"))
		var crimp_h := clampf(h * 0.068, 12.0, 26.0)

		# 投影
		draw_rect(Rect2(6, 10, w, h), Color(0, 0, 0, 0.42))

		# 包身底色
		draw_rect(Rect2(0, crimp_h, w, h - crimp_h * 2.0), bot_col)

		# 封面原画（裁切中间区域，带上下渐暗过渡）
		if cover_tex:
			var tw := float(cover_tex.get_width())
			var th := float(cover_tex.get_height())
			var src := Rect2(tw * 0.06, th * 0.08, tw * 0.88, th * 0.66)
			var dst := Rect2(6, crimp_h + 6, w - 12, h - crimp_h * 2.0 - 12)
			draw_texture_rect_region(cover_tex, dst, src, Color(1, 1, 1, 0.92))

		# 上下色调压暗渐变（保证字标清晰）
		for step in 12:
			var t := float(step) / 12.0
			var y_top := crimp_h + t * (h * 0.24)
			draw_rect(Rect2(0, y_top, w, h * 0.24 / 12.0 + 1.0), Color(top_col.r, top_col.g, top_col.b, (1.0 - t) * 0.85))
			var y_bot := h - crimp_h - (1.0 - t) * (h * 0.34)
			draw_rect(Rect2(0, y_bot, w, h * 0.34 / 12.0 + 1.0), Color(bot_col.r, bot_col.g, bot_col.b, t * 0.94))

		# 铝膜斜向扫光
		var sx := (shimmer_phase - 0.5) * (w + h)
		var shine := PackedVector2Array([
			Vector2(sx, crimp_h),
			Vector2(sx + w * 0.22, crimp_h),
			Vector2(sx - h * 0.28 + w * 0.22, h - crimp_h),
			Vector2(sx - h * 0.28, h - crimp_h),
		])
		draw_colored_polygon(shine, Color(1, 1, 1, 0.09))

		# 包身金属边框
		draw_rect(Rect2(1, crimp_h, w - 2, h - crimp_h * 2.0), Color(accent, 0.82), false, 2.0)

		# 上下锯齿金属压边（顶部可随 tear_progress 裂开）
		var tear_dx := tear_progress * w * 0.65
		var tear_dy := -tear_progress * 26.0
		_draw_crimp(Rect2(tear_dx, tear_dy, w, crimp_h), top_col.lightened(0.18), accent, true)
		_draw_crimp(Rect2(0, h - crimp_h, w, crimp_h), bot_col.lightened(0.22), accent, false)

		# 顶部撕口虚线（仅在舞台交互模式显示）
		if interactive_tear and tear_progress < 0.95:
			var cut_y := crimp_h + 10.0
			var x := 10.0
			while x < w - 12.0:
				var seg_col := Color("ffe9a8") if x / w > tear_progress else Color(1, 1, 1, 0.2)
				draw_line(Vector2(x, cut_y), Vector2(minf(x + 12.0, w - 10.0), cut_y), seg_col, 2.2)
				x += 20.0

		# 顶部 LOGO 与系列标
		var font := ThemeDB.fallback_font
		var logo_size := int(clampf(w * 0.11, 14.0, 28.0))
		draw_string(font, Vector2(0, crimp_h + logo_size + 14), "永 恒 之 轮", HORIZONTAL_ALIGNMENT_CENTER, w, logo_size, Color("fff3d4"))
		var sub_size := int(clampf(w * 0.052, 9.0, 14.0))
		draw_string(font, Vector2(0, crimp_h + logo_size + 30), "ETERNAL SAMSARA", HORIZONTAL_ALIGNMENT_CENTER, w, sub_size, accent)

		# 底部系列名称胶囊
		var title_size := int(clampf(w * 0.082, 13.0, 22.0))
		var code_txt := str(pack_info.get("code", "M1"))
		var title_txt := str(pack_info.get("title", ""))
		draw_rect(Rect2(10, h - crimp_h - 68, w - 20, 56), Color(0, 0, 0, 0.62))
		draw_rect(Rect2(10, h - crimp_h - 68, w - 20, 56), Color(accent, 0.72), false, 1.5)
		draw_string(font, Vector2(12, h - crimp_h - 38), title_txt, HORIZONTAL_ALIGNMENT_CENTER, w - 24, title_size, Color("fff6e0"))
		draw_string(font, Vector2(12, h - crimp_h - 18), "%s  ·  官方风格模拟补充包" % code_txt, HORIZONTAL_ALIGNMENT_CENTER, w - 24, maxi(10, sub_size), accent)

	func _draw_crimp(rect: Rect2, base_col: Color, accent: Color, is_top: bool) -> void:
		draw_rect(rect, base_col)
		var teeth := maxi(12, int(rect.size.x / 12.0))
		var step := rect.size.x / float(teeth)
		for i in teeth:
			var x0 := rect.position.x + i * step
			draw_line(Vector2(x0, rect.position.y), Vector2(x0, rect.position.y + rect.size.y), Color(1, 1, 1, 0.16), 1.5)
			var y_edge := rect.position.y if is_top else rect.position.y + rect.size.y
			var y_tip := y_edge - 4.0 if is_top else y_edge + 4.0
			draw_colored_polygon(PackedVector2Array([
				Vector2(x0, y_edge),
				Vector2(x0 + step * 0.5, y_tip),
				Vector2(x0 + step, y_edge),
			]), base_col.lightened(0.08))
		var seam_y := rect.position.y + rect.size.y if is_top else rect.position.y
		draw_line(Vector2(rect.position.x, seam_y), Vector2(rect.position.x + rect.size.x, seam_y), Color(accent, 0.85), 2.0)

var _album: ConfigFile
var _album_path: String
var _on_album_changed: Callable
var _on_reset_requested: Callable

var _selected_pack: Dictionary = PACK_CATALOG[0]
var _cards_per_pack: int = 8 # 真实补充包 8 张（可切换 5 张速开）
var _stage_container: Control
var _count_label: Label
var _pack_size_btn: Button
var _dragging_tear: bool = false
var _tear_start_x: float = 0.0
var _active_foil: BoosterFoil = null
var _tear_hint: Label = null
var _drawn_items: Array = []
var _flipped_flags: Array[bool] = []
var _card_tiles: Array[Control] = []
var _btn_flip_all: Button = null
var _btn_again: Button = null

static func open(parent: Node, album_ref: ConfigFile, album_path_val: String, on_changed: Callable, on_reset: Callable) -> ColorRect:
	var existing := parent.get_node_or_null("PackOpenerOverlay") as ColorRect
	if existing:
		existing.queue_free()
	var opener := (load("res://scenes/PackOpener.gd") as GDScript).new() as ColorRect
	opener.name = "PackOpenerOverlay"
	opener.set("_album", album_ref)
	opener.set("_album_path", album_path_val)
	opener.set("_on_album_changed", on_changed)
	opener.set("_on_reset_requested", on_reset)
	parent.add_child(opener)
	return opener

func _ready() -> void:
	CardDatabaseRef.initialize()
	ScanArtRef.setup()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	color = Color(UIThemeRef.get_palette().bg_deep, 0.97)
	z_index = 50
	UIThemeRef.apply_to(self)

	var root_box := VBoxContainer.new()
	root_box.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	root_box.offset_left = 34
	root_box.offset_top = 18
	root_box.offset_right = -34
	root_box.offset_bottom = -24
	root_box.add_theme_constant_override("separation", 16)
	add_child(root_box)

	# 顶部栏
	var top := HBoxContainer.new()
	top.custom_minimum_size.y = 48
	top.add_theme_constant_override("separation", 12)
	root_box.add_child(top)

	var btn_back := Button.new()
	btn_back.text = "返回大厅"
	btn_back.custom_minimum_size = Vector2(124, 42)
	btn_back.pressed.connect(queue_free)
	top.add_child(btn_back)

	var title := Label.new()
	title.text = "映 界 补 充 包   ·   拟 真 开 包"
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", UIThemeRef.get_palette().accent_bright)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(title)

	_count_label = Label.new()
	_count_label.add_theme_font_size_override("font_size", 16)
	_count_label.add_theme_color_override("font_color", UIThemeRef.get_palette().secondary)
	top.add_child(_count_label)

	_pack_size_btn = Button.new()
	_pack_size_btn.text = "规格：8 张/包（实卡标准）"
	_pack_size_btn.theme_type_variation = "Ghost"
	_pack_size_btn.custom_minimum_size = Vector2(210, 40)
	_pack_size_btn.pressed.connect(func() -> void:
		_cards_per_pack = 5 if _cards_per_pack == 8 else 8
		_pack_size_btn.text = "规格：8 张/包（实卡标准）" if _cards_per_pack == 8 else "规格：5 张/包（快速体验）"
	)
	top.add_child(_pack_size_btn)

	var btn_reset := Button.new()
	btn_reset.text = "重置收藏"
	btn_reset.theme_type_variation = "Danger"
	btn_reset.custom_minimum_size = Vector2(108, 40)
	btn_reset.pressed.connect(func() -> void:
		if _on_reset_requested.is_valid():
			_on_reset_requested.call()
			_refresh_count()
	)
	top.add_child(btn_reset)

	root_box.add_child(HSeparator.new())

	# 主舞台区
	_stage_container = Control.new()
	_stage_container.size_flags_vertical = SIZE_EXPAND_FILL
	root_box.add_child(_stage_container)

	_refresh_count()
	_show_shelf()

func _refresh_count() -> void:
	var total := _album.get_section_keys("owned").size() if (_album and _album.has_section("owned")) else 0
	if _count_label:
		_count_label.text = "已收集 %d 种卡牌" % total

func _clear_stage() -> void:
	for c in _stage_container.get_children():
		c.queue_free()
	_active_foil = null
	_dragging_tear = false

func _resolve_cover_tex(card_id: String) -> Texture2D:
	var card := CardDatabaseRef.get_card(card_id)
	if card:
		return CardDatabaseRef.get_art_texture(card)
	return null

# 阶段 1：卡包货架
func _show_shelf() -> void:
	_clear_stage()
	var vbox := VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	vbox.add_theme_constant_override("separation", 14)
	_stage_container.add_child(vbox)

	var hint := Label.new()
	hint.text = "选择一个系列补充包，体验滑动撕袋与逐张翻牌（封面基于官方系列核心卡原画动态合成）"
	hint.add_theme_font_size_override("font_size", 16)
	hint.add_theme_color_override("font_color", UIThemeRef.get_palette().text_muted)
	vbox.add_child(hint)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	var grid := GridContainer.new()
	grid.columns = 4
	grid.size_flags_horizontal = SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 24)
	scroll.add_child(grid)

	for pack: Dictionary in PACK_CATALOG:
		var card_slot := PanelContainer.new()
		card_slot.size_flags_horizontal = SIZE_EXPAND_FILL
		card_slot.custom_minimum_size = Vector2(0, 390)
		card_slot.theme_type_variation = "CardPanel"
		card_slot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		grid.add_child(card_slot)

		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 10)
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		card_slot.add_child(col)

		var center_pack := CenterContainer.new()
		center_pack.size_flags_vertical = SIZE_EXPAND_FILL
		col.add_child(center_pack)

		var foil := BoosterFoil.new()
		foil.pack_info = pack
		foil.cover_tex = _resolve_cover_tex(str(pack.cover_card))
		foil.custom_minimum_size = Vector2(198, 286)
		foil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		center_pack.add_child(foil)

		var sub := Label.new()
		sub.text = str(pack.subtitle)
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub.add_theme_font_size_override("font_size", 13)
		sub.add_theme_color_override("font_color", UIThemeRef.get_palette().text_muted)
		col.add_child(sub)

		var btn := Button.new()
		btn.text = "拆开此包"
		btn.theme_type_variation = "Primary"
		btn.custom_minimum_size = Vector2(0, 38)
		btn.pressed.connect(func() -> void:
			_selected_pack = pack
			_show_tear_stage()
		)
		col.add_child(btn)

		card_slot.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				_selected_pack = pack
				_show_tear_stage()
		)

# 阶段 2：滑动/点击撕开铝膜卡包
func _show_tear_stage() -> void:
	_clear_stage()
	var vbox := VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 20)
	_stage_container.add_child(vbox)

	_tear_hint = Label.new()
	_tear_hint.text = "按住卡包顶部向右滑动撕开封口，或点击下方「一键撕包」"
	_tear_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tear_hint.add_theme_font_size_override("font_size", 20)
	_tear_hint.add_theme_color_override("font_color", UIThemeRef.get_palette().accent_bright)
	vbox.add_child(_tear_hint)

	var center := CenterContainer.new()
	center.size_flags_vertical = SIZE_EXPAND_FILL
	vbox.add_child(center)

	_active_foil = BoosterFoil.new()
	_active_foil.pack_info = _selected_pack
	_active_foil.cover_tex = _resolve_cover_tex(str(_selected_pack.cover_card))
	_active_foil.interactive_tear = true
	_active_foil.custom_minimum_size = Vector2(310, 448)
	_active_foil.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_active_foil.gui_input.connect(_on_foil_input)
	center.add_child(_active_foil)

	# 进场缩放弹入
	_active_foil.pivot_offset = _active_foil.custom_minimum_size * 0.5
	_active_foil.scale = Vector2(0.86, 0.86)
	_active_foil.create_tween().tween_property(_active_foil, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 16)
	vbox.add_child(actions)

	var btn_back_shelf := Button.new()
	btn_back_shelf.text = "更换卡包"
	btn_back_shelf.custom_minimum_size = Vector2(150, 48)
	btn_back_shelf.pressed.connect(_show_shelf)
	actions.add_child(btn_back_shelf)

	var btn_tear := Button.new()
	btn_tear.text = "撕开卡包！"
	btn_tear.theme_type_variation = "Primary"
	btn_tear.custom_minimum_size = Vector2(220, 48)
	btn_tear.add_theme_font_size_override("font_size", 20)
	btn_tear.pressed.connect(_trigger_tear_open)
	actions.add_child(btn_tear)

func _on_foil_input(ev: InputEvent) -> void:
	if _active_foil == null:
		return
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_dragging_tear = true
			_tear_start_x = ev.position.x
		else:
			if _dragging_tear:
				_dragging_tear = false
				if _active_foil.tear_progress >= 0.45 or absf(ev.position.x - _tear_start_x) < 12.0:
					_trigger_tear_open()
				else:
					_active_foil.create_tween().tween_property(_active_foil, "tear_progress", 0.0, 0.16)
	elif ev is InputEventMouseMotion and _dragging_tear:
		var prog := clampf((ev.position.x - _tear_start_x) / maxf(_active_foil.size.x * 0.65, 1.0), 0.0, 1.0)
		_active_foil.tear_progress = prog
		if prog >= 0.85:
			_dragging_tear = false
			_trigger_tear_open()
	elif ev is InputEventScreenDrag:
		var prog := clampf(_active_foil.tear_progress + ev.relative.x / maxf(_active_foil.size.x * 0.65, 1.0), 0.0, 1.0)
		_active_foil.tear_progress = prog
		if prog >= 0.78:
			_trigger_tear_open()

func _trigger_tear_open() -> void:
	if _active_foil == null:
		return
	var foil := _active_foil
	_active_foil = null
	if _tear_hint:
		_tear_hint.text = "咔嚓！卡包已撕开……"
	# 闪光爆发遮罩
	var flash := ColorRect.new()
	flash.color = Color(_selected_pack.get("accent", Color("ffe08c")), 0.0)
	flash.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_container.add_child(flash)

	var tw := create_tween()
	tw.tween_property(foil, "tear_progress", 1.2, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(foil, "scale", Vector2(1.06, 1.06), 0.24)
	tw.parallel().tween_property(flash, "color:a", 0.55, 0.22)
	tw.tween_property(foil, "modulate:a", 0.0, 0.16)
	tw.parallel().tween_property(flash, "color:a", 0.0, 0.24)
	tw.tween_callback(func() -> void:
		flash.queue_free()
		_roll_and_show_reveal()
	)

# 阶段 3：抽卡并展示逐张翻牌舞台
func _roll_and_show_reveal() -> void:
	_drawn_items.clear()
	_flipped_flags.clear()
	_card_tiles.clear()

	var new_flags: Array[bool] = []
	var pool: Array = []
	if str(_selected_pack.mode) == "theme":
		var ids := ScanArtRef.related(str(_selected_pack.id))
		ids.shuffle()
		for i in mini(_cards_per_pack, ids.size()):
			pool.append(ids[i])
	else:
		var prefix := str(_selected_pack.id) + "-"
		var all_c: Array[CardData] = []
		for c: CardData in CardDatabaseRef.get_all_cards():
			if c.id.begins_with(prefix):
				all_c.append(c)
		all_c.shuffle()
		for i in mini(_cards_per_pack, all_c.size()):
			pool.append(all_c[i])

	for item in pool:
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

	_clear_stage()
	var vbox := VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	vbox.add_theme_constant_override("separation", 16)
	_stage_container.add_child(vbox)

	var top_hint := Label.new()
	top_hint.text = "%s  ·  点击每张卡背逐张揭晓（末位为高光压轴槽），或点击「全部翻开」" % str(_selected_pack.title)
	top_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_hint.add_theme_font_size_override("font_size", 17)
	top_hint.add_theme_color_override("font_color", UIThemeRef.get_palette().accent_bright)
	vbox.add_child(top_hint)

	var grid := GridContainer.new()
	grid.columns = 4 if _drawn_items.size() > 5 else 5
	grid.size_flags_vertical = SIZE_EXPAND_FILL
	grid.size_flags_horizontal = SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 14)
	vbox.add_child(grid)

	for i in _drawn_items.size():
		var is_hit := (i == _drawn_items.size() - 1)
		var tile := _create_reveal_tile(i, _drawn_items[i], new_flags[i], is_hit)
		grid.add_child(tile)
		_card_tiles.append(tile)
		tile.modulate.a = 0.0
		tile.create_tween().tween_property(tile, "modulate:a", 1.0, 0.22).set_delay(i * 0.05)

	var bar := HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 16)
	vbox.add_child(bar)

	var btn_shelf := Button.new()
	btn_shelf.text = "返回卡包货架"
	btn_shelf.custom_minimum_size = Vector2(160, 48)
	btn_shelf.pressed.connect(_show_shelf)
	bar.add_child(btn_shelf)

	_btn_flip_all = Button.new()
	_btn_flip_all.text = "全部翻开"
	_btn_flip_all.theme_type_variation = "Primary"
	_btn_flip_all.custom_minimum_size = Vector2(180, 48)
	_btn_flip_all.pressed.connect(_flip_all)
	bar.add_child(_btn_flip_all)

	_btn_again = Button.new()
	_btn_again.text = "再来一包"
	_btn_again.custom_minimum_size = Vector2(180, 48)
	_btn_again.pressed.connect(_show_tear_stage)
	bar.add_child(_btn_again)

func _create_reveal_tile(idx: int, item: Variant, is_new: bool, is_hit: bool) -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = SIZE_EXPAND_FILL
	panel.size_flags_vertical = SIZE_EXPAND_FILL
	panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var accent: Color = _selected_pack.get("accent", Color("e4b96b"))
	if is_hit:
		var glow_sb := UIThemeRef._box(UIThemeRef.get_palette().panel_elevated, accent, 2, 10, Vector2(8, 8), Color(accent, 0.32), 10)
		panel.add_theme_stylebox_override("panel", glow_sb)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	panel.add_child(col)

	var art := TextureRect.new()
	art.name = "CardArt"
	art.texture = CARD_BACK
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.size_flags_vertical = SIZE_EXPAND_FILL
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(art)

	var name_lbl := Label.new()
	name_lbl.name = "CardLabel"
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.clip_text = true
	name_lbl.add_theme_font_size_override("font_size", 15)
	name_lbl.text = "★ 压轴罕贵 · 点击翻开" if is_hit else "点击翻开"
	name_lbl.add_theme_color_override("font_color", accent if is_hit else UIThemeRef.get_palette().text_muted)
	col.add_child(name_lbl)

	panel.set_meta("is_new", is_new)
	panel.set_meta("is_hit", is_hit)
	panel.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			if not _flipped_flags[idx]:
				_flip_one(idx)
			else:
				_zoom_card(art.texture)
	)
	return panel

func _flip_one(idx: int) -> void:
	if idx < 0 or idx >= _flipped_flags.size() or _flipped_flags[idx]:
		return
	_flipped_flags[idx] = true
	var tile := _card_tiles[idx]
	var art := tile.find_child("CardArt", true, false) as TextureRect
	var lbl := tile.find_child("CardLabel", true, false) as Label
	var item: Variant = _drawn_items[idx]
	var cid: String = item.id if item is CardData else str(item)
	var title_txt: String = item.card_name if item is CardData else cid
	var is_new := bool(tile.get_meta("is_new", false))
	var owned_cnt := int(_album.get_value("owned", cid, 1)) if _album else 1

	art.pivot_offset = art.size * 0.5
	var tw := tile.create_tween()
	tw.tween_property(art, "scale:x", 0.02, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		if item is CardData:
			var tex := CardDatabaseRef.get_art_texture(item)
			if tex:
				art.texture = tex
			else:
				ScanArtRef.render(art, cid, false)
		else:
			ScanArtRef.render(art, cid, false)
		var new_tag := "【NEW】" if is_new else ""
		lbl.text = "%s%s  ×%d" % [new_tag, title_txt, owned_cnt]
		lbl.add_theme_color_override("font_color", UIThemeRef.get_palette().accent_bright if is_new else UIThemeRef.get_palette().text)
	)
	tw.tween_property(art, "scale:x", 1.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _flip_all() -> void:
	var delay_idx := 0
	for i in _flipped_flags.size():
		if not _flipped_flags[i]:
			var target_i := i
			get_tree().create_timer(delay_idx * 0.07).timeout.connect(func() -> void:
				if is_instance_valid(self):
					_flip_one(target_i)
			)
			delay_idx += 1

func _zoom_card(tex: Texture2D) -> void:
	if tex == null or tex == CARD_BACK:
		return
	var curtain := ColorRect.new()
	curtain.color = Color(0.02, 0.04, 0.07, 0.88)
	curtain.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	curtain.z_index = 20
	add_child(curtain)
	var img := TextureRect.new()
	img.texture = tex
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	img.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	img.offset_left = 120
	img.offset_right = -120
	img.offset_top = 48
	img.offset_bottom = -48
	curtain.add_child(img)
	curtain.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed:
			curtain.queue_free()
	)
