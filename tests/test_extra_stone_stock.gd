extends "res://tests/test_feedback_ui.gd"

const STONES := ["MS-FIRE","MS-WATER","MS-WIND","MS-EARTH","MS-LIGHT","MS-DARK"]

func run() -> void:
	if not OS.is_debug_build():
		push_error("此测试需要启用断言的 Godot 调试版本")
		quit(1)
		return
	CardDatabase.initialize()
	_check_inventory()
	_check_stale_choice()
	GameSettings.set_val("mana_rule_mode",DuelRules.MODERN,false)
	GameSettings.set_val("auto_pass_empty",false,false)
	if OS.get_environment("EW_DUEL_PREF_TEST") == "1":
		if not DeckManager.list_saved_decks().is_empty() or DeckManager.load_deck_from_file("__active_duel_deck__").success:
			push_error("请使用空白的独立测试用户目录")
			quit(1)
			return
		await _from_builder()
	else:
		print("SKIP save and restart checks (use EW_DUEL_PREF_TEST=1 with an empty user directory)")
		arena = load("res://scenes/DuelArena.tscn").instantiate()
		root.add_child(arena)
		await frame()
		# 直接构造行动阶段时也要移除初始换牌面板，否则触控会被它截走。
		arena._close_opening_panel()
		var s := set_state()
		s.rules = DuelRules.new(DuelRules.MODERN)
		s.extra_deck[0] = [card("MS-WATER"),card("MS-WATER"),card("MS-FIRE")]
		for p in 2:
			for i in 10: s.deck[p].append(card("M1-07"))
			s.hand[p] = [card("M1-07")]
		arena._refresh_ui()
		await frame()
	await _play_stones()
	arena.queue_free()
	await frame()
	print("PASS exact extra mana stock, original colors, empty stock and shared placement limit")
	quit()

func _check_inventory() -> void:
	for p in 2:
		for id: String in STONES:
			var s := GameState.new()
			s.print_mode = true
			s.active_player_id = p
			s.current_phase = Enums.Phase.ACTION
			var stone := card(id)
			s.hand[p] = [card("M1-07")]
			s.extra_deck[1-p] = [stone]
			s.extra_deck[p] = [card("M11-80")]
			assert(not s.can_use_extra_stone(p) and not s.place_extra_mana_stone(p,stone))
			s.extra_deck[p].append(stone)
			for missing: String in STONES:
				if missing == id: continue
				assert(not s.mana_placement(p,card(missing),true).is_valid())
				assert(not s.place_extra_mana_stone(p,card(missing)))
			assert(not s.place_mana(p,stone.primary_element))
			assert(s.place_extra_mana_stone(p,stone))
			assert(s.extra_deck[p] == [card("M11-80")] and s.extra_deck[1-p] == [stone])
			assert(s.stones[p] == [stone] and s.mana_zone[p] == [stone.primary_element])
			assert(not s.place_card_as_mana(p,s.hand[p][0]) and s.free_mana_count[p] == 0)
	print("PASS six colors for both players without borrowing from opponents or other cards")

func _check_stale_choice() -> void:
	var s := GameState.new()
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	var water := card("MS-WATER")
	var fire := card("MS-FIRE")
	s.extra_deck[0] = [water,fire]
	var action := s.mana_placement(0,water,true)
	s.extra_deck[0].erase(water)
	assert(s.can_use_extra_stone(0,fire) and not s.can_use_extra_stone(0,water))
	assert(not s.queue_chain_effect(0,water,"extra_stone","放石",action))
	assert(not s.effect_chain.is_open and not s.has_placed_mana_this_turn)
	s.extra_deck[0].append(water)
	assert(s.queue_chain_effect(0,water,"extra_stone","放石",s.mana_placement(0,water,true)))
	s.extra_deck[0].erase(water)
	s.pass_response_priority(1)
	assert(s.pass_response_priority(0))
	PrintDuel.resolve(s.pop_chain_effect().effect)
	s.finish_chain_resolution()
	assert(s.stones[0].is_empty() and s.mana_zone[0].is_empty() and s.extra_deck[0] == [fire])
	assert(s.place_extra_mana_stone(0,fire))
	print("PASS missing copy at declaration or resolution cannot use another color")

func _from_builder() -> void:
	# 使用独立测试目录。旧出战快照刻意只放一张暗石，主页必须带入刚保存的牌组。
	var b := load("res://scenes/DeckBuilder.tscn").instantiate() as DeckBuilder
	root.add_child(b)
	await frame()
	var selected := false
	for i in b.preset_options.item_count:
		if b.preset_options.get_item_text(i) == "M1 · 赤炎":
			b._on_preset_selected(i)
			selected = true
			break
	assert(selected and b.indexed[b.series.selected] == "M1")
	await frame()
	var mana := b.find_child("BtnTypeMana", true, false) as Button
	if mana.is_visible_in_tree():
		await press(mana, true)
	else:
		# 窄屏的种类筛选移入下拉框。无头显示器也会使用这一布局。
		if not b._compact_filters.is_visible_in_tree():
			await press(b._filter_toggle, true)
		var picker := b._pickers[b.type_filter_bar] as OptionButton
		assert(picker.is_visible_in_tree())
		picker.item_selected.emit(mana.get_index())
		await frame()
	assert(b._active_cards.size() == 6)
	b.extra_deck_ids.clear()
	for id: String in ["MS-WATER","MS-WATER","MS-FIRE"]:
		var slot := b._active_cards.find(card(id))
		assert(slot >= 0)
		await press(b.catalog_grid.get_child(slot))
		assert(b.inspected_card == card(id) and b.btn_add_main.disabled and not b.btn_add_extra.disabled)
		await press(b.btn_add_extra,true)
	assert(b.extra_deck_ids == ["MS-WATER","MS-WATER","MS-FIRE"])
	assert(DeckManager.validate_deck(b.main_deck_ids,b.extra_deck_ids).is_legal)
	assert(DeckManager.save_deck_to_file("__active_duel_deck__",b.main_deck_ids,["MS-DARK"]))
	b.deck_name_edit.text = "法力石回归"
	b._on_save_pressed()
	assert(DeckManager.load_deck_from_file("法力石回归").extra == b.extra_deck_ids)
	b.queue_free()
	await frame()
	var home := load("res://scenes/Home.tscn").instantiate() as Control
	root.add_child(home)
	current_scene = home
	await frame()
	assert("法力石回归" in home._deck_chip.text)
	await press(home.find_child("Start", true, false), true)
	if not current_scene is DuelArena: await scene_changed
	await frame()
	arena = current_scene as DuelArena
	assert(arena and not has_meta("home_duel_deck"))
	TurnSteps.keep_opening(arena)
	arena.ai_opponent_toggle.button_pressed = false
	await frame()
	print("PASS builder filter, save and Home launch with a different previous deck")

func _next_own_turn(s: GameState) -> void:
	for i in 2:
		TurnSteps.end_turn(s)
		TurnSteps.pass_start(s)
	assert(s.active_player_id == 0 and not s.has_placed_mana_this_turn)
	arena._refresh_ui()
	await frame()

func _play_stones() -> void:
	var s := arena.game_state
	var water := card("MS-WATER")
	var fire := card("MS-FIRE")
	assert(s.extra_deck[0] == [water,water,fire])
	assert(s.rules.mode == DuelRules.MODERN and not s.can_use_free_mana(0))
	for i in 3:
		var held := s.hand[0].duplicate()
		var before := s.extra_deck[0].duplicate()
		assert(arena._free_mana_btn.text == "额外下石 (%d)" % (3-i))
		if i == 1:
			arena._show_pile(0,false,"额外卡组")
			await frame()
			await press(button(arena.get_node("PileView"),"放入法力区  ·  水属性法力石"))
		else:
			await press(arena._free_mana_btn,true)
			var picker := arena.get_node("ExtraStonePickerOverlay")
			var names: Array[String] = []
			for b: Button in picker.find_children("*","Button",true,false):
				if b.name != "Cancel": names.append(b.text)
			assert(names == (["水属性法力石 (余 2)","火属性法力石 (余 1)"] if i == 0 else ["火属性法力石 (余 1)"]))
			await press(button(picker,"水属性法力石" if i == 0 else "火属性法力石"),true)
		assert(s.effect_chain.is_open and s.extra_deck[0] == before and s.stones[0].size() == i)
		await both_pass()
		assert(s.hand[0] == held and s.extra_deck[0].size() == 2-i)
		assert(s.extra_deck[0].count(water) == maxi(0,1-i) and s.extra_deck[0].count(fire) == int(i < 2))
		assert(s.stones[0].size() == i+1 and s.mana_zone[0].count(Enums.Element.WATER) == mini(2,i+1))
		assert(not s.place_card_as_mana(0,held[0]) and not s.can_use_extra_stone(0))
		await _next_own_turn(s)
		if i >= 1: assert(not s.mana_placement(0,water,true).is_valid() and not s.place_extra_mana_stone(0,water))
	assert(s.mana_zone[0] == [Enums.Element.WATER,Enums.Element.WATER,Enums.Element.FIRE])
	assert(ActionValidator.check_mana_threshold(card("DF-29"),s.mana_zone[0]))
	assert(not ActionValidator.check_mana_threshold(card("M1-98"),s.mana_zone[0]))
	assert(arena._free_mana_btn.disabled and s.extra_deck[0].is_empty())
	assert(s.place_card_as_mana(0,s.hand[0][0]))
	if OS.get_environment("EW_DUEL_PREF_TEST") == "1":
		# 「重新开局」会卸载整个战场。只调用 _init_new_game 无法覆盖跨场景的卡组来源。
		await press(arena.btn_story_demo, true)
		await press(arena.find_child("ConfirmLeave", true, false), true)
		await frame()
		arena = current_scene as DuelArena
		assert(arena and arena.game_state != s and not has_meta("home_duel_deck"))
		assert(arena.game_state.extra_deck[0] == [water,water,fire] and arena.game_state.stones[0].is_empty())
		assert(arena.game_state.hand[0].size() == 5)
		TurnSteps.keep_opening(arena)
		arena.ai_opponent_toggle.button_pressed = false
		await frame()
		assert(arena.game_state.hand[0].size() == 6 and arena._free_mana_btn.text == "额外下石 (3)")
		await press(arena._free_mana_btn, true)
		var restored := arena.get_node("ExtraStonePickerOverlay")
		assert(button(restored, "水属性法力石 (余 2)"))
		await press(button(restored, "火属性法力石 (余 1)"), true)
		await both_pass()
		assert(arena.game_state.extra_deck[0] == [water, water] and arena.game_state.stones[0] == [fire])
		print("PASS restart button restores the saved deck, first draw and selectable copies")
