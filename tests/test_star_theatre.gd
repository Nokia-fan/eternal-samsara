extends SceneTree
## 运行在隔离的 XDG_DATA_HOME。覆盖分线、旁证、旧存档、取消触控和键盘返回。
const Menu := preload("res://scenes/StarOpening.gd")
const Reader := preload("res://scenes/StarTheatre.gd")
const Progress := preload("res://core/StarProgress.gd")
const Campaign := preload("res://core/StarCampaign.gd")
var _menu: Menu
var _shots := OS.get_environment("EW_STAR_SHOTS")

func _init() -> void:
	_run.call_deferred()

func _settle() -> void:
	for i in 4: await process_frame

func _picture(key: String) -> void:
	if _shots.is_empty() or DisplayServer.get_name() == "headless": return
	await create_timer(0.54).timeout
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(_shots.path_join(key+".png"))==OK)

func _control(key: String) -> Control:
	var found := _menu.find_child(key,true,false) as Control
	assert(found != null and found.is_visible_in_tree(),"未找到 "+key)
	return found

func _tap(key: String, cancelled := false) -> void:
	var control := _control(key)
	var area := control.get_global_rect()
	assert(root.get_visible_rect().grow(1.0).encloses(area),key+" 超出画面 "+str(area))
	assert(area.size.y >= _menu._target and area.size.x >= _menu._target,key+" 热区不足")
	for down: bool in [true,false]:
		var e := InputEventScreenTouch.new()
		e.position = area.get_center()
		e.pressed = down
		e.canceled = cancelled and not down
		root.push_input(e,true)
	await _settle()

func _cancel() -> void:
	for down: bool in [true,false]:
		var e := InputEventAction.new()
		e.action = &"ui_cancel"
		e.pressed = down
		root.push_input(e,true)
	await _settle()

func _fits(reader: Reader) -> void:
	var bounds := root.get_visible_rect().grow(1.0)
	assert(bounds.encloses(reader.get_global_rect()))
	for c: Control in [reader._title,reader._caption,reader._source,reader._scroll,reader._picture]:
		assert(bounds.encloses(c.get_global_rect()),"越界 "+str(c.get_global_rect()))
	assert(reader._picture.texture != null,"缺少对照卡图")
	assert(reader._scroll.get_h_scroll_bar().max_value<=reader._scroll.size.x+2.0)
	for b: Button in [reader._more,reader._back,reader._forward]:
		assert(b.size.y>=reader.button_height and b.size.x>=b.get_combined_minimum_size().x)

func _walk() -> void:
	await _tap("ReadTheatre",true)
	assert(not _menu.has_node("Theatre"))
	await _tap("ReadTheatre")
	var reader := _control("TheatreReader") as Reader
	assert(reader._back.disabled and reader._forward.has_focus())
	await _tap("NextEntry",true)
	assert(reader._page == 0)
	assert(reader._starts == [0,3,11])
	for i in Reader.STORY.entries.size():
		var part := Reader.STORY.entries[i]
		assert(reader._page == i and not reader._reading_note)
		assert(reader._source.text == part.source and reader._text.text == part.scene)
		assert(reader._caption.text.contains(part.print_id))
		assert(not part.note.is_empty() and not part.question.is_empty())
		_fits(reader)
		if i in [0,5,6,7,8,9,10,11]: await _picture("剧场%02d" % (i+1))
		await _tap("ReadNote")
		assert(reader._reading_note and reader._text.text == part.note)
		_fits(reader)
		if i == 9: await _picture("对读预告")
		if i == 0:
			await _tap("ReadNote")
			assert(reader._text.text == part.scene)
		await _tap("NextEntry")
	assert(reader._page == 0)
	await _tap("Thread1")
	assert(reader._page == 3)
	await _tap("PrevEntry")
	assert(reader._page == 2)
	await _tap("Thread2")
	assert(reader._page == 11)
	await _tap("CloseTheatre")
	assert(not _menu.has_node("Theatre") and _menu._read.has_focus())
	print("PASS all 12 excerpts and notes, section index, touch cancellation, close focus")

func _run() -> void:
	var save := Progress.new()
	if FileAccess.file_exists(save._path) or FileAccess.file_exists(save._path+".bak"):
		push_error("使用独立的 XDG_DATA_HOME 测试，已保留旧存档。")
		quit(2)
		return
	var old := '{"version":1,"nickname":"小舟","deck_id":"preset/M1 · 赤炎","completed":["coffee","pages"]}'
	var f := FileAccess.open(save._path,FileAccess.WRITE)
	assert(f)
	f.store_string(old)
	f.close()
	assert(change_scene_to_file(Campaign.OPENING)==OK)
	await scene_changed
	await _settle()
	_menu = current_scene as Menu
	assert(_menu and _menu._selected == 1 and _menu._nickname.text == "小舟")
	assert(_menu.progress.completed == ["coffee","pages"] and _menu._place.text.contains("演练"))
	assert(_menu._rival.text.contains("模拟") and _menu._deck.text.contains("赤炎"))
	assert(Campaign.STAGES.size() == 3 and Campaign.STAGES[1].key == "descent")
	var preset := _menu._deck_index
	await _picture("撤离演练")
	await _walk()
	assert(_menu._selected == 1 and _menu._deck_index == preset and _menu._nickname.text == "小舟")
	for i in 3:
		await _tap("Part%d" % i)
		assert(_menu._selected==i and _menu._scene.text == Campaign.STAGES[i].scene)
		assert(root.get_visible_rect().encloses(_menu._goal.get_global_rect()))
		await _picture("试演%d" % (i+1))
		await _tap("ReadTheatre")
		await _tap("ReadNote")
		await _cancel()
		assert(current_scene == _menu and not _menu.has_node("Theatre"))
		assert(_menu._read.has_focus() and _menu._selected == i)
	assert(FileAccess.get_file_as_string(save._path)==old and not FileAccess.file_exists(save._path+".bak"))
	assert(not has_meta(Campaign.ROUTE) and not has_meta(Campaign.BACK))
	DirAccess.remove_absolute(save._path)
	print("PASS v1 progress unchanged, nickname, deck, all three stage IDs, back action")
	quit(0)
