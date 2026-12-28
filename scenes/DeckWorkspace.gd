extends RefCounted
## 构筑和预组共用的主题底图、筛选样式与短反馈。

const UI := preload("res://core/UITheme.gd")
const Settings := preload("res://core/GameSettings.gd")
const Art := preload("res://scenes/Illustration.gd")
const SafeFrame := preload("res://scenes/SafeFrame.gd")
const Choices := preload("res://scenes/TouchChoices.gd")
const CardSampler := preload("res://scenes/PrintThumbnail.gdshader")

static var _print_material: ShaderMaterial
static var _touch_target := 0

## 共享同一份缩略材质，保留原始纹理供阅读和取景。
static func print_material() -> ShaderMaterial:
	if not _print_material:
		_print_material = ShaderMaterial.new()
		_print_material.shader = CardSampler
	return _print_material

## 同一窗口只在进场或窗口变化时读取一次 CSS 尺寸，不在每一张卡上跨 JS 桥。
static func measure(view: Viewport) -> void:
	_touch_target = ceili(SafeFrame.touch_target(view))

static func compact() -> bool:
	return _touch_target > 0 or DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or DisplayServer.window_get_size().x <= 1000

static func short_screen() -> bool:
	return _touch_target > 96

static func row_height() -> int:
	return maxi(_touch_target, 96 if compact() else 64)

static func resize_rows(host: Control) -> void:
	for node: Node in host.find_children("*", "Button", true, false):
		var button := node as Button
		if button.has_meta(&"deck_width"):
			button_style(button, button.get_meta(&"deck_points"))

static func backdrop(parent: Control) -> TextureRect:
	var painting := TextureRect.new()
	painting.name = "DeckBackdrop"
	painting.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	painting.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	painting.modulate.a = 0.18
	painting.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(painting)
	parent.move_child(painting, 1)
	painting.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Art.show_on(painting, UI.workspace_art(Settings.get_theme_id()))
	return painting

static func crest(bar: HBoxContainer) -> TextureRect:
	var icon := TextureRect.new()
	icon.name = "DeckCrest"
	icon.custom_minimum_size = Vector2(64, 64)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(icon)
	Art.show_on(icon, "crests/" + Settings.get_theme_id())
	return icon

static func button_style(button: Button, points: int = 22) -> void:
	if not button.has_meta(&"deck_width"):
		button.set_meta(&"deck_width", button.custom_minimum_size.x)
	button.set_meta(&"deck_points", points)
	button.custom_minimum_size.y = row_height()
	button.custom_minimum_size.x = maxf(row_height() if compact() else 0, button.get_meta(&"deck_width"))
	button.add_theme_font_size_override("font_size", maxi(25, points) if short_screen() else points)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

static func enable_touch_scroll(scroller: ScrollContainer) -> void:
	Choices.enable_touch_scroll(scroller)

static func on_list_tap(button: Button, action: Callable) -> void:
	Choices.on_list_tap(button, action)

static func filter_style(button: Button, selected: bool, ink: Color = Color.TRANSPARENT) -> void:
	var pal := UI.get_palette()
	var accent: Color = pal.accent_bright if ink == Color.TRANSPARENT else ink
	var fill: Color = pal.panel_elevated if selected else pal.panel_bg
	var edge: Color = accent if selected else Color(pal.border, 0.40)
	var box := UI._box(fill, edge, 1, 6, Vector2(4, 3))
	box.border_width_bottom = 4 if selected else 1
	button.add_theme_stylebox_override("normal", box)
	button.add_theme_stylebox_override("hover", UI._box(pal.btn_hover, accent, 1, 6, Vector2(4, 3)))
	button.add_theme_stylebox_override("pressed", UI._box(pal.btn_pressed, accent, 2, 6, Vector2(4, 3)))
	button.add_theme_color_override("font_color", pal.text if not selected and ink == Color.TRANSPARENT else accent)
	button.add_theme_color_override("font_hover_color", accent)
	button.accessibility_description = "已选中" if selected else ""

static func reveal(target: Control, start: float = 0.5) -> void:
	preload("res://scenes/ScreenMotion.gd").reveal(target, start)

static func bind_web_line(field: LineEdit, action: Callable) -> void:
	if not OS.has_feature("web"):
		return
	field.virtual_keyboard_enabled = false
	field.clear_button_enabled = false
	field.gui_input.connect(func(event: InputEvent) -> void:
		var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
		var tap: bool = event is InputEventScreenTouch and event.pressed
		if click or tap:
			field.accept_event()
			field.release_focus()
			action.call()
	)

static func bind_web_search(field: LineEdit) -> void:
	var submit := func(value: String) -> void:
		field.text = value
		field.text_changed.emit(value)
	bind_web_line(field, func() -> void:
		prompt_web(field, field.placeholder_text, field.text, submit, true)
	)

## 本机仍用场景控件。Web 在原始手势中把焦点交给输入框，让中文选词先于提交。
static func prompt_web(host: Control, title: String, initial: String, submit: Callable, search: bool = false) -> void:
	if not OS.has_feature("web") or host.has_meta(&"web_reply"):
		return
	var browser := JavaScriptBridge.get_interface("window")
	var reply := JavaScriptBridge.create_callback(func(args: Array) -> void:
		if is_instance_valid(host):
			host.remove_meta.call_deferred(&"web_reply")
			if args.size() == 1 and submit.is_valid():
				submit.call_deferred(str(args[0]))
	)
	host.set_meta(&"web_reply", reply)
	browser.ewDeckInputReply = reply
	var data := JSON.stringify({"title": title, "initial": initial, "search": search})
	JavaScriptBridge.eval(_WEB_PROMPT % Marshalls.utf8_to_base64(data))

const _WEB_PROMPT := """
(() => {
	const reply = window.ewDeckInputReply;
	delete window.ewDeckInputReply;
	const previous = document.activeElement;
	if (document.getElementById('ew-input-overlay')) { reply(); return; }
	const data = JSON.parse(new TextDecoder().decode(Uint8Array.from(atob('%s'), c => c.charCodeAt(0))));
	const wrap = document.createElement('div');
	wrap.id = 'ew-input-overlay';
	wrap.setAttribute('role', 'dialog');
	wrap.setAttribute('aria-modal', 'true');
	wrap.setAttribute('aria-labelledby', 'ew-input-title');
	wrap.style.cssText = 'position:fixed;inset:0;z-index:99999;background:rgba(5,11,18,.74);display:flex;align-items:flex-start;justify-content:center;padding: max(5vh,env(safe-area-inset-top)) 12px 12px;overflow:auto';
	const box = document.createElement('div');
	box.style.cssText = 'background:#102132;border:1px solid #c9a15d;border-radius:14px;padding:16px;width:min(86vw,460px);display:flex;flex-direction:column;gap:12px;box-shadow:0 12px 32px rgba(0,0,0,.5)';
	const label = document.createElement('label');
	label.id = 'ew-input-title';
	label.htmlFor = 'ew-entry';
	label.textContent = data.title;
	label.style.cssText = 'color:#f3e7c8;font:600 16px sans-serif;overflow-wrap:anywhere';
	const input = document.createElement('input');
	input.id = 'ew-entry';
	input.value = data.initial;
	input.autocomplete = 'off';
	input.enterKeyHint = data.search ? 'search' : 'done';
	input.style.cssText = 'box-sizing:border-box;font-size:18px;padding:12px 14px;border-radius:9px;border:1px solid #7095ac;background:#08131e;color:#f3e7c8;min-height:48px';
	const actions = document.createElement('div');
	actions.style.cssText = 'display:flex;gap:10px;justify-content:flex-end';
	function action(caption, css, click) {
		const button = document.createElement('button');
		button.textContent = caption;
		button.type = 'button';
		button.style.cssText = 'min-height:48px;padding:10px 16px;border-radius:8px;border:none;font-size:16px;cursor:pointer;' + css;
		button.onclick = click;
		actions.append(button);
	}
	function finish(save) {
		if (!wrap.isConnected) return;
		wrap.remove();
		if (previous && previous.isConnected) previous.focus({preventScroll:true});
		if (save) reply(input.value);
		else reply();
	}
	action('清空', 'background:#243647;color:#d4e0ea;margin-right:auto', () => { input.value = ''; input.focus(); });
	action('取消', 'background:#243647;color:#d4e0ea', () => finish(false));
	action(data.search ? '搜索' : '确定', 'background:#dfb976;color:#0d1822;font-weight:600', () => finish(true));
	wrap.onkeydown = event => {
		event.stopPropagation();
		if (event.isComposing || event.keyCode === 229) return;
		if (event.key === 'Escape') { event.preventDefault(); finish(false); }
		if (event.key === 'Enter' && event.target === input) { event.preventDefault(); finish(true); }
		if (event.key === 'Tab') {
			const last = actions.lastElementChild;
			if (event.shiftKey && event.target === input) { event.preventDefault(); last.focus(); }
			if (!event.shiftKey && event.target === last) { event.preventDefault(); input.focus(); }
		}
	};
	wrap.onkeyup = event => event.stopPropagation();
	wrap.onclick = event => { if (event.target === wrap) finish(false); };
	box.append(label, input, actions);
	wrap.append(box);
	document.body.append(wrap);
	input.focus();
	input.select();
})();
"""
