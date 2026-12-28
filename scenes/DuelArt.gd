extends RefCounted
## Choose the corresponding print without changing either the rules ID or the album.
## All asynchronous requests use ScanArt's own cancellation and cache keys.

const Index := preload("res://scenes/PrintIndex.gd")
const Scans := preload("res://scenes/ScanArt.gd")
const DB := preload("res://data/cards/CardDatabase.gd")

static func get_art_texture(card: CardData) -> Texture2D:
	if card == null:
		return null
	var id := Index.deck_art_id(card.id)
	return DB.get_art_texture(card if id == card.id else DB.get_card(id))

static func render(view: Control, id: String, use_thumb: bool = false) -> void:
	Scans.render(view, Index.deck_art_id(id), use_thumb)
