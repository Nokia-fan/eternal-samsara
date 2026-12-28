extends SceneTree

func _init() -> void:
	run.call_deferred()

func run() -> void:
	CardDatabase.initialize()
	var core_all := CardDatabase.get_all_cards()
	var ext_all := CardDatabase.get_catalog_cards()
	var playable_all := CardDatabase.get_all_playable_cards()
	var series_list := CardDatabase.get_catalog_series()
	print("core_all=", core_all.size(), " ext_all=", ext_all.size(), " playable_all=", playable_all.size(), " ext_series=", series_list.size())

	# 多个系列已由图鉴转入主注册表。两表不重复，合并后每张印刷卡都能按编号取回。
	var by_series := {}
	var ids := {}
	for c: CardData in playable_all:
		assert(not ids.has(c.id) and CardDatabase.get_card(c.id) == c,c.id)
		ids[c.id] = true
		var code := c.id.get_slice("-",0)
		by_series[code] = int(by_series.get(code,0))+1
	for code: String in series_list:
		var from_catalog := CardDatabase.get_catalog_cards_by_series(code)
		assert(not from_catalog.is_empty())
		for c: CardData in from_catalog:
			assert(c in ext_all and c not in core_all and c.series_code == code)
	assert(ext_all.size() >= 167 and core_all.size() >= 3999)
	assert(playable_all.size() >= 4070, "expected >=4070 playable cards, got %d" % playable_all.size())
	assert(by_series.size() >= 65 and by_series.MS == 6)
	assert(playable_all.size() == core_all.size() - 31 + ext_all.size())

	for cid in ["M2-01", "SA-01", "FH-01", "G1-01", "S8-01"]:
		var c := CardDatabase.get_card(cid)
		assert(c != null, "missing catalog card: %s" % cid)
		assert(not c.card_name.is_empty(), "empty name for %s" % cid)
		assert(ids.has(cid) and CardData.is_print_id(cid))
		assert(c.art_source == "archive", "%s should load art from archive" % cid)
		print("  OK ", cid, " ", c.card_name, " elem=", c.primary_element, " cost=", c.total_cost, " ap/dp=", c.attack_power, "/", c.defense_power, " status=", c.data_status, " traits=", c.subtypes)

	for core_id in ["GT-153", "GT-174", "M1-01", "M8-01", "S12-C01", "EL-G1-BS-001"]:
		var cc := CardDatabase.get_card(core_id)
		assert(cc != null, "missing core card: %s" % core_id)
		assert(not CardData.is_catalog_card(cc), "%s should stay core card" % core_id)

	assert(by_series.M2 >= 100 and by_series.FH >= 100)

	print("PASS test_catalog_cards")
	quit()
