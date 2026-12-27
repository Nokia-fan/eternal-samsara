extends Panel
## 最新副本在上。只复用一扇牌面的控件，拖动可以越过任意多张在场牌。
signal view_requested(slot: int)

const Art := preload("res://scenes/DuelArt.gd")
const Style := preload("res://scenes/duel/DuelStyle.gd")
const Choices := preload("res://scenes/TouchChoices.gd")
const VISIBLE_CARDS := 9
const RATIO := 0.708
@onready var title: Label = $Label
var _sea := Label.new()
var _faces: Array[TextureRect] = []
var _cards: Array[Dictionary] = []
var _board_id := 0
var _attached := 0
var _cursor := 0.0
var _snap: Tween
var _finger := -1
var _start := Vector2.ZERO
var _origin := 0.0
var _moved := false

func _ready() -> void:
	add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	clip_contents = true
	title.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	title.grow_vertical = Control.GROW_DIRECTION_END
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.add_theme_color_override("font_color",Color("d8e0ee"))
	_sea.name = "DestinySeaCount"
	_sea.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sea.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sea.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sea.add_theme_color_override("font_color",Color("b8d2ea"))
	_sea.add_theme_font_size_override("font_size",22)
	add_child(_sea)
	_sea.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in VISIBLE_CARDS:
		var face := TextureRect.new()
		face.name = "Spell%d" % i
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.material = preload("res://assets/duel/hand_card.tres")
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		face.draw.connect(_draw_edge.bind(face,i))
		add_child(face)
		_faces.push_front(face)
	resized.connect(_arrange)
	for event: Signal in [mouse_entered,mouse_exited,focus_entered,focus_exited]:
		event.connect(queue_redraw)

func display(snapshot: Dictionary, own: bool) -> void:
	var cards: Array[Dictionary] = snapshot.spells
	var sea: int = snapshot.sea
	if _board_id != snapshot.board_id or _cards != cards:
		_stop_snap()
		_finger = -1
		# 普通界面刷新不改变浏览位置。新牌到场时始终翻回最新一张。
		var current := roundi(_cursor)
		if _board_id == snapshot.board_id and not _cards.is_empty() and not cards.is_empty() and cards[0].generation <= _cards[0].generation:
			_cursor = float(maxi(0,cards.find(_cards[current])))
		else:
			_cursor = 0.0
		_cards = cards
		_board_id = snapshot.board_id
	_attached = snapshot.attached.size()
	_sea.visible = sea >= 0
	_sea.text = "命运之海 %d" % sea if sea >= 0 else ""
	title.visible = not _sea.visible
	var side := "己方" if own else "对手"
	tooltip_text = "%s持续魔法 %d 张 · 附着结界 %d 张" % [side,_cards.size(),_attached]
	if _cards.size() > 1: tooltip_text += "\n左右滑动翻看，点选查看详情"
	if _sea.visible: tooltip_text = side + _sea.text
	accessibility_name = tooltip_text
	_arrange()

func _face_art(face: TextureRect, card: CardData) -> void:
	var id := card.id if card else ""
	if face.get_meta("spell_id","") == id: return
	face.set_meta("spell_id",id)
	# 在途的旧缩略图不能覆盖复用后的控件。
	face.set_meta("scan","")
	face.texture = Art.get_art_texture(card) if card else null
	if card and not face.texture: Art.render(face,id,true)

func _arrange() -> void:
	if not is_node_ready() or size.x < 48 or size.y < 48: return
	var fs := 28 if size.x < 210 and size.y > 152 else 21
	title.add_theme_font_size_override("font_size",fs)
	title.size = Vector2(size.x,fs+11)
	title.position = Vector2.ZERO
	_show_position(_cursor)

func _show_position(value: float) -> void:
	_cursor = clampf(value,0,maxi(0,_cards.size()-1))
	var count := _cards.size()
	var current := roundi(_cursor)
	title.text = "魔法  %d" % count if current == 0 else "%d / %d" % [current+1,count]
	if not count and _attached: title.text = "结界  %d" % _attached
	accessibility_description = _cards[current].card.card_name if count else ""
	var height := maxf(1,size.y-title.size.y-19)
	var width := minf(height*RATIO,(size.x-12)/(1.0 if count < 2 else 1.55 if count == 2 else 2.06))
	var span := minf(size.x-12-width,width*1.65)
	var first := floori(_cursor)
	var fraction := _cursor-first
	# 每张露出的部分约为上一张的六成。前两道宽边能直接点选，尾部轻收。
	var spread := span*(1.0-pow(0.60,clampf(count-1-_cursor,0,VISIBLE_CARDS-1)))
	var x := (size.x-width-spread)*0.5
	var y := title.size.y+4+(height-width/RATIO)*0.5
	for i in _faces.size():
		var face := _faces[i]
		var index := first+i
		face.visible = index < count and not _sea.visible
		if not face.visible:
			_face_art(face,null)
			continue
		var depth := i-fraction
		var tail := 1.0-pow(0.60,maxf(0,depth))
		var dx := span*tail if depth >= 0 else depth*(width+x)
		face.size = Vector2(width,width/RATIO).round()
		face.position = Vector2(x+dx,y+tail*6).round()
		face.modulate = Color(1.0,1.0,1.0,1.0-fraction if i == 0 else 1.0)
		face.self_modulate = Color.WHITE.darkened(0.28*tail)
		face.set_meta("slot",_cards[index].index)
		_face_art(face,_cards[index].card)
	queue_redraw()

func _draw_edge(face: TextureRect, i: int) -> void:
	var area := Rect2(Vector2.ZERO,face.size)
	if not face.texture:
		face.draw_rect(area,Style.INK)
		Style.caption(face,"魔法",area.get_center(),16,Style.LIGHT,area.size.x)
	face.draw_rect(area.grow(1),Style.GOLD if i == VISIBLE_CARDS-1 else Color("8faabf"),false,2,true)

func _draw() -> void:
	if _sea.visible: return
	var lit := has_focus() or Rect2(Vector2.ZERO,size).has_point(get_local_mouse_position())
	if _cards.is_empty():
		var h := minf(size.y-title.size.y-12,size.x*0.53)
		if h <= 0: return
		var center := Vector2(size.x*0.5,(size.y+title.size.y)*0.5)
		var area := Rect2(center-Vector2(h*0.42,h*0.48),Vector2(h*RATIO,h))
		draw_rect(Rect2(area.position+Vector2(h*0.16,-4),area.size),Color("97acbf55"),false,1.6,true)
		draw_rect(area,Color("0b1c2adb"))
		draw_rect(area,Color("97acbf80") if not lit else Style.CYAN,false,1.6,true)
	elif _cards.size() > 1:
		var mid := title.size.y*0.53
		for direction: int in [-1,1]:
			if (direction < 0 and _cursor < 0.5) or (direction > 0 and _cursor > _cards.size()-1.5): continue
			var x := 13.0 if direction < 0 else size.x-13.0
			draw_polyline(PackedVector2Array([Vector2(x,mid-6),Vector2(x+direction*5,mid),Vector2(x,mid+6)]),Style.GOLD,2,true)
		var y := size.y-3
		var track := size.x-18
		var marker := maxf(14,track/_cards.size())
		var x := 9+_cursor/(_cards.size()-1)*(track-marker)
		draw_line(Vector2(9,y),Vector2(size.x-9,y),Color("63889880"),2)
		draw_line(Vector2(x,y),Vector2(x+marker,y),Style.CYAN if lit else Style.GOLD,3)

func _stop_snap() -> void:
	if _snap and _snap.is_valid(): _snap.kill()

func _go_to(index: int) -> void:
	_stop_snap()
	var target := float(clampi(index,0,maxi(0,_cards.size()-1)))
	if is_equal_approx(target,_cursor):
		_show_position(target)
		return
	_snap = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_snap.tween_method(_show_position,_cursor,target,0.16)

func _open(point: Vector2) -> void:
	if point.y >= 0 and point.y < title.size.y:
		if point.x <= 0.2*size.x and _cursor >= 0.5:
			_go_to(roundi(_cursor)-1)
			return
		if point.x >= 0.8*size.x and _cursor < _cards.size()-1.5:
			_go_to(roundi(_cursor)+1)
			return
	for face: TextureRect in _faces:
		if face.visible and face.get_rect().has_point(point):
			view_requested.emit(face.get_meta("slot"))
			return
	view_requested.emit(-1 if _cards.is_empty() else _cards[roundi(_cursor)].index)

func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		accept_event()
		_open(Vector2(-1,-1))
		return
	var step := 0
	if event.is_action_pressed("ui_left"): step = -1
	if event.is_action_pressed("ui_right"): step = 1
	if event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_RIGHT]: step = 1
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_LEFT]: step = -1
	if step:
		if _cards.size() > 1:
			accept_event()
			_go_to(roundi(_cursor)+step)
		return
	if event.device == InputEvent.DEVICE_ID_EMULATION: return
	var mouse := event is InputEventMouseButton or event is InputEventMouseMotion
	if not mouse and not (event is InputEventScreenTouch or event is InputEventScreenDrag): return
	if event is InputEventMouseButton and event.button_index != MOUSE_BUTTON_LEFT: return
	var pointer: int = Choices.MOUSE_POINTER if mouse else event.index
	var point: Vector2 = event.position
	var press := event is InputEventMouseButton or event is InputEventScreenTouch
	if press and event.pressed:
		if _finger != -1: return
		accept_event()
		_stop_snap()
		_finger = pointer
		_moved = false
		_origin = _cursor
		_start = point
		return
	if pointer != _finger: return
	accept_event()
	var delta := _start-point
	if delta.length() >= Choices.DRAG_THRESHOLD: _moved = true
	if _moved and absf(delta.x) >= absf(delta.y):
		_show_position(_origin+delta.x/clampf(size.x*0.42,54,96))
	if not press: return
	_finger = -1
	if event.canceled:
		_go_to(roundi(_origin))
	elif _moved or not Rect2(Vector2.ZERO,size).has_point(point):
		_go_to(roundi(_cursor))
	else:
		_go_to(roundi(_cursor))
		_open(point)
