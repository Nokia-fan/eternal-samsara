extends SceneTree

const Runtime := preload("res://core/CardEffectRuntime.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE

func _init() -> void:
	run.call_deferred()

func run() -> void:
	seed(4242)
	CardDatabase.initialize()

	# 1. Verify full imported card pool + compiled_effects.json integrity
	var total_imported := CardDatabase.get_all_cards().size() + CardDatabase.get_catalog_cards().size()
	var with_dsl := 0
	var spell_rules := 0
	var enter_rules := 0
	var leave_rules := 0
	var act_rules := 0
	for c: CardData in CardDatabase.get_all_playable_cards():
		if Runtime.has_card_rules(c):
			with_dsl += 1
		if Runtime.has_trigger(c, "SPELL"):
			spell_rules += 1
		if Runtime.has_trigger(c, "ON_ENTER"):
			enter_rules += 1
		if Runtime.has_trigger(c, "ON_LEAVE"):
			leave_rules += 1
		if Runtime.has_trigger(c, "ACTIVATE"):
			act_rules += 1
	print("Total imported=", total_imported, " with_dsl=", with_dsl, " spell=", spell_rules, " enter=", enter_rules, " leave=", leave_rules, " activate=", act_rules)
	assert(total_imported >= 4140)
	assert(with_dsl >= 3000, "expected >=3000 cards with compiled DSL rules, got %d" % with_dsl)

	# 2. Verify prevent_player_dmg actually blocks player damage
	var s := GameState.new()
	s.print_mode = true
	s.player_hp[0] = 20
	s.used["prevent_player_dmg0"] = true
	s.apply_damage_to_player(0, 5)
	assert(s.player_hp[0] == 20, "prevent_player_dmg must block player damage")
	s.used.erase("prevent_player_dmg0")
	s.apply_damage_to_player(0, 5)
	assert(s.player_hp[0] == 15)
	print("  OK prevent_player_dmg")

	# 3. Verify 魔法抗性(X) blocks spells with cost <= X and allows cost > X
	var g1_03 := CardDatabase.get_card("G1-03") # 魔法抗性（5）
	assert(g1_03 != null and g1_03.magic_resist == 5, "G1-03 must have magic_resist=5, got %d" % (g1_03.magic_resist if g1_03 else -1))
	var u_03 := UnitInstance.new(g1_03, 1, 0, DEF)
	s.boards[1].place_unit(u_03, DEF, 0)
	var cheap_spell := CardDatabase.get_card("G1-10") # cost 2
	var big_spell := CardData.new("TEST-BIG-SPELL", "大魔法", Enums.CardType.SPELL, Enums.Element.FIRE, 6, 0, 0)
	assert(s.boards[1].immune_to_opponent_magic_effects(u_03, cheap_spell), "magic_resist(5) must block cost 2 spell")
	assert(not s.boards[1].immune_to_opponent_magic_effects(u_03, big_spell), "magic_resist(5) must allow cost 6 spell")
	print("  OK 魔法抗性(5) on G1-03")

	# 4. Verify compiled atomic DSL execution on G1-76 百鬼夜行 (revive undead to ATK)
	var g1_76 := CardDatabase.get_card("G1-76")
	assert(g1_76 != null and Runtime.has_spell_rule(g1_76), "G1-76 must have compiled SPELL rule")
	var undead := CardData.new("TEST-UNDEAD", "亡灵测试", Enums.CardType.BATTLE_SPIRIT, Enums.Element.DARK, 2, 3, 2)
	undead.subtypes.assign(["亡灵"])
	s.mana_zone[0] = [Enums.Element.DARK, Enums.Element.DARK, Enums.Element.NEUTRAL, Enums.Element.NEUTRAL, Enums.Element.NEUTRAL]
	s.hand[0] = [g1_76]
	s.graveyard[0] = [undead]
	var sp_76 := Runtime.spell_choices(s, 0, g1_76)
	assert(sp_76.size() == 1, "G1-76 should expose spell choice")
	PrintDuel.resolve(sp_76.values()[0])
	assert(s.boards[0].attack_slots[0] != null and s.boards[0].attack_slots[0].card_data == undead, "G1-76 must revive undead into attack zone")
	print("  OK G1-76 百鬼夜行 atomic revive")

	# 5. Verify leave trigger queuing on archive card (G1-24 小妖精)
	s.pending_leave_triggers.clear()
	var g1_24 := CardDatabase.get_card("G1-24")
	var u_24 := UnitInstance.new(g1_24, 0, 1, DEF)
	var filler := CardDatabase.get_card("G1-07")
	s.deck[0] = [filler]
	s.hand[0] = []
	s.boards[0].place_unit(u_24, DEF, 1)
	s.leave_field(u_24, s.graveyard[0])
	assert(s.pending_leave_triggers.size() == 1, "G1-24 leave must queue trigger")
	var l_opts := PrintDuel.leave_trigger_options(s)
	assert(not l_opts.is_empty())
	PrintDuel.resolve(l_opts.values()[0])
	assert(s.hand[0].has(filler), "G1-24 leave trigger must draw 1")
	print("  OK G1-24 小妖精 leave trigger queue & draw")

	# 6. Smoke-test compiled atomic runtime on 100 real cards across G/M/S/SA sets
	var tested_ops := 0
	for c: CardData in CardDatabase.get_all_playable_cards():
		if c.art_source != "archive" or not Runtime.has_card_rules(c):
			continue
		if Runtime.has_trigger(c, "SPELL"):
			var ts := GameState.new()
			ts.print_mode = true
			ts.mana_zone[0] = [0,0,0,1,1,1,2,2,2,3,3,3,4,4,4,5,5,5]
			ts.hand[0] = [c, filler]
			ts.deck[0] = [filler, filler, filler, filler, filler]
			ts.graveyard[0] = [filler]
			ts.boards[1].place_unit(UnitInstance.new(filler, 1, 0, DEF), DEF, 0)
			var choices := Runtime.spell_choices(ts, 0, c)
			if not choices.is_empty():
				PrintDuel.resolve(choices.values()[0])
				tested_ops += 1
		if tested_ops >= 100:
			break
	assert(tested_ops >= 100, "expected >=100 atomic spells smoke-tested, got %d" % tested_ops)
	print("  OK smoke-tested ", tested_ops, " real compiled atomic spells without errors")

	print("PASS test_all_effects")
	quit()
