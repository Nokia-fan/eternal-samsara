class_name DeckBuilder
extends Control

const Enums = preload("res://core/Enums.gd")
const CardData = preload("res://core/CardData.gd")
const CardDatabase = preload("res://data/cards/CardDatabase.gd")
const DeckManager = preload("res://core/DeckManager.gd")
const CardViewScene = preload("res://scenes/CardView.tscn")
const CardView = preload("res://scenes/CardView.gd")
const UIThemeRef = preload("res://core/UITheme.gd")
const GameSettingsRef = preload("res://core/GameSettings.gd")
const SettingsDialogRef = preload("res://scenes/SettingsDialog.gd")

# 当前构筑数据
var current_deck_name: String = "新建卡组"
var main_deck_ids: Array[String] = []
var extra_deck_ids: Array[String] = []
var side_deck_ids: Array[String] = []
var side_deck_container: VBoxContainer = null
var btn_add_side: Button = null

# 筛选状态
var filter_element: int = -1 # -1 表示全部
var filter_type: int = -1    # -1 表示全部
var filter_search: String = ""

# 当前检查中的卡牌
var inspected_card: CardData = null

# 节点引用
@onready var deck_name_edit: LineEdit = $MainLayout/MiddleCol/DeckHeader/Row1/DeckNameEdit
@onready var legality_badge: Label = $MainLayout/MiddleCol/DeckHeader/Row2/LegalityBadge
@onready var deck_tabs: TabContainer = $MainLayout/MiddleCol/DeckTabs
@onready var main_deck_container: VBoxContainer = $MainLayout/MiddleCol/DeckTabs/主卡组/MainScroll/MainDeckContainer
@onready var extra_deck_container: VBoxContainer = $MainLayout/MiddleCol/DeckTabs/额外卡组/ExtraScroll/ExtraDeckContainer

@onready var search_edit: LineEdit = $MainLayout/LeftCol/FilterBar/SearchEdit
@onready var element_filter_bar: HBoxContainer = $MainLayout/LeftCol/FilterBar/ElementFilters
@onready var type_filter_bar: HBoxContainer = $MainLayout/LeftCol/FilterBar/TypeFilters
@onready var catalog_scroll: ScrollContainer = $MainLayout/LeftCol/CatalogScroll
@onready var catalog_grid: GridContainer = $MainLayout/LeftCol/CatalogScroll/CatalogGrid

@onready var inspector_panel: Panel = $MainLayout/RightCol/InspectorPanel
@onready var insp_name: Label = $MainLayout/RightCol/InspectorPanel/VBox/InspName
@onready var insp_type_rarity: Label = $MainLayout/RightCol/InspectorPanel/VBox/InspTypeRarity
@onready var insp_cost: Label = $MainLayout/RightCol/InspectorPanel/VBox/InspCost
@onready var insp_stats: Label = $MainLayout/RightCol/InspectorPanel/VBox/InspStats
@onready var insp_subtypes: Label = $MainLayout/RightCol/InspectorPanel/VBox/InspSubtypes
@onready var insp_effects: RichTextLabel = $MainLayout/RightCol/InspectorPanel/VBox/InspEffects
@onready var insp_flavor: Label = $MainLayout/RightCol/InspectorPanel/VBox/InspFlavor
@onready var btn_add_main: Button = $MainLayout/RightCol/InspectorPanel/VBox/ActionRow/BtnAddMain
@onready var btn_add_extra: Button = $MainLayout/RightCol/InspectorPanel/VBox/ActionRow/BtnAddExtra

@onready var preset_options: OptionButton = $TopBar/PresetOptions
@onready var toast_label: Label = $ToastLabel
@onready var import_dialog: Panel = $ImportDialog
@onready var import_text_edit: TextEdit = $ImportDialog/VBox/ImportTextEdit
@onready var btn_confirm_import: Button = $ImportDialog/VBox/BtnRow/BtnConfirmImport
@onready var btn_cancel_import: Button = $ImportDialog/VBox/BtnRow/BtnCancelImport

var preview := TextureRect.new()

const Scans := preload("res://scenes/ScanArt.gd")
const PLAYABLE_SERIES_ORDER := ["MS","M1","M2","M3","M4","M5","M6","M7","M8","M9","M10","M11","M12","M13","M14","G1","G2","S1","S2","S3","S4","S5","S6","S7","S8","S9","S10","S11","S12","S13","C1","ST","ST1","ST2","ST3","SD","SF","SA","WD","AS","DF","FH","QX","KS","MR","GT","P1","P2","P3","SP","GG","SS","JX","SX","EL","PN","BX","PA","4TH","5TH","6TH","CB","T0","T2","TW","YY"]
const BATCH_SIZE := 40

var series := OptionButton.new()
var threshold := OptionButton.new()
var ordering := OptionButton.new()
var amount := Label.new()
var indexed: Array[String] = []
var page := 0
var pager := HBoxContainer.new()
var previous := Button.new()
var following := Button.new()
var _active_cards: Array = []
var _active_scan_ids: Array[String] = []
var _rendered_count: int = 0
var _archive_mode: bool = false
var _appending: bool = false
var _last_append_ms: int = 0
var _last_scroll_y: float = 0.0
var _load_more_btn := Button.new()
var _saved_dialog: Control = null
var _name_dialog: Control = null
var _web_input_target: String = ""
var _web_input_context: String = ""
var _web_input_last_ms: int = 0
var _web_input_poll_timer: Timer = null
var _preset_saved_prefix := "★ "
var _search_debounce: Timer = null
var _result_bar: HBoxContainer = null
var _result_label: Label = null
var _btn_clear_search: Button = null
var _btn_try_archive: Button = null
var _deck_stats_label: Label = null
var _curve_bars: Array[ProgressBar] = []
var _curve_counts: Array[Label] = []
# 拖拽构筑状态（参考 YGOMobile / Master Duel / 影之诗）
var _drag_card: CardData = null
var _drag_from_deck: bool = false
var _drag_from_main: bool = true
var _drag_origin: Vector2 = Vector2.ZERO
var _drag_active: bool = false
var _drag_ghost: PanelContainer = null
var _drop_hint_overlay: PanelContainer = null
var _drop_hint_label: Label = null

func _init_search() -> void:
	Scans.setup()
	var toolbar := HBoxContainer.new()
	toolbar.add_theme_constant_override("separation", 8)
	search_edit.custom_minimum_size.y = 48
	search_edit.get_parent().add_child(toolbar)
	search_edit.get_parent().move_child(toolbar,1)
	series.add_item("可构筑 · 全部")
	indexed.append("")
	for s_code: String in PLAYABLE_SERIES_ORDER:
		series.add_item(s_code + " · 可构筑")
		indexed.append(s_code)
	series.add_item("旧版演示")
	indexed.append("EL-G1")
	series.add_item("全部图鉴")
	indexed.append("*")
	for topic: String in Scans.THEMES:
		series.add_item(topic)
		indexed.append(topic)
	for special: String in ["阿尔法","同号版本","扩展实卡"]:
		series.add_item(special)
		indexed.append(special)
	for pack: String in Scans.packs:
		if not indexed.has(pack):
			series.add_item(pack+" · 图鉴")
			indexed.append(pack)
	for ext_series: String in CardDatabase.get_catalog_series():
		if not indexed.has(ext_series):
			series.add_item(ext_series+" · 扩展")
			indexed.append(ext_series)
	series.get_popup().max_size.y = 650
	for item: String in ["法力门槛","0","1","2","3","4","5","6","7+","X"]:
		threshold.add_item(item)
	for item: String in ["卡号","费用 ↑","费用 ↓","攻击 ↓","防御 ↓"]:
		ordering.add_item(item)
	for field: OptionButton in [series,threshold,ordering]:
		toolbar.add_child(field)
		field.size_flags_horizontal = SIZE_EXPAND_FILL
		field.custom_minimum_size.y = 48
		field.item_selected.connect(func(_idx:int) -> void: _refresh_catalog())
	var reset := Button.new()
	reset.text = "重置"
	reset.pressed.connect(func() -> void:
		search_edit.clear()
		filter_search = ""
		filter_element = -1
		filter_type = -1
		series.select(0)
		threshold.select(0)
		ordering.select(0)
		for bar in [element_filter_bar,type_filter_bar]:
			for button: Button in bar.get_children():
				button.modulate = Color.WHITE
				button.theme_type_variation = ""
		_refresh_catalog()
	)
	toolbar.add_child(reset)
	toolbar.add_child(amount)
	for button: Button in element_filter_bar.get_children():
		button.add_theme_color_override("font_color",Color(["e7dbb9","ff9a77","82cafd","88edc6","e7b472","ffefad","dcb0ff","dce1ed"][button.get_index()]))
	for bar in [element_filter_bar,type_filter_bar]:
		for button: Button in bar.get_children():
			button.custom_minimum_size.y = 42
	previous.text = "上一页"
	following.text = "下一页"
	previous.pressed.connect(func() -> void: _refresh_catalog(page-1))
	following.pressed.connect(func() -> void: _refresh_catalog(page+1))
	pager.visible = false
	for b in [previous,following]:
		pager.add_child(b)
		b.custom_minimum_size.y = 48
		b.size_flags_horizontal = SIZE_EXPAND_FILL
	catalog_scroll.get_parent().add_child(pager)
	_load_more_btn.custom_minimum_size.y = 44
	_load_more_btn.size_flags_horizontal = SIZE_EXPAND_FILL
	_load_more_btn.visible = false
	_load_more_btn.pressed.connect(func() -> void:
		if not _appending:
			_appending = true
			_last_append_ms = Time.get_ticks_msec()
			_append_next_batch()
			_appending = false
	)
	catalog_scroll.get_parent().add_child(_load_more_btn)
	# 搜索结果输出栏（始终清晰可见）
	var result_panel := PanelContainer.new()
	result_panel.custom_minimum_size.y = 38
	_result_bar = HBoxContainer.new()
	_result_bar.add_theme_constant_override("separation", 10)
	result_panel.add_child(_result_bar)
	_result_label = Label.new()
	_result_label.size_flags_horizontal = SIZE_EXPAND_FILL
	_result_label.add_theme_font_size_override("font_size", 14)
	_result_label.add_theme_color_override("font_color", UIThemeRef.get_palette().accent_bright)
	_result_bar.add_child(_result_label)
	_btn_try_archive = Button.new()
	_btn_try_archive.text = "搜全图鉴"
	_btn_try_archive.theme_type_variation = "Ghost"
	_btn_try_archive.custom_minimum_size = Vector2(96, 28)
	_btn_try_archive.visible = false
	_btn_try_archive.pressed.connect(func() -> void:
		var all_idx := indexed.find("*")
		if all_idx >= 0:
			series.select(all_idx)
			_refresh_catalog()
	)
	_result_bar.add_child(_btn_try_archive)
	_btn_clear_search = Button.new()
	_btn_clear_search.text = "清空关键词"
	_btn_clear_search.theme_type_variation = "Ghost"
	_btn_clear_search.custom_minimum_size = Vector2(98, 28)
	_btn_clear_search.visible = false
	_btn_clear_search.pressed.connect(func() -> void:
		search_edit.clear()
		filter_search = ""
		_refresh_catalog()
	)
	_result_bar.add_child(_btn_clear_search)
	var filter_bar := $MainLayout/LeftCol/FilterBar
	filter_bar.add_child(result_panel)

	# 搜索防抖计时器
	_search_debounce = Timer.new()
	_search_debounce.one_shot = true
	_search_debounce.wait_time = 0.18
	_search_debounce.timeout.connect(func() -> void:
		_refresh_catalog()
	)
	add_child(_search_debounce)

func _ready() -> void:
	GameSettingsRef.load_settings()
	UIThemeRef.apply_to(self)
	var bus := get_node_or_null("/root/EventBus")
	if bus and bus.has_signal("theme_changed"):
		bus.theme_changed.connect(func(tid: String) -> void:
			UIThemeRef.apply_to(self, tid)
		)
	# 顶栏增加设置入口并精简按钮文案
	var top_bar := $TopBar
	var btn_settings := Button.new()
	btn_settings.text = "设置"
	btn_settings.theme_type_variation = "Ghost"
	btn_settings.custom_minimum_size = Vector2(88, 40)
	btn_settings.pressed.connect(func() -> void: SettingsDialogRef.open(self))
	top_bar.add_child(btn_settings)
	top_bar.move_child(btn_settings, top_bar.get_child_count() - 2)
	$MainLayout/MiddleCol/DeckHeader/Row1/BtnSave.text = "保存"
	$MainLayout/MiddleCol/DeckHeader/Row1/BtnLoad.text = "卡组管理"
	$MainLayout/MiddleCol/DeckHeader/Row1/BtnLoad.custom_minimum_size.x = 96
	$MainLayout/MiddleCol/DeckHeader/Row1/BtnNew.text = "新建"
	$MainLayout/MiddleCol/DeckHeader/Row2/BtnExportCode.text = "复制码"
	$MainLayout/MiddleCol/DeckHeader/Row2/BtnImportCode.text = "导入码"
	_deck_stats_label = Label.new()
	_deck_stats_label.add_theme_font_size_override("font_size", 13)
	_deck_stats_label.add_theme_color_override("font_color", UIThemeRef.get_palette().text_muted)
	$MainLayout/MiddleCol/DeckHeader.add_child(_deck_stats_label)
	_build_mana_curve_widget()
	_build_drag_drop_widgets()
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.custom_minimum_size.y = 372
	preview.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	preview.gui_input.connect(func(event:InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and preview.texture:
			var curtain := ColorRect.new()
			curtain.color = Color("050b12ee")
			add_child(curtain)
			curtain.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
			var zoom := TextureRect.new()
			zoom.texture = preview.texture
			zoom.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			zoom.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			zoom.mouse_filter = Control.MOUSE_FILTER_IGNORE
			curtain.add_child(zoom)
			zoom.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
			if preview.texture.resource_path.begins_with("res://assets/prints/"):
				var editor := preload("res://scenes/ArtFraming.gd").new()
				curtain.add_child(editor)
				editor.setup(preview.texture)
			curtain.gui_input.connect(func(click:InputEvent) -> void:
				if click is InputEventMouseButton and click.pressed:
					curtain.queue_free()
			)
	)
	insp_name.get_parent().add_child(preview)
	insp_name.get_parent().move_child(preview,1)
	CardDatabase.initialize()
	catalog_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	catalog_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	catalog_scroll.get_v_scroll_bar().value_changed.connect(_on_catalog_scroll_changed)
	# Card buttons own hover/click input; pass wheel and touch drag through to the catalog scroller.
	catalog_grid.mouse_filter = Control.MOUSE_FILTER_PASS
	catalog_scroll.gui_input.connect(_on_catalog_scroll_input)
	_init_preset_dropdown()
	_init_filter_buttons()
	_init_search()
	_wire_buttons()
	
	# 重新打开时优先显示大厅出战的存档，避免同名预组覆盖编辑内容。
	_setup_web_input_bridge()
	_restore_saved_selection()
	search_edit.placeholder_text = "点此搜索卡号、卡名、特征或效果"
	_refresh_catalog()

func _restore_saved_selection() -> void:
	var preferred := str(GameSettingsRef.get_val("active_deck_name", "")).strip_edges()
	var selected := DeckManager.resolve_saved_deck_name(preferred)
	if not selected.is_empty():
		var data := DeckManager.load_deck_from_file(selected)
		if DeckManager.is_playable_save(data):
			_show_saved_deck(data, false)
			return
	load_preset_deck("M1 · 赤炎")
	# 无效草稿可能与默认预组同名。此时选中内置预组，不能标成已加载草稿。
	for i in preset_options.item_count:
		if preset_options.get_item_text(i) == current_deck_name:
			preset_options.select(i)
			break

func _show_saved_deck(data: Dictionary, activate: bool = true) -> void:
	current_deck_name = str(data.deck_name)
	if activate:
		GameSettingsRef.set_val("active_deck_name", current_deck_name)
	main_deck_ids.clear()
	for id_v in data.main: main_deck_ids.append(str(id_v))
	extra_deck_ids.clear()
	for id_v in data.extra: extra_deck_ids.append(str(id_v))
	side_deck_ids.clear()
	for id_v in data.get("side", []): side_deck_ids.append(str(id_v))
	_refresh_deck_views()
	_sync_preset_dropdown_selection()

func _init_preset_dropdown() -> void:
	preset_options.clear()
	preset_options.add_item("📋 我的卡组 / 预设...")
	var saved_list: Array[String] = DeckManager.list_saved_decks()
	for s_name: String in saved_list:
		preset_options.add_item(_preset_saved_prefix + s_name)
	for title: String in DeckManager.get_preset_decks():
		preset_options.add_item(title)
	if not preset_options.item_selected.is_connected(_on_preset_selected):
		preset_options.item_selected.connect(_on_preset_selected)
	_sync_preset_dropdown_selection()

func _sync_preset_dropdown_selection() -> void:
	var safe_cur := DeckManager._safe_deck_name(current_deck_name)
	var saved_label := _preset_saved_prefix + safe_cur
	for i in range(preset_options.item_count):
		var txt := preset_options.get_item_text(i)
		if txt == saved_label or txt == current_deck_name:
			preset_options.select(i)
			return
	preset_options.select(0)

func _setup_web_input_bridge() -> void:
	if not OS.has_feature("web"):
		return
	search_edit.gui_input.connect(func(ev: InputEvent) -> void:
		if (ev is InputEventScreenTouch and ev.pressed) or (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT):
			search_edit.accept_event()
			search_edit.release_focus()
			_open_web_input("search", "搜索卡牌（卡名、编号、特征、效果）", search_edit.text)
	)
	deck_name_edit.gui_input.connect(func(ev: InputEvent) -> void:
		if (ev is InputEventScreenTouch and ev.pressed) or (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT):
			deck_name_edit.accept_event()
			deck_name_edit.release_focus()
			_open_web_input("deck_name", "输入卡组名称", current_deck_name)
	)
	_web_input_poll_timer = Timer.new()
	_web_input_poll_timer.wait_time = 0.15
	_web_input_poll_timer.timeout.connect(_poll_web_input)
	add_child(_web_input_poll_timer)

func _open_web_input(target: String, placeholder: String, initial_val: String, context: String = "") -> void:
	if not OS.has_feature("web"):
		return
	var now_ms := Time.get_ticks_msec()
	if now_ms - _web_input_last_ms < 250 and _web_input_target == target:
		return
	_web_input_last_ms = now_ms
	_web_input_target = target
	_web_input_context = context
	var b64_val := Marshalls.utf8_to_base64(initial_val)
	var b64_ph := Marshalls.utf8_to_base64(placeholder)
	var js := """
	(function(){
		var old=document.getElementById('ew-input-overlay'); if(old) old.remove();
		window.ewInputDone=false; window.ewInputCancel=false; window.ewInputValue='';
		var dec=function(b){return new TextDecoder().decode(Uint8Array.from(atob(b),function(c){return c.charCodeAt(0);}));};
		var wrap=document.createElement('div'); wrap.id='ew-input-overlay';
		wrap.style.cssText='position:fixed;inset:0;z-index:99999;background:rgba(5,11,18,.68);display:flex;align-items:flex-start;justify-content:center;padding-top:12vh;';
		var box=document.createElement('div');
		box.style.cssText='background:#0f2031;border:2px solid #c9a15d;border-radius:14px;padding:14px;width:min(92vw,460px);display:flex;flex-direction:column;gap:10px;box-shadow:0 12px 32px rgba(0,0,0,.55);';
		var lbl=document.createElement('div'); lbl.textContent=dec('%s');
		lbl.style.cssText='color:#f3e7c8;font-size:15px;font-weight:600;';
		var inp=document.createElement('input'); inp.type='text'; inp.value=dec('%s'); inp.placeholder=dec('%s');
		inp.style.cssText='width:100%%;box-sizing:border-box;font-size:18px;padding:12px 14px;border-radius:10px;border:1px solid #4a6c88;background:#08131e;color:#f3e7c8;outline:none;';
		var row=document.createElement('div'); row.style.cssText='display:flex;gap:8px;justify-content:flex-end;';
		var mk=function(txt,bg,col){var b=document.createElement('button');b.textContent=txt;b.style.cssText='padding:10px 16px;border-radius:9px;border:none;font-size:15px;font-weight:600;background:'+bg+';color:'+col+';cursor:pointer;';return b;};
		var bClr=mk('清空','#243647','#d4e0ea'); var bCan=mk('取消','#3a2428','#f5c6cb'); var bOk=mk('确定','#c9a15d','#0d1822');
		var finish=function(ok){if(ok){window.ewInputValue=inp.value;window.ewInputDone=true;}else{window.ewInputCancel=true;}wrap.remove();};
		bClr.onclick=function(){inp.value='';inp.focus();};
		bCan.onclick=function(){finish(false);};
		bOk.onclick=function(){finish(true);};
		inp.onkeydown=function(e){if(e.key==='Enter'){e.preventDefault();finish(true);}else if(e.key==='Escape'){finish(false);}};
		wrap.onclick=function(e){if(e.target===wrap) finish(false);};
		row.append(bClr,bCan,bOk); box.append(lbl,inp,row); wrap.append(box); document.body.appendChild(wrap);
		setTimeout(function(){inp.focus(); try{inp.select();}catch(e){}},30);
	})();
	""" % [b64_ph, b64_val, b64_ph]
	JavaScriptBridge.eval(js)
	if _web_input_poll_timer and _web_input_poll_timer.is_stopped():
		_web_input_poll_timer.start()

func _poll_web_input() -> void:
	if not OS.has_feature("web") or _web_input_target.is_empty():
		if _web_input_poll_timer: _web_input_poll_timer.stop()
		return
	var done := bool(JavaScriptBridge.eval("window.ewInputDone === true"))
	var cancelled := bool(JavaScriptBridge.eval("window.ewInputCancel === true"))
	if cancelled:
		JavaScriptBridge.eval("window.ewInputCancel=false;")
		_web_input_target = ""
		_web_input_context = ""
		if _web_input_poll_timer: _web_input_poll_timer.stop()
		return
	if done:
		var val := str(JavaScriptBridge.eval("window.ewInputValue || ''"))
		JavaScriptBridge.eval("window.ewInputDone=false;")
		var tgt := _web_input_target
		var ctx := _web_input_context
		_web_input_target = ""
		_web_input_context = ""
		if _web_input_poll_timer: _web_input_poll_timer.stop()
		if tgt == "search":
			search_edit.text = val
			filter_search = val.strip_edges()
			_refresh_catalog()
		elif tgt == "deck_name":
			_apply_rename_current_deck(val)
		elif tgt == "new_deck":
			_create_blank_deck_named(val)
		elif tgt == "rename_saved":
			_apply_rename_saved_deck(ctx, val)

func _init_filter_buttons() -> void:
	# 绑定属性过滤按钮
	var elem_buttons := element_filter_bar.get_children()
	for btn in elem_buttons:
		if btn is Button:
			btn.pressed.connect(func():
				_on_element_filter_pressed(btn)
			)
	
	# 绑定卡类过滤按钮
	var type_buttons := type_filter_bar.get_children()
	for btn in type_buttons:
		if btn is Button:
			btn.pressed.connect(func():
				_on_type_filter_pressed(btn)
			)
	
	search_edit.text_changed.connect(func(new_text: String):
		filter_search = new_text.strip_edges()
		if _search_debounce:
			_search_debounce.start()
		else:
			_refresh_catalog()
	)
	search_edit.text_submitted.connect(func(new_text: String):
		filter_search = new_text.strip_edges()
		if _search_debounce:
			_search_debounce.stop()
		_refresh_catalog()
	)

func _wire_buttons() -> void:
	$TopBar/BtnBackToArena.pressed.connect(_on_back_to_arena_pressed)
	$TopBar/BtnStartDuel.pressed.connect(_on_start_duel_pressed)
	if not $TopBar.has_node("BtnAIPresets"):
		var btn_ai := Button.new()
		btn_ai.name = "BtnAIPresets"
		btn_ai.text = "AI 预组"
		btn_ai.custom_minimum_size = Vector2(116, 40)
		btn_ai.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn_ai.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/AIPresets.tscn"))
		$TopBar.add_child(btn_ai)
		$TopBar.move_child(btn_ai, $TopBar/PresetOptions.get_index())
	
	$MainLayout/MiddleCol/DeckHeader/Row1/BtnSave.pressed.connect(_on_save_pressed)
	$MainLayout/MiddleCol/DeckHeader/Row1/BtnLoad.pressed.connect(_on_load_pressed)
	$MainLayout/MiddleCol/DeckHeader/Row1/BtnNew.pressed.connect(_on_new_deck_pressed)
	$MainLayout/MiddleCol/DeckHeader/Row2/BtnExportCode.pressed.connect(_on_export_code_pressed)
	$MainLayout/MiddleCol/DeckHeader/Row2/BtnImportCode.pressed.connect(_on_import_code_pressed)

	# 增强卡组名称输入框可见性，并在其旁添加「改名」按钮
	var name_sb := StyleBoxFlat.new()
	name_sb.bg_color = Color(0.05, 0.09, 0.14, 0.92)
	name_sb.border_color = Color(0.35, 0.50, 0.62, 0.85)
	name_sb.set_border_width_all(1)
	name_sb.set_corner_radius_all(6)
	name_sb.set_content_margin_all(6)
	deck_name_edit.add_theme_stylebox_override("normal", name_sb)
	var name_focus := name_sb.duplicate()
	name_focus.border_color = UIThemeRef.get_palette().accent_bright
	name_focus.set_border_width_all(2)
	deck_name_edit.add_theme_stylebox_override("focus", name_focus)
	deck_name_edit.placeholder_text = "点此输入卡组名称..."
	var row1: HBoxContainer = $MainLayout/MiddleCol/DeckHeader/Row1
	if not row1.has_node("BtnRename"):
		var btn_ren := Button.new()
		btn_ren.name = "BtnRename"
		btn_ren.text = "改名"
		btn_ren.custom_minimum_size = Vector2(58, 36)
		btn_ren.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn_ren.pressed.connect(_on_rename_pressed)
		row1.add_child(btn_ren)
		row1.move_child(btn_ren, deck_name_edit.get_index() + 1)

	btn_add_main.pressed.connect(_on_add_to_main_pressed)
	btn_add_extra.pressed.connect(_on_add_to_extra_pressed)
	_init_side_deck_ui()
	
	btn_confirm_import.pressed.connect(_on_confirm_import_pressed)
	btn_cancel_import.pressed.connect(func(): import_dialog.visible = false)
	
	deck_name_edit.text_changed.connect(func(new_name: String):
		current_deck_name = new_name
	)
	deck_name_edit.text_submitted.connect(func(new_name: String):
		_apply_rename_current_deck(new_name)
		deck_name_edit.release_focus()
	)

func _on_element_filter_pressed(btn: Button) -> void:
	var elem_name: String = btn.name.replace("BtnElem", "")
	match elem_name:
		"All": filter_element = -1
		"Fire": filter_element = Enums.Element.FIRE
		"Water": filter_element = Enums.Element.WATER
		"Wind": filter_element = Enums.Element.WIND
		"Earth": filter_element = Enums.Element.EARTH
		"Light": filter_element = Enums.Element.LIGHT
		"Dark": filter_element = Enums.Element.DARK
		"Neutral": filter_element = Enums.Element.NEUTRAL
	
	# 更新按钮选中样式
	for b in element_filter_bar.get_children():
		if b is Button:
			b.modulate = Color.WHITE if b == btn else Color("adc1cc")
			b.theme_type_variation = "Primary" if b == btn else ""
	
	_refresh_catalog()

func _on_type_filter_pressed(btn: Button) -> void:
	var type_name: String = btn.name.replace("BtnType", "")
	match type_name:
		"All": filter_type = -1
		"Spirit": filter_type = Enums.CardType.BATTLE_SPIRIT
		"Vehicle": filter_type = Enums.CardType.VEHICLE
		"Spell": filter_type = Enums.CardType.SPELL
		"Continuous": filter_type = Enums.CardType.CONTINUOUS_SPELL
		"Formation": filter_type = Enums.CardType.FORMATION
		"Mana": filter_type = Enums.CardType.MANA_STONE
	
	for b in type_filter_bar.get_children():
		if b is Button:
			b.modulate = Color.WHITE if b == btn else Color("adc1cc")
			b.theme_type_variation = "Primary" if b == btn else ""
	
	_refresh_catalog()

func _on_catalog_scroll_changed(_value: float = 0.0) -> void:
	var cur_scroll := float(catalog_scroll.scroll_vertical)
	var scrolling_down := cur_scroll > _last_scroll_y + 4.0
	_last_scroll_y = cur_scroll
	if scrolling_down and not _appending:
		var now_ms := Time.get_ticks_msec()
		if now_ms - _last_append_ms >= 220:
			var vbar := catalog_scroll.get_v_scroll_bar()
			var max_scroll := vbar.max_value - catalog_scroll.size.y
			var remaining := max_scroll - cur_scroll
			if max_scroll > 50.0 and remaining <= 300.0:
				var total := _active_scan_ids.size() if _archive_mode else _active_cards.size()
				if _rendered_count < total:
					_appending = true
					_last_append_ms = now_ms
					_append_next_batch()
					_appending = false
	_load_visible()

func _load_visible(_value: float = 0.0) -> void:
	var cur_scroll := float(catalog_scroll.scroll_vertical)
	var start := cur_scroll - 260.0
	var limit := start + catalog_scroll.size.y + 560.0
	for button: Button in catalog_grid.get_children():
		if button.is_queued_for_deletion(): continue
		var visible_in_window := button.position.y + button.size.y >= start and button.position.y <= limit
		if not visible_in_window and button.size.y > 0.0:
			continue
		if button.has_meta("lazy_scan_id") and button.icon == null:
			var sid := str(button.get_meta("lazy_scan_id"))
			button.remove_meta("lazy_scan_id")
			if not sid.is_empty():
				Scans.render(button, sid, true)
			continue
		if not button.has_meta("face"): continue
		var face_path := str(button.get_meta("face"))
		if face_path.is_empty() or face_path.begins_with("res://archive/"):
			continue
		if not button.icon and ResourceLoader.exists(face_path):
			button.icon = load(face_path)

func _on_catalog_scroll_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var step := -1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1
		catalog_scroll.scroll_vertical = clampi(catalog_scroll.scroll_vertical + step * 72, 0, int(catalog_scroll.get_v_scroll_bar().max_value))
		accept_event()
	elif event is InputEventScreenDrag:
		catalog_scroll.scroll_vertical = clampi(catalog_scroll.scroll_vertical - int(event.relative.y), 0, int(catalog_scroll.get_v_scroll_bar().max_value))
		accept_event()

func _refresh_catalog(_next_page: int = 0) -> void:
	Scans.cancel_pending()
	_last_scroll_y = 0.0
	_last_append_ms = Time.get_ticks_msec()
	catalog_scroll.scroll_vertical = 0
	for child in catalog_grid.get_children():
		catalog_grid.remove_child(child)
		child.queue_free()
	var pack := indexed[series.selected]
	var is_playable_pack := pack in ["", "EL-G1", "扩展实卡"] or pack in PLAYABLE_SERIES_ORDER
	var archive := not is_playable_pack
	_archive_mode = archive
	_active_cards = []
	_active_scan_ids = []
	_rendered_count = 0
	pager.visible = false
	for control: Control in [element_filter_bar,type_filter_bar,threshold,ordering]:
		control.visible = not archive
	$MainLayout/MiddleCol.visible = not archive
	btn_add_main.get_parent().visible = not archive
	preview.custom_minimum_size.y = 670 if archive else 372
	for field: Control in [insp_flavor,insp_cost,insp_subtypes]:
		field.visible = not archive
	if archive:
		insp_stats.hide()
	search_edit.placeholder_text = "图鉴搜索   ·   编号或识别关键词" if archive else "搜索   ·   卡名、编号、特征、效果、小字"
	catalog_grid.columns = 5
	if archive:
		_scan_results(pack, 0)
		return
	var all_cards: Array = CardDatabase.get_all_cards().filter(_matches_filter)
	if ordering.selected > 0:
		all_cards.sort_custom(func(a:CardData,b:CardData) -> bool:
			match ordering.selected:
				1: return a.total_cost < b.total_cost
				2: return a.total_cost > b.total_cost
				3: return a.attack_power > b.attack_power
				_: return a.defense_power > b.defense_power
		)
	_active_cards = all_cards
	_append_next_batch()
	if not _active_cards.is_empty():
		_inspect_card(_active_cards[0])
	else:
		_empty()

func _append_next_batch() -> void:
	if _archive_mode:
		var end_idx := mini(_active_scan_ids.size(), _rendered_count + BATCH_SIZE)
		for idx in range(_rendered_count, end_idx):
			var id: String = _active_scan_ids[idx]
			var button := Button.new()
			var card_info: CardData = CardDatabase.get_card(id)
			button.text = card_info.card_name if card_info else id
			button.tooltip_text = (id + " " + card_info.card_name) if card_info else id
			button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			button.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
			button.expand_icon = true
			button.custom_minimum_size = Vector2(120, 172)
			button.size_flags_horizontal = SIZE_EXPAND_FILL
			button.pressed.connect(_inspect_scan.bind(id))
			button.mouse_filter = Control.MOUSE_FILTER_PASS
			catalog_grid.add_child(button)
			if card_info == null or card_info.art_source != "archive" or card_info.has_archive_art:
				if idx < _rendered_count + 25:
					Scans.render(button, id, true)
				else:
					button.set_meta("lazy_scan_id", id)
			else:
				button.text = "%s\n%s\n暂无卡图" % [id, card_info.card_name]
		_rendered_count = end_idx
		var left_scan := _active_scan_ids.size() - _rendered_count
		amount.text = " %d / %d 张" % [_rendered_count, _active_scan_ids.size()]
		_update_result_bar(_active_scan_ids.size(), _rendered_count, true)
		_load_more_btn.visible = left_scan > 0
		_load_more_btn.text = "继续加载 · 还有 %d 张" % left_scan
		return
	var end_c := mini(_active_cards.size(), _rendered_count + BATCH_SIZE)
	for idx in range(_rendered_count, end_c):
		var card: CardData = _active_cards[idx]
		var card_btn := Button.new()
		card_btn.custom_minimum_size = Vector2(120, 168)
		card_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card_btn.text = "%s\n[%s]\n%s" % [card.card_name, card.rarity, _get_card_type_text(card.card_type)]
		card_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if CardData.is_print_id(card.id):
			card_btn.text = ""
			card_btn.expand_icon = true
			card_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			card_btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
			card_btn.add_theme_color_override("icon_normal_color", Color.WHITE)
			card_btn.add_theme_color_override("icon_hover_color", Color.WHITE)
			card_btn.add_theme_color_override("icon_pressed_color", Color.WHITE)
			card_btn.set_meta("face", card.art_path)
			card_btn.tooltip_text = card.id + " " + card.card_name
			card_btn.icon = CardDatabase.get_art_texture(card)
			if card_btn.icon == null and card.art_source == "archive" and not card.has_archive_art:
				card_btn.text = card.card_name + "\n暂无卡图"
		_apply_card_button_style(card_btn, card.primary_element)
		card_btn.pressed.connect(func():
			if not _drag_active:
				_inspect_card(card)
		)
		card_btn.gui_input.connect(_on_catalog_card_input.bind(card))
		card_btn.mouse_filter = Control.MOUSE_FILTER_PASS
		catalog_grid.add_child(card_btn)
		if CardData.is_print_id(card.id) and card_btn.icon == null and (card.art_source != "archive" or card.has_archive_art):
			if idx < _rendered_count + 25:
				Scans.render(card_btn, card.id, true)
			else:
				card_btn.set_meta("lazy_scan_id", card.id)
	_rendered_count = end_c
	var left_cards := _active_cards.size() - _rendered_count
	amount.text = (" %d / %d 张" % [_rendered_count, _active_cards.size()]) if left_cards > 0 else (" %d 张" % _active_cards.size())
	_update_result_bar(_active_cards.size(), _rendered_count, false)
	_load_more_btn.visible = left_cards > 0
	_load_more_btn.text = "继续加载 · 还有 %d 张" % left_cards

func _update_result_bar(total: int, shown: int, is_archive: bool) -> void:
	if _result_label == null:
		return
	var scope := series.get_item_text(series.selected) if series.selected >= 0 else "全部"
	var kw_part := ("  ·  关键词「%s」" % filter_search) if not filter_search.is_empty() else ""
	if total == 0:
		_result_label.text = "检索结果：0 张（%s%s）" % [scope, kw_part]
		_result_label.add_theme_color_override("font_color", UIThemeRef.get_palette().danger)
	else:
		_result_label.text = "检索结果：共 %d 张（已展示 %d）  ·  %s%s" % [total, shown, scope, kw_part]
		_result_label.add_theme_color_override("font_color", UIThemeRef.get_palette().accent_bright)
	if _btn_clear_search:
		_btn_clear_search.visible = not filter_search.is_empty()
	if _btn_try_archive:
		_btn_try_archive.visible = (not is_archive) and total == 0 and not filter_search.is_empty()

func _empty() -> void:
	inspected_card = null
	preview.hide()
	btn_add_extra.disabled = true
	btn_add_main.disabled = true
	insp_name.text = "未找到卡牌"
	insp_type_rarity.text = "清空搜索词或重置筛选"
	for field: Control in [insp_cost,insp_stats,insp_effects,insp_subtypes,insp_flavor]:
		field.set("text","")

func _scan_results(pack: String,next: int) -> void:
	var ids: Array[String] = []
	var seen: Dictionary = {}
	for key: String in Scans.packs:
		if pack not in ["*","阿尔法","同号版本"] and pack not in Scans.THEMES and key != pack:
			continue
		for id: String in Scans.packs[key]:
			if pack in Scans.THEMES and not str(Scans.terms.get(id,"")).contains(pack):
				continue
			var base := id.get_slice("v",0)
			var has_versions: bool = Scans.packs[key].has(base+"v1")
			if pack == "同号版本" and not has_versions: continue
			if pack == "阿尔法" and id not in ["CB-01","G2-117","M2-52"]: continue
			var hint := " 同号版本" if has_versions else ""
			if base == "M5-25": hint += " 异画 异图"
			var card_info: CardData = CardDatabase.get_card(id)
			var extra_haystack := ""
			if card_info:
				extra_haystack = " ".join([card_info.card_name, card_info.effect_text, card_info.flavor_text, " ".join(card_info.subtypes)])
			if _contains_words(id+" "+str(Scans.terms.get(id,""))+hint+" "+extra_haystack):
				ids.append(id)
				seen[id] = true
	if pack != "同号版本" and pack != "阿尔法":
		var ext_cards: Array = CardDatabase.get_catalog_cards_by_series(pack)
		for ext_card: CardData in ext_cards:
			if seen.has(ext_card.id):
				continue
			if pack in Scans.THEMES:
				var theme_hay := " ".join([ext_card.card_name, ext_card.effect_text, " ".join(ext_card.subtypes)])
				if not theme_hay.contains(pack):
					continue
			var hay := " ".join([ext_card.id, ext_card.card_name, ext_card.effect_text, ext_card.flavor_text, " ".join(ext_card.subtypes)])
			if _contains_words(hay):
				ids.append(ext_card.id)
				seen[ext_card.id] = true
	_active_scan_ids = ids
	_rendered_count = 0
	pager.visible = false
	_append_next_batch()
	if not _active_scan_ids.is_empty():
		_inspect_scan(_active_scan_ids[0])
	else:
		_empty()

func _inspect_scan(id: String) -> void:
	_empty()
	var playable := CardDatabase.get_card(id)
	if playable and not CardData.is_catalog_card(playable):
		btn_add_main.get_parent().visible = true
		_inspect_card(playable)
		insp_type_rarity.text = "可构筑 · "+id
		return
	if playable and CardData.is_catalog_card(playable):
		btn_add_main.get_parent().visible = false
		inspected_card = playable
		insp_name.text = playable.card_name
		var status_label := "已校数据"
		match playable.data_status:
			"ocr": status_label = "识别待核"
			"missing": status_label = "文本待补"
		insp_type_rarity.text = "[%s] · [%s] · %s · %s" % [
			playable.id,
			_get_card_type_text(playable.card_type),
			_get_element_name(playable.primary_element),
			status_label
		]
		insp_cost.visible = true
		insp_cost.text = "费用需求: " + _format_card_threshold(playable)
		if playable.card_type == Enums.CardType.BATTLE_SPIRIT or playable.card_type == Enums.CardType.VEHICLE:
			insp_stats.visible = true
			insp_stats.text = "攻击  %d     防御  %d" % [playable.attack_power, playable.defense_power]
		else:
			insp_stats.visible = false
		insp_subtypes.visible = not playable.subtypes.is_empty()
		insp_subtypes.text = "  ◆  ".join(playable.subtypes)
		insp_effects.text = playable.effect_text if not playable.effect_text.is_empty() else "（暂未录入效果正文，点图可核对卡面）"
		insp_flavor.visible = not playable.flavor_text.is_empty()
		insp_flavor.text = playable.flavor_text
		insp_flavor.add_theme_color_override("font_color",Color("ebcd93"))
		insp_flavor.add_theme_font_size_override("font_size",18)
		preview.show()
		preview.texture = null
		if playable.has_archive_art:
			Scans.render(preview,id)
		btn_add_main.text = "仅供查阅"
		btn_add_extra.text = "效果待接入"
		return
	btn_add_main.get_parent().visible = false
	insp_name.text = id
	if id in ["CB-01","CB-02","M2-52","G2-117"]:
		insp_name.text += "  "+str(Scans.terms[id]).split(" ")[0]
	insp_type_rarity.text = "PDF 图鉴 · 暂未开放对局"
	insp_effects.text = "点图放大  ·  识别词仅用于查找，卡文以原图为准。"
	preview.show()
	preview.texture = null
	if id == "M4-86": insp_effects.text = "《皇帝的新装》原始 PDF 的插画区域为白色。"
	Scans.render(preview,id)
	btn_add_main.text = "仅供查阅"
	btn_add_extra.text = "待核卡文"

func _contains_words(haystack: String) -> bool:
	for word: String in filter_search.split(" ",false):
		if not haystack.containsn(word):
			return false
	return true

func _matches_filter(card: CardData) -> bool:
	var pack := indexed[series.selected]
	var demo := not CardData.is_print_id(card.id)
	if demo != (pack == "EL-G1"):
		return false
	# MS 是各实卡系列共用的法力石。检索条件和元素过滤仍然生效。
	if filter_type != Enums.CardType.MANA_STONE:
		if pack == "扩展实卡":
			if card.id.get_slice("-", 0) in ["M1", "M8"]:
				return false
		elif pack not in ["", "EL-G1"] and card.id.get_slice("-", 0) != pack:
			return false
	if filter_element != -1 and card.primary_element != filter_element:
		return false
	if filter_type != -1 and card.card_type != filter_type:
		return false
	if threshold.selected == 9 and not card.variable_cost:
		return false
	if threshold.selected in range(1,9) and (card.variable_cost or mini(7,card.total_cost) != threshold.selected-1):
		return false
	return _contains_words(" ".join([card.id,card.card_name,"alpha" if "阿尔法" in card.card_name else "",card.effect_text,card.flavor_text," ".join(card.subtypes)]))

func _apply_card_button_style(btn: Button, elem: Enums.Element) -> void:
	var style := StyleBoxFlat.new()
	style.corner_radius_top_left = 6
	style.corner_radius_top_right = 6
	style.corner_radius_bottom_left = 6
	style.corner_radius_bottom_right = 6
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	
	match elem:
		Enums.Element.FIRE:
			style.bg_color = Color(0.24, 0.08, 0.08, 0.95)
			style.border_color = Color(0.95, 0.35, 0.25, 1.0)
		Enums.Element.WATER:
			style.bg_color = Color(0.08, 0.16, 0.26, 0.95)
			style.border_color = Color(0.25, 0.65, 0.95, 1.0)
		Enums.Element.WIND:
			style.bg_color = Color(0.08, 0.22, 0.14, 0.95)
			style.border_color = Color(0.35, 0.85, 0.45, 1.0)
		Enums.Element.EARTH:
			style.bg_color = Color(0.22, 0.18, 0.08, 0.95)
			style.border_color = Color(0.90, 0.75, 0.30, 1.0)
		Enums.Element.LIGHT:
			style.bg_color = Color(0.25, 0.25, 0.18, 0.95)
			style.border_color = Color(1.0, 0.95, 0.60, 1.0)
		Enums.Element.DARK:
			style.bg_color = Color(0.18, 0.08, 0.24, 0.95)
			style.border_color = Color(0.70, 0.35, 0.90, 1.0)
		_:
			style.bg_color = Color(0.14, 0.14, 0.14, 0.95)
			style.border_color = Color(0.60, 0.60, 0.60, 1.0)
	
	btn.add_theme_stylebox_override("normal", style)
	var highlighted := style.duplicate() as StyleBoxFlat
	highlighted.border_color = Color("ffdb93")
	highlighted.set_border_width_all(4)
	btn.add_theme_stylebox_override("hover", highlighted)
	btn.add_theme_stylebox_override("pressed", style)

func _inspect_card(card: CardData) -> void:
	preview.set_meta("scan","")
	inspected_card = card
	insp_name.text = card.card_name
	insp_type_rarity.text = "[%s] · [%s] · %s" % [
		card.rarity,
		_get_card_type_text(card.card_type),
		_get_element_name(card.primary_element)
	]
	insp_cost.text = "费用需求: " + _format_card_threshold(card)
	
	if card.card_type == Enums.CardType.BATTLE_SPIRIT or card.card_type == Enums.CardType.VEHICLE:
		insp_stats.visible = true
		insp_stats.text = "攻击  %d     防御  %d" % [card.attack_power, card.defense_power]
	else:
		insp_stats.visible = false
	
	insp_subtypes.text = "  ◆  ".join(card.subtypes)
	insp_effects.text = card.effect_text
	insp_flavor.text = card.flavor_text
	preview.visible = CardData.is_print_id(card.id)
	if preview.visible:
		preview.texture = CardDatabase.get_art_texture(card)
		if preview.texture == null and (card.art_source != "archive" or card.has_archive_art):
			Scans.render(preview, card.id)
		preview.tooltip_text = PrintDuel.support(card)
	insp_flavor.visible = not card.flavor_text.is_empty()
	insp_flavor.add_theme_color_override("font_color",Color("ebcd93"))
	insp_flavor.add_theme_font_size_override("font_size",20)
	
	# 根据卡类与动态外挂规则（银河空刃/魔幻城堡/花神）调整添加按钮状态
	_sync_inspector_add_buttons(card)

func _sync_inspector_add_buttons(card: CardData) -> void:
	if card == null:
		return
	var perm := DeckManager.card_zone_permission(card, main_deck_ids + extra_deck_ids)
	if bool(perm.can_main):
		btn_add_main.disabled = false
		btn_add_main.text = "➕ 加入主卡组"
	else:
		btn_add_main.disabled = true
		btn_add_main.text = "🚫 不可放主卡"
	if bool(perm.can_extra):
		btn_add_extra.disabled = false
		btn_add_extra.text = "➕ 加入额外卡组"
	else:
		btn_add_extra.disabled = true
		btn_add_extra.text = "🚫 不可放额外"
	if btn_add_side:
		btn_add_side.disabled = false

func _init_side_deck_ui() -> void:
	if side_deck_container == null and deck_tabs.get_tab_count() < 3:
		var side_tab := Control.new()
		side_tab.name = "备牌"
		deck_tabs.add_child(side_tab)
		var sc := ScrollContainer.new()
		sc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		sc.offset_left = 8.0
		sc.offset_top = 8.0
		sc.offset_right = -8.0
		sc.offset_bottom = -8.0
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		side_tab.add_child(sc)
		side_deck_container = VBoxContainer.new()
		side_deck_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		side_deck_container.add_theme_constant_override("separation", 4)
		sc.add_child(side_deck_container)
	if btn_add_side == null:
		btn_add_side = Button.new()
		btn_add_side.name = "BtnAddSide"
		btn_add_side.text = "➕ 加入备牌 (Side)"
		btn_add_side.custom_minimum_size = Vector2(0, 38)
		btn_add_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn_add_side.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn_add_side.pressed.connect(_on_add_to_side_pressed)
		btn_add_extra.get_parent().add_child(btn_add_side)

func _on_add_to_side_pressed() -> void:
	if inspected_card == null:
		return
	if side_deck_ids.size() >= DeckManager.MAX_SIDE_DECK_SIZE:
		_show_toast("⚠️ 备牌（Side）已达 %d 张上限！" % DeckManager.MAX_SIDE_DECK_SIZE)
		return
	var current_count: int = _copies(main_deck_ids, inspected_card) + _copies(extra_deck_ids, inspected_card) + _copies(side_deck_ids, inspected_card)
	var unlimited := inspected_card.unlimited_copies or inspected_card.effect_text.contains("放入超过3张")
	var max_allowed: int = 1 if inspected_card.is_deck_unique else (inspected_card.army_limit if inspected_card.army_limit > 0 else DeckManager.MAX_COPIES_PER_CARD)
	if not unlimited and current_count >= max_allowed:
		_show_toast("⚠️ 【%s】已达主+额外+备牌合计上限 (%d 张)！" % [inspected_card.card_name, max_allowed])
		return
	side_deck_ids.append(inspected_card.id)
	_refresh_deck_views()
	_show_toast("已加入备牌：%s (%d/%d)" % [inspected_card.card_name, side_deck_ids.size(), DeckManager.MAX_SIDE_DECK_SIZE])

func _format_card_threshold(card: CardData) -> String:
	if card.variable_cost: return "X"
	if card.total_cost <= 0:
		return "0 费"
	var parts: Array[String] = []
	var specific_total: int = 0
	for elem_key in card.element_cost:
		var elem: int = elem_key as int
		var count: int = card.element_cost[elem_key]
		specific_total += count
		parts.append("%d%s" % [count, _get_element_name(elem as Enums.Element)])
	var neutral: int = card.total_cost - specific_total
	if neutral > 0:
		parts.append("%d黑(任意)" % neutral)
	return "[" + " + ".join(parts) + " / 共需%d张]" % card.total_cost

func _get_card_type_text(type: Enums.CardType) -> String:
	match type:
		Enums.CardType.BATTLE_SPIRIT: return "战魂"
		Enums.CardType.VEHICLE: return "载具"
		Enums.CardType.SPELL: return "魔法"
		Enums.CardType.CONTINUOUS_SPELL: return "持续魔法"
		Enums.CardType.FORMATION: return "阵型"
		Enums.CardType.MANA_STONE: return "法力石"
	return "未知"

func _get_element_name(elem: Enums.Element) -> String:
	match elem:
		Enums.Element.FIRE: return "火(红)"
		Enums.Element.WATER: return "水(蓝)"
		Enums.Element.WIND: return "风(绿)"
		Enums.Element.EARTH: return "地(黄)"
		Enums.Element.LIGHT: return "光(白)"
		Enums.Element.DARK: return "暗(紫)"
		_: return "无(黑)"

func _copies(ids: Array[String],card: CardData) -> int:
	var n := 0
	for id: String in ids:
		var existing := CardDatabase.get_card(id)
		if existing and existing.card_name == card.card_name: n += 1
	return n

func _on_add_to_main_pressed() -> void:
	if inspected_card == null:
		return
	if main_deck_ids.size() >= DeckManager.MAX_MAIN_DECK_SIZE:
		_show_toast("⚠️ 主卡组已达 60 张上限！")
		return
	
	# 同名卡检查（白皮书 100.2：主+额外合并计数；908 卡组唯一；921 军团；放入超过3张）
	var current_count: int = _copies(main_deck_ids, inspected_card) + _copies(extra_deck_ids, inspected_card)
	var unlimited := inspected_card.unlimited_copies or inspected_card.effect_text.contains("放入超过3张")
	var max_allowed: int = 1 if inspected_card.is_deck_unique else (inspected_card.army_limit if inspected_card.army_limit > 0 else DeckManager.MAX_COPIES_PER_CARD)
	if not unlimited and current_count >= max_allowed:
		_show_toast("⚠️ 【%s】已达到主+额外合计携带限制 (%d 张)！" % [inspected_card.card_name, max_allowed])
		return
	
	main_deck_ids.append(inspected_card.id)
	_refresh_deck_views()

func _on_add_to_extra_pressed() -> void:
	if inspected_card == null:
		return
	if extra_deck_ids.size() >= DeckManager.MAX_EXTRA_DECK_SIZE:
		_show_toast("⚠️ 额外卡组已达 25 张上限！")
		return
	
	extra_deck_ids.append(inspected_card.id)
	_refresh_deck_views()

func _refresh_deck_views() -> void:
	if not deck_name_edit.has_focus() and deck_name_edit.text != current_deck_name:
		deck_name_edit.text = current_deck_name
	
	# 刷新主卡组列表
	for c in main_deck_container.get_children():
		c.queue_free()
	
	var main_counts: Dictionary = {}
	for id_val in main_deck_ids:
		main_counts[id_val] = main_counts.get(id_val, 0) + 1
	var main_keys: Array = main_counts.keys()
	main_keys.sort_custom(func(a: String, b: String) -> bool:
		var ca := CardDatabase.get_card(a)
		var cb := CardDatabase.get_card(b)
		if ca == null or cb == null:
			return a < b
		if ca.total_cost != cb.total_cost:
			return ca.total_cost < cb.total_cost
		if ca.card_type != cb.card_type:
			return int(ca.card_type) < int(cb.card_type)
		return a < b
	)
	for card_id in main_keys:
		var card: CardData = CardDatabase.get_card(card_id)
		if card != null:
			var row := _create_deck_card_row(card, main_counts[card_id], true)
			main_deck_container.add_child(row)
	
	# 刷新额外卡组列表
	for c in extra_deck_container.get_children():
		c.queue_free()
	
	var extra_counts: Dictionary = {}
	for id_val in extra_deck_ids:
		extra_counts[id_val] = extra_counts.get(id_val, 0) + 1
	var extra_keys: Array = extra_counts.keys()
	extra_keys.sort()
	for card_id in extra_keys:
		var card: CardData = CardDatabase.get_card(card_id)
		if card != null:
			var row := _create_deck_card_row(card, extra_counts[card_id], false)
			extra_deck_container.add_child(row)
	
	# 刷新备牌（Side Deck）列表
	if side_deck_container != null:
		for c in side_deck_container.get_children():
			c.queue_free()
		var side_counts: Dictionary = {}
		for id_val in side_deck_ids:
			side_counts[id_val] = side_counts.get(id_val, 0) + 1
		var side_keys: Array = side_counts.keys()
		side_keys.sort()
		for card_id in side_keys:
			var card: CardData = CardDatabase.get_card(card_id)
			if card != null:
				var row := _create_side_card_row(card, side_counts[card_id])
				side_deck_container.add_child(row)

	# 更新 Tab 标签计数
	deck_tabs.set_tab_title(0, "主卡组 (%d / 50-60)" % main_deck_ids.size())
	deck_tabs.set_tab_title(1, "额外 (%d / 0-25)" % extra_deck_ids.size())
	if deck_tabs.get_tab_count() >= 3:
		deck_tabs.set_tab_title(2, "备牌 (%d / 0-15)" % side_deck_ids.size())
	if inspected_card != null:
		_sync_inspector_add_buttons(inspected_card)
	
	# 校验合法性并更新徽章
	var val_report: Dictionary = DeckManager.validate_deck(main_deck_ids, extra_deck_ids, side_deck_ids)
	if val_report.is_legal:
		var side_txt := (" / 备牌 %d" % val_report.side_count) if int(val_report.side_count) > 0 else ""
		legality_badge.text = "卡组合法  (主卡 %d / 额外 %d%s)" % [val_report.main_count, val_report.extra_count, side_txt]
		legality_badge.set("theme_override_colors/font_color", UIThemeRef.get_palette().success)
	else:
		var first_err: String = val_report.errors[0] if not val_report.errors.is_empty() else "不合规"
		legality_badge.text = "%s  (主卡 %d)" % [first_err, val_report.main_count]
		legality_badge.set("theme_override_colors/font_color", UIThemeRef.get_palette().danger)
	if _deck_stats_label:
		var by_type: Dictionary = val_report.stats.get("by_type", {})
		var sp_cnt := int(by_type.get(Enums.CardType.BATTLE_SPIRIT, 0))
		var vh_cnt := int(by_type.get(Enums.CardType.VEHICLE, 0))
		var mg_cnt := int(by_type.get(Enums.CardType.SPELL, 0)) + int(by_type.get(Enums.CardType.CONTINUOUS_SPELL, 0))
		var avg_c := float(val_report.stats.get("avg_cost", 0.0))
		_deck_stats_label.text = "战魂 %d   ·   载具 %d   ·   魔法 %d   ·   均费 %.1f   ·   提示：拖拽/双击/右键快速增减" % [sp_cnt, vh_cnt, mg_cnt, avg_c]
	_update_mana_curve()

func _create_side_card_row(card: CardData, count: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.custom_minimum_size.y = 34
	var stripe := ColorRect.new()
	stripe.custom_minimum_size = Vector2(5, 28)
	stripe.color = _element_accent_color(card.primary_element)
	stripe.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(stripe)
	var name_btn := Button.new()
	name_btn.text = "%s  %s" % [card.id, card.card_name]
	name_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_btn.theme_type_variation = "Ghost"
	name_btn.pressed.connect(func(): _inspect_card(card))
	row.add_child(name_btn)
	var btn_minus := Button.new()
	btn_minus.text = "-"
	btn_minus.custom_minimum_size = Vector2(30, 30)
	btn_minus.pressed.connect(func():
		var i := side_deck_ids.find(card.id)
		if i >= 0:
			side_deck_ids.remove_at(i)
			_refresh_deck_views()
	)
	var cnt_lbl := Label.new()
	cnt_lbl.text = "x%d" % count
	cnt_lbl.custom_minimum_size = Vector2(28, 0)
	cnt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var btn_plus := Button.new()
	btn_plus.text = "+"
	btn_plus.custom_minimum_size = Vector2(30, 30)
	btn_plus.pressed.connect(func():
		inspected_card = card
		_on_add_to_side_pressed()
	)
	row.add_child(btn_minus)
	row.add_child(cnt_lbl)
	row.add_child(btn_plus)
	return row

func _create_deck_card_row(card: CardData, count: int, is_main: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.custom_minimum_size.y = 34
	# 属性色竖条
	var stripe := ColorRect.new()
	stripe.custom_minimum_size = Vector2(5, 28)
	stripe.color = _element_accent_color(card.primary_element)
	stripe.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(stripe)
	# 费用圆标
	var cost_lbl := Label.new()
	cost_lbl.text = "X" if card.variable_cost else str(card.total_cost)
	cost_lbl.custom_minimum_size = Vector2(26, 26)
	cost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cost_lbl.add_theme_font_size_override("font_size", 14)
	cost_lbl.add_theme_color_override("font_color", UIThemeRef.get_palette().accent_bright)
	row.add_child(cost_lbl)
	# 卡名与费用
	var lbl := Label.new()
	lbl.text = "%s  %s" % [card.card_name, card.rarity]
	lbl.clip_text = true
	lbl.tooltip_text = card.id + " " + card.card_name + "  " + _format_card_threshold(card) + "  (右键或拖出减1)"
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.mouse_filter = Control.MOUSE_FILTER_STOP
	lbl.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	lbl.gui_input.connect(_on_deck_row_input.bind(card, is_main))
	row.add_child(lbl)
	
	# 减少按钮
	var btn_minus := Button.new()
	btn_minus.text = " - "
	btn_minus.custom_minimum_size = Vector2(36, 32)
	btn_minus.pressed.connect(func():
		_modify_card_count(card.id, -1, is_main)
	)
	row.add_child(btn_minus)
	
	# 数量标签
	var count_lbl := Label.new()
	count_lbl.text = " x%d " % count
	count_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	row.add_child(count_lbl)
	
	# 增加按钮
	var btn_plus := Button.new()
	btn_plus.text = " + "
	btn_plus.custom_minimum_size = Vector2(36, 32)
	btn_plus.pressed.connect(func():
		_modify_card_count(card.id, 1, is_main)
	)
	row.add_child(btn_plus)
	
	# 删除整项按钮
	var btn_del := Button.new()
	btn_del.text = " ✕ "
	btn_del.custom_minimum_size = Vector2(36, 32)
	btn_del.pressed.connect(func():
		_remove_all_card(card.id, is_main)
	)
	row.add_child(btn_del)
	
	return row

func _modify_card_count(card_id: String, delta: int, is_main: bool) -> void:
	var target_list: Array[String] = main_deck_ids if is_main else extra_deck_ids
	if delta > 0:
		var max_allowed: int = 3
		var c_card: CardData = CardDatabase.get_card(card_id)
		if c_card != null and c_card.is_deck_unique:
			max_allowed = 1
		if is_main and target_list.size() >= DeckManager.MAX_MAIN_DECK_SIZE:
			_show_toast("⚠️ 主卡组已达到 60 张上限！")
			return
		if not is_main and target_list.size() >= DeckManager.MAX_EXTRA_DECK_SIZE:
			_show_toast("额外卡组已达到 25 张上限！")
			return
		if c_card == null: return
		if c_card.army_limit > 0: max_allowed = c_card.army_limit
		if not c_card.unlimited_copies and not c_card.effect_text.contains("放入超过3张") and _copies(main_deck_ids,c_card) + _copies(extra_deck_ids,c_card) >= max_allowed:
			_show_toast("⚠️ 已达到单卡携带上限 (%d 张)！" % max_allowed)
			return
		target_list.append(card_id)
	else:
		target_list.erase(card_id)
	_refresh_deck_views()

func _remove_all_card(card_id: String, is_main: bool) -> void:
	var target_list: Array[String] = main_deck_ids if is_main else extra_deck_ids
	while target_list.has(card_id):
		target_list.erase(card_id)
	_refresh_deck_views()

func _on_preset_selected(index: int) -> void:
	if index <= 0: return
	var label := preset_options.get_item_text(index)
	if label.begins_with(_preset_saved_prefix):
		var s_name := label.trim_prefix(_preset_saved_prefix)
		var data: Dictionary = DeckManager.load_deck_from_file(s_name)
		if data.success:
			_show_saved_deck(data)
			_show_toast("📂 已加载卡组: 【%s】" % current_deck_name)
		else:
			_show_toast("❌ 读取卡组失败: " + str(data.get("error", "")))
		return
	load_preset_deck(label)
	var first := CardDatabase.get_card(main_deck_ids[0]) if not main_deck_ids.is_empty() else null
	if first:
		_inspect_card(first)
	filter_search = ""
	threshold.select(0)
	filter_type = -1
	filter_element = -1
	for bar in [element_filter_bar,type_filter_bar]:
		for button: Button in bar.get_children():
			button.modulate = Color.WHITE
			button.theme_type_variation = ""
	search_edit.clear()
	if first:
		var group := first.id.get_slice("-", 0) if CardData.is_print_id(first.id) else "EL-G1"
		series.select(maxi(0, indexed.find(group)))
	_refresh_catalog()

func load_preset_deck(preset_name: String) -> void:
	var presets: Dictionary = DeckManager.get_preset_decks()
	if presets.has(preset_name):
		current_deck_name = preset_name
		main_deck_ids.clear()
		for id_v in presets[preset_name].main:
			main_deck_ids.append(str(id_v))
		extra_deck_ids.clear()
		for id_v in presets[preset_name].extra:
			extra_deck_ids.append(str(id_v))
		side_deck_ids.clear()
		_refresh_deck_views()


func _on_new_deck_pressed() -> void:
	var suggested := DeckManager.next_available_deck_name("我的卡组")
	if OS.has_feature("web"):
		_open_web_input("new_deck", "新建空白卡组 · 输入卡组名称", suggested)
	else:
		_open_name_dialog("新建空白卡组", "输入新卡组名称（将清空当前编辑区）：", suggested, func(name_val: String) -> void:
			_create_blank_deck_named(name_val)
		)

func _create_blank_deck_named(raw_name: String) -> void:
	var clean := raw_name.strip_edges()
	if clean.is_empty():
		clean = DeckManager.next_available_deck_name("我的卡组")
	current_deck_name = clean
	deck_name_edit.text = current_deck_name
	main_deck_ids.clear()
	extra_deck_ids.clear()
	side_deck_ids.clear()
	preset_options.select(0)
	_refresh_deck_views()
	_show_toast("已创建空白新卡组【%s】，请从左侧选牌加入后点击保存" % current_deck_name)

func _on_rename_pressed() -> void:
	if OS.has_feature("web"):
		_open_web_input("deck_name", "重命名当前卡组", current_deck_name)
	else:
		_open_name_dialog("重命名当前卡组", "输入新的卡组名称：", current_deck_name, func(name_val: String) -> void:
			_apply_rename_current_deck(name_val)
		)

func _apply_rename_current_deck(raw_name: String) -> void:
	var clean := raw_name.strip_edges()
	if clean.is_empty():
		_show_toast("卡组名称不能为空")
		deck_name_edit.text = current_deck_name
		return
	if DeckManager._safe_deck_name(clean).begins_with("__"):
		_show_toast("卡组名不能以双下划线开头")
		deck_name_edit.text = current_deck_name
		return
	var old_name := current_deck_name.strip_edges()
	var old_safe := DeckManager._safe_deck_name(old_name)
	var was_saved := (not old_name.is_empty()) and DeckManager.list_saved_decks().has(old_safe)
	current_deck_name = clean
	deck_name_edit.text = current_deck_name
	if was_saved and old_safe != DeckManager._safe_deck_name(clean):
		if DeckManager.rename_deck_file(old_name, clean):
			GameSettingsRef.set_val("active_deck_name", clean)
			_init_preset_dropdown()
			_show_toast("已将卡组重命名为【%s】" % clean)
			return
	_sync_preset_dropdown_selection()
	_show_toast("卡组名称已更新为【%s】（点击保存可存入我的卡组）" % clean)

func _apply_rename_saved_deck(old_key: String, raw_new: String) -> void:
	var clean := raw_new.strip_edges()
	if clean.is_empty():
		_show_toast("卡组名称不能为空")
		return
	if DeckManager.rename_deck_file(old_key, clean):
		var active := str(GameSettingsRef.get_val("active_deck_name", ""))
		if not active.is_empty() and DeckManager._safe_deck_name(active) == DeckManager._safe_deck_name(old_key):
			GameSettingsRef.set_val("active_deck_name", clean)
		if DeckManager._safe_deck_name(current_deck_name) == DeckManager._safe_deck_name(old_key):
			current_deck_name = clean
			deck_name_edit.text = clean
		_init_preset_dropdown()
		_show_toast("已重命名为【%s】" % clean)
		if _saved_dialog and is_instance_valid(_saved_dialog):
			_on_load_pressed()
	else:
		_show_toast("重命名失败")

func _open_name_dialog(title_txt: String, prompt_txt: String, initial_val: String, on_confirm: Callable) -> void:
	if _name_dialog and is_instance_valid(_name_dialog):
		_name_dialog.queue_free()
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.02, 0.04, 0.07, 0.72)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.z_index = 65
	add_child(backdrop)
	_name_dialog = backdrop

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.add_child(center)

	var panel := PanelContainer.new()
	panel.theme_type_variation = "CardPanel"
	panel.custom_minimum_size = Vector2(440, 190)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	var tl := Label.new()
	tl.text = title_txt
	tl.add_theme_font_size_override("font_size", 20)
	tl.add_theme_color_override("font_color", UIThemeRef.get_palette().accent_bright)
	vb.add_child(tl)

	var pl := Label.new()
	pl.text = prompt_txt
	pl.add_theme_font_size_override("font_size", 14)
	pl.add_theme_color_override("font_color", UIThemeRef.get_palette().text_muted)
	vb.add_child(pl)

	var le := LineEdit.new()
	le.text = initial_val
	le.placeholder_text = "请输入卡组名称..."
	le.custom_minimum_size.y = 40
	vb.add_child(le)

	var brow := HBoxContainer.new()
	brow.alignment = BoxContainer.ALIGNMENT_END
	brow.add_theme_constant_override("separation", 10)
	vb.add_child(brow)

	var b_cancel := Button.new()
	b_cancel.text = "取消"
	b_cancel.theme_type_variation = "Ghost"
	b_cancel.custom_minimum_size = Vector2(88, 38)
	b_cancel.pressed.connect(func() -> void: backdrop.queue_free())
	brow.add_child(b_cancel)

	var confirm_fn := func() -> void:
		var v := le.text
		backdrop.queue_free()
		on_confirm.call(v)

	var b_ok := Button.new()
	b_ok.text = "确定"
	b_ok.theme_type_variation = "Primary"
	b_ok.custom_minimum_size = Vector2(96, 38)
	b_ok.pressed.connect(confirm_fn)
	brow.add_child(b_ok)
	le.text_submitted.connect(func(_t: String) -> void: confirm_fn.call())
	le.grab_focus()
	le.select_all()

func _on_save_pressed() -> void:
	var typed := deck_name_edit.text.strip_edges()
	if DeckManager._safe_deck_name(typed if not typed.is_empty() else current_deck_name).begins_with("__"):
		_show_toast("卡组名不能以双下划线开头")
		return
	if not typed.is_empty():
		current_deck_name = typed
	elif current_deck_name.strip_edges().is_empty():
		current_deck_name = DeckManager.next_available_deck_name("我的卡组")
	deck_name_edit.text = current_deck_name
	var existed := DeckManager.list_saved_decks().has(DeckManager._safe_deck_name(current_deck_name))
	var ok: bool = DeckManager.save_deck_to_file(current_deck_name, main_deck_ids, extra_deck_ids, side_deck_ids)
	if ok:
		GameSettingsRef.set_val("active_deck_name", current_deck_name)
		_init_preset_dropdown()
		_show_toast(("已覆盖保存【%s】(%d+%d张)" if existed else "已新建保存【%s】(%d+%d张)") % [current_deck_name, main_deck_ids.size(), extra_deck_ids.size()])
	else:
		_show_toast("卡组保存失败")

func _on_load_pressed() -> void:
	if _saved_dialog and is_instance_valid(_saved_dialog):
		_saved_dialog.queue_free()
	var details_list: Array[Dictionary] = DeckManager.list_saved_decks_detailed()
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.02, 0.04, 0.07, 0.76)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.z_index = 55
	add_child(backdrop)
	_saved_dialog = backdrop

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.add_child(center)

	var panel := PanelContainer.new()
	panel.theme_type_variation = "CardPanel"
	panel.custom_minimum_size = Vector2(720, 520)
	center.add_child(panel)

	backdrop.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			if not panel.get_global_rect().has_point(ev.global_position):
				backdrop.queue_free()
	)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)

	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = "卡 组 管 理   ·   已保存 %d 套" % details_list.size()
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", UIThemeRef.get_palette().accent_bright)
	var save_cur_btn := Button.new()
	save_cur_btn.text = "保存当前"
	save_cur_btn.theme_type_variation = "Primary"
	save_cur_btn.custom_minimum_size = Vector2(96, 38)
	save_cur_btn.pressed.connect(func() -> void:
		_on_save_pressed()
		_on_load_pressed()
	)
	var close_btn := Button.new()
	close_btn.text = "关闭"
	close_btn.theme_type_variation = "Ghost"
	close_btn.custom_minimum_size = Vector2(76, 38)
	close_btn.pressed.connect(func() -> void: backdrop.queue_free())
	header.add_child(title)
	header.add_child(save_cur_btn)
	header.add_child(close_btn)
	vbox.add_child(header)
	vbox.add_child(HSeparator.new())

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(sc)
	var list_box := VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation", 10)
	sc.add_child(list_box)

	if details_list.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "暂无本地已保存卡组。编辑卡组名后点击【保存】即可存入此处。"
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.add_theme_color_override("font_color", UIThemeRef.get_palette().text_muted)
		list_box.add_child(empty_lbl)
	else:
		for item: Dictionary in details_list:
			var s_name: String = str(item.file_key)
			var d_name: String = str(item.name)
			var card_row := PanelContainer.new()
			list_box.add_child(card_row)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			card_row.add_child(row)

			var info_col := VBoxContainer.new()
			info_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(info_col)

			var name_lbl := Label.new()
			name_lbl.text = d_name
			name_lbl.add_theme_font_size_override("font_size", 18)
			name_lbl.add_theme_color_override("font_color", UIThemeRef.get_palette().accent_bright if d_name == current_deck_name else UIThemeRef.get_palette().text)
			info_col.add_child(name_lbl)

			var meta_lbl := Label.new()
			var status_txt := "合法" if bool(item.is_legal) else "待补全"
			var time_txt := ("  ·  " + str(item.saved_at)) if not str(item.saved_at).is_empty() else ""
			meta_lbl.text = "%s  ·  主卡 %d / 额外 %d%s" % [status_txt, int(item.main_count), int(item.extra_count), time_txt]
			meta_lbl.add_theme_font_size_override("font_size", 13)
			meta_lbl.add_theme_color_override("font_color", UIThemeRef.get_palette().success if bool(item.is_legal) else UIThemeRef.get_palette().text_muted)
			info_col.add_child(meta_lbl)

			var b_load := Button.new()
			b_load.text = "加载"
			b_load.theme_type_variation = "Primary"
			b_load.custom_minimum_size = Vector2(72, 36)
			b_load.pressed.connect(func() -> void:
				var d: Dictionary = DeckManager.load_deck_from_file(s_name)
				if d.success:
					_show_saved_deck(d)
					backdrop.queue_free()
					_show_toast("已加载卡组：【%s】" % current_deck_name)
			)
			var b_ren := Button.new()
			b_ren.text = "改名"
			b_ren.custom_minimum_size = Vector2(68, 36)
			b_ren.pressed.connect(func() -> void:
				if OS.has_feature("web"):
					_open_web_input("rename_saved", "重命名卡组【%s】" % d_name, d_name, s_name)
				else:
					_open_name_dialog("重命名卡组", "为【%s】输入新名称：" % d_name, d_name, func(nv: String) -> void:
						_apply_rename_saved_deck(s_name, nv)
					)
			)
			var b_copy := Button.new()
			b_copy.text = "复制码"
			b_copy.custom_minimum_size = Vector2(78, 36)
			b_copy.pressed.connect(func() -> void:
				var d: Dictionary = DeckManager.load_deck_from_file(s_name)
				if d.success:
					DisplayServer.clipboard_set(DeckManager.export_deck_to_code(d.deck_name, d.main, d.extra, d.get("side", [])))
					_show_toast("已复制【%s】的卡组代码" % d.deck_name)
			)
			var b_del := Button.new()
			b_del.text = "删除"
			b_del.theme_type_variation = "Danger"
			b_del.custom_minimum_size = Vector2(68, 36)
			b_del.pressed.connect(func() -> void:
				DeckManager.delete_deck_file(s_name)
				_init_preset_dropdown()
				_show_toast("已删除卡组【%s】" % d_name)
				_on_load_pressed()
			)
			row.add_child(b_load)
			row.add_child(b_ren)
			row.add_child(b_copy)
			row.add_child(b_del)

func _on_export_code_pressed() -> void:
	var code: String = DeckManager.export_deck_to_code(current_deck_name, main_deck_ids, extra_deck_ids, side_deck_ids)
	DisplayServer.clipboard_set(code)
	_show_toast("📋 卡组代码已复制到剪贴板！可直接发送给好友分享")

func _on_import_code_pressed() -> void:
	import_dialog.visible = true
	import_text_edit.text = DisplayServer.clipboard_get()

func _on_confirm_import_pressed() -> void:
	var code_input: String = import_text_edit.text.strip_edges()
	var res: Dictionary = DeckManager.import_deck_from_code(code_input)
	if res.success:
		current_deck_name = res.deck_name
		main_deck_ids.clear()
		for id_v in res.main: main_deck_ids.append(str(id_v))
		extra_deck_ids.clear()
		for id_v in res.extra: extra_deck_ids.append(str(id_v))
		side_deck_ids.clear()
		for id_v in res.get("side", []): side_deck_ids.append(str(id_v))
		import_dialog.visible = false
		_refresh_deck_views()
		_show_toast("🎉 成功导入卡组: 【%s】" % current_deck_name)
	else:
		_show_toast("❌ 导入失败: " + res.get("error", "格式错误"))

func _on_back_to_arena_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/Home.tscn")

func _on_start_duel_pressed() -> void:
	var val: Dictionary = DeckManager.validate_deck(main_deck_ids, extra_deck_ids, side_deck_ids)
	if not val.is_legal:
		_show_toast("⚠️ 当前卡组不符合 TCG 规则，无法开始对决！\n" + val.errors[0])
		return
	
	# 直接开战只写临时清单，不覆盖已保存的出战卡组。
	if not DeckManager.save_deck_to_file("__active_duel_deck__", main_deck_ids, extra_deck_ids, side_deck_ids):
		_show_toast("出战卡组保存失败")
		return
	get_tree().set_meta("auto_rival",true)
	get_tree().change_scene_to_file("res://scenes/DuelArena.tscn")

func _show_toast(msg: String) -> void:
	toast_label.text = msg
	toast_label.visible = true
	toast_label.modulate.a = 1.0
	var tween := create_tween()
	tween.tween_interval(2.5)
	tween.tween_property(toast_label, "modulate:a", 0.0, 0.4)
	tween.tween_callback(func(): toast_label.visible = false)

func _element_accent_color(elem: Enums.Element) -> Color:
	match elem:
		Enums.Element.FIRE: return Color("f05a42")
		Enums.Element.WATER: return Color("47a8f5")
		Enums.Element.WIND: return Color("54d685")
		Enums.Element.EARTH: return Color("e8bd4c")
		Enums.Element.LIGHT: return Color("fff09e")
		Enums.Element.DARK: return Color("b86ef5")
		_: return Color("96a3ad")

func _build_mana_curve_widget() -> void:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.y = 66
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 6)
	panel.add_child(hbox)
	_curve_bars.clear()
	_curve_counts.clear()
	var labels := ["0", "1", "2", "3", "4", "5", "6+"]
	for i in labels.size():
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 2)
		hbox.add_child(col)
		var cnt := Label.new()
		cnt.text = "0"
		cnt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cnt.add_theme_font_size_override("font_size", 11)
		cnt.add_theme_color_override("font_color", UIThemeRef.get_palette().accent_bright)
		col.add_child(cnt)
		var bar := ProgressBar.new()
		bar.fill_mode = ProgressBar.FILL_BOTTOM_TO_TOP
		bar.show_percentage = false
		bar.min_value = 0
		bar.max_value = 15
		bar.value = 0
		bar.custom_minimum_size = Vector2(0, 22)
		bar.size_flags_vertical = Control.SIZE_EXPAND_FILL
		col.add_child(bar)
		var tag := Label.new()
		tag.text = labels[i]
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.add_theme_font_size_override("font_size", 11)
		tag.add_theme_color_override("font_color", UIThemeRef.get_palette().text_muted)
		col.add_child(tag)
		_curve_bars.append(bar)
		_curve_counts.append(cnt)
	$MainLayout/MiddleCol/DeckHeader.add_child(panel)

func _update_mana_curve() -> void:
	if _curve_bars.size() != 7:
		return
	var buckets := [0, 0, 0, 0, 0, 0, 0]
	var max_b := 6
	for cid: String in main_deck_ids:
		var c := CardDatabase.get_card(cid)
		if c == null:
			continue
		var idx := clampi(c.total_cost, 0, 6)
		buckets[idx] += 1
		if buckets[idx] > max_b:
			max_b = buckets[idx]
	for i in 7:
		_curve_bars[i].max_value = max_b
		_curve_bars[i].value = buckets[i]
		_curve_counts[i].text = str(buckets[i])

func _build_drag_drop_widgets() -> void:
	_drag_ghost = PanelContainer.new()
	_drag_ghost.visible = false
	_drag_ghost.z_index = 90
	_drag_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drag_ghost.custom_minimum_size = Vector2(118, 166)
	var gbox := VBoxContainer.new()
	gbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gbox.add_theme_constant_override("separation", 4)
	_drag_ghost.add_child(gbox)
	var gimg := TextureRect.new()
	gimg.name = "GhostArt"
	gimg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gimg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	gimg.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gimg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gbox.add_child(gimg)
	var glbl := Label.new()
	glbl.name = "GhostLabel"
	glbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	glbl.clip_text = true
	glbl.add_theme_font_size_override("font_size", 12)
	glbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gbox.add_child(glbl)
	add_child(_drag_ghost)

	_drop_hint_overlay = PanelContainer.new()
	_drop_hint_overlay.visible = false
	_drop_hint_overlay.z_index = 40
	_drop_hint_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hsb := StyleBoxFlat.new()
	hsb.bg_color = Color(0.10, 0.36, 0.24, 0.34)
	hsb.border_color = Color("5ef0a0")
	hsb.set_border_width_all(3)
	hsb.set_corner_radius_all(12)
	_drop_hint_overlay.add_theme_stylebox_override("panel", hsb)
	_drop_hint_label = Label.new()
	_drop_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_drop_hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_drop_hint_label.add_theme_font_size_override("font_size", 22)
	_drop_hint_label.add_theme_color_override("font_color", Color("baffd7"))
	_drop_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drop_hint_overlay.add_child(_drop_hint_label)
	add_child(_drop_hint_overlay)

func _is_extra_card(card: CardData) -> bool:
	if card == null:
		return false
	var perm := DeckManager.card_zone_permission(card, main_deck_ids + extra_deck_ids)
	return bool(perm.can_extra) and not bool(perm.can_main)

func _quick_add_card(card: CardData) -> void:
	if card == null:
		return
	_inspect_card(card)
	if _is_extra_card(card):
		var before := extra_deck_ids.size()
		_on_add_to_extra_pressed()
		if extra_deck_ids.size() > before:
			_show_toast("已加入额外卡组：%s" % card.card_name)
	else:
		if main_deck_ids.size() >= DeckManager.MAX_MAIN_DECK_SIZE:
			_show_toast("主卡组已达 60 张上限")
			return
		var unlimited := card.unlimited_copies or card.effect_text.contains("放入超过3张")
		var max_allowed := 1 if card.is_deck_unique else (card.army_limit if card.army_limit > 0 else DeckManager.MAX_COPIES_PER_CARD)
		var total_copies := _copies(main_deck_ids, card) + _copies(extra_deck_ids, card)
		if not unlimited and total_copies >= max_allowed:
			_show_toast("【%s】已达主+额外携带上限 (%d 张)" % [card.card_name, max_allowed])
			return
		main_deck_ids.append(card.id)
		_refresh_deck_views()
		_show_toast("已加入主卡组：%s (%d%s)" % [card.card_name, total_copies + 1, "" if unlimited else "/%d" % max_allowed])

func _on_catalog_card_input(event: InputEvent, card: CardData) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			_quick_add_card(card)
			return
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			if event.double_click:
				_quick_add_card(card)
				return
			_drag_card = card
			_drag_from_deck = false
			_drag_origin = get_global_mouse_position()
			_drag_active = false
	elif event is InputEventScreenTouch and event.pressed:
		_drag_card = card
		_drag_from_deck = false
		_drag_origin = event.position
		_drag_active = false

func _on_deck_row_input(event: InputEvent, card: CardData, is_main: bool) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			_modify_card_count(card.id, -1, is_main)
			_show_toast("已移除 1 张：%s" % card.card_name)
			return
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_inspect_card(card)
			_drag_card = card
			_drag_from_deck = true
			_drag_from_main = is_main
			_drag_origin = get_global_mouse_position()
			_drag_active = false
	elif event is InputEventScreenTouch and event.pressed:
		_inspect_card(card)
		_drag_card = card
		_drag_from_deck = true
		_drag_from_main = is_main
		_drag_origin = event.position
		_drag_active = false

func _start_visual_drag(pos: Vector2) -> void:
	if _drag_card == null or _drag_ghost == null:
		return
	_drag_active = true
	var gimg := _drag_ghost.find_child("GhostArt", true, false) as TextureRect
	var glbl := _drag_ghost.find_child("GhostLabel", true, false) as Label
	if gimg:
		var g_tex := CardDatabase.get_art_texture(_drag_card)
		if g_tex != null:
			gimg.texture = g_tex
		else:
			gimg.texture = null
			Scans.render(gimg, _drag_card.id, true)
	if glbl:
		glbl.text = ("移出：" if _drag_from_deck else "加入：") + _drag_card.card_name
	_drag_ghost.visible = true
	_drag_ghost.position = pos - _drag_ghost.size * 0.5
	if _drop_hint_overlay and not _drag_from_deck and $MainLayout/MiddleCol.visible:
		var mid_rect: Rect2 = $MainLayout/MiddleCol.get_global_rect()
		_drop_hint_overlay.position = mid_rect.position
		_drop_hint_overlay.size = mid_rect.size
		_drop_hint_label.text = "松手加入额外卡组" if _is_extra_card(_drag_card) else "松手加入主卡组"
		_drop_hint_overlay.visible = true

func _finish_visual_drag(pos: Vector2) -> void:
	var card := _drag_card
	var was_active := _drag_active
	var from_deck := _drag_from_deck
	var from_main := _drag_from_main
	_drag_card = null
	_drag_active = false
	if _drag_ghost:
		_drag_ghost.visible = false
	if _drop_hint_overlay:
		_drop_hint_overlay.visible = false
	if not was_active or card == null:
		return
	var mid_rect: Rect2 = $MainLayout/MiddleCol.get_global_rect()
	if from_deck:
		if not mid_rect.has_point(pos):
			_modify_card_count(card.id, -1, from_main)
			_show_toast("已拖出移走 1 张：%s" % card.card_name)
	else:
		if $MainLayout/MiddleCol.visible and mid_rect.has_point(pos):
			_quick_add_card(card)

func _input(event: InputEvent) -> void:
	if _drag_card == null:
		return
	if event is InputEventMouseMotion:
		var mpos := get_global_mouse_position()
		if not _drag_active:
			var delta: Vector2 = mpos - _drag_origin
			if delta.length() >= 14.0:
				_start_visual_drag(mpos)
		if _drag_active and _drag_ghost:
			_drag_ghost.position = mpos - _drag_ghost.size * 0.5
	elif event is InputEventScreenDrag:
		if not _drag_active:
			var delta: Vector2 = event.position - _drag_origin
			# 移动端优先保留上下滚动，横向拖动（dx > dy * 1.15）才触发拖拽入组/移出
			if delta.length() >= 22.0 and absf(delta.x) > absf(delta.y) * 1.15:
				_start_visual_drag(event.position)
			elif absf(delta.y) > 26.0:
				_drag_card = null
		if _drag_active and _drag_ghost:
			_drag_ghost.position = event.position - _drag_ghost.size * 0.5
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_finish_visual_drag(get_global_mouse_position())
	elif event is InputEventScreenTouch and not event.pressed:
		_finish_visual_drag(event.position)
