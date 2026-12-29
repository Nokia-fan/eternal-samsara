extends "res://tests/test_feedback_ui.gd"

const Room := preload("res://tools/wheel/engine/Match.gd")
const Zone := DeckManager.DeckZone
const ARMY := {
	4: ["P3-X06", "P3-X07"],
	5: ["M5-19"],
	6: ["M13-56", "P3-S11", "P3-S17"],
	8: ["M10-38", "P2-04"],
	10: ["M13-34", "P1-57", "GT-55"],
	20: ["P1-16", "P2-29", "P2-38", "P3-S24"],
	30: ["M1-09", "G1-63", "M2-05", "M3-08", "M4-12", "M4-61", "M5-69", "P1-32", "P1-58", "GT-103"],
	50: ["M1-27", "M1-65", "M1-66", "M1-90", "G1-47", "G1-48", "G2-30", "G2-31", "G2-139",
		"M2-20", "M7-34", "M7-34v1", "M7-43", "S9-100", "S9-96", "S9-98", "P1-15", "P1-30",
		"P1-51", "P1-60", "P1-68", "P2-23", "P2-24", "GT-54", "KS-08"],
	54: ["M6-46"],
	60: ["P2-53"],
}
const PRINTED := {
	2: ["MR-08"],
	0: ["S8-118", "S8-121", "S9-117", "ST-32", "ST3-11", "DF-48", "FH-35", "KS-25", "KS-35",
		"KS-60", "MR-15", "MR-50", "QX-37", "SA-06", "FH-41", "SA-12", "SA-21", "SA-33", "SA-52"],
	5: ["ST3-04", "ST3-14", "KS-09", "AS-25", "FH-36", "GT-14"],
	6: ["S9-53", "EL-01"],
	8: ["S8-41", "KS-43"],
}

func _repeat(id: String, n: int) -> Array[String]:
	var ids: Array[String] = []
	ids.resize(n)
	ids.fill(id)
	return ids

func _check_card(id: String, cap: int, army: bool) -> void:
	var c := card(id)
	assert(c and c.army_limit == (cap if army else 0), id)
	assert(DeckManager.copy_limit(c) == cap and c.unlimited_copies == (cap == 0), id)
	# 用西游军团补足主卡，同时满足奔波儿灞和灞波儿奔的 18 张西游战魂要求。
	for n: int in ([2] if cap == 2 else [4, cap if cap > 0 else 60]):
		var main := _repeat(id, n - 1)
		main.append_array(_repeat("P2-23" if id == "P2-53" else "P2-53", maxi(0, 50 - n)))
		assert(DeckManager.addition_error(c, Zone.MAIN, main, [], []).is_empty(), id)
		main.append(id)
		var result := DeckManager.validate_deck(main, [])
		assert(result.is_legal, id + str(result.errors))
		if cap > 0 and n == cap:
			assert(not DeckManager.addition_error(c, Zone.SIDE, main, [], []).is_empty(), id)
			var invalid := DeckManager.validate_deck(main, [], [id])
			assert(not invalid.is_legal and c.card_name in str(invalid.errors), id)
		if n == 60:
			assert(not DeckManager.addition_error(c, Zone.MAIN, main, [], []).is_empty(), id)

func _check_mixed() -> void:
	var main := _repeat("M13-34", 10) + _repeat("KS-43", 8) + _repeat("P2-53", 32)
	var extra := _repeat("MS-DARK", 25)
	var code := DeckManager.export_deck_to_code("黄巾力士", main, extra)
	var imported := DeckManager.import_deck_from_code(code)
	assert(imported.success and imported.main == main and imported.extra == extra)
	assert(Room.validate(imported).is_empty())
	for id: String in ["M13-34", "KS-43"]:
		assert(not DeckManager.validate_deck(main + [id], extra).is_legal, id)
		assert(not DeckManager.validate_deck([id] + main, extra).is_legal, id)
	var filler := _repeat("P2-53", 50)
	var soldiers := _repeat("AS-25", 3) + _repeat("GT-14", 2)
	assert(DeckManager.validate_deck(filler + soldiers, []).is_legal)
	assert(not DeckManager.validate_deck(filler + soldiers, [], ["GT-14"]).is_legal)
	assert(not DeckManager.validate_deck(filler, ["SP-105", "SP-105"]).is_legal)
	assert(not DeckManager.validate_deck(filler, ["M1-145", "G2-257"]).is_legal)
	assert(DeckManager.validate_deck(filler, ["M1-145"], ["G2-257", "M1-145"]).is_legal)
	assert(not DeckManager.validate_deck(filler, [], ["M1-145", "G2-257", "M1-145"]).is_legal)
	assert(not DeckManager.validate_deck(filler, [], _repeat("P2-19", 4)).is_legal)

func run() -> void:
	CardDatabase.initialize()
	for cap: int in ARMY:
		for id: String in ARMY[cap]: _check_card(id, cap, true)
	for cap: int in PRINTED:
		for id: String in PRINTED[cap]: _check_card(id, cap, false)
	for color: String in ["FIRE", "WATER", "WIND", "EARTH", "LIGHT", "DARK"]:
		var stone := "MS-" + color
		var full := _repeat(stone, 25)
		assert(DeckManager.validate_deck(_repeat("P2-53", 50), full).is_legal)
		assert(not DeckManager.addition_error(card(stone), Zone.EXTRA, [], full, []).is_empty())
	_check_mixed()
	print("PASS army, printed limits, stones and mixed prints")
	assert(change_scene_to_file("res://scenes/DeckBuilder.tscn") == OK)
	await scene_changed
	await frame()
	var b := current_scene as DeckBuilder
	b.main_deck_ids.clear()
	b.side_deck_ids.clear()
	b.extra_deck_ids.assign(["M10-98", "M10-98"])
	b._inspect_card(card("M10-98"))
	await press(b.btn_add_extra, true)
	assert(b.btn_add_extra.disabled and b.extra_deck_ids.size() == 3)
	b._on_add_to_extra_pressed()
	b._quick_add_card(card("M10-98"))
	b._modify_card_count("M10-98", 1, false)
	assert(b.extra_deck_ids.size() == 3)
	b._modify_card_count("M10-98", -1, false)
	assert(not b.btn_add_extra.disabled)
	b._quick_add_card(card("M10-98"))
	assert(b.extra_deck_ids.size() == 3)
	# 花神可放主卡或额外。备牌先放，任何入口都不能绕过合计三张。
	b.extra_deck_ids.clear()
	b._inspect_card(card("M14-24"))
	b._on_add_to_side_pressed()
	b._on_add_to_extra_pressed()
	b._on_add_to_main_pressed()
	b._modify_card_count("M14-24", 1, true)
	b._quick_add_card(card("M14-24"))
	b._on_add_to_side_pressed()
	b._on_add_to_extra_pressed()
	assert(b.main_deck_ids == ["M14-24"] and b.extra_deck_ids == ["M14-24"] and b.side_deck_ids == ["M14-24"])
	b.main_deck_ids.assign(_repeat("M13-34", 10) + _repeat("KS-43", 7))
	b._quick_add_card(card("KS-43"))
	b._modify_card_count("KS-43", 1, true)
	b._quick_add_card(card("M13-34"))
	assert(b.main_deck_ids.count("M13-34") == 10 and b.main_deck_ids.count("KS-43") == 8)
	print("PASS copy limits in editor, touch, quick add, plus and removal")
	quit()
