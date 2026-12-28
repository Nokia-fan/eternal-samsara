extends SceneTree
## Capture the real Home scene at a fixed frame rate. Only run with an isolated
## profile because the same controls used by players persist their choices.
const Lobby := preload("res://scenes/Home.gd")
const Picker := preload("res://scenes/HallThemePicker.gd")
const Settings := preload("res://core/GameSettings.gd")

var home: Lobby
var out := OS.get_environment("EW_HALL_CAPTURE")


func _init() -> void:
	if not out.is_absolute_path() or not OS.get_user_data_dir().begins_with(out + "/profile/") \
			or not FileAccess.file_exists(out.path_join(".capture")) or DisplayServer.get_name() == "headless":
		printerr("Use an isolated EW_HALL_CAPTURE directory with a .capture marker and an XDG_DATA_HOME profile below it.")
		quit(2)
		return
	_tour.call_deferred()


func _hold(seconds: float) -> void:
	await create_timer(seconds).timeout


func _record(frame_name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := out.path_join(frame_name + "-hall.png")
	var status := root.get_texture().get_image().save_png(path)
	if status != OK:
		printerr("Capture failed ", path, status)
		quit(1)
	print("CAPTURE ", frame_name, " ", Engine.get_frames_drawn())


func _choose(id: String) -> void:
	home._theme_menu.pressed.emit()
	await _hold(0.7)
	var panel := home.get_node("ThemePicker") as Picker
	if id == "ronia":
		await _record("themes")
	await _hold(0.82)
	(panel._grid.get_node("Theme_" + id) as Button).pressed.emit()


func _tour() -> void:
	for key: String in ["lobby_landscape", "reduce_motion"]:
		Settings.set_val(key, false, false)
	for id: String in ["ronia", "blades"]:
		Settings.set_val(id + "_auto", true, false)
		Settings.set_val(id + "_frame", 0, false)
	Settings.set_val("theme_id", "sanctuary", false)
	home = preload("res://scenes/Home.tscn").instantiate() as Lobby
	root.add_child(home)
	await _hold(1.8)
	await _record("sanctuary")
	await _hold(0.7)
	for id: String in ["ronia", "blades"]:
		await _choose(id)
		var frames: Array = Lobby.STAR_SETS[Lobby.COLLECTIONS[id]]
		for i in frames.size():
			if i > 0:
				home._landscape_toggle.pressed.emit()
			await _hold(1.57)
			if home._art.current_key != frames[i] or not home._print.texture:
				printerr("Unexpected frame or missing reference ", frames[i])
				quit(1)
				return
			await _record(str(frames[i]).get_file())
			await _hold(1.35)
	home._view_button.pressed.emit()
	await _hold(1.8)
	home._clean.pressed.emit()
	await _hold(0.76)
	quit()
