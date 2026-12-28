extends SceneTree

const STONES := ["MS-FIRE", "MS-WATER", "MS-WIND", "MS-EARTH", "MS-LIGHT", "MS-DARK"]
const BASE := "M1 · 赤炎"

func _init() -> void:
	_run.call_deferred()

func _scene(screen: String) -> Control:
	var result := change_scene_to_file("res://scenes/" + screen + ".tscn")
	assert(result == OK)
	await scene_changed
	await process_frame
	return current_scene as Control

func _from_home(auto: bool) -> DuelArena:
	var home := await _scene("Home")
	home.call("_play", auto)
	await scene_changed
	await process_frame
	assert(not has_meta("home_duel_deck"))
	return current_scene as DuelArena

func _extra(arena: DuelArena) -> Array[String]:
	var ids: Array[String] = []
	for c: CardData in arena.game_state.extra_deck[0]:
		ids.append(c.id)
	return ids

func _filters(builder: DeckBuilder) -> void:
	builder.filter_type = Enums.CardType.MANA_STONE
	for pack: String in builder.PLAYABLE_SERIES_ORDER + [""]:
		var index := builder.indexed.find(pack)
		assert(index >= 0, pack)
		builder.series.select(index)
		for id: String in STONES:
			assert(builder._matches_filter(CardDatabase.get_card(id)), pack + " " + id)
		assert(not builder._matches_filter(CardDatabase.get_card("EL-G1-MS-001")))
	assert(not builder.indexed.has("EL-G1"))
	builder.filter_type = -1
	builder.series.select(builder.indexed.find("EL"))
	assert(builder._matches_filter(CardDatabase.get_card("EL-01")))
	assert(not builder._matches_filter(CardDatabase.get_card("EL-G1-BS-001")))
	print("PASS print series, EL and legacy cards stay separate")

func _restart_after_win(arena: DuelArena) -> DuelArena:
	var old := arena.game_state
	var auto := arena.ai_opponent_toggle.button_pressed
	if arena.ai_opponent_toggle.button_pressed:
		TurnSteps.keep_opening(arena)
	else:
		arena.opening_panel.decided.emit(0, false)
		arena.opening_panel.player_ready.emit(1)
		arena.opening_panel.decided.emit(1, false)
		arena.opening_panel.player_ready.emit(0)
		TurnSteps.pass_start_ui(arena)
	arena.btn_story_demo.pressed.emit()
	(arena.find_child("KeepPlaying", true, false) as Button).pressed.emit()
	await process_frame
	assert(arena.game_state == old and not has_meta("home_duel_deck"))
	old.trigger_loss(1, "重开回归")
	arena._refresh_ui()
	arena.btn_story_demo.pressed.emit()
	await scene_changed
	arena = current_scene as DuelArena
	assert(arena and arena.game_state != old and not has_meta("home_duel_deck"))
	assert(arena.ai_opponent_toggle.button_pressed == auto)
	return arena

func _storage() -> void:
	var cards: Dictionary = DeckManager.get_preset_decks()[BASE]
	# 只有临时清单时，主页默认预组不能在重开后切到这份清单。
	assert(DeckManager.save_deck_to_file("__active_duel_deck__", cards.main, ["MS-DARK"]))
	var arena := await _from_home(false)
	assert(_extra(arena) == cards.extra)
	arena = await _restart_after_win(arena)
	assert(_extra(arena) == cards.extra)
	print("PASS default deck, cancellation and restart after a completed duel")

	var builder := await _scene("DeckBuilder") as DeckBuilder
	# 同名三张在主卡组，第四张在备牌。两个入口都必须拦截。
	builder.load_preset_deck(BASE)
	builder.extra_deck_ids.assign(["MS-WATER"])
	builder.side_deck_ids.assign(["M1-01"])
	builder.deck_name_edit.text = "Side"
	builder._on_save_pressed()
	var saved := DeckManager.load_deck_from_file("Side")
	assert(saved.success and not DeckManager.is_playable_save(saved))
	builder._on_start_duel_pressed()
	await process_frame
	assert(current_scene == builder)
	arena = await _from_home(true)
	assert(_extra(arena) == cards.extra)
	print("PASS illegal side deck rejected by both entries")

	# 两个名称只差一个 .json。列表改名、下一局、重开和删除都必须保留另一份。
	assert(DeckManager.save_deck_to_file("A", cards.main, ["MS-FIRE"]))
	assert(DeckManager.save_deck_to_file("A.json", cards.main, ["MS-WATER"]))
	builder = await _scene("DeckBuilder") as DeckBuilder
	var selected := false
	for i in builder.preset_options.item_count:
		if builder.preset_options.get_item_text(i) == builder._preset_saved_prefix + "A.json":
			builder._on_preset_selected(i)
			selected = true
			break
	assert(selected and builder.extra_deck_ids == ["MS-WATER"])
	arena = await _from_home(false)
	assert(_extra(arena) == ["MS-WATER"])
	arena = await _restart_after_win(arena)
	assert(_extra(arena) == ["MS-WATER"])
	builder = await _scene("DeckBuilder") as DeckBuilder
	builder._apply_rename_saved_deck("A.json", "Z.json")
	assert(GameSettings.get_val("active_deck_name") == "Z.json")
	builder._apply_rename_saved_deck("Side", "Draft")
	assert(GameSettings.get_val("active_deck_name") == "Z.json")
	assert(DeckManager.load_deck_from_file("A").extra == ["MS-FIRE"])
	assert(not DeckManager.load_deck_from_file("A.json").success)
	arena = await _from_home(true)
	assert(_extra(arena) == ["MS-WATER"])
	assert(DeckManager.save_deck_to_file("Z", cards.main, ["MS-WIND"]))
	assert(DeckManager.delete_deck_file("Z.json"))
	assert(DeckManager.load_deck_from_file("Z").extra == ["MS-WIND"])
	assert(not DeckManager.load_deck_from_file("Z.json").success)
	print("PASS literal .json deck names, active rename, restart and deletion")

	# 存档与内置预组同名时，显示的名称和三份编辑清单必须属于同一个存档。
	assert(DeckManager.save_deck_to_file(BASE, cards.main, ["MS-WATER", "MS-FIRE"], ["M1-16"]))
	GameSettings.set_val("active_deck_name", BASE)
	builder = await _scene("DeckBuilder") as DeckBuilder
	assert(builder.current_deck_name == BASE)
	assert(builder.preset_options.get_item_text(builder.preset_options.selected) == builder._preset_saved_prefix + BASE)
	assert(builder.extra_deck_ids == ["MS-WATER", "MS-FIRE"] and builder.side_deck_ids == ["M1-16"])
	builder.deck_name_edit.text = "__active_duel_deck__"
	builder._on_save_pressed()
	assert(GameSettings.get_val("active_deck_name") == BASE)
	assert(DeckManager.load_deck_from_file("__active_duel_deck__").extra == ["MS-DARK"])
	print("PASS saved deck takes precedence over same-name preset, internal slot protected")

	# 从构筑器直接出战仍用编辑中清单，随后从主页开局不读这份临时快照。
	GameSettings.set_val("active_deck_name", "A")
	builder = await _scene("DeckBuilder") as DeckBuilder
	builder.load_preset_deck(BASE)
	builder.extra_deck_ids.assign(["MS-EARTH"])
	builder.side_deck_ids.assign(["M1-16"])
	builder._on_start_duel_pressed()
	await scene_changed
	assert(_extra(current_scene as DuelArena) == ["MS-EARTH"])
	assert(DeckManager.load_deck_from_file("__active_duel_deck__").side == ["M1-16"])
	arena = await _restart_after_win(current_scene as DuelArena)
	assert(_extra(arena) == ["MS-EARTH"])
	arena = await _from_home(true)
	assert(_extra(arena) == ["MS-FIRE"])

	var presets := await _scene("AIPresets")
	var chosen: Dictionary = presets.get("_selected_preset")
	assert(not chosen.is_empty())
	presets.call("_on_play_now")
	await scene_changed
	assert(_extra(current_scene as DuelArena) == chosen.extra)
	assert(GameSettings.get_val("active_deck_name") == "AI · " + str(chosen.name))
	arena = await _from_home(false)
	assert(_extra(arena) == chosen.extra)
	print("PASS editor snapshot, saved Home selection and AI preset set for battle")

func _run() -> void:
	if not OS.is_debug_build():
		push_error("此测试需要启用断言的 Godot 调试版本")
		quit(1)
		return
	CardDatabase.initialize()
	var old_cache := {"同名同步卡组":{},"本机旧卡组":{},"__active_duel_deck__":{}}
	assert(DeckManager._deck_names({"同名同步卡组":{},"云端新卡组":{}}) == ["云端新卡组","同名同步卡组"])
	assert(DeckManager._local_recovery_names({"同名同步卡组":{}},old_cache,["本机文件","同名同步卡组"]) == ["本机文件","本机旧卡组"])
	var builder := await _scene("DeckBuilder") as DeckBuilder
	_filters(builder)
	if OS.get_environment("EW_DUEL_PREF_TEST") == "1":
		# 与设置写盘测试相同，只在独立用户目录中启用。
		if not DeckManager.list_saved_decks().is_empty() or DeckManager.load_deck_from_file("__active_duel_deck__").success:
			push_error("请使用空白的独立测试用户目录")
			quit(1)
			return
		GameSettings.set_val("auto_pass_empty", false, false)
		await _storage()
	else:
		print("SKIP save and restart checks (use EW_DUEL_PREF_TEST=1 with an empty user directory)")
	quit()
