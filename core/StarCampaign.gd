extends RefCounted
## 选关和战场之间只传片段 ID、称呼和本局卡组副本，不改大厅的出战卡组。
const Stage := preload("res://core/StarStage.gd")
const Settings := preload("res://core/GameSettings.gd")
const OPENING := "res://scenes/StarOpening.tscn"
const DUEL := "res://scenes/DuelArena.tscn"
const ROUTE := "star_opening_setup"
const BACK := "star_opening_return"
const CHAPTER := "mecha_horizon"
const OFFER := ["M8 · 轩辕变幻", "M1 · 赤炎", "M1 · 琉璃风阵", "M8 · 星武装机", "M1 · 海底人"]
const STAGES: Array[Stage] = [
	preload("res://data/cards/stararms/coffee.tres"),
	preload("res://data/cards/stararms/descent.tres"),
	preload("res://data/cards/stararms/pages.tres")
]
const SOURCE := "res://data/cards/star_rivals.json"
static var _rivals: Dictionary = {}

static func find_stage(key: String) -> Stage:
	for stage: Stage in STAGES:
		if stage.key == key: return stage
	return null

static func opponent(stage: Stage) -> Dictionary:
	if _rivals.is_empty():
		_rivals = JSON.parse_string(FileAccess.get_file_as_string(SOURCE)) as Dictionary
	return _rivals.get(stage.rival, {})

static func clean_name(value: String) -> String:
	var result := value.strip_edges().replace("\n", "").replace("\r", "").replace("\t", "").left(10)
	return result if not result.is_empty() else "搭档"

static func legal(deck: Dictionary) -> bool:
	if not deck.get("main") is Array or not deck.get("extra") is Array or not deck.get("side", []) is Array: return false
	if deck.main.is_empty() or not CardData.is_print_id(str(deck.main[0])): return false
	return bool(DeckManager.validate_deck(deck.main, deck.extra, deck.get("side", [])).is_legal)

static func decks() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var saved := DeckManager.list_saved_decks()
	var preferred := str(Settings.get_val("active_deck_name", "")).strip_edges()
	var selected := DeckManager.resolve_saved_deck_name(preferred)
	var active_key := DeckManager._safe_deck_name(selected) if not selected.is_empty() else ""
	if active_key in saved:
		saved.erase(active_key)
		saved.push_front(active_key)
	for key in saved:
		var deck := DeckManager.load_deck_from_file(key)
		if not DeckManager.is_playable_save(deck) or not CardData.is_print_id(str(deck.main[0])): continue
		var active := key == active_key
		var title := str(deck.deck_name)
		if title.strip_edges().is_empty(): title = key
		result.append({"id":"local/" + key, "label":("出战 · " if active else "自组 · ") + title, "deck":deck})
	var presets := DeckManager.get_preset_decks()
	for key: String in OFFER:
		var deck: Dictionary = presets[key]
		if legal(deck): result.append({"id":"preset/" + key, "label":key, "deck":deck})
	return result

static func prepare(stage: Stage, player_name: String, entry: Dictionary) -> Dictionary:
	if stage == null or not entry.has("deck") or not legal(entry.deck) or not legal(opponent(stage)): return {}
	return {"stage":stage.key, "name":clean_name(player_name), "deck_id":entry.id,
		"deck_label":entry.label, "main":entry.deck.main.duplicate(), "extra":entry.deck.extra.duplicate()}

static func launch(tree: SceneTree, setup: Dictionary) -> Error:
	tree.set_meta(ROUTE, setup.duplicate(true))
	var result := tree.change_scene_to_file(DUEL)
	if result != OK: tree.remove_meta(ROUTE)
	return result

static func take_setup(tree: SceneTree) -> Dictionary:
	if not tree.has_meta(ROUTE): return {}
	var setup: Dictionary = tree.get_meta(ROUTE)
	tree.remove_meta(ROUTE)
	return setup
