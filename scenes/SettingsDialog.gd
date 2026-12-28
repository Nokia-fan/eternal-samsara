class_name SettingsDialog
extends ColorRect

const UIThemeRef := preload("res://core/UITheme.gd")
const GameSettingsRef := preload("res://core/GameSettings.gd")
const CardDatabaseRef := preload("res://data/cards/CardDatabase.gd")
const ScanArtRef := preload("res://scenes/ScanArt.gd")
const IllustrationRef := preload("res://scenes/Illustration.gd")
const PrintShowcase := preload("res://scenes/PrintShowcase.gd")
const DialogFrame := preload("res://scenes/DialogFrame.gd")

var _frame := DialogFrame.new()
var _panel: PanelContainer
var _theme_cards: Dictionary = {}
var _status_label: Label
var _rule_buttons: Dictionary[String,Button] = {}
var _rule_summary := Label.new()

static func open(parent: Node) -> ColorRect:
	var existing := parent.get_node_or_null("SettingsDialogOverlay") as ColorRect
	if existing and not existing.is_queued_for_deletion():
		return existing
	var dlg := new()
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

	add_child(_frame)
	_frame.close_requested.connect(queue_free)
	_panel = _frame.panel

	var root_box := VBoxContainer.new()
	root_box.add_theme_constant_override("separation", 8 if _frame.row_height >= 112 else 14)
	_panel.add_child(root_box)

	# 顶部标题栏
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	root_box.add_child(header)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(title_col)

	var title := Label.new()
	title.text = "系统设置"
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", UIThemeRef.get_palette().accent_bright)
	title.name = "SettingsTitle"
	title_col.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "系列主题皮肤  ·  音频混音  ·  对局节奏与偏好（自动保存）"
	subtitle.add_theme_font_size_override("font_size", 21)
	subtitle.add_theme_color_override("font_color", UIThemeRef.get_palette().text_muted)
	title_col.add_child(subtitle)

	var close_btn := Button.new()
	close_btn.text = "完成"
	close_btn.theme_type_variation = "Primary"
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
	_refresh_duel_card_style()

	tabs.add_child(_build_audio_storage_tab())
	tabs.set_tab_title(2, "音频与缓存")

	# 底部栏
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	root_box.add_child(footer)

	_status_label = Label.new()
	_status_label.size_flags_horizontal = SIZE_EXPAND_FILL
	_status_label.add_theme_font_size_override("font_size", 21)
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status_label.add_theme_color_override("font_color", UIThemeRef.get_palette().text_muted)
	_status_label.text = "当前主题 · %s" % UIThemeRef.get_palette().name
	footer.add_child(_status_label)

	var reset_btn := Button.new()
	reset_btn.text = "恢复默认设置"
	reset_btn.theme_type_variation = "Ghost"
	reset_btn.name = "ResetSettings"
	reset_btn.custom_minimum_size = Vector2(230, _frame.row_height)
	reset_btn.add_theme_font_size_override("font_size", 23)
	reset_btn.pressed.connect(func() -> void:
		GameSettingsRef.reset_defaults()
		_status_label.text = "已恢复默认设置 · %s" % UIThemeRef.get_palette().name
		_refresh_theme_cards()
		_refresh_duel_rules()
		_refresh_duel_card_style()
		(find_child("Speed", true, false) as OptionButton).select(0)
		(find_child("Difficulty", true, false) as OptionButton).select(int(GameSettingsRef.get_val("default_difficulty")))
		for toggle: CheckButton in _panel.find_children("*", "CheckButton", true, false):
			toggle.set_pressed_no_signal(bool(GameSettingsRef.get_val(toggle.name)))
			toggle.text = "开启" if toggle.button_pressed else "关闭"
		for slider: HSlider in _panel.find_children("*", "HSlider", true, false):
			slider.set_value_no_signal(float(GameSettingsRef.get_val(slider.name)))
			(slider.get_meta("percentage") as Label).text = "%d%%" % roundi(slider.value * 100.0)
	)
	footer.add_child(reset_btn)

	_frame.install(tabs, close_btn, header)

func _scroll(content: Control) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.scroll_deadzone = 12
	scroll.get_v_scroll_bar().custom_minimum_size.x = 18
	content.size_flags_horizontal = SIZE_EXPAND_FILL
	content.size_flags_vertical = SIZE_EXPAND_FILL
	for label: Label in content.find_children("*", "Label", true, false):
		if not label.has_theme_font_size_override("font_size"):
			label.add_theme_font_size_override("font_size", 24)
	scroll.add_child(content)
	return scroll

func _build_theme_tab() -> Control:
	var margin := MarginContainer.new()
	for side: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	var grid := GridContainer.new()
	grid.name = "ThemeGrid"
	grid.columns = 4
	grid.size_flags_horizontal = SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	margin.add_child(grid)

	for tid: String in UIThemeRef.THEME_ORDER:
		var pal: Dictionary = UIThemeRef.THEMES[tid]
		var card_panel := PanelContainer.new()
		card_panel.size_flags_horizontal = SIZE_EXPAND_FILL
		card_panel.name = "Theme_" + tid
		card_panel.size_flags_vertical = SIZE_EXPAND_FILL
		grid.add_child(card_panel)
		_theme_cards[tid] = card_panel

		var hbox := HBoxContainer.new()
		hbox.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
		hbox.add_theme_constant_override("separation", 14)
		card_panel.add_child(hbox)

		# 代表卡小图
		var art_box := TextureRect.new()
		art_box.name = "SampleCard"
		art_box.custom_minimum_size = Vector2(114, 180)
		art_box.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art_box.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hbox.add_child(art_box)
		PrintShowcase.render_card(art_box, str(pal.sample_card), true)

		# 文本与色板
		var info := VBoxContainer.new()
		info.size_flags_horizontal = SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 6)
		hbox.add_child(info)

		var top_row := HBoxContainer.new()
		info.add_child(top_row)
		var crest := TextureRect.new()
		crest.name = "Crest"
		crest.custom_minimum_size = Vector2(60, 60)
		crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		top_row.add_child(crest)
		IllustrationRef.show_on(crest, "crests/" + tid)

		var name_lbl := Label.new()
		name_lbl.text = str(pal.name)
		name_lbl.size_flags_horizontal = SIZE_EXPAND_FILL
		name_lbl.add_theme_font_size_override("font_size", 28)
		name_lbl.add_theme_color_override("font_color", pal.accent_bright)
		top_row.add_child(name_lbl)

		var fac_lbl := Label.new()
		fac_lbl.text = str(pal.faction)
		fac_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		fac_lbl.add_theme_font_size_override("font_size", 20)
		fac_lbl.add_theme_color_override("font_color", pal.secondary)
		info.add_child(fac_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = str(pal.desc)
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_size_override("font_size", 20)
		desc_lbl.add_theme_color_override("font_color", pal.text_muted)
		desc_lbl.size_flags_vertical = SIZE_EXPAND_FILL
		info.add_child(desc_lbl)

		# 色板条 + 应用按钮
		var bottom_row := HBoxContainer.new()
		bottom_row.add_theme_constant_override("separation", 6)
		info.add_child(bottom_row)

		for swatch_col: Color in [pal.bg_deep, pal.btn_bg, pal.accent, pal.secondary]:
			var sw := ColorRect.new()
			sw.custom_minimum_size = Vector2(22, 15)
			sw.size_flags_vertical = SIZE_SHRINK_CENTER
			sw.color = swatch_col
			bottom_row.add_child(sw)

		var spacer := Control.new()
		spacer.size_flags_horizontal = SIZE_EXPAND_FILL
		bottom_row.add_child(spacer)

		var badge := Label.new()
		badge.name = "ActiveBadge"
		badge.add_theme_font_size_override("font_size", 21)
		bottom_row.add_child(badge)

		# 整张主题卡作为一个热区，底图与文案均不截取输入。
		var pick_btn := Button.new()
		pick_btn.name = "PickBtn"
		pick_btn.flat = true
		pick_btn.accessibility_name = str(pal.name)
		pick_btn.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		var highlight := UIThemeRef._box(Color(pal.accent, 0.08), pal.accent, 2, 9, Vector2.ZERO)
		for state: String in ["hover", "pressed", "focus"]:
			pick_btn.add_theme_stylebox_override(state, highlight)
		pick_btn.pressed.connect(func() -> void:
			if GameSettingsRef.get_theme_id() != tid:
				GameSettingsRef.set_val("theme_id", tid)
		)
		card_panel.add_child(pick_btn)

	_refresh_theme_cards()
	return _scroll(margin)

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
			badge.text = "当前使用" if is_cur else "切换主题"
			badge.add_theme_color_override("font_color", pal.success if is_cur else pal.accent_bright)

func _section(parent: VBoxContainer, caption: String) -> void:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", 25)
	label.add_theme_color_override("font_color", UIThemeRef.get_palette().accent_bright)
	parent.add_child(label)

func _add_duel_rules(box: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.name = "DuelRules"
	row.add_theme_constant_override("separation",10)
	box.add_child(row)
	var group := ButtonGroup.new()
	for mode: String in DuelRules.MODES:
		var button := Button.new()
		button.name = mode
		button.text = DuelRules.new(mode).title
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.custom_minimum_size.y = _frame.row_height
		button.toggle_mode = true
		button.button_group = group
		button.pressed.connect(_select_duel_rules.bind(mode))
		row.add_child(button)
		_rule_buttons[mode] = button
	_rule_summary.name = "RuleSummary"
	_rule_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rule_summary.add_theme_font_size_override("font_size",22)
	box.add_child(_rule_summary)
	_refresh_duel_rules()

func _select_duel_rules(mode: String) -> void:
	GameSettingsRef.set_val("mana_rule_mode",mode)
	_refresh_duel_rules()
	_status_label.text = "下一局使用" + GameSettingsRef.duel_rules().title

func _refresh_duel_rules() -> void:
	var rules := GameSettingsRef.duel_rules()
	for mode: String in _rule_buttons:
		var selected := mode == rules.mode
		_rule_buttons[mode].set_pressed_no_signal(selected)
		_rule_buttons[mode].theme_type_variation = "Primary" if selected else "Ghost"
	_rule_summary.text = rules.summary() + "\n法力来源 · " + rules.mana_source + "（每回合一次）"

func _add_duel_card_style(parent: VBoxContainer) -> void:
	var title := Label.new()
	title.text = "战魂样式"
	parent.add_child(title)
	var row := HBoxContainer.new()
	row.name = "DuelCardStyle"
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	var group := ButtonGroup.new()
	for full_cards: bool in [false, true]:
		var button := Button.new()
		button.name = "FullCards" if full_cards else "SlotArtwork"
		button.text = "横竖整卡" if full_cards else "满格插画"
		button.add_theme_font_size_override("font_size", 23)
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.custom_minimum_size.y = _frame.row_height
		button.toggle_mode = true
		button.button_group = group
		button.pressed.connect(_select_duel_card_style.bind(full_cards))
		row.add_child(button)

func _select_duel_card_style(full_cards: bool) -> void:
	GameSettingsRef.set_val("duel_full_cards", full_cards)
	_refresh_duel_card_style()
	_status_label.text = "战魂样式 · %s" % ("横竖整卡" if full_cards else "满格插画")

func _refresh_duel_card_style() -> void:
	var row := find_child("DuelCardStyle", true, false)
	var full_cards := bool(GameSettingsRef.get_val("duel_full_cards", false))
	for button: Button in row.get_children():
		var selected := (button.name == "FullCards") == full_cards
		button.set_pressed_no_signal(selected)
		button.theme_type_variation = "Primary" if selected else "Ghost"

func _build_gameplay_tab() -> Control:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = SIZE_EXPAND_FILL
	box.size_flags_stretch_ratio = 1.12
	box.add_theme_constant_override("separation", 16)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 26)
	margin.add_child(columns)
	columns.add_child(box)
	columns.add_child(VSeparator.new())
	var toggles := VBoxContainer.new()
	toggles.size_flags_horizontal = SIZE_EXPAND_FILL
	toggles.add_theme_constant_override("separation", 16)
	columns.add_child(toggles)
	_section(box, "对局规则（下局生效）")
	_add_duel_rules(box)
	_section(toggles, "战场显示")
	_add_duel_card_style(toggles)
	_add_toggle(toggles, "duel_tilt", "45° 视角", "开启后倾斜显示战场，关闭后恢复平铺。切换会立即生效。")
	_add_toggle(toggles, "show_combat_preview", "战斗伤害预估", "选择攻击目标时，显示双方伤害和预计击破结果。")

	# 动画速度
	var speed_row := HBoxContainer.new()
	speed_row.add_theme_constant_override("separation", 12)
	toggles.add_child(speed_row)
	var speed_lbl := Label.new()
	speed_lbl.text = "对局动画节奏"
	speed_lbl.size_flags_horizontal = SIZE_EXPAND_FILL
	speed_row.add_child(speed_lbl)
	var speed_opt := OptionButton.new()
	speed_opt.name = "Speed"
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
		_status_label.text = "动画节奏 · %s" % speed_opt.get_item_text(idx)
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
	diff_opt.name = "Difficulty"
	for d_name: String in ["入门 AI", "标准 AI", "进阶 AI"]:
		diff_opt.add_item(d_name)
	diff_opt.select(clampi(int(GameSettingsRef.get_val("default_difficulty", 1)), 0, 2))
	diff_opt.item_selected.connect(func(idx: int) -> void:
		GameSettingsRef.set_val("default_difficulty", idx)
		_status_label.text = "默认难度 · %s" % diff_opt.get_item_text(idx)
	)
	diff_row.add_child(diff_opt)

	for label: Label in [speed_lbl,diff_lbl]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	_section(box, "操作偏好")
	_add_toggle(box, "auto_pass_empty", "无可用响应时自动让过", "没有可用的牌或效果时直接让过。也可在对局菜单或响应条切换。")
	_add_toggle(box, "confirm_play", "高费关键卡出牌二次提示", "打出 5 费及以上核心卡牌时再次确认。")
	_add_toggle(toggles, "reduce_motion", "减弱动效", "减少背景动画并直接切换视角，适合长时间对局。")

	var titles := {"Speed":speed_lbl.text,"Difficulty":diff_lbl.text}
	for option: OptionButton in [speed_opt,diff_opt]:
		preload("res://scenes/TouchChoices.gd").bind(_frame,option,titles[str(option.name)],2)
		option.custom_minimum_size = Vector2(530,_frame.row_height)
		option.add_theme_font_size_override("font_size", 24)
		var popup := option.get_popup()
		popup.add_theme_font_size_override("font_size", 24)
		popup.add_theme_constant_override("v_separation", int(_frame.row_height) - 34)
	return _scroll(margin)

func _build_audio_storage_tab() -> Control:
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 24)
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
	cache_title.text = "卡图与插画缓存"
	cache_info.add_child(cache_title)
	var cache_sub := Label.new()
	cache_sub.text = "清理临时卡图与插画缓存。卡组和收藏会保留。"
	cache_sub.add_theme_font_size_override("font_size", 20)
	cache_sub.add_theme_color_override("font_color", UIThemeRef.get_palette().text_muted)
	cache_info.add_child(cache_sub)

	var clear_btn := Button.new()
	clear_btn.name = "ClearArtCache"
	clear_btn.text = "清理图片缓存"
	clear_btn.custom_minimum_size = Vector2(228, _frame.row_height)
	clear_btn.add_theme_font_size_override("font_size", 24)
	clear_btn.pressed.connect(func() -> void:
		ScanArtRef.clear_caches()
		IllustrationRef.clear_cache()
		_status_label.text = "已清理卡图与插画缓存"
	)
	cache_row.add_child(clear_btn)

	return _scroll(margin)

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
	desc.add_theme_font_size_override("font_size", 20)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_color_override("font_color", UIThemeRef.get_palette().text_muted)
	col.add_child(desc)

	var chk := CheckButton.new()
	chk.name = key
	chk.custom_minimum_size = Vector2(160, _frame.row_height)
	chk.add_theme_font_size_override("font_size", 23)
	chk.accessibility_name = title_text
	chk.button_pressed = bool(GameSettingsRef.get_val(key, false))
	chk.text = "开启" if chk.button_pressed else "关闭"
	chk.toggled.connect(func(pressed: bool) -> void:
		chk.text = "开启" if pressed else "关闭"
		GameSettingsRef.set_val(key, pressed)
		_status_label.text = "%s · 已%s" % [title_text, chk.text]
	)
	row.add_child(chk)

func _add_slider(parent: VBoxContainer, key: String, title_text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)

	var title := Label.new()
	title.text = title_text
	title.custom_minimum_size = Vector2(340, 0)
	row.add_child(title)

	var slider := HSlider.new()
	slider.name = key
	slider.accessibility_name = title_text
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = float(GameSettingsRef.get_val(key, 0.8))
	slider.size_flags_horizontal = SIZE_EXPAND_FILL
	slider.custom_minimum_size = Vector2(0, _frame.row_height)
	row.add_child(slider)

	var val_lbl := Label.new()
	val_lbl.name = "Value"
	val_lbl.custom_minimum_size = Vector2(92, 0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.text = "%d%%" % int(round(slider.value * 100.0))
	# 让百分比随滑杆重置，保存视图引用不修改设置本身。
	slider.set_meta("percentage", val_lbl)
	row.add_child(val_lbl)

	slider.value_changed.connect(func(v: float) -> void:
		val_lbl.text = "%d%%" % int(round(v * 100.0))
		GameSettingsRef.set_val(key, v)
	)

func _on_theme_changed(theme_id: String) -> void:
	UIThemeRef.apply_to(self, theme_id)
	_frame.refresh_theme()
	var pal := UIThemeRef.get_palette(theme_id)
	if _status_label:
		_status_label.text = "当前主题 · %s    /    %s" % [pal.name, pal.faction]
	var title := _panel.find_child("SettingsTitle", true, false) as Label
	if title:
		title.add_theme_color_override("font_color", pal.accent_bright)
	_refresh_theme_cards()
