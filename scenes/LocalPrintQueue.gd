extends RefCounted
## 构筑卡库的本机缩略图队列。仅文件读取在工作线程，卡图、节点和缓存始终归主线程。

const Scans := preload("res://scenes/ScanArt.gd")

var _pending: Dictionary = {}
var _target: WeakRef
var _task_id := -1
var _sequence := 0

func request(button: Button, id: String) -> void:
	button.set_meta(&"scan", id)
	button.set_meta(&"scan_thumb", true)
	var cached := Scans._cache_get(Scans._thumb_cache, id)
	if cached:
		Scans._assign(button, id, cached)
		return
	_pending[button.get_instance_id()] = {"target": weakref(button), "id": id}
	_pump()

func forget(button: Button) -> void:
	_pending.erase(button.get_instance_id())
	if _target and _target.get_ref() == button:
		_target = null

func cancel() -> void:
	_pending.clear()
	_target = null

func close() -> void:
	cancel()
	# 退出页面时至多等待一次读盘。旧回调不能接管再次进树后的任务。
	_sequence += 1
	if _task_id >= 0:
		WorkerThreadPool.wait_for_task_completion(_task_id)
		_task_id = -1

func _live_button(target: WeakRef, id: String) -> Button:
	var button := target.get_ref() as Button if target else null
	if button and button.is_inside_tree() and not button.is_queued_for_deletion() and button.get_meta(&"scan", "") == id:
		return button
	return null

func _pump() -> void:
	if _task_id >= 0:
		return
	while not _pending.is_empty():
		var key: int = _pending.keys()[0]
		var job: Dictionary = _pending[key]
		_pending.erase(key)
		var id: String = job.id
		var button := _live_button(job.target, id)
		if not button:
			continue
		var cached := Scans._cache_get(Scans._thumb_cache, id)
		if cached:
			Scans._assign(button, id, cached)
			continue
		_target = job.target
		_sequence += 1
		_task_id = WorkerThreadPool.add_task(_read.bind(id, _sequence))
		return

func _read(id: String, sequence: int) -> void:
	var source := FileAccess.open("res://thumbs/%s.webp" % id, FileAccess.READ)
	if not source:
		source = FileAccess.open("res://archive/%s.webp" % id, FileAccess.READ)
	var bytes := source.get_buffer(source.get_length()) if source else PackedByteArray()
	_finish.call_deferred(id, sequence, bytes)

func _finish(id: String, sequence: int, bytes: PackedByteArray) -> void:
	if sequence != _sequence or _task_id < 0:
		return
	WorkerThreadPool.wait_for_task_completion(_task_id)
	_task_id = -1
	var button := _live_button(_target, id)
	_target = null
	if button:
		var texture := Scans._cache_get(Scans._thumb_cache, id)
		if not texture and not bytes.is_empty():
			texture = Scans._decode_bytes(id, bytes, true)
		if texture:
			Scans._assign(button, id, texture)
		else:
			button.text = id + "\n暂无卡图"
			button.tooltip_text = id + " · 暂无卡图"
	_pump()
