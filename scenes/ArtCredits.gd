extends RefCounted
## One painting can combine several print identities or different stages of one life.
## Image references, game effects and inferred connections have distinct roles.

const PATH := "res://data/cards/illustration_cast.json"
static var _cast: Dictionary = {}

# A gift box may carry a different painting on its lid. A three-box
# panorama has a continuous printed back, without a second illustration.
static func lid_art(id: String) -> String:
	match id.to_upper():
		"ANN": return "stories/ark"
		"FIRST": return "stories/four"
		"GODDESS", "SD": return "boxes/sd"
		_: return "packs/" + id.to_lower()


static func all() -> Dictionary:
	if _cast.is_empty():
		var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if doc is Dictionary:
			_cast = doc
	return _cast

static func entries(key: String) -> Array:
	return all().get(key, []) if not key.is_empty() else []

static func for_card(key: String, id: String) -> String:
	if key.is_empty() or id.is_empty():
		return ""
	var lines: PackedStringArray = []
	for item: Dictionary in entries(key):
		if item.id == id:
			lines.append("%s  ·  %s  /  %s\n%s" % [item.kind, item.who, item.where, item.detail])
	# The lid is a separate illustration. Keep its characters off the front.
	if lines.is_empty() and key.begins_with("boxes/"):
		var other := lid_art(key.get_file())
		if key == other:
			return ""
		var lid := for_card(other, id)
		if not lid.is_empty():
			return "盒顶  /  " + lid
	return "\n".join(lines)

static func references(key: String) -> Array[String]:
	var ids: Array[String] = []
	for item: Dictionary in entries(key):
		var id: String = item.id
		if not id.is_empty() and not ids.has(id):
			ids.append(id)
	return ids
