extends RefCounted
## Original interface paintings. Printed card textures use ScanArt instead.
## On the web, only the small crests ship in the PCK. Other textures are
## requested when shown. An old request can never replace a newer choice.

const BASE := "res://assets/illustrations/"
const WEB_INDEX := BASE + "web.json"
const MAX_PIXELS := 8 * 1024 * 1024
const MAX_REQUESTS := 4
const VECTOR_MARKS := {
	"crests/ronia": preload("res://assets/ui/hall/ronia.svg"),
	"crests/blades": preload("res://assets/ui/hall/blades.svg"),
}

static var _cache: Dictionary = {}
static var _pixels := 0
static var _pending: Dictionary = {}
static var _queue: Array[String] = []
static var _active := 0
static var _paths: Dictionary = {}

static func show_on(target: TextureRect, key: String, on_ready: Callable = Callable()) -> void:
	bind_art(target, key, func(texture: Texture2D) -> void:
		target.texture = texture
		if on_ready.is_valid():
			on_ready.call(texture)
	)

static func bind_art(target: Control, key: String, on_ready: Callable) -> void:
	if not is_instance_valid(target):
		return
	target.set_meta(&"illustration_key", key)
	if key.is_empty() or not on_ready.is_valid():
		return
	if VECTOR_MARKS.has(key):
		on_ready.call(VECTOR_MARKS[key])
		return
	if _cache.has(key):
		var saved: Texture2D = _cache[key]
		_cache.erase(key)
		_cache[key] = saved
		on_ready.call(saved)
		return
	var path := BASE + key + ".webp"
	# On a fresh local checkout, an .import can predate the generated .ctex.
	# Exported builds generally retain only the imported texture.
	if not OS.has_feature("web") and FileAccess.file_exists(path):
		var local := _decode(key, FileAccess.get_file_as_bytes(path))
		if local:
			on_ready.call(local)
		return
	if ResourceLoader.exists(path):
		var imported := ResourceLoader.load(path) as Texture2D
		if imported:
			on_ready.call(imported)
		return
	if not OS.has_feature("web"):
		return
	if _paths.is_empty() and FileAccess.file_exists(WEB_INDEX):
		_paths = JSON.parse_string(FileAccess.get_file_as_string(WEB_INDEX)) as Dictionary
	if not _paths.has(key):
		return
	if not _pending.has(key):
		_pending[key] = {}
		_queue.append(key)
	_pending[key][target.get_instance_id()] = on_ready
	# During scene setup SceneTree.root can still be busy adding children.
	_pump.call_deferred()

static func _is_current(id: int, key: String) -> bool:
	var node := instance_from_id(id) as Control
	return is_instance_valid(node) and not node.is_queued_for_deletion() and node.get_meta(&"illustration_key", "") == key

static func _pump() -> void:
	while _active < MAX_REQUESTS and not _queue.is_empty():
		var key: String = _queue.pop_front()
		var waiters: Dictionary = _pending[key]
		if not waiters.keys().any(func(id: int) -> bool: return _is_current(id, key)):
			_pending.erase(key)
			continue
		_active += 1
		_fetch(key)

static func _fetch(key: String) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var url := str(JavaScriptBridge.eval("new URL('illustrations/', document.baseURI).href")) + str(_paths[key])
	var req := HTTPRequest.new()
	tree.root.add_child(req)
	req.timeout = 12.0
	req.body_size_limit = 4 * 1024 * 1024
	var texture: Texture2D
	for attempt in 2:
		if req.request(url) != OK:
			break
		var response: Array = await req.request_completed
		if response[0] == HTTPRequest.RESULT_SUCCESS and response[1] == 200:
			texture = _decode(key, response[3])
			break
		if response[1] >= 400 and response[1] < 500:
			break
		if attempt == 0:
			await tree.create_timer(0.4).timeout
	req.queue_free()
	_active -= 1
	var waiters: Dictionary = _pending[key]
	_pending.erase(key)
	if texture:
		for id: int in waiters:
			var callback: Callable = waiters[id]
			if _is_current(id, key) and callback.is_valid():
				callback.call(texture)
	_pump()

static func _decode(key: String, data: PackedByteArray) -> Texture2D:
	if data.size() < 12 or data.slice(8, 12).get_string_from_ascii() != "WEBP":
		return null
	var img := Image.new()
	if img.load_webp_from_buffer(data) != OK:
		return null
	if key == "stories/origin":
		img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	var cost := tex.get_width() * tex.get_height()
	while not _cache.is_empty() and _pixels + cost > MAX_PIXELS:
		var oldest: String = _cache.keys()[0]
		var removed: Texture2D = _cache[oldest]
		_pixels -= removed.get_width() * removed.get_height()
		_cache.erase(oldest)
	_cache[key] = tex
	_pixels += cost
	return tex

static func clear_cache() -> void:
	_cache.clear()
	_pixels = 0
