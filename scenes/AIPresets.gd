extends Control
## 「AI 预组」独立展示与一键导入页面

const UIThemeRef := preload("res://core/UITheme.gd")
const ScanArtRef := preload("res://scenes/ScanArt.gd")
const DeckManagerRef := preload("res://core/DeckManager.gd")
const CardDatabaseRef := preload("res://data/cards/CardDatabase.gd")

var _presets: Array[Dictionary] = []
var _filtered: Array[Dictionary] = []
var _selected_elem: String = "全部"
var _search_query: String = ""
var _selected_preset: Dictionary = {}

var _left_scroll: ScrollContainer
var _list_scroll: ScrollContainer
var _grid: GridContainer
var _search_edit: LineEdit
var _filter_buttons: Dictionary = {}
var _card_panels: Dictionary = {}
var _card_titles: Dictionary = {}
var _count_label: Label
var _touch_press_pos: Dictionary = {}
var _web_search_poll: Timer = null
var _web_search_last_ms: int = 0

var _cover_rect: TextureRect
var _detail_title: Label
var _detail_meta: Label
var _detail_strategy: Label
var _card_list_box: VBoxContainer
var _card_preview_label: RichTextLabel
var _toast_label: Label
var _btn_add_deck: Button
var _btn_play_now: Button

func _ready() -> void:
	CardDatabaseRef.initialize()
	ScanArtRef.setup()
	UIThemeRef.apply_to(self)
	_load_presets()
	_build_ui()
	_apply_filter("全部")
	if not _filtered.is_empty():
		_select_preset(_filtered[0])

func _load_presets() -> void:
	_presets.clear()
	var path := "res://data/cards/ai_presets.json"
	if not FileAccess.file_exists(path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Array:
		for item: Variant in parsed:
			if item is Dictionary:
				_presets.append(item)

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = UIThemeRef.get_palette().bg_deep
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)

	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 10)
	var outer := MarginContainer.new()
	outer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	outer.add_theme_constant_override("margin_left", 20)
	outer.add_theme_constant_override("margin_right", 20)
	outer.add_theme_constant_override("margin_top", 14)
	outer.add_theme_constant_override("margin_bottom", 14)
	add_child(outer)
	outer.add_child(root)

	# 顶部导航栏
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	root.add_child(top)

	var btn_home := Button.new()
	btn_home.text = "← 主菜单"
	btn_home.theme_type_variation = "Ghost"
	btn_home.custom_minimum_size = Vector2(116, 42)
	btn_home.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/Home.tscn"))
	top.add_child(btn_home)

	var title := Label.new()
	title.text = "AI 预组库  ·  全主题合规构筑精选"
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", UIThemeRef.get_palette().accent_bright)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(title)

	_count_label = Label.new()
	_count_label.add_theme_font_size_override("font_size", 15)
	_count_label.add_theme_color_override("font_color", UIThemeRef.get_palette().text_muted)
	top.add_child(_count_label)

	var btn_builder := Button.new()
	btn_builder.text = "前往卡组构筑"
	btn_builder.theme_type_variation = "Primary"
	btn_builder.custom_minimum_size = Vector2(148, 42)
	btn_builder.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/DeckBuilder.tscn"))
	top.add_child(btn_builder)

	# 属性筛选条 + 搜索框
	var filter_bar := HBoxContainer.new()
	filter_bar.add_theme_constant_override("separation", 8)
	root.add_child(filter_bar)

	_search_edit = LineEdit.new()
	_search_edit.placeholder_text = "🔍 搜索预组名/主题（如 狼人、三国、龙）"
	_search_edit.clear_button_enabled = true
	_search_edit.custom_minimum_size = Vector2(260, 36)
	_search_edit.text_changed.connect(func(txt: String) -> void:
		_search_query = txt.strip_edges()
		_apply_filter(_selected_elem)
	)
	if OS.has_feature("web"):
		_search_edit.gui_input.connect(func(ev: InputEvent) -> void:
			if (ev is InputEventScreenTouch and ev.pressed) or (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT):
				_search_edit.accept_event()
				_search_edit.release_focus()
				_open_web_search()
		)
		_web_search_poll = Timer.new()
		_web_search_poll.wait_time = 0.15
		_web_search_poll.timeout.connect(_poll_web_search)
		add_child(_web_search_poll)
	filter_bar.add_child(_search_edit)

	var flbl := Label.new()
	flbl.text = "主色："
	flbl.add_theme_font_size_override("font_size", 15)
	flbl.add_theme_color_override("font_color", UIThemeRef.get_palette().text_muted)
	filter_bar.add_child(flbl)
	for el: String in ["全部", "火", "水", "风", "地", "光", "暗"]:
		var fb := Button.new()
		fb.text = el
		fb.custom_minimum_size = Vector2(60, 34)
		fb.pressed.connect(func() -> void: _apply_filter(el))
		filter_bar.add_child(fb)
		_filter_buttons[el] = fb

	_toast_label = Label.new()
	_toast_label.size_flags_horizontal = SIZE_EXPAND_FILL
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_toast_label.add_theme_font_size_override("font_size", 15)
	_toast_label.add_theme_color_override("font_color", UIThemeRef.get_palette().success)
	filter_bar.add_child(_toast_label)

	root.add_child(HSeparator.new())

	# 主内容左右分栏
	var body := HBoxContainer.new()
	body.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	root.add_child(body)

	# 左侧预组卡片网格
	_left_scroll = ScrollContainer.new()
	_left_scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	_left_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_left_scroll.size_flags_stretch_ratio = 1.25
	_left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_left_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_left_scroll.scroll_deadzone = 12
	_left_scroll.follow_focus = false
	_left_scroll.gui_input.connect(func(ev: InputEvent) -> void: _handle_scroll_input(_left_scroll, ev))
	body.add_child(_left_scroll)

	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.size_flags_horizontal = SIZE_EXPAND_FILL
	_grid.mouse_filter = Control.MOUSE_FILTER_PASS
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	_left_scroll.add_child(_grid)

	# 右侧详情与一键加入面板
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = SIZE_EXPAND_FILL
	right_panel.size_flags_vertical = SIZE_EXPAND_FILL
	right_panel.size_flags_stretch_ratio = 1.0
	right_panel.theme_type_variation = "CardPanel"
	body.add_child(right_panel)

	var rbox := VBoxContainer.new()
	rbox.add_theme_constant_override("separation", 10)
	right_panel.add_child(rbox)

	var top_info := HBoxContainer.new()
	top_info.add_theme_constant_override("separation", 14)
	rbox.add_child(top_info)

	_cover_rect = TextureRect.new()
	_cover_rect.custom_minimum_size = Vector2(118, 166)
	_cover_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cover_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	top_info.add_child(_cover_rect)

	var meta_col := VBoxContainer.new()
	meta_col.size_flags_horizontal = SIZE_EXPAND_FILL
	meta_col.add_theme_constant_override("separation", 6)
	top_info.add_child(meta_col)

	_detail_title = Label.new()
	_detail_title.add_theme_font_size_override("font_size", 22)
	_detail_title.add_theme_color_override("font_color", UIThemeRef.get_palette().accent_bright)
	_detail_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	meta_col.add_child(_detail_title)

	_detail_meta = Label.new()
	_detail_meta.add_theme_font_size_override("font_size", 14)
	_detail_meta.add_theme_color_override("font_color", UIThemeRef.get_palette().text_muted)
	_detail_meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	meta_col.add_child(_detail_meta)

	_detail_strategy = Label.new()
	_detail_strategy.add_theme_font_size_override("font_size", 15)
	_detail_strategy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	meta_col.add_child(_detail_strategy)

	# 操作按钮行
	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 10)
	rbox.add_child(act_row)

	_btn_add_deck = Button.new()
	_btn_add_deck.text = "★ 加入我的卡组"
	_btn_add_deck.theme_type_variation = "Primary"
	_btn_add_deck.custom_minimum_size = Vector2(180, 46)
	_btn_add_deck.size_flags_horizontal = SIZE_EXPAND_FILL
	_btn_add_deck.pressed.connect(_on_add_to_my_decks)
	act_row.add_child(_btn_add_deck)

	_btn_play_now = Button.new()
	_btn_play_now.text = "⚔ 设为出战并开战"
	_btn_play_now.custom_minimum_size = Vector2(180, 46)
	_btn_play_now.size_flags_horizontal = SIZE_EXPAND_FILL
	_btn_play_now.pressed.connect(_on_play_now)
	act_row.add_child(_btn_play_now)

	rbox.add_child(HSeparator.new())

	# 卡表滚动区
	_list_scroll = ScrollContainer.new()
	_list_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_list_scroll.size_flags_stretch_ratio = 1.6
	_list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_list_scroll.gui_input.connect(func(ev: InputEvent) -> void: _handle_scroll_input(_list_scroll, ev))
	rbox.add_child(_list_scroll)

	_card_list_box = VBoxContainer.new()
	_card_list_box.size_flags_horizontal = SIZE_EXPAND_FILL
	_card_list_box.mouse_filter = Control.MOUSE_FILTER_PASS
	_card_list_box.add_theme_constant_override("separation", 4)
	_list_scroll.add_child(_card_list_box)

	# 单卡效果预览栏
	_card_preview_label = RichTextLabel.new()
	_card_preview_label.custom_minimum_size.y = 110
	_card_preview_label.size_flags_vertical = SIZE_EXPAND_FILL
	_card_preview_label.size_flags_stretch_ratio = 0.7
	_card_preview_label.bbcode_enabled = false
	_card_preview_label.add_theme_font_size_override("normal_font_size", 14)
	rbox.add_child(_card_preview_label)

func _handle_scroll_input(sc: ScrollContainer, ev: InputEvent) -> void:
	if sc == null:
		return
	if ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			sc.scroll_vertical = int(sc.scroll_vertical + 90)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_UP:
			sc.scroll_vertical = maxi(0, int(sc.scroll_vertical - 90))
	elif ev is InputEventScreenDrag:
		sc.scroll_vertical = maxi(0, int(sc.scroll_vertical - ev.relative.y))

func _open_web_search() -> void:
	if not OS.has_feature("web"):
		return
	var now_ms := Time.get_ticks_msec()
	if now_ms - _web_search_last_ms < 250:
		return
	_web_search_last_ms = now_ms
	var b64_val := Marshalls.utf8_to_base64(_search_query)
	var js := """
	(function(){
		var old=document.getElementById('ew-input-overlay'); if(old) old.remove();
		window.ewAiSearchDone=false; window.ewAiSearchCancel=false; window.ewAiSearchVal='';
		var dec=function(b){return new TextDecoder().decode(Uint8Array.from(atob(b),function(c){return c.charCodeAt(0);}));};
		var wrap=document.createElement('div'); wrap.id='ew-input-overlay';
		wrap.style.cssText='position:fixed;inset:0;z-index:99999;background:rgba(5,11,18,.68);display:flex;align-items:flex-start;justify-content:center;padding-top:12vh;';
		var box=document.createElement('div');
		box.style.cssText='background:#0f2031;border:2px solid #c9a15d;border-radius:14px;padding:14px;width:min(92vw,460px);display:flex;flex-direction:column;gap:10px;';
		var inp=document.createElement('input'); inp.type='text'; inp.value=dec('%s'); inp.placeholder='搜索 AI 预组名、主题或策略...';
		inp.style.cssText='width:100%%;box-sizing:border-box;font-size:18px;padding:12px 14px;border-radius:10px;border:1px solid #4a6c88;background:#08131e;color:#f3e7c8;outline:none;';
		var row=document.createElement('div'); row.style.cssText='display:flex;gap:8px;justify-content:flex-end;';
		var mk=function(txt,bg,col){var b=document.createElement('button');b.textContent=txt;b.style.cssText='padding:10px 16px;border-radius:9px;border:none;font-size:15px;font-weight:600;background:'+bg+';color:'+col+';cursor:pointer;';return b;};
		var bClr=mk('清空','#243647','#d4e0ea'); var bCan=mk('取消','#3a2428','#f5c6cb'); var bOk=mk('搜索','#c9a15d','#0d1822');
		var finish=function(ok){if(ok){window.ewAiSearchVal=inp.value;window.ewAiSearchDone=true;}else{window.ewAiSearchCancel=true;}wrap.remove();};
		bClr.onclick=function(){inp.value='';inp.focus();};
		bCan.onclick=function(){finish(false);};
		bOk.onclick=function(){finish(true);};
		inp.onkeydown=function(e){if(e.key==='Enter'){e.preventDefault();finish(true);}else if(e.key==='Escape'){finish(false);}};
		wrap.onclick=function(e){if(e.target===wrap) finish(false);};
		row.append(bClr,bCan,bOk); box.append(inp,row); wrap.append(box); document.body.appendChild(wrap);
		setTimeout(function(){inp.focus();},30);
	})();
	""" % b64_val
	JavaScriptBridge.eval(js)
	if _web_search_poll and _web_search_poll.is_stopped():
		_web_search_poll.start()

func _poll_web_search() -> void:
	if not OS.has_feature("web"):
		return
	if bool(JavaScriptBridge.eval("window.ewAiSearchCancel === true")):
		JavaScriptBridge.eval("window.ewAiSearchCancel=false;")
		if _web_search_poll: _web_search_poll.stop()
		return
	if bool(JavaScriptBridge.eval("window.ewAiSearchDone === true")):
		var val := str(JavaScriptBridge.eval("window.ewAiSearchVal || ''"))
		JavaScriptBridge.eval("window.ewAiSearchDone=false;")
		if _web_search_poll: _web_search_poll.stop()
		_search_query = val.strip_edges()
		if _search_edit:
			_search_edit.text = _search_query
		_apply_filter(_selected_elem)

func _apply_filter(el: String) -> void:
	_selected_elem = el
	for k: String in _filter_buttons:
		var b: Button = _filter_buttons[k]
		b.theme_type_variation = "Primary" if k == el else "Ghost"
	_filtered.clear()
	var q := _search_query.to_lower()
	for p: Dictionary in _presets:
		var elems: Array = p.get("elements", [])
		if el != "全部" and el not in elems:
			continue
		if not q.is_empty():
			var hay := (str(p.get("name", "")) + " " + str(p.get("category", "")) + " " + str(p.get("strategy", ""))).to_lower()
			if not hay.contains(q):
				continue
		_filtered.append(p)
	_count_label.text = "共 %d / %d 套合规 AI 预组" % [_filtered.size(), _presets.size()]
	if _left_scroll:
		_left_scroll.scroll_vertical = 0
	_rebuild_grid()

func _load_card_tex(rect: TextureRect, card_id: String, use_thumb: bool) -> void:
	if rect == null or card_id.is_empty():
		return
	var c := CardDatabaseRef.get_card(card_id)
	if c != null:
		var local_tex := CardDatabaseRef.get_art_texture(c)
		if local_tex != null:
			rect.texture = local_tex
			return
	rect.texture = null
	ScanArtRef.render(rect, card_id, use_thumb)

func _rebuild_grid() -> void:
	for ch: Node in _grid.get_children():
		_grid.remove_child(ch)
		ch.queue_free()
	_card_panels.clear()
	_card_titles.clear()
	var pal := UIThemeRef.get_palette()
	for p: Dictionary in _filtered:
		var pid := str(p.get("id", ""))
		var card_btn := Button.new()
		card_btn.size_flags_horizontal = SIZE_EXPAND_FILL
		card_btn.custom_minimum_size = Vector2(260, 120)
		card_btn.mouse_filter = Control.MOUSE_FILTER_PASS
		card_btn.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		card_btn.focus_mode = Control.FOCUS_NONE

		var margin := MarginContainer.new()
		margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		margin.add_theme_constant_override("margin_left", 10)
		margin.add_theme_constant_override("margin_right", 10)
		margin.add_theme_constant_override("margin_top", 10)
		margin.add_theme_constant_override("margin_bottom", 10)
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_btn.add_child(margin)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 10)
		hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		margin.add_child(hbox)

		var thumb := TextureRect.new()
		thumb.custom_minimum_size = Vector2(68, 96)
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(thumb)

		var vcol := VBoxContainer.new()
		vcol.size_flags_horizontal = SIZE_EXPAND_FILL
		vcol.add_theme_constant_override("separation", 4)
		vcol.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(vcol)

		var nm := Label.new()
		nm.text = str(p.get("name", ""))
		nm.add_theme_font_size_override("font_size", 16)
		nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vcol.add_child(nm)

		var elems_str := "/".join(PackedStringArray(p.get("elements", [])))
		var sub := Label.new()
		sub.text = "%s · %s · %s" % [str(p.get("category", "")), elems_str, str(p.get("difficulty", "中级"))]
		sub.add_theme_font_size_override("font_size", 13)
		sub.add_theme_color_override("font_color", pal.text_muted)
		sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vcol.add_child(sub)

		var cnt := Label.new()
		cnt.text = "主卡 %d 张 · 额外 %d 张 · 白皮书合规" % [(p.get("main", []) as Array).size(), (p.get("extra", []) as Array).size()]
		cnt.add_theme_font_size_override("font_size", 12)
		cnt.add_theme_color_override("font_color", pal.success)
		cnt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vcol.add_child(cnt)

		_card_panels[pid] = card_btn
		_card_titles[pid] = nm

		var preset_copy := p
		card_btn.pressed.connect(func() -> void: _select_preset(preset_copy))
		_grid.add_child(card_btn)
		# 必须在 add_child 入树后再调用 ScanArt.render，否则 is_inside_tree() 为 false 会被丢弃
		var cover_id := str(p.get("cover_id", ""))
		if not cover_id.is_empty():
			_load_card_tex(thumb, cover_id, true)
	_refresh_selection_highlight()

func _refresh_selection_highlight() -> void:
	var pal := UIThemeRef.get_palette()
	var sel_id := str(_selected_preset.get("id", ""))
	for pid: String in _card_panels:
		var btn: Button = _card_panels[pid]
		var nm: Label = _card_titles[pid]
		var is_sel := (pid == sel_id)
		var sb := StyleBoxFlat.new()
		sb.bg_color = pal.panel_elevated if is_sel else pal.panel_bg
		sb.border_color = pal.accent_bright if is_sel else pal.border
		sb.set_border_width_all(2 if is_sel else 1)
		sb.set_corner_radius_all(8)
		var hover_sb := sb.duplicate() as StyleBoxFlat
		hover_sb.bg_color = sb.bg_color.lightened(0.08)
		btn.add_theme_stylebox_override("normal", sb)
		btn.add_theme_stylebox_override("hover", hover_sb)
		btn.add_theme_stylebox_override("pressed", hover_sb)
		nm.add_theme_color_override("font_color", pal.accent_bright if is_sel else Color.WHITE)

func _select_preset(p: Dictionary) -> void:
	_selected_preset = p
	_detail_title.text = str(p.get("name", ""))
	var elems_str := " / ".join(PackedStringArray(p.get("elements", [])))
	var main_arr: Array = p.get("main", [])
	var extra_arr: Array = p.get("extra", [])
	_detail_meta.text = "主题：%s   ·   主色：%s   ·   难度：%s   ·   主卡 %d / 额外 %d" % [
		str(p.get("category", "")), elems_str, str(p.get("difficulty", "")), main_arr.size(), extra_arr.size()
	]
	_detail_strategy.text = "构筑见解：" + str(p.get("strategy", ""))
	var cover_id := str(p.get("cover_id", ""))
	var cover_c := CardDatabaseRef.get_card(cover_id)
	if not cover_id.is_empty():
		_load_card_tex(_cover_rect, cover_id, false)
	if cover_c:
		_show_card_preview(cover_c)
	_rebuild_card_list(main_arr, extra_arr)
	_refresh_selection_highlight()

func _rebuild_card_list(main_arr: Array, extra_arr: Array) -> void:
	for ch: Node in _card_list_box.get_children():
		_card_list_box.remove_child(ch)
		ch.queue_free()
	_append_section("主卡组 (%d 张)" % main_arr.size(), main_arr)
	if not extra_arr.is_empty():
		_append_section("额外卡组 (%d 张)" % extra_arr.size(), extra_arr)

func _append_section(title_txt: String, ids: Array) -> void:
	var hdr := Label.new()
	hdr.text = "── %s ──" % title_txt
	hdr.add_theme_font_size_override("font_size", 14)
	hdr.add_theme_color_override("font_color", UIThemeRef.get_palette().accent)
	_card_list_box.add_child(hdr)
	var counts := {}
	var order: Array[String] = []
	for id_v in ids:
		var cid := str(id_v)
		if not counts.has(cid):
			order.append(cid)
			counts[cid] = 0
		counts[cid] = int(counts[cid]) + 1
	for cid: String in order:
		var c := CardDatabaseRef.get_card(cid)
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.theme_type_variation = "Ghost"
		btn.custom_minimum_size.y = 32
		btn.mouse_filter = Control.MOUSE_FILTER_PASS
		btn.gui_input.connect(func(ev: InputEvent) -> void:
			if (ev is InputEventMouseButton and (ev.button_index == MOUSE_BUTTON_WHEEL_UP or ev.button_index == MOUSE_BUTTON_WHEEL_DOWN)) or ev is InputEventScreenDrag:
				_handle_scroll_input(_list_scroll, ev)
		)
		var cname := c.card_name if c else cid
		var cost_s := "%d费" % c.total_cost if c else ""
		btn.text = "%s  %s  (%s)   ×%d" % [cid, cname, cost_s, int(counts[cid])]
		if c:
			btn.pressed.connect(func() -> void: _show_card_preview(c))
		_card_list_box.add_child(btn)

func _show_card_preview(c: CardData) -> void:
	_load_card_tex(_cover_rect, c.id, false)
	var traits := " / ".join(c.subtypes)
	var stats := "攻%d / 防%d" % [c.attack_power, c.defense_power] if c.card_type in [Enums.CardType.BATTLE_SPIRIT, Enums.CardType.VEHICLE] else ""
	_card_preview_label.text = "[%s] %s  ·  %d费  %s  %s\n%s" % [c.id, c.card_name, c.total_cost, stats, traits, c.effect_text]

func _on_add_to_my_decks() -> void:
	if _selected_preset.is_empty():
		return
	var dname := "AI · " + str(_selected_preset.get("name", "预组"))
	var main_ids: Array = _selected_preset.get("main", [])
	var extra_ids: Array = _selected_preset.get("extra", [])
	var ok := DeckManagerRef.save_deck_to_file(dname, main_ids, extra_ids)
	if ok:
		_toast_label.text = "✓ 已加入「我的卡组」：%s（可在卡组构筑中加载/微调）" % dname
	else:
		_toast_label.text = "保存失败，请重试"

func _on_play_now() -> void:
	if _selected_preset.is_empty():
		return
	var dname := "AI · " + str(_selected_preset.get("name", "预组"))
	var main_ids: Array = _selected_preset.get("main", [])
	var extra_ids: Array = _selected_preset.get("extra", [])
	if not DeckManagerRef.save_deck_to_file(dname, main_ids, extra_ids) or not DeckManagerRef.save_deck_to_file("__active_duel_deck__", main_ids, extra_ids):
		_toast_label.text = "未能保存出战卡组，请重试"
		return
	GameSettings.set_val("active_deck_name", dname)
	get_tree().set_meta("auto_rival", true)
	get_tree().change_scene_to_file("res://scenes/DuelArena.tscn")
