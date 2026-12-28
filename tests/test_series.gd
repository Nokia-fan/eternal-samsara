extends SceneTree

const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE

func _init() -> void:
	_run.call_deferred()

func state() -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	s.active_player_id = 0
	return s

func unit(s: GameState, id: String,p: int,z: Enums.ZoneType,slot: int) -> UnitInstance:
	var u := UnitInstance.new(CardDatabase.get_card(id),p,slot,z)
	assert(s.boards[p].place_unit(u,z,slot))
	return u

func _run() -> void:
	CardDatabase.initialize()
	var s := state()
	var master := unit(s,"M1-08",0,ATK,0)
	var servant := CardDatabase.get_card("M1-09")
	s.graveyard[0] = [servant]
	var foe := unit(s,"M1-07",1,ATK,0)
	var options := PrintDuel.entry_options(s,master)
	assert(options.size()==6 and options.keys()[-1].begins_with("不发动"))
	var damage := PrintDuel.resolve(options.values()[0])
	assert(s.graveyard[0] == [servant] and damage.size() == 2)
	for label: String in damage:
		assert(not label.contains(servant.card_name))
		if label.contains(foe.card_data.card_name): PrintDuel.resolve(damage[label])
	assert(s.graveyard[0].is_empty() and s.boards[0].attack_slots[0].card_data == master.card_data)
	assert(not s.graveyard[0].has(servant))
	var servant_on_board := false
	for summoned: UnitInstance in s.boards[0].get_attack_units()+s.boards[0].get_guard_units():
		if summoned.card_data == servant: servant_on_board = true
	assert(servant_on_board)
	assert(foe.current_dp == foe.card_data.defense_power-2)

	var s16 := state()
	var seer := unit(s16,"M1-16",0,ATK,0)
	var martial := CardDatabase.get_card("M1-02")
	s16.hand[0] = [martial]
	s16.deck[0] = [CardDatabase.get_card("M1-03")]
	var show_options := PrintDuel.entry_options(s16,seer)
	assert(show_options.size()==2 and show_options.keys()[-1].begins_with("不发动"))
	PrintDuel.resolve(show_options.values()[0])
	assert(s16.hand[0].has(martial) and s16.hand[0].has(CardDatabase.get_card("M1-03")))

	var s19 := state()
	var snake := unit(s19,"M1-19",0,ATK,0)
	var shown_snake := CardDatabase.get_card("M1-19")
	var deck_top := CardDatabase.get_card("M1-04")
	s19.hand[0] = [shown_snake]
	s19.deck[1] = [deck_top]
	var show_snake := PrintDuel.resolve(PrintDuel.entry_options(s19,snake).values()[0])
	assert(show_snake.size() == 1 and s19.player_hp[1] == 30)
	PrintDuel.resolve(show_snake.values()[0])
	assert(s19.player_hp[1] == 28 and s19.graveyard[1].has(deck_top))
	var s17 := state()
	var tortoise := unit(s17,"M1-17",0,ATK,0)
	var guard := unit(s17,"M1-02",0,DEF,0)
	s17.hand[0] = [CardDatabase.get_card("M1-18")]
	var activate_options := PrintDuel.activation_options(s17,tortoise)
	var activation: Callable = activate_options["展示武侠 · 对手受到 3 点冰霜伤害"]
	var shown_cards := PrintDuel.resolve(activation)
	assert(shown_cards.size() == 1 and "企鹅尊者" in shown_cards.keys()[0] and s17.player_hp[1] == 30)
	var revealed_effect := PrintDuel.resolve(shown_cards.values()[0])
	assert(s17.player_hp[1] == 27 and int(s17.used.get("M1-17:turtle:%d" % tortoise.get_instance_id(),0)) == 1)
	var guard_protection: Callable
	for label: String in revealed_effect:
		if label.contains(guard.card_data.card_name): guard_protection = revealed_effect[label]
	assert(guard_protection.is_valid())
	PrintDuel.resolve(guard_protection)
	assert(guard.cannot_be_moved_by_card_effect_this_turn)
	assert(PrintDuel.activation_options(s17,tortoise).is_empty())

	var s18 := state()
	var penguin := unit(s18,"M1-18",0,ATK,0)
	var target := unit(s18,"M1-21",1,ATK,0)
	var shown_seer := CardDatabase.get_card("M1-16")
	var deck_top_18 := CardDatabase.get_card("M1-03")
	s18.hand[0] = [shown_seer]
	s18.deck[0] = [deck_top_18,CardDatabase.get_card("M1-04")]
	s18.deck[1] = [CardDatabase.get_card("M1-05")]
	var suppress_options := PrintDuel.entry_options(s18,penguin)
	var suppress_key := "本回合失去效果和战斗修正 · 敌方攻1 · " + target.card_data.card_name
	var show_penguin := PrintDuel.resolve(suppress_options[suppress_key])
	assert(show_penguin.size() == 1 and target.strikes_first())
	var after_suppression := PrintDuel.resolve(show_penguin.values()[0])
	assert(target.effects_suppressed_this_turn and not target.strikes_first())
	assert(after_suppression.size() == 2)
	for label: String in after_suppression:
		if label.contains("放回底端"): PrintDuel.resolve(after_suppression[label])
	assert(s18.deck[0][0] == CardDatabase.get_card("M1-04") and s18.deck[0][1] == deck_top_18)
	TurnSteps.end_turn(s18)
	TurnSteps.pass_start(s18)
	assert(not target.effects_suppressed_this_turn)

	var s20 := state()
	s20.current_turn = 2
	var zodiac := unit(s20,"M1-20",0,ATK,0)
	var combatant := unit(s20,"M1-21",1,ATK,0)
	var combat_result := CombatResolver.resolve_combat(s20,zodiac,Enums.TargetType.ATTACK_ZONE,0,null,false)
	assert(combat_result.success and combatant.effects_suppressed_this_turn)
	assert(not combatant.strikes_first())
	var mirror_state := state()
	mirror_state.current_turn = 2
	var zodiac_a := unit(mirror_state,"M1-20",0,ATK,0)
	var zodiac_b := unit(mirror_state,"M1-20",1,ATK,0)
	CombatResolver.resolve_combat(mirror_state,zodiac_a,Enums.TargetType.ATTACK_ZONE,0,null,false)
	assert(not zodiac_a.effects_suppressed_this_turn and not zodiac_b.effects_suppressed_this_turn)

	var s22 := state()
	var mermaid_card := CardDatabase.get_card("M1-22")
	assert(not s22.has_instant(0,mermaid_card))
	var singer := unit(s22,"M1-22",0,ATK,0)
	assert(s22.has_instant(0,mermaid_card))
	singer.suppress_effects_this_turn()
	assert(not s22.has_instant(0,mermaid_card))

	var s25 := state()
	var kraken := unit(s25,"M1-25",0,ATK,0)
	var moved_unit := unit(s25,"M1-04",1,ATK,0)
	var move_options := PrintDuel.activation_options(s25,kraken)
	assert(move_options.size() == 3)
	PrintDuel.resolve(move_options.values()[0])
	assert(moved_unit.current_zone == DEF and s25.used.has(PrintDuel._m1_25_key(kraken)))
	assert(PrintDuel.activation_options(s25,kraken).is_empty())
	var s25_immunity := state()
	var immune_kraken := unit(s25_immunity,"M1-25",0,ATK,0)
	var astoria := unit(s25_immunity,"M1-20",1,ATK,0)
	# 206.2、206.3、831。免疫战魂不阻止克拉肯的载具效果，免疫对方效果才会阻止。
	assert(astoria.immune_to_opponent_battle_spirit_effects())
	assert(PrintDuel.activation_options(s25_immunity,immune_kraken).size() == 3)
	astoria.temporary_opponent_immunity = true
	assert(PrintDuel.activation_options(s25_immunity,immune_kraken).is_empty())
	astoria.temporary_opponent_immunity = false
	astoria.suppress_effects_this_turn()
	assert(not PrintDuel.activation_options(s25_immunity,immune_kraken).is_empty())

	var s29 := state()
	s29.current_turn = 2
	var whale := unit(s29,"M1-29",0,ATK,0)
	var fought_spirit := unit(s29,"M1-21",1,ATK,0)
	var whale_combat := CombatResolver.resolve_combat(s29,whale,Enums.TargetType.ATTACK_ZONE,0,null,false)
	assert(whale_combat.success and fought_spirit.effects_suppressed_this_turn)

	var s30 := state()
	var silver_shadow := unit(s30,"M1-30",0,ATK,0)
	var seafolk := CardDatabase.get_card("M1-31")
	s30.deck[0] = [seafolk,CardDatabase.get_card("M1-03"),CardDatabase.get_card("M1-04"),CardDatabase.get_card("M1-05"),CardDatabase.get_card("M1-06")]
	var offer := PrintDuel.entry_options(s30,silver_shadow)
	assert(offer.size() == 2 and offer.keys()[-1].begins_with("不发动") and seafolk.card_name not in str(offer.keys()))
	var search_options := PrintDuel.resolve(offer.values()[0])
	assert(search_options.size() == 1 and search_options.keys()[0].contains(seafolk.card_name))
	PrintDuel.resolve(search_options.values()[0])
	assert(s30.hand[0].has(seafolk) and s30.deck[0].size() == 4)

	var s21 := state()
	var herald := unit(s21,"M1-21",0,ATK,0)
	var return_options_21 := PrintDuel.activation_options(s21,herald)
	assert(return_options_21.size() == 1)
	PrintDuel.resolve(return_options_21.values()[0])
	assert(s21.hand[0].has(herald.card_data) and s21.boards[0].attack_slots[0] == null)

	var s26 := state()
	var captain := unit(s26,"M1-26",0,ATK,0)
	var sacrifice := unit(s26,"M1-03",0,DEF,0)
	var target_26 := unit(s26,"M1-04",1,ATK,0)
	var options_26 := PrintDuel.activation_options(s26,captain)
	var sacrifice_action: Callable
	for label: String in options_26:
		if label.contains("热盾守卫") and label.contains("炎马斥候"): sacrifice_action = options_26[label]
	assert(sacrifice_action.is_valid())
	PrintDuel.resolve(sacrifice_action)
	assert(s26.graveyard[0].has(sacrifice.card_data))
	assert(target_26.current_dp == target_26.card_data.defense_power-2)
	assert(PrintDuel.activation_options(s26,captain).is_empty())

	var ai_state := state()
	ai_state.current_turn = 2
	ai_state.has_placed_mana_this_turn = true
	unit(ai_state,"M1-17",0,ATK,0)
	ai_state.hand[0] = [CardDatabase.get_card("M1-18")]
	var ai_logs: Array[String] = []
	PrintDuel.prepare(ai_state,0,ai_logs,1)
	assert(ai_state.player_hp[1] == 27 and ai_logs.any(func(line: String) -> bool: return line.contains("海龟老仙")))

	var s24 := state()
	var flagship := unit(s24,"M1-24",0,ATK,0)
	var small_vehicle := CardDatabase.get_card("M1-23")
	s24.graveyard[0] = [small_vehicle]
	# 起动1表示次数，卡上没有另外的法力门槛。
	assert(PrintDuel.activation_options(s24,flagship).size() == 1)
	s24.active_player_id = 1
	s24.mana_zone[0] = [Enums.Element.NEUTRAL]
	assert(PrintDuel.activation_options(s24,flagship).is_empty())
	s24.active_player_id = 0
	s24.mana_zone[0] = [Enums.Element.NEUTRAL]
	var return_options := PrintDuel.activation_options(s24,flagship)
	assert(return_options.size()==1)
	PrintDuel.resolve(return_options.values()[0])
	assert(s24.hand[0].has(small_vehicle) and s24.graveyard[0].is_empty())
	assert(int(s24.used.get("M1-24:flagship:%d" % flagship.get_instance_id(),0)) == 1)
	_test_m1_34_to_38()
	_test_m1_44_to_64()
	print("PASS M1-08, M1-16..26, M1-29..30, M1-34..38, M1-44..64 independent effects")
	quit()

func _test_m1_34_to_38() -> void:
	var s34 := state()
	var insect := unit(s34,"M1-34",0,ATK,0)
	var old_stone := CardDatabase.get_card("M1-01")
	var next_stone := CardDatabase.get_card("M1-03")
	s34.stones[0] = [old_stone]
	s34.mana_zone[0] = [old_stone.primary_element]
	s34.deck[0] = [next_stone]
	assert(s34.leave_field(insect,s34.graveyard[0]))
	var leave34 := PrintDuel.leave_trigger_options(s34)
	var return_stone: Callable
	for label: String in leave34:
		if label.begins_with("离场触发"):
			return_stone = leave34[label]
	assert(return_stone.is_valid())
	PrintDuel.resolve(return_stone)
	assert(s34.hand[0].has(old_stone) and s34.stones[0] == [next_stone] and s34.mana_zone[0] == [next_stone.primary_element])
	assert(s34.pending_leave_triggers.is_empty())

	var s35 := state()
	var beetle := unit(s35,"M1-35",0,ATK,0)
	var broken_stone := CardDatabase.get_card("M1-02")
	var replacement_stone := CardDatabase.get_card("M1-04")
	s35.stones[0] = [broken_stone]
	s35.mana_zone[0] = [broken_stone.primary_element]
	s35.deck[0] = [replacement_stone]
	s35.leave_field(beetle,s35.graveyard[0])
	var leave35 := PrintDuel.leave_trigger_options(s35)
	var break_stone: Callable
	for label: String in leave35:
		if label.begins_with("离场触发"):
			break_stone = leave35[label]
	PrintDuel.resolve(break_stone)
	assert(s35.graveyard[0].has(broken_stone) and s35.stones[0] == [replacement_stone])

	var s36 := state()
	var thorn := unit(s36,"M1-36",0,ATK,0)
	var draw := CardDatabase.get_card("M1-05")
	s36.deck[0] = [draw]
	s36.leave_field(thorn,s36.graveyard[0])
	assert(PrintDuel.leave_trigger_options(s36).size() == 1)
	PrintDuel.resolve(PrintDuel.leave_trigger_options(s36).values()[0])
	assert(s36.hand[0].has(draw) and s36.pending_leave_triggers.is_empty())

	var s37 := state()
	var wind := unit(s37,"M1-37",0,ATK,0)
	var sand_card := CardDatabase.get_card("M1-34")
	var filler := CardDatabase.get_card("M1-01")
	s37.add_stone(0,CardDatabase.get_card("MS-EARTH"))
	s37.add_stone(1,CardDatabase.get_card("MS-FIRE"))
	s37.add_stone(1,CardDatabase.get_card("MS-WATER"))
	s37.deck[0] = [filler,sand_card,CardDatabase.get_card("M1-02")]
	s37.leave_field(wind,s37.graveyard[0])
	var leave37 := PrintDuel.leave_trigger_options(s37)
	assert(leave37.size()==2 and not str(leave37.keys()).contains(sand_card.card_name))
	leave37 = PrintDuel.resolve(leave37.values()[0])
	var search_sand: Callable
	for label: String in leave37:
		if EffectChain.public_label(label).contains(sand_card.card_name): search_sand = leave37[label]
	assert(search_sand.is_valid())
	PrintDuel.resolve(search_sand)
	assert(s37.stones[0].has(sand_card) and s37.mana_zone[0].size() == 2 and not s37.deck[0].has(sand_card))

	var s38 := state()
	var jaw := unit(s38,"M1-38",0,ATK,0)
	var sand_spirit := CardDatabase.get_card("M1-34")
	var top_card := CardDatabase.get_card("M1-05")
	s38.stones[0] = [sand_spirit]
	s38.mana_zone[0] = [sand_spirit.primary_element]
	s38.deck[0] = [top_card]
	var jaw_options := PrintDuel.activation_options(s38,jaw)
	assert(jaw_options.size() == 5)
	PrintDuel.resolve(jaw_options.values()[0])
	assert(s38.stones[0] == [top_card] and s38.mana_zone[0] == [top_card.primary_element])
	assert(s38.boards[0].get_attack_units().size()+s38.boards[0].get_guard_units().size() == 2)
	assert(not s38.has_summoned_spirit_this_turn)
	# 巨颚的移石效果限一次，独立的搭载仍可用。
	var remaining := PrintDuel.activation_options(s38,jaw)
	assert(remaining.size() == 1 and str(remaining.keys()[0]).begins_with("搭载战魂") and str(remaining.keys()[0]).contains("蠊兵"))
	PrintDuel.resolve(remaining.values()[0])
	assert(jaw.mounted_spirits == [sand_spirit])

	var s47 := state()
	var mother := unit(s47,"M1-47",0,ATK,0)
	var wood_stones: Array[CardData] = [CardDatabase.get_card("M1-44"),CardDatabase.get_card("M1-45"),CardDatabase.get_card("M1-46")]
	s47.stones[0] = wood_stones.duplicate()
	for card: CardData in wood_stones: s47.mana_zone[0].append(card.primary_element)
	for activation_count in 3:
		var wood_options := PrintDuel.activation_options(s47,mother)
		assert(wood_options.size() == 3-activation_count)
		PrintDuel.resolve(wood_options.values()[0])
	assert(s47.hand[0].size() == 3 and s47.stones[0].is_empty() and s47.mana_zone[0].is_empty())
	assert(PrintDuel.activation_options(s47,mother).is_empty())

	var s48 := state()
	var mouse := unit(s48,"M1-48",0,ATK,0)
	s48.hand[0] = [CardDatabase.get_card("M1-02")]
	var mouse_options := PrintDuel.activation_options(s48,mouse)
	assert(mouse_options.size() == 1)
	var mouse_follow := PrintDuel.resolve(mouse_options.values()[0])
	assert(mouse_follow.size() == 1 and "猕猴棍帝" in mouse_follow.keys()[0])
	mouse_follow = PrintDuel.resolve(mouse_follow.values()[0])
	assert(mouse_follow.size() == 1)
	PrintDuel.resolve(mouse_follow.values()[0])
	assert(mouse.get_max_attacks_per_turn() == 3 and mouse.can_attack())
	assert(mouse.temporary_piercing)
	for n in 3:
		mouse.record_attack()
		assert(not mouse.can_attack() if n == 2 else mouse.can_attack())
	assert(mouse.has_attacked_this_turn and PrintDuel.activation_options(s48,mouse).is_empty())
	TurnSteps.end_turn(s48)
	TurnSteps.pass_start(s48)
	assert(mouse.get_max_attacks_per_turn() == 1)

	var ai := state()
	var enemy_thorn := unit(ai,"M1-36",1,DEF,0)
	var ai_draw := CardDatabase.get_card("M1-06")
	ai.deck[1] = [ai_draw]
	ai.leave_field(enemy_thorn,ai.graveyard[1])
	PrintDuel.resolve_ai_leave_triggers(ai,0)
	assert(ai.hand[1].has(ai_draw) and ai.pending_leave_triggers.is_empty())

func _test_m1_44_to_64() -> void:
	var returners := state()
	var returner_cards: Array[CardData] = []
	for index in 6:
		var card := CardDatabase.get_card("M1-%02d" % (50+index))
		returner_cards.append(card)
		var zone := ATK if index < 3 else DEF
		unit(returners,card.id,0,zone,index%3)
	returners.deck[1] = [CardDatabase.get_card("M1-03")]
	TurnSteps.end_turn(returners)
	for count in range(6,1,-1):
		assert(returners.turn_start_order_player() == 0 and returners.turn_start_options().size() == count)
		PrintDuel.resolve(returners.turn_start_options().values().back())
	TurnSteps.pass_start(returners)
	assert(returners.boards[0].get_attack_units().is_empty() and returners.boards[0].get_guard_units().is_empty())
	for card: CardData in returner_cards: assert(returners.hand[0].has(card))

	var s44 := state()
	unit(s44,"M1-44",0,ATK,0)
	var wood_magic := CardDatabase.get_card("M1-125")
	assert(wood_magic.card_type == Enums.CardType.CONTINUOUS_SPELL and "木灵" in wood_magic.subtypes)
	s44.send_magic_to_grave(0,wood_magic)
	assert(s44.pending_leave_triggers.size() == 1 and s44.graveyard[0].has(wood_magic))
	var magic_options := PrintDuel.leave_trigger_options(s44)
	var return_magic: Callable
	for label: String in magic_options:
		if label.begins_with("离场触发"): return_magic = magic_options[label]
	assert(return_magic.is_valid())
	PrintDuel.resolve(return_magic)
	assert(not s44.graveyard[0].has(wood_magic) and s44.stones[0].has(wood_magic) and s44.mana_zone[0] == [wood_magic.primary_element])
	var silenced44 := state()
	var princess44 := unit(silenced44,"M1-44",0,ATK,0)
	princess44.suppress_effects_this_turn()
	silenced44.send_magic_to_grave(0,wood_magic)
	assert(silenced44.pending_leave_triggers.is_empty())

	var s45 := state()
	var poplar := unit(s45,"M1-45",0,ATK,0)
	var original_dp := poplar.current_dp
	PrintDuel._hit(s45,poplar,5)
	assert(poplar.current_dp == original_dp and s45.graveyard[0].is_empty())
	poplar.suppress_effects_this_turn()
	PrintDuel._hit(s45,poplar,5)
	assert(poplar not in s45.boards[0].attack_slots and s45.graveyard[0].has(poplar.card_data))

	var stat45 := state()
	var white_guard := unit(stat45,"M1-45",0,ATK,0)
	var boosted := unit(stat45,"M1-02",0,ATK,1)
	var boost_options := PrintDuel.activation_options(stat45,white_guard)
	var boost_key := "本回合 +2/-2 · 攻2 · " + boosted.card_data.card_name
	assert(boost_options.has(boost_key))
	PrintDuel.resolve(boost_options[boost_key])
	assert(boosted.current_ap == boosted.card_data.attack_power+2 and boosted.current_dp == boosted.card_data.defense_power-2)
	boosted.suppress_effects_this_turn()
	assert(boosted.effects_suppressed_this_turn and boosted.current_ap == boosted.card_data.attack_power+2 and boosted.current_dp == boosted.card_data.defense_power-2)
	boosted.suppress_stats_this_turn()
	assert(boosted.current_ap == boosted.card_data.attack_power and boosted.current_dp == boosted.card_data.defense_power and boosted.max_dp == boosted.card_data.defense_power)

	var stat46 := state()
	var pine_guard := unit(stat46,"M1-46",0,ATK,0)
	var fortified := unit(stat46,"M1-02",0,ATK,1)
	fortified.current_dp -= 1
	var fortify_options := PrintDuel.activation_options(stat46,pine_guard)
	var fortify_key := "本回合 -2/+2 · 攻2 · " + fortified.card_data.card_name
	PrintDuel.resolve(fortify_options[fortify_key])
	assert(fortified.current_dp == fortified.card_data.defense_power+1 and fortified.max_dp == fortified.card_data.defense_power+2)
	stat46.deck[1] = [CardDatabase.get_card("M1-05")]
	TurnSteps.end_turn(stat46)
	TurnSteps.pass_start(stat46)
	assert(fortified.current_dp == fortified.card_data.defense_power and fortified.max_dp == fortified.card_data.defense_power and fortified.temporary_dp_bonus == 0)

	var entry49 := state()
	var hippo := unit(entry49,"M1-49",0,ATK,0)
	unit(entry49,"M1-16",0,DEF,0)
	var shown := CardDatabase.get_card("M1-02")
	entry49.hand[0] = [shown]
	var entry_options := PrintDuel.entry_options(entry49,hippo)
	assert(entry_options.size() == 2 and entry_options.keys()[-1].begins_with("不发动"))
	var reveal_follow := PrintDuel.resolve(entry_options.values()[0])
	assert(hippo.current_dp == hippo.card_data.defense_power+2 and hippo.max_dp == hippo.card_data.defense_power+2)
	assert(not reveal_follow.is_empty())

	var shown49 := state()
	var mouse := unit(shown49,"M1-48",0,ATK,0)
	var martial := unit(shown49,"M1-16",0,DEF,0)
	shown49.hand[0] = [CardDatabase.get_card("M1-49")]
	var mouse_show := PrintDuel.activation_options(shown49,mouse)
	var grant_options := PrintDuel.resolve(mouse_show.values()[0])
	assert(grant_options.size() == 1 and "河马剑士" in grant_options.keys()[0])
	grant_options = PrintDuel.resolve(grant_options.values()[0])
	var grant_martial: Callable
	for label: String in grant_options:
		if label.contains(martial.card_data.card_name): grant_martial = grant_options[label]
	assert(grant_martial.is_valid())
	PrintDuel.resolve(grant_martial)
	assert(martial.temporary_defense and martial.can_defend())
	shown49.current_turn = 2
	shown49.active_player_id = 1
	var incoming := unit(shown49,"M1-01",1,ATK,0)
	assert(CombatResolver.defense_candidates(shown49,incoming,Enums.TargetType.PLAYER,-1).has(martial))
	shown49.deck[0] = [CardDatabase.get_card("M1-05")]
	TurnSteps.end_turn(shown49)
	TurnSteps.pass_start(shown49)
	assert(not martial.temporary_defense and not martial.can_defend())

	var ai45 := state()
	ai45.active_player_id = 1
	var ai_guard := unit(ai45,"M1-45",1,ATK,0)
	var ai_logs: Array[String] = []
	PrintDuel.prepare(ai45,1,ai_logs,1)
	assert(ai_guard.current_ap == ai_guard.card_data.attack_power+2 and ai_guard.current_dp == ai_guard.card_data.defense_power-2)

	var s56 := state()
	var locust := unit(s56,"M1-56",0,ATK,0)
	var glass_a := unit(s56,"M1-52",0,ATK,1)
	var glass_b := unit(s56,"M1-53",0,DEF,0)
	for glass: UnitInstance in [glass_a,glass_b]:
		var glass_options := PrintDuel.activation_options(s56,locust)
		var choose_glass: Callable
		for label: String in glass_options:
			if label.contains(glass.card_data.card_name): choose_glass = glass_options[label]
		assert(choose_glass.is_valid())
		PrintDuel.resolve(choose_glass)
	assert(s56.hand[0].has(glass_a.card_data) and s56.hand[0].has(glass_b.card_data))
	assert(locust.current_ap == locust.card_data.attack_power+2 and locust.current_dp == locust.card_data.defense_power+2)
	assert(PrintDuel.activation_options(s56,locust).is_empty())

	var s59 := state()
	var cloud59 := unit(s59,"M1-59",0,ATK,0)
	var base59 := cloud59.card_data.defense_power
	assert(s59.move_unit(cloud59,DEF,0))
	var move59 := PrintDuel.leave_trigger_options(s59)
	assert(move59.size() == 1)
	PrintDuel.resolve(move59.values()[0])
	assert(cloud59.current_dp == base59+3 and cloud59.max_dp == base59+3)
	s59.deck[1] = [CardDatabase.get_card("M1-05")]
	TurnSteps.end_turn(s59)
	TurnSteps.pass_start(s59)
	assert(cloud59.current_dp == base59 and cloud59.max_dp == base59 and cloud59.temporary_dp_bonus == 0)

	var s60 := state()
	var cloud60 := unit(s60,"M1-60",0,ATK,0)
	var top_cloud := CardDatabase.get_card("M1-58")
	var next_cloud := CardDatabase.get_card("M1-59")
	var filler60 := CardDatabase.get_card("M1-04")
	s60.deck[0] = [top_cloud,next_cloud,filler60]
	assert(s60.move_unit(cloud60,DEF,0))
	var move60 := PrintDuel.leave_trigger_options(s60)
	assert(not str(move60.keys()).contains(top_cloud.card_name))
	move60 = PrintDuel.resolve(move60.values()[0])
	var take_cloud: Callable
	for label: String in move60:
		if EffectChain.public_label(label).contains(top_cloud.card_name): take_cloud = move60[label]
	assert(take_cloud.is_valid())
	var order60 := PrintDuel.resolve(take_cloud)
	assert(order60.size() == 4)
	while not order60.is_empty(): order60 = PrintDuel.resolve(order60.values()[0])
	assert(s60.hand[0].has(top_cloud) and s60.deck[0].size() == 2 and s60.deck[0].has(next_cloud) and s60.deck[0].has(filler60))
	var ai60 := state()
	var ai_cloud60 := unit(ai60,"M1-60",1,ATK,0)
	ai60.deck[1] = [top_cloud,next_cloud,filler60]
	assert(ai60.move_unit(ai_cloud60,DEF,0))
	PrintDuel.resolve_ai_leave_triggers(ai60,0)
	assert(ai60.pending_leave_triggers.is_empty() and ai60.hand[1].has(top_cloud) and ai60.deck[1].size() == 2)

	var s61 := state()
	var archer61 := unit(s61,"M1-61",0,ATK,0)
	var protected45 := unit(s61,"M1-45",1,ATK,0)
	assert(s61.move_unit(archer61,DEF,0))
	var hit61 := PrintDuel.leave_trigger_options(s61)
	var physical_hit: Callable
	for label: String in hit61:
		if label.contains(protected45.card_data.card_name): physical_hit = hit61[label]
	assert(physical_hit.is_valid())
	PrintDuel.resolve(physical_hit)
	# 800.6–7。卡牌效果造成的物理伤害可以被白杨防止，战斗伤害仍可正常击破。
	assert(protected45 in s61.boards[1].attack_slots and protected45.current_dp == protected45.max_dp)
	assert(DamageResolver.adjusted_amount(s61,protected45,3,archer61,true) == 3)
	protected45.effects_suppressed_this_turn = true
	assert(s61.move_unit(archer61,ATK,0))
	var again := PrintDuel.leave_trigger_options(s61)
	for label: String in again:
		if label.contains(protected45.card_data.card_name): PrintDuel.resolve(again[label])
	assert(protected45 not in s61.boards[1].attack_slots and s61.graveyard[1].has(protected45.card_data))
	var s26_physical := state()
	var captain26 := unit(s26_physical,"M1-26",0,ATK,0)
	var sacrifice26 := unit(s26_physical,"M1-03",0,DEF,0)
	var protected26 := unit(s26_physical,"M1-45",1,ATK,0)
	var options26 := PrintDuel.activation_options(s26_physical,captain26)
	var physical26: Callable
	for label: String in options26:
		if label.contains(sacrifice26.card_data.card_name) and label.contains(protected26.card_data.card_name): physical26 = options26[label]
	assert(physical26.is_valid())
	PrintDuel.resolve(physical26)
	assert(protected26.current_dp == protected26.card_data.defense_power and s26_physical.graveyard[0].has(sacrifice26.card_data))

	var s62 := state()
	var beast62 := unit(s62,"M1-62",0,ATK,0)
	var foe62 := unit(s62,"M1-02",1,ATK,0)
	var ally62 := unit(s62,"M1-16",0,DEF,0)
	assert(s62.move_unit(beast62,DEF,1))
	var move62 := PrintDuel.leave_trigger_options(s62)
	var return_foe: Callable
	for label: String in move62:
		if label.contains(foe62.card_data.card_name): return_foe = move62[label]
	var return_ally_options := PrintDuel.resolve(return_foe)
	assert(s62.hand[0].is_empty() and s62.hand[1].is_empty())
	var return_ally: Callable
	for label: String in return_ally_options:
		if label.contains(ally62.card_data.card_name): return_ally = return_ally_options[label]
	assert(return_ally.is_valid())
	PrintDuel.resolve(return_ally)
	assert(s62.hand[1].has(foe62.card_data) and s62.hand[0].has(ally62.card_data))
	var ai62 := state()
	var ai_beast62 := unit(ai62,"M1-62",1,ATK,0)
	var human_foe62 := unit(ai62,"M1-02",0,ATK,0)
	var ai_ally62 := unit(ai62,"M1-16",1,DEF,0)
	assert(ai62.move_unit(ai_beast62,DEF,1))
	PrintDuel.resolve_ai_leave_triggers(ai62,0)
	assert(ai62.pending_leave_triggers.is_empty() and ai62.hand[0].has(human_foe62.card_data) and ai62.hand[1].has(ai_ally62.card_data))

	var entry63 := state()
	var crane63 := unit(entry63,"M1-63",0,ATK,0)
	var martial63 := unit(entry63,"M1-16",0,DEF,0)
	entry63.hand[0] = [CardDatabase.get_card("M1-02")]
	var trigger63 := PrintDuel.entry_options(entry63,crane63)
	var follow63 := PrintDuel.resolve(trigger63.values()[0])
	while not follow63.is_empty(): follow63 = PrintDuel.resolve(follow63.values()[0])
	assert(entry63.hand[0].has(martial63.card_data))

	var shown63 := state()
	var mouse63 := unit(shown63,"M1-48",0,ATK,0)
	var martial_defense63 := unit(shown63,"M1-16",0,DEF,0)
	shown63.hand[0] = [CardDatabase.get_card("M1-63")]
	var show63 := PrintDuel.activation_options(shown63,mouse63)
	var advance_options := PrintDuel.resolve(show63.values()[0])
	assert(advance_options.size() == 1 and "M1-63" in advance_options.keys()[0])
	advance_options = PrintDuel.resolve(advance_options.values()[0])
	var grant_advance: Callable
	for label: String in advance_options:
		if label.contains(martial_defense63.card_data.card_name): grant_advance = advance_options[label]
	assert(grant_advance.is_valid())
	PrintDuel.resolve(grant_advance)
	shown63.active_player_id = 0
	shown63.current_turn = 2
	assert(martial_defense63.temporary_attack_from_defense)
	assert(ActionValidator.can_declare_attack(shown63,martial_defense63,Enums.TargetType.PLAYER,-1) == Enums.ActionResult.SUCCESS)

	var entry64 := state()
	var valkyrie64 := unit(entry64,"M1-64",0,ATK,0)
	var recovered64 := CardDatabase.get_card("M1-125")
	entry64.graveyard[0] = [recovered64]
	var recovery64 := PrintDuel.entry_options(entry64,valkyrie64)
	PrintDuel.resolve(recovery64.values()[0])
	assert(entry64.hand[0].has(recovered64) and entry64.graveyard[0].is_empty())
