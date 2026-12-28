extends SceneTree
func _init() -> void:
	run.call_deferred()

func run() -> void:
	GameSettings.set_val("theme_id", "samsara", false)
	GameSettings.set_val("reduce_motion", false, false)
	GameSettings.set_val("star_auto", true, false)
	GameSettings.set_val("lobby_landscape", false, false)
	var home := preload("res://scenes/Home.tscn").instantiate()
	root.add_child(home)
	for theme: String in home.HALL_MARKS:
		GameSettings.set_val("theme_id", theme, false)
		for family: String in ["heroes/", "realms/"]:
			await process_frame
			assert(home._art.current_key == family + theme and not home._rotation.is_stopped())
			assert(home._star_logo.texture == home.HALL_MARKS[theme])
			if DisplayServer.get_name() != "headless":
				await create_timer(1.45).timeout
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("/tmp/hall-" + family.left(-1) + "-" + theme + ".png")
				await create_timer(0.85).timeout
			home._advance_star(true)
		GameSettings.set_val("star_auto", false, false)
		assert(home._rotation.is_stopped())
		GameSettings.set_val("star_auto", true, false)
	GameSettings.set_val("theme_id", "genki", false)
	assert(home._rotation.is_stopped() and not home._star_logo.visible)
	await process_frame
	home.queue_free()
	await process_frame
	print("PASS three hall pairs")
	quit()
