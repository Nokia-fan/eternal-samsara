extends SceneTree

const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const Responses := preload("res://core/PrintResponse.gd")
const Shift := preload("res://core/PrintShift.gd")

func _init() -> void:
	run.call_deferred()

func make_state() -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.active_player_id = 0
	s.current_phase = Enums.Phase.ACTION
	return s

func add_unit(s: GameState, p: int, id: String, slot: int = 0, zone: Enums.ZoneType = ATK) -> UnitInstance:
	var u := UnitInstance.new(CardDatabase.get_card(id), p, slot, zone)
	assert(s.boards[p].place_unit(u, zone, slot))
	return u

func choose(options: Dictionary, contains: String) -> Variant:
	for label: String in options:
		if contains in label: return options[label]
	return null

func _press_first_button(root_node: Node, contains: String) -> bool:
	for child: Node in root_node.get_children():
		if child is Button and contains in child.text:
			child.emit_signal("pressed")
			return true
		if _press_first_button(child, contains):
			return true
	return false

func run() -> void:
	CardDatabase.initialize()

	# 1. Simultaneous banish of multiple S12-C03 / S12-C04 from hand triggers every copy;
	#    stale callbacks for the first copy cannot consume the second identical copy.
	var s1 := make_state()
	s1.mana_zone[0] = [Enums.Element.DARK, Enums.Element.DARK]
	var c03: CardData = CardDatabase.get_card("S12-C03")
	var c04: CardData = CardDatabase.get_card("S12-C04")
	s1.hand[0] = [c03, c03, c04]
	for i in 10: s1.deck[0].append(CardDatabase.get_card("M1-90"))
	assert(s1.move_card_to_removed(0, c03, "hand"))
	assert(s1.move_card_to_removed(0, c03, "hand"))
	assert(s1.move_card_to_removed(0, c04, "hand"))
	assert(s1.pending_leave_triggers.size() == 3, "all 3 banished hand cards must queue triggers")
	var first_opt: Callable = PrintDuel.leave_trigger_options(s1).values()[0]
	PrintDuel.resolve(first_opt)
	assert(s1.hand[0].size() == 2 and s1.pending_leave_triggers.size() == 2)
	# Re-invoking the stale callback for the first C03 must NOT consume the second C03!
	PrintDuel.resolve(first_opt)
	assert(s1.hand[0].size() == 2 and s1.pending_leave_triggers.size() == 2, "stale callback must not consume second identical banish trigger")
	PrintDuel.resolve(PrintDuel.leave_trigger_options(s1).values()[0])
	assert(s1.hand[0].size() == 4 and s1.pending_leave_triggers.size() == 1)
	PrintDuel.resolve(PrintDuel.leave_trigger_options(s1).values()[0])
	assert(s1.hand[0].size() == 5 and s1.pending_leave_triggers.is_empty(), "total drawn must be 2+2+1=5")

	# 2. S6-02 (dark 1 hand banish draw 2), S6-03 (any banish draw 1), S9-46 (water 2 banish return), G2-222 (light 2 discard return)
	var s2 := make_state()
	s2.mana_zone[0] = [Enums.Element.DARK, Enums.Element.WATER, Enums.Element.WATER, Enums.Element.LIGHT, Enums.Element.LIGHT]
	var s6_02: CardData = CardDatabase.get_card("S6-02")
	var s6_03: CardData = CardDatabase.get_card("S6-03")
	var s9_46: CardData = CardDatabase.get_card("S9-46")
	var g2_222: CardData = CardDatabase.get_card("G2-222")
	s2.hand[0] = [s6_02, s9_46, g2_222]
	s2.graveyard[0] = [s6_03]
	for i in 6: s2.deck[0].append(CardDatabase.get_card("M1-90"))
	assert(s2.move_card_to_removed(0, s6_02, "hand"))
	assert(s2.move_card_to_removed(0, s6_03, "graveyard"))
	assert(s2.move_card_to_removed(0, s9_46, "hand"))
	assert(s2.discard_card(0, g2_222, "hand"))
	assert(s2.pending_leave_triggers.size() == 4)
	PrintDuel.resolve(PrintDuel.leave_trigger_options(s2).values()[0]) # S6-02 draw 2
	PrintDuel.resolve(PrintDuel.leave_trigger_options(s2).values()[0]) # S6-03 draw 1
	PrintDuel.resolve(choose(PrintDuel.leave_trigger_options(s2), "移回手牌")) # S9-46 return
	PrintDuel.resolve(choose(PrintDuel.leave_trigger_options(s2), "移回手牌")) # G2-222 return
	assert(s2.pending_leave_triggers.is_empty())
	assert(s9_46 in s2.hand[0] and g2_222 in s2.hand[0] and s2.hand[0].size() == 5)

	# 3. Multiple M9-64 copies in graveyard all recover when a Diabilu enters
	var s3 := make_state()
	s3.mana_zone[0] = [Enums.Element.DARK, Enums.Element.DARK]
	var m9_64: CardData = CardDatabase.get_card("M9-64")
	s3.graveyard[0] = [m9_64, m9_64]
	var c02_unit := add_unit(s3, 0, "S12-C02")
	var entry_opts := PrintDuel.entry_options(s3, c02_unit)
	assert(not entry_opts.is_empty())
	var follow := PrintDuel.resolve(entry_opts.values()[0])
	assert(s3.hand[0].count(m9_64) == 1 and s3.graveyard[0].count(m9_64) == 1)
	assert(not follow.is_empty(), "second M9-64 in graveyard must be offered")
	follow = PrintDuel.resolve(choose(follow, "从墓地回手"))
	assert(s3.hand[0].count(m9_64) == 2 and s3.graveyard[0].is_empty() and follow.is_empty())

	# 4. S12-C01 with multiple copied abilities can chain distinct copied abilities,
	#    cannot chain the same copied ability twice, and both banished cards draw!
	var s4 := make_state()
	s4.mana_zone[0] = [Enums.Element.DARK, Enums.Element.DARK, Enums.Element.NEUTRAL]
	var c01_u := add_unit(s4, 0, "S12-C01")
	c01_u.s12_copied_effects = ["S12-C02", "S12-C07"]
	var foe_u := add_unit(s4, 1, "M1-07")
	s4.hand[0] = [c03, c04]
	for i in 8: s4.deck[0].append(CardDatabase.get_card("M1-90"))
	var c01_opts := PrintDuel.activation_options(s4, c01_u)
	var c02_label := ""
	for k: String in c01_opts:
		if c03.card_name in k and "检视顶" in k:
			c02_label = k
			break
	assert(not c02_label.is_empty())
	assert(s4.queue_chain_effect(0, c01_u.card_data, "field", c02_label, c01_opts[c02_label], false, c01_u))
	assert(not s4.pass_response_priority(1)) # P1 passes back to P0
	var resp4 := Responses.activated_effect_options(s4, 0)
	assert(resp4.size() == 1, "S12-C01 must still appear in response options for its other copied abilities")
	var rem_opts: Dictionary = resp4[0].options
	var has_c02 := false
	var c07_label := ""
	for k: String in rem_opts:
		if "检视顶" in k: has_c02 = true
		if c04.card_name in k and "暗伤5" in k and foe_u.card_data.card_name in k: c07_label = k
	assert(not has_c02, "already-queued C02 ability must not be offered again in the same chain")
	assert(not c07_label.is_empty(), "distinct copied C07 ability must be chainable on S12-C01")
	assert(s4.queue_chain_effect(0, c01_u.card_data, "field", c07_label, rem_opts[c07_label], true, c01_u))
	assert(not s4.pass_response_priority(1))
	assert(s4.pass_response_priority(0))
	while not s4.effect_chain.items.is_empty():
		var item := s4.pop_chain_effect()
		PrintDuel.resolve(item.effect)
		while not s4.pending_leave_triggers.is_empty():
			PrintDuel.resolve(PrintDuel.leave_trigger_options(s4).values()[0])
	s4.finish_chain_resolution()
	assert(s4.hand[0].size() == 3, "C03 (+2) and C04 (+1) banished in same chain must both draw")

	# 5. Two copies of the same continuous magic (M8-100) on field can BOTH activate in the same chain!
	var s5 := make_state()
	var rune_card: CardData = CardDatabase.get_card("M8-100")
	var hand_rune: CardData = CardDatabase.get_card("S11-C02")
	assert(s5.boards[0].place_magic(rune_card, 0))
	assert(s5.boards[0].place_magic(rune_card, 1))
	s5.hand[0] = [hand_rune, hand_rune]
	for i in 4: s5.deck[0].append(CardDatabase.get_card("M1-90"))
	var m0_opts := PrintDuel.EffectRuntime.magic_activation_options(s5, 0, 0, rune_card)
	assert(not m0_opts.is_empty())
	assert(s5.queue_chain_effect(0, rune_card, "magic", m0_opts.keys()[0], m0_opts.values()[0], false, null, 0))
	assert(not s5.pass_response_priority(1))
	var resp5 := Responses.activated_effect_options(s5, 0)
	var found_slot1 := false
	for entry: Dictionary in resp5:
		if entry.source == "magic" and int(entry.get("slot", -1)) == 1:
			found_slot1 = true
			assert(s5.queue_chain_effect(0, rune_card, "magic", entry.options.keys()[0], entry.options.values()[0], true, null, 1))
	assert(found_slot1, "second copy of same continuous magic in slot 1 must not be blocked by slot 0 in chain")

	# 6. Two copies of the same non-round-unique unit on field can BOTH activate in the same chain!
	var s6 := make_state()
	var u1 := add_unit(s6, 0, "M1-79", 0)
	var u2 := add_unit(s6, 0, "M1-79", 1)
	var u1_opts := PrintDuel.activation_options(s6, u1)
	assert(s6.queue_chain_effect(0, u1.card_data, "field", u1_opts.keys()[0], u1_opts.values()[0], false, u1))
	assert(not s6.pass_response_priority(1))
	var resp6 := Responses.activated_effect_options(s6, 0)
	var found_u2 := false
	for entry: Dictionary in resp6:
		if entry.get("source_unit") == u2:
			found_u2 = true
			assert(s6.queue_chain_effect(0, u2.card_data, "field", entry.options.keys()[0], entry.options.values()[0], true, u2))
	assert(found_u2, "second copy of same non-unique unit must be able to chain")

	# 7. Two copies of a non-round-unique instant spell in hand can BOTH be played in the same chain!
	var s7 := make_state()
	s7.mana_zone[0] = [Enums.Element.FIRE, Enums.Element.FIRE]
	var fire: CardData = CardDatabase.get_card("G1-10")
	s7.hand[0] = [fire, fire]
	var opts7a := Responses.options(s7, 0, true)
	assert(opts7a.has(fire))
	var act7a: Dictionary = opts7a[fire]
	assert(s7.queue_chain_effect(0, fire, "hand", act7a.keys()[0], act7a.values()[0], false))
	assert(not s7.pass_response_priority(1))
	var opts7b := Responses.options(s7, 0, false)
	assert(opts7b.has(fire), "second copy of non-round-unique instant spell must be playable in same chain")

	# 8. S6-04 shift is exempt from once-per-turn shift limit
	var s8 := make_state()
	s8.mana_zone[0] = [Enums.Element.DARK, Enums.Element.DARK, Enums.Element.DARK, Enums.Element.NEUTRAL, Enums.Element.NEUTRAL]
	s8.record_shift(0)
	assert(s8.shift_used(0))
	var base_d := add_unit(s8, 0, "S12-C02")
	var s6_04: CardData = CardDatabase.get_card("S6-04")
	s8.hand[0] = [s6_04]
	var shift_opts := Shift.choices(s8, 0, s6_04)
	assert(not shift_opts.is_empty(), "S6-04 must be able to shift even after shift_used")

	# 8b. Designer 3-card combo: M3-96 (Link 1) -> S9-111 (Link 2) -> M3-96 (Link 3)
	#     LIFO: Link 3 (0 hand -> draw 2) -> Link 2 (2 hand -> discard 2, search 1) -> Link 1 (1 hand -> draw 2 -> 3 hand)
	var s8b := make_state()
	s8b.mana_zone[0] = [Enums.Element.LIGHT, Enums.Element.LIGHT, Enums.Element.DARK, Enums.Element.DARK]
	var m3: CardData = CardDatabase.get_card("M3-96")
	var s9: CardData = CardDatabase.get_card("S9-111")
	var target_search: CardData = CardDatabase.get_card("S12-C01")
	s8b.hand[0] = [m3, s9, m3]
	s8b.deck[0] = [CardDatabase.get_card("M1-90"), CardDatabase.get_card("M1-91"), CardDatabase.get_card("M1-92"), CardDatabase.get_card("M1-94"), target_search]
	var o1 := Responses.options(s8b, 0, true)
	assert(o1.has(m3))
	assert(s8b.queue_chain_effect(0, m3, "hand", o1[m3].keys()[0], o1[m3].values()[0], false))
	assert(not s8b.pass_response_priority(1))
	var o2 := Responses.options(s8b, 0, false)
	assert(o2.has(s9), "S9-111 must be chainable at declaration even with only 1 other card in hand")
	assert(s8b.queue_chain_effect(0, s9, "hand", o2[s9].keys()[0], o2[s9].values()[0], true))
	assert(not s8b.pass_response_priority(1))
	var o3 := Responses.options(s8b, 0, false)
	assert(o3.has(m3), "second M3-96 must be chainable as Link 3")
	assert(s8b.queue_chain_effect(0, m3, "hand", o3[m3].keys()[0], o3[m3].values()[0], true))
	assert(s8b.hand[0].is_empty())
	assert(not s8b.pass_response_priority(1))
	assert(s8b.pass_response_priority(0))
	# Resolve Link 3 (M3-96): 0 hand -> draw 2
	var l3 := s8b.pop_chain_effect()
	assert(PrintDuel.resolve(l3.effect).is_empty())
	assert(s8b.hand[0].size() == 2, "Link 3 M3-96 must draw 2 at 0 hand")
	# Resolve Link 2 (S9-111): 2 hand -> discard 2, search 1
	var l2 := s8b.pop_chain_effect()
	var search_opts := PrintDuel.resolve(l2.effect)
	assert(s8b.hand[0].is_empty() and not search_opts.is_empty(), "Link 2 S9-111 must discard 2 and offer deck search")
	assert(PrintDuel.resolve(choose(search_opts, target_search.card_name)).is_empty())
	assert(s8b.hand[0] == [target_search], "Link 2 S9-111 must add chosen card to hand")
	# Resolve Link 1 (M3-96): 1 hand -> draw 2 -> 3 cards in hand
	var l1 := s8b.pop_chain_effect()
	assert(PrintDuel.resolve(l1.effect).is_empty())
	s8b.finish_chain_resolution()
	assert(s8b.hand[0].size() == 3 and target_search in s8b.hand[0], "Link 1 M3-96 must draw 2 at 1 hand -> 3 total")

	# 9. DuelArena UI: 3 simultaneous banished S12 cards resolve cleanly with preserved EffectPicker name
	var scene: PackedScene = load("res://scenes/DuelArena.tscn")
	var arena := scene.instantiate()
	root.add_child(arena)
	await process_frame
	await process_frame
	var ui_s: GameState = arena.game_state
	ui_s.print_mode = true
	ui_s.active_player_id = 0
	ui_s.current_phase = Enums.Phase.ACTION
	ui_s.opening_player_id = -1
	ui_s.mana_zone[0] = [Enums.Element.DARK, Enums.Element.DARK]
	ui_s.hand[0] = [c03, c03, c04]
	ui_s.deck[0] = []
	for i in 10: ui_s.deck[0].append(CardDatabase.get_card("M1-90"))
	assert(ui_s.move_card_to_removed(0, c03, "hand"))
	assert(ui_s.move_card_to_removed(0, c03, "hand"))
	assert(ui_s.move_card_to_removed(0, c04, "hand"))
	arena._resolve_leave_trigger_window()
	for step in 3:
		await process_frame
		await process_frame
		var ov := arena.get_node_or_null("EffectPicker")
		assert(ov != null, "EffectPicker must mount cleanly for trigger %d" % (step + 1))
		assert(_press_first_button(ov, "规则触发"))
	await process_frame
	await process_frame
	assert(ui_s.pending_leave_triggers.is_empty() and ui_s.hand[0].size() == 5, "DuelArena must draw all 5 cards across 3 banish triggers")

	# 只测试第二张牌能否响应的局面未弹栈，释放尚指向局面的命令。
	for trial: GameState in [s5,s6,s7]:
		trial.finish_chain_resolution()

	print("PASS multi_trigger_and_copies: S12/S6 banish draws, M9-64 multi-recover, multi-ability & same-name chains, S6-04 shift, DuelArena UI")
	quit()
