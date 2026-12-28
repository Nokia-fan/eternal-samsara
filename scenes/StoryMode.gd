class_name StoryMode
extends Control

const UIThemeRef := preload("res://core/UITheme.gd")
const GameSettingsRef := preload("res://core/GameSettings.gd")
const CardDatabaseRef := preload("res://data/cards/CardDatabase.gd")
const SettingsDialogRef := preload("res://scenes/SettingsDialog.gd")
const Illustration := preload("res://scenes/Illustration.gd")
const PrintShowcase := preload("res://scenes/PrintShowcase.gd")
const SafeFrame := preload("res://scenes/SafeFrame.gd")
const Campaign := preload("res://core/StarCampaign.gd")

# 展示卡是本章的关联实卡，独立于对局选用的卡组。
const CHAPTERS: Array[Dictionary] = [
	{
		"id": "saka_prologue",
		"series": "萨卡篇",
		"title": "映界初醒",
		"faction": "反抗军 · 鬼莲小队",
		"theme_id": "rebel",
		"art": "chapters/awakening",
		"cards": ["M1-149", "M1-80", "M1-82", "M1-83", "M1-76", "M1-78", "M1-79", "G1-40"],
		"brief": "伊娃在寻找被掩埋的力量与真相。反抗军的圣骸各有所长，「不破」能展开灵盾，「映电」弥补鬼莲小队的空战劣势，「业火」能隐蔽狙击。四人奔过巨臂的场景为本作想象。",
		"playable": true,
		"deck_preset": "M1 · 赤炎",
		"summary": "在希望圣域，天使守护秩序，反抗军争取自由。\n见习战士萨卡随鬼莲小队深入遗迹，寻找圣骸。",
		"route": "法力门槛   /   防守区护卫   /   战魂突破",
	},
	{
		"id": "sanctuary_light",
		"series": "希望圣域",
		"title": "神权之光",
		"faction": "希望圣域 · 神眷与虚华",
		"theme_id": "sanctuary",
		"art": "chapters/sanctuary",
		"cards": ["M2-47", "M2-51", "M3-95", "M10-93", "M1-150", "M1-70", "M2-93", "SP-154"],
		"brief": "漫画人物简介提到，神眷菲尼斯与萨卡是旧友。在实卡上，菲尼斯可从牌库寻找神键。云中的环城取材于「伊甸天枢」，掠过城顶的金色羽片取自「神键—羽」。",
		"playable": false,
		"deck_preset": "M1 · 圣骸",
		"summary": "云端的伊甸天枢，守着腐坏指针的封印。\n“再无牵挂，我将独自前行。”——菲尼斯",
		"route": "圣域试炼   /   神键攻防",
	},
	{
		"id": "mecha_horizon",
		"series": "星武装机",
		"title": "苍穹铁翼",
		"faction": "M8 星武装机 · 天魁与河图",
		"theme_id": "mecha",
		"art": "chapters/sortie",
		"cards": ["M8-03", "M8-04", "M8-06", "M8-68", "M8-01", "M8-05", "M8-66", "M8-32"],
		"brief": "刑事课追着两行痕迹查案。天海市的保健室里，静让星轮带小怜先走。小怜却怕他们把自己带回去。进入选关页，可先读剧场手记，再任选一场实卡演练。",
		"playable": true,
		"deck_preset": "M8 · 星武装机",
		"summary": "静想保护星轮，小怜却害怕被带回去。\n读剧场手记，或与星轮一起试演。",
		"route": "牌桌番外   /   撤离演练   /   拟态训练",
	},
	{
		"id": "phantom_codex",
		"series": "幻典与灵境",
		"title": "穿镜奇缘",
		"faction": "M8 幻典战灵   /   S12 迪亚比露",
		"theme_id": "phantom",
		"art": "chapters/mirror",
		"cards": ["M8-18", "M8-74", "S12-C02", "S12-C06", "S12-C01", "S12-C04", "S12-C07", "S12-C08"],
		"brief": "未梦的卷轴是进入感知系统的钥匙。普通阅读器可存六体幻典灵，参加「幻域冒险」的才称为幻典战灵。镜中发饰来自迪亚比露，她对阿斯卡特的感情动摇了封印。两则故事并置，尚无资料证实二人相遇。",
		"playable": false,
		"deck_preset": "S12 · 迪亚比露（项目试玩）",
		"summary": "借助幻想阅读器，未梦能扮演典籍中的角色。\n另一则故事里，迪亚比露心中的魔神逐渐苏醒。",
		"route": "连锁响应进阶   /   镜像挑战",
	},
]

var _selected_idx := -1
var _touch_target := 0.0
var _chapter_buttons: Array[Button] = []
var _print_buttons: Array[Button] = []
var _print_images: Array[TextureRect] = []
var _menu := Control.new()
var _fallback := ColorRect.new()
var _detail_cover := TextureRect.new()
var _detail_index := Label.new()
var _detail_title := Label.new()
var _detail_summary := Label.new()
var _detail_route := Label.new()
var _btn_play: Button
var _btn_apply_theme: Button
var _btn_view: Button
var _btn_clues: Button
var _return_from_art: Button
var _fade: Tween

func _ready() -> void:
	preload("res://scenes/WebTouchCancel.gd").install(self)
	_touch_target = SafeFrame.touch_target(get_viewport())
	GameSettingsRef.load_settings()
	CardDatabaseRef.initialize()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	UIThemeRef.apply_to(self)
	var bus := get_node_or_null("/root/EventBus")
	if bus:
		bus.theme_changed.connect(_on_theme_changed)

	_full(self, _fallback)
	_full(self, _detail_cover)
	_detail_cover.name = "ChapterArt"
	_detail_cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_cover.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_full(self, _menu)
	_shade(Vector2.RIGHT, [0.0, 0.18, 0.38, 0.57, 1.0], [0.84, 0.68, 0.33, 0.0, 0.0])
	_shade(Vector2.DOWN, [0.0, 0.17, 0.44, 0.66, 0.86, 1.0], [0.55, 0.0, 0.0, 0.48, 0.85, 0.96])

	var safe := SafeFrame.new()
	_menu.add_child(safe)
	var layout := VBoxContainer.new()
	safe.add_child(layout)
	layout.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	layout.anchor_left = 0.05
	layout.anchor_right = 0.95
	layout.anchor_top = 0.032
	layout.anchor_bottom = 0.954
	layout.add_theme_constant_override("separation", 20)
	_build_header(layout)

	var body := Control.new()
	body.size_flags_vertical = SIZE_EXPAND_FILL
	layout.add_child(body)
	_build_description(body)
	_build_cards(body)
	_build_chapters(layout)

	_return_from_art = _button(self, "", _show_art.bind(false))
	_return_from_art.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_return_from_art.accessibility_name = "返回剧情选章"
	for state in ["normal", "hover", "focus", "pressed", "hover_pressed"]:
		_return_from_art.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_return_from_art.hide()
	var initial := 2 if get_tree().has_meta("back_to_mecha") else 0
	if initial == 2: get_tree().remove_meta("back_to_mecha")
	_select_chapter(initial)
	_chapter_buttons[initial].grab_focus()

func _full(parent: Control, layer: Control) -> void:
	parent.add_child(layer)
	layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	layer.mouse_filter = MOUSE_FILTER_IGNORE

func _shade(direction: Vector2, stops: Array, opacity: Array) -> void:
	var fade := GradientTexture2D.new()
	fade.fill_to = direction
	fade.gradient = Gradient.new()
	fade.gradient.offsets = PackedFloat32Array(stops)
	var colors := PackedColorArray()
	for a: float in opacity:
		colors.append(Color(0.01, 0.022, 0.05, a))
	fade.gradient.colors = colors
	var shade := TextureRect.new()
	shade.texture = fade
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_full(_menu, shade)

func _button(parent: Control, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(0, maxf(_touch_target, 72))
	button.add_theme_font_size_override("font_size", 24)
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	# Button 原生处理触摸。系统取消时仍让它正常弹起，跳过这次点击。
	button.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventScreenTouch and event.canceled:
			button.set_meta("touch_cancelled", true)
		elif button.has_meta("touch_cancelled"):
			button.remove_meta("touch_cancelled")
	)
	button.pressed.connect(func() -> void:
		if not button.has_meta("touch_cancelled"):
			action.call()
	)
	parent.add_child(button)
	return button

func _label(parent: Control, label: Label, font_size: int, color: Color) -> Label:
	parent.add_child(label)
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.65))
	label.add_theme_constant_override("shadow_offset_y", 2)
	return label

func _build_header(layout: VBoxContainer) -> void:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 18)
	layout.add_child(bar)
	var back := _button(bar, "返回大厅", _go_home)
	back.theme_type_variation = "Ghost"
	back.custom_minimum_size.x = 174
	var heading := _label(bar, Label.new(), 25, Color("ffefd1"))
	heading.text = "剧情模式"
	heading.size_flags_horizontal = SIZE_EXPAND_FILL

	_btn_view = _button(bar, "查看插画", _show_art.bind(true))
	_btn_view.theme_type_variation = "Ghost"
	_btn_view.custom_minimum_size.x = 178
	_btn_view.tooltip_text = "隐藏界面，点按画面或按 Esc 返回"
	var settings := _button(bar, "系统设置", func() -> void: SettingsDialogRef.open(self))
	settings.theme_type_variation = "Ghost"
	settings.custom_minimum_size.x = 178

func _build_description(body: Control) -> void:
	var col := VBoxContainer.new()
	body.add_child(col)
	col.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	col.anchor_right = 0.396
	col.anchor_bottom = 0.93
	col.alignment = BoxContainer.ALIGNMENT_END
	col.add_theme_constant_override("separation", 18)
	_label(col, _detail_index, 23, Color.WHITE)
	_label(col, _detail_title, 84, Color("fff7e8"))
	_label(col, _detail_summary, 26, Color("f5f5f5"))
	_detail_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_summary.add_theme_constant_override("line_spacing", 4)
	_label(col, _detail_route, 22, Color.WHITE)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 20)
	col.add_child(actions)
	_btn_play = _button(actions, "序章试玩", _on_play_chapter)
	_btn_play.custom_minimum_size.x = 292
	_btn_play.add_theme_font_size_override("font_size", 27)
	_btn_play.theme_type_variation = "Primary"
	_btn_apply_theme = _button(actions, "套用本篇主题", _on_apply_chapter_theme)
	_btn_apply_theme.custom_minimum_size.x = 238

func _build_cards(body: Control) -> void:
	var col := VBoxContainer.new()
	body.add_child(col)
	col.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	col.anchor_left = 0.635 if _touch_target >= 126 else 0.68
	col.anchor_bottom = 0.93
	col.alignment = BoxContainer.ALIGNMENT_END
	col.add_theme_constant_override("separation", 12)
	_btn_clues = _button(col, "卡面线索", _open_card.bind(0))
	_btn_clues.add_theme_font_size_override("font_size", 22)
	_btn_clues.theme_type_variation = "Ghost"
	_btn_clues.add_theme_stylebox_override("normal", UIThemeRef._box(Color("081121b3"), Color("ffffff47"), 1, 5))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	col.add_child(row)
	for i in 4:
		var button := _button(row, "", _open_card.bind(i))
		button.name = "Print%d" % (i + 1)
		button.custom_minimum_size.y = 174
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		var tex := TextureRect.new()
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_full(button, tex)
		tex.offset_left = 4
		tex.offset_top = 4
		tex.offset_right = -4
		tex.offset_bottom = -4
		_print_buttons.append(button)
		_print_images.append(tex)

func _build_chapters(layout: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	layout.add_child(row)
	for i in CHAPTERS.size():
		var ch := CHAPTERS[i]
		var pal := UIThemeRef.get_palette(ch.theme_id)
		var button := _button(row, "", _select_chapter.bind(i))
		button.name = "Chapter%d" % (i + 1)
		button.custom_minimum_size.y = maxf(_touch_target, 118)
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.accessibility_name = "%02d  %s · %s" % [i + 1, ch.series, ch.title]
		_chapter_buttons.append(button)
		var line := HBoxContainer.new()
		_full(button, line)
		line.offset_left = 20
		line.offset_right = -20
		line.add_theme_constant_override("separation", 20)
		var number := _label(line, Label.new(), 40, pal.accent_bright)
		number.text = "%02d" % (i + 1)
		var name_label := _label(line, Label.new(), 27, Color("fff7eb"))
		name_label.text = ch.series
		name_label.size_flags_horizontal = SIZE_EXPAND_FILL
		var status := _label(line, Label.new(), 20, pal.accent_bright if ch.playable else Color("c4cad8"))
		status.text = "序章试玩" if ch.playable else "筹备中"
		if ch.id == Campaign.CHAPTER: status.text = "三关试演"
		button.accessibility_description = status.text
		button.add_theme_stylebox_override("focus", UIThemeRef._box(Color.TRANSPARENT, Color(pal.accent_bright, 0.78), 2, 0))
		for state in ["hover", "pressed"]:
			button.add_theme_stylebox_override(state, _chapter_style(pal, true))

func _chapter_style(pal: Dictionary, bright: bool) -> StyleBoxFlat:
	var box := UIThemeRef._box(Color(pal.accent, 0.13 if bright else 0.0), Color(pal.accent_bright, 1.0 if bright else 0.4), 0, 0)
	box.border_width_top = 4 if bright else 2
	return box

func _select_chapter(idx: int) -> void:
	var next := clampi(idx, 0, CHAPTERS.size() - 1)
	if next == _selected_idx and _detail_cover.texture:
		return
	_selected_idx = next
	if get_viewport().gui_get_focus_owner() in _chapter_buttons:
		_chapter_buttons[next].grab_focus()
	var ch := CHAPTERS[next]
	var pal := UIThemeRef.get_palette(ch.theme_id)
	for i in _chapter_buttons.size():
		var chapter_pal := UIThemeRef.get_palette(CHAPTERS[i].theme_id)
		_chapter_buttons[i].add_theme_stylebox_override("normal", _chapter_style(chapter_pal, i == next))
		_chapter_buttons[i].modulate.a = 1.0 if i == next else 0.88
	_detail_index.text = "CHAPTER  %02d      /      %s" % [next + 1, ch.faction]
	_detail_index.add_theme_color_override("font_color", pal.accent_bright)
	_detail_title.text = ch.title
	_detail_summary.text = ch.summary
	_detail_route.text = ("对局要点    " if ch.playable else "关卡规划    ") + str(ch.route)
	_detail_route.add_theme_color_override("font_color", pal.accent_bright)
	_btn_play.disabled = not ch.playable
	_btn_play.text = "进入序章试玩" if ch.playable else "章节筹备中"
	if ch.id == Campaign.CHAPTER: _btn_play.text = "选择前期关卡"
	_btn_play.theme = UIThemeRef.build_theme(ch.theme_id)
	_btn_play.add_theme_color_override("font_disabled_color", pal.text_muted)
	_update_theme_button()

	_btn_clues.text = "卡面线索    /    查看全部 %d 张实卡" % ch.cards.size()
	for i in _print_buttons.size():
		var id := str(ch.cards[i])
		var card := CardDatabaseRef.get_card(id)
		var caption := id + "    " + card.card_name if card else id
		_print_buttons[i].accessibility_name = caption
		_print_buttons[i].tooltip_text = caption
		_print_images[i].texture = null
		PrintShowcase.render_card(_print_images[i], id, true)

	_fallback.color = pal.bg_deep
	_btn_view.disabled = true
	_detail_cover.texture = null
	if _fade and _fade.is_valid():
		_fade.kill()
		_fade = null
	Illustration.show_on(_detail_cover, ch.art, _on_art_ready)

func _on_art_ready(_texture: Texture2D) -> void:
	_btn_view.disabled = false
	_detail_cover.modulate.a = 1.0
	if not GameSettingsRef.get_val("reduce_motion", false):
		_fade = create_tween()
		_fade.tween_property(_detail_cover, "modulate:a", 1.0, 0.26 * GameSettingsRef.get_anim_scale()).from(0.42)

func _open_card(slot: int) -> void:
	var cards: Array = CHAPTERS[_selected_idx].cards
	var info := CHAPTERS[_selected_idx]
	PrintShowcase.open(self, cards[slot], cards, info.brief, info.art)

func _show_art(enabled: bool) -> void:
	_menu.visible = not enabled
	_return_from_art.visible = enabled
	_detail_cover.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if enabled else TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if enabled:
		_return_from_art.grab_focus()
	else:
		_btn_view.grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if not _menu.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_show_art(false)

func _go_home() -> void:
	get_tree().change_scene_to_file("res://scenes/Home.tscn")

func _update_theme_button() -> void:
	var id: String = CHAPTERS[_selected_idx].theme_id
	_btn_apply_theme.disabled = id == GameSettingsRef.get_theme_id()
	_btn_apply_theme.text = "已套用本篇主题" if _btn_apply_theme.disabled else "套用本篇主题"
	_btn_apply_theme.tooltip_text = UIThemeRef.get_palette(id).name
	_btn_apply_theme.add_theme_color_override("font_disabled_color", UIThemeRef.get_palette(id).accent_bright)

func _on_apply_chapter_theme() -> void:
	GameSettingsRef.set_val("theme_id", CHAPTERS[_selected_idx].theme_id)

func _on_play_chapter() -> void:
	var ch := CHAPTERS[_selected_idx]
	if not bool(ch.playable):
		return
	if ch.id == Campaign.CHAPTER:
		get_tree().change_scene_to_file(Campaign.OPENING)
		return
	get_tree().set_meta("game_mode", "story")
	get_tree().set_meta("story_chapter", str(ch.id))
	get_tree().set_meta("auto_rival", true)
	get_tree().set_meta("difficulty", int(GameSettingsRef.get_val("default_difficulty", 1)))
	get_tree().change_scene_to_file("res://scenes/DuelArena.tscn")

func _on_theme_changed(theme_id: String) -> void:
	UIThemeRef.apply_to(self, theme_id)
	_update_theme_button()
