extends Control

const UIThemeRef := preload("res://core/UITheme.gd")
const GameSettingsRef := preload("res://core/GameSettings.gd")
const SettingsDialogRef := preload("res://scenes/SettingsDialog.gd")
const RulesHelpDialogRef := preload("res://scenes/RulesHelpDialog.gd")
const PackOpenerRef := preload("res://scenes/PackOpener.gd")
const AlphaArt := preload("res://scenes/AlphaArt.gd")
const Scans := preload("res://scenes/ScanArt.gd")

const GOLD := Color("eaca87")
var album_path := "user://album.cfg"
var album := ConfigFile.new()
var pages := VBoxContainer.new()
var results: HBoxContainer
var count: Label
var series := "M1"
var difficulty := OptionButton.new()

var _shade_rect: TextureRect
var _title_sub: Label
var _theme_chip_btn: Button
var _album_chip: Label
var _deck_chip: Label
var _home_deck_name := ""
var _mode_cards: Array[PanelContainer] = []

func _ready() -> void:
	GameSettingsRef.load_settings()
	CardDatabase.initialize()
	Scans.setup()
	UIThemeRef.apply_to(self)

	var bus := get_node_or_null("/root/EventBus")
	if bus and bus.has_signal("theme_changed"):
		bus.theme_changed.connect(_on_theme_changed)

	var profile := _read_web_profile()
	if profile.is_empty():
		album.load(album_path)
	else:
		album_path = _album_path_for_profile(profile)
		var owned: Dictionary = JSON.parse_string(str(JavaScriptBridge.eval("JSON.stringify(window.ewAlbum || {})")))
		for code: String in owned:
			album.set_value("owned", code, int(owned[code]))

	# 背景层：星轨 + 动态主视觉 + 左侧暗色渐变遮罩
	var mat := preload("res://scenes/ArenaBackground.gd").new()
	add_child(mat)
	mat.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

	var art := AlphaArt.new()
	add_child(art)
	art.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	art.anchor_left = 0.45

	_shade_rect = TextureRect.new()
	_shade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade_rect)
	_shade_rect.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_update_shade()

	# 顶部状态导航栏
	_build_top_bar()

	# 左侧主大厅交互区
	add_child(pages)
	pages.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	pages.anchor_left = 0.055
	pages.anchor_right = 0.485
	pages.anchor_top = 0.095
	pages.anchor_bottom = 0.945
	pages.alignment = BoxContainer.ALIGNMENT_CENTER
	pages.add_theme_constant_override("separation", 18)

	_build_hero_header()
	_build_mode_cards()
	_build_utility_dock()
	_refresh_status_chips()

func _update_shade() -> void:
	var p := UIThemeRef.get_palette()
	var deep: Color = p.bg_deep
	var fade := GradientTexture2D.new()
	fade.gradient = Gradient.new()
	fade.gradient.offsets = PackedFloat32Array([0.0, 0.45, 0.68, 1.0])
	fade.gradient.colors = PackedColorArray([
		Color(deep.r, deep.g, deep.b, 0.95),
		Color(deep.r, deep.g, deep.b, 0.88),
		Color(deep.r, deep.g, deep.b, 0.20),
		Color(deep.r, deep.g, deep.b, 0.0),
	])
	_shade_rect.texture = fade

func _build_top_bar() -> void:
	var bar_panel := PanelContainer.new()
	bar_panel.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	bar_panel.offset_left = 28
	bar_panel.offset_top = 16
	bar_panel.offset_right = -28
	bar_panel.offset_bottom = 72
	add_child(bar_panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 16)
	bar_panel.add_child(hbox)

	var brand := Label.new()
	brand.text = "ETERNAL SAMSARA  ·  映界对战平台"
	brand.add_theme_font_size_override("font_size", 16)
	brand.add_theme_color_override("font_color", UIThemeRef.get_palette().accent)
	brand.size_flags_horizontal = SIZE_EXPAND_FILL
	hbox.add_child(brand)

	_deck_chip = Label.new()
	_deck_chip.add_theme_font_size_override("font_size", 14)
	_deck_chip.add_theme_color_override("font_color", UIThemeRef.get_palette().text_muted)
	hbox.add_child(_deck_chip)

	_album_chip = Label.new()
	_album_chip.add_theme_font_size_override("font_size", 14)
	_album_chip.add_theme_color_override("font_color", UIThemeRef.get_palette().secondary)
	hbox.add_child(_album_chip)

	_theme_chip_btn = Button.new()
	_theme_chip_btn.theme_type_variation = "Ghost"
	_theme_chip_btn.custom_minimum_size = Vector2(165, 34)
	_theme_chip_btn.pressed.connect(func() -> void: SettingsDialogRef.open(self))
	hbox.add_child(_theme_chip_btn)

	var help_btn := Button.new()
	help_btn.text = "规则帮助"
	help_btn.theme_type_variation = "Ghost"
	help_btn.custom_minimum_size = Vector2(104, 34)
	help_btn.pressed.connect(func() -> void: RulesHelpDialogRef.open(self))
	hbox.add_child(help_btn)

	var settings_btn := Button.new()
	settings_btn.text = "系统设置"
	settings_btn.theme_type_variation = "Primary"
	settings_btn.custom_minimum_size = Vector2(116, 34)
	settings_btn.pressed.connect(func() -> void: SettingsDialogRef.open(self))
	hbox.add_child(settings_btn)

func _build_hero_header() -> void:
	var p := UIThemeRef.get_palette()
	var head := VBoxContainer.new()
	head.add_theme_constant_override("separation", 4)
	pages.add_child(head)

	_label(head, "E T E R N A L     S A M S A R A", 18, p.accent)
	_label(head, "永 恒 之 轮", 78, Color("fbf3df"))
	_title_sub = _label(head, "映界轮回   ·   自由对弈与剧情战役", 20, p.text_muted)
	pages.add_child(HSeparator.new())

func _build_mode_cards() -> void:
	var p := UIThemeRef.get_palette()

	# 卡片 1：自由模式（核心对战）
	var free_card := PanelContainer.new()
	free_card.theme_type_variation = "CardPanel"
	pages.add_child(free_card)
	_mode_cards.append(free_card)

	var free_box := VBoxContainer.new()
	free_box.add_theme_constant_override("separation", 12)
	free_card.add_child(free_box)

	var free_head := HBoxContainer.new()
	free_box.add_child(free_head)
	var free_title_col := VBoxContainer.new()
	free_title_col.size_flags_horizontal = SIZE_EXPAND_FILL
	free_head.add_child(free_title_col)
	_label(free_title_col, "自 由 模 式", 28, p.accent_bright)
	_label(free_title_col, "任意卡组快速开战  ·  人机对战与本地双控沙盒", 14, p.text_muted)

	var diff_col := HBoxContainer.new()
	diff_col.add_theme_constant_override("separation", 8)
	free_head.add_child(diff_col)
	var diff_lbl := Label.new()
	diff_lbl.text = "AI 难度"
	diff_lbl.add_theme_font_size_override("font_size", 14)
	diff_lbl.add_theme_color_override("font_color", p.text_muted)
	diff_col.add_child(diff_lbl)

	difficulty.custom_minimum_size = Vector2(126, 38)
	difficulty.add_theme_font_size_override("font_size", 16)
	for title: String in ["入门", "标准", "进阶"]:
		difficulty.add_item(title)
	var default_diff := int(get_tree().get_meta("difficulty", int(GameSettingsRef.get_val("default_difficulty", 1))))
	difficulty.select(clampi(default_diff, 0, 2))
	difficulty.item_selected.connect(func(idx: int) -> void:
		GameSettingsRef.set_val("default_difficulty", idx)
	)
	diff_col.add_child(difficulty)

	var free_actions := HBoxContainer.new()
	free_actions.add_theme_constant_override("separation", 12)
	free_box.add_child(free_actions)

	var btn_ai := Button.new()
	btn_ai.text = "开始人机对战"
	btn_ai.theme_type_variation = "Primary"
	btn_ai.custom_minimum_size = Vector2(0, 56)
	btn_ai.size_flags_horizontal = SIZE_EXPAND_FILL
	btn_ai.add_theme_font_size_override("font_size", 22)
	btn_ai.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn_ai.pressed.connect(_play.bind(true))
	free_actions.add_child(btn_ai)

	var btn_sandbox := Button.new()
	btn_sandbox.text = "双控沙盒练习"
	btn_sandbox.custom_minimum_size = Vector2(210, 56)
	btn_sandbox.add_theme_font_size_override("font_size", 18)
	btn_sandbox.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn_sandbox.pressed.connect(_play.bind(false))
	free_actions.add_child(btn_sandbox)

	# 卡片 2：剧情模式（战役章节）
	var story_card := PanelContainer.new()
	story_card.theme_type_variation = "CardPanel"
	pages.add_child(story_card)
	_mode_cards.append(story_card)

	var story_row := HBoxContainer.new()
	story_row.add_theme_constant_override("separation", 16)
	story_card.add_child(story_row)

	var story_info := VBoxContainer.new()
	story_info.size_flags_horizontal = SIZE_EXPAND_FILL
	story_info.add_theme_constant_override("separation", 4)
	story_row.add_child(story_info)

	var s_head := HBoxContainer.new()
	s_head.add_theme_constant_override("separation", 10)
	story_info.add_child(s_head)
	_label(s_head, "剧 情 模 式", 28, p.accent_bright)
	_label(s_head, "  ·  映界编年史", 16, p.secondary)
	_label(story_info, "重温《永恒之轮·萨卡篇》与各大阵营战役章节（含序章试玩入口）", 14, p.text_muted)

	var btn_story := Button.new()
	btn_story.text = "进入章节"
	btn_story.custom_minimum_size = Vector2(170, 54)
	btn_story.add_theme_font_size_override("font_size", 19)
	btn_story.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn_story.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://scenes/StoryMode.tscn")
	)
	story_row.add_child(btn_story)

func _build_utility_dock() -> void:
	var dock := HBoxContainer.new()
	dock.add_theme_constant_override("separation", 12)
	pages.add_child(dock)

	for item in [
		["卡组构筑", "编辑与管理卡组", func() -> void: get_tree().change_scene_to_file("res://scenes/DeckBuilder.tscn")],
		["AI 预组", "112 套全主题构筑", func() -> void: get_tree().change_scene_to_file("res://scenes/AIPresets.tscn")],
		["开包收藏", "拟真撕包与图鉴", _open_pack_simulator],
		["卡面鉴赏", "动态原画浏览", _open_gallery],
		["设置", "主题 / 音频 / 节奏", func() -> void: SettingsDialogRef.open(self)],
	]:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 74)
		btn.size_flags_horizontal = SIZE_EXPAND_FILL
		btn.text = "%s\n%s" % [item[0], item[1]]
		btn.add_theme_font_size_override("font_size", 16)
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.pressed.connect(item[2])
		dock.add_child(btn)

func _open_pack_simulator() -> void:
	PackOpenerRef.open(
		self,
		album,
		album_path,
		func() -> void:
			_sync_album()
			_refresh_status_chips(),
		_confirm_reset_album
	)

func _open_gallery() -> void:
	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	layer.z_index = 40
	var gallery := preload("res://scenes/ArtGallery.gd").new()
	layer.add_child(gallery)
	gallery.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var back := Button.new()
	back.text = "返回大厅"
	back.theme_type_variation = "Primary"
	back.position = Vector2(28, 22)
	back.custom_minimum_size = Vector2(126, 42)
	back.z_index = 5
	back.pressed.connect(layer.queue_free)
	layer.add_child(back)
	add_child(layer)

func _refresh_status_chips() -> void:
	var p := UIThemeRef.get_palette()
	var total := album.get_section_keys("owned").size() if album.has_section("owned") else 0
	if _album_chip:
		_album_chip.text = "收藏：%d 种" % total
	if _theme_chip_btn:
		_theme_chip_btn.text = "主题：%s" % p.name
	if _deck_chip:
		var preferred := str(GameSettingsRef.get_val("active_deck_name", "")).strip_edges()
		_home_deck_name = DeckManager.resolve_saved_deck_name(preferred)
		var shown := _home_deck_name if not _home_deck_name.is_empty() else "默认实卡预组"
		if not _home_deck_name.is_empty() and not DeckManager.is_playable_save(DeckManager.load_deck_from_file(_home_deck_name)):
			shown = "默认实卡预组（所选卡组不可用）"
		_deck_chip.text = "当前卡组：%s" % shown

func _on_theme_changed(theme_id: String) -> void:
	UIThemeRef.apply_to(self, theme_id)
	_update_shade()
	_refresh_status_chips()

func _play(auto: bool) -> void:
	# 主页展示的卡组与本次出战一致。构筑器直接开局仍使用自己的临时快照。
	get_tree().set_meta("home_duel_deck",_home_deck_name)
	get_tree().set_meta("game_mode", "free")
	get_tree().set_meta("difficulty", difficulty.selected)
	get_tree().set_meta("auto_rival", auto)
	var tree := get_tree()
	if tree.change_scene_to_file("res://scenes/DuelArena.tscn") != OK:
		tree.remove_meta("home_duel_deck")
		push_warning("无法打开战场")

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
			count.text = "收藏重置失败 · 请稍后重试"
			return
	album = ConfigFile.new()
	_sync_album()
	_display([])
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
	var total := album.get_section_keys("owned").size() if album.has_section("owned") else 0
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
