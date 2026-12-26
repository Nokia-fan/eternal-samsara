extends Control
## 生命条与直击目标共用同一热区，指向玩家的操作不依赖角色肖像。
const Style := preload("res://scenes/duel/DuelStyle.gd")
@export var opponent := false
@onready var life := get_child(0) as Label

var _health := 30
var _target_hint := ""
var _target_valid := false

func _ready() -> void:
	life.add_theme_font_override("font",Style.DISPLAY)
	life.add_theme_color_override("font_color",Color.WHITE)
	resized.connect(_arrange)
	_arrange()

func _arrange() -> void:
	var tight := size.x < 198
	var fs := 42 if tight else 38
	life.add_theme_font_size_override("font_size",fs)
	var middle := Vector2(size.x*(0.79 if _target_hint else 0.52),size.y*0.5-8)
	if tight:
		middle = Vector2(size.x*0.5,size.y*0.57)
	life.position = (middle - Vector2(40,28)).round()
	life.size = Vector2(80,56)
	queue_redraw()

func update_life(value: int, active: bool) -> void:
	_health = value
	life.add_theme_color_override("font_color",Color.WHITE if active else Color("dce4e9"))
	life.text = str(value)
	accessibility_name = ("对手" if opponent else "己方") + "生命 %d / 30" % value
	queue_redraw()

func show_target(hint: String, valid: bool) -> void:
	if _target_hint == hint and _target_valid == valid: return
	_target_hint = hint
	_target_valid = valid
	_arrange()

func _draw() -> void:
	if size.x <= 32 or size.y <= 40: return
	var tint := Style.CORAL if opponent else Style.CYAN
	var tight := size.x < 198
	var side := "对手" if opponent else "己方"
	var y := size.y*0.5-8
	if not _target_hint.is_empty():
		# 只在自己的热区内给出直击或护卫提示，避免覆盖下一排牌库。
		var area := Rect2(0,1,size.x,roundf(size.y*0.36)) if tight else Rect2(4,y-20,size.x*0.6,40)
		draw_rect(area,Color("a5382c") if _target_valid else Color("1d476a"))
		Style.caption(self,_target_hint,area.get_center(),23,Color.WHITE,area.size.x)
		if _target_valid:
			draw_rect(Rect2(Vector2.ONE,size-Vector2.ONE*2),Style.CORAL,false,2.5,true)
	elif tight:
		Style.caption(self,side,Vector2(size.x/2,size.y*0.2),27,tint,size.x)
	else:
		Style.caption(self,side,Vector2(size.x*0.19,y),23,tint,74)
		Style.caption(self,"/ 30",Vector2(size.x*0.825,y+4),21,Color("c5ced4"),70)
	var bar := Rect2(10,size.y-20 if tight else y+30,size.x-20,9)
	draw_rect(bar.grow(2),Color("071017df"))
	draw_rect(bar,Color("36485599"))
	bar.size.x *= clampf(_health/30.0,0,1)
	if bar.has_area():
		Style.gradient(self,bar,tint,Color("dd4748") if opponent else Color("1aa981"))
