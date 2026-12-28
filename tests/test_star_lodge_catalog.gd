extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var ui := load("res://scenes/DeckBuilder.tscn").instantiate() as DeckBuilder
	root.add_child(ui)
	await process_frame
	ui.series.select(ui.indexed.find("SS"))
	ui.main_deck_ids.clear()
	ui.filter_search = "星宿"
	ui._refresh_catalog()
	var expected := {"SS-03":["亢宿",5,4,4],"SS-06":["心宿",4,3,3],"SS-13":["星宿",4,3,3],"SS-22":["毕宿",3,4,2]}
	for id: String in expected:
		var c := CardDatabase.get_card(id)
		assert(c and c in ui._active_cards and c.has_archive_art)
		assert([c.card_name,c.total_cost,c.attack_power,c.defense_power] == expected[id])
		assert("星宿" in c.subtypes and c.is_instant == (id=="SS-13"))
		ui._quick_add_card(c)
		assert(id in ui.main_deck_ids)
	ui.search_edit.text = "SS-13"
	ui.filter_search = ui.search_edit.text
	ui._refresh_catalog()
	assert(ui._active_cards.size() == 1 and ui.inspected_card.id == "SS-13")
	await create_timer(2.5).timeout
	if DisplayServer.get_name() != "headless" and OS.has_environment("EW_LODGE_IMAGE"):
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment("EW_LODGE_IMAGE"))
	ui.queue_free()
	await process_frame
	print("PASS SS 亢宿、心宿、星宿、毕宿 · 构筑检索及加入主卡组")
	quit()
