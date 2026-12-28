extends SceneTree

func _init() -> void:
	run.call_deferred()

func run() -> void:
	GameSettings.set_val("theme_id", "mecha", false)
	GameSettings.set_val("lobby_landscape", false, false)
	GameSettings.set_val("star_auto", false, false)
	GameSettings.set_val("reduce_motion", false, false)
	GameSettings.set_val("star_dijie", false, false)
	var home := preload("res://scenes/Home.tscn").instantiate()
	root.add_child(home)
	for wing in 2:
		GameSettings.set_val("star_dijie", wing == 1, false)
		for key: String in home.STAR_SETS[wing]:
			await process_frame
			await process_frame
			assert(home._art.current_key == key and home._info.get_meta("number") == home.STAR_CAPTIONS[key][2])
			assert(home._star_logo.texture and home._rotation.is_stopped())
			if DisplayServer.get_name() != "headless":
				await create_timer(0.72).timeout
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("/tmp/star-" + key.get_file() + ("-sea" if key == "realms/mecha" else "") + ".png")
			home._landscape_toggle.pressed.emit()
	GameSettings.set_val("star_auto", true, false)
	home._rotation.start(0.1)
	await create_timer(0.35).timeout
	assert(home._art.current_key == "stories/chalk")
	home._info.pressed.emit()
	home._advance_star(true)
	assert(home.has_node("PrintShowcase") and home._art.current_key == "stories/chalk")
	GameSettings.set_val("reduce_motion", true, false)
	assert(home._rotation.is_stopped() and not home._art._motes.visible)
	GameSettings.set_val("theme_id", "rebel", false)
	assert(home._star_logo.texture == home.HALL_MARKS.rebel and home._wing == -1 and home._art.current_key == "heroes/rebel")
	home.queue_free()
	await process_frame
	print("PASS star lobby")
	quit()
