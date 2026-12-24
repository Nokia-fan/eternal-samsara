extends RefCounted

# Card scans never enter the rules registry until their data have been reviewed.
const THEMES := ["幻典战灵","黄道卫士","二重命运","童话"]

static func related(topic: String) -> Array[String]:
	var found: Array[String] = []
	for key: String in packs:
		for id: String in packs[key]:
			if str(terms.get(id,"")).contains(topic):
				found.append(id)
	return found

static var packs: Dictionary = {}
static var terms: Dictionary = {}
static var recent: Dictionary = {}

static func setup() -> void:
	if not packs.is_empty():
		return
	packs = JSON.parse_string(FileAccess.get_file_as_string("res://data/cards/archive.json"))
	terms = JSON.parse_string(FileAccess.get_file_as_string("res://data/cards/terms.json"))

static func render(view: Control, id: String) -> void:
	view.set_meta("scan",id)
	if recent.has(id):
		_assign(view,id,recent[id])
		return
	if not OS.has_feature("web"):
		_decode(view,id,FileAccess.get_file_as_bytes("res://archive/"+id+".webp"))
		return
	_fetch(view,id,0)

static func _fetch(view: Control,id: String,attempt: int) -> void:
	if not is_instance_valid(view) or view.get_meta("scan","") != id: return
	if recent.has(id):
		_assign(view,id,recent[id])
		return
	var request := HTTPRequest.new()
	view.add_child(request)
	request.timeout = 30
	request.request_completed.connect(func(_result: int, code: int, _headers: PackedStringArray, bytes: PackedByteArray) -> void:
		request.queue_free()
		if code == 200 and _decode(view,id,bytes): return
		_retry(view,id,attempt)
	)
	var origin := str(JavaScriptBridge.eval("new URL('archive/',document.baseURI).href"))
	if request.request(origin + id.uri_encode() + ".webp") != OK:
		request.queue_free()
		_retry(view,id,attempt)

static func _retry(view: Control,id: String,attempt: int) -> void:
	if view.get_meta("scan","") != id: return
	if attempt < 2:
		view.get_tree().create_timer(0.6*(attempt+1)).timeout.connect(_fetch.bind(view,id,attempt+1))
	else:
		view.tooltip_text = id+" · 加载失败，请检查网络与登录状态"
		if view is Button: view.text = id+"\n加载失败"

static func _decode(view: Control,id: String,bytes: PackedByteArray) -> bool:
	if view.get_meta("scan","") != id: return true
	var img := Image.new()
	if img.load_webp_from_buffer(bytes) != OK:
		view.tooltip_text = id+" · 图片不可用"
		return false
	var tex := ImageTexture.create_from_image(img)
	if recent.size() >= 36:
		recent.erase(recent.keys()[0])
	recent[id] = tex
	_assign(view,id,tex)
	return true

static func _assign(view: Control,id: String,tex: Texture2D) -> void:
	if view.get_meta("scan","") != id:
		return
	if view is Button:
		view.icon = tex
		view.text = ""
	elif view is TextureRect:
		view.texture = tex
	view.create_tween().tween_property(view,"modulate:a",1.0,0.24).from(0.45)
