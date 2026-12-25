extends SceneTree

const Runtime := preload("res://core/CardEffectRuntime.gd")

func _init() -> void:
	run.call_deferred()

func run() -> void:
	CardDatabase.initialize()

	# 1. ALL 21 preset decks must be 100% legal under Whitepaper 1.22!
	var presets := DeckManager.get_preset_decks()
	var illegal := 0
	for name: String in presets:
		var d: Dictionary = presets[name]
		var v := DeckManager.validate_deck(d.main, d.extra)
		if not v.is_legal:
			print("ILLEGAL PRESET:", name, v.errors)
			illegal += 1
	assert(illegal == 0, "all presets must be legal, got %d illegal" % illegal)
	print("  OK all ", presets.size(), " presets are 100% legal!")

	# 2. 907.3 场上唯一 on magic slots
	var s := GameState.new()
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	s.mana_zone[0] = [Enums.Element.WIND, Enums.Element.WIND, Enums.Element.WIND, Enums.Element.WIND]
	var um := CardData.new("T-UM", "唯一魔", Enums.CardType.CONTINUOUS_SPELL, Enums.Element.WIND, 1, 0, 0)
	um.is_unique_on_field = true
	s.boards[0].place_magic(um, 0)
	s.hand[0] = [um]
	assert(s.boards[0].has_magic_named("唯一魔"))
	assert(ActionValidator.can_play_card(s, 0, um, Enums.ZoneType.MAGIC_ZONE, 1) == Enums.ActionResult.FAIL_UNIQUE_RESTRICTION)
	print("  OK 907.3 场上唯一 blocks duplicate continuous magic")

	# 3. 911.4 圣域 magic immune to opponent DESTROY_MAGIC & BOUNCE_MAGIC_TO_BOTTOM
	var s911 := GameState.new()
	s911.print_mode = true
	var sanc := CardData.new("T-SC", "圣域魔", Enums.CardType.CONTINUOUS_SPELL, Enums.Element.LIGHT, 1, 0, 0)
	sanc.is_sanctuary = true
	s911.boards[1].place_magic(sanc, 0)
	Runtime._apply_ops(s911, 0, null, null, [{"op": "DESTROY_MAGIC", "scope": "ENEMY"}])
	assert(s911.boards[1].magic_slots[0] == sanc)
	Runtime._apply_ops(s911, 0, null, null, [{"op": "BOUNCE_MAGIC_TO_BOTTOM"}])
	assert(s911.boards[1].magic_slots[0] == sanc)
	print("  OK 911.4 圣域 magic immune to opponent effect removal")

	# 4. 924.3 extra construct magic bounced to deck bottom goes to removed
	var s924 := GameState.new()
	s924.print_mode = true
	var em := CardData.new("T-EM", "额外魔", Enums.CardType.CONTINUOUS_SPELL, Enums.Element.LIGHT, 1, 0, 0)
	em.is_extra_deck = true
	s924.boards[1].place_magic(em, 0)
	Runtime._apply_ops(s924, 0, null, null, [{"op": "BOUNCE_MAGIC_TO_BOTTOM"}])
	assert(s924.boards[1].magic_slots[0] == null and s924.removed[1].has(em) and s924.deck[1].is_empty())
	print("  OK 924.3 extra construct magic bounced -> banished")

	# 5. 603 cannot_be_moved_by_card_effect_this_turn respected by Runtime MOVE_ZONE
	var s603 := GameState.new()
	s603.print_mode = true
	var mv_u := UnitInstance.new(CardDatabase.get_card("G1-07"), 1, 0, Enums.ZoneType.ATTACK_ZONE)
	mv_u.cannot_be_moved_by_card_effect_this_turn = true
	s603.boards[1].place_unit(mv_u, Enums.ZoneType.ATTACK_ZONE, 0)
	Runtime._apply_ops(s603, 0, null, null, [{"op": "MOVE_ZONE", "scope": "ENEMY"}])
	assert(mv_u.current_zone == Enums.ZoneType.ATTACK_ZONE)
	print("  OK 603 cannot_be_moved_by_card_effect_this_turn respected")

	# 6. 103.2 DRAW_BOTTOM on empty deck triggers deck-out loss
	var s103 := GameState.new()
	s103.print_mode = true
	Runtime._apply_ops(s103, 0, null, null, [{"op": "DRAW_BOTTOM", "amount": 1}])
	assert(s103.is_game_over and s103.winner_id == 1)
	print("  OK 103.2 DRAW_BOTTOM empty deck triggers deck-out")

	# 7. SET_ELEMENT does NOT mutate shared CardData
	var s_el := GameState.new()
	s_el.print_mode = true
	var proto := CardDatabase.get_card("G1-07")
	var orig_el := proto.primary_element
	var el_u := UnitInstance.new(proto, 1, 0, Enums.ZoneType.ATTACK_ZONE)
	s_el.boards[1].place_unit(el_u, Enums.ZoneType.ATTACK_ZONE, 0)
	Runtime._apply_ops(s_el, 0, null, null, [{"op": "SET_ELEMENT", "element": "光"}])
	assert(proto.primary_element == orig_el and el_u.temporary_element == Enums.Element.LIGHT)
	print("  OK SET_ELEMENT uses temporary_element without mutating shared CardData")

	# 8. 831.2 SA-03 respects immune_to_opponent_battle_spirit_effects
	var s831 := GameState.new()
	s831.print_mode = true
	s831.current_turn = 2
	var sa03 := CardData.new("SA-03", "水精灵", Enums.CardType.BATTLE_SPIRIT, Enums.Element.WATER, 2, 2, 3)
	var imm := CardDatabase.get_card("M1-20")
	var ua := UnitInstance.new(sa03, 0, 0, Enums.ZoneType.ATTACK_ZONE)
	var ud := UnitInstance.new(imm, 1, 0, Enums.ZoneType.DEFENSE_ZONE)
	s831.boards[0].place_unit(ua, Enums.ZoneType.ATTACK_ZONE, 0)
	s831.boards[1].place_unit(ud, Enums.ZoneType.DEFENSE_ZONE, 0)
	CombatResolver.resolve_combat(s831, ua, Enums.TargetType.DEFENSE_ZONE, 0)
	assert(not ud.effects_suppressed_this_turn)
	print("  OK 831.2 SA-03 respects immunity")

	print("PASS test_whitepaper_122")
	quit()
