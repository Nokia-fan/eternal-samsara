extends SceneTree
## Export the same packaging shown in the game from the full-resolution paintings.
## Requires a real rendering backend. Run under Xvfb on a machine without a display.
## godot --path . --script tools/render_packages.gd -- --source=/abs/project --out=/abs/directory

const Opener := preload("res://scenes/PackOpener.gd")
const Boxes := preload("res://scenes/BoxDisplay.gd")
const PACK_SIZE := Vector2i(1200, 2000)
const CASE_SIZE := Vector2i(2200, 1640)
var _source := ProjectSettings.globalize_path("res://")
var _output := ""
var _filter: PackedStringArray = []
var _report: Dictionary = {}
var _view := SubViewport.new()
var _bad := false

func _init() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_output = arg.trim_prefix("--out=")
		elif arg.begins_with("--source="):
			_source = arg.trim_prefix("--source=")
		elif arg.begins_with("--only="):
			_filter = arg.trim_prefix("--only=").split(",", false)
	if _output.is_empty():
		_output = _source.path_join("deliverables/包装图录")
	_render_all.call_deferred()

func _full_image(key: String) -> Texture2D:
	var path := _source.path_join("docs/design/art_sources").path_join(key + ".png")
	var painting := Image.new()
	if painting.load(path) != OK:
		_bad = true
		push_error("Missing source artwork " + path)
		return null
	painting.generate_mipmaps()
	return ImageTexture.create_from_image(painting)

func _write_frame(key: String, node: Control, dims: Vector2i, metadata: Dictionary) -> void:
	# Supersample packaging edges on both the mobile and compatibility backends.
	# These are freshly drawn scenes. Never overwrite the paintings they reference.
	_view.size = dims * 2
	_view.canvas_transform = Transform2D.IDENTITY.scaled(Vector2(2, 2))
	_view.add_child(node)
	node.size = Vector2(dims)
	node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var img := _view.get_texture().get_image()
	_view.remove_child(node)
	node.queue_free()
	if img == null or img.get_size() != dims * 2 or img.get_used_rect().size.x < dims.x * 0.8:
		_bad = true
		push_error("Empty or invalid frame " + key)
		return
	img.shrink_x2()
	var name := key.replace("/", "-") + ".png"
	if img.save_png(_output.path_join(name)) != OK:
		_bad = true
		push_error("Failed to save " + name)
		return
	metadata.merge({"file": name, "width": dims.x, "height": dims.y})
	_report[key] = metadata
	print("[render] ", key, "  ", img.get_size())

func _pack(info: Dictionary, supplement: bool) -> void:
	var key: String = info.art
	if not _filter.is_empty() and key not in _filter:
		return
	var texture := _full_image(key)
	if not texture:
		return
	var control: Control
	if supplement:
		var carton := Opener.BoosterFoil.new()
		var color := Color(str(info.accent))
		var layout := info.duplicate()
		layout["accent"] = color
		layout["foil_top"] = color.darkened(0.64)
		layout["foil_bot"] = color.darkened(0.88)
		layout["group"] = "映界启程篇"
		layout["preview_only"] = true
		layout["box"] = true
		carton.pack_info = layout
		carton.cover_tex = texture
		control = carton
	else:
		control = Opener.create_package(info.id, texture)
	if not control:
		_bad = true
		push_error("No renderer for " + key)
		return
	var caption: String = info.get("brief", info.get("subtitle", ""))
	await _write_frame(key, control, PACK_SIZE, {
		"title": info.label, "code": info.code, "group": info.get("group", "映界启程篇"),
		"box": supplement or info.get("box", false), "preview": supplement or info.get("preview_only", false),
		"cards": info.examples, "brief": caption, "url": info.get("url", "")
	})

func _case(id: String) -> void:
	var key := "boxes/" + id.to_lower()
	if not _filter.is_empty() and key not in _filter:
		return
	var front := _full_image(key)
	var top := _full_image(Boxes.DisplayCase.lid_art(id))
	if not front or not top:
		return
	var item := Boxes.DisplayCase.new()
	item.is_print = true
	item.change(id, front, top)
	var spec: Dictionary = Boxes.SETS[id]
	await _write_frame(key, item, CASE_SIZE, {
		"title": spec.title, "code": id, "group": spec.get("group", "陈列盒"), "box": true,
		"date": spec.date, "note": spec.get("note", ""),
		"cards": spec.ids, "brief": spec.caption, "lid": Boxes.DisplayCase.lid_art(id), "url": spec.get("url", "")
	})

func _render_all() -> void:
	if DisplayServer.get_name() == "headless" or not _output.is_absolute_path():
		push_error("Use a rendered display and an absolute output path")
		_view.free()
		quit(1)
		return
	if DirAccess.make_dir_recursive_absolute(_output) != OK:
		_view.free()
		quit(1)
		return
	_view.transparent_bg = true
	_view.disable_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(_view)
	for info: Dictionary in Opener.PACK_CATALOG:
		await _pack(info, false)
	var readout: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/cards/s7_portfolio.json"))
	for extra: Dictionary in readout:
		await _pack(extra, true)
	for id: String in Boxes.SETS:
		await _case(id)
	if _filter.is_empty() and _report.size() != Opener.PACK_CATALOG.size() + readout.size() + Boxes.SETS.size():
		_bad = true
	if not _filter.is_empty() and _report.size() != _filter.size():
		_bad = true
	if not _bad:
		var index_path := _output.path_join("index.json")
		var index: Dictionary = {}
		if not _filter.is_empty() and FileAccess.file_exists(index_path):
			index = JSON.parse_string(FileAccess.get_file_as_string(index_path))
		index.merge(_report, true)
		var file := FileAccess.open(index_path, FileAccess.WRITE)
		if file:
			file.store_string(JSON.stringify(index, "  ", false) + "\n")
			file.close()
		else:
			_bad = true
	print("[render] total ", _report.size())
	_view.queue_free()
	await process_frame
	quit(1 if _bad else 0)
