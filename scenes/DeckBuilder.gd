class_name DeckBuilder
extends Control

const Enums = preload("res://core/Enums.gd")
const CardData = preload("res://core/CardData.gd")
const CardDatabase = preload("res://data/cards/CardDatabase.gd")
const DeckManager = preload("res://core/DeckManager.gd")
const CardViewScene = preload("res://scenes/CardView.tscn")
const CardView = preload("res://scenes/CardView.gd")

# 当前构筑数据
var current_deck_name: String = "新建卡组"
var main_deck_ids: Array[String] = []
var extra_deck_ids: Array[String] = []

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
var series := OptionButton.new()
var threshold := OptionButton.new()
var ordering := OptionButton.new()
var amount := Label.new()
var indexed: Array[String] = ["","M1","M8","EL"]
var page := 0
var pager := HBoxContainer.new()
var previous := Button.new()
var following := Button.new()

func _init_search() -> void:
	Scans.setup()
	var toolbar := HBoxContainer.new()
	search_edit.custom_minimum_size.y = 54
	var edge := StyleBoxFlat.new()
	edge.bg_color = Color("0b1927")
	edge.border_color = Color("ad864e")
	edge.set_border_width_all(2)
	edge.set_content_margin_all(10)
	edge.corner_radius_top_left = 13
	edge.corner_radius_bottom_right = 13
	search_edit.add_theme_stylebox_override("normal",edge)
	search_edit.add_theme_stylebox_override("focus",edge)
	search_edit.get_parent().add_child(toolbar)
	search_edit.get_parent().move_child(toolbar,1)
	for item: String in ["可构筑","M1","M8","旧版演示","全部图鉴"]:
		series.add_item(item)
	indexed.append("*")
	for topic: String in Scans.THEMES:
		series.add_item(topic)
		indexed.append(topic)
	for special: String in ["阿尔法","同号版本","扩展实卡"]:
		series.add_item(special)
		indexed.append(special)
	for pack: String in Scans.packs:
		series.add_item(pack+" · 图鉴")
		indexed.append(pack)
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
	for b in [previous,following]:
		pager.add_child(b)
		b.custom_minimum_size.y = 48
		b.size_flags_horizontal = SIZE_EXPAND_FILL
	catalog_scroll.get_parent().add_child(pager)

func _ready() -> void:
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
	catalog_scroll.get_v_scroll_bar().value_changed.connect(_load_visible)
	catalog_grid.sort_children.connect(_load_visible,CONNECT_DEFERRED)
	# Card buttons own hover/click input; pass wheel and touch drag through to the catalog scroller.
	catalog_grid.mouse_filter = Control.MOUSE_FILTER_PASS
	catalog_scroll.gui_input.connect(_on_catalog_scroll_input)
	_init_preset_dropdown()
	_init_filter_buttons()
	_init_search()
	_wire_buttons()
	
	# 初始加载默认预设卡组
	load_preset_deck("M1 · 赤炎")
	preset_options.select(1)
	search_edit.placeholder_text = "输入卡号、卡名、特征或效果"
	_refresh_catalog()

func _init_preset_dropdown() -> void:
	preset_options.clear()
	preset_options.add_item("📋 选择预设卡组...")
	for title: String in DeckManager.get_preset_decks(): preset_options.add_item(title)
	preset_options.item_selected.connect(_on_preset_selected)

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
		_refresh_catalog()
	)

func _wire_buttons() -> void:
	$TopBar/BtnBackToArena.pressed.connect(_on_back_to_arena_pressed)
	$TopBar/BtnStartDuel.pressed.connect(_on_start_duel_pressed)
	
	$MainLayout/MiddleCol/DeckHeader/Row1/BtnSave.pressed.connect(_on_save_pressed)
	$MainLayout/MiddleCol/DeckHeader/Row1/BtnLoad.pressed.connect(_on_load_pressed)
	$MainLayout/MiddleCol/DeckHeader/Row1/BtnNew.pressed.connect(_on_new_deck_pressed)
	$MainLayout/MiddleCol/DeckHeader/Row2/BtnExportCode.pressed.connect(_on_export_code_pressed)
	$MainLayout/MiddleCol/DeckHeader/Row2/BtnImportCode.pressed.connect(_on_import_code_pressed)
	
	btn_add_main.pressed.connect(_on_add_to_main_pressed)
	btn_add_extra.pressed.connect(_on_add_to_extra_pressed)
	
	btn_confirm_import.pressed.connect(_on_confirm_import_pressed)
	btn_cancel_import.pressed.connect(func(): import_dialog.visible = false)
	
	deck_name_edit.text_changed.connect(func(new_name: String):
		current_deck_name = new_name.strip_edges()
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

func _load_visible(_value: float = 0.0) -> void:
	var start := catalog_scroll.scroll_vertical-190.0
	var limit := start+catalog_scroll.size.y+380.0
	for button: Button in catalog_grid.get_children():
		if button.is_queued_for_deletion() or not button.has_meta("face"): continue
		if button.position.y+button.size.y < start or button.position.y > limit:
			if button.icon: button.icon = null
		elif not button.icon:
			button.icon = load(button.get_meta("face"))

func _on_catalog_scroll_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var step := -1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1
		catalog_scroll.scroll_vertical = clampi(catalog_scroll.scroll_vertical + step * 72, 0, int(catalog_scroll.get_v_scroll_bar().max_value))
		accept_event()
	elif event is InputEventScreenDrag:
		catalog_scroll.scroll_vertical = clampi(catalog_scroll.scroll_vertical - int(event.relative.y), 0, int(catalog_scroll.get_v_scroll_bar().max_value))
		accept_event()

func _refresh_catalog(next_page: int = 0) -> void:
	catalog_scroll.scroll_vertical = 0
	for child in catalog_grid.get_children():
		catalog_grid.remove_child(child)
		child.queue_free()
	var pack := indexed[series.selected]
	var archive := series.selected >= 4 and pack != "扩展实卡"
	if series.selected == 0 and not filter_search.is_empty() and not CardDatabase.get_all_cards().any(_matches_filter):
		archive = true
		pack = "*"
	for control: Control in [element_filter_bar,type_filter_bar,threshold,ordering]:
		control.visible = not archive
	pager.visible = archive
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
		_scan_results(pack,next_page)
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
	amount.text = " %d 张" % all_cards.size()
	for card: CardData in all_cards:
		# 创建卡牌概览卡片
		var card_btn := Button.new()
		card_btn.custom_minimum_size = Vector2(126, 173)
		card_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card_btn.text = "%s\n[%s]\n%s" % [card.card_name, card.rarity, _get_card_type_text(card.card_type)]
		card_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if CardData.is_print_id(card.id):
			card_btn.text = ""
			card_btn.icon = CardDatabase.get_art_texture(card)
			card_btn.expand_icon = true
			card_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			card_btn.add_theme_color_override("icon_normal_color",Color.WHITE)
			card_btn.add_theme_color_override("icon_hover_color",Color.WHITE)
			card_btn.add_theme_color_override("icon_pressed_color",Color.WHITE)
			card_btn.set_meta("face",card.art_path)
			card_btn.tooltip_text = card.id + " " + card.card_name
			if card_btn.icon == null:
				card_btn.text = card.card_name + "\n卡图待载入"
		_apply_card_button_style(card_btn, card.primary_element)
		
		card_btn.pressed.connect(func():
			_inspect_card(card)
		)
		
		card_btn.mouse_filter = Control.MOUSE_FILTER_PASS
		catalog_grid.add_child(card_btn)
	
	if not all_cards.is_empty():
		_inspect_card(all_cards[0])
	else:
		_empty()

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
			if _contains_words(id+" "+str(Scans.terms.get(id,""))+hint):
				ids.append(id)
	var pages := maxi(1,ceili(ids.size()/15.0))
	page = clampi(next,0,pages-1)
	amount.text = " %d 张   %d / %d" % [ids.size(),page+1,pages]
	previous.disabled = page == 0
	following.disabled = page+1 >= pages
	for id: String in ids.slice(page*15,page*15+15):
		var button := Button.new()
		button.text = id
		button.tooltip_text = id
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.expand_icon = true
		button.custom_minimum_size = Vector2(126,230)
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.pressed.connect(_inspect_scan.bind(id))
		button.mouse_filter = Control.MOUSE_FILTER_PASS
		catalog_grid.add_child(button)
		Scans.render(button,id)
	if not ids.is_empty():
		_inspect_scan(ids[page*15])
	else:
		_empty()

func _inspect_scan(id: String) -> void:
	_empty()
	var playable := CardDatabase.get_card(id)
	btn_add_main.get_parent().visible = playable != null
	if playable:
		_inspect_card(playable)
		insp_type_rarity.text = "可构筑 · "+id
		return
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
	if series.selected == 0 and not CardData.is_print_id(card.id): return false
	var pack := indexed[series.selected]
	if pack == "扩展实卡":
		if not CardData.is_print_id(card.id) or card.id.get_slice("-",0) in ["M1","M8"]: return false
	elif pack != "" and card.id.get_slice("-",0) != pack:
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
		preview.tooltip_text = PrintDuel.support(card)
	insp_flavor.visible = not card.flavor_text.is_empty()
	insp_flavor.add_theme_color_override("font_color",Color("ebcd93"))
	insp_flavor.add_theme_font_size_override("font_size",20)
	
	# 根据卡类调整添加按钮状态
	if card.card_type == Enums.CardType.MANA_STONE or card.card_type == Enums.CardType.FORMATION or card.is_extra_deck:
		btn_add_main.disabled = true
		btn_add_main.text = "🚫 不可放入主卡组"
		btn_add_extra.disabled = false
		btn_add_extra.text = "➕ 加入额外卡组"
	else:
		btn_add_main.disabled = false
		btn_add_main.text = "➕ 加入主卡组"
		btn_add_extra.disabled = true
		btn_add_extra.text = "🚫 不可放入额外卡组"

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
	
	# 同名卡检查
	var current_count: int = _copies(main_deck_ids,inspected_card)
	var max_allowed: int = 1 if inspected_card.is_deck_unique else DeckManager.MAX_COPIES_PER_CARD
	if current_count >= max_allowed:
		_show_toast("⚠️ 【%s】已达到最多携带限制 (%d 张)！" % [inspected_card.card_name, max_allowed])
		return
	
	main_deck_ids.append(inspected_card.id)
	_refresh_deck_views()

func _on_add_to_extra_pressed() -> void:
	if inspected_card == null:
		return
	if extra_deck_ids.size() >= DeckManager.MAX_EXTRA_DECK_SIZE:
		_show_toast("⚠️ 额外卡组已达 15 张上限！")
		return
	
	extra_deck_ids.append(inspected_card.id)
	_refresh_deck_views()

func _refresh_deck_views() -> void:
	deck_name_edit.text = current_deck_name
	
	# 刷新主卡组列表
	for c in main_deck_container.get_children():
		c.queue_free()
	
	var main_counts: Dictionary = {}
	for id_val in main_deck_ids:
		main_counts[id_val] = main_counts.get(id_val, 0) + 1
	
	for card_id in main_counts:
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
	
	for card_id in extra_counts:
		var card: CardData = CardDatabase.get_card(card_id)
		if card != null:
			var row := _create_deck_card_row(card, extra_counts[card_id], false)
			extra_deck_container.add_child(row)
	
	# 更新 Tab 标签计数
	deck_tabs.set_tab_title(0, "主卡组 (%d / 50-60)" % main_deck_ids.size())
	deck_tabs.set_tab_title(1, "额外卡组 (%d / 7-15)" % extra_deck_ids.size())
	
	# 校验合法性并更新徽章
	var val_report: Dictionary = DeckManager.validate_deck(main_deck_ids, extra_deck_ids)
	if val_report.is_legal:
		legality_badge.text = "✅ 卡组合法 (主卡: %d / 额外: %d)" % [val_report.main_count, val_report.extra_count]
		legality_badge.set("theme_override_colors/font_color", Color(0.3, 1.0, 0.4))
	else:
		var first_err: String = val_report.errors[0] if not val_report.errors.is_empty() else "不合规"
		legality_badge.text = "⚠️ %s (主卡: %d)" % [first_err, val_report.main_count]
		legality_badge.set("theme_override_colors/font_color", Color(1.0, 0.4, 0.4))

func _create_deck_card_row(card: CardData, count: int, is_main: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	
	# 卡名与费用
	var lbl := Label.new()
	lbl.text = "%s   %s" % [card.rarity,card.card_name]
	lbl.clip_text = true
	lbl.tooltip_text = lbl.text + "  " + _format_card_threshold(card)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	lbl.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed:
			_inspect_card(card)
	)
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
		if _copies(target_list,c_card) >= max_allowed:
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
	load_preset_deck(preset_options.get_item_text(index))
	var first := CardDatabase.get_card(main_deck_ids[0])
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
	series.select(maxi(0,indexed.find(first.id.get_slice("-",0))))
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
		_refresh_deck_views()


func _on_new_deck_pressed() -> void:
	current_deck_name = "未命名卡组"
	main_deck_ids.clear()
	extra_deck_ids.clear()
	_refresh_deck_views()
	_show_toast("已创建空白新卡组")

func _on_save_pressed() -> void:
	if current_deck_name.is_empty():
		current_deck_name = "未命名卡组"
	var ok: bool = DeckManager.save_deck_to_file(current_deck_name, main_deck_ids, extra_deck_ids)
	if ok:
		_show_toast("💾 卡组【%s】已保存至当前卡组目录" % current_deck_name)
	else:
		_show_toast("❌ 卡组保存失败")

func _on_load_pressed() -> void:
	var saved_list: Array[String] = DeckManager.list_saved_decks()
	if saved_list.is_empty():
		_show_toast("暂无本地已保存卡组")
		return
	# 加载第一个已存卡组 (或当前同名)
	var load_name: String = saved_list[0]
	if saved_list.has(current_deck_name):
		load_name = current_deck_name
	var data: Dictionary = DeckManager.load_deck_from_file(load_name)
	if data.success:
		current_deck_name = data.deck_name
		main_deck_ids.clear()
		for id_v in data.main: main_deck_ids.append(str(id_v))
		extra_deck_ids.clear()
		for id_v in data.extra: extra_deck_ids.append(str(id_v))
		_refresh_deck_views()
		_show_toast("📂 成功加载本地卡组: 【%s】" % current_deck_name)

func _on_export_code_pressed() -> void:
	var code: String = DeckManager.export_deck_to_code(current_deck_name, main_deck_ids, extra_deck_ids)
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
		import_dialog.visible = false
		_refresh_deck_views()
		_show_toast("🎉 成功导入卡组: 【%s】" % current_deck_name)
	else:
		_show_toast("❌ 导入失败: " + res.get("error", "格式错误"))

func _on_back_to_arena_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/Home.tscn")

func _on_start_duel_pressed() -> void:
	var val: Dictionary = DeckManager.validate_deck(main_deck_ids, extra_deck_ids)
	if not val.is_legal:
		_show_toast("⚠️ 当前卡组不符合 TCG 规则，无法开始对决！\n" + val.errors[0])
		return
	
	# 保存当前使用的卡组为活动卡组
	if not DeckManager.save_deck_to_file("__active_duel_deck__", main_deck_ids, extra_deck_ids):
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
