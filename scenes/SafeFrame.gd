extends Control
## Place controls inside this frame. Leave full-bleed art outside it.

## The project uses a 1920 × 1080 letterboxed canvas. Browser backbuffers
## include devicePixelRatio, while a finger target is measured in CSS pixels.
static func touch_target(view: Viewport) -> float:
	var area := view.get_visible_rect().size
	if OS.has_feature("web"):
		var result: Variant = JavaScriptBridge.eval("""
			(() => {
				const canvas = document.querySelector('canvas')
				if (!canvas || !(navigator.maxTouchPoints > 0)) return 0
				return Math.min(canvas.clientWidth / 1920, canvas.clientHeight / 1080)
			})()
		""")
		if result and float(result) > 0.0:
			return minf(144.0, ceilf(48.0 / float(result)))
		return 0.0
	if not OS.has_feature("mobile") and not DisplayServer.is_touchscreen_available():
		return 0.0
	var screen := Vector2(view.get_window().size)
	var scale := minf(screen.x / maxf(area.x, 1.0), screen.y / maxf(area.y, 1.0))
	var density := float(DisplayServer.screen_get_dpi()) / 160.0 if OS.has_feature("mobile") else 1.0
	return minf(144.0, ceilf(48.0 * density / maxf(scale, 0.1)))

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios"):
		get_viewport().size_changed.connect(_apply_insets)
		_apply_insets()

func _apply_insets() -> void:
	# The project letterboxes to 16:9. Exclude safe insets only where they
	# actually overlap the viewport, and translate physical px to canvas units.
	var screen := Rect2(DisplayServer.get_display_safe_area())
	var bounds := get_viewport_rect()
	if not screen.has_area() or not bounds.has_area():
		return
	var safe := bounds.intersection(get_viewport().get_final_transform().affine_inverse() * screen)
	if not safe.has_area():
		return
	offset_left = safe.position.x - bounds.position.x
	offset_top = safe.position.y - bounds.position.y
	offset_right = safe.end.x - bounds.end.x
	offset_bottom = safe.end.y - bounds.end.y
