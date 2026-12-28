extends SceneTree
## No saves. Exercise old profiles and the real picker, timers, credits and palettes.

const Hall := preload("res://scenes/Home.gd")
const Picker := preload("res://scenes/HallThemePicker.gd")
const UI := preload("res://core/UITheme.gd")
const Emblem := preload("res://scenes/EmblemButton.gd")

func _init() -> void:
	run.call_deferred()


func _layout() -> void:
	for i in 4:
		await process_frame


func _migration() -> void:
	var cfg := ConfigFile.new()
	GameSettings.set_val("star_auto", false, false)
	for branch: int in [0, 1, 2, 3, -1]:
		GameSettings.set_val("theme_id", "sanctuary", false)
		cfg.set_value("prefs", "sanctuary_branch", branch)
		GameSettings._restore_hall(cfg)
		assert(GameSettings.get_theme_id() == {1:"ronia", 2:"blades"}.get(branch, "sanctuary"))
		assert(not GameSettings.get_val("ronia_auto") and not GameSettings.get_val("blades_auto"))
	cfg.set_value("prefs", "sanctuary_branch", 2)
	GameSettings.set_val("theme_id", "mecha", false)
	GameSettings._restore_hall(cfg)
	assert(GameSettings.get_theme_id() == "mecha")
	assert(not GameSettings._data.has("sanctuary_branch"))


func _check_art(home: Hall, key: String) -> void:
	var frame := home._art._current.frame()
	var painting := home._art._current.texture.get_size()
	assert(is_equal_approx(frame.size.aspect(), painting.aspect()))
	assert(home._print.texture and home._print.get_meta("scan") == Hall.STAR_CAPTIONS[key][2])
	assert(home._info.get_global_rect().encloses(home._print.get_global_rect()))
	assert(home._info.get_global_rect().end.y < home._art.size.y * 0.19)
	assert(not home._info.get_global_rect().intersects(home._tools.get_global_rect()))
	assert(home._start.hall_skin in Emblem.FRAMES)
	if key != "stories/nightstar":
		# Fractions measured on the source art. Check the feet, outstretched
		# hand, crossed wrists and raised fist stay outside the action rail.
		var points := {
			# CB-01 crown, eye, hand, folded knee, raised boot, ground contact and outer blade.
			"stories/origin": [
				Vector2(0.505, 0.019), Vector2(0.480, 0.224), Vector2(0.615, 0.552),
				Vector2(0.400, 0.608), Vector2(0.561, 0.653), Vector2(0.518, 0.940),
				Vector2(0.851, 0.607),
			],
			"stories/edict": [Vector2(0.689, 0.07), Vector2(0.69, 0.895)],
			"stories/oga": [Vector2(0.43, 0.67), Vector2(0.8, 0.42)],
			"stories/clone": [Vector2(0.845, 0.36), Vector2(0.844, 0.75), Vector2(0.71, 0.047)],
		}
		for p: Vector2 in points[key]:
			var point := frame.position + frame.size * p
			assert(home._art.get_rect().has_point(point))
			for group: Control in [home._tools, home._info, home._pages, home._dock]:
				assert(not group.get_global_rect().has_point(point))
	home._clean_mode(true)
	var full := home._art._current.frame()
	assert(full.position.x >= -0.01 and full.position.y >= -0.01)
	assert(full.end.x <= home._art.size.x + 0.01 and full.end.y <= home._art.size.y + 0.01)
	assert(not home._safe.visible)
	home._clean_mode(false)
	assert(home._art._current.frame().is_equal_approx(frame))


func run() -> void:
	GameSettings.load_settings()
	var before := GameSettings._data.duplicate(true)
	_migration()
	for setting: String in ["reduce_motion", "lobby_landscape", "star_dijie"]:
		GameSettings.set_val(setting, false, false)
	GameSettings.set_val("theme_id", "sanctuary", false)
	GameSettings.set_val("ronia_frame", 0, false)
	GameSettings.set_val("blades_frame", 0, false)
	var home := preload("res://scenes/Home.tscn").instantiate() as Hall
	root.add_child(home)
	await _layout()
	assert(home._art.current_key == "heroes/sanctuary")
	assert(home._dock.get_child_count() == 6 and home._theme_menu.badge)
	# The dummy rendering backend cannot introspect imported texture alpha.
	for sheet: Texture2D in [Emblem.ICONS, Emblem.PRIMARY]:
		var image := Image.new()
		assert(image.load_webp_from_buffer(FileAccess.get_file_as_bytes(sheet.resource_path)) == OK)
		assert(image.detect_alpha() != Image.ALPHA_NONE and image.get_pixel(0, 0).a == 0.0)
	assert(Emblem.ICON_INDEX.size() == 9 and Emblem.FRAMES.size() == 4)
	for child: Emblem in home._dock.get_children():
		assert(child == home._theme_menu or child.mark in Emblem.ICON_INDEX)
	home._theme_menu.pressed.emit()
	home._open_themes()
	await _layout()
	var picker := home.get_node("ThemePicker") as Picker
	assert(picker._grid.get_child_count() == 8 and picker._current.name == "Theme_sanctuary")
	assert(picker._current.has_focus() and home._rotation.is_stopped())
	for id: String in UI.THEME_ORDER:
		var tile := picker._grid.get_node("Theme_" + id) as Picker.Tile
		assert(tile.painting and tile.badge and tile.size.x > 250 and tile.size.y > 200)
		assert(picker._panel.get_global_rect().encloses(tile.get_global_rect()))
		assert(UI.get_palette(id).id == id)
		assert(FileAccess.file_exists("res://assets/illustrations/" + UI.workspace_art(id) + ".webp"))
	picker._close()
	await _layout()
	assert(not home.has_node("ThemePicker") and home._theme_menu.has_focus())
	for id: String in ["ronia", "blades"]:
		GameSettings.set_val("theme_id", id, false)
		assert(home._rotation.is_stopped() and home._theme_menu.mark == id)
		GameSettings.set_val(id + "_auto", true, false)
		var wing: int = Hall.COLLECTIONS[id]
		for key: String in Hall.STAR_SETS[wing]:
			await _layout()
			assert(home._art.current_key == key and home._info.get_meta("number") == Hall.STAR_CAPTIONS[key][2])
			assert(home._star_logo.texture == (Hall.EDICT_MARK if key == "stories/edict" else Hall.BRANCH_LOGOS[wing]))
			assert(home.difficulty.skin == home._start.hall_skin)
			assert((home.difficulty.skin == "edict") == (key == "stories/edict"))
			_check_art(home, key)
			assert(not home._rotation.is_stopped() and home._rotation.wait_time >= 12 and home._rotation.wait_time <= 18)
			home._open_study()
			await _layout()
			assert(home.get_node("PrintShowcase")._scan.texture != null)
			home._advance_star(true)
			assert(home._art.current_key == key)
			home.get_node("PrintShowcase").queue_free()
			await _layout()
			home._advance_star(true)
		assert(home._art.current_key == Hall.STAR_SETS[wing][0])
		GameSettings.set_val(id + "_auto", false, false)
		home._advance_star(true)
		assert(home._art.current_key == Hall.STAR_SETS[wing][0])
		assert(not GameSettings.get_val("star_auto"))
	GameSettings.set_val("ronia_frame", 1, false)
	GameSettings.set_val("theme_id", "ronia", false)
	assert(home._art.current_key == "stories/edict")
	GameSettings.set_val("ronia_auto", true, false)
	assert(not GameSettings.get_val("blades_auto"))
	home._open_themes()
	await _layout()
	home._advance_star(true)
	assert(home._art.current_key == "stories/edict" and home._rotation.is_stopped())
	home.get_node("ThemePicker")._close()
	await _layout()
	assert(not home._rotation.is_stopped())
	GameSettings.set_val("reduce_motion", true, false)
	assert(home._rotation.is_stopped() and not home._star_pause.visible)
	GameSettings.set_val("theme_id", "sanctuary", false)
	assert(home._art.current_key == "heroes/sanctuary" and home._star_logo.texture == Hall.HALL_MARKS.sanctuary)
	home.queue_free()
	await _layout()
	GameSettings._data = before
	print("PASS independent themes, migration, picker, motion, two Ronia skins and five original cards")
	quit()
