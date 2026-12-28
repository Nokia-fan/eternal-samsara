extends Panel
## 战报和卡面共用右栏。两者切换时，实战区域和结束回合的位置保持不变。

const Style := preload("res://scenes/duel/DuelStyle.gd")
const Icons := preload("res://scenes/duel/ToolbarIcons.gd")
@onready var title: Label = $PanelTitle
@onready var mode: Label = $PhaseLabel
@onready var log_view: RichTextLabel = $LogText
@onready var tools: HBoxContainer = $Toolbar
var _preview: TextureRect
var _details: RichTextLabel
var _choices: ScrollContainer
var _see_card: Button
var _inspecting := false
var _expanded := false
var _status: Label
var _target := 72.0
var _show_usage := false
var _charged := false
var _summoned := false
var _story: Control

func _ready() -> void:
	add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	mode.add_theme_font_size_override("font_size",21)
	mode.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	mode.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mode.add_theme_color_override("font_color",Color("a2b7c4"))
	title.add_theme_color_override("font_color",Style.LIGHT)
	for b: Button in tools.get_children():
		Icons.setup(b)
	log_view.add_theme_font_size_override("normal_font_size",21)
	log_view.add_theme_color_override("default_color",Color("dae6ec"))
	log_view.add_theme_constant_override("line_separation",6)
	log_view.add_theme_constant_override("paragraph_separation",9)
	log_view.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	_status = Label.new()
	_status.name = "ActionHint"
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status.add_theme_font_size_override("font_size",20)
	_status.add_theme_color_override("font_color",Color("b7d9e0"))
	add_child(_status)
	resized.connect(arrange)

func configure(target: float) -> void:
	_target = target
	if _story: _story.configure(target)
	var compact := _target > 94.0
	log_view.add_theme_font_size_override("normal_font_size",31 if compact else 21)
	mode.add_theme_font_size_override("font_size",28 if compact else 21)
	_status.add_theme_font_size_override("font_size",27 if compact else 20)
	_details.add_theme_font_size_override("normal_font_size",32 if compact else 21)
	for b: Button in tools.get_children():
		b.add_theme_font_size_override("font_size",30 if compact else 20)
	inspect(_inspecting)

func install(art: TextureRect, details: RichTextLabel, choices: ScrollContainer, zoom: Button) -> void:
	_preview = art
	_details = details
	_choices = choices
	_see_card = zoom
	_see_card.accessibility_name = "查看大图"
	_see_card.move_to_front()
	for state: String in ["normal","hover","pressed","disabled","focus"]:
		_see_card.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	_see_card.draw.connect(_draw_zoom)
	_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child: Control in [_preview,_details,_choices,_see_card]:
		child.set_anchors_and_offsets_preset(PRESET_TOP_LEFT)
	arrange()

func mount_story(dock: Control) -> void:
	_story = dock
	add_child(dock)
	inspect(false)

func inspect(value: bool) -> void:
	_inspecting = value
	log_view.visible = not value and (_story == null or _expanded)
	if _story: _story.visible = not value and not _expanded
	mode.visible = not value and not _expanded
	_status.visible = mode.visible
	_see_card.visible = value
	if value:
		title.remove_theme_font_override("font")
	else:
		title.add_theme_font_override("font",Style.DISPLAY)
	title.add_theme_font_size_override("font_size",30 if _target > 94 else (21 if value else 25))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if value else HORIZONTAL_ALIGNMENT_LEFT
	tools.get_node("BtnBattleLog").text = "返回" if value else ("收起" if _expanded else "战报")
	arrange()

func toggle_log() -> void:
	_expanded = not _expanded
	inspect(false)

func _draw_zoom() -> void:
	var c := Vector2(_see_card.size.x-15,_see_card.size.y-22)
	_see_card.draw_circle(c,15,Color("05121fe5"))
	_see_card.draw_circle(c-Vector2(2,2),7,Style.LIGHT,false,2,true)
	_see_card.draw_line(c+Vector2(3,3),c+Vector2(10,10),Style.LIGHT,2.5,true)

func guide(text: String) -> void:
	_status.text = text

func show_usage(own_turn: bool, charged: bool, summoned: bool) -> void:
	_show_usage = own_turn
	_charged = charged
	_summoned = summoned
	arrange()

func _has_usage() -> bool:
	return _show_usage and not _expanded and not _inspecting and _target <= 94.0

func arrange() -> void:
	if not is_node_ready() or not _preview or size.x < 100 or size.y < 300: return
	var h := size.y
	var w := size.x
	var gap := 9.0
	var edge := 12.0
	var top := _target+14
	tools.position = Vector2(0,0)
	tools.size = Vector2(w,_target)
	var title_y := top
	mode.position = Vector2(w*0.52-10,title_y)
	mode.size = Vector2(w*0.48,48)
	title.position = Vector2(edge,title_y)
	title.size = Vector2(w*0.5-edge if mode.visible else w-2*edge,48)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var log_top := title_y+66
	log_view.position = Vector2(edge,log_top)
	log_view.size = Vector2(w-2*edge,h-log_top-(0 if _expanded else 124)-(78 if _has_usage() else 0))
	if _story:
		_story.position = log_view.position + Vector2(0,9)
		_story.size = log_view.size - Vector2(0,9)
	_status.position = Vector2(20,h-108)
	_status.size = Vector2(w-40,108)
	var controls_h := 0.0
	for child: Control in _choices.get_child(0).get_children():
		if child is Button:
			child.custom_minimum_size.y = maxf(_target,80)
			child.add_theme_font_size_override("font_size",29 if _target > 94 else 22)
		elif child is Label:
			child.add_theme_font_size_override("font_size",27 if _target > 94 else 19)
		controls_h += child.get_combined_minimum_size().y+7
	controls_h = minf(254,controls_h)
	var preview_h := floorf(minf(minf(h*0.537,w*1.27),h-controls_h-315-(_target-72)))
	_preview.position = Vector2(0,top+54)
	_preview.size = Vector2(w,preview_h)
	_see_card.position = _preview.position
	_see_card.size = _preview.size
	_details.position = Vector2(0,_preview.position.y+preview_h+gap)
	_details.size = Vector2(w,h-_details.position.y-controls_h-gap)
	_choices.position = Vector2(0,h-controls_h)
	_choices.size = Vector2(w,controls_h)
	queue_redraw()

func _draw() -> void:
	if size.x < 40: return
	var w := size.x
	var rule := Color("4c647588")
	draw_line(Vector2(8,_target+68),Vector2(w-8,_target+68),rule,1.5,true)
	if _inspecting or _expanded: return
	if _has_usage():
		var line_y := size.y-187
		draw_line(Vector2(9,line_y),Vector2(w-9,line_y),rule,1.3,true)
		for i in 2:
			var used := _charged if i==0 else _summoned
			var text := ("充能" if i==0 else "战魂") + ("   已用" if used else "   未用")
			var c := Vector2(w*(i+0.5)/2,line_y+38)
			var ink := Color("acbcc6") if used else Style.CYAN
			Style.caption(self,text,c,21,ink,w/2-24)
	draw_rect(Rect2(0,size.y-108,w,108),Color("142c3bbb"))
	draw_rect(Rect2(0,size.y-108,3,108),Color("69a6ab"))
