extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var ui := load("res://scenes/DeckBuilder.tscn").instantiate() as DeckBuilder
	root.add_child(ui)
	await process_frame
	ui.series.select(ui.indexed.find(""))
	ui.main_deck_ids.clear()
	ui.extra_deck_ids.clear()
	ui.search_edit.text = "辛菲"
	ui.filter_search = ui.search_edit.text
	ui._refresh_catalog()
	var hero := CardDatabase.get_card("M11-45")
	var bear := CardDatabase.get_card("M11-46")
	var knight := CardDatabase.get_card("M11-44")
	assert(hero in ui._active_cards and bear in ui._active_cards and knight not in ui._active_cards)
	assert(knight.card_name == "邪道骑士" and knight.attack_power == 7 and knight.defense_power == 5 and knight.total_cost == 6)
	assert(bear.card_name == "冰天之暴熊—辛菲特利" and bear.total_cost == 10 and bear.element_cost[Enums.Element.LIGHT] == 5)
	assert(bear.attack_power == 8 and bear.defense_power == 8 and bear.unique_group == "辛菲特利")
	assert(not DeckManager.card_zone_permission(bear,[]).can_main)
	ui._quick_add_card(hero)
	ui._quick_add_card(bear)
	assert(ui.main_deck_ids == ["M11-45"] and ui.extra_deck_ids == ["M11-46"])
	if DisplayServer.get_name() != "headless" and OS.has_environment("EW_SINFI_IMAGE"):
		await create_timer(2.6).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment("EW_SINFI_IMAGE"))
	ui.queue_free()
	await process_frame
	print("PASS 辛菲双卡检索、主卡与额外构筑、邪道骑士印号")
	quit()
