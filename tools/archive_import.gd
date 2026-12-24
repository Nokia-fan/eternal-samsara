extends SceneTree

func _init() -> void:
	var files: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("/tmp/ew-list.json"))
	var index: Dictionary = {}
	for id: String in files:
		var path := "res://archive/"+id+".webp"
		if not FileAccess.file_exists(path) or FileAccess.get_modified_time(files[id]) > FileAccess.get_modified_time(path):
			var tries := 0
			while not FileAccess.file_exists(files[id]) and tries < 120:
				OS.delay_msec(500)
				tries += 1
			if not FileAccess.file_exists(files[id]):
				quit(1)
				return
			var pic := Image.new()
			var bytes := FileAccess.get_file_as_bytes(files[id])
			if bytes[0] == 137:
				pic.load_png_from_buffer(bytes)
			else:
				pic.load_jpg_from_buffer(bytes)
			if not pic or pic.is_empty():
				push_warning(id)
				continue
			var factor := minf(1.0, 830.0 / maxi(pic.get_width(),pic.get_height()))
			if factor < 1:
				pic.resize(roundi(pic.get_width()*factor),roundi(pic.get_height()*factor),Image.INTERPOLATE_LANCZOS)
			if pic.save_webp(path,true,0.68) != OK:
				quit(1)
				return
		var key := id.get_slice("-",0)
		if not index.has(key):
			index[key] = []
		index[key].append(id)
	var out := FileAccess.open("res://data/cards/archive.json", FileAccess.WRITE)
	out.store_string(JSON.stringify(index,"\t",false))
	out.close()
	print("Archived ",files.size())
	quit()
