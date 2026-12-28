extends ColorRect
## A read-only sequence of the original prints behind an illustration.
## Card text and the project's interpretation are always shown separately.

const Motion := preload("res://scenes/ScreenMotion.gd")
const Scans := preload("res://scenes/ScanArt.gd")
const SafeFrame := preload("res://scenes/SafeFrame.gd")
const Palette := preload("res://core/UITheme.gd")
const Catalog := preload("res://scenes/PackCatalog.gd")
const Credits := preload("res://scenes/ArtCredits.gd")
const Settings := preload("res://core/GameSettings.gd")

var _target := 0.0
var _ids: Array[String] = []
var _index := 0
var _scan := TextureRect.new()
var _number := Label.new()
var _title := Label.new()
var _traits := Label.new()
var _flavor := Label.new()
var _provenance := Label.new()
var _credit := Label.new()
var _scan_fade: Tween
var _art_key := ""
var _annotations: Dictionary = {}
static var _notes: Dictionary = {}

static func notes(id: String) -> Dictionary:
	if _notes.is_empty():
		_notes = JSON.parse_string(FileAccess.get_file_as_string("res://data/cards/illustration_notes.json")) as Dictionary
	return _notes.get(id, {})

static func printed_title(id: String) -> String:
	var card := CardDatabase.get_card(id)
	return str(notes(id).get("title", card.card_name if card else Catalog.ARCHIVE_TITLES.get(id, id)))

static func printed_flavor(id: String) -> String:
	var comment := notes(id)
	var card := CardDatabase.get_card(id)
	var raw := card.flavor_text if card else ""
	return str(comment.get("empty", comment.get("flavor", raw))).strip_edges()

var _scroll := ScrollContainer.new()
var _previous_focus: WeakRef

static func render_card(target: TextureRect, id: String, use_thumb: bool = false) -> void:
	if not is_instance_valid(target):
		return
	if target.get_meta(&"scan", "") != id:
		target.texture = null
		target.tooltip_text = ""
	target.set_meta(&"scan", id)
	target.set_meta(&"scan_thumb", use_thumb)
	if id.is_empty():
		return
	if not OS.has_feature("web") and not use_thumb:
		var tex := CardDatabase.get_art_texture(CardDatabase.get_card(id))
		if tex:
			target.texture = tex
			target.visible = true
			return
	Scans.render(target, id, use_thumb)

static func open(parent: Control, id: String, ids: Array = [], brief: String = "", art_key: String = "",
		annotations: Dictionary = {}) -> Control:
	var layer := new()
	layer._art_key = art_key
	layer._annotations = annotations
	layer.name = "PrintShowcase"
	layer.color = Color("050a13f8")
	layer.z_index = 150
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	for item: String in ids:
		if not item.is_empty() and not layer._ids.has(item):
			layer._ids.append(item)
	if not layer._ids.has(id):
		layer._ids.push_front(id)
	layer._index = layer._ids.find(id)
	if parent.is_inside_tree():
		var focus := parent.get_viewport().gui_get_focus_owner()
		if focus:
			layer._previous_focus = weakref(focus)
	parent.add_child(layer)
	layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	layer._build(brief)
	layer._refresh()
	Motion.reveal(layer, 0.0)
	return layer

func _build(brief: String) -> void:
	_target = SafeFrame.touch_target(get_viewport())
	Palette.apply_to(self)
	var p := Palette.get_palette()
	var safe := SafeFrame.new()
	add_child(safe)
	var area := HBoxContainer.new()
	safe.add_child(area)
	area.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	area.anchor_left = 0.06
	area.anchor_right = 0.94
	area.anchor_top = 0.045
	area.anchor_bottom = 0.955
	area.add_theme_constant_override("separation", 64)
	_scan.name = "OriginalCard"
	_scan.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_scan.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_scan.size_flags_horizontal = SIZE_EXPAND_FILL
	_scan.size_flags_stretch_ratio = 0.85
	area.add_child(_scan)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 22)
	area.add_child(body)
	var head := HBoxContainer.new()
	body.add_child(head)
	_label(head, _number, 28, p.accent_bright)
	_number.size_flags_horizontal = SIZE_EXPAND_FILL
	_number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var close := _button(head, "返回", _close)
	close.name = "Close"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_child(_scroll)
	var lines := VBoxContainer.new()
	lines.size_flags_horizontal = SIZE_EXPAND_FILL
	lines.size_flags_vertical = SIZE_EXPAND_FILL
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.add_theme_constant_override("separation", 18)
	_scroll.add_child(lines)
	_label(lines, _title, 48, Color("fff9e8"))
	_label(lines, _traits, 26, p.text_muted)
	lines.add_child(HSeparator.new())
	_label(lines, Label.new(), 24, p.accent).text = "卡底小字"
	_flavor.name = "PrintText"
	_traits.name = "PrintTraits"
	_title.name = "PrintTitle"
	_label(lines, _flavor, 33, Color("fff3d6"))
	_label(lines, _provenance, 24, p.text_muted)
	_credit.name = "Identity"
	_label(lines, _credit, 27, p.accent_bright)
	if not brief.is_empty():
		lines.add_child(HSeparator.new())
		_label(lines, Label.new(), 24, p.accent).text = "画面解读"
		_label(lines, Label.new(), 29, Color("d7e1ef")).text = brief
	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 20)
	body.add_child(nav)
	nav.visible = _ids.size() > 1
	var prev := _button(nav, "上一张", _move.bind(-1))
	var next := _button(nav, "下一张", _move.bind(1))
	for button: Button in [prev, next]:
		button.size_flags_horizontal = SIZE_EXPAND_FILL
	# Keep keyboard traversal in this layer until it closes.
	var controls: Array[Button] = [close]
	if nav.visible:
		controls.append(prev)
		controls.append(next)
	for i in controls.size():
		controls[i].focus_next = controls[i].get_path_to(controls[(i + 1) % controls.size()])
		controls[i].focus_previous = controls[i].get_path_to(controls[i - 1])
		controls[i].focus_neighbor_top = controls[i].focus_previous
		controls[i].focus_neighbor_bottom = controls[i].focus_next
	close.grab_focus()

func _label(parent: Control, label: Label, points: int, ink: Color) -> Label:
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", ink)
	label.add_theme_constant_override("line_spacing", 5)
	parent.add_child(label)
	return label

func _button(parent: Control, caption: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(186, maxf(96, _target))
	button.add_theme_font_size_override("font_size", 30)
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func _refresh() -> void:
	var id := _ids[_index]
	var card := CardDatabase.get_card(id)
	var diy := CardDatabase.diy_credit(card)
	_number.text = "%s   %02d / %02d     ·     %s" % [
		"实卡" if diy.is_empty() else CardDatabase.DIY_TITLE, _index + 1, _ids.size(), id]
	_title.text = printed_title(id)
	var comment := notes(id)
	_traits.text = "  ·  ".join(comment.get("traits", card.subtypes if card else []))
	_traits.visible = not _traits.text.is_empty()
	_flavor.text = printed_flavor(id)
	if _flavor.text.is_empty():
		_flavor.text = "暂无核录，详见原卡。"
	_provenance.text = str(comment.get("note", ""))
	_provenance.visible = not _provenance.text.is_empty()
	_credit.text = diy if not diy.is_empty() else str(_annotations.get(id, Credits.for_card(_art_key, id)))
	_credit.visible = not _credit.text.is_empty()
	_scroll.scroll_vertical = 0
	render_card(_scan, id)
	if _scan_fade and _scan_fade.is_valid():
		_scan_fade.kill()
	if not bool(Settings.get_val("reduce_motion", false)):
		_scan_fade = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_scan_fade.tween_property(_scan, "modulate:a", 1.0, 0.18 * Settings.get_anim_scale()).from(0.35)
	else:
		_scan.modulate.a = 1.0

func _move(step: int) -> void:
	_index = posmod(_index + step, _ids.size())
	_refresh()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or is_queued_for_deletion():
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()
	elif event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_right"):
		get_viewport().set_input_as_handled()
		_move(-1 if event.is_action_pressed(&"ui_left") else 1)

func _close() -> void:
	if _previous_focus:
		var focus := _previous_focus.get_ref() as Control
		if focus and focus.is_visible_in_tree():
			focus.grab_focus()
	hide()
	queue_free()
