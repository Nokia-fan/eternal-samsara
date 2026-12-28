extends SceneTree
## Run via render_ui_tour.sh. Drive the actual scenes on an isolated data path.
const Lobby := preload("res://scenes/Home.gd")
const Reader := preload("res://scenes/WorldReader.gd")
const Cases := preload("res://scenes/BoxDisplay.gd")
const Packs := preload("res://scenes/PackOpener.gd")
const PrintView := preload("res://scenes/PrintShowcase.gd")
const Entry := preload("res://scenes/Home.tscn")


func _init() -> void:
	var temp := OS.get_environment("EW_TOUR_HOME")
	if not temp.is_absolute_path() or not OS.get_user_data_dir().begins_with(temp + "/") \
			or not FileAccess.file_exists(temp.path_join(".tour-profile")) or DisplayServer.get_name() == "headless":
		printerr("Use bash tools/render_ui_tour.sh with an isolated profile and a rendering backend.")
		quit(2)
		return
	_run.call_deferred()


func _hold(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout


func _chapter(title: String) -> void:
	print("CHAPTER|", Engine.get_frames_drawn(), "|", title)


func _inspect(book: Reader, id: String) -> void:
	book._toggle_credits()
	await _hold(1.5)
	var button := book._cards.get_node(id) as Button
	button.pressed.emit()
	await _hold(2.3)
	var detail := book.get_node("PrintShowcase") as PrintView
	detail._close()
	await _hold(0.52)


func _run() -> void:
	_chapter("大厅与六组主题")
	var home := Entry.instantiate() as Lobby
	root.add_child(home)
	await _hold(1.65)
	for theme: String in ["rebel", "sanctuary", "genki", "phantom", "mecha"]:
		home._choose_theme(theme)
		await _hold(1.9)
	home._swap()
	await _hold(1.7)
	_chapter("世界档案与地劫")
	home._open_world()
	var book := home.get_node("WorldReader") as Reader
	await _hold(1.4)
	book._toggle_contents()
	await _hold(1.3)
	book._select_page(12)
	await _hold(2.65)
	await _inspect(book, "M10-52")
	book._clean(true)
	await _hold(1.45)
	book._clean(false)
	_chapter("萨卡篇与阵前重逢")
	for n: int in range(30, 36):
		if n == 35:
			_chapter("丝丝美与金色大剑")
		book._open_page(n)
		await _hold(2.1)
		if n in [30, 35]:
			book._clean(true)
			await _hold(2.25)
			book._clean(false)
	await _inspect(book, "G2-100")
	book._close()
	await _hold(0.6)
	_chapter("卡包货架")
	home._open_pack_simulator()
	var pack := home.get_node("PackOpenerOverlay") as Packs
	await _hold(1.25)
	pack._step_page(1)
	await _hold(1.05)
	pack._step_page(1)
	await _hold(1.55)
	for info: Dictionary in Packs.PACK_CATALOG:
		if info.id == "M10":
			pack._select_pack(info)
			break
	await _hold(1.65)
	_chapter("M10 陈列盒与盒顶")
	var box := Cases.open(pack, "M10") as Cases
	await _hold(1.35)
	var motion := box.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	motion.tween_property(box._case, "pose", Vector2(0.16, 0.97), 0.92)
	motion.tween_property(box._case, "pose", Vector2(0.77, 0.16), 1.15)
	await motion.finished
	box._reset_pose()
	await _hold(0.72)
	box._toggle()
	await _hold(1.32)
	box._toggle_lid()
	await _hold(1.8)
	box._toggle_lid()
	await _hold(0.82)
	_chapter("周年、起始套装与八部众拼画")
	for id: String in ["FIRST", "ANN", "GODDESS", "SD"]:
		box._select(id)
		await _hold(1.85)
	box._toggle()
	await _hold(2.13)
	box._toggle()
	await _hold(0.92)
	box._close()
	await _hold(0.78)
	_chapter("撕包、发牌与翻牌")
	seed(1262026)
	var foil_size := pack._active_foil.size
	var start := foil_size * Vector2(0.12, 0.065)
	pack._begin_tear(start)
	var tear := pack.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tear.tween_method(pack._drag_tear, start.x, foil_size.x * 0.54, 0.43)
	await tear.finished
	pack._end_tear(foil_size * Vector2(0.54, 0.065), false)
	await _hold(1.32)
	pack._on_tile(0)
	await _hold(0.68)
	pack._flip_all()
	await _hold(2.35)
	_chapter("本包原卡对读")
	pack._on_tile(0)
	var viewer := pack.get_node("PrintShowcase") as PrintView
	await _hold(1.65)
	viewer._move(1)
	await _hold(1.65)
	viewer._close()
	await _hold(0.6)
	pack._dismiss()
	await _hold(0.38)
	home._swap()
	await _hold(0.97)
	home._choose_theme("samsara")
	await _hold(1.72)
	quit()
