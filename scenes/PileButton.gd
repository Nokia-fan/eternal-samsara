extends Button
## 墓地和移出是纯计数。主牌库、额外卡组只使用公开的张数和标准卡背。
const Style := preload("res://scenes/duel/DuelStyle.gd")
enum Kind { GRAVE, REMOVED, EXTRA, DECK }
const LABELS := ["墓地","移出","额外","牌库"]
var kind: Kind = Kind.GRAVE
var _count := 0
var _caption: String = ""
var _badge: String = ""

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	flat = true
	for state: String in ["normal","disabled"]:
		add_theme_stylebox_override(state,StyleBoxEmpty.new())
	for state: String in ["hover","pressed","hover_pressed","focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("28445795")
		style.border_color = Color("8bbccbaa")
		style.set_border_width_all(1)
		style.set_corner_radius_all(6)
		if state == "focus": style.draw_center = false
		add_theme_stylebox_override(state,style)

func display(count: int, caption: String = "", badge: String = "") -> void:
	_count = count
	_caption = caption
	_badge = badge
	accessibility_name = "%s %d 张  %s" % [LABELS[kind],_count,caption]
	queue_redraw()

func _draw() -> void:
	if size.x < 24 or size.y < 16: return
	var center := size/2
	var ink := Style.LIGHT if _count > 0 or is_hovered() else Color("9bafb9")
	if kind in [Kind.GRAVE,Kind.REMOVED]:
		# 视口较小时扩大点击范围，字与计数仍在同一行。
		var fs := clampi(roundi(minf(size.x*0.212,size.y*0.29)),20,29)
		var mid := center
		if kind == Kind.GRAVE:
			var edge := Vector2(size.x+2,mid.y)
			draw_line(edge-Vector2(0,fs*0.61),edge+Vector2(0,fs*0.61),Color("acc2cb70"),1.3,true)
		Style.caption(self,"%s %d" % [LABELS[kind],_count],mid,fs,ink,size.x)
		return
	var compact := size.x < 198
	var info := "%s  %d" % [LABELS[kind],_count]
	if compact:
		var h := minf(size.y-56,101)
		Style.deck(self,Vector2(center.x+3,h/2+4),h,_count)
		if (kind == Kind.EXTRA and not _caption.is_empty()) or not _badge.is_empty():
			var badge := Rect2(2,h/2-18,size.x-4,44)
			draw_rect(badge,Color("123e3afa"))
			Style.caption(self,_caption if _badge.is_empty() else _badge,badge.get_center(),26,Color("a5f3c3"),badge.size.x)
		Style.caption(self,info,Vector2(center.x,size.y-24),26,ink,size.x)
		return
	var h := minf(size.y-19,113)
	var pos := Vector2(size.x*0.25+5,center.y-2)
	Style.deck(self,pos,h,_count)
	var text_span := size.x*0.54
	center.x = size.x*0.717
	if not _caption.is_empty():
		var fs := 19
		while fs > 15 and get_theme_default_font().get_string_size(_caption,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x > text_span:
			fs -= 1
		Style.caption(self,_caption,center+Vector2(0,20),fs,Color("c0d8e6"),text_span)
		center.y -= 17
	Style.caption(self,info,center,24,ink,text_span)
