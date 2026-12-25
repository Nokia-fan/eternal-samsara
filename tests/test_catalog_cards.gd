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

	assert(ext_all.size() >= 3800, "expected >=3800 catalog cards, got %d" % ext_all.size())
	assert(playable_all.size() >= 4070, "expected >=4070 playable cards, got %d" % playable_all.size())
	assert(series_list.size() >= 65, "expected >=65 catalog series, got %d" % series_list.size())
	assert(core_all.size() == 301, "core pool size should remain 301, got %d" % core_all.size())

	for cid in ["M2-01", "SA-01", "FH-01", "G1-01", "S8-01"]:
		var c := CardDatabase.get_card(cid)
		assert(c != null, "missing catalog card: %s" % cid)
		assert(not c.card_name.is_empty(), "empty name for %s" % cid)
		assert(CardData.is_catalog_card(c), "%s should be marked catalog card" % cid)
		assert(c.art_source == "archive", "%s should load art from archive" % cid)
		print("  OK ", cid, " ", c.card_name, " elem=", c.primary_element, " cost=", c.total_cost, " ap/dp=", c.attack_power, "/", c.defense_power, " status=", c.data_status, " traits=", c.subtypes)

	for core_id in ["M1-01", "M8-01", "S12-C01", "EL-G1-BS-001"]:
		var cc := CardDatabase.get_card(core_id)
		assert(cc != null, "missing core card: %s" % core_id)
		assert(not CardData.is_catalog_card(cc), "%s should stay core card" % core_id)

	var m2_cards := CardDatabase.get_catalog_cards_by_series("M2")
	assert(m2_cards.size() >= 100, "expected >=100 M2 catalog cards, got %d" % m2_cards.size())
	var fh_cards := CardDatabase.get_catalog_cards_by_series("FH")
	assert(fh_cards.size() >= 100, "expected >=100 FH catalog cards, got %d" % fh_cards.size())

	print("PASS test_catalog_cards")
	quit()
