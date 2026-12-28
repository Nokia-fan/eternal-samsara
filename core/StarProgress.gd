extends RefCounted
## 独立本地存档。只记录昵称、选择和已过关 ID，既不保存牌表也不接入云端。
const Campaign := preload("res://core/StarCampaign.gd")
const VERSION := 1
var nickname := ""
var deck_id := ""
var completed: Array[String] = []
var _path: String
var _future := false

func _init() -> void:
	_path = DeckManager._decks_dir().trim_suffix("/") + "_star_opening.json"
	reload()

func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path)) != OK or not parser.data is Dictionary: return {}
	var fields: Dictionary = parser.data
	if not fields.get("version") is float and not fields.get("version") is int: return {}
	if int(fields.version) > VERSION: _future = true
	if int(fields.version) != VERSION or not fields.get("completed") is Array: return {}
	if not fields.get("nickname") is String or not fields.get("deck_id") is String: return {}
	return fields

func reload() -> void:
	_future = false
	var fields := _read(_path)
	if fields.is_empty(): fields = _read(_path + ".bak")
	nickname = Campaign.clean_name(fields.nickname) if fields.has("nickname") else ""
	deck_id = str(fields.get("deck_id", ""))
	completed.clear()
	for key: Variant in fields.get("completed", []):
		if key is String and Campaign.find_stage(key) != null and not completed.has(key):
			completed.append(key)

func suggested_index() -> int:
	for i in Campaign.STAGES.size():
		if Campaign.STAGES[i].key not in completed: return i
	return 0

func record(setup: Dictionary, won: bool) -> bool:
	if _future or not Campaign.find_stage(str(setup.stage)): return false
	nickname = Campaign.clean_name(setup.name)
	deck_id = setup.deck_id
	if won and setup.stage not in completed: completed.append(setup.stage)
	var payload := {"version":VERSION, "nickname":nickname, "deck_id":deck_id, "completed":completed}
	var temp := _path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if not file: return false
	file.store_string(JSON.stringify(payload))
	file.flush()
	var written := file.get_error() == OK
	file.close()
	if not written or _read(temp).is_empty(): return false
	# 不用损坏的主档覆盖上次完整备份。未知的较新版本只读。
	var previous := _read(_path)
	if _future: return false
	if not previous.is_empty() and DirAccess.rename_absolute(_path, _path + ".bak") != OK: return false
	return DirAccess.rename_absolute(temp, _path) == OK
