extends SceneTree

const Runtime := preload("res://core/CardEffectRuntime.gd")
const Spells := preload("res://core/PrintSpells.gd")
const Damage := preload("res://core/DamageResolver.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE

func _init() -> void:
	run.call_deferred()

func run() -> void:
	seed(2029)
	CardDatabase.initialize()

	# 1. G2-212 / M2-95 神键—铳: MUST attach as CONTINUOUS_SPELL enchant (+1/+1), NOT go straight to grave & deal 2!
	for cid in ["G2-212", "M2-95"]:
		var card := CardDatabase.get_card(cid)
		assert(card != null, "missing %s" % cid)
		assert(card.is_enchant, "%s must be is_enchant" % cid)
		assert(card.card_type == Enums.CardType.CONTINUOUS_SPELL, "%s must be CONTINUOUS_SPELL, got %d" % [cid, card.card_type])
		assert(PrintDuel.has_menu(card), "%s must have play menu" % cid)
		var s := GameState.new()
		s.print_mode = true
		s.current_phase = Enums.Phase.ACTION
		s.mana_zone[0] = [Enums.Element.LIGHT, Enums.Element.LIGHT, Enums.Element.NEUTRAL]
		var host_card: CardData = null
		for c: CardData in CardDatabase.get_all_cards():
			if c.card_type == Enums.CardType.BATTLE_SPIRIT and "神眷" in c.subtypes and c.defense_power >= 3:
				host_card = c
				break
		assert(host_card != null, "need a 神眷 spirit")
		var host := UnitInstance.new(host_card, 0, 0, ATK)
		var base_ap := host.current_ap
		var base_dp := host.current_dp
		s.boards[0].place_unit(host, ATK, 0)
		var enemy := UnitInstance.new(CardDatabase.get_card("G1-07"), 1, 0, ATK)
		var enemy_dp := enemy.current_dp
		s.boards[1].place_unit(enemy, ATK, 0)
		s.hand[0] = [card]
		var opts := PrintDuel.player_choices(s, 0, card, null)
		assert(not opts.is_empty(), "%s must expose enchant target for 神眷" % cid)
		PrintDuel.resolve(opts.values()[0])
		assert(s.boards[0].magic_slots[0] == null, "%s 不占魔法位（405.2）" % cid)
		assert(host.attached_enchantments.size()==1 and host.attached_enchantments[0].card==card)
		assert(s.graveyard[0].is_empty(), "%s must NOT go straight to grave on cast" % cid)
		assert(host.current_ap == base_ap + 1 and host.current_dp == base_dp + 1, "%s must buff +1/+1" % cid)
		assert(enemy.current_dp == enemy_dp, "%s must NOT deal damage on cast" % cid)
		# Now destroy host -> enchant goes to grave, stats revert, ON_LEAVE trigger queued!
		s.leave_field(host, s.graveyard[0])
		assert(s.boards[0].magic_slots[0] == null and s.graveyard[0].has(card), "%s must go to grave when host leaves" % cid)
		assert(host.current_ap == base_ap and host.current_dp == base_dp, "%s buff must revert on detach" % cid)
		var leave_opts := PrintDuel.leave_trigger_options(s)
		assert(leave_opts.size() >= 2, "%s must queue ON_LEAVE damage trigger" % cid)
		var chosen := false
		for key: String in leave_opts:
			if "对方攻1" in key:
				PrintDuel.resolve(leave_opts[key])
				chosen = true
				break
		assert(chosen)
		assert(enemy.current_dp < enemy_dp or s.graveyard[1].has(enemy.card_data), "%s ON_LEAVE must deal 2 damage" % cid)
	print("  OK G2-212 / M2-95 神键—铳 attach +1/+1 + detach ON_LEAVE damage")

	# 2. G1-79 愤怒的爪痕: continuous enchant with field ACTIVATE
	var g1_79 := CardDatabase.get_card("G1-79")
	assert(g1_79 != null and g1_79.is_enchant and g1_79.card_type == Enums.CardType.CONTINUOUS_SPELL)
	var s79 := GameState.new()
	s79.print_mode = true
	s79.current_phase = Enums.Phase.ACTION
	var wolf := UnitInstance.new(CardDatabase.get_card("G1-63"),0,0,ATK)
	var victim := UnitInstance.new(CardDatabase.get_card("G1-11"),1,0,ATK)
	s79.boards[0].place_unit(wolf,ATK,0)
	s79.boards[1].place_unit(victim,ATK,0)
	s79.mana_zone[0] = [Enums.Element.DARK,Enums.Element.DARK,Enums.Element.NEUTRAL]
	s79.hand[0] = [g1_79]
	var casts := PrintDuel.player_choices(s79,0,g1_79,null)
	assert(casts.size() == 1)
	PrintDuel.resolve(casts.values()[0])
	assert(wolf.attached_enchantments.size() == 1 and not s79.boards[0].magic_slots.has(g1_79))
	var m_acts := PrintDuel.zone_activation_options(s79,0,g1_79,"field")
	assert(m_acts.size() == 2 and m_acts.keys() == PrintDuel.activation_options(s79,wolf).keys())
	var old_dp := victim.current_dp
	PrintDuel.resolve(m_acts.values()[0])
	assert(victim.current_dp == old_dp-2 and PrintDuel.zone_activation_options(s79,0,g1_79,"field").is_empty())
	print("  OK G1-79 legal attachment, two targets, actual damage and activation limit")

	# 3. 503.4.c: own defense zone occupied + opp defense zone empty -> cannot attack opp ATTACK_ZONE
	var s503 := GameState.new()
	s503.print_mode = true
	var adv_card := CardDatabase.get_card("G1-01").duplicate() as CardData
	adv_card.has_advance = true
	var atk_u := UnitInstance.new(adv_card, 0, 0, DEF)
	var opp_atk := UnitInstance.new(CardDatabase.get_card("G1-07"), 1, 0, ATK)
	s503.boards[0].place_unit(atk_u, DEF, 0)
	s503.boards[1].place_unit(opp_atk, ATK, 0)
	s503.current_turn = 2
	assert(ActionValidator.can_declare_attack(s503, atk_u, Enums.TargetType.ATTACK_ZONE, 0) == Enums.ActionResult.FAIL_GUARD_BLOCKED)
	assert(ActionValidator.can_declare_attack(s503, atk_u, Enums.TargetType.PLAYER, -1) == Enums.ActionResult.SUCCESS)
	print("  OK 503.4.c attack lock when own defense zone occupied")

	# 4. 905.2: defender with 先攻 must NOT nullify attacker damage
	var s905 := GameState.new()
	s905.print_mode = true
	var att_c := CardData.new("T-ATT", "攻", Enums.CardType.BATTLE_SPIRIT, Enums.Element.FIRE, 1, 2, 2)
	var def_c := CardData.new("T-DEF", "防", Enums.CardType.BATTLE_SPIRIT, Enums.Element.WATER, 1, 5, 2)
	def_c.first_strike = true
	var ua := UnitInstance.new(att_c, 0, 0, ATK)
	var ud := UnitInstance.new(def_c, 1, 0, DEF)
	s905.boards[0].place_unit(ua, ATK, 0)
	s905.boards[1].place_unit(ud, DEF, 0)
	s905.current_turn = 2
	var fc := CombatResolver.preview_attack(s905, ua, Enums.TargetType.DEFENSE_ZONE, 0)
	assert(fc.defender_destroyed and fc.attacker_destroyed, "905.2 defender first strike must NOT cancel attacker damage")
	print("  OK 905.2 先攻 only applies when attacking")

	# 5. 906.1: 防守 intercept max once per turn per unit
	var s906 := GameState.new()
	s906.print_mode = true
	var guard_c := CardData.new("T-GRD", "护", Enums.CardType.BATTLE_SPIRIT, Enums.Element.EARTH, 1, 1, 10)
	guard_c.has_defense = true
	var g := UnitInstance.new(guard_c, 1, 0, DEF)
	var g2 := UnitInstance.new(CardData.new("T-GRD2", "靶", Enums.CardType.BATTLE_SPIRIT, Enums.Element.EARTH, 1, 1, 10), 1, 1, DEF)
	var atk1 := UnitInstance.new(CardData.new("T-A1", "A1", Enums.CardType.BATTLE_SPIRIT, Enums.Element.FIRE, 1, 2, 5), 0, 0, ATK)
	s906.boards[0].place_unit(atk1, ATK, 0)
	s906.boards[1].place_unit(g, DEF, 0)
	s906.boards[1].place_unit(g2, DEF, 1)
	s906.current_turn = 2
	assert(CombatResolver.defense_candidates(s906, atk1, Enums.TargetType.DEFENSE_ZONE, 1).has(g))
	CombatResolver.resolve_combat(s906, atk1, Enums.TargetType.DEFENSE_ZONE, 1)
	assert(g.has_defended_this_turn)
	assert(not CombatResolver.defense_candidates(s906, atk1, Enums.TargetType.DEFENSE_ZONE, 1).has(g))
	print("  OK 906.1 防守 intercept limited to once per turn")

	# 6. 916.2: 再生(X) triggers on non-lethal effect/spell damage
	var s916 := GameState.new()
	s916.print_mode = true
	var reg_c := CardData.new("T-REG", "再", Enums.CardType.BATTLE_SPIRIT, Enums.Element.EARTH, 1, 1, 5)
	reg_c.regeneration_value = 2
	var ru := UnitInstance.new(reg_c, 0, 0, ATK)
	s916.boards[0].place_unit(ru, ATK, 0)
	Damage.deal(s916, ru, 3)
	assert(ru.current_dp == 4, "916.2 regen(2) after 3 dmg on 5 dp -> 4, got %d" % ru.current_dp)
	print("  OK 916.2 再生 triggers on effect damage")

	# 7. 914.2: 虔诚 blocks Runtime BUFF_*
	var s914 := GameState.new()
	s914.print_mode = true
	var dev_c := CardData.new("T-DEV", "虔", Enums.CardType.BATTLE_SPIRIT, Enums.Element.LIGHT, 1, 3, 3)
	dev_c.is_devout = true
	var du := UnitInstance.new(dev_c, 0, 0, ATK)
	s914.boards[0].place_unit(du, ATK, 0)
	Runtime._apply_ops(s914, 0, du, dev_c, [{"op": "BUFF_SELF", "ap": 2, "dp": 2}])
	assert(du.current_ap == 3 and du.current_dp == 3, "914.2 devout must ignore BUFF_SELF")
	print("  OK 914.2 虔诚 blocks runtime stat buffs")

	# 8. 909.1: 回合唯一 blocks second deploy in same turn
	var s909 := GameState.new()
	s909.print_mode = true
	s909.current_phase = Enums.Phase.ACTION
	s909.mana_zone[0] = [Enums.Element.FIRE, Enums.Element.FIRE]
	var ruc := CardData.new("T-RU", "唯", Enums.CardType.BATTLE_SPIRIT, Enums.Element.FIRE, 1, 2, 2)
	ruc.is_round_unique = true
	ruc.has_flash = true
	s909.hand[0] = [ruc, ruc]
	assert(PrintDuel.deploy(s909, 0, ruc, ATK, 0))
	assert(ActionValidator.can_play_card(s909, 0, ruc, ATK, 1) == Enums.ActionResult.FAIL_UNIQUE_RESTRICTION)
	print("  OK 909.1 回合唯一 blocks second use")

	# 9. 206.5.f: PrintSpells._quake banishes destroyed formation
	var s206 := GameState.new()
	s206.print_mode = true
	var fm := CardData.new("T-FM", "阵", Enums.CardType.FORMATION, Enums.Element.NEUTRAL, 0, 0, 0)
	s206.boards[1].formation_slot = fm
	Spells._quake(s206, 0)
	assert(s206.boards[1].formation_slot == null and s206.removed[1].has(fm) and s206.graveyard[1].is_empty())
	print("  OK 206.5.f destroyed formation banished")

	print("PASS test_enchant_and_p0")
	quit()
