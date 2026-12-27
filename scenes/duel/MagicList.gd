extends RefCounted
## 公开的在场清单。可用性由对局提供，点选只切换详情，起动仍需单独确认。
const Art := preload("res://scenes/DuelArt.gd")
const Style := preload("res://scenes/duel/DuelStyle.gd")
const Choices := preload("res://scenes/TouchChoices.gd")

static func build(parent: VBoxContainer, snapshot: Dictionary, group: ButtonGroup, first: int,
		show_card: Callable, available: Callable, touch: float) -> void:
	var spells: Array[Dictionary] = snapshot.spells
	var attached: Array[Dictionary] = snapshot.attached
	if spells.is_empty() and attached.is_empty(): return
	var fs := 35 if touch > 94 else 25
	var stats := Label.new()
	stats.text = "持续魔法  %d      附着结界  %d" % [spells.size(),attached.size()]
	stats.add_theme_font_size_override("font_size",fs)
	stats.add_theme_color_override("font_color",Style.GOLD)
	parent.add_child(stats)
	var scroll := ScrollContainer.new()
	scroll.name = "MagicScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	Choices.enable_touch_scroll(scroll)
	parent.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation",9)
	scroll.add_child(rows)
	var selection: Button
	var select: Callable
	var n := 0
	for item: Dictionary in spells+attached:
		var card: CardData = item.card
		var index: int = item.index
		if n == spells.size():
			var heading := Label.new()
			heading.text = "附着结界"
			heading.add_theme_color_override("font_color",Style.GOLD)
			heading.add_theme_font_size_override("font_size",fs)
			rows.add_child(heading)
		var ready: bool = index >= 0 and available.call(card,"magic",index)
		var row := _row(item,ready,fs,touch)
		row.name = "PileCard%d" % index if index >= 0 else "Enchantment%d" % n
		row.toggle_mode = true
		row.button_group = group
		rows.add_child(row)
		var action := show_card.bind(card,item.zone,index,item.get("generation",-1))
		Choices.on_list_tap(row,action)
		if not selection or (first >= 0 and index == first):
			selection = row
			select = action
		n += 1
	selection.button_pressed = true
	select.call()
	# 等容器完成排版，打开牌扇后排的牌时也能直接看到选中行。
	scroll.ensure_control_visible.call_deferred(selection)

static func _row(item: Dictionary, ready: bool, fs: int, touch: float) -> Button:
	var card: CardData = item.card
	var button := Button.new()
	var height := maxf(touch,fs*4.4)
	button.custom_minimum_size.y = height
	button.tooltip_text = card.id+" · "+card.card_name
	Style.button(button,fs)
	for state: String in ["pressed","hover_pressed"]:
		var box := button.get_theme_stylebox(state) as StyleBoxFlat
		box.bg_color = Color("1b3847")
		box.border_color = Style.GOLD
		box.set_border_width_all(3)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation",16)
	button.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,10)
	var art := TextureRect.new()
	art.custom_minimum_size.x = (height-20)*0.708
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.material = preload("res://assets/duel/hand_card.tres")
	row.add_child(art)
	art.texture = Art.get_art_texture(card)
	if not art.texture: Art.render(art,card.id,true)
	var text := VBoxContainer.new()
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override("separation",12)
	text.add_child(head)
	if item.index >= 0: _label(head,"#%d" % (item.index+1),fs-4,Style.GOLD)
	_label(head,card.card_name,fs,Style.LIGHT,true)
	if ready: _label(head,"可起动",fs-3,Style.CYAN)
	var line := card.effect_text.replace("\n"," ").strip_edges()
	if item.has("binding"): line = "附着于"+item.binding
	if line.is_empty(): line = card.id
	_label(text,line,fs-4,Color("bfd4e1"),true)
	button.accessibility_name = card.card_name+("，可起动" if ready else "")
	button.accessibility_description = line
	return button

static func _label(parent: Control, value: String, fs: int, color: Color, clip: bool = false) -> void:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text = value
	label.add_theme_font_size_override("font_size",fs)
	label.add_theme_color_override("font_color",color)
	if clip:
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	parent.add_child(label)
