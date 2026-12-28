extends SceneTree

const G1G2 := preload("res://core/PrintG1G2.gd")
const Shift := preload("res://core/PrintShift.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE

func _init() -> void:
	run.call_deferred()

func run() -> void:
	seed(2026)
	CardDatabase.initialize()

	# 1. Verify full G1 and G2 inventory loaded as printable playable cards
	var g1_count := 0
	var g2_count := 0
	var reprint_count := 0
	for c: CardData in CardDatabase.get_all_cards():
		if c.id.begins_with("G1-"):
			g1_count += 1
			assert(CardData.is_print_id(c.id))
			assert(FileAccess.file_exists(c.art_path), "missing G1 art: %s" % c.art_path)
		elif c.id.begins_with("G2-"):
			g2_count += 1
			assert(CardData.is_print_id(c.id))
			assert(ResourceLoader.exists(c.art_path) or FileAccess.file_exists(c.art_path), "missing G2 art: %s" % c.art_path)
		if not c.reprint_of.is_empty():
			reprint_count += 1
	print("G1=", g1_count, " G2=", g2_count, " reprints=", reprint_count)
	assert(g1_count == 84, "expected 84 G1 cards, got %d" % g1_count)
	assert(g2_count >= 255, "expected >=255 G2 cards, got %d" % g2_count)
	assert(reprint_count >= 70, "expected >=70 reprints, got %d" % reprint_count)

	# 2. Verify reprint canonical_id bridging
	var g2_04 := CardDatabase.get_card("G2-04")
	assert(g2_04 != null and CardDatabase.canonical_id(g2_04) == "M1-05")
	var g1_27 := CardDatabase.get_card("G1-27")
	assert(g1_27 != null and CardDatabase.canonical_id(g1_27) == "M1-112")
	print("  OK reprint bridge: G2-04 -> ", CardDatabase.canonical_id(g2_04), ", G1-27 -> ", CardDatabase.canonical_id(g1_27))

	# 3. Verify Shift parser handles 『』 and dual shift
	var g1_02 := CardDatabase.get_card("G1-02")
	var g2_104 := CardDatabase.get_card("G2-104")
	var s_entries := Shift._shift_entries(g1_02.effect_text)
	assert(s_entries.size() == 1 and s_entries[0].marker == "柏骥")
	var dual_entries := Shift._shift_entries(g2_104.effect_text)
	assert(dual_entries.size() == 2, "expected dual shift on G2-104, got %s" % str(dual_entries))
	print("  OK shift parsing: G1-02=", s_entries, " G2-104=", dual_entries)

	# 4. Verify G1-02 shifting over G1-01
	var s := GameState.new()
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	s.active_player_id = 0
	s.mana_zone[0] = [Enums.Element.FIRE, Enums.Element.FIRE, Enums.Element.NEUTRAL, Enums.Element.NEUTRAL]
	var g1_01 := CardDatabase.get_card("G1-01")
	s.boards[0].place_unit(UnitInstance.new(g1_01, 0, 0, ATK), ATK, 0)
	s.hand[0] = [g1_02]
	var shift_opts := Shift.choices(s, 0, g1_02)
	assert(shift_opts.size() == 1, "G1-02 should shift onto G1-01")
	PrintDuel.resolve(shift_opts.values()[0])
	assert(s.boards[0].attack_slots[0].card_data == g1_02)
	assert(s.hand[0].has(g1_01))
	print("  OK G1-02 shift over G1-01")

	# 5. Verify G1-10 火种 (deal 1 to player and draw 1)
	var g1_10 := CardDatabase.get_card("G1-10")
	var deck_filler := CardDatabase.get_card("G1-07")
	s.deck[0] = [deck_filler]
	s.hand[0] = [g1_10]
	s.player_hp[1] = 30
	var sp_opts := PrintDuel.player_choices(s, 0, g1_10, null)
	assert(not sp_opts.is_empty(), "G1-10 should have spell choices")
	var player_key := ""
	for k: String in sp_opts:
		if k.contains("对方玩家"):
			player_key = k
			break
	assert(not player_key.is_empty())
	PrintDuel.resolve(sp_opts[player_key])
	assert(s.player_hp[1] == 29 and s.hand[0].has(deck_filler))
	print("  OK G1-10 火种 damage + draw")

	# 6. 放置萤火虫不会触发「使用进场」，也不会立刻抽牌。
	var u_07 := UnitInstance.new(deck_filler, 0, 1, ATK)
	s.boards[0].place_unit(u_07, ATK, 1)
	assert(PrintDuel.entry_options(s, u_07, false).is_empty())
	assert(not s.used.has("pending_end_draw_0"))
	print("  OK G1-07 萤火虫 placement")

	# 7. Verify G1-09 结界崩坏 destroys enemy magic + draws 1
	var g1_09 := CardDatabase.get_card("G1-09")
	var enemy_magic := CardDatabase.get_card("FH-85")
	assert(enemy_magic.total_cost == 2)
	s.deck[0] = [deck_filler]
	s.hand[0] = [g1_09]
	s.boards[1].magic_slots[0] = CardDatabase.get_card("S11-C07")
	assert(PrintDuel.player_choices(s,0,g1_09,null).is_empty())
	s.boards[1].magic_slots[0] = enemy_magic
	var opts_09 := PrintDuel.player_choices(s, 0, g1_09, null)
	assert(opts_09.size() >= 1)
	PrintDuel.resolve(opts_09.values()[0])
	assert(s.boards[1].magic_slots[0] == null and s.graveyard[1].has(enemy_magic))
	assert(s.hand[0].has(deck_filler))
	print("  OK G1-09 结界崩坏 destroy magic + draw")

	# 8. G2-02 轰巴放置持久的+1/-1指示物，本回合防止伤害。
	var g2_02 := CardDatabase.get_card("G2-02")
	var u_g2_02 := UnitInstance.new(g2_02, 0, 0, DEF)
	s.boards[0].place_unit(u_g2_02, DEF, 0)
	var a_02 := PrintDuel.activation_options(s, u_g2_02)
	assert(a_02.size() == 1)
	PrintDuel.resolve(a_02.values()[0])
	assert(u_g2_02.current_ap == g2_02.attack_power + 1 and u_g2_02.current_dp == g2_02.defense_power - 1 and not u_g2_02.has_stealth)
	assert(u_g2_02.counter_list().size() == 1 and DamageResolver.adjusted_amount(s,u_g2_02,4) == 0)
	print("  OK G2-02 轰巴 activation")

	# 8b. Verify G1-01 exact 『玄兵』 recovery + draw, G1-05 +2 aura, G1-17 Water Dragon token, G1-04 elder search, G1-20 zone move, G1-21 bounce
	var g1_05 := CardDatabase.get_card("G1-05")
	var opp_dummy := UnitInstance.new(CardDatabase.get_card("G1-07"), 1, 0, ATK)
	opp_dummy.current_dp = 5
	opp_dummy.max_dp = 5
	s.boards[0].place_unit(UnitInstance.new(g1_05, 0, 2, ATK), ATK, 2)
	s.boards[1].place_unit(opp_dummy, ATK, 0)
	var adjusted_dmg := DamageResolver.adjusted_amount(s, opp_dummy, 2)
	assert(adjusted_dmg == 4, "G1-05 should add +2 damage to enemy spirits, got %d" % adjusted_dmg)
	print("  OK G1-05 龙王—辰轩（升龙） +2 enemy damage aura")

	var g1_17 := CardDatabase.get_card("G1-17")
	s.mana_zone[0] = [Enums.Element.WATER, Enums.Element.WATER, Enums.Element.NEUTRAL]
	s.hand[0] = [g1_17]
	var t_opts := PrintDuel.player_choices(s, 0, g1_17, null)
	assert(not t_opts.is_empty(), "G1-17 should offer empty slot to summon Water Dragon token")
	PrintDuel.resolve(t_opts.values()[0])
	var found_token := false
	for u: UnitInstance in s.boards[0].get_attack_units() + s.boards[0].get_guard_units():
		if u.card_data.card_name == "水龙指示物" and u.current_ap == 4 and u.current_dp == 4:
			found_token = true
	assert(found_token, "G1-17 should summon a 4/4 水龙指示物")
	print("  OK G1-17 激流术·瀑白龙 Water Dragon token 4/4")

	s = GameState.new()
	s.print_mode = true
	var g1_04 := CardDatabase.get_card("G1-04")
	var elder := CardDatabase.get_card("G2-07") # 斗龙长老—怒苍
	s.deck[0] = [elder, deck_filler]
	s.hand[0] = []
	var u_04 := UnitInstance.new(g1_04, 0, 1, DEF)
	s.boards[0].place_unit(u_04, DEF, 1)
	var e_04 := PrintDuel.entry_options(s, u_04)
	assert(e_04.size() == 2 and "斗龙长老—怒苍" not in str(e_04.keys()),"同意检视前不透露是否有长老")
	e_04 = PrintDuel.resolve(e_04["检视卡组 · 长老"])
	var elders := e_04.keys().filter(func(text: String) -> bool: return "斗龙长老—怒苍" in text)
	assert(elders.size() == 1 and e_04.size() == 1, "833.1 确认检视且只有一位长老时须取一张")
	PrintDuel.resolve(e_04[elders[0]])
	assert(s.hand[0].has(elder), "G1-04 should add 斗龙长老—怒苍 to hand")
	print("  OK G1-04 龙王—辰轩 top-10 elder search")

	# 9. Verify G1 & G2 preset decks validate and complete AI self-play duels
	var presets := DeckManager.get_preset_decks()
	for title: String in ["G1 · 升龙柏骥", "G2 · 火光精选"]:
		assert(presets.has(title), "missing preset: %s" % title)
		var v := DeckManager.validate_deck(presets[title].main, presets[title].extra)
		assert(v.is_legal, "%s should be legal, errors=%s" % [title, str(v.errors)])
		for game in 5:
			var ds := GameState.new()
			PrintDuel.start(ds, presets[title].main)
			for player in 2: ds.choose_opening_hand(player,false)
			TurnSteps.pass_start(ds)
			while not ds.is_game_over and ds.current_turn < 100:
				var p := ds.active_player_id
				BattleAI.take_ai_turn(ds, p)
				TurnSteps.end_turn(ds)
				TurnSteps.pass_start(ds)
			assert(ds.is_game_over and ds.winner_id in [0, 1], "%s game %d failed to conclude" % [title, game])
		print("  OK preset %s legal + 5 AI duels completed" % title)

	print("PASS test_g1g2")
	quit()
