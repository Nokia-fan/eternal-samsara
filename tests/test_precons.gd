extends SceneTree

const Runtime := preload("res://core/CardEffectRuntime.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE

func _init() -> void:
	run.call_deferred()

func run() -> void:
	seed(2028)
	CardDatabase.initialize()

	# 1. Verify precon inventory
	var playable_count := 0
	var precon_count := 0
	for c: CardData in CardDatabase.get_all_cards():
		if CardData.is_print_id(c.id):
			playable_count += 1
		if c.id.begins_with(("C1-")) or c.id.begins_with("S8-") or c.id.begins_with("S9-") or c.id.begins_with("S11-") or c.id.begins_with("S11C-") or c.id.begins_with("S12-") or c.id.begins_with("S13-") or c.id.begins_with("SD-") or c.id.begins_with("SF-") or c.id.begins_with("ST-") or c.id.begins_with("ST2-") or c.id.begins_with("ST3-"):
			precon_count += 1
	print("Core playable prints=", playable_count, " precon/starter cards=", precon_count)
	assert(playable_count >= 2400, "expected >=2400 playable prints, got %d" % playable_count)
	assert(precon_count >= 620, "expected >=620 precon cards, got %d" % precon_count)

	# 2. Verify M4-88 平等之枪 CLEAR_MODIFIERS
	var m4_88 := CardDatabase.get_card("M4-88")
	assert(m4_88 != null and Runtime.has_spell_rule(m4_88))
	var s := GameState.new()
	s.print_mode = true
	s.mana_zone[0] = [Enums.Element.LIGHT, Enums.Element.LIGHT]
	var dummy := UnitInstance.new(CardDatabase.get_card("G1-07"), 1, 0, ATK)
	dummy.current_ap += 4
	dummy.temporary_ap_bonus += 4
	s.boards[1].place_unit(dummy, ATK, 0)
	s.hand[0] = [m4_88]
	var sp := Runtime.spell_choices(s, 0, m4_88)
	assert(not sp.is_empty())
	PrintDuel.resolve(sp.values()[0])
	assert(dummy.temporary_ap_bonus == 0 and dummy.current_ap == dummy.card_data.attack_power)
	print("  OK M4-88 平等之枪 CLEAR_MODIFIERS")

	# 3. Verify all 10 reproduced precon decks validate & finish AI duels with card conservation
	var presets := DeckManager.get_preset_decks()
	var targets := [
		"S11-A · 天马骑士团",
		"S11-B · 斯罗战团",
		"S11-C · 符文学院",
		"S11-D · 女武神英灵",
		"C1 · 血族联动",
	]
	for title: String in targets:
		assert(presets.has(title), "missing preset %s" % title)
		var v := DeckManager.validate_deck(presets[title].main, presets[title].extra)
		if not v.is_legal:
			print("  ILLEGAL ", title, ": ", v.errors)
		assert(v.is_legal, "%s should be legal, errors=%s" % [title, str(v.errors)])
		for game in 2:
			var ds := GameState.new()
			PrintDuel.start(ds, presets[title].main)
			for player in 2: ds.choose_opening_hand(player,false)
			TurnSteps.pass_start(ds)
			while not ds.is_game_over and ds.current_turn < 100:
				var p := ds.active_player_id
				BattleAI.take_ai_turn(ds, p)
				while ds.hand[p].size() > 7:
					ds.graveyard[p].append(ds.hand[p].pop_back())
				for side in 2:
					var b := ds.boards[side]
					var total: int = ds.hand[side].size()+ds.graveyard[side].size()+ds.removed[side].size()+ds.stones[side].size()+ds.deck[side].size()+b.get_guard_units().size()+b.get_attack_units().size()+b.magic_slots.size()-b.magic_slots.count(null)
					assert(total == 51 and ds.stones[side].size()==ds.mana_zone[side].size(), "conservation fail %s game=%d turn=%d side=%d total=%d" % [title, game, ds.current_turn, side, total])
				ds.next_turn()
				TurnSteps.pass_start(ds)
			assert(ds.is_game_over and ds.winner_id in [0, 1])
		print("  OK preset %s legal + 2 AI duels completed" % title)

	print("PASS test_precons")
	quit()
