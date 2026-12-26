extends Panel
## 公开的三个持续魔法位。空位保留原下标，整区可点，命运之海只接收数量。
signal view_requested(slot: int)

const Art := preload("res://scenes/DuelArt.gd")
const Style := preload("res://scenes/duel/DuelStyle.gd")
@onready var title: Label = $Label
var _slots: Array[TextureRect] = []
var _sea := Label.new()

func _ready() -> void:
	add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	title.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.add_theme_color_override("font_color",Color("d8e0ee"))
	_sea.name = "DestinySeaCount"
	_sea.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sea.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sea.add_theme_color_override("font_color",Color("b8d2ea"))
	_sea.add_theme_font_size_override("font_size",19)
	add_child(_sea)
	for i in 3:
		var view := TextureRect.new()
		view.name = "Spell%d" % i
		view.mouse_filter = Control.MOUSE_FILTER_IGNORE
		view.material = preload("res://assets/duel/hand_card.tres")
		view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		add_child(view)
		_slots.append(view)
	resized.connect(_arrange)
	for event: Signal in [mouse_entered,mouse_exited,focus_entered,focus_exited]:
		event.connect(queue_redraw)

func display(cards: Array, sea: int, own: bool) -> void:
	var names := PackedStringArray()
	for i in _slots.size():
		var card := cards[i] as CardData
		var view := _slots[i]
		if card: names.append(card.card_name)
		var id := card.id if card else ""
		if view.get_meta("spell_id","") == id: continue
		# 清空标识可让在途的旧图请求失效。
		view.set_meta("spell_id",id)
		view.set_meta("scan","")
		view.texture = null
		if card:
			view.texture = Art.get_art_texture(card)
			if not view.texture:
				Art.render(view,id,true)
	title.text = "魔法  %d / 3" % names.size()
	_sea.visible = sea >= 0
	_sea.text = "命运之海 %d" % sea if sea >= 0 else ""
	var area := "己方持续魔法区（点击查看或起动）" if own else "对手持续魔法区"
	tooltip_text = area + "  %d / 3" % names.size()
	if not names.is_empty(): tooltip_text += "\n"+" / ".join(names)
	if sea >= 0: tooltip_text += "\n"+_sea.text+("" if own else "（非公开）")
	accessibility_name = tooltip_text
	_arrange()

func _occupied(i: int) -> bool:
	return _slots[i].get_meta("spell_id","") != ""

func _arrange() -> void:
	if size.x < 56 or size.y < 52: return
	var compact := size.x < 198
	var fs := 26 if compact else 21
	title.add_theme_font_size_override("font_size",fs)
	title.size = Vector2(size.x,fs+19)
	var bottom := 32 if _sea.visible else 8
	_sea.position = Vector2(0,size.y-31)
	_sea.size = Vector2(size.x,29)
	var w := floorf(minf((size.x-18)/3,(size.y-title.size.y-bottom)*0.708))
	if w < 1: return
	# 窄屏的持续魔法在原位放大，保留不同卡位的中心和外侧留白。
	var step := w+6
	var mid := title.size.y+(size.y-title.size.y-bottom)*0.5
	for i in _slots.size():
		var item := _slots[i]
		var card_w := w
		if compact and _occupied(i):
			card_w = minf(w*1.52,(size.y-title.size.y-bottom)*0.68)
		item.size = Vector2(roundf(card_w),roundf(card_w/0.708))
		var x := clampf((size.x-card_w)*0.5+step*(i-1),2,size.x-card_w-2)
		item.position = Vector2(x,mid-item.size.y/2).round()
	queue_redraw()

func _draw() -> void:
	var lit := has_focus() or Rect2(Vector2.ZERO,size).has_point(get_local_mouse_position())
	var edge := Color("a6bada9c") if lit else Color("97acbf60")
	for i in _slots.size():
		var slot := _slots[i]
		var frame := slot.get_rect()
		if not frame.has_area(): continue
		draw_rect(frame,Color("03132065"))
		draw_rect(frame,Style.CYAN if _occupied(i) else edge,false,1.6,true)
		if _occupied(i) and not slot.texture:
			Style.caption(self,str(i+1),frame.get_center(),20,Style.LIGHT,frame.size.x)

# 详情保留三个格号，点空位打开时默认选择第一张在场卡。
func add_slot_list(parent: VBoxContainer, cards: Array, group: ButtonGroup, first: int, show_card: Callable, touch: float) -> void:
	if cards.count(null) == cards.size(): return
	if first >= cards.size() or (first >= 0 and not cards[first]): first = -1
	var fs := 31 if touch > 94 else 25
	for i in cards.size():
		var card := cards[i] as CardData
		var button := Button.new()
		button.name = "PileCard%d" % i
		Style.button(button,fs)
		button.custom_minimum_size.y = touch
		button.size_flags_vertical = Control.SIZE_EXPAND_FILL
		button.text = "第 %d 格     " % (i+1) + (card.card_name if card else "空位")
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.disabled = card == null
		parent.add_child(button)
		if not card: continue
		button.toggle_mode = true
		button.button_group = group
		button.tooltip_text = card.id + " · " + card.card_name
		var thumb := TextureRect.new()
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		thumb.material = _slots[i].material
		button.add_child(thumb)
		thumb.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
		thumb.offset_left = 16
		thumb.offset_right = 128
		thumb.offset_top = 10
		thumb.offset_bottom = -10
		thumb.texture = _slots[i].texture
		if not thumb.texture: Art.render(thumb,card.id,true)
		var current := StyleBoxFlat.new()
		current.bg_color = Color("193345")
		current.border_color = Style.GOLD
		current.set_border_width_all(3)
		current.set_corner_radius_all(7)
		current.set_content_margin_all(9)
		for state: String in ["pressed","hover_pressed"]:
			button.add_theme_stylebox_override(state,current)
			button.add_theme_color_override("font_"+state+"_color",Style.GOLD)
		for state: String in ["normal","hover","pressed","hover_pressed"]:
			button.get_theme_stylebox(state).content_margin_left = 145
		var select_slot := show_card.bind(card,"magic",i)
		button.pressed.connect(select_slot)
		if first == i or (first < 0 and not group.get_pressed_button()):
			button.button_pressed = true
			select_slot.call()

func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		accept_event()
		view_requested.emit(-1)
	elif (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed):
		accept_event()
		var point: Vector2 = event.position
		for i in range(_slots.size()-1,-1,-1):
			if _occupied(i) and _slots[i].get_rect().grow(3).has_point(point):
				view_requested.emit(i)
				return
		view_requested.emit(-1)
