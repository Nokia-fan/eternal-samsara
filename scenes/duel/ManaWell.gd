extends Panel
## 属性和计数共享一块可操作的法力区，辅助阅读保留完整文字。
const Style := preload("res://scenes/duel/DuelStyle.gd")
const NAMES := ["火（红）","水（蓝）","风（绿）","地（黄）","光（白）","暗（紫）","无（黑）"]
@onready var count_label := get_child(0) as Label
@onready var source_label: Label = $Label
var _counts := PackedInt32Array()
var _available := false

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	source_label.add_theme_color_override("font_color",Color("9fb0be"))
	resized.connect(queue_redraw)

func display(elements: Array, free: int, available: bool) -> void:
	_counts.resize(NAMES.size())
	_counts.fill(0)
	for value: int in elements:
		if value >= 0 and value < _counts.size():
			_counts[value] += 1
	_available = available
	var summary := PackedStringArray()
	for e in _counts.size():
		if _counts[e]:
			summary.append("%s %d" % [NAMES[e],_counts[e]])
	count_label.text = "法力  %d" % (elements.size()-elements.count(-1))
	if available:
		count_label.text += "   ·   可起动"
	count_label.add_theme_color_override("font_color",Style.CYAN if available else Style.LIGHT)
	source_label.text = "暂无灵石" if elements.is_empty() else ""
	var hint := "查看法力区" + ("并选择灵石起动" if available else "")
	if not summary.is_empty():
		hint += "\n" + "   ".join(summary)
	if free > 0:
		hint += "\n其中自由法力 %d" % free
	tooltip_text = hint
	accessibility_name = hint
	queue_redraw()

func _draw() -> void:
	if size.x < 32 or size.y < 16: return
	var frame := Rect2(Vector2(3,3),size-Vector2(6,6))
	var edge := Style.CYAN if _available else Color("99b9c653")
	draw_rect(frame,Color("134447cc") if _available else Color("05152161"))
	draw_line(frame.position,Vector2(frame.end.x,frame.position.y),edge,1.5,true)
	draw_line(Vector2(frame.position.x,frame.end.y),frame.end,edge,1.5,true)
	var n := _counts.size()-_counts.count(0)
	if n == 0: return
	var wide := n <= 3
	var span := minf(86,(size.x-16)/n)
	var x := size.x*0.5-span*(n-1)*0.5
	var radius := minf(span*(0.32 if wide else 0.51),size.y*(0.19 if wide else 0.14))
	var y := size.y*(0.699 if wide else 0.565)
	for e in _counts.size():
		if _counts[e] <= 0: continue
		var at := Vector2(x-span*0.17 if wide else x,y)
		var box := Vector2.ONE*radius
		draw_texture_rect(Style.attribute(e),Rect2((at-box).round(),(box*2).round()),false)
		var pos := Vector2(x+span*0.27,y) if wide else Vector2(x,size.y*0.81)
		var fs := clampi(roundi(span*0.35),19,29)
		Style.caption(self,str(_counts[e]),pos,fs,Color.WHITE,span*0.72)
		x += span
