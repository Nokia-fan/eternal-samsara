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
const Workspace := preload("res://scenes/DeckWorkspace.gd")
const Choices := preload("res://scenes/TouchChoices.gd")
const SafeFrame := preload("res://scenes/SafeFrame.gd")
const Illustration := preload("res://scenes/Illustration.gd")
const ShowPrint := preload("res://scenes/PrintShowcase.gd")
const Index := preload("res://scenes/PrintIndex.gd")
const LocalPrintQueue := preload("res://scenes/LocalPrintQueue.gd")

# 行内保留同一张卡的聚焦和操作状态，仅根据可用宽度调整文字与计数位置。
class DeckLine extends HBoxContainer:
	var stripe := ColorRect.new()
	var cost := Label.new()
	var number := Label.new()
	var title: Button
	var card_title: String
	var code: String

	func fit_content(compact: bool, short: bool, height: int) -> void:
		stripe.custom_minimum_size = Vector2(5, height - 12)
		cost.visible = not short
		number.visible = not short
		title.text = card_title + ("\n" if compact else "    ") + code
		if short:
			title.text += "\n门槛 %s   %s" % [cost.text, number.text]
		title.add_theme_font_size_override("font_size", 24 if short else 22)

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
var _safe := SafeFrame.new()
var _backdrop: TextureRect
var _emblem: TextureRect
var _details_scroll := ScrollContainer.new()
var _inspection := BoxContainer.new()
var _mode_switch := Button.new()
var _reader := Button.new()
var _source_id := ""
var _prior_series := 0
var _words := PackedStringArray()
var _dim_import := ColorRect.new()
var _zoom_layer: ColorRect
var _toast_tween: Tween
var _compact_filters := HBoxContainer.new()
var _advanced_filters := HBoxContainer.new()
var _filter_toggle := Button.new()
var _rename_action: Button
var _pickers: Dictionary = {}
var _catalog_buttons: Dictionary = {}
var _loaded_tiles: Dictionary = {}
var _local_prints := LocalPrintQueue.new()
var _laid_out_count := 0
var _scan_terms: Dictionary = {}
var _deck_terms: Dictionary = {}
var _selected_button: Button
var _drag_touch := -1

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
var _preset_saved_prefix := "★ "
var _search_debounce: Timer = null
var _result_bar: HBoxContainer = null
var _result_label: Label = null
var _btn_clear_search: Button = null
var _btn_try_archive: Button = null
var _deck_stats_label: Label = null
var _legal_main_count := -1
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
	Index.setup()
	var toolbar := HBoxContainer.new()
	toolbar.add_theme_constant_override("separation", 8)
	search_edit.custom_minimum_size.y = 48
	search_edit.get_parent().add_child(toolbar)
	search_edit.get_parent().move_child(toolbar,1)
	series.add_item("可构筑 · 全部")
	indexed.append("")
	series.add_item("全部图鉴")
	indexed.append("*")
	series.add_item("三国 DIY · 可构筑")
	indexed.append(CardDatabase.DIY_SERIES)
	for s_code: String in PLAYABLE_SERIES_ORDER:
		series.add_item(s_code + " · 可构筑")
		indexed.append(s_code)
	for pack: String in Scans.packs:
		if pack != "无编号专属" and not indexed.has(pack):
			series.add_item(pack+" · 图鉴")
			indexed.append(pack)
	for ext_series: String in CardDatabase.get_catalog_series():
		if ext_series not in ["EL-G1", "无编号专属"] and not indexed.has(ext_series):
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
	_filter_toggle.name = "MoreFilters"
	_filter_toggle.toggle_mode = true
	_filter_toggle.toggled.connect(func(_on: bool) -> void: _show_filter_rows())
	Workspace.button_style(_filter_toggle)
	toolbar.add_child(_filter_toggle)
	_advanced_filters.add_theme_constant_override("separation", 10)
	search_edit.get_parent().add_child(_advanced_filters)
	search_edit.get_parent().move_child(_advanced_filters, 2)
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
		_filter_toggle.set_pressed_no_signal(false)
		_style_filter(element_filter_bar, 0)
		_style_filter(type_filter_bar, 0)
		_refresh_catalog()
	)
	toolbar.add_child(reset)
	toolbar.add_child(amount)
	amount.hide()
	_init_compact_filters()
	Workspace.button_style(reset)
	search_edit.custom_minimum_size.y = Workspace.row_height()
	search_edit.add_theme_font_size_override("font_size", 23)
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
	Workspace.button_style(_load_more_btn)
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
	_result_label.add_theme_font_size_override("font_size", 20)
	_result_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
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
	result_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	for button: Button in [_btn_try_archive, _btn_clear_search]:
		Workspace.button_style(button, 20)

	# 搜索防抖计时器
	_search_debounce = Timer.new()
	_search_debounce.one_shot = true
	_search_debounce.wait_time = 0.18
	_search_debounce.timeout.connect(func() -> void:
		_refresh_catalog()
	)
	add_child(_search_debounce)

func _exit_tree() -> void:
	_local_prints.close()

func _ready() -> void:
	preload("res://scenes/WebTouchCancel.gd").install(self)
	Workspace.measure(get_viewport())
	GameSettingsRef.load_settings()
	UIThemeRef.apply_to(self)
	var bus := get_node_or_null("/root/EventBus")
	if bus and bus.has_signal("theme_changed"):
		bus.theme_changed.connect(func(tid: String) -> void:
			UIThemeRef.apply_to(self, tid)
			Illustration.show_on(_backdrop, UIThemeRef.workspace_art(tid))
			Illustration.show_on(_emblem, "crests/" + tid)
			_apply_workspace_colors()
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
	_deck_stats_label.add_theme_font_size_override("font_size", 20)
	_deck_stats_label.add_theme_color_override("font_color", UIThemeRef.get_palette().text_muted)
	$MainLayout/MiddleCol/DeckHeader.add_child(_deck_stats_label)
	_build_mana_curve_widget()
	_build_drag_drop_widgets()
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.custom_minimum_size.y = 372
	preview.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	preview.focus_mode = FOCUS_ALL
	preview.accessibility_name = "放大卡面"
	preview.gui_input.connect(_on_preview_input)
	insp_name.get_parent().add_child(preview)
	insp_name.get_parent().move_child(preview,1)
	CardDatabase.initialize()
	catalog_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	catalog_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	catalog_scroll.get_v_scroll_bar().value_changed.connect(_on_catalog_scroll_changed)
	# Card buttons own hover/click input; pass wheel and touch drag through to the catalog scroller.
	catalog_grid.mouse_filter = Control.MOUSE_FILTER_PASS
	catalog_grid.sort_children.connect(_on_grid_sorted, CONNECT_DEFERRED)
	catalog_scroll.gui_input.connect(_on_catalog_scroll_input)
	_init_preset_dropdown()
	_init_filter_buttons()
	_init_search()
	_wire_buttons()
	_layout_workspace()
	get_viewport().size_changed.connect(_resize_touch)
	
	# 重新打开时优先显示大厅出战的存档，避免同名预组覆盖编辑内容。
	Workspace.bind_web_search(search_edit)
	Workspace.bind_web_line(deck_name_edit, _on_rename_pressed)
	_restore_saved_selection()
	search_edit.placeholder_text = "点此搜索卡号、卡名、特征或效果"
	_refresh_catalog()

func _layout_workspace() -> void:
	# 场景中的 TopBar 与 MainLayout 也由外部入口定位，保留原路径，跟随安全框的边界。
	_backdrop = Workspace.backdrop(self)
	_emblem = Workspace.crest($TopBar)
	$TopBar.move_child(_emblem, 1)
	$TopBar/TitleLabel.text = "卡组构筑"
	$TopBar/TitleLabel.add_theme_font_size_override("font_size", 34)
	$TopBar/BtnBackToArena.text = "返回大厅"
	$TopBar/BtnBackToArena.theme_type_variation = "Ghost"
	$TopBar/BtnAIPresets.theme_type_variation = "Ghost"
	_mode_switch.name = "SwitchCatalog"
	_mode_switch.pressed.connect(_switch_catalog)
	_reader.name = "ReadPrint"
	_reader.text = "查看原卡"
	_reader.pressed.connect(_open_print)
	for action: Button in [_mode_switch, _reader]:
		action.theme_type_variation = "Ghost"
		$TopBar.add_child(action)
		$TopBar.move_child(action, $TopBar/BtnAIPresets.get_index() + (1 if action == _mode_switch else 2))
	preset_options.custom_minimum_size.x = 368
	for child: Control in $TopBar.get_children():
		if child is Button:
			Workspace.button_style(child, 24)
	for field: OptionButton in [preset_options, series, threshold, ordering]:
		field.fit_to_longest_item = false
		field.clip_text = true
		Workspace.button_style(field, 24)
		field.get_popup().max_size.y = 690
		field.get_popup().add_theme_font_size_override("font_size", 27)
		field.get_popup().add_theme_constant_override("v_separation", 56 if Workspace.compact() else 28)
	Choices.bind(self, series, "选择系列", 3)
	Choices.bind(self, preset_options, "我的卡组与预设")
	Choices.bind(self, threshold, "法力门槛", 3)
	Choices.bind(self, ordering, "排序")
	Choices.bind(self, _pickers[element_filter_bar], "选择属性")
	Choices.bind(self, _pickers[type_filter_bar], "选择种类")
	series.size_flags_stretch_ratio = 1.32
	$MainLayout.add_theme_constant_override("separation", 20)
	$MainLayout/LeftCol.size_flags_stretch_ratio = 1.14
	$MainLayout/MiddleCol.size_flags_stretch_ratio = 1.02
	$MainLayout/RightCol.size_flags_stretch_ratio = 0.89
	$MainLayout/LeftCol/FilterBar.add_theme_constant_override("separation", 8)
	$MainLayout/MiddleCol/DeckHeader.add_theme_constant_override("separation", 8)
	for row: HBoxContainer in [$MainLayout/MiddleCol/DeckHeader/Row1, $MainLayout/MiddleCol/DeckHeader/Row2]:
		for child: Control in row.get_children():
			if child is Button:
				Workspace.button_style(child, 21)
				child.custom_minimum_size.x = maxf(child.custom_minimum_size.x, Workspace.row_height())
	deck_name_edit.add_theme_font_size_override("font_size", 24)
	deck_name_edit.custom_minimum_size.y = Workspace.row_height()
	deck_name_edit.placeholder_text = "输入卡组名"
	legality_badge.add_theme_font_size_override("font_size", 21)
	legality_badge.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_deck_stats_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_deck_stats_label.tooltip_text = "下方为主卡组的法力门槛分布。双击或右键卡面可快速加入，也可拖到中栏。"
	deck_tabs.add_theme_font_size_override("font_size", 22)
	var tab_bar := deck_tabs.get_tab_bar()
	tab_bar.add_theme_font_size_override("font_size", 22)
	tab_bar.tab_alignment = TabBar.ALIGNMENT_CENTER
	deck_tabs.tab_changed.connect(func(_index: int) -> void: Workspace.reveal(deck_tabs, 0.74))
	for list: VBoxContainer in [main_deck_container, extra_deck_container, side_deck_container]:
		var scroller := list.get_parent() as ScrollContainer
		Workspace.enable_touch_scroll(scroller)
	Workspace.enable_touch_scroll(catalog_scroll)
	_setup_inspector()
	_setup_import_dialog()
	_rename_action = $MainLayout/MiddleCol/DeckHeader/Row1/BtnRename
	add_child(_safe)
	_safe.item_rect_changed.connect(_apply_safe_rect)
	_fit_controls()

func _resize_touch() -> void:
	Workspace.measure(get_viewport())
	_fit_controls()

func _fit_controls() -> void:
	Workspace.resize_rows(self)
	var short := Workspace.short_screen()
	var toolbar := series.get_parent()
	var fields := _advanced_filters if short else toolbar
	for field: OptionButton in [threshold, ordering]:
		if field.get_parent() != fields:
			field.reparent(fields, false)
			if not short:
				toolbar.move_child(field, 1 if field == threshold else 2)
	for field: OptionButton in [series, threshold, ordering, preset_options, _pickers[element_filter_bar], _pickers[type_filter_bar]]:
		field.get_popup().add_theme_constant_override("v_separation", Workspace.row_height() - 30 if Workspace.compact() else 28)
	var destination: HBoxContainer = $MainLayout/MiddleCol/DeckHeader/Row2 if short else $MainLayout/MiddleCol/DeckHeader/Row1
	if _rename_action.get_parent() != destination:
		_rename_action.reparent(destination, false)
		if not short:
			destination.move_child(_rename_action, 1)
	var clear_host := toolbar if short else _result_bar
	if _btn_clear_search.get_parent() != clear_host:
		_btn_clear_search.reparent(clear_host, false)
	_btn_clear_search.text = "清空" if short else "清空关键词"
	legality_badge.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if short else TextServer.AUTOWRAP_OFF
	legality_badge.max_lines_visible = 3 if short else -1
	legality_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	legality_badge.add_theme_font_size_override("font_size", 24 if short else 21)
	_format_legality()
	_deck_stats_label.add_theme_font_size_override("font_size", 23 if short else 20)
	search_edit.add_theme_font_size_override("font_size", 26 if short else 23)
	for field: Label in [insp_type_rarity, insp_cost, insp_stats, insp_subtypes, insp_flavor]:
		field.add_theme_font_size_override("font_size", 26 if short else 24)
	for list: VBoxContainer in [main_deck_container, extra_deck_container, side_deck_container]:
		for line: DeckLine in list.get_children():
			line.fit_content(Workspace.compact(), short, Workspace.row_height())
	$MainLayout/LeftCol.size_flags_stretch_ratio = 1.09 if short else 1.14
	$MainLayout/MiddleCol.size_flags_stretch_ratio = 1.08 if short else 1.02
	search_edit.custom_minimum_size.y = Workspace.row_height()
	deck_name_edit.custom_minimum_size.y = Workspace.row_height()
	_show_filter_rows()
	_apply_workspace_colors()
	_apply_safe_rect()

func _show_filter_rows() -> void:
	var short := Workspace.short_screen()
	var expanded := not _archive_mode and (not short or _filter_toggle.button_pressed)
	_filter_toggle.visible = short and not _archive_mode
	_filter_toggle.text = "收起" if expanded else "筛选"
	if not expanded and (threshold.selected > 0 or ordering.selected > 0 or filter_type >= 0 or filter_element >= 0):
		_filter_toggle.text = "已筛选"
	Workspace.filter_style(_filter_toggle, expanded)
	_advanced_filters.visible = short and expanded
	_compact_filters.visible = Workspace.compact() and expanded
	element_filter_bar.visible = not _archive_mode and not Workspace.compact()
	type_filter_bar.visible = element_filter_bar.visible
	threshold.visible = not _archive_mode
	ordering.visible = not _archive_mode
	_update_more_button()

func _update_more_button() -> void:
	var total := _active_scan_ids.size() if _archive_mode else _active_cards.size()
	# 展开筛选的短屏保留一整排卡面，滚到底仍会自动续载。
	_load_more_btn.visible = _rendered_count < total and not _advanced_filters.visible

func _apply_safe_rect() -> void:
	var safe := _safe.get_rect()
	var top: HBoxContainer = $TopBar
	var window: HBoxContainer = $MainLayout
	for group: HBoxContainer in [top, window]:
		group.offset_left = safe.position.x + 28
		group.offset_right = safe.end.x - size.x - 28
	top.offset_top = safe.position.y + 16
	top.offset_bottom = top.offset_top + Workspace.row_height()
	window.offset_top = top.offset_bottom + 16
	window.offset_bottom = safe.end.y - size.y - 18
	_inspection.vertical = not _archive_mode
	preview.custom_minimum_size.y = 0 if _archive_mode else window.size.y * 0.4
	preview.size_flags_vertical = SIZE_EXPAND_FILL if _archive_mode else SIZE_FILL
	var total := _active_scan_ids.size() if _archive_mode else _active_cards.size()
	var columns := 5 if safe.size.x >= 1740 else 4
	if Workspace.compact() and not _archive_mode:
		columns = mini(columns, maxi(3, floori((safe.size.x * 0.35 - 34) / (Workspace.row_height() + 8))))
	catalog_grid.columns = clampi(total, 1, columns)
	if total <= 2:
		for tile: Button in catalog_grid.get_children():
			tile.custom_minimum_size.y = _large_height()

func _large_height() -> int:
	return 354 if Workspace.short_screen() and not _archive_mode else 448

func _apply_workspace_colors() -> void:
	var pal := UIThemeRef.get_palette()
	$TopBar/TitleLabel.add_theme_color_override("font_color", pal.accent_bright)
	_deck_stats_label.add_theme_color_override("font_color", pal.text_muted)
	insp_name.add_theme_color_override("font_color", pal.accent_bright)
	insp_type_rarity.add_theme_color_override("font_color", pal.secondary)
	insp_subtypes.add_theme_color_override("font_color", pal.text_muted)
	insp_stats.add_theme_color_override("font_color", pal.success)
	insp_cost.add_theme_color_override("font_color", pal.accent)
	insp_flavor.add_theme_color_override("font_color", pal.accent_bright)
	inspector_panel.add_theme_stylebox_override("panel", UIThemeRef._box(pal.panel_bg, pal.border, 1, 8))
	var pad := Vector2(44 if Workspace.short_screen() else 24, ceilf((Workspace.row_height() - 28.0) * 0.5) if Workspace.compact() else 16)
	for state: String in ["tab_selected", "tab_unselected", "tab_hovered"]:
		var active := state == "tab_selected"
		var style := UIThemeRef._box(pal.panel_elevated if active else pal.panel_bg, pal.accent if active else pal.border, 1, 6, pad)
		style.border_width_top = 4 if active else 1
		deck_tabs.add_theme_stylebox_override(state, style)
	_style_filter(element_filter_bar, element_filter_bar.get_meta("active", 0))
	_style_filter(type_filter_bar, type_filter_bar.get_meta("active", 0))

func _init_compact_filters() -> void:
	var filters: VBoxContainer = $MainLayout/LeftCol/FilterBar
	filters.add_child(_compact_filters)
	_compact_filters.add_theme_constant_override("separation", 10)
	for bar: HBoxContainer in [element_filter_bar, type_filter_bar]:
		var field := OptionButton.new()
		field.size_flags_horizontal = SIZE_EXPAND_FILL
		Workspace.button_style(field)
		field.get_popup().add_theme_font_size_override("font_size", 23)
		field.get_popup().add_theme_constant_override("v_separation", 48)
		_pickers[bar] = field
		_compact_filters.add_child(field)
		for button: Button in bar.get_children():
			if button.get_index() == 0:
				button.text = "全部"
			field.add_item(("属性   " if bar == element_filter_bar else "种类   ") + button.text)
			Workspace.button_style(button, 21)
		field.item_selected.connect(func(idx: int) -> void: (bar.get_child(idx) as Button).pressed.emit())

func _style_filter(bar: HBoxContainer, index: int) -> void:
	bar.set_meta("active", index)
	_pickers[bar].select(index)
	for button: Button in bar.get_children():
		var slot := button.get_index()
		var ink := Color.TRANSPARENT
		if bar == element_filter_bar and slot > 0:
			ink = Color(["", "ff9a77", "82cafd", "88edc6", "e7b472", "ffefad", "dcb0ff", "dce1ed"][slot])
		Workspace.filter_style(button, slot == index, ink)

func _setup_inspector() -> void:
	var box := insp_name.get_parent() as VBoxContainer
	insp_name.add_theme_font_size_override("font_size", 29)
	insp_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	insp_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_theme_constant_override("separation", 10)
	_inspection.size_flags_vertical = SIZE_EXPAND_FILL
	_inspection.add_theme_constant_override("separation", 16)
	box.add_child(_inspection)
	box.move_child(_inspection, preview.get_index())
	preview.reparent(_inspection, false)
	preview.material = Workspace.print_material()
	preview.size_flags_horizontal = SIZE_EXPAND_FILL
	_inspection.add_child(_details_scroll)
	_details_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_details_scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	_details_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	Workspace.enable_touch_scroll(_details_scroll)
	_details_scroll.focus_mode = FOCUS_ALL
	var details := VBoxContainer.new()
	details.size_flags_horizontal = SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation", 9)
	_details_scroll.add_child(details)
	for item: Control in [insp_type_rarity, insp_cost, insp_stats, insp_subtypes, box.get_node("HSeparator"), insp_effects, insp_flavor]:
		item.reparent(details, false)
		if item is Label:
			item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			item.add_theme_font_size_override("font_size", 24)
	insp_effects.fit_content = true
	insp_effects.scroll_active = false
	insp_effects.mouse_filter = MOUSE_FILTER_PASS
	insp_effects.add_theme_font_size_override("normal_font_size", 25)
	insp_effects.add_theme_constant_override("line_separation", 4)
	for button: Button in [btn_add_main, btn_add_extra, btn_add_side]:
		Workspace.button_style(button, 22)
		button.remove_theme_color_override("font_color")
	btn_add_main.theme_type_variation = "Primary"

func _switch_catalog() -> void:
	series.select(_prior_series if _archive_mode else indexed.find("*"))
	_refresh_catalog()

func _open_print() -> void:
	if has_node("PrintShowcase") or _source_id.is_empty():
		return
	var ids: Array[String] = []
	if _archive_mode:
		for i in _rendered_count:
			var code := _active_scan_ids[i]
			if Index.rows[code].image:
				ids.append(code)
	if _source_id not in ids:
		ids = [_source_id]
	ShowPrint.open(self, _source_id, ids)

func _on_preview_input(event: InputEvent) -> void:
	if _source_id.is_empty() or not preview.texture or is_instance_valid(_zoom_layer) or has_node("PrintShowcase"):
		return
	var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	var tap: bool = event is InputEventScreenTouch and event.pressed
	if not (click or tap or event.is_action_pressed("ui_accept")):
		return
	preview.accept_event()
	# 已导入的印刷图保留原取景编辑器，其余档案卡可直接阅读原图和小字。
	var editable := preview.texture.resource_path.begins_with("res://assets/prints/")
	var id := str(preview.get_meta("scan", ""))
	if id.is_empty() and inspected_card:
		id = inspected_card.id
	if _archive_mode or (not editable and not id.is_empty()):
		_open_print()
		return
	var curtain := ColorRect.new()
	_zoom_layer = curtain
	curtain.color = Color("050b12f6")
	add_child(curtain)
	curtain.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var zoom := TextureRect.new()
	zoom.texture = preview.texture
	zoom.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	zoom.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	zoom.mouse_filter = MOUSE_FILTER_IGNORE
	curtain.add_child(zoom)
	zoom.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var close := Button.new()
	close.text = "返回构筑"
	Workspace.button_style(close)
	close.pressed.connect(curtain.queue_free)
	curtain.add_child(close)
	close.set_position(_safe.position + Vector2(32, 20))
	close.grab_focus()
	curtain.tree_exiting.connect(_restore_focus.bind(preview))
	if editable:
		var editor := preload("res://scenes/ArtFraming.gd").new()
		curtain.add_child(editor)
		editor.setup(preview.texture)
	curtain.gui_input.connect(func(click_event: InputEvent) -> void:
		if (click_event is InputEventMouseButton and click_event.pressed) or (click_event is InputEventScreenTouch and click_event.pressed):
			curtain.queue_free()
	)
	Workspace.reveal(curtain, 0.8)
	_update_focus_scope()

func _setup_import_dialog() -> void:
	_dim_import.color = Color("02060cce")
	_dim_import.hide()
	add_child(_dim_import)
	move_child(_dim_import, import_dialog.get_index())
	_dim_import.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	import_dialog.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	import_dialog.anchor_left = 0.27
	import_dialog.anchor_right = 0.73
	import_dialog.anchor_top = 0.25
	import_dialog.anchor_bottom = 0.75
	import_dialog.visibility_changed.connect(_on_import_visibility)
	var title: Label = import_dialog.get_node("VBox/Title")
	title.text = "导入卡组代码"
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", UIThemeRef.get_palette().accent_bright)
	import_text_edit.placeholder_text = "在此粘贴 ES:// 开头的卡组代码"
	import_text_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	import_text_edit.add_theme_font_size_override("font_size", 22)
	for button: Button in [btn_confirm_import, btn_cancel_import]:
		Workspace.button_style(button, 24)
	btn_confirm_import.remove_theme_color_override("font_color")
	btn_confirm_import.theme_type_variation = "Primary"
	toast_label.mouse_filter = MOUSE_FILTER_IGNORE
	toast_label.z_index = 160
	toast_label.add_theme_font_size_override("font_size", 23)
	toast_label.add_theme_stylebox_override("normal", UIThemeRef._box(UIThemeRef.get_palette().side_bg, UIThemeRef.get_palette().accent, 1, 8, Vector2(22, 14)))
	toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast_label.offset_left = -470
	toast_label.offset_right = 470

func _on_import_visibility() -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_dim_import.visible = import_dialog.visible
	_update_focus_scope()
	if import_dialog.visible:
		import_text_edit.grab_focus()
		Workspace.reveal(import_dialog)
	else:
		var opener: Button = $MainLayout/MiddleCol/DeckHeader/Row2/BtnImportCode
		opener.grab_focus()

func _dialog_active(layer: Variant) -> bool:
	return is_instance_valid(layer) and layer.is_visible_in_tree() and not layer.is_queued_for_deletion()

func _update_focus_scope() -> void:
	var naming := _dialog_active(_name_dialog)
	var blocked := naming or _dialog_active(_saved_dialog) or import_dialog.visible or _dialog_active(_zoom_layer)
	var mode := FOCUS_BEHAVIOR_DISABLED if blocked else FOCUS_BEHAVIOR_INHERITED
	$TopBar.focus_behavior_recursive = mode
	$MainLayout.focus_behavior_recursive = mode
	if _dialog_active(_saved_dialog):
		_saved_dialog.focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED if naming else FOCUS_BEHAVIOR_INHERITED

func _restore_focus(opener: Variant) -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_update_focus_scope()
	if is_instance_valid(opener) and opener.is_visible_in_tree():
		opener.grab_focus()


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
	preset_options.add_item("我的卡组与预设")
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

	btn_add_main.pressed.connect(_add_inspected_card.bind(false))
	btn_add_extra.pressed.connect(_add_inspected_card.bind(true))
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
	
	_style_filter(element_filter_bar, btn.get_index())
	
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
	
	_style_filter(type_filter_bar, btn.get_index())
	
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

func _on_grid_sorted() -> void:
	_laid_out_count = catalog_grid.get_child_count()
	_load_visible()

func _load_visible() -> void:
	if _laid_out_count == 0:
		return
	var cur_scroll := float(catalog_scroll.scroll_vertical)
	var start := cur_scroll - 260.0
	var limit := start + catalog_scroll.size.y + 560.0
	# 离屏后解除对纹理的强引用。scan 同步作废，迟到的网络响应不能再给旧格子赋图。
	var margin := catalog_scroll.size.y
	for tile: Button in _loaded_tiles.keys():
		if tile.position.y + tile.size.y < start - margin or tile.position.y > limit + margin:
			_local_prints.forget(tile)
			tile.set_meta(&"scan", "")
			tile.set_meta(&"lazy_scan_id", _loaded_tiles[tile])
			tile.icon = null
			_loaded_tiles.erase(tile)
	# 已布局网格按行排列。直接定位到首个可能露出的格子，跳过此前数千张卡。
	var first := 0
	var upper := _laid_out_count
	while first < upper:
		var mid := (first + upper) >> 1
		var tile := catalog_grid.get_child(mid) as Button
		if tile.position.y + tile.size.y < start:
			first = mid + 1
		else:
			upper = mid
	# 跳页后先送屏内卡面，顶部刚好被遮住的预读行稍后补齐。
	var above: Array[Button] = []
	for index in range(first, _laid_out_count):
		var button := catalog_grid.get_child(index) as Button
		if button.position.y > limit:
			break
		if button.size.y <= 0.0:
			continue
		if button.has_meta("lazy_scan_id") and not button.icon:
			if button.position.y + button.size.y <= cur_scroll:
				above.append(button)
			else:
				_load_tile(button)
	for button: Button in above:
		_load_tile(button)

func _on_catalog_scroll_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var step := -1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1
		catalog_scroll.scroll_vertical = clampi(catalog_scroll.scroll_vertical + step * 72, 0, int(catalog_scroll.get_v_scroll_bar().max_value))
		accept_event()

func _refresh_catalog(_next_page: int = 0) -> void:
	if _search_debounce:
		_search_debounce.stop()
	_laid_out_count = 0
	_loaded_tiles.clear()
	_local_prints.cancel()
	Scans.cancel_pending()
	_last_scroll_y = 0.0
	_last_append_ms = Time.get_ticks_msec()
	catalog_scroll.scroll_vertical = 0
	_catalog_buttons.clear()
	_selected_button = null
	for child in catalog_grid.get_children():
		catalog_grid.remove_child(child)
		child.queue_free()
	var pack := indexed[series.selected]
	var is_playable_pack := pack in ["", CardDatabase.DIY_SERIES] or pack in PLAYABLE_SERIES_ORDER
	var archive := not is_playable_pack
	if not archive:
		_prior_series = series.selected
	_mode_switch.text = "返回构筑" if archive else "浏览图鉴"
	_words = Index.words(filter_search)
	_archive_mode = archive
	_active_cards = []
	_active_scan_ids = []
	_rendered_count = 0
	pager.visible = false
	_show_filter_rows()
	$MainLayout/MiddleCol.visible = not archive
	btn_add_main.get_parent().visible = not archive
	_apply_safe_rect()
	for field: Control in [insp_flavor,insp_cost,insp_subtypes]:
		field.visible = not archive
	if archive:
		insp_stats.hide()
	search_edit.placeholder_text = "图鉴搜索   ·   编号或识别关键词" if archive else "搜索   ·   卡名、编号、特征、效果、小字"
	if archive:
		_scan_results(pack)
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
	var total := _active_scan_ids.size() if _archive_mode else _active_cards.size()
	if _rendered_count == 0:
		_apply_safe_rect()
	var end := mini(total, _rendered_count + BATCH_SIZE)
	for idx in range(_rendered_count, end):
		var card: CardData = null if _archive_mode else _active_cards[idx]
		var id := _active_scan_ids[idx] if _archive_mode else card.id
		var row: Dictionary = Index.rows.get(id, {})
		var title := str(row.name) if _archive_mode else card.card_name
		var button := Button.new()
		button.custom_minimum_size = Vector2(100, _large_height() if total <= 2 else (274 if _archive_mode else 202))
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		button.accessibility_name = id + " " + title
		button.tooltip_text = button.accessibility_name
		button.add_theme_font_size_override("font_size", 21)
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.clip_text = true
		if _archive_mode:
			Workspace.on_list_tap(button, _inspect_scan.bind(id))
		else:
			Workspace.on_list_tap(button, func() -> void:
				if not _drag_active:
					_inspect_card(card)
			)
			button.gui_input.connect(_on_catalog_card_input.bind(card, button))
		_catalog_buttons[id] = button
		catalog_grid.add_child(button)
		if not _archive_mode and not CardData.is_print_id(id):
			button.text = "%s\n[%s]\n%s" % [title, card.rarity, _get_card_type_text(card.card_type)]
			button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_apply_card_button_style(button, card.primary_element)
			continue
		var art_id := id if _archive_mode else Index.deck_art_id(id)
		var available := bool(row.get("image", false)) if _archive_mode else card.art_source != "archive" or card.has_archive_art
		if not _archive_mode:
			_apply_card_button_style(button, card.primary_element)
		if not available or art_id.is_empty():
			button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			button.text = "%s\n%s\n%s" % [id, title, "原图待补" if not available else "同号异卡"]
			continue
		button.text = id + "\n" + title if _archive_mode or total <= 2 else id
		button.set_meta("keep_scan_text", true)
		button.material = Workspace.print_material()
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		for state: String in ["normal", "hover", "pressed", "focus"]:
			button.add_theme_color_override("icon_" + state + "_color", Color.WHITE)
		if not _archive_mode and card.art_source != "archive":
			button.set_meta("face", card.art_path)
		button.set_meta("lazy_scan_id", art_id)
		if idx < catalog_grid.columns:
			_load_tile(button)
	_rendered_count = end
	amount.text = " %d / %d 张" % [end, total]
	_update_result_bar(total, end, _archive_mode)
	_update_more_button()
	_load_more_btn.text = "继续加载 · 还有 %d 张" % (total - end)

func _load_tile(button: Button) -> void:
	var id := str(button.get_meta("lazy_scan_id"))
	button.remove_meta("lazy_scan_id")
	_loaded_tiles[button] = id
	if button.has_meta("face"):
		button.icon = CardDatabase.get_art_texture(CardDatabase.get_card(id))
	if not button.icon:
		var thumb := button.custom_minimum_size.y < 320
		if thumb and not OS.has_feature("web"):
			_local_prints.request(button, id)
		else:
			Scans.render(button, id, thumb)

func _update_result_bar(total: int, shown: int, is_archive: bool) -> void:
	if _result_label == null:
		return
	var scope := series.get_item_text(series.selected) if series.selected >= 0 else "全部"
	if total == 0:
		_result_label.text = "找到 0 张    ·    " + scope
		_result_label.add_theme_color_override("font_color", UIThemeRef.get_palette().danger)
	else:
		var hint := "横拖加卡，竖滑浏览" if Workspace.compact() else "双击或右键卡面加卡"
		_result_label.text = "已显示 %d / %d 张    ·    %s" % [shown, total, scope if is_archive else hint]
		_result_label.add_theme_color_override("font_color", UIThemeRef.get_palette().accent_bright)
	if _btn_clear_search:
		_btn_clear_search.visible = not filter_search.is_empty()
	if _btn_try_archive:
		_btn_try_archive.visible = (not is_archive) and total == 0 and not filter_search.is_empty()

func _empty() -> void:
	_set_source("")
	ShowPrint.render_card(preview, "")
	preview.texture = null
	preview.tooltip_text = ""
	_details_scroll.scroll_vertical = 0
	inspected_card = null
	preview.hide()
	btn_add_extra.disabled = true
	btn_add_main.disabled = true
	btn_add_side.disabled = true
	insp_name.text = "未找到卡牌"
	insp_type_rarity.text = "清空搜索词或重置筛选"
	for field: Control in [insp_cost,insp_stats,insp_effects,insp_subtypes,insp_flavor]:
		field.set("text","")

func _scan_results(pack: String) -> void:
	for id: String in Index.rows:
		var row: Dictionary = Index.rows[id]
		if pack != "*" and row.series != pack:
			continue
		if not _words.is_empty():
			if not _scan_terms.has(id):
				var keys := PackedStringArray([row.terms, ShowPrint.printed_flavor(id)])
				if not Index.DATA_ART.has(id):
					keys.append(str(Scans.terms.get(id, "")))
					var info := CardDatabase.get_card(id)
					if info:
						keys.append(info.effect_text)
				_scan_terms[id] = " ".join(keys).to_lower()
			var terms: String = _scan_terms[id]
			if not Index.matches(terms, _words):
				continue
		_active_scan_ids.append(id)
	_append_next_batch()
	if _active_scan_ids.is_empty():
		_empty()
	else:
		_inspect_scan(_active_scan_ids[0])

func _inspect_scan(id: String) -> void:
	var row: Dictionary = Index.rows[id]
	var card := CardDatabase.get_card(id)
	if card and not Index.DATA_ART.has(id) and not CardData.is_catalog_card(card):
		btn_add_main.get_parent().show()
		_inspect_card(card)
		insp_name.text = row.name
		insp_flavor.text = ShowPrint.printed_flavor(id)
		insp_flavor.visible = not insp_flavor.text.is_empty()
		return
	_empty()
	btn_add_main.get_parent().hide()
	_highlight_catalog(id)
	insp_name.text = row.name
	insp_type_rarity.text = "%s    ·    仅供查阅" % id
	insp_subtypes.text = row.traits
	insp_subtypes.visible = not str(row.traits).is_empty()
	if row.relation == "异语版":
		insp_effects.text = "日文特别版。构筑页使用同号中文印本。"
	elif Index.DATA_ART.has(id):
		insp_effects.text = "构筑资料中的 %s 为「%s」，对应图档 %s。此处按原卡展阅。" % [id, card.card_name, Index.deck_art_id(id)]
	elif card:
		insp_effects.text = card.effect_text
	else:
		insp_effects.text = "点图查看原卡，文字以实印为准。"
	insp_flavor.text = ShowPrint.printed_flavor(id)
	insp_flavor.visible = not insp_flavor.text.is_empty()
	if row.image:
		_set_source(id)
		preview.show()
		ShowPrint.render_card(preview, id)
	else:
		insp_type_rarity.text += "    ·    原图待补"

func _matches_filter(card: CardData) -> bool:
	var pack := indexed[series.selected]
	var demo := not CardData.is_print_id(card.id)
	if demo:
		return false
	# 各系列共用 MS 法力石。
	if filter_type != Enums.CardType.MANA_STONE and pack != "" and card.series_code != pack:
		return false
	if filter_element != -1 and card.primary_element != filter_element:
		return false
	if filter_type != -1 and card.card_type != filter_type:
		return false
	if threshold.selected == 9 and not card.variable_cost:
		return false
	if threshold.selected in range(1,9) and (card.variable_cost or mini(7,card.total_cost) != threshold.selected-1):
		return false
	if _words.is_empty():
		return true
	if not _deck_terms.has(card.id):
		var keywords := [card.id, Index.deck_names(card), "alpha" if "阿尔法" in card.card_name else "", card.effect_text, card.flavor_text, " ".join(card.subtypes), CardDatabase.diy_credit(card)]
		_deck_terms[card.id] = " ".join(keywords).to_lower()
	return Index.matches(_deck_terms[card.id], _words)

func _apply_card_button_style(btn: Button, elem: Enums.Element) -> void:
	var pal := UIThemeRef.get_palette()
	var tint := _element_accent_color(elem)
	var style := UIThemeRef._box(pal.input_bg, Color(tint, 0.6), 1, 6, Vector2(4, 4))
	var hover := UIThemeRef._box(pal.btn_bg, pal.accent_bright, 2, 6, Vector2(4, 4))
	btn.add_theme_stylebox_override("normal", style)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)

func _highlight_catalog(id: String) -> void:
	_details_scroll.scroll_vertical = 0
	if is_instance_valid(_selected_button) and _selected_button.has_meta("base_box"):
		_selected_button.add_theme_stylebox_override("normal", _selected_button.get_meta("base_box"))
	_selected_button = _catalog_buttons.get(id)
	if _selected_button:
		_selected_button.set_meta("base_box", _selected_button.get_theme_stylebox("normal"))
		var pal := UIThemeRef.get_palette()
		_selected_button.add_theme_stylebox_override("normal", UIThemeRef._box(pal.btn_bg, pal.accent_bright, 4, 6, Vector2(4, 4)))
	Workspace.reveal(preview, 0.65)

func _set_source(id: String) -> void:
	_source_id = id
	_reader.disabled = id.is_empty()
	preview.focus_mode = FOCUS_NONE if id.is_empty() else FOCUS_ALL
	preview.mouse_default_cursor_shape = CURSOR_ARROW if id.is_empty() else CURSOR_POINTING_HAND

func _inspect_card(card: CardData) -> void:
	var id := Index.deck_art_id(card.id)
	var stone := card.series_code == "MS"
	var available := not id.is_empty() and CardData.is_print_id(card.id) and (card.art_source != "archive" or card.has_archive_art)
	_set_source(id if available and not stone else "")
	ShowPrint.render_card(preview, "")
	preview.texture = null
	inspected_card = card
	_highlight_catalog(card.id)
	insp_name.text = card.card_name
	insp_type_rarity.text = "%s  ·  %s  ·  %s" % [
		card.id,
		_get_card_type_text(card.card_type),
		_get_element_name(card.primary_element)
	]
	if stone:
		insp_type_rarity.text += "  ·  构筑图标"
	elif id.is_empty():
		insp_type_rarity.text += "\n现有图档是同号异卡，构筑图待补"
	elif id != card.id:
		insp_type_rarity.text += "\n对应图档    " + id
	elif not available and CardData.is_print_id(card.id):
		insp_type_rarity.text += "  ·  原图待补"
	elif card.data_status in ["ocr", "missing"]:
		insp_type_rarity.text += "  ·  文字待核"
	var credit := CardDatabase.diy_credit(card)
	if not credit.is_empty():
		insp_type_rarity.text += "\n" + credit
	if available and not stone:
		var printed := ShowPrint.printed_title(id)
		if printed != card.card_name:
			insp_type_rarity.text += "\n构筑名    " + card.card_name if _archive_mode else "\n实印名    " + printed
	insp_cost.show()
	insp_cost.text = "法力门槛    " + _format_card_threshold(card)
	
	if card.card_type == Enums.CardType.BATTLE_SPIRIT or card.card_type == Enums.CardType.VEHICLE:
		insp_stats.visible = true
		insp_stats.text = "攻击  %d     防御  %d" % [card.attack_power, card.defense_power]
	else:
		insp_stats.visible = false
	
	insp_subtypes.visible = not card.subtypes.is_empty()
	insp_subtypes.text = "  ·  ".join(card.subtypes)
	insp_effects.text = card.effect_text
	insp_flavor.text = card.flavor_text
	preview.visible = available
	if preview.visible:
		if stone:
			preview.texture = CardDatabase.get_art_texture(card)
			preview.tooltip_text = "通用法力石的构筑图标"
		else:
			ShowPrint.render_card(preview, id)
			preview.tooltip_text = "点击放大    ·    " + PrintDuel.support(card)
	insp_flavor.visible = not card.flavor_text.is_empty()
	
	# 根据卡类与动态外挂规则（银河空刃/魔幻城堡/花神）调整添加按钮状态
	_sync_inspector_add_buttons(card)

func _sync_inspector_add_buttons(card: CardData) -> void:
	if card == null:
		return
	var perm := DeckManager.card_zone_permission(card, main_deck_ids + extra_deck_ids)
	if bool(perm.can_main):
		btn_add_main.disabled = false
		btn_add_main.text = "加入主卡"
	else:
		btn_add_main.disabled = true
		btn_add_main.text = "主卡不可用"
	if bool(perm.can_extra):
		btn_add_extra.disabled = false
		btn_add_extra.text = "加入额外"
	else:
		btn_add_extra.disabled = true
		btn_add_extra.text = "额外不可用"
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
		btn_add_side.text = "加入备牌"
		btn_add_side.custom_minimum_size = Vector2(0, 38)
		btn_add_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn_add_side.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn_add_side.pressed.connect(_on_add_to_side_pressed)
		btn_add_extra.get_parent().add_child(btn_add_side)

func _on_add_to_side_pressed() -> void:
	if inspected_card == null:
		return
	if side_deck_ids.size() >= DeckManager.MAX_SIDE_DECK_SIZE:
		_show_toast("备牌（Side）已达 %d 张上限！" % DeckManager.MAX_SIDE_DECK_SIZE)
		return
	var current_count: int = _copies(main_deck_ids, inspected_card) + _copies(extra_deck_ids, inspected_card) + _copies(side_deck_ids, inspected_card)
	var unlimited := inspected_card.unlimited_copies or inspected_card.effect_text.contains("放入超过3张")
	var max_allowed: int = 1 if inspected_card.is_deck_unique else (inspected_card.army_limit if inspected_card.army_limit > 0 else DeckManager.MAX_COPIES_PER_CARD)
	if not unlimited and current_count >= max_allowed:
		_show_toast("【%s】已达主+额外+备牌合计上限 (%d 张)！" % [inspected_card.card_name, max_allowed])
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
	var name_key := DeckManager.copy_name(card)
	for id: String in ids:
		var existing := CardDatabase.get_card(id)
		if existing and DeckManager.copy_name(existing) == name_key: n += 1
	return n

func _add_inspected_card(extra: bool) -> void:
	var ids := extra_deck_ids if extra else main_deck_ids
	var before := ids.size()
	if extra:
		_on_add_to_extra_pressed()
	else:
		_on_add_to_main_pressed()
	if ids.size() > before:
		_show_toast("已加入%s    %s" % ["额外卡组" if extra else "主卡组", inspected_card.card_name])

func _on_add_to_main_pressed() -> void:
	if inspected_card == null:
		return
	if main_deck_ids.size() >= DeckManager.MAX_MAIN_DECK_SIZE:
		_show_toast("主卡组已达 60 张上限！")
		return
	
	# 同名卡检查（白皮书 100.2：主+额外合并计数；908 卡组唯一；921 军团；放入超过3张）
	var current_count: int = _copies(main_deck_ids, inspected_card) + _copies(extra_deck_ids, inspected_card)
	var unlimited := inspected_card.unlimited_copies or inspected_card.effect_text.contains("放入超过3张")
	var max_allowed: int = 1 if inspected_card.is_deck_unique else (inspected_card.army_limit if inspected_card.army_limit > 0 else DeckManager.MAX_COPIES_PER_CARD)
	if not unlimited and current_count >= max_allowed:
		_show_toast("【%s】已达到主+额外合计携带限制 (%d 张)！" % [inspected_card.card_name, max_allowed])
		return
	
	main_deck_ids.append(inspected_card.id)
	_refresh_deck_views()

func _on_add_to_extra_pressed() -> void:
	if inspected_card == null:
		return
	if extra_deck_ids.size() >= DeckManager.MAX_EXTRA_DECK_SIZE:
		_show_toast("额外卡组已达 25 张上限！")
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
	deck_tabs.set_tab_title(0, "主卡 %d" % main_deck_ids.size())
	deck_tabs.set_tab_title(1, "额外 %d" % extra_deck_ids.size())
	deck_tabs.get_tab_bar().set_tab_tooltip(0, "主卡组    50 至 60 张")
	deck_tabs.get_tab_bar().set_tab_tooltip(1, "额外卡组    最多 25 张")
	if deck_tabs.get_tab_count() >= 3:
		deck_tabs.set_tab_title(2, "备牌 %d" % side_deck_ids.size())
		deck_tabs.get_tab_bar().set_tab_tooltip(2, "备牌    最多 15 张")
	if inspected_card != null:
		_sync_inspector_add_buttons(inspected_card)
	
	# 校验合法性并更新徽章
	var val_report: Dictionary = DeckManager.validate_deck(main_deck_ids, extra_deck_ids, side_deck_ids)
	_legal_main_count = val_report.main_count if val_report.is_legal else -1
	if val_report.is_legal:
		_format_legality()
		legality_badge.tooltip_text = "主卡 50–60 张    额外至多 25 张    备牌至多 15 张"
		legality_badge.set("theme_override_colors/font_color", UIThemeRef.get_palette().success)
	else:
		var first_err: String = val_report.errors[0] if not val_report.errors.is_empty() else "不合规"
		legality_badge.text = first_err
		legality_badge.tooltip_text = "\n".join(val_report.errors)
		legality_badge.set("theme_override_colors/font_color", UIThemeRef.get_palette().danger)
	if _deck_stats_label:
		var by_type: Dictionary = val_report.stats.get("by_type", {})
		var sp_cnt := int(by_type.get(Enums.CardType.BATTLE_SPIRIT, 0))
		var vh_cnt := int(by_type.get(Enums.CardType.VEHICLE, 0))
		var mg_cnt := int(by_type.get(Enums.CardType.SPELL, 0)) + int(by_type.get(Enums.CardType.CONTINUOUS_SPELL, 0))
		var avg_c := float(val_report.stats.get("avg_cost", 0.0))
		_deck_stats_label.text = "战魂 %d      载具 %d      魔法 %d      平均门槛 %.1f" % [sp_cnt, vh_cnt, mg_cnt, avg_c]
	_update_mana_curve()

func _format_legality() -> void:
	if _legal_main_count >= 0:
		var split := "\n" if Workspace.short_screen() else "    ·    "
		legality_badge.text = "卡组合法%s主卡 %d / 60" % [split, _legal_main_count]

func _row_button(row: HBoxContainer, text: String, hint: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.tooltip_text = hint
	button.accessibility_name = hint
	Workspace.on_list_tap(button, action)
	button.custom_minimum_size.x = 64
	Workspace.button_style(button, 26 if text.length() == 1 else 22)
	row.add_child(button)
	return button

func _create_side_card_row(card: CardData, count: int) -> HBoxContainer:
	return _create_deck_card_row(card, count, false, true)

func _create_deck_card_row(card: CardData, count: int, is_main: bool, side: bool = false) -> HBoxContainer:
	var pal := UIThemeRef.get_palette()
	var row := DeckLine.new()
	row.add_theme_constant_override("separation", 5)
	var stripe := row.stripe
	stripe.color = _element_accent_color(card.primary_element)
	stripe.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(stripe)
	var cost := row.cost
	cost.text = "X" if card.variable_cost else str(card.total_cost)
	cost.custom_minimum_size.x = 32
	cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost.add_theme_font_size_override("font_size", 22)
	cost.add_theme_color_override("font_color", pal.accent_bright)
	row.add_child(cost)

	row.card_title = card.card_name
	row.code = card.id
	var name_button := _row_button(row, card.card_name, card.id + "  " + card.card_name, _inspect_card.bind(card))
	row.title = name_button
	name_button.size_flags_horizontal = SIZE_EXPAND_FILL
	name_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_button.clip_text = true
	name_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_button.flat = true
	if not side:
		name_button.tooltip_text += "    右键或拖出减一张"
		name_button.gui_input.connect(_on_deck_row_input.bind(card, is_main, name_button))

	_row_button(row, "−", "减少一张 " + card.card_name, func() -> void:
		if side:
			side_deck_ids.erase(card.id)
			_refresh_deck_views()
		else:
			_modify_card_count(card.id, -1, is_main)
	)
	var number := row.number
	number.text = "×%d" % count
	number.custom_minimum_size.x = 42
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.add_theme_font_size_override("font_size", 21)
	number.add_theme_color_override("font_color", pal.accent_bright)
	row.add_child(number)
	row.fit_content(Workspace.compact(), Workspace.short_screen(), Workspace.row_height())
	_row_button(row, "+", "增加一张 " + card.card_name, func() -> void:
		if side:
			_inspect_card(card)
			_on_add_to_side_pressed()
		else:
			_modify_card_count(card.id, 1, is_main)
	)
	if not side:
		var remove := _row_button(row, "移除", "移除全部 " + card.card_name, _remove_all_card.bind(card.id, is_main))
		remove.theme_type_variation = "Ghost"
		remove.add_theme_color_override("font_color", pal.text_muted)
	return row

func _modify_card_count(card_id: String, delta: int, is_main: bool) -> void:
	var target_list: Array[String] = main_deck_ids if is_main else extra_deck_ids
	if delta > 0:
		var max_allowed: int = 3
		var c_card: CardData = CardDatabase.get_card(card_id)
		if c_card != null and c_card.is_deck_unique:
			max_allowed = 1
		if is_main and target_list.size() >= DeckManager.MAX_MAIN_DECK_SIZE:
			_show_toast("主卡组已达到 60 张上限！")
			return
		if not is_main and target_list.size() >= DeckManager.MAX_EXTRA_DECK_SIZE:
			_show_toast("额外卡组已达到 25 张上限！")
			return
		if c_card == null: return
		if c_card.army_limit > 0: max_allowed = c_card.army_limit
		if not c_card.unlimited_copies and not c_card.effect_text.contains("放入超过3张") and _copies(main_deck_ids,c_card) + _copies(extra_deck_ids,c_card) >= max_allowed:
			_show_toast("已达到单卡携带上限 (%d 张)！" % max_allowed)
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
			_show_toast("已加载卡组【%s】" % current_deck_name)
		else:
			_show_toast("读取卡组失败    " + str(data.get("error", "")))
		return
	load_preset_deck(label)
	var first := CardDatabase.get_card(main_deck_ids[0]) if not main_deck_ids.is_empty() else null
	if first:
		_inspect_card(first)
	filter_search = ""
	threshold.select(0)
	filter_type = -1
	filter_element = -1
	_style_filter(element_filter_bar, 0)
	_style_filter(type_filter_bar, 0)
	search_edit.clear()
	if first:
		var group := first.series_code if CardData.is_print_id(first.id) else ""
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
		Workspace.prompt_web(self, "新建空白卡组 · 输入卡组名称", suggested, _create_blank_deck_named)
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
		Workspace.prompt_web(self, "重命名当前卡组", current_deck_name, _apply_rename_current_deck)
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
	var opener := get_viewport().gui_get_focus_owner()
	backdrop.tree_exiting.connect(_restore_focus.bind(opener))
	_update_focus_scope()

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var safe := SafeFrame.new()
	backdrop.add_child(safe)
	safe.add_child(center)

	var panel := PanelContainer.new()
	panel.theme_type_variation = "CardPanel"
	panel.custom_minimum_size = Vector2(680, 300)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	var tl := Label.new()
	tl.text = title_txt
	tl.add_theme_font_size_override("font_size", 30)
	tl.add_theme_color_override("font_color", UIThemeRef.get_palette().accent_bright)
	vb.add_child(tl)

	var pl := Label.new()
	pl.text = prompt_txt
	pl.add_theme_font_size_override("font_size", 22)
	pl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pl.add_theme_color_override("font_color", UIThemeRef.get_palette().text_muted)
	vb.add_child(pl)

	var le := LineEdit.new()
	le.text = initial_val
	le.placeholder_text = "请输入卡组名称..."
	le.custom_minimum_size.y = Workspace.row_height()
	le.add_theme_font_size_override("font_size", 24)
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
	Workspace.button_style(b_cancel, 24)
	Workspace.button_style(b_ok, 24)
	Workspace.reveal(panel)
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
		var verb := "已覆盖保存" if existed else "已新建保存"
		_show_toast("%s【%s】  主卡 %d / 额外 %d / 备牌 %d" % [verb, current_deck_name, main_deck_ids.size(), extra_deck_ids.size(), side_deck_ids.size()])
	else:
		_show_toast("卡组保存失败")

func _on_load_pressed() -> void:
	if _saved_dialog and is_instance_valid(_saved_dialog):
		_saved_dialog.queue_free()
	var details_list: Array[Dictionary] = DeckManager.list_saved_decks_detailed()
	var recovery := DeckManager.recoverable_local_decks()
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.02, 0.04, 0.07, 0.76)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.z_index = 55
	add_child(backdrop)
	_saved_dialog = backdrop
	backdrop.tree_exiting.connect(_restore_focus.bind($MainLayout/MiddleCol/DeckHeader/Row1/BtnLoad))
	_update_focus_scope()

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var safe := SafeFrame.new()
	backdrop.add_child(safe)
	safe.add_child(center)

	var panel := PanelContainer.new()
	panel.theme_type_variation = "CardPanel"
	panel.custom_minimum_size = Vector2(1140, 704 if not details_list.is_empty() or not recovery.is_empty() else 300)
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
	title.text = "卡组管理    /    已保存 %d 套" % details_list.size()
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 30)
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
	Workspace.button_style(close_btn, 24)
	Workspace.button_style(save_cur_btn, 24)
	Workspace.reveal(panel)
	close_btn.grab_focus()

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	Workspace.enable_touch_scroll(sc)
	sc.follow_focus = true
	vbox.add_child(sc)
	var list_box := VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation", 10)
	sc.add_child(list_box)

	if details_list.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "还没有已保存的卡组。点击「保存当前」，将编辑中的卡组存到这里。"
		empty_lbl.add_theme_font_size_override("font_size", 24)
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
			name_lbl.add_theme_font_size_override("font_size", 25)
			name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			name_lbl.tooltip_text = d_name
			name_lbl.add_theme_color_override("font_color", UIThemeRef.get_palette().accent_bright if d_name == current_deck_name else UIThemeRef.get_palette().text)
			info_col.add_child(name_lbl)

			var meta_lbl := Label.new()
			var status_txt := "合法" if bool(item.is_legal) else "待补全"
			var time_txt := ("    ·    " + str(item.saved_at).replace("T", " ").left(16)) if not str(item.saved_at).is_empty() else ""
			meta_lbl.text = "%s    主卡 %d / 额外 %d / 备牌 %d%s" % [status_txt, item.main_count, item.extra_count, item.side_count, time_txt]
			meta_lbl.add_theme_font_size_override("font_size", 19)
			meta_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			meta_lbl.add_theme_color_override("font_color", UIThemeRef.get_palette().success if bool(item.is_legal) else UIThemeRef.get_palette().text_muted)
			info_col.add_child(meta_lbl)

			var b_load := Button.new()
			b_load.text = "加载"
			b_load.theme_type_variation = "Primary"
			b_load.custom_minimum_size = Vector2(72, 36)
			Workspace.on_list_tap(b_load, func() -> void:
				var d: Dictionary = DeckManager.load_deck_from_file(s_name)
				if d.success:
					_show_saved_deck(d)
					backdrop.queue_free()
					_show_toast("已加载卡组：【%s】" % current_deck_name)
				else:
					_show_toast("加载失败，请检查卡组文件")
			)
			var b_ren := Button.new()
			b_ren.text = "改名"
			b_ren.custom_minimum_size = Vector2(68, 36)
			Workspace.on_list_tap(b_ren, func() -> void:
				if OS.has_feature("web"):
					Workspace.prompt_web(self, "重命名卡组【%s】" % d_name, d_name, func(nv: String) -> void:
						_apply_rename_saved_deck(s_name, nv)
					)
				else:
					_open_name_dialog("重命名卡组", "为【%s】输入新名称：" % d_name, d_name, func(nv: String) -> void:
						_apply_rename_saved_deck(s_name, nv)
					)
			)
			var b_copy := Button.new()
			b_copy.text = "复制码"
			b_copy.custom_minimum_size = Vector2(78, 36)
			Workspace.on_list_tap(b_copy, func() -> void:
				var d: Dictionary = DeckManager.load_deck_from_file(s_name)
				if d.success:
					DisplayServer.clipboard_set(DeckManager.export_deck_to_code(d.deck_name, d.main, d.extra, d.get("side", [])))
					_show_toast("已复制【%s】的卡组代码" % d.deck_name)
			)
			var b_del := Button.new()
			b_del.text = "删除"
			b_del.theme_type_variation = "Danger"
			b_del.custom_minimum_size = Vector2(118, 36)
			Workspace.on_list_tap(b_del, func() -> void:
				if b_del.text != "确认删除":
					b_del.text = "确认删除"
					return
				if not DeckManager.delete_deck_file(s_name):
					_show_toast("删除失败，请重试")
					return
				_init_preset_dropdown()
				_show_toast("已删除卡组【%s】" % d_name)
				_on_load_pressed()
			)
			for action: Button in [b_load, b_ren, b_copy, b_del]:
				row.add_child(action)
				Workspace.button_style(action)
				action.custom_minimum_size.x = maxf(98, action.custom_minimum_size.x)
				action.mouse_filter = MOUSE_FILTER_PASS
	if not recovery.is_empty():
		var recovery_label := Label.new()
		recovery_label.text = "旧版仅本机卡组"
		recovery_label.add_theme_font_size_override("font_size",24)
		list_box.add_child(recovery_label)
		for key: String in recovery:
			var info: Dictionary = recovery[key]
			var restore := Button.new()
			restore.text = "载入副本 · " + str(info.deck_name)
			restore.custom_minimum_size.y = 48
			restore.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			list_box.add_child(restore)
			Workspace.button_style(restore)
			Workspace.on_list_tap(restore,func() -> void:
				var copy := info.duplicate()
				copy.deck_name = DeckManager.next_available_deck_name(str(info.deck_name) + "（本机恢复）")
				_show_saved_deck(copy,false)
				backdrop.queue_free()
				_show_toast("已载入本机旧卡组副本，保存后会同步到账号")
			)

func _on_export_code_pressed() -> void:
	var code: String = DeckManager.export_deck_to_code(current_deck_name, main_deck_ids, extra_deck_ids, side_deck_ids)
	DisplayServer.clipboard_set(code)
	_show_toast("卡组代码已复制到剪贴板！可直接发送给好友分享")

func _on_import_code_pressed() -> void:
	import_text_edit.text = DisplayServer.clipboard_get()
	import_dialog.show()
	import_text_edit.select_all()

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
		_sync_preset_dropdown_selection()
		_show_toast("成功导入卡组【%s】" % current_deck_name)
	else:
		_show_toast("导入失败    " + res.get("error", "格式错误"))

func _on_back_to_arena_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/Home.tscn")

func _on_start_duel_pressed() -> void:
	var val: Dictionary = DeckManager.validate_deck(main_deck_ids, extra_deck_ids, side_deck_ids)
	if not val.is_legal:
		_show_toast("当前卡组不符合 TCG 规则，无法开始对决！\n" + val.errors[0])
		return
	
	# 直接开战只写临时清单，不覆盖已保存的出战卡组。
	if not DeckManager.save_deck_to_file("__active_duel_deck__", main_deck_ids, extra_deck_ids, side_deck_ids):
		_show_toast("出战卡组保存失败")
		return
	get_tree().set_meta("auto_rival",true)
	get_tree().change_scene_to_file("res://scenes/DuelArena.tscn")

func _show_toast(msg: String) -> void:
	if _toast_tween and _toast_tween.is_valid():
		_toast_tween.kill()
	toast_label.text = msg
	toast_label.visible = true
	toast_label.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(2.4)
	if not GameSettingsRef.get_val("reduce_motion", false):
		_toast_tween.tween_property(toast_label, "modulate:a", 0.0, 0.2 * GameSettingsRef.get_anim_scale())
	_toast_tween.tween_callback(toast_label.hide)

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
		cnt.add_theme_font_size_override("font_size", 18)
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
		tag.add_theme_font_size_override("font_size", 18)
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
	gimg.material = Workspace.print_material()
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

func _on_catalog_card_input(event: InputEvent, card: CardData, source: Button) -> void:
	if event is InputEventMouseButton:
		if _drag_touch >= 0:
			return
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			_quick_add_card(card)
			return
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			if event.double_click:
				_quick_add_card(card)
				return
			_drag_card = card
			_drag_from_deck = false
			_drag_origin = source.get_global_transform() * event.position
			_drag_active = false
	elif event is InputEventScreenTouch and event.pressed and _drag_touch < 0:
		_drag_card = card
		_drag_from_deck = false
		_drag_origin = source.get_global_transform() * event.position
		_drag_touch = event.index
		_drag_active = false

func _on_deck_row_input(event: InputEvent, card: CardData, is_main: bool, source: Button) -> void:
	if event is InputEventMouseButton:
		if _drag_touch >= 0:
			return
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			_modify_card_count(card.id, -1, is_main)
			_show_toast("已移除 1 张：%s" % card.card_name)
			return
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_drag_card = card
			_drag_from_deck = true
			_drag_from_main = is_main
			_drag_origin = source.get_global_transform() * event.position
			_drag_active = false
	elif event is InputEventScreenTouch and event.pressed and _drag_touch < 0:
		_drag_card = card
		_drag_from_deck = true
		_drag_from_main = is_main
		_drag_origin = source.get_global_transform() * event.position
		_drag_touch = event.index
		_drag_active = false

func _start_visual_drag(pos: Vector2) -> void:
	if _drag_card == null or _drag_ghost == null:
		return
	_drag_active = true
	var gimg := _drag_ghost.find_child("GhostArt", true, false) as TextureRect
	var glbl := _drag_ghost.find_child("GhostLabel", true, false) as Label
	if gimg:
		var art_id := Index.deck_art_id(_drag_card.id)
		if _drag_card.art_source == "archive" and _drag_card.has_archive_art:
			ShowPrint.render_card(gimg, art_id, true)
		else:
			ShowPrint.render_card(gimg, "")
			gimg.texture = CardDatabase.get_art_texture(_drag_card)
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
	if has_node("TouchChoices"):
		return
	if event.is_action_pressed(&"ui_cancel"):
		if _dialog_active(_name_dialog):
			_name_dialog.queue_free()
		elif _dialog_active(_saved_dialog):
			_saved_dialog.queue_free()
		elif import_dialog.visible:
			import_dialog.hide()
		elif _dialog_active(_zoom_layer):
			_zoom_layer.queue_free()
		elif _drag_card:
			_drag_active = false
			_drag_touch = -1
			_finish_visual_drag(Vector2.ZERO)
		else:
			return
		get_viewport().set_input_as_handled()
		return
	if _drag_touch >= 0:
		if event is InputEventMouse:
			return
		if event is InputEventScreenTouch and event.index == _drag_touch and not event.pressed:
			_drag_touch = -1
			if event.canceled:
				_drag_active = false
			_finish_visual_drag(event.position)
			return
	if _drag_card == null:
		return
	if event is InputEventMouseMotion:
		var mpos: Vector2 = event.position
		if not _drag_active:
			var delta: Vector2 = mpos - _drag_origin
			if delta.length() >= 14.0:
				_start_visual_drag(mpos)
		if _drag_active and _drag_ghost:
			_drag_ghost.position = mpos - _drag_ghost.size * 0.5
	elif event is InputEventScreenDrag and event.index == _drag_touch:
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
		_finish_visual_drag(event.position)
