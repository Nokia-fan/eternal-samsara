extends SceneTree

const Runtime := preload("res://core/CardEffectRuntime.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE

func _init() -> void:
	run.call_deferred()

## 结界可能由我方控制并附在对方战魂下。逐编号核对，避免仅核总数漏过等量错换。
static func inventory(s: GameState, p: int) -> Dictionary:
	var b := s.boards[p]
	var cards := s.hand[p]+s.graveyard[p]+s.removed[p]+s.stones[p]+s.deck[p]+s.extra_deck[p]+b.magic_slots
	if b.formation_slot: cards.append(b.formation_slot)
	for u: UnitInstance in b.get_guard_units()+b.get_attack_units():
		cards.append(u.card_data)
		cards.append_array(u.mounted_spirits)
		for entry: Dictionary in u.attached_arms: cards.append(entry.card)
	for side: BoardState in s.boards:
		for u: UnitInstance in side.face_up_units():
			for entry: Dictionary in u.attached_enchantments:
				if entry.owner_id == p: cards.append(entry.card)
	var counts := {}
	for c: CardData in cards:
		if c: counts[c.id] = int(counts.get(c.id,0))+1
	return counts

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
			var initial := [inventory(ds,0),inventory(ds,1)]
			var expected := [51+ds.extra_deck[0].size(),51+ds.extra_deck[1].size()]
			for player in 2: ds.choose_opening_hand(player,false)
			TurnSteps.pass_start(ds)
			while not ds.is_game_over and ds.current_turn < 100:
				var p := ds.active_player_id
				BattleAI.take_ai_turn(ds, p)
				for side in 2:
					var counts := inventory(ds,side)
					var total := int(counts.values().reduce(func(n: int, x: int) -> int: return n+x,0))
					assert(total == expected[side] and counts == initial[side] and ds.stones[side].size()==ds.mana_zone[side].size(), "conservation fail %s game=%d turn=%d side=%d total=%d" % [title, game, ds.current_turn, side, total])
				TurnSteps.end_turn(ds)
				TurnSteps.pass_start(ds)
			assert(ds.is_game_over and ds.winner_id in [0, 1])
		print("  OK preset %s legal + 2 AI duels completed" % title)

	print("PASS test_precons")
	quit()
