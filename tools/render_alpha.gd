extends SceneTree

const Illustration = preload("res://scenes/AlphaArt.gd")
func _init() -> void:
	run.call_deferred()

func run() -> void:
	var stage := SubViewport.new()
	stage.size = Vector2i(640,960)
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	var art := Illustration.new()
	art.size = stage.size
	art.autoplay = false
	stage.add_child(art)
	DirAccess.make_dir_recursive_absolute("user://alpha")
	for i in 101:
		art.phase = i/100.0
		await process_frame
		await RenderingServer.frame_post_draw
		var frame := stage.get_texture().get_image()
		if frame.save_png("user://alpha/%03d.png" % i) != OK:
			quit(1)
			return
	quit()
