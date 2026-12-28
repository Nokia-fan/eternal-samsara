extends RefCounted

# Card scans never enter the rules registry until their data have been reviewed.
const THEMES := ["幻典战灵","黄道卫士","二重命运","童话"]
const MAX_CONCURRENT := 8
const MAX_THUMB_CACHE := 260
const MAX_FULL_CACHE := 48
const DIRECT_INDEX := "res://data/cards/web_direct.json"

static func related(topic: String) -> Array[String]:
	var found: Array[String] = []
	for key: String in packs:
		for id: String in packs[key]:
			if str(terms.get(id, "")).contains(topic):
				found.append(id)
	return found

static var packs: Dictionary = {}
static var terms: Dictionary = {}
static var recent: Dictionary = {}
static var _thumb_cache: Dictionary = {}
static var _queue: Array[Dictionary] = []
static var _inflight: Dictionary = {} # key ("t:"+id or "f:"+id) -> Array[Control]
static var _active: int = 0
static var _no_thumb: Dictionary = {}
static var _direct: Dictionary = {}
static var _direct_loaded := false
static var _revisions: Dictionary = {}

static func has_web_thumbnail(id: String) -> bool:
	if not _direct_loaded:
		_direct_loaded = true
		if FileAccess.file_exists(DIRECT_INDEX):
			var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIRECT_INDEX))
			if manifest is Dictionary:
				_direct = manifest
	return not (_direct.has(id) or _no_thumb.has(id))

static func web_filename(id: String) -> String:
	if _revisions.is_empty():
		_revisions = JSON.parse_string(FileAccess.get_file_as_string("res://data/cards/recovered_images.json")) as Dictionary
	var name := id.uri_encode() + ".webp"
	return name + "?v=" + str(_revisions[id]) if _revisions.has(id) else name

static func cancel_pending() -> void:
	_queue.clear()

static func clear_caches() -> void:
	_queue.clear()
	_thumb_cache.clear()
	recent.clear()
	_no_thumb.clear()

static func setup() -> void:
	if not packs.is_empty():
		return
	packs = JSON.parse_string(FileAccess.get_file_as_string("res://data/cards/archive.json"))
	terms = JSON.parse_string(FileAccess.get_file_as_string("res://data/cards/terms.json"))

static func _cache_get(cache: Dictionary, id: String) -> Texture2D:
	if not cache.has(id):
		return null
	var tex: Texture2D = cache[id]
	# Refresh LRU order
	cache.erase(id)
	cache[id] = tex
	return tex

static func _cache_put(cache: Dictionary, id: String, tex: Texture2D, max_size: int) -> void:
	if cache.has(id):
		cache.erase(id)
	elif cache.size() >= max_size:
		cache.erase(cache.keys()[0])
	cache[id] = tex

static func render(view: Control, id: String, use_thumb: bool = false) -> void:
	if not is_instance_valid(view):
		return
	view.set_meta("scan", id)
	view.set_meta("scan_thumb", use_thumb)
	if not view.is_inside_tree():
		view.tree_entered.connect(func() -> void:
			if is_instance_valid(view) and view.get_meta("scan", "") == id:
				render(view, id, use_thumb)
		, Object.CONNECT_ONE_SHOT)
		return
	# 战场指示物只有规则名称及数值，没有独立印号。保留已有文字和攻防徽标。
	if id.begins_with("TOKEN-"):
		if view is TextureRect: view.texture = null
		return
	if CardDatabase.NUMBERED_PHOTOS.has(id):
		var photo := CardDatabase.numbered_photo(id)
		if photo: _assign(view,id,photo,false)
		return
	if id in ["SP-162", "SP-163", "SP-164", "SP-165", "SP-166"]:
		var card := CardDatabase.get_card(id)
		var diy_art := CardDatabase.get_art_texture(card)
		if diy_art:
			_assign(view, id, diy_art, false)
			return
	# Coalesce gallery tiles and enlarged views of small originals, including
	# the cache lookup before starting a second network transfer.
	if use_thumb and OS.has_feature("web"):
		use_thumb = has_web_thumbnail(id)
	var cache := _thumb_cache if use_thumb else recent
	var cached := _cache_get(cache, id)
	if cached:
		_assign(view, id, cached, false)
		return
	if not use_thumb:
		var fallback_thumb := _cache_get(_thumb_cache, id)
		if fallback_thumb:
			_assign(view, id, fallback_thumb, false)
	if not OS.has_feature("web"):
		var local_path := ""
		if use_thumb and FileAccess.file_exists("res://thumbs/" + id + ".webp"):
			local_path = "res://thumbs/" + id + ".webp"
		elif FileAccess.file_exists("res://archive/" + id + ".webp"):
			local_path = "res://archive/" + id + ".webp"
		if local_path.is_empty():
			view.tooltip_text = id + " · 暂无卡图"
			if view is Button and not view.has_meta("keep_scan_text"):
				view.text = id + "\n暂无卡图"
			return
		var tex := _decode_bytes(id, FileAccess.get_file_as_bytes(local_path), use_thumb)
		if tex:
			_assign(view, id, tex, false)
		return
	_enqueue(view, id, use_thumb, 0)

static func _req_key(id: String, try_thumb: bool) -> String:
	return ("t:" if try_thumb else "f:") + id

static func _enqueue(view: Control, id: String, try_thumb: bool, attempt: int) -> void:
	var key := _req_key(id, try_thumb)
	if _inflight.has(key):
		var waiters: Array = _inflight[key]
		if not waiters.has(view):
			waiters.append(view)
		return
	_queue.append({"view": view, "id": id, "thumb": try_thumb, "attempt": attempt})
	# A new scene may still be attaching itself to SceneTree.root.
	_pump.call_deferred()

static func _pump() -> void:
	if _active > 0 and _inflight.is_empty():
		_active = 0
	while _active < MAX_CONCURRENT and not _queue.is_empty():
		var job: Dictionary = _queue.pop_front()
		var view: Control = job.view
		var id: String = job.id
		var try_thumb: bool = job.thumb
		var attempt: int = job.attempt
		if not is_instance_valid(view) or not view.is_inside_tree() or view.get_meta("scan", "") != id:
			continue
		var cache := _thumb_cache if try_thumb else recent
		var cached := _cache_get(cache, id)
		if cached:
			_assign(view, id, cached, false)
			continue
		var key := _req_key(id, try_thumb)
		if _inflight.has(key):
			var waiters: Array = _inflight[key]
			if not waiters.has(view):
				waiters.append(view)
			continue
		_inflight[key] = [view]
		_active += 1
		_fetch(view, id, try_thumb, attempt, key)

static func _fetch(host: Control, id: String, try_thumb: bool, attempt: int, key: String) -> void:
	var tree_root: Window = null
	if is_instance_valid(host) and host.is_inside_tree():
		tree_root = host.get_tree().root
	elif Engine.get_main_loop() is SceneTree:
		tree_root = (Engine.get_main_loop() as SceneTree).root
	if tree_root == null:
		_inflight.erase(key)
		_active = maxi(0, _active - 1)
		_pump()
		return
	var request := HTTPRequest.new()
	tree_root.add_child(request)
	request.timeout = 18
	var folder := "thumbs/" if try_thumb else "archive/"
	request.request_completed.connect(func(_result: int, code: int, _headers: PackedStringArray, bytes: PackedByteArray) -> void:
		request.queue_free()
		var waiters: Array = _inflight.get(key, [])
		_inflight.erase(key)
		_active = maxi(0, _active - 1)
		if code == 200:
			var tex := _decode_bytes(id, bytes, try_thumb)
			if tex:
				for w in waiters:
					if is_instance_valid(w):
						_assign(w, id, tex, false)
				_pump()
				return
		if try_thumb and code == 404:
			_no_thumb[id] = true
			for w in waiters:
				if is_instance_valid(w) and w.is_inside_tree() and w.get_meta("scan", "") == id:
					_enqueue(w, id, false, 0)
			_pump()
			return
		for w in waiters:
			if is_instance_valid(w):
				_retry(w, id, try_thumb, attempt)
		_pump()
	)
	var origin := str(JavaScriptBridge.eval("new URL('%s',document.baseURI).href" % folder))
	if request.request(origin + web_filename(id)) != OK:
		request.queue_free()
		var waiters: Array = _inflight.get(key, [])
		_inflight.erase(key)
		_active = maxi(0, _active - 1)
		for w in waiters:
			if is_instance_valid(w):
				_retry(w, id, try_thumb, attempt)
		_pump()

static func _retry(view: Control, id: String, try_thumb: bool, attempt: int) -> void:
	if not is_instance_valid(view) or not view.is_inside_tree() or view.get_meta("scan", "") != id:
		return
	if attempt < 2:
		view.get_tree().create_timer(0.4 * (attempt + 1)).timeout.connect(_enqueue.bind(view, id, try_thumb, attempt + 1))
	else:
		view.tooltip_text = id + " · 加载失败，请检查网络与登录状态"
		if view is Button and not view.has_meta("keep_scan_text"):
			view.text = id + "\n加载失败"

static func _decode_bytes(id: String, bytes: PackedByteArray, is_thumb: bool) -> Texture2D:
	var img := Image.new()
	if img.load_webp_from_buffer(bytes) != OK:
		return null
	var tex := ImageTexture.create_from_image(img)
	var cache := _thumb_cache if is_thumb else recent
	var max_size := MAX_THUMB_CACHE if is_thumb else MAX_FULL_CACHE
	_cache_put(cache, id, tex, max_size)
	return tex

static func _assign(view: Control, id: String, tex: Texture2D, animate: bool = false) -> void:
	if not is_instance_valid(view) or view.get_meta("scan", "") != id:
		return
	if view is Button:
		view.icon = tex
		if not view.get_meta("keep_scan_text",false): view.text = ""
	elif view is TextureRect:
		view.texture = tex
		view.visible = true
		if view.has_meta("on_tex_loaded"):
			var cb: Variant = view.get_meta("on_tex_loaded")
			if cb is Callable and cb.is_valid():
				cb.call(tex)
	if animate:
		view.create_tween().tween_property(view, "modulate:a", 1.0, 0.16).from(0.55)
