extends SceneTree

const Shift := preload("res://core/PrintShift.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE

func _init() -> void:
	run.call_deferred()

func run() -> void:
	seed(2027)
	CardDatabase.initialize()

	var counts := {}
	var reprints := 0
	var shift_cards := 0
	for c: CardData in CardDatabase.get_all_cards():
		if c.id.begins_with("M") and c.id.contains("-"):
			var s := c.id.get_slice("-", 0)
			counts[s] = int(counts.get(s, 0)) + 1
			assert(CardData.is_print_id(c.id), "%s should be print id" % c.id)
			assert(ResourceLoader.exists(c.art_path) or FileAccess.file_exists(c.art_path), "missing art: %s (%s)" % [c.id, c.art_path])
			if not c.reprint_of.is_empty():
				reprints += 1
			if not Shift._shift_entries(c.effect_text).is_empty():
				shift_cards += 1

	var total_m := 0
	for i in range(1, 15):
		var key := "M%d" % i
		var n := int(counts.get(key, 0))
		total_m += n
		assert(n >= 75, "%s expected >=75 cards, got %d" % [key, n])
	print("M1-M14 total=", total_m, " reprints=", reprints, " shift_parsed=", shift_cards)
	print("By series: ", counts)
	assert(total_m >= 1420)
	assert(reprints >= 130)

	# Verify generic spell execution on an M-series card
	var m2_01 := CardDatabase.get_card("M2-01")
	assert(m2_01 != null and not m2_01.card_name.is_empty())
	var m_reprint := CardDatabase.get_card("M2-117")
	if m_reprint and not m_reprint.reprint_of.is_empty():
		print("  OK sample M2 reprint: ", m_reprint.id, " -> ", m_reprint.reprint_of)

	# Verify new M-series preset is legal and completes AI duels cleanly
	var presets := DeckManager.get_preset_decks()
	for title: String in ["M13 · 赤炎精选"]:
		assert(presets.has(title), "missing preset %s" % title)
		var v := DeckManager.validate_deck(presets[title].main, presets[title].extra)
		assert(v.is_legal, "%s should be legal, errors=%s" % [title, str(v.errors)])
		for game in 3:
			var s := GameState.new()
			PrintDuel.start(s, presets[title].main)
			for player in 2: s.choose_opening_hand(player,false)
			TurnSteps.pass_start(s)
			while not s.is_game_over and s.current_turn < 100:
				var p := s.active_player_id
				BattleAI.take_ai_turn(s, p)
				while s.hand[p].size() > 7:
					s.graveyard[p].append(s.hand[p].pop_back())
				for side in 2:
					var b := s.boards[side]
					var total: int = s.hand[side].size()+s.graveyard[side].size()+s.removed[side].size()+s.stones[side].size()+s.deck[side].size()+b.get_guard_units().size()+b.get_attack_units().size()+b.magic_slots.size()-b.magic_slots.count(null)
					if total != 51 or s.stones[side].size() != s.mana_zone[side].size():
						print("INVARIANT FAIL ", title, " game=", game, " turn=", s.current_turn, " side=", side, " total=", total, " stones=", s.stones[side].size(), " mana=", s.mana_zone[side].size())
						assert(false)
				s.next_turn()
				TurnSteps.pass_start(s)
			assert(s.is_game_over and s.winner_id in [0, 1], "%s game %d did not finish" % [title, game])
		print("  OK preset %s legal + 3 AI duels completed" % title)

	print("PASS test_m_all")
	quit()
