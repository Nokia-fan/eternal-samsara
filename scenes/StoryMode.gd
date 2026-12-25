class_name StoryMode
extends Control

const UIThemeRef := preload("res://core/UITheme.gd")
const GameSettingsRef := preload("res://core/GameSettings.gd")
const CardDatabaseRef := preload("res://data/cards/CardDatabase.gd")
const SettingsDialogRef := preload("res://scenes/SettingsDialog.gd")

const CHAPTERS: Array[Dictionary] = [
	{
		"id": "saka_prologue",
		"index": "CHAPTER 01",
		"title": "萨卡篇 · 映界初醒",
		"faction": "反抗军 · 鬼莲小队",
		"theme_id": "rebel",
		"cover_card": "M1-07",
		"status": "序章试玩",
		"playable": true,
		"deck_preset": "M1 · 赤炎",
		"summary": "映界裂隙骤开，鬼莲见习战士萨卡与死神乌玛、钢多、伊娃在赤炎废墟中迎战希望圣域的先遣部队。掌握双层攻防与护卫铁律，开启逆行因果的第一战。",
		"highlights": [
			"核心阵营：鬼莲小队 / 赤炎战团",
			"教学要点：法力门槛、防守区护卫、战魂突破",
			"当前状态：已接入序章试玩对局，完整剧情关卡持续扩充中",
		],
	},
	{
		"id": "sanctuary_light",
		"index": "CHAPTER 02",
		"title": "希望圣域 · 神权之光",
		"faction": "希望圣域 · 天使战团",
		"theme_id": "sanctuary",
		"cover_card": "M1-80",
		"status": "筹备中",
		"playable": false,
		"deck_preset": "M1 · 圣骸",
		"summary": "高悬于圣城之上的圣童·宙与九大天使长降下秩序裁决。纯白灵质笼罩大地，唯有参透圣骸与神键的秘密方能撬动既定的命运之轮。",
		"highlights": [
			"核心阵营：希望圣域 / 天使 / 上古圣骸",
			"章节规划：圣域试炼三连战 + 路希菲尔德终局战",
			"当前状态：章节框架已就绪，剧情脚本开发中",
		],
	},
	{
		"id": "mecha_horizon",
		"index": "CHAPTER 03",
		"title": "星武装机 · 苍穹铁翼",
		"faction": "M8 星武装机 · 机甲编队",
		"theme_id": "mecha",
		"cover_card": "M8-03",
		"status": "筹备中",
		"playable": false,
		"deck_preset": "M8 · 星武装机",
		"summary": "来自高轨遗迹的星武装机编队苏醒，重装甲载具与昼夜行者在铁幕之下展开高强度战术协同。",
		"highlights": [
			"核心阵营：星武装机 / 轩辕变幻 / 天机",
			"章节规划：机甲协同战 + 变幻升阶教学关卡",
			"当前状态：章节框架已就绪，剧情脚本开发中",
		],
	},
	{
		"id": "phantom_codex",
		"index": "CHAPTER 04",
		"title": "幻典与灵境 · 穿镜奇缘",
		"faction": "幻典战灵 · 迪亚比露",
		"theme_id": "phantom",
		"cover_card": "S12-C01",
		"status": "筹备中",
		"playable": false,
		"deck_preset": "S12 · 迪亚比露（项目试玩）",
		"summary": "当秘境魔导典籍与镜界裂隙重叠，幻典战灵与迪亚比露的异界回响交织出全新的连锁博弈。",
		"highlights": [
			"核心阵营：幻典战灵 / 迪亚比露 / 元气幻兽",
			"章节规划：连锁响应进阶关卡 + 镜像挑战",
			"当前状态：章节框架已就绪，剧情脚本开发中",
		],
	},
]

var _selected_idx: int = 0
var _chapter_buttons: Array[PanelContainer] = []
var _detail_cover: TextureRect
var _detail_index: Label
var _detail_title: Label
var _detail_faction: Label
var _detail_summary: Label
var _detail_highlights: VBoxContainer
var _btn_play: Button
var _btn_apply_theme: Button

func _ready() -> void:
	GameSettingsRef.load_settings()
	CardDatabaseRef.initialize()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	UIThemeRef.apply_to(self)

	var bus := get_node_or_null("/root/EventBus")
	if bus and bus.has_signal("theme_changed"):
		bus.theme_changed.connect(_on_theme_changed)

	var bg := preload("res://scenes/ArenaBackground.gd").new()
	bg.catalog = true
	add_child(bg)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	root.offset_left = 36
	root.offset_top = 18
	root.offset_right = -36
	root.offset_bottom = -28
	root.add_theme_constant_override("separation", 20)
	add_child(root)

	# 顶部栏
	var top := HBoxContainer.new()
	top.custom_minimum_size.y = 48
	top.add_theme_constant_override("separation", 14)
	root.add_child(top)

	var back_btn := Button.new()
	back_btn.text = "返回主大厅"
	back_btn.custom_minimum_size = Vector2(138, 42)
	back_btn.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/Home.tscn"))
	top.add_child(back_btn)

	var page_title := Label.new()
	page_title.text = "永 恒 之 轮    /    剧 情 模 式"
	page_title.add_theme_font_size_override("font_size", 24)
	page_title.add_theme_color_override("font_color", UIThemeRef.get_palette().accent_bright)
	page_title.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(page_title)

	var settings_btn := Button.new()
	settings_btn.text = "设置 / 主题"
	settings_btn.theme_type_variation = "Ghost"
	settings_btn.custom_minimum_size = Vector2(130, 40)
	settings_btn.pressed.connect(func() -> void: SettingsDialogRef.open(self))
	top.add_child(settings_btn)

	# 主内容两栏：左章节列表，右章节详情
	var body := HBoxContainer.new()
	body.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 24)
	root.add_child(body)

	# 左侧章节列表
	var left_scroll := ScrollContainer.new()
	left_scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	left_scroll.size_flags_stretch_ratio = 1.05
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(left_scroll)

	var chapter_list := VBoxContainer.new()
	chapter_list.size_flags_horizontal = SIZE_EXPAND_FILL
	chapter_list.add_theme_constant_override("separation", 14)
	left_scroll.add_child(chapter_list)

	for i in CHAPTERS.size():
		var ch: Dictionary = CHAPTERS[i]
		var card := _build_chapter_card(ch, i)
		chapter_list.add_child(card)
		_chapter_buttons.append(card)

	# 右侧章节详情面板
	var detail_panel := PanelContainer.new()
	detail_panel.size_flags_horizontal = SIZE_EXPAND_FILL
	detail_panel.size_flags_stretch_ratio = 1.15
	detail_panel.theme_type_variation = "CardPanel"
	body.add_child(detail_panel)

	var d_box := VBoxContainer.new()
	d_box.add_theme_constant_override("separation", 14)
	detail_panel.add_child(d_box)

	var hero_row := HBoxContainer.new()
	hero_row.add_theme_constant_override("separation", 20)
	d_box.add_child(hero_row)

	_detail_cover = TextureRect.new()
	_detail_cover.custom_minimum_size = Vector2(215, 300)
	_detail_cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_cover.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hero_row.add_child(_detail_cover)

	var meta_col := VBoxContainer.new()
	meta_col.size_flags_horizontal = SIZE_EXPAND_FILL
	meta_col.add_theme_constant_override("separation", 8)
	hero_row.add_child(meta_col)

	_detail_index = Label.new()
	_detail_index.add_theme_font_size_override("font_size", 14)
	meta_col.add_child(_detail_index)

	_detail_title = Label.new()
	_detail_title.add_theme_font_size_override("font_size", 32)
	_detail_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	meta_col.add_child(_detail_title)

	_detail_faction = Label.new()
	_detail_faction.add_theme_font_size_override("font_size", 17)
	meta_col.add_child(_detail_faction)

	meta_col.add_child(HSeparator.new())

	_detail_summary = Label.new()
	_detail_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_summary.add_theme_font_size_override("font_size", 17)
	_detail_summary.size_flags_vertical = SIZE_EXPAND_FILL
	meta_col.add_child(_detail_summary)

	d_box.add_child(HSeparator.new())

	var hl_title := Label.new()
	hl_title.text = "章节情报与路线"
	hl_title.add_theme_font_size_override("font_size", 18)
	d_box.add_child(hl_title)

	_detail_highlights = VBoxContainer.new()
	_detail_highlights.add_theme_constant_override("separation", 8)
	_detail_highlights.size_flags_vertical = SIZE_EXPAND_FILL
	d_box.add_child(_detail_highlights)

	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 14)
	d_box.add_child(action_row)

	_btn_apply_theme = Button.new()
	_btn_apply_theme.custom_minimum_size = Vector2(210, 50)
	_btn_apply_theme.pressed.connect(_on_apply_chapter_theme)
	action_row.add_child(_btn_apply_theme)

	_btn_play = Button.new()
	_btn_play.theme_type_variation = "Primary"
	_btn_play.size_flags_horizontal = SIZE_EXPAND_FILL
	_btn_play.custom_minimum_size = Vector2(0, 50)
	_btn_play.pressed.connect(_on_play_chapter)
	action_row.add_child(_btn_play)

	_select_chapter(0)

func _build_chapter_card(ch: Dictionary, idx: int) -> PanelContainer:
	var pal := UIThemeRef.get_palette(str(ch.theme_id))
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(0, 146)
	panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 16)
	panel.add_child(hbox)

	var cover := TextureRect.new()
	cover.custom_minimum_size = Vector2(86, 120)
	cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cover.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var c_data := CardDatabaseRef.get_card(str(ch.cover_card))
	if c_data:
		cover.texture = CardDatabaseRef.get_art_texture(c_data)
	hbox.add_child(cover)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 4)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(col)

	var row1 := HBoxContainer.new()
	row1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(row1)

	var idx_lbl := Label.new()
	idx_lbl.text = str(ch.index)
	idx_lbl.size_flags_horizontal = SIZE_EXPAND_FILL
	idx_lbl.add_theme_font_size_override("font_size", 13)
	idx_lbl.add_theme_color_override("font_color", pal.accent)
	row1.add_child(idx_lbl)

	var tag := Label.new()
	tag.text = "  %s  " % str(ch.status)
	tag.add_theme_font_size_override("font_size", 13)
	tag.add_theme_color_override("font_color", pal.success if bool(ch.playable) else pal.text_muted)
	row1.add_child(tag)

	var title_lbl := Label.new()
	title_lbl.text = str(ch.title)
	title_lbl.add_theme_font_size_override("font_size", 22)
	title_lbl.add_theme_color_override("font_color", pal.accent_bright)
	col.add_child(title_lbl)

	var fac_lbl := Label.new()
	fac_lbl.text = str(ch.faction)
	fac_lbl.add_theme_font_size_override("font_size", 14)
	fac_lbl.add_theme_color_override("font_color", pal.secondary)
	col.add_child(fac_lbl)

	var brief := Label.new()
	brief.text = str(ch.summary)
	brief.clip_text = true
	brief.add_theme_font_size_override("font_size", 13)
	brief.add_theme_color_override("font_color", pal.text_muted)
	col.add_child(brief)

	panel.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_select_chapter(idx)
	)
	return panel

func _select_chapter(idx: int) -> void:
	_selected_idx = clampi(idx, 0, CHAPTERS.size() - 1)
	var ch: Dictionary = CHAPTERS[_selected_idx]
	var pal := UIThemeRef.get_palette(str(ch.theme_id))

	for i in _chapter_buttons.size():
		var c_pal := UIThemeRef.get_palette(str(CHAPTERS[i].theme_id))
		var is_sel := (i == _selected_idx)
		var sb := UIThemeRef._box(
			c_pal.panel_elevated if is_sel else c_pal.panel_bg,
			c_pal.accent_bright if is_sel else c_pal.border,
			2 if is_sel else 1,
			12,
			Vector2(14, 10),
			Color(c_pal.accent, 0.28) if is_sel else Color(0, 0, 0, 0.25),
			10 if is_sel else 4
		)
		_chapter_buttons[i].add_theme_stylebox_override("panel", sb)

	var cover_data := CardDatabaseRef.get_card(str(ch.cover_card))
	_detail_cover.texture = CardDatabaseRef.get_art_texture(cover_data) if cover_data else null
	_detail_index.text = "%s  ·  %s" % [str(ch.index), str(ch.status)]
	_detail_index.add_theme_color_override("font_color", pal.accent)
	_detail_title.text = str(ch.title)
	_detail_title.add_theme_color_override("font_color", pal.accent_bright)
	_detail_faction.text = str(ch.faction)
	_detail_faction.add_theme_color_override("font_color", pal.secondary)
	_detail_summary.text = str(ch.summary)

	for child in _detail_highlights.get_children():
		child.queue_free()
	for item: String in ch.highlights:
		var lbl := Label.new()
		lbl.text = "◆  " + item
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_font_size_override("font_size", 15)
		_detail_highlights.add_child(lbl)

	_btn_apply_theme.text = "套用本篇主题：%s" % pal.name
	if bool(ch.playable):
		_btn_play.disabled = false
		_btn_play.text = "进入序章试玩对局"
	else:
		_btn_play.disabled = true
		_btn_play.text = "章节关卡开发中 · 敬请期待"

func _on_apply_chapter_theme() -> void:
	var ch: Dictionary = CHAPTERS[_selected_idx]
	GameSettingsRef.set_val("theme_id", str(ch.theme_id))

func _on_play_chapter() -> void:
	var ch: Dictionary = CHAPTERS[_selected_idx]
	if not bool(ch.playable):
		return
	get_tree().set_meta("game_mode", "story")
	get_tree().set_meta("story_chapter", str(ch.id))
	get_tree().set_meta("auto_rival", true)
	get_tree().set_meta("difficulty", int(GameSettingsRef.get_val("default_difficulty", 1)))
	get_tree().change_scene_to_file("res://scenes/DuelArena.tscn")

func _on_theme_changed(theme_id: String) -> void:
	UIThemeRef.apply_to(self, theme_id)
	_select_chapter(_selected_idx)
