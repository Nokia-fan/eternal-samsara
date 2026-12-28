extends SceneTree
## 四章选章、原画与实卡走查。可用 EW_CHAPTER_SHOTS 指定截图目录。

const ChapterPage := preload("res://scenes/StoryMode.tscn")
const Showcase := preload("res://scenes/PrintShowcase.gd")
const FIRST_CARDS := ["M1-149", "M2-47", "M8-03", "M8-18"]

func _init() -> void:
	_run.call_deferred()

func _click(button: Button) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = button.get_global_rect().get_center()
		event.global_position = event.position
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event, true)

func _touch(button: Button, cancel: bool = false) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = button.get_global_rect().get_center()
		event.pressed = pressed
		event.canceled = not pressed and cancel
		root.push_input(event, true)

func _action(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		root.push_input(event, true)

func _shot(name: String) -> void:
	var path := OS.get_environment("EW_CHAPTER_SHOTS")
	if path.is_empty() or DisplayServer.get_name() == "headless":
		return
	await create_timer(0.38).timeout
	await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image().save_png(path.path_join(name + ".png"))
	assert(result == OK)

func _check_prints(story: StoryMode, ch: Dictionary, start: int) -> void:
	_click(story._print_buttons[start])
	await process_frame
	var viewer := story.get_node("PrintShowcase") as Showcase
	assert(viewer._ids.size() == ch.cards.size())
	assert(viewer._index == start)
	await _shot(ch.id + "_print")
	for i in ch.cards.size():
		var id: String = ch.cards[(start + i) % ch.cards.size()]
		var card := CardDatabase.get_card(id)
		assert(card != null and not card.card_name.is_empty(), id)
		assert(viewer._title.text == card.card_name, id)
		assert(viewer._scan.get_meta("scan") == id)
		assert(viewer._scan.texture != null and viewer._scan.texture.get_height() > 500, id)
		_action(&"ui_right")
	assert(viewer._index == start)
	_action(&"ui_cancel")
	await process_frame
	assert(story.get_node_or_null("PrintShowcase") == null)

func _run() -> void:
	var original_theme := GameSettings.get_theme_id()
	var story := ChapterPage.instantiate() as StoryMode
	root.add_child(story)
	await process_frame
	await process_frame
	assert(story._selected_idx == 0 and story._chapter_buttons.size() == 4)
	var unique_art := {}
	for i in StoryMode.CHAPTERS.size():
		var ch := StoryMode.CHAPTERS[i]
		_click(story._chapter_buttons[i])
		await process_frame
		assert(story._selected_idx == i and story._detail_title.text == ch.title)
		assert(story._detail_summary.text == ch.summary)
		assert(story._btn_play.disabled == (i not in [0,2]))
		if i == 2: assert(story._btn_play.text == "选择前期关卡")
		assert(story._btn_apply_theme.disabled == (original_theme == ch.theme_id))
		assert(GameSettings.get_theme_id() == original_theme)
		assert(not story._btn_view.disabled)
		assert(story._detail_cover.get_meta("illustration_key") == ch.art)
		var art := story._detail_cover.texture
		assert(art != null and art.get_width() >= 1200 and art.get_height() >= 675)
		assert(absf(art.get_width() / float(art.get_height()) - 16.0 / 9.0) < 0.01)
		assert(not unique_art.has(art))
		unique_art[art] = true
		assert(ch.cards[0] == FIRST_CARDS[i] and ch.cards.size() == 8)
		assert(story._print_buttons.size() == 4)
		for j in story._print_images.size():
			var img := story._print_images[j]
			assert(img.texture != null and img.get_meta("scan") == ch.cards[j])
			assert(story._print_buttons[j].tooltip_text.contains(ch.cards[j]))
		if i not in [0,2]:
			story._on_play_chapter()
			assert(not has_meta("story_chapter"))
		await _shot(ch.id)
		await _check_prints(story, ch, i)
		_click(story._btn_view)
		assert(story._return_from_art.is_visible_in_tree() and not story._menu.visible)
		assert(story._detail_cover.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
		if i % 2:
			_action(&"ui_cancel")
		else:
			_click(story._return_from_art)
		assert(story._menu.visible and story._selected_idx == i)
		assert(story._detail_cover.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_COVERED)

	# 模拟移动端关闭触摸转鼠标时的原生输入。取消的触摸不触发切章。
	var emulate := Input.is_emulating_mouse_from_touch()
	Input.set_emulate_mouse_from_touch(false)
	_touch(story._chapter_buttons[0], true)
	assert(story._selected_idx == 3)
	_touch(story._chapter_buttons[0])
	assert(story._selected_idx == 0)
	_touch(story._btn_clues)
	assert(story.has_node("PrintShowcase"))
	Input.set_emulate_mouse_from_touch(emulate)
	_action(&"ui_cancel")
	await process_frame

	# 只改变本进程内的设置，测试从设置面板更新主题后按钮状态会同步。
	GameSettings.set_val("theme_id", "rebel", false)
	assert(story._btn_apply_theme.disabled)
	GameSettings.set_val("reduce_motion", true, false)
	for i: int in [2, 1, 3, 0]:
		story._select_chapter(i)
	assert(story._detail_cover.get_meta("illustration_key") == "chapters/awakening")
	assert(story._detail_cover.modulate.a == 1.0)
	assert(story._print_images[0].get_meta("scan") == "M1-149")
	GameSettings.set_val("theme_id", original_theme, false)
	story.queue_free()
	await process_frame
	print("PASS chapter art: 4 chapters, 32 original prints, touch, keyboard, themes")
	quit()
