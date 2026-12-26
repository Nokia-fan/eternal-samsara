extends SceneTree

const CardDatabaseRef := preload("res://data/cards/CardDatabase.gd")
const DeckManagerRef := preload("res://core/DeckManager.gd")
const AIPresetsScene := preload("res://scenes/AIPresets.tscn")
const DEVICES := {
	"ai_huandian_1":["M10-73","M8-79"],
	"ai_huandian_2":["SP-101","M9-83"],
	"ai_huandian_wind_earth":["SP-91","M9-83"],
	"ai_huandian_pure_fire":["SP-137","M9-70"]
}

func _init() -> void:
	CardDatabaseRef.initialize()
	var path := "res://data/cards/ai_presets.json"
	assert(FileAccess.file_exists(path), "ai_presets.json missing")
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	assert(parsed is Array, "ai_presets.json must be Array")
	var presets: Array = parsed
	assert(presets.size() >= 24, "Expected at least 24 AI presets, got %d" % presets.size())

	var required_themes := [
		"幻典战灵", "幽冥", "神眷", "空暝", "虚华", "灰瞳",
		"狼人", "星武装机", "F·J", "英灵", "童话", "元素使",
		"变形师", "昼夜行者", "植物", "羽系", "逆行者", "天行者"
	]
	var combined_names := ""
	var checked_devices := {}
	for p: Variant in presets:
		assert(p is Dictionary, "preset item must be Dictionary")
		var d: Dictionary = p
		var pid := str(d.get("id", ""))
		var pname := str(d.get("name", ""))
		var cat := str(d.get("category", ""))
		combined_names += " " + pname + " " + cat
		var cover_id := str(d.get("cover_id", ""))
		assert(CardDatabaseRef.get_card(cover_id) != null, "Invalid cover_id %s in %s" % [cover_id, pid])
		var main_ids: Array = d.get("main", [])
		var extra_ids: Array = d.get("extra", [])
		if "M10-74" in extra_ids:
			assert("M10-12" in main_ids, "美鞭缺少薛西斯 "+pid)
		if DEVICES.has(pid):
			for device: String in DEVICES[pid]:
				assert(device in main_ids,"%s 主卡组缺少 %s" % [pid,device])
			var count := 0
			for id: String in main_ids + extra_ids:
				if "Device" in CardDatabaseRef.get_card(id).card_name: count += 1
			assert(count <= 6,"%s 中有 %d 张 Device" % [pid,count])
			checked_devices[pid] = true
		var val: Dictionary = DeckManagerRef.validate_deck(main_ids, extra_ids)
		assert(val.is_legal, "Preset %s (%s) illegal: %s" % [pid, pname, str(val.errors)])
		assert(val.warnings.is_empty(), "Preset %s (%s) has warnings: %s" % [pid, pname, str(val.warnings)])

	assert(checked_devices.size() == DEVICES.size(),"幻典战灵预组缺失")
	for t: String in required_themes:
		assert(combined_names.contains(t), "Missing required theme: %s" % t)

	# 测试场景实例化与一键加入我的卡组
	var page: Control = AIPresetsScene.instantiate()
	root.add_child(page)
	if page._presets.is_empty():
		page._ready()
	assert(page._presets.size() == presets.size(), "Scene loaded wrong preset count: %d vs %d" % [page._presets.size(), presets.size()])
	assert(not page._selected_preset.is_empty(), "Scene did not auto-select first preset")
	var test_name := "AI · " + str(page._selected_preset.get("name", "预组"))
	page._on_add_to_my_decks()
	var loaded: Dictionary = DeckManagerRef.load_deck_from_file(test_name)
	assert(loaded.get("success", false), "Failed to load saved AI preset deck: %s" % test_name)
	assert((loaded.get("main", []) as Array).size() == (page._selected_preset.get("main", []) as Array).size(), "Saved main count mismatch")
	DeckManagerRef.delete_deck_file(test_name)
	page.queue_free()

	# 测试新建卡组递增命名与重命名
	var auto1 := DeckManagerRef.next_available_deck_name("tmp_test_new")
	assert(auto1 == "tmp_test_new 1", "Unexpected auto name 1: %s" % auto1)
	assert(DeckManagerRef.save_deck_to_file(auto1, presets[0].main, presets[0].extra), "Save auto1 failed")
	var auto2 := DeckManagerRef.next_available_deck_name("tmp_test_new")
	assert(auto2 == "tmp_test_new 2", "Unexpected auto name 2: %s" % auto2)
	assert(DeckManagerRef.rename_deck_file(auto1, "tmp_test_renamed_deck"), "Rename failed")
	assert(DeckManagerRef.load_deck_from_file("tmp_test_renamed_deck").get("success", false), "Renamed deck not found")
	assert(not DeckManagerRef.load_deck_from_file(auto1).get("success", false), "Old deck name still exists after rename")
	DeckManagerRef.delete_deck_file("tmp_test_renamed_deck")

	# 测试规则行构筑限制校验（必须有/不能有/属性种数上限）
	var bad_yingling: Array = presets[0].main.duplicate()
	bad_yingling[0] = "M7-23" # 诗蔻蒂：规则 我方卡组中不能放入特征『英灵』的战魂
	bad_yingling[1] = "M11-05" # 英灵特征
	var v_forbid := DeckManagerRef.validate_deck(bad_yingling, [])
	assert(not v_forbid.is_legal, "Rule-line forbid trait check failed for M7-23")

	var bad_mage: Array = presets[0].main.duplicate()
	bad_mage[0] = "M11-13" # 安倍晴明：规则 我方主卡组中必须放入二十二张以上的魔法
	var v_need := DeckManagerRef.validate_deck(bad_mage, [])
	assert(not v_need.is_legal, "Rule-line min spells check failed for M11-13")

	# 测试银河空刃（SP-154）、魔幻城堡（M14-74）、花神（M14-02）动态额外权限与备牌（Side Deck）
	var sj_spell := CardDatabaseRef.get_card("G2-212") # 神键—铳（特征：神键 魔法）
	assert(sj_spell != null, "G2-212 missing")
	var p_no_blade := DeckManagerRef.card_zone_permission(sj_spell, [])
	assert(bool(p_no_blade.can_main) and not bool(p_no_blade.can_extra), "Without SP-154, 神键 should be main-only")
	var p_with_blade := DeckManagerRef.card_zone_permission(sj_spell, ["SP-154"])
	assert(not bool(p_with_blade.can_main) and bool(p_with_blade.can_extra), "With SP-154, 神键 must go to extra")

	var flower := CardDatabaseRef.get_card("M14-02") # 花神·金凤花（此卡可以放入额外卡组）
	assert(flower != null, "M14-02 missing")
	var p_flower := DeckManagerRef.card_zone_permission(flower, [])
	assert(bool(p_flower.can_main) and bool(p_flower.can_extra), "Flower god should allow both main and extra")

	# 923.2 备牌内的战魂也要满足限定，普通魔法不受影响。
	var fantasy: Dictionary = presets.filter(func(d: Dictionary) -> bool: return d.id == "ai_huandian_1").front()
	var side := ["M9-05","M9-08","M1-98","M1-99","M1-100","M1-101","M1-102","M1-103","M1-104","M1-105"]
	var side_ok := DeckManagerRef.validate_deck(fantasy.main,fantasy.extra,side)
	assert(side_ok.is_legal and side_ok.side_count == 10,str(side_ok.errors))
	side[0] = "M1-01"
	var mixed := DeckManagerRef.validate_deck(fantasy.main,fantasy.extra,side)
	assert(not mixed.is_legal and "幻典战灵" in str(mixed.errors),str(mixed.errors))
	# 使用 16 张不同魔法，排除同名上限、特征限定等额外失败原因。
	var side_too_many := []
	for i in range(98,114): side_too_many.append("M1-%d" % i)
	var side_bad := DeckManagerRef.validate_deck(fantasy.main,fantasy.extra,side_too_many)
	assert(not side_bad.is_legal and side_bad.errors.size() == 1 and "备牌" in side_bad.errors[0],str(side_bad.errors))

	print("AI_PRESETS_OK count=%d themes=%d" % [presets.size(), required_themes.size()])
	quit(0)
