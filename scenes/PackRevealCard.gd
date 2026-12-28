extends PanelContainer
## One dealt card. Loading its face never changes the result, its visibility or the album.

signal activated
signal turned

const Settings := preload("res://core/GameSettings.gd")
const Palette := preload("res://core/UITheme.gd")
const Showcase := preload("res://scenes/PrintShowcase.gd")
const Motion := preload("res://scenes/ScreenMotion.gd")
const BACK := preload("res://assets/ui/back.png")

var print_id: String
var has_image: bool
var is_new: bool
var face_up := false
var _owned: int
var _slot := Control.new()
var _face_layer := Control.new()
var _back := TextureRect.new()
var _front := TextureRect.new()
var _pending := Label.new()
var _title := Label.new()
var _quantity := Label.new()
var _badge := Label.new()
var _frame := StyleBoxFlat.new()
var _palette := Palette.get_palette()
var _pointer := -1
var _origin := Vector2.ZERO
var _hover := false


func prepare(index: int, id: String, available: bool, first: bool, owned: int, compact: bool) -> void:
	print_id = id
	has_image = available
	is_new = first
	_owned = owned
	name = "Draw_%02d" % (index + 1)
	accessibility_name = "翻开第 %d 张牌" % (index + 1)
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	focus_mode = FOCUS_ALL
	_frame.set_content_margin_all(8)
	_frame.set_corner_radius_all(9)
	add_theme_stylebox_override("panel", _frame)
	mouse_entered.connect(_highlight.bind(true))
	mouse_exited.connect(_highlight.bind(false))
	focus_entered.connect(_update_frame)
	focus_exited.connect(_update_frame)
	_update_frame()

	var col := VBoxContainer.new()
	col.mouse_filter = MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 6)
	add_child(col)
	_slot.size_flags_vertical = SIZE_EXPAND_FILL
	_slot.mouse_filter = MOUSE_FILTER_IGNORE
	_slot.pivot_offset_ratio = Vector2(0.5, 0.5)
	col.add_child(_slot)
	_back.name = "CardBack"
	_back.texture = BACK
	_front.name = "CardArt"
	# The scan loader shows a TextureRect when it completes, so its parent
	# owns the reveal gate even when the image was already in the cache.
	_face_layer.mouse_filter = MOUSE_FILTER_IGNORE
	_slot.add_child(_face_layer)
	_face_layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_face_layer.hide()
	for layer: TextureRect in [_front, _back]:
		layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		layer.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		layer.mouse_filter = MOUSE_FILTER_IGNORE
		var holder := _face_layer if layer == _front else _slot
		holder.add_child(layer)
		layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_pending.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pending.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pending.mouse_filter = MOUSE_FILTER_IGNORE
	_pending.add_theme_font_size_override("font_size", 22)
	_pending.hide()
	_slot.add_child(_pending)
	_pending.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

	var caption := HBoxContainer.new()
	caption.alignment = BoxContainer.ALIGNMENT_CENTER
	caption.add_theme_constant_override("separation", 8)
	caption.mouse_filter = MOUSE_FILTER_IGNORE
	col.add_child(caption)
	_title.name = "CardLabel"
	_title.clip_text = true
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title.text = "—  %02d  —" % (index + 1)
	for label: Label in [_badge, _title, _quantity]:
		label.mouse_filter = MOUSE_FILTER_IGNORE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 24 if compact else 21)
		label.add_theme_color_override("font_color", _palette.text_muted)
		caption.add_child(label)
	_badge.text = " 新 "
	_badge.add_theme_color_override("font_color", _palette.primary_text)
	var badge_bg := StyleBoxFlat.new()
	badge_bg.bg_color = _palette.accent
	badge_bg.set_corner_radius_all(4)
	_badge.add_theme_stylebox_override("normal", badge_bg)
	_badge.hide()
	_quantity.hide()

	# Fetch the small face only after a successful tear. A late thumbnail can
	# fill this tile but must never uncover it or run the reflection twice.
	if has_image:
		_front.set_meta(&"on_tex_loaded", _on_face_loaded)
		var thumb := OS.has_feature("web") or FileAccess.file_exists("res://thumbs/" + id + ".webp")
		Showcase.render_card(_front, id, thumb)


func back_rect() -> Rect2:
	return _back.get_global_rect()


func flip() -> void:
	if face_up:
		return
	if Settings.get_val("reduce_motion", false):
		_reveal()
		return
	var turn := Motion.tween(_slot)
	turn.tween_property(_slot, "scale:x", 0.02, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	turn.tween_callback(_reveal)
	turn.tween_property(_slot, "scale:x", 1.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _reveal() -> void:
	face_up = true
	_back.hide()
	_title.text = Showcase.printed_title(print_id)
	_title.add_theme_color_override("font_color", _palette.text)
	_quantity.text = "×%d" % _owned
	_quantity.show()
	_badge.visible = is_new
	accessibility_name = "%s  %s  %s  共 %d 张" % [print_id, _title.text, "新收录" if is_new else "", _owned]
	tooltip_text = accessibility_name
	if not has_image:
		mouse_default_cursor_shape = CURSOR_ARROW
	_pending.text = print_id + ("\n点按查看原图" if has_image else "\n原图待补")
	_pending.show()
	_on_face_loaded()
	_update_frame()
	turned.emit()


func _on_face_loaded(_texture: Texture2D = null) -> void:
	if not face_up or not _front.texture or _face_layer.visible:
		return
	_pending.hide()
	_face_layer.show()
	if is_new:
		Motion.new_print(_front)


func _highlight(inside: bool) -> void:
	_hover = inside
	_update_frame()


func _update_frame() -> void:
	var active := has_focus() or _hover
	var first := face_up and is_new
	_frame.bg_color = _palette.btn_hover if active else _palette.panel_elevated if first else _palette.panel_bg
	_frame.border_color = _palette.accent_bright if active else _palette.accent_soft if first else _palette.border
	_frame.set_border_width_all(3 if active else 1)


func _gui_input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event.is_action_pressed(&"ui_accept"):
		accept_event()
		activated.emit()
		return
	if not (event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT)):
		return
	accept_event()
	var index: int = event.index if event is InputEventScreenTouch else -2
	if event.is_pressed() and _pointer == -1:
		_pointer = index
		_origin = event.position
	elif not event.is_pressed() and _pointer == index:
		_pointer = -1
		if not event.canceled and _origin.distance_to(event.position) < 24.0 and Rect2(Vector2.ZERO, size).has_point(event.position):
			grab_focus()
			activated.emit()
