extends SceneTree

const UIThemeRef := preload("res://core/UITheme.gd")
const GameSettingsRef := preload("res://core/GameSettings.gd")
const SettingsDialogRef := preload("res://scenes/SettingsDialog.gd")
const DeckManagerRef := preload("res://core/DeckManager.gd")

func _init() -> void:
	run.call_deferred()

func run() -> void:
	# 1. 多系列主题构建校验
	for tid: String in UIThemeRef.THEME_ORDER:
		var t := UIThemeRef.build_theme(tid)
		assert(t != null, "theme build failed: " + tid)
	GameSettingsRef.set_val("theme_id", "mecha", false)
	assert(GameSettingsRef.get_theme_id() == "mecha")
	GameSettingsRef.set_val("theme_id", "samsara", false)

	# 2. DeckManager 过滤 __active_duel_deck__ 与详情/重命名
	var sample_main: Array[String] = []
	for i in 17:
		for c in 3:
			sample_main.append("M1-%02d" % (i + 1))
	assert(DeckManagerRef.save_deck_to_file("__active_duel_deck__", sample_main, []))
	assert(DeckManagerRef.save_deck_to_file("_ui_test_deck_a", sample_main, []))
	var saved := DeckManagerRef.list_saved_decks()
	assert(not saved.has("__active_duel_deck__"), "internal __active_duel_deck__ must be hidden")
	assert(saved.has("_ui_test_deck_a"), "saved deck should appear in list")
	var details := DeckManagerRef.list_saved_decks_detailed()
	var found_a := false
	for item: Dictionary in details:
		if item.file_key == "_ui_test_deck_a":
			found_a = true
			assert(int(item.main_count) == 51)
	assert(found_a, "detailed list missing saved deck")
	assert(DeckManagerRef.rename_deck_file("_ui_test_deck_a", "_ui_test_deck_b"))
	assert(DeckManagerRef.list_saved_decks().has("_ui_test_deck_b"))
	assert(not DeckManagerRef.list_saved_decks().has("_ui_test_deck_a"))
	assert(DeckManagerRef.delete_deck_file("_ui_test_deck_b"))

	# 3. Home + SettingsDialog 挂载与实时换肤
	var home := load("res://scenes/Home.tscn").instantiate() as Control
	root.add_child(home)
	await process_frame
	var dlg := SettingsDialogRef.open(home)
	await process_frame
	GameSettingsRef.set_val("theme_id", "sanctuary", false)
	await process_frame
	GameSettingsRef.set_val("theme_id", "samsara", false)
	dlg.queue_free()
	home.queue_free()
	await process_frame

	# 4. StoryMode 章节切换
	var story := load("res://scenes/StoryMode.tscn").instantiate() as Control
	root.add_child(story)
	await process_frame
	story.call("_select_chapter", 1)
	story.call("_select_chapter", 0)
	story.queue_free()
	await process_frame

	# 5. DeckBuilder 搜索结果栏 + 不隐藏中间栏 + 卡组管理弹窗
	var builder := load("res://scenes/DeckBuilder.tscn").instantiate() as DeckBuilder
	root.add_child(builder)
	await process_frame
	builder.filter_search = "完全不存在的检索词xyz"
	builder._refresh_catalog()
	await process_frame
	assert(builder.get_node("MainLayout/MiddleCol").visible, "searching 0 hits must NOT hide MiddleCol")
	assert(builder._result_label != null and builder._result_label.text.contains("0 张"))
	builder._on_load_pressed()
	await process_frame
	assert(builder._saved_dialog != null and is_instance_valid(builder._saved_dialog))
	builder._saved_dialog.queue_free()
	# 验证快捷/拖拽入组与费用曲线更新
	var before_cnt := builder.main_deck_ids.size()
	builder.call("_quick_add_card", CardDatabase.get_card("M1-15"))
	assert(builder.main_deck_ids.size() == before_cnt + 1, "quick add should append 1 copy")
	assert(builder._curve_bars.size() == 7, "mana curve should render 7 buckets")
	builder.queue_free()
	await process_frame

	# 5.5 DuelArena 伪 3D 透视 Shader + 中央直击靶区验证
	var arena := load("res://scenes/DuelArena.tscn").instantiate() as DuelArena
	root.add_child(arena)
	await process_frame
	arena._tilt(true)
	assert(arena.p0_atk_slots[0].art.material is ShaderMaterial, "tilt should attach perspective ShaderMaterial")
	arena._tilt(false)
	assert(arena.p0_atk_slots[0].art.material == null, "flat mode should clear perspective material")
	assert(is_instance_valid(arena._hero_target_btn), "central hero direct target must exist")
	arena.queue_free()
	await process_frame

	# 6. PackOpener 拟真开包货架 + 撕包 + 翻牌流程
	var pack_album := ConfigFile.new()
	var pack_opener := preload("res://scenes/PackOpener.gd").open(root, pack_album, "", func() -> void: pass, func() -> void: pass)
	await process_frame
	pack_opener.call("_show_tear_stage")
	await process_frame
	pack_opener.call("_roll_and_show_reveal")
	await process_frame
	assert((pack_opener.get("_drawn_items") as Array).size() == 8, "default booster pack should draw 8 cards")
	pack_opener.call("_flip_one", 0)
	await process_frame
	pack_opener.queue_free()
	await process_frame

	print("PASS ui polish: themes, settings, home, story mode, deck builder, pack opener")
	quit()
