extends RefCounted

const Art := preload("res://scenes/DuelArt.gd")
const Choices := preload("res://scenes/TouchChoices.gd")
const Style := preload("res://scenes/duel/DuelStyle.gd")
const PAGE_SIZE := 6

static func build(parent: VBoxContainer, cards: Array, group: ButtonGroup, show_detail: Callable, touch_size: float, font_size: int) -> void:
	var caption := Label.new()
	caption.name = "RemovedCount"
	caption.modulate = Color("#efc481")
	caption.add_theme_font_size_override("font_size",font_size+2)
	parent.add_child(caption)
	if cards.is_empty():
		caption.text = "移出游戏    0 张"
		return
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y = 240
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	Choices.enable_touch_scroll(scroll)
	parent.add_child(scroll)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",10)
	scroll.add_child(row)
	var navigation := HBoxContainer.new()
	navigation.alignment = BoxContainer.ALIGNMENT_CENTER
	parent.add_child(navigation)
	var previous := _nav(navigation,"RemovedPrev","上一页",touch_size,font_size)
	var next := _nav(navigation,"RemovedNext","下一页",touch_size,font_size)
	var page_count := ceili(float(cards.size())/PAGE_SIZE)
	navigation.visible = page_count > 1
	var page := {"index":0}
	var display := _show_page.bind(cards,group,show_detail,row,scroll,caption,previous,next,page,page_count,font_size)
	previous.pressed.connect(func() -> void:
		page.index -= 1
		display.call()
	)
	next.pressed.connect(func() -> void:
		page.index += 1
		display.call()
	)
	display.call()

static func _nav(parent: HBoxContainer, node_name: String, title: String, touch_size: float, font_size: int) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = title
	button.custom_minimum_size = Vector2(180,touch_size)
	Style.command(button,font_size)
	parent.add_child(button)
	return button

static func _show_page(cards: Array, group: ButtonGroup, show_detail: Callable, row: HBoxContainer, scroll: ScrollContainer, caption: Label, previous: Button, next: Button, page: Dictionary, count: int, font_size: int) -> void:
	for old: Node in row.get_children():
		row.remove_child(old)
		old.queue_free()
	scroll.scroll_horizontal = 0
	var at := clampi(int(page.index),0,count-1)
	page.index = at
	caption.text = "移出游戏    %d 张    ·    第 %d / %d 页" % [cards.size(),at+1,count]
	previous.disabled = at == 0
	next.disabled = at+1 == count
	var start := at*PAGE_SIZE
	var views: Array[Button] = []
	var ids := PackedStringArray()
	for index in range(start,mini(start+PAGE_SIZE,cards.size())):
		var card: CardData = cards[index]
		var button := Button.new()
		button.name = "PileCard%d" % index
		button.text = card.card_name
		button.tooltip_text = card.id + " · " + card.card_name
		button.accessibility_name = button.tooltip_text
		button.custom_minimum_size = Vector2(150,214)
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.toggle_mode = true
		button.button_group = group
		Style.button(button,font_size)
		row.add_child(button)
		views.append(button)
		ids.append(card.id)
		var inspect := show_detail.bind(card,"removed",index)
		Choices.on_list_tap(button,inspect)
		if index == start:
			button.button_pressed = true
			inspect.call()
	_render_page(row.get_tree(),views,ids)

static func _render_page(tree: SceneTree, views: Array[Button], ids: PackedStringArray) -> void:
	for index in views.size():
		await tree.process_frame
		var view := views[index]
		if not is_instance_valid(view) or not view.is_inside_tree(): return
		Art.render(view,ids[index],true)

static func dismiss_outside(layer: Control, panel: Control, close: Button) -> void:
	layer.gui_input.connect(func(event: InputEvent) -> void:
		if event.is_action_pressed("ui_cancel"):
			layer.accept_event()
			layer.queue_free()
			return
		var tap: bool = event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT)
		if not tap or event.pressed or event.is_canceled(): return
		var point: Vector2 = layer.get_global_transform_with_canvas() * event.position
		if panel.get_global_rect().has_point(point): return
		layer.accept_event()
		layer.queue_free()
	)
	close.grab_focus.call_deferred()
