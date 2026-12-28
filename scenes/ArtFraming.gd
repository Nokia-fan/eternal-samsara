extends Control

const FOCUS_PATH := "res://data/cards/focus.json"
static var focus: Dictionary = {}
static var config := ConfigFile.new()
static var path := ""

static func _ensure_loaded() -> void:
	if path.is_empty():
		path = DeckManager._decks_dir().trim_suffix("/") + "_framing.cfg"
		if FileAccess.file_exists(path):
			config.load(path)
		focus = JSON.parse_string(FileAccess.get_file_as_string(FOCUS_PATH))

static func has_slot_override(id: String) -> bool:
	_ensure_loaded()
	return config.has_section_key("slot",id)

static func region(tex: Texture2D, mode: String, offset := Vector2.ZERO, card_id := "") -> Rect2:
	_ensure_loaded()
	# Web 归档使用 ImageTexture，资源路径为空。对战端直接传入公开卡号。
	var id := card_id if not card_id.is_empty() else tex.resource_path.get_file().get_basename()
	var dims := tex.get_size()
	var slot := mode == "slot"
	var portrait_crop := slot or mode == "background"
	# The card-face corner badges sit in the outer ~17% on each side. Keep
	# battlefield portraits within the center band so neither badge enters.
	var span := Vector2(0.62,0.32) if slot else (Vector2(0.62,0.288) if mode == "background" else Vector2(0.86,0.40))
	# 轩辕星轮保留完整头部和上身；窄幅肖像显示在战位中央，不拉伸成横向大头。
	if slot and id == "M8-01":
		span = Vector2(0.66,0.56*dims.y/dims.x)
	span *= dims.x
	var eye := float(focus.get(id,40)) / 190.0
	# Zoom into the central character art. Focal Y values place the marked
	# feature toward the lower part of this short crop, preserving hair/headroom.
	var origin := Vector2((dims.x-span.x)*0.5,eye*dims.y-span.y*(0.78 if portrait_crop else 0.36))
	if slot and id == "M8-01":
		origin.y = 0.0
	var min_origin := Vector2(0.17*dims.x,0.0) if slot and id == "M8-01" else (Vector2(0.17*dims.x,0.02*dims.y) if portrait_crop else Vector2(0.02,0.025)*dims)
	var max_origin := Vector2((0.83*dims.x-span.x),0.05*dims.y) if slot and id == "M8-01" else (Vector2(0.83*dims.x-span.x,0.55*dims.y-span.y) if portrait_crop else Vector2(0.98,0.57)*dims-span)
	# 爆锤力士的头部紧贴左侧。战位从该张实卡的剑徽下方取景，保留头盔和发光的双眼。
	if slot and id == "M1-07":
		min_origin = Vector2(0.012,0.133)*dims
		origin.x = dims.x*0.024
	origin = origin.clamp(min_origin,max_origin)
	if config.has_section_key(mode,id):
		origin = config.get_value(mode,id)*dims
	origin += offset
	origin = origin.clamp(min_origin,max_origin)
	return Rect2(origin,span)

var tex: Texture2D
var mode := ""
var delta := Vector2.ZERO
var scale_factor := 1.0
var dragging := false
var buttons := VBoxContainer.new()

func setup(texture: Texture2D) -> void:
	tex = texture
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(buttons)
	buttons.position = Vector2(80,120)
	for caption in ["战位取景","背景取景","保存位置","恢复默认","关闭"]:
		var button := Button.new()
		button.text = caption
		button.custom_minimum_size = Vector2(232,76)
		button.add_theme_font_size_override("font_size",28)
		buttons.add_child(button)
		button.pressed.connect(_choose.bind(caption))
	_choose("")

func _choose(caption: String) -> void:
	dragging = false
	match caption:
		"战位取景": mode = "slot"
		"背景取景": mode = "background"
		"保存位置","恢复默认":
			var id := tex.resource_path.get_file().get_basename()
			var rect := region(tex,mode,delta)
			if caption == "保存位置":
				config.set_value(mode,id,rect.position/tex.get_size())
			elif config.has_section_key(mode,id):
				config.erase_section_key(mode,id)
			if config.save(path) != OK:
				push_warning("取景保存失败")
				return
			mode = ""
		"关闭": get_parent().queue_free()
	delta = Vector2.ZERO
	for i in 4:
		buttons.get_child(i).visible = (i < 2) == mode.is_empty()
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if mode.is_empty() and event.pressed:
			get_parent().queue_free()
		dragging = event.pressed
	elif dragging and event is InputEventMouseMotion and not mode.is_empty():
		var r := region(tex,mode,delta + event.relative/scale_factor)
		delta = r.position-region(tex,mode).position
		queue_redraw()

func _draw() -> void:
	if mode.is_empty():
		return
	var dims := tex.get_size()
	scale_factor = minf(size.x/dims.x,size.y/dims.y)
	var r := region(tex,mode,delta)
	var dest := Rect2((size-dims*scale_factor)*0.5+r.position*scale_factor,r.size*scale_factor)
	draw_rect(Rect2(Vector2.ZERO,size),Color("020714ab"))
	draw_texture_rect_region(tex,dest,r)
	var cut := dest.size.x*0.22
	var depth := dest.size.y*0.24
	draw_colored_polygon(PackedVector2Array([dest.position,dest.position+Vector2(cut,0),dest.position+Vector2(0,depth)]),Color("020714bb"))
	draw_colored_polygon(PackedVector2Array([dest.position+Vector2(dest.size.x,0),dest.position+Vector2(dest.size.x-cut,0),dest.position+Vector2(dest.size.x,depth)]),Color("020714bb"))
	draw_rect(dest,Color("ffd684"),false,4)
	var label := "战位" if mode == "slot" else "背景"
	draw_string(ThemeDB.fallback_font,Vector2(80,455),label+" · 拖动调整",-1,-1,26)
