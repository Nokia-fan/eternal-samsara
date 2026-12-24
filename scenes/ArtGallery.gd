extends ColorRect

const Illustration := preload("res://scenes/AlphaArt.gd")
const SOURCES := [preload("res://assets/ui/CB-01-reference.png"),preload("res://assets/ui/M2-52-reference.png")]
var artwork := Illustration.new()
var paused := false

func _ready() -> void:
	color = Color("07171c")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(artwork)
	artwork.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	artwork.anchor_left = 0.3125
	artwork.anchor_right = 0.6875
	var menu := VBoxContainer.new()
	add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.anchor_left = 0.044
	menu.anchor_right = 0.269
	menu.alignment = BoxContainer.ALIGNMENT_CENTER
	menu.add_theme_constant_override("separation",28)
	_text(menu,"异画鉴赏     /     CB-01",23,"e3b670")
	_text(menu,"原 种 之 影",54,"fff3d5")
	_text(menu,"执刃—阿尔法（原种）\n\n“所有的阿尔法，都克隆于她。”\n\n她伸手点向莲池。水面下，另一个阿尔法正向她抬起眼睛。\n\n非官方异画  ·  以实卡文字为灵感",22,"cadad8")
	var toggle := Button.new()
	menu.add_child(toggle)
	toggle.text = "暂停动效"
	toggle.custom_minimum_size.y = 60
	toggle.pressed.connect(func() -> void:
		paused = not paused
		artwork.animation.set_speed_scale(0.0 if paused else 1.0)
		toggle.text = "继续播放" if paused else "暂停动效"
	)
	var back := Button.new()
	menu.add_child(back)
	back.text = "返回对局"
	back.custom_minimum_size.y = 60
	back.theme_type_variation = &"Primary"
	back.pressed.connect(queue_free)
	var sources := VBoxContainer.new()
	add_child(sources)
	sources.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sources.anchor_left = 0.715
	sources.anchor_right = 0.9725
	sources.alignment = BoxContainer.ALIGNMENT_CENTER
	sources.add_theme_constant_override("separation",14)
	for i in 2:
		var face := TextureRect.new()
		face.texture = SOURCES[i]
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		face.custom_minimum_size.y = 398
		sources.add_child(face)
		var desc := _text(sources,["CB-01    原种     /     易飘扬","M2-52    执刃—阿尔法"][i],21,"e3c591")
		desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _text(parent: Container,caption: String,points: int,ink: String) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text = caption
	label.modulate = Color(ink)
	label.add_theme_font_size_override("font_size",points)
	parent.add_child(label)
	return label

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()
