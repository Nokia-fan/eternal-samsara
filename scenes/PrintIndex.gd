extends RefCounted
## 构筑图鉴与收藏册共用的只读检索资料。只存标题、来源和检索词，不改战斗数据。

const DB := preload("res://data/cards/CardDatabase.gd")
const Prints := preload("res://scenes/PrintShowcase.gd")
const Catalog := preload("res://scenes/PackCatalog.gd")
const OLD_IDS := {"ST1-60": "ST2-60", "ST1-61": "ST2-61", "ST1-62": "ST2-62"}
# 同一底号的两个文件可以是不同卡。下表按成对扫描图核对，见 docs/design/album_browser.md。
const SPECIAL := {
	"M1-34": "M1-34SP", "C1-12": "C1-12ALT", "C1-13": "C1-13ALT",
	"S10-26": "S10-26SP", "SS-31": "SS-31-ALT1",
}
const OTHER_CARD := ["S8-71", "S8-72", "S8-73", "S8-74", "S8-75", "S8-78", "S8-80", "S12-B03", "S13-A19", "SS-31"]
const OTHER_ART := ["M1-34", "M5-25", "M5-46", "M5-58", "M5-65", "M5-66", "M5-67", "M7-34", "C1-12", "C1-13"]
# 仅按构筑所用中文卡对应的图档号取图，原图鉴保留各自实印。
const DATA_ART := {
	"M4-55": "M4-53", "M6-68": "M6-68v1",
	"S8-71": "S8-71v1", "S8-72": "S8-72v1", "S8-73": "S8-73v1",
	"S8-74": "S8-74v1", "S8-75": "S8-75v1", "S12-B03": "S12-B03v1",
	"S8-78v1": "S8-78", "S8-80v1": "S8-80",
}

static var rows: Dictionary = {}
static var series_titles: Dictionary = {}
static var series_art: Dictionary = {}
static var series_order: Array[String] = []

## 只供按构筑卡号显示的页面使用。原图鉴及阅读器必须保留实印号。
static func deck_art_id(id: String) -> String:
	return str(DATA_ART.get(id, id))

## 组牌沿用原存档卡号和名称，搜索同时接受对应中文印本的题名。
static func deck_names(card: CardData) -> String:
	var art_id := deck_art_id(card.id)
	var title := Prints.printed_title(art_id)
	var names := card.card_name
	if title != card.card_name:
		names += " " + title
	if art_id == "S8-80":
		names += " 加雷恩 加雷思"
	return names

static func setup() -> void:
	if not rows.is_empty():
		return
	for pack: Dictionary in Catalog.PACK_CATALOG:
		if pack.mode == "series":
			series_titles[pack.code] = str(pack.label)
			series_art[pack.code] = str(pack.art)
	series_titles[DB.DIY_SERIES] = DB.DIY_TITLE
	var ids := {}
	for card: CardData in DB.get_all_playable_cards():
		if not OLD_IDS.has(card.id) and card.series_code != "MS":
			ids[card.id] = card
	for id: String in Catalog.ARCHIVE_TITLES:
		if not ids.has(id):
			ids[id] = null
	var groups := {}
	var unsorted := {}
	for id: String in ids:
		var row := _entry(id, ids)
		if not groups.has(row.series):
			groups[row.series] = []
		groups[row.series].append(id)
		unsorted[id] = row
	for series: String in series_titles:
		if groups.has(series):
			series_order.append(series)
	var remainder := groups.keys()
	remainder.sort_custom(_natural)
	for series: String in remainder:
		if not series_order.has(series):
			series_order.append(series)
	for series: String in series_order:
		groups[series].sort_custom(_natural)
		for id: String in groups[series]:
			rows[id] = unsorted[id]

static func _entry(id: String, ids: Dictionary) -> Dictionary:
	var card := ids[id] as CardData
	var title := Prints.printed_title(id)
	var series := id.get_slice("-", 0)
	var has_art := Catalog.ARCHIVE_TITLES.has(id)
	var terms := PackedStringArray([id, title])
	if id == "S8-80":
		terms.append("加雷恩")
	var alias: Variant = OLD_IDS.find_key(id)
	if alias:
		terms.append(str(alias))
	var traits := ""
	if card:
		if not card.series_code.is_empty():
			series = card.series_code
		var defaults := [] if DATA_ART.has(id) else card.subtypes
		traits = "  ·  ".join(Prints.notes(id).get("traits", defaults))
		terms.append(traits)
		if not DATA_ART.has(id):
			terms.append(card.card_name)
		terms.append(DB.diy_credit(card))
		has_art = card.art_source != "archive" or card.has_archive_art
	var base := id.get_slice("v", 0)
	var special_base: Variant = SPECIAL.find_key(id)
	if special_base:
		base = str(special_base)
	var alternate := ""
	var relation := ""
	if ids.has(base):
		for other: String in [base + "v1", base + "v2", str(SPECIAL.get(base, ""))]:
			if ids.has(other):
				alternate = other if id == base else base
				break
	if not alternate.is_empty():
		terms.append("同号版本")
		if base == "M6-68":
			relation = "异语版"
			terms.append("日文" if id == base else "中文")
			terms.append("红心女王 艾伦")
		elif base in OTHER_CARD:
			relation = "同号异卡"
		elif base in OTHER_ART:
			relation = "异画"
			terms.append("异图")
		else:
			relation = "同图"
		terms.append(relation)
	if title.contains("阿尔法"):
		terms.append("alpha")
	terms.append(str(series_titles.get(series, "")))
	return {"name": title, "series": series, "image": has_art, "traits": traits,
		"terms": " ".join(terms).to_lower(), "alternate": alternate, "relation": relation}

static func _natural(a: String, b: String) -> bool:
	return a.naturalnocasecmp_to(b) < 0

static func words(query: String) -> PackedStringArray:
	return query.strip_edges().replace("　", " ").to_lower().split(" ", false)

static func matches(terms: String, query: PackedStringArray) -> bool:
	for word: String in query:
		if not terms.contains(word):
			return false
	return true
