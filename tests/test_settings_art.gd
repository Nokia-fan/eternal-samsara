extends SceneTree
## 只改内存中的偏好，关闭后还原。独立检查八个主题、规则目录与键盘返回。

const Settings := preload("res://scenes/SettingsDialog.gd")
const Rules := preload("res://scenes/RulesHelpDialog.gd")
const Values := preload("res://core/GameSettings.gd")
const Palette := preload("res://core/UITheme.gd")

var _host := Control.new()
var _origin := Button.new()


func _init() -> void:
	_run.call_deferred()


func _layout() -> void:
	for i in 4:
		await process_frame


func _key(action: StringName) -> void:
	var key := InputEventAction.new()
	key.action = action
	key.pressed = true
	root.push_input(key, true)
	key.pressed = false
	root.push_input(key, true)


func _tabs(dialog: Control, n: int) -> TabContainer:
	var tabs := dialog.find_children("*", "TabContainer", true, false)[0] as TabContainer
	assert(tabs.get_tab_count() == n)
	var button := dialog.find_child("Dismiss", true, false) as Button
	assert(button.has_focus() and button.size.y >= 48)
	var bar := tabs.get_tab_bar()
	for idx in n:
		var r := Rect2(bar.get_global_position(), Vector2.ZERO)
		r.position += bar.get_tab_rect(idx).position
		r.size = bar.get_tab_rect(idx).size
		assert(r.size.y >= 48 and dialog.get_global_rect().encloses(r))
	return tabs


func _check_settings() -> void:
	var dialog := Settings.open(_host) as Settings
	await _layout()
	var tabs := _tabs(dialog, 3)
	assert(Settings.open(_host) == dialog)
	var over := Rules.open(_host)
	await _layout()
	assert(over.is_ancestor_of(root.gui_get_focus_owner()))
	_key(&"ui_cancel")
	await _layout()
	assert(not is_instance_valid(over) and dialog.is_ancestor_of(root.gui_get_focus_owner()))
	var grid := dialog.find_child("ThemeGrid", true, false) as GridContainer
	assert(grid.get_child_count() == 8 and grid.columns == 4)
	var page := tabs.get_current_tab_control() as ScrollContainer
	var acc := 0
	for id: String in Palette.THEME_ORDER:
		var slot := grid.get_node("Theme_" + id) as PanelContainer
		assert(page.get_global_rect().encloses(slot.get_global_rect()), id)
		var pick := slot.find_child("PickBtn", true, false) as Button
		assert(pick.size.x >= 112 and pick.size.y >= 112 and pick.accessibility_name == Palette.THEMES[id].name)
		var sample := slot.find_child("SampleCard", true, false) as TextureRect
		assert(sample.get_meta(&"scan_thumb") and sample.get_meta(&"scan") == Palette.THEMES[id].sample_card)
		assert(sample.texture and sample.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
		var crest := slot.find_child("Crest", true, false) as TextureRect
		assert(crest.texture and crest.get_meta(&"illustration_key") == "crests/" + id)
		Values.set_val("theme_id", id, false)
		await _layout()
		assert(dialog.find_child("ThemeCrest", true, false).get_meta(&"illustration_key") == "crests/" + id)
		assert((slot.find_child("ActiveBadge", true, false) as Label).text == "当前使用")
		var current := 0
		for badge: Label in grid.find_children("ActiveBadge", "Label", true, false):
			current += int(badge.text == "当前使用")
		assert(current == 1)
		acc += 1
	assert(acc == 8)
	tabs.get_tab_bar().grab_focus()
	_key(&"ui_right")
	await _layout()
	assert(tabs.current_tab == 1)
	for id: String in ["Speed", "Difficulty"]:
		var option := dialog.find_child(id, true, false) as OptionButton
		assert(option.size.y >= 48 and option.item_count == 3 and option.is_visible_in_tree())
	var rules := Values.duel_rules()
	var modes := dialog.find_child("DuelRules", true, false) as HBoxContainer
	assert(modes.get_child_count() == DuelRules.MODES.size())
	for mode: String in DuelRules.MODES:
		var button := modes.get_node(mode) as Button
		assert(button.size.y >= 48 and button.is_visible_in_tree())
		assert(button.text == DuelRules.new(mode).title and button.button_pressed == (rules.mode == mode))
	var summary := dialog.find_child("RuleSummary", true, false) as Label
	assert(rules.summary() in summary.text and rules.mana_source in summary.text)
	_key(&"ui_right")
	await _layout()
	assert(tabs.current_tab == 2)
	var sliders := dialog.find_children("*", "HSlider", true, false)
	assert(sliders.size() == 3)
	for slider: HSlider in sliders:
		assert(slider.size.y >= 48 and slider.is_visible_in_tree())
	var cache := dialog.find_child("ClearArtCache", true, false) as Button
	assert(cache.is_visible_in_tree() and cache.size.y >= 48)
	_origin.grab_focus()
	await _layout()
	assert(dialog.is_ancestor_of(root.gui_get_focus_owner()))
	_key(&"ui_cancel")
	await _layout()
	assert(not is_instance_valid(dialog) and _origin.has_focus())


func _check_rules() -> void:
	var dialog := Rules.open(_host)
	await _layout()
	var tabs := _tabs(dialog, 4)
	var total := 0
	for idx in tabs.get_tab_count():
		tabs.current_tab = idx
		await _layout()
		var page := tabs.get_current_tab_control()
		var scroll := page.find_child("Sections", true, false) as ScrollContainer
		var entries := scroll.find_children("*", "RichTextLabel", true, false)
		var links := page.find_children("*", "Button", true, false)
		assert(entries.size() >= 2 and links.size() == entries.size())
		assert((links[0] as Button).button_pressed)
		assert(not scroll.get_h_scroll_bar().is_visible_in_tree())
		if idx == 0:
			_key(&"ui_page_down")
			assert(scroll.scroll_vertical > 0)
			_key(&"ui_page_up")
			assert(scroll.scroll_vertical == 0)
			assert((links[0] as Button).button_pressed)
		for i in links.size():
			var link := links[i] as Button
			assert(link.size.y >= 48 and page.get_global_rect().encloses(link.get_global_rect()), link.text)
			link.pressed.emit()
			await _layout()
			assert(link.button_pressed and link.button_group.get_pressed_button() == link)
			var entry := entries[i] as RichTextLabel
			assert(entry.fit_content and not entry.scroll_active and entry.get_parsed_text().length() > 6)
			assert(scroll.get_global_rect().intersects(entry.get_global_rect()), link.text)
			total += 1
	assert(total >= 12)
	var outside := InputEventScreenTouch.new()
	outside.position = Vector2(8, 8)
	outside.pressed = true
	root.push_input(outside, true)
	outside.pressed = false
	root.push_input(outside, true)
	await _layout()
	assert(not is_instance_valid(dialog) and _origin.has_focus())
	print("PASS rules · %d indexed sections · keyboard, focus, touch" % total)


func _run() -> void:
	var before := Values.get_theme_id()
	for id: String in Palette.THEME_ORDER:
		var theme := Palette.build_theme(id)
		var expected: Color = Palette.get_palette(id).primary_text
		for state: String in ["font_color", "font_focus_color", "font_hover_color", "font_hover_pressed_color", "font_pressed_color"]:
			assert(theme.get_color(state, "Primary") == expected, id + " " + state)
	var reduced: bool = Values.get_val("reduce_motion")
	Values.set_val("reduce_motion", true, false)
	root.add_child(_host)
	_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_origin.text = "设置"
	_host.add_child(_origin)
	_origin.grab_focus()
	await _layout()
	await _check_settings()
	await _check_rules()
	_host.queue_free()
	await _layout()
	Values.set_val("theme_id", before, false)
	Values.set_val("reduce_motion", reduced, false)
	print("PASS settings · eight themes · thumbnail cards and crests · options and audio")
	quit()
