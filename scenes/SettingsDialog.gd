class_name SettingsDialog
extends ColorRect

const UIThemeRef := preload("res://core/UITheme.gd")
const GameSettingsRef := preload("res://core/GameSettings.gd")
const CardDatabaseRef := preload("res://data/cards/CardDatabase.gd")
const ScanArtRef := preload("res://scenes/ScanArt.gd")

var _panel: PanelContainer
var _theme_cards: Dictionary = {}
var _status_label: Label

static func open(parent: Node) -> ColorRect:
	var existing := parent.get_node_or_null("SettingsDialogOverlay") as ColorRect
	if existing:
		existing.queue_free()
	var dlg := (load("res://scenes/SettingsDialog.gd") as GDScript).new() as ColorRect
	dlg.name = "SettingsDialogOverlay"
	parent.add_child(dlg)
	return dlg

func _ready() -> void:
	GameSettingsRef.load_settings()
	CardDatabaseRef.initialize()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	color = Color(0.02, 0.04, 0.07, 0.78)
	z_index = 60
	UIThemeRef.apply_to(self)

	var bus := get_node_or_null("/root/EventBus")
	if bus and bus.has_signal("theme_changed"):
		bus.theme_changed.connect(_on_theme_changed)

	gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			if _panel and not _panel.get_global_rect().has_point(ev.global_position):
				_close()
	)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(1040, 720)
	_panel.theme_type_variation = "CardPanel"
	center.add_child(_panel)

	var root_box := VBoxContainer.new()
	root_box.add_theme_constant_override("separation", 14)
	_panel.add_child(root_box)

	# 顶部标题栏
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	root_box.add_child(header)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(title_col)

	var title := Label.new()
	title.text = "系 统 设 置"
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", UIThemeRef.get_palette().accent_bright)
	title.name = "SettingsTitle"
	title_col.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "系列主题皮肤  ·  音频混音  ·  对局节奏与偏好（自动保存）"
	subtitle.add_theme_font_size_override("font_size", 14)
	subtitle.add_theme_color_override("font_color", UIThemeRef.get_palette().text_muted)
	title_col.add_child(subtitle)

	var close_btn := Button.new()
	close_btn.text = "完成"
	close_btn.theme_type_variation = "Primary"
	close_btn.custom_minimum_size = Vector2(108, 42)
	close_btn.pressed.connect(_close)
	header.add_child(close_btn)

	root_box.add_child(HSeparator.new())

	# 标签页
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = SIZE_EXPAND_FILL
	root_box.add_child(tabs)

	tabs.add_child(_build_theme_tab())
	tabs.set_tab_title(0, "系列主题皮肤")

	tabs.add_child(_build_gameplay_tab())
	tabs.set_tab_title(1, "对局与操作")

	tabs.add_child(_build_audio_storage_tab())
	tabs.set_tab_title(2, "音频与缓存")

	# 底部栏
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	root_box.add_child(footer)

	_status_label = Label.new()
	_status_label.size_flags_horizontal = SIZE_EXPAND_FILL
	_status_label.add_theme_font_size_override("font_size", 14)
	_status_label.add_theme_color_override("font_color", UIThemeRef.get_palette().text_muted)
	_status_label.text = "当前主题：%s" % UIThemeRef.get_palette().name
	footer.add_child(_status_label)

	var reset_btn := Button.new()
	reset_btn.text = "恢复默认设置"
	reset_btn.theme_type_variation = "Ghost"
	reset_btn.custom_minimum_size = Vector2(140, 38)
	reset_btn.pressed.connect(func() -> void:
		GameSettingsRef.reset_defaults()
		_status_label.text = "已恢复默认设置（映界星穹）"
		_refresh_theme_cards()
		(find_child("ManaRuleMode",true,false) as OptionButton).select(0)
		(find_child("OpeningHandSize",true,false) as OptionButton).select(0)
	)
	footer.add_child(reset_btn)

	# 进场动效
	modulate.a = 0.0
	_panel.scale = Vector2(0.95, 0.95)
	_panel.pivot_offset = _panel.custom_minimum_size * 0.5
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.16)
	tw.parallel().tween_property(_panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _build_theme_tab() -> Control:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	scroll.add_child(margin)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	margin.add_child(grid)

	for tid: String in UIThemeRef.THEME_ORDER:
		var pal: Dictionary = UIThemeRef.THEMES[tid]
		var card_panel := PanelContainer.new()
		card_panel.size_flags_horizontal = SIZE_EXPAND_FILL
		card_panel.custom_minimum_size = Vector2(0, 152)
		grid.add_child(card_panel)
		_theme_cards[tid] = card_panel

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 14)
		card_panel.add_child(hbox)

		# 代表卡小图
		var art_box := TextureRect.new()
		art_box.custom_minimum_size = Vector2(88, 124)
		art_box.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art_box.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var sample_card := CardDatabaseRef.get_card(str(pal.sample_card))
		if sample_card:
			art_box.texture = CardDatabaseRef.get_art_texture(sample_card)
		hbox.add_child(art_box)

		# 文本与色板
		var info := VBoxContainer.new()
		info.size_flags_horizontal = SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 6)
		hbox.add_child(info)

		var top_row := HBoxContainer.new()
		info.add_child(top_row)
		var name_lbl := Label.new()
		name_lbl.text = str(pal.name)
		name_lbl.size_flags_horizontal = SIZE_EXPAND_FILL
		name_lbl.add_theme_font_size_override("font_size", 20)
		name_lbl.add_theme_color_override("font_color", pal.accent_bright)
		top_row.add_child(name_lbl)

		var badge := Label.new()
		badge.name = "ActiveBadge"
		badge.add_theme_font_size_override("font_size", 13)
		top_row.add_child(badge)

		var fac_lbl := Label.new()
		fac_lbl.text = str(pal.faction)
		fac_lbl.add_theme_font_size_override("font_size", 13)
		fac_lbl.add_theme_color_override("font_color", pal.secondary)
		info.add_child(fac_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = str(pal.desc)
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_size_override("font_size", 13)
		desc_lbl.add_theme_color_override("font_color", pal.text_muted)
		desc_lbl.size_flags_vertical = SIZE_EXPAND_FILL
		info.add_child(desc_lbl)

		# 色板条 + 应用按钮
		var bottom_row := HBoxContainer.new()
		bottom_row.add_theme_constant_override("separation", 6)
		info.add_child(bottom_row)

		for swatch_col: Color in [pal.bg_deep, pal.btn_bg, pal.accent, pal.secondary]:
			var sw := ColorRect.new()
			sw.custom_minimum_size = Vector2(22, 16)
			sw.color = swatch_col
			bottom_row.add_child(sw)

		var spacer := Control.new()
		spacer.size_flags_horizontal = SIZE_EXPAND_FILL
		bottom_row.add_child(spacer)

		var pick_btn := Button.new()
		pick_btn.name = "PickBtn"
		pick_btn.custom_minimum_size = Vector2(96, 32)
		pick_btn.pressed.connect(func() -> void:
			GameSettingsRef.set_val("theme_id", tid)
		)
		bottom_row.add_child(pick_btn)

	_refresh_theme_cards()
	return scroll

func _refresh_theme_cards() -> void:
	var cur := GameSettingsRef.get_theme_id()
	for tid: String in _theme_cards:
		var card_panel: PanelContainer = _theme_cards[tid]
		var pal: Dictionary = UIThemeRef.THEMES[tid]
		var is_cur := (tid == cur)
		var sb := UIThemeRef._box(
			pal.panel_elevated if is_cur else pal.panel_bg,
			pal.accent_bright if is_cur else pal.border,
			2 if is_cur else 1,
			10,
			Vector2(12, 10),
			Color(pal.accent, 0.25) if is_cur else Color(0, 0, 0, 0.25),
			8 if is_cur else 4
		)
		card_panel.add_theme_stylebox_override("panel", sb)
		var badge := card_panel.find_child("ActiveBadge", true, false) as Label
		if badge:
			badge.text = "当前使用" if is_cur else ""
			badge.add_theme_color_override("font_color", pal.success)
		var pick_btn := card_panel.find_child("PickBtn", true, false) as Button
		if pick_btn:
			pick_btn.text = "已启用" if is_cur else "切换主题"
			pick_btn.disabled = is_cur
			pick_btn.theme_type_variation = "" if is_cur else "Primary"

func _build_gameplay_tab() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	margin.add_child(box)

	# 动画速度
	var speed_row := HBoxContainer.new()
	speed_row.add_theme_constant_override("separation", 12)
	box.add_child(speed_row)
	var speed_lbl := Label.new()
	speed_lbl.text = "对局动画节奏"
	speed_lbl.size_flags_horizontal = SIZE_EXPAND_FILL
	speed_row.add_child(speed_lbl)
	var speed_opt := OptionButton.new()
	speed_opt.custom_minimum_size = Vector2(220, 40)
	var speed_vals := [1.0, 1.6, 2.4]
	for s_name: String in ["标准节奏 (1.0x)", "疾速对局 (1.6x)", "极速结算 (2.4x)"]:
		speed_opt.add_item(s_name)
	var cur_speed := float(GameSettingsRef.get_val("anim_speed", 1.0))
	var sel_idx := 0
	for i in speed_vals.size():
		if absf(speed_vals[i] - cur_speed) < 0.2:
			sel_idx = i
	speed_opt.select(sel_idx)
	speed_opt.item_selected.connect(func(idx: int) -> void:
		GameSettingsRef.set_val("anim_speed", speed_vals[idx])
		_status_label.text = "已更新动画节奏：%s" % speed_opt.get_item_text(idx)
	)
	speed_row.add_child(speed_opt)

	# 默认 AI 难度
	var diff_row := HBoxContainer.new()
	diff_row.add_theme_constant_override("separation", 12)
	box.add_child(diff_row)
	var diff_lbl := Label.new()
	diff_lbl.text = "自由模式默认人机难度"
	diff_lbl.size_flags_horizontal = SIZE_EXPAND_FILL
	diff_row.add_child(diff_lbl)
	var diff_opt := OptionButton.new()
	diff_opt.custom_minimum_size = Vector2(220, 40)
	for d_name: String in ["入门 AI", "标准 AI", "进阶 AI"]:
		diff_opt.add_item(d_name)
	diff_opt.select(clampi(int(GameSettingsRef.get_val("default_difficulty", 1)), 0, 2))
	diff_opt.item_selected.connect(func(idx: int) -> void:
		GameSettingsRef.set_val("default_difficulty", idx)
		_status_label.text = "已设置默认人机难度：%s" % diff_opt.get_item_text(idx)
	)
	diff_row.add_child(diff_opt)

	# 法力规则与起手偏好分开存储，已发出的起手牌不随设置重发。
	var mana_row := HBoxContainer.new()
	mana_row.add_theme_constant_override("separation", 12)
	box.add_child(mana_row)
	var mana_lbl := Label.new()
	mana_lbl.text = "法力充能规则"
	mana_lbl.size_flags_horizontal = SIZE_EXPAND_FILL
	mana_row.add_child(mana_lbl)
	var mana_opt := OptionButton.new()
	mana_opt.name = "ManaRuleMode"
	mana_opt.custom_minimum_size = Vector2(340, 56)
	mana_opt.add_item("标准实卡（仅手牌作灵石）")
	mana_opt.add_item("额外法力石（额外卡组 / 手牌）")
	mana_opt.add_item("双通道自由法力（任选属性 / 手牌）")
	var cur_mana_mode := str(GameSettingsRef.get_val("mana_rule_mode", "standard"))
	mana_opt.select(2 if cur_mana_mode == "free_mana" else (1 if cur_mana_mode == "extra_stone" else 0))
	mana_opt.item_selected.connect(func(idx: int) -> void:
		var mode := "free_mana" if idx == 2 else ("extra_stone" if idx == 1 else "standard")
		GameSettingsRef.set_val("mana_rule_mode", mode)
		_status_label.text = "已切换法力规则：%s" % mana_opt.get_item_text(idx)
	)
	mana_row.add_child(mana_opt)

	var opening_row := HBoxContainer.new()
	box.add_child(opening_row)
	var opening_lbl := Label.new()
	opening_lbl.text = "双方起手张数（下局生效）"
	opening_lbl.size_flags_horizontal = SIZE_EXPAND_FILL
	opening_row.add_child(opening_lbl)
	var opening := OptionButton.new()
	opening.name = "OpeningHandSize"
	opening.custom_minimum_size = mana_opt.custom_minimum_size
	opening.add_item("跟随规则（标准 7，额外 / 自由 5）", 0)
	opening.add_item("5 张", 5)
	opening.add_item("7 张", 7)
	opening.select(opening.get_item_index(GameSettingsRef.opening_hand_preference()))
	opening.item_selected.connect(func(idx: int) -> void:
		GameSettingsRef.set_val("opening_hand_size", opening.get_item_id(idx))
		_status_label.text = "下局起手 · %s。开局可将整手洗回，重抽相同张数。" % opening.get_item_text(idx)
	)
	opening_row.add_child(opening)

	box.add_child(HSeparator.new())

	_add_toggle(box, "auto_pass_empty", "无可用响应时自动让过", "没有可发动的瞬间/起动响应时，自动跳过响应窗以加快回合流畅度")
	_add_toggle(box, "show_combat_preview", "显示战斗伤害预估提示", "攻击目标瞄准时高亮显示预计攻防交换与击破结果")
	_add_toggle(box, "confirm_play", "高费关键卡出牌二次提示", "打出 5 费及以上核心卡牌时显示提示以防误触")
	_add_toggle(box, "reduce_motion", "减弱背景动效 / 省电模式", "降低非必要界面动画，适合移动端长时间构筑与对局")

	return margin

func _build_audio_storage_tab() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	margin.add_child(box)

	_add_toggle(box, "muted", "全局静音", "一键关闭全部背景音乐与打击音效")
	_add_slider(box, "master_volume", "主音量")
	_add_slider(box, "bgm_volume", "背景音乐音量 (BGM)")
	_add_slider(box, "sfx_volume", "战斗与界面音效 (SFX)")

	box.add_child(HSeparator.new())

	var cache_row := HBoxContainer.new()
	cache_row.add_theme_constant_override("separation", 12)
	box.add_child(cache_row)
	var cache_info := VBoxContainer.new()
	cache_info.size_flags_horizontal = SIZE_EXPAND_FILL
	cache_row.add_child(cache_info)
	var cache_title := Label.new()
	cache_title.text = "卡图缩略图内存缓存"
	cache_info.add_child(cache_title)
	var cache_sub := Label.new()
	cache_sub.text = "清空内存中的临时卡图缓存，释放显存与浏览器内存（不会删除已保存卡组与收藏）"
	cache_sub.add_theme_font_size_override("font_size", 13)
	cache_sub.add_theme_color_override("font_color", UIThemeRef.get_palette().text_muted)
	cache_info.add_child(cache_sub)

	var clear_btn := Button.new()
	clear_btn.text = "清理卡图缓存"
	clear_btn.custom_minimum_size = Vector2(150, 40)
	clear_btn.pressed.connect(func() -> void:
		ScanArtRef.clear_caches()
		_status_label.text = "已清空卡图内存缓存"
	)
	cache_row.add_child(clear_btn)

	return margin

func _add_toggle(parent: VBoxContainer, key: String, title_text: String, desc_text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(col)

	var title := Label.new()
	title.text = title_text
	col.add_child(title)

	var desc := Label.new()
	desc.text = desc_text
	desc.add_theme_font_size_override("font_size", 13)
	desc.add_theme_color_override("font_color", UIThemeRef.get_palette().text_muted)
	col.add_child(desc)

	var chk := CheckButton.new()
	chk.button_pressed = bool(GameSettingsRef.get_val(key, false))
	chk.toggled.connect(func(pressed: bool) -> void:
		GameSettingsRef.set_val(key, pressed)
		_status_label.text = "已保存：%s = %s" % [title_text, "开启" if pressed else "关闭"]
	)
	row.add_child(chk)

func _add_slider(parent: VBoxContainer, key: String, title_text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)

	var title := Label.new()
	title.text = title_text
	title.custom_minimum_size = Vector2(220, 0)
	row.add_child(title)

	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = float(GameSettingsRef.get_val(key, 0.8))
	slider.size_flags_horizontal = SIZE_EXPAND_FILL
	slider.custom_minimum_size = Vector2(0, 28)
	row.add_child(slider)

	var val_lbl := Label.new()
	val_lbl.custom_minimum_size = Vector2(56, 0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.text = "%d%%" % int(round(slider.value * 100.0))
	row.add_child(val_lbl)

	slider.value_changed.connect(func(v: float) -> void:
		val_lbl.text = "%d%%" % int(round(v * 100.0))
		GameSettingsRef.set_val(key, v)
	)

func _on_theme_changed(theme_id: String) -> void:
	UIThemeRef.apply_to(self, theme_id)
	var pal := UIThemeRef.get_palette(theme_id)
	if _status_label:
		_status_label.text = "已切换至主题：%s（%s）" % [pal.name, pal.faction]
	var title := _panel.find_child("SettingsTitle", true, false) as Label
	if title:
		title.add_theme_color_override("font_color", pal.accent_bright)
	_refresh_theme_cards()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()

func _close() -> void:
	queue_free()
