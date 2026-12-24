extends Control

const GOLD := Color("eaca87")
var album_path := "user://album.cfg"
var album := ConfigFile.new()
var pages := VBoxContainer.new()
const AlphaArt := preload("res://scenes/AlphaArt.gd")
var results: HBoxContainer
var count: Label
const Scans := preload("res://scenes/ScanArt.gd")
var series := "M1"
var difficulty := OptionButton.new()

func _ready() -> void:
	CardDatabase.initialize()
	Scans.setup()
	var profile := _read_web_profile()
	if profile.is_empty():
		album.load(album_path)
	else:
		album_path = _album_path_for_profile(profile)
		var owned: Dictionary = JSON.parse_string(str(JavaScriptBridge.eval("JSON.stringify(window.ewAlbum || {})")))
		for code: String in owned:
			album.set_value("owned",code,int(owned[code]))
	var mat := preload("res://scenes/ArenaBackground.gd").new()
	add_child(mat)
	mat.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var art := AlphaArt.new()
	add_child(art)
	art.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	art.anchor_left = 0.47
	var shade := TextureRect.new()
	var fade := GradientTexture2D.new()
	fade.gradient = Gradient.new()
	fade.gradient.offsets = PackedFloat32Array([0,0.46,0.64,1])
	fade.gradient.colors = PackedColorArray([Color("07121eef"),Color("081827"),Color("08182718"),Color("08182700")])
	shade.texture = fade
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(pages)
	pages.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	pages.anchor_left = 0.084
	pages.anchor_right = 0.393
	pages.alignment = BoxContainer.ALIGNMENT_CENTER
	pages.add_theme_constant_override("separation",18)
	_label(pages,"E T E R N A L     S A M S A R A",25,GOLD)
	_label(pages,"永 恒 之 轮",96,Color("f7edd4"))
	_label(pages,"映界    /    实卡练习",26,Color("9ebcc8"))
	pages.add_child(HSeparator.new())
	var versus := HBoxContainer.new()
	pages.add_child(versus)
	var start := _button(versus,"人机对战",_play.bind(true))
	start.theme_type_variation = "Primary"
	start.size_flags_horizontal = SIZE_EXPAND_FILL
	versus.add_child(difficulty)
	difficulty.custom_minimum_size.x = 185
	difficulty.add_theme_font_size_override("font_size",25)
	for title: String in ["入门","标准","进阶"]:
		difficulty.add_item(title)
	difficulty.select(int(get_tree().get_meta("difficulty",1)))
	_button(pages,"单机练习",_play.bind(false))
	_button(pages,"卡组构筑",func() -> void: get_tree().change_scene_to_file("res://scenes/DeckBuilder.tscn"))
	_button(pages,"开包收藏",_packs)

func _play(auto: bool) -> void:
	get_tree().set_meta("difficulty",difficulty.selected)
	get_tree().set_meta("auto_rival",auto)
	get_tree().change_scene_to_file("res://scenes/DuelArena.tscn")

func _label(parent: Control, title: String, points: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = title
	label.modulate = tint
	label.add_theme_font_size_override("font_size",points)
	parent.add_child(label)
	return label

func _button(parent: Control, title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size = Vector2(205,84)
	button.add_theme_font_size_override("font_size",30)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(action)
	if parent == pages or parent.get_parent() == pages:
		var plaque := preload("res://assets/ui/menu-plaque.png")
		var dims := plaque.get_size()
		for state: String in ["normal","hover","pressed","hover_pressed"]:
			var skin := StyleBoxTexture.new()
			skin.texture = plaque
			skin.region_rect = Rect2(0,dims.y*0.23,dims.x,dims.y*0.50)
			skin.modulate_color = Color("ffefcc") if state == "normal" else (Color(1.35,1.25,1.1) if state == "hover" else Color("c0aa86"))
			button.add_theme_stylebox_override(state,skin)
			button.add_theme_color_override("font_"+state+"_color",Color("fff0cb"))
		button.add_theme_color_override("font_color",Color("fff0cb"))
	parent.add_child(button)
	return button

func _packs() -> void:
	var layer := ColorRect.new()
	layer.color = Color("081827")
	add_child(layer)
	layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	layer.add_child(box)
	box.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	box.anchor_left = 0.05
	box.anchor_right = 0.95
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation",32)
	count = _label(box,"",42,GOLD)
	results = HBoxContainer.new()
	results.custom_minimum_size.y = 485
	results.add_theme_constant_override("separation",18)
	box.add_child(results)
	_label(box,"免费模拟   /   主题包收录跨系列关联牌   ·   可对战卡请查看构筑",24,Color("bad2dc"))
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation",10)
	box.add_child(bar)
	_button(bar,"M1  开包",_draw_pack.bind("M1"))
	_button(bar,"M8  开包",_draw_pack.bind("M8"))
	for topic: String in Scans.THEMES:
		_button(bar,topic,_draw_pack.bind(topic))
	_button(bar,"返回",layer.queue_free)
	_button(bar,"重置收藏",_confirm_reset_album)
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

func _sync_album() -> void:
	if _read_web_profile().is_empty(): return
	var owned := {}
	if album.has_section("owned"):
		for key: String in album.get_section_keys("owned"):
			owned[key] = album.get_value("owned",key)
	JavaScriptBridge.get_interface("window").ewSave(JSON.stringify(owned))

func _draw_pack(set_id: String) -> void:
	series = set_id
	if series in Scans.THEMES:
		var found := Scans.related(series)
		if found.size() < 5:
			count.text = "此主题未收齐五张，暂不抽取"
			return
		found.shuffle()
		var selected := found.slice(0,5)
		for code: String in selected:
			album.set_value("owned",code,album.get_value("owned",code,0)+1)
		_sync_album()
		_display(selected)
		if album.save(album_path) != OK:
			count.text += "  ·  保存失败"
		return
	var pool: Array[CardData] = []
	for c: CardData in CardDatabase.get_all_cards():
		if c.id.begins_with(series+"-"):
			pool.append(c)
	pool.shuffle()
	var cards := pool.slice(0,5)
	for c: CardData in cards:
		album.set_value("owned",c.id,album.get_value("owned",c.id,0)+1)
	_sync_album()
	_display(cards)
	if album.save(album_path) != OK:
		count.text += "  ·  保存失败"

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
			_label(tile,"%s   × %d" % [title,album.get_value("owned",id)],20,GOLD).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			var flip := tile.create_tween()
			flip.tween_interval(0.20 + i*0.17)
			flip.tween_callback(func() -> void: art.pivot_offset = art.size*0.5)
			flip.tween_property(art,"scale:x",0.02,0.16)
			flip.tween_callback(func() -> void:
				if item is CardData:
					art.texture = CardDatabase.get_art_texture(item)
				else:
					Scans.render(art,id)
			)
			flip.tween_property(art,"scale:x",1.0,0.27).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tile.modulate.a = 0
		tile.create_tween().tween_property(tile,"modulate:a",1.0,0.28).set_delay(i*0.09)
