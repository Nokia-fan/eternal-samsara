extends Control
## 手牌位置随容器排版。超出宽度才出现翻页键，保留卡牌本身的拖放手势。
const Style := preload("res://scenes/duel/DuelStyle.gd")
@onready var scroll: ScrollContainer = $HandScroll
@onready var cards: HBoxContainer = $HandScroll/HandContainer
@onready var previous: Button = $Previous
@onready var next: Button = $Next
var _slide: Tween
var _arc := Curve2D.new()
var _base_width := 0.0
var _extension := 0.0

func _ready() -> void:
	_arc.add_point(Vector2(0,26),Vector2.ZERO,Vector2(320,-43))
	_arc.add_point(Vector2(960,26),Vector2(-320,-43))
	cards.sort_children.connect(_fan)
	for button: Button in [previous,next]:
		var direction := -1 if button==previous else 1
		button.accessibility_name = button.tooltip_text
		Style.button(button,20)
		button.pressed.connect(_page.bind(direction))
		button.draw.connect(_arrow.bind(button,direction))
	var bar := scroll.get_h_scroll_bar()
	bar.value_changed.connect(func(_value: float) -> void: _range_changed())
	bar.changed.connect(_range_changed)

func configure(target: float, base_width: float, extension: float) -> void:
	_base_width = base_width
	_extension = extension
	fit(target)

func fit(target: float) -> void:
	var n := cards.get_child_count()
	if _base_width > 0:
		size.x = clampf(148*n+24,_base_width,_base_width+_extension)
	var width := clampf(144.0+(size.y-266)*0.48,144.0,182.0)
	if n >= 2:
		width = minf(width,maxf(144.0,size.x/n))
	var separation := clampi(floori((size.x-n*width-22)/maxi(n-1,1)),maxi(-52,ceili(target-width)),16)
	var overflow := n*width+maxi(n-1,0)*separation > size.x
	var margin := target+8 if overflow else 0.0
	scroll.clip_contents = overflow
	scroll.offset_left = margin
	scroll.offset_right = -margin
	for button: Button in [previous,next]:
		button.visible = overflow
		button.size = Vector2(target,target)
		button.position = Vector2(0 if button==previous else size.x-target,(size.y-target)*0.5)
	if not overflow:
		if _slide: _slide.kill()
		scroll.scroll_horizontal = 0
	cards.add_theme_constant_override("separation",separation)
	for card: CardView in cards.get_children():
		card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		card.custom_minimum_size = Vector2(width,roundf(width*1.456))
		card.pivot_offset = card.custom_minimum_size/2
	_range_changed()

func _fan() -> void:
	var count := cards.get_child_count()
	for i in count:
		var t := (i+0.5)/count
		var card := cards.get_child(i) as CardView
		card.rotation_degrees = (t-0.5)*(5 if scroll.clip_contents else 13)
		card.position.y = (cards.size.y-card.size.y)*0.5+_arc.sample_baked(_arc.get_baked_length()*t).y

func reveal(card: CardView) -> void:
	if not scroll.clip_contents: return
	var start := scroll.scroll_horizontal
	var end := start+scroll.size.x
	var right := card.position.x+card.size.x
	if card.position.x < start:
		_scroll_to(card.position.x)
	elif right > end:
		_scroll_to(right-scroll.size.x)

func _page(direction: int) -> void:
	var bar := scroll.get_h_scroll_bar()
	var distance := maxf(144,bar.page-144)
	_scroll_to(bar.value+direction*distance)

func _scroll_to(offset: float) -> void:
	if _slide: _slide.kill()
	var bar := scroll.get_h_scroll_bar()
	var to := clampf(offset,0,bar.max_value-bar.page)
	_slide = create_tween()
	_slide.tween_property(scroll,"scroll_horizontal",roundi(to),0.19).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _range_changed() -> void:
	var bar := scroll.get_h_scroll_bar()
	previous.disabled = bar.value <= 0
	next.disabled = bar.value+bar.page >= bar.max_value-1

func _arrow(button: Button, direction: int) -> void:
	var c := button.size/2
	var d := c.x*0.19*direction
	var color := Color("637994") if button.disabled else Style.LIGHT
	button.draw_polyline(PackedVector2Array([c-Vector2(d,c.y*0.35),c+Vector2(d,0),c-Vector2(d,-c.y*0.35)]),color,4,true)
