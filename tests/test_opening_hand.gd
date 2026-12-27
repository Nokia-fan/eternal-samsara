extends SceneTree

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	GameSettings.set_val("auto_pass_empty", false, false)
	CardDatabase.initialize()
	for count in [5, 7]:
		for flags in 4:
			_check_deal(count, bool(flags & 1), bool(flags & 2))
	_check_empty_deck()
	_check_ai()
	print("PASS opening hand rules, both sizes, all four choices, redraw pool, and AI")
	await _check_manual()
	await _check_auto()
	print("PASS opening hand controls, privacy, restart and first turn")
	quit()

func _check_deal(count: int, first_redraw: bool, second_redraw: bool) -> void:
	var s := GameState.new()
	s.print_mode = true
	s.rules = DuelRules.new(DuelRules.CLASSIC if count == 7 else DuelRules.MODERN)
	for p in 2:
		# Include duplicate references and an on-discard trigger.
		for i in 18:
			s.deck[p].append(CardDatabase.get_card("M1-84") if i < 2 else CardData.new("%d-%d" % [p,i]))
		s.extra_deck[p].append(CardDatabase.get_card("M1-145"))
	s.deal_opening_hands(count)
	assert(s.current_phase == Enums.Phase.OPENING and s.opening_player_id == 0)
	assert(not s.has_priority(0) and not s.begin_priority_window(1))
	assert(not s.place_mana(0, Enums.Element.FIRE) and not s.place_card_as_mana(0, s.hand[0][0]))
	assert(not s.discard_card(0, s.hand[0][0]) and not s.move_card_to_removed(0, s.hand[0][0]))
	assert(not s.draw_card(0) and BattleAI.take_ai_turn(s, 0).is_empty())
	s.start_turn()
	s.next_turn()
	assert(s.current_turn == 1 and not s.choose_opening_hand(1, true))
	assert(not s.choose_opening_hand(-1, true) and not s.choose_opening_hand(2, false))
	for p in 2:
		var redraw := first_redraw if p == 0 else second_redraw
		var before_hand := s.hand[p].duplicate()
		var before_deck := s.deck[p].duplicate()
		var expected := before_hand + before_deck
		var other := 1 - p
		var other_cards := s.hand[other] + s.deck[other]
		assert(before_hand.size() == count)
		# Same shuffle on a copy pins both ordering and inclusion of the returned hand.
		if redraw:
			expected = before_deck + before_hand
			seed(1215 + p)
			expected.shuffle()
			seed(1215 + p)
		assert(s.choose_opening_hand(p, redraw))
		assert(s.hand[p] == expected.slice(0, count) and s.deck[p] == expected.slice(count))
		assert(s.hand[other] + s.deck[other] == other_cards)
		assert(not s.choose_opening_hand(p, not redraw))
		assert(s.graveyard[p].is_empty() and s.removed[p].is_empty() and s.pending_leave_triggers.is_empty())
		assert(s.extra_deck[p] == [CardDatabase.get_card("M1-145")] and s.stones[p].is_empty())
		if p == 0:
			assert(s.opening_player_id == 1 and not s.has_priority(0))
			s.next_turn()
			assert(s.current_turn == 1 and s.hand[1].size() == count)
	assert(s.opening_player_id == -1 and s.has_priority(0) and not s.has_priority(1))
	assert(s.current_turn == 1 and s.active_player_id == 0)
	assert(s.hand[0].size() == count and s.hand[1].size() == count)
	TurnSteps.pass_start(s)
	assert(s.hand[0].size() == (7 if count == 7 else 6))
	assert(s.hand[1].size() == count)
	s.deal_opening_hands(count)
	assert(not s.choose_opening_hand(0, true))
	TurnSteps.end_turn(s)
	TurnSteps.pass_start(s)
	assert(s.active_player_id == 1 and s.current_turn == 2 and s.hand[1].size() == count + 1)
	assert(not s.choose_opening_hand(1, true))

func _check_empty_deck() -> void:
	var s := GameState.new()
	s.rules = DuelRules.new(DuelRules.CLASSIC)
	s.print_mode = true
	for p in 2:
		for i in 7: s.deck[p].append(CardDatabase.get_card("M1-84"))
	s.deal_opening_hands()
	for p in 2:
		assert(s.choose_opening_hand(p, true))
		assert(s.hand[p].count(CardDatabase.get_card("M1-84")) == 7 and s.deck[p].is_empty())
	assert(not s.is_game_over and s.pending_leave_triggers.is_empty())
	TurnSteps.pass_start(s)
	TurnSteps.end_turn(s)
	assert(not s.is_game_over)
	TurnSteps.pass_start(s)
	assert(s.is_game_over and s.winner_id == 0)

func _check_ai() -> void:
	var costly := CardData.new("heavy", "heavy", Enums.CardType.BATTLE_SPIRIT, Enums.Element.FIRE, 6, 7, 6)
	var cheap := CardData.new("early", "early", Enums.CardType.BATTLE_SPIRIT, Enums.Element.FIRE, 2, 1, 2)
	assert(BattleAI.wants_opening_redraw([costly, costly]))
	assert(not BattleAI.wants_opening_redraw([costly, cheap]))

func _click(target: Control, touch: bool = false) -> void:
	await process_frame
	await process_frame
	assert(target.is_visible_in_tree() and target.size.x > 0 and target.size.y > 0)
	var pos := target.get_global_rect().get_center()
	assert(root.get_visible_rect().has_point(pos))
	for pressed in [true, false]:
		if touch:
			var tap := InputEventScreenTouch.new()
			tap.position = pos
			tap.pressed = pressed
			root.push_input(tap, true)
		else:
			var click := InputEventMouseButton.new()
			click.position = pos
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = pressed
			root.push_input(click, true)
	await process_frame

func _check_manual() -> void:
	set_meta("auto_rival", false)
	var arena := load("res://scenes/DuelArena.tscn").instantiate() as DuelArena
	root.add_child(arena)
	await process_frame
	var s := arena.game_state
	var panel := arena.opening_panel
	assert(not arena.hand_container.is_visible_in_tree() and not s.has_priority(0))
	var initial := s.hand[0].duplicate()
	var second_count := s.hand[1].size()
	var second_deck_count := s.deck[1].size()
	await _click(arena.btn_end_turn)
	await _click(arena.btn_auto_play)
	assert(s.current_turn == 1 and s.hand[0] == initial and not arena.ai_busy)
	assert(panel.find_child("Keep", true, false).has_focus())
	var row := panel.find_child("Cards", true, false)
	assert(row.get_child_count() == initial.size())
	await _click(row.get_child(0).get_child(0))
	assert(panel.has_node("CardDetail"))
	await _click(panel.get_node("CardDetail"))
	assert(not panel.has_node("CardDetail") and s.hand[0] == initial)
	await _click(panel.find_child("Keep", true, false))
	assert(s.opening_player_id == 1 and s.hand[0] == initial)
	assert(panel.find_child("Cards", true, false).get_child_count() == 0)
	await _click(panel.find_child("Continue", true, false), true)
	row = panel.find_child("Cards", true, false)
	assert(row.get_child_count() == s.hand[1].size())
	for i in s.hand[1].size():
		assert(row.get_child(i).get_child(0).icon == CardDatabase.get_art_texture(s.hand[1][i]))
	await _click(panel.find_child("Redraw", true, false), true)
	assert(not panel.find_child("Redraw", true, false) and not panel.find_child("Keep", true, false))
	assert(s.opening_player_id == -1 and s.hand[1].size() == second_count and s.deck[1].size() == second_deck_count)
	await _click(panel.find_child("Done", true, false))
	assert(panel.find_child("Cards", true, false).get_child_count() == 0)
	await _click(panel.find_child("Continue", true, false))
	assert(not arena.opening_panel and arena.hand_container.is_visible_in_tree())
	assert(s.has_priority(0) and arena.hand_container.get_child_count() == s.hand[0].size())
	assert(s.hand[0].slice(0, initial.size()) == initial)
	assert(s.current_phase == Enums.Phase.TURN_START)
	await _click(arena.find_child("PassPriority", true, false))
	assert(s.has_priority(1) and s.current_phase == Enums.Phase.TURN_START)
	await _click(arena.find_child("PassPriority", true, false), true)
	assert(s.current_phase == Enums.Phase.ACTION)
	arena._init_new_game()
	assert(arena.game_state.opening_player_id == 0 and arena.opening_panel)
	await _click(arena.opening_panel.find_child("Redraw", true, false))
	await _click(arena.opening_panel.find_child("Done", true, false))
	await _click(arena.opening_panel.find_child("Continue", true, false))
	await _click(arena.opening_panel.find_child("Keep", true, false))
	await _click(arena.opening_panel.find_child("Continue", true, false))
	assert(not arena.opening_panel and arena.game_state.has_priority(0))
	TurnSteps.pass_start_ui(arena)
	arena.queue_free()
	await process_frame

func _check_auto() -> void:
	set_meta("auto_rival", true)
	var arena := load("res://scenes/DuelArena.tscn").instantiate() as DuelArena
	root.add_child(arena)
	await process_frame
	var s := arena.game_state
	var ai_count := s.hand[1].size()
	var player_count := s.hand[0].size() + (0 if s.skips_turn_draw() else 1)
	var mana_count := s.mana_zone[0].size()
	await _click(arena.opening_panel.find_child("Redraw", true, false))
	assert(not arena.opening_panel and s.current_turn == 1 and s.has_priority(0))
	await _click(arena.find_child("PassPriority", true, false))
	assert(s.current_phase == Enums.Phase.ACTION)
	assert(s.hand[0].size() == player_count and s.hand[1].size() == ai_count and not arena.ai_busy)
	for i in s.hand[0].size():
		assert(arena.hand_container.get_child(i).card_data == s.hand[0][i])
	await _click(arena.hand_container.get_child(0))
	assert(arena.selected_hand_card != null)
	await _click(arena.btn_hand_to_mana)
	if s.print_mode: await TurnSteps.pass_link_ui(arena)
	assert(s.mana_zone[0].size() == mana_count + 1 and s.hand[0].size() == player_count - 1)
	arena.queue_free()
	await process_frame
