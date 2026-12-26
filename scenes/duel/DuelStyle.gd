extends RefCounted
## 牌面共用 V3.3 卡背和原卡属性纹章。界面只用细线和浅底区分可操作项。

const GOLD := Color("e2bd76")
const LIGHT := Color("eff5f6")
const CYAN := Color("78e4cb")
const CORAL := Color("ff9488")
const INK := Color("091622")
# 仅用于字表固定的短标题。卡名与卡文由完整字库显示。
const DISPLAY := preload("res://assets/duel/duel-title.otf")
const CARD_BACK := preload("res://assets/ui/back.png")
const ATTRIBUTES := preload("res://assets/duel/attributes.webp")
static var _symbols: Dictionary[int,AtlasTexture] = {}

static func attribute(element: int) -> AtlasTexture:
	if element < 0 or element > Enums.Element.NEUTRAL:
		return null
	if not _symbols.has(element):
		var icon := AtlasTexture.new()
		icon.atlas = ATTRIBUTES
		var edge := ATTRIBUTES.get_height()
		icon.region = Rect2(element*edge,0,edge,edge)
		icon.filter_clip = true
		_symbols[element] = icon
	return _symbols[element]

static func dialog(panel: PanelContainer, padding: int = 36) -> void:
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("0c1925fd")
	frame.border_color = Color("678292")
	frame.set_border_width_all(2)
	frame.set_corner_radius_all(9)
	frame.shadow_color = Color("010810bb")
	frame.shadow_size = 16
	frame.set_content_margin_all(padding)
	panel.add_theme_stylebox_override("panel",frame)

static func stroke(canvas: CanvasItem, path: PackedVector2Array, color: Color, width: float = 1.5) -> void:
	var outline := path.duplicate()
	outline.append(path[0])
	canvas.draw_polyline(outline, color, width, true)

static func gradient(canvas: CanvasItem, area: Rect2, top: Color, bottom: Color) -> void:
	var a := area.position
	var b := area.end
	canvas.draw_polygon(PackedVector2Array([a,Vector2(b.x,a.y),b,Vector2(a.x,b.y)]),
		PackedColorArray([top,top,bottom,bottom]))

static func caption(canvas: Control, text: String, center: Vector2, font_size: int, ink: Color, width: float, face: Font = null) -> void:
	var font := face if face else canvas.get_theme_default_font()
	var start := center + Vector2(-width/2,(font.get_ascent(font_size)-font.get_descent(font_size))/2)
	canvas.draw_string(font,start,text,HORIZONTAL_ALIGNMENT_CENTER,width,font_size,ink)

static func command(target: Button, font_size: int = 21, accent: bool = false) -> void:
	button(target,font_size,accent)

static func primary(target: Button, font_size: int = 24) -> void:
	button(target,font_size,true)
	for state: String in ["normal","hover","pressed","hover_pressed"]:
		var style := target.get_theme_stylebox(state) as StyleBoxFlat
		style.bg_color = GOLD if state == "normal" else (Color("ffda8d") if state == "hover" else Color("dca24a"))
		style.border_color = Color("ffe4a2")
		target.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",Color("261e0e"))

static func button(target: Button, font_size: int = 21, accent: bool = false) -> void:
	target.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	target.add_theme_font_size_override("font_size",font_size)
	target.add_theme_color_override("font_color",GOLD if accent else Color("e4edf3"))
	target.add_theme_color_override("font_hover_color",Color("fff4d9"))
	target.add_theme_color_override("font_pressed_color",Color.WHITE)
	target.add_theme_color_override("font_disabled_color",Color("8696a3"))
	target.add_theme_color_override("font_hover_pressed_color",LIGHT)
	for state: String in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
		var style := StyleBoxFlat.new()
		var lit := state in ["hover","hover_pressed","pressed","focus"]
		style.bg_color = Color("23465b") if lit else Color("162938eb")
		style.border_color = LIGHT if lit else (Color(GOLD,0.77) if accent else Color("486477"))
		if state == "disabled":
			style.bg_color = Color("0d1f2ab8")
			style.border_color = Color("283c4c")
		if state == "focus":
			style.draw_center = false
		style.set_corner_radius_all(7)
		style.set_content_margin_all(5)
		style.set_border_width_all(2 if lit else 1)
		target.add_theme_stylebox_override(state,style)

## 堆叠时只画公开的统一卡背，数量由控件旁的文字报告。
static func deck(canvas: Control, center: Vector2, height: float, count: int) -> void:
	var span := (CARD_BACK.get_size() * height / CARD_BACK.get_height()).round()
	var dest := Rect2((center-span/2).round(),span)
	if count == 0:
		canvas.draw_rect(dest,Color("8ea8b35a"),false,1.5)
		return
	for k in range(mini(2,count-1),-1,-1):
		var area := Rect2(dest.position+Vector2(-4,3)*k,span)
		canvas.draw_rect(area.grow(1.5),Color("040a11cc"))
		canvas.draw_texture_rect(CARD_BACK,area,false,Color.WHITE if k == 0 else Color("b4b3ad"))
