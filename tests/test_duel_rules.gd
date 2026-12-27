extends "res://tests/test_feedback_ui.gd"

func run() -> void:
	CardDatabase.initialize()
	_legacy_preferences()
	for mode: String in [DuelRules.CLASSIC,DuelRules.MODERN]:
		for first in 2:
			_check_match(mode,first)
		_check_empty_deck(mode)
	if not FileAccess.file_exists(GameSettings.CONFIG_PATH):
		assert(GameSettings.duel_rules().mode == DuelRules.MODERN)
	else:
		GameSettings.set_val("mana_rule_mode",DuelRules.MODERN,false)
	GameSettings.set_val("auto_pass_empty",false,false)
	set_meta("auto_rival",true)
	arena = load("res://scenes/DuelArena.tscn").instantiate()
	root.add_child(arena)
	await frame()
	for mode: String in [DuelRules.MODERN,DuelRules.CLASSIC]:
		await _play_opening(mode)
		await _switch_mode(DuelRules.MODERN if mode == DuelRules.CLASSIC else DuelRules.CLASSIC)
		arena._init_new_game()
		await frame()
	assert(arena.game_state.hand[0].size() == 5 and arena.game_state.allow_extra_stone)
	arena.queue_free()
	await frame()
	print("PASS classic and modern opening, priority, mana sources, end limits and settings")
	quit()

func _legacy_preferences() -> void:
	assert(DuelRules.from_settings("standard",5) == DuelRules.MODERN)
	assert(DuelRules.from_settings("extra_stone",7) == DuelRules.CLASSIC)
	assert(DuelRules.from_settings("extra_stone",0) == DuelRules.MODERN)
	assert(DuelRules.from_settings("free_mana",5) == DuelRules.PRACTICE)
	assert(DuelRules.new().mode == DuelRules.MODERN and GameState.new().rules.mode == DuelRules.MODERN)
	assert(DuelRules.new("unknown").mode == DuelRules.MODERN)
	assert(DuelRules.from_settings("unknown") == DuelRules.MODERN)
	assert(DuelRules.from_settings("standard",0) == DuelRules.MODERN)
	assert(DuelRules.from_settings("standard") == DuelRules.CLASSIC)

func _deal(mode: String, first: int, deck_size: int) -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.rules = DuelRules.new(mode)
	s.active_player_id = first
	for p in 2:
		for i in deck_size: s.deck[p].append(card("M1-07"))
		s.extra_deck[p] = [card("MS-FIRE"),card("M11-80")]
	s.deal_opening_hands()
	assert(s.mulligan(first) and s.choose_opening_hand(1-first,false))
	return s

func _check_empty_deck(mode: String) -> void:
	var modern := mode == DuelRules.MODERN
	var s := _deal(mode,0,5 if modern else 7)
	assert(s.deck[0].is_empty() and not s.is_game_over)
	TurnSteps.pass_start(s)
	assert(s.is_game_over == modern)
	if modern: assert(s.winner_id == 1)

func _check_match(mode: String, first: int) -> void:
	var modern := mode == DuelRules.MODERN
	var opening := 5 if modern else 7
	var limit := 8 if modern else 7
	var s := _deal(mode,first,22)
	var other := 1-first
	assert(s.hand[first].size() == opening and s.hand[other].size() == opening)
	assert(s.hand_limit == limit and s.has_priority(first))
	assert(not s.can_use_extra_stone(first) and not s.place_card_as_mana(first,s.hand[first][0]))
	s.pass_response_priority(first)
	assert(s.hand[first].size() == opening and s.has_priority(other))
	s.pass_response_priority(other)
	assert(s.current_phase == Enums.Phase.ACTION and s.hand[first].size() == (6 if modern else 7))
	assert(not s.place_mana(first,Enums.Element.FIRE))
	assert(not s.place_extra_mana_stone(first,card("MS-WATER")))
	assert(not s.place_extra_mana_stone(first,card("M11-80")))
	assert(s.mana_placement(first,card("MS-FIRE"),true).is_valid() == modern)
	assert(s.place_extra_mana_stone(first,card("MS-FIRE")) == modern)
	assert(s.place_card_as_mana(first,s.hand[first][0]) != modern)
	assert(s.stones[first] == [card("MS-FIRE" if modern else "M1-07")])
	while s.hand[first].size() < 10: s.draw_card(first)
	TurnSteps.end_turn(s)
	assert(s.hand[first].size() == limit and s.graveyard[first].size() == 10-limit)
	assert(s.hand[other].size() == opening)
	TurnSteps.pass_start(s)
	assert(s.hand[other].size() == opening+1)
	assert(s.place_card_as_mana(other,s.hand[other][0]))
	assert(not s.place_extra_mana_stone(other,card("MS-FIRE")))
	assert(s.extra_deck[other].has(card("MS-FIRE")))
	TurnSteps.end_turn(s)
	TurnSteps.pass_start(s)
	assert(s.hand[first].size() == limit+1 and s.current_turn == 3)

func _play_opening(mode: String) -> void:
	var s := arena.game_state
	var modern := mode == DuelRules.MODERN
	var count := 5 if modern else 7
	assert(s.rules.mode == mode and s.hand[0].size() == count and s.hand[1].size() == count)
	assert(arena.opening_panel.rule_title == ("新规则" if modern else "旧规则"))
	s.extra_deck[0] = [card("MS-WATER")]
	await press(button(arena.opening_panel,"整手重抽"),modern)
	assert(s.has_priority(0) and s.hand[0].size() == count)
	var summary := arena.find_child("PriorityStatus",true,false) as Label
	assert(("抽一张牌" if modern else "先手首回合不抽牌") in summary.text)
	await pass_priority(0)
	assert(s.hand[0].size() == (6 if modern else 7) and s.hand[1].size() == count)
	assert(arena._free_mana_btn.visible == modern)
	assert(s.can_use_extra_stone(0) == modern and not s.allow_free_mana)

func _switch_mode(mode: String) -> void:
	var s := arena.game_state
	var old := s.rules.mode
	var settings := Settings.open(arena)
	await frame()
	var tabs := settings.find_children("*","TabContainer",true,false)[0] as TabContainer
	tabs.current_tab = 1
	await frame()
	var choice := settings.find_child(mode,true,false) as Button
	assert(choice.is_visible_in_tree() and not choice.button_pressed)
	# 只有专用测试存档进行写盘，普通运行保留玩家的设置文件。
	if OS.get_environment("EW_DUEL_PREF_TEST") == "1":
		await press(choice,mode == DuelRules.MODERN)
		assert(choice.button_pressed and GameSettings.duel_rules().mode == mode)
		if mode == DuelRules.MODERN:
			await press(settings.find_child(DuelRules.CLASSIC,true,false),true)
			assert(GameSettings.duel_rules().mode == DuelRules.CLASSIC)
			await press(settings.find_child("ResetSettings",true,false),true)
			assert(GameSettings.duel_rules().mode == DuelRules.MODERN)
		var saved := ConfigFile.new()
		assert(saved.load(GameSettings.CONFIG_PATH) == OK)
		assert(saved.get_value("prefs","mana_rule_mode") == mode and not saved.has_section_key("prefs","opening_hand_size"))
	else:
		GameSettings.set_val("mana_rule_mode",mode,false)
		settings._refresh_duel_rules()
	assert(choice.button_pressed and not settings.find_child(old,true,false).button_pressed)
	var label := settings.find_child("RuleSummary",true,false) as Label
	assert(DuelRules.new(mode).summary() in label.text and DuelRules.new(mode).mana_source in label.text)
	assert(s.rules.mode == old and s.can_use_extra_stone(0) == (old == DuelRules.MODERN))
	assert(s.hand_limit == (7 if old == DuelRules.CLASSIC else 8))
	settings.queue_free()
	await frame()
