extends RefCounted
## All asynchronous requests use ScanArt's own cancellation and cache keys.

const Scans := preload("res://scenes/ScanArt.gd")
const DB := preload("res://data/cards/CardDatabase.gd")

static func get_art_texture(card: CardData) -> Texture2D:
	if card == null:
		return null
	return DB.get_art_texture(card)

static func render(view: Control, id: String, use_thumb: bool = false) -> void:
	Scans.render(view, id, use_thumb)
