extends SceneTree

const Responses = preload("res://core/PrintResponse.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE

func _init() -> void:
	run.call_deferred()

func card(id: String) -> CardData:
	var c := CardDatabase.get_card(id)
	assert(c != null,id)
	return c

func state() -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	return s

func resolve_chain(s: GameState) -> Dictionary:
	assert(not s.pass_response_priority(s.response_player))
	assert(s.pass_response_priority(s.response_player))
	var follow := PrintDuel.resolve(s.pop_chain_effect().effect)
	assert(s.effect_chain.items.is_empty())
	s.finish_chain_resolution()
	return follow

func run() -> void:
	seed(1504)
	CardDatabase.initialize()
	test_opening()
	test_extra()
	test_zhu_ran()
	test_physical()
	test_chain()
	test_targets()
	test_serial_targets()
	test_xun_yu()
	test_search()
	test_labors()
	test_stone_movement()
	test_swap()
	test_equipment()
	test_granted_effects()
	test_riders_and_stone_bonuses()
	test_variant_stone_text()
	test_legacy_placement()
	test_legacy_targets()
	test_battle_stones()
	test_immediate_rules()
	test_map_placements()
	test_catalog()
	print("PASS opening, mulligan, extra deck, stone triggers and activation in response windows")
	quit()

func test_opening() -> void:
	var ids: Array = DeckManager.get_preset_decks()["M1 · 赤炎"].main
	for mode: String in DuelRules.MODES:
		var s := state()
		s.rules = DuelRules.new(mode)
		PrintDuel.start(s,ids)
		var size := 7 if mode == DuelRules.CLASSIC else 5
		assert(s.opening_hand_size == size and s.hand[0].size() == size and s.hand[1].size() == size)
		assert(s.can_mulligan(0) and not s.can_mulligan(1))
		var rival := s.hand[1].duplicate()
		assert(s.mulligan(0) and not s.mulligan(0))
		assert(s.hand[0].size() == size and s.deck[0].size() == ids.size()-size and rival == s.hand[1])
		for id: String in ids:
			assert(s.deck[0].count(card(id)) + s.hand[0].count(card(id)) == ids.count(id))
		assert(s.can_mulligan(1) and s.mulligan(1) and not s.can_mulligan(1))
		assert(s.hand[1].size() == size)
		s.deal_opening_hands(7)
		assert(s.hand[0].size() == size and not s.can_mulligan(0))
		assert(s.hand[0].size() == size and s.has_priority(0))
		TurnSteps.pass_start(s)
		assert(s.hand[0].size() == size + int(mode == DuelRules.MODERN))
		TurnSteps.end_turn(s)
		TurnSteps.pass_start(s)
		assert(s.hand[1].size() == size+1 and not s.can_mulligan(1))
	var kept := state()
	PrintDuel.start(kept,ids)
	kept.keep_opening_hand(0)
	assert(not kept.mulligan(0) and kept.can_mulligan(1))
	var acted := state()
	PrintDuel.start(acted,ids)
	assert(not acted.place_card_as_mana(0,acted.hand[0][0]) and acted.can_mulligan())
	acted.keep_opening_hand(0)
	acted.keep_opening_hand(1)
	TurnSteps.pass_start(acted)
	assert(acted.place_card_as_mana(0,acted.hand[0][0]) and not acted.can_mulligan())
	var pending := state()
	PrintDuel.start(pending,ids)
	assert(not pending.queue_chain_effect(0,pending.hand[0][0],"hand","行动",func() -> void: pass))
	assert(pending.can_mulligan())
	pending.keep_opening_hand(0)
	pending.keep_opening_hand(1)
	TurnSteps.pass_start(pending)
	var stone: CardData = pending.hand[0][0]
	assert(pending.queue_chain_effect(0,stone,"hand_stone","充能",pending.mana_placement(0,stone)))
	assert(not pending.can_mulligan())
	resolve_chain(pending)
	assert(not pending.can_mulligan())
	print("PASS classic, modern and practice opening rules and once-only redraw")

func test_extra() -> void:
	var ids: Array = DeckManager.get_preset_decks()["M1 · 赤炎"].main
	var extra: Array[String] = []
	for i in 25: extra.append("MS-WATER")
	assert(DeckManager.validate_deck(ids,extra).is_legal)
	extra.append("MS-FIRE")
	assert(not DeckManager.validate_deck(ids,extra).is_legal)
	var s := state()
	s.rules = DuelRules.new(DuelRules.CLASSIC)
	var stone := card("MS-WATER")
	var fire := card("MS-FIRE")
	s.hand[0] = [card("M1-07")]
	s.extra_deck[0] = [stone,fire]
	assert(not s.place_extra_mana_stone(0,stone) and not s.place_mana(0,Enums.Element.FIRE))
	s.rules = DuelRules.new(DuelRules.MODERN)
	assert(s.begin_priority_window(0))
	assert(not s.can_use_extra_stone(0) and not s.place_card_as_mana(0,s.hand[0][0]))
	s.finish_chain_resolution()
	var command := s.mana_placement(0,stone,true)
	assert(command.is_valid() and s.queue_chain_effect(0,stone,"extra_stone","额外放石",command))
	assert(s.extra_deck[0].size() == 2 and s.stones[0].is_empty())
	resolve_chain(s)
	assert(s.extra_deck[0] == [fire] and s.stones[0] == [stone] and s.mana_zone[0] == [1])
	assert(not s.place_card_as_mana(0,s.hand[0][0]) and not s.place_extra_mana_stone(0,fire))
	var ai := state()
	ai.active_player_id = 1
	ai.rules = DuelRules.new(DuelRules.MODERN)
	ai.extra_deck[1] = [stone,fire]
	ai.hand[1] = [card("M1-01")]
	var logs: Array[String] = []
	PrintDuel.prepare(ai,1,logs)
	assert(ai.stones[1] == [fire] and ai.extra_deck[1] == [stone] and ai.hand[1].size() == 1)
	print("PASS 25-card limit, physical extra stones, shared turn cap, AI colors")

func test_zhu_ran() -> void:
	var s := state()
	var zhu := card("P1-103")
	var valid := card("P1-21")
	var outside := card("P1-20")
	s.hand[0] = [zhu]
	# 水三国非武将、异色武将、载具、第八张合格、第九张越界。
	s.deck[0] = [card("P1-34"),card("P1-35"),card("P3-S29"),card("P1-31"),card("M1-07"),card("P3-S08"),card("P1-32"),valid,outside]
	var action := s.mana_placement(0,zhu)
	assert(s.queue_chain_effect(0,zhu,"hand_stone","手牌充能",action))
	assert(s.pending_leave_triggers.is_empty() and s.hand[0].is_empty() and s.stones[0].is_empty())
	resolve_chain(s)
	assert(s.pending_leave_triggers.size() == 1 and s.stones[0] == [zhu])
	var choices := CardEffectRuntime.stone_enter_options(s,0,zhu)
	assert(choices.size() == 2 and choices.has("不发动 · 灵石进场"))
	var pick := PrintDuel.resolve(choices.values()[0])
	assert(pick.size() == 1 and valid.card_name in str(pick.keys()[0]))
	assert(PrintDuel.resolve(choices.values()[0]).is_empty())
	PrintDuel.resolve(pick.values()[0])
	PrintDuel.resolve(pick.values()[0])
	assert(s.hand[0] == [valid] and outside in s.deck[0] and s.deck[0].size() == 8)
	assert(PrintDuel.stone_options(s,0,0).is_empty() and CardEffectRuntime.stone_enter_options(s,0,zhu).is_empty())
	var decline := state()
	decline.deck[0] = [valid,outside]
	decline.add_stone(0,zhu)
	PrintDuel.resolve(PrintDuel.leave_trigger_options(decline)["不发动 · 灵石进场"])
	assert(decline.hand[0].is_empty() and decline.deck[0] == [valid,outside] and decline.pending_leave_triggers.is_empty())
	decline.add_stone(0,card("M8-74"))
	assert(decline.pending_leave_triggers.is_empty(),"使用进场与效果放置不同")
	decline.add_stone(0,card("M11-24"))
	assert(PrintDuel.leave_trigger_options(decline).size() == 1)
	PrintDuel.resolve(PrintDuel.leave_trigger_options(decline).values()[0])
	assert(decline.hand[0] == [valid])
	var ai := state()
	ai.deck[1] = [card("P1-34"),valid]
	ai.add_stone(1,zhu,true)
	PrintDuel.resolve_ai_leave_triggers(ai)
	assert(ai.hand[1] == [valid] and ai.pending_leave_triggers.is_empty())
	print("PASS 朱然 top 8, two traits, matching element and type, decline and AI")

func test_physical() -> void:
	var s := state()
	s.rules = DuelRules.new(DuelRules.PRACTICE)
	assert(s.place_mana(0,Enums.Element.WATER))
	s.has_placed_mana_this_turn = false
	var jump := card("M1-41")
	s.add_stone(0,card("MS-DARK"))
	s.add_stone(0,jump)
	s.add_stone(0,jump)
	s.graveyard[0] = [jump,jump]
	assert(s.mana_zone[0] == [5,3,3,1])
	assert(PrintDuel.zone_activation_options(s,0,jump,"mana",0).is_empty())
	assert(PrintDuel.zone_activation_options(s,0,jump,"mana",2).is_empty())
	var enemy := put(s,"M1-07",1,ATK)
	var chosen := PrintDuel.zone_activation_options(s,0,jump,"mana",2)
	assert(chosen.size() == 6 and PrintDuel.zone_activation_options(s,0,jump,"mana").size() == 12)
	var hits := PrintDuel.resolve(chosen.values()[0])
	assert(hits.size()==1 and s.used.is_empty() and s.stones[0].size()==3)
	var other := s.stone_id(0,1)
	var serial := s.stone_id(0,2)
	assert(s.queue_chain_effect(0,jump,"mana","起动灵石",hits.values()[0]))
	assert(s.stones[0].size() == 3 and s.boards[0].attack_slots[0] == null)
	s.graveyard[0].append(s.take_stone(0,0))
	var after := resolve_chain(s)
	assert(after.is_empty() and enemy.is_destroyed() and s.boards[0].attack_slots[0].card_data == jump)
	assert(s.stone_index(0,serial) == -1 and s.stone_index(0,other) == 0)
	assert(s.mana_zone[0] == [3,1] and s.free_mana_count == [1,0] and not s.spirit_used(0))
	assert(PrintDuel.resolve(chosen.values()[0]).is_empty() and s.stones[0].size() == 1)
	var stale := PrintDuel.stone_options(s,0,0)
	s.take_stone(0,0)
	s.add_stone(0,jump)
	assert(PrintDuel.resolve(stale.values()[0]).is_empty() and s.stones[0] == [jump])
	print("PASS exact mana instance, shifted slot, stale action and mixed free mana")

func test_chain() -> void:
	var s := state()
	s.active_player_id = 1
	var sun := card("P1-26")
	var boat := card("P1-31")
	s.add_stone(0,sun)
	s.add_stone(0,sun)
	s.graveyard[0] = [boat,boat]
	s.deck[0] = [card("M1-07")]
	assert(PrintDuel.stone_options(s,0,0).is_empty())
	assert(s.begin_priority_window(0))
	var available := Responses.activated_effect_options(s,0)
	assert(available.size() == 2 and available[0].source == "mana")
	var cmd: Callable = available[0].options.values()[0]
	assert(s.queue_chain_effect(0,sun,"mana","孙权",cmd,true))
	assert(not s.pass_response_priority(1))
	assert(PrintDuel.stone_options(s,0,0).is_empty() and not PrintDuel.stone_options(s,0,1).is_empty())
	assert(not s.queue_chain_effect(0,sun,"mana","孙权",cmd,true))
	s.graveyard[0].append(s.take_stone(0,0))
	assert(s.pass_response_priority(0))
	PrintDuel.resolve(s.pop_chain_effect().effect)
	s.finish_chain_resolution()
	assert(s.hand[0] == [card("M1-07")] and s.deck[0] == [boat],"independent effect survives source leaving")
	assert(s.begin_priority_window(0))
	var second := PrintDuel.stone_options(s,0,0)
	assert(second.size() == 1)
	assert(s.queue_chain_effect(0,sun,"mana","孙权",second.values()[0],true))
	s.graveyard[0].erase(boat)
	resolve_chain(s)
	assert(s.begin_priority_window(0))
	s.graveyard[0].append(boat)
	assert(PrintDuel.stone_options(s,0,0).is_empty(),"lost target still consumes use")
	s.finish_chain_resolution()
	s.deck[0].append(boat)
	TurnSteps.end_turn(s)
	TurnSteps.pass_start(s)
	assert(not PrintDuel.stone_options(s,0,0).is_empty())
	print("PASS response priority, action count at declaration and loss of target/source")

func test_targets() -> void:
	var s := state()
	var thunder := card("M4-73")
	var target := UnitInstance.new(card("M1-07"),1,0,ATK)
	s.boards[1].place_unit(target,ATK,0)
	s.add_stone(0,thunder)
	assert(PrintDuel.stone_options(s,0,0).is_empty())
	s.add_stone(0,card("MS-LIGHT"))
	PrintDuel.resolve(PrintDuel.stone_options(s,0,0).values()[0])
	assert(s.stones[0] == [card("MS-LIGHT")] and s.graveyard[0] == [thunder])
	assert(target.is_destroyed() and target.card_data in s.graveyard[1])
	var jia := card("P3-S34")
	s.add_stone(0,jia)
	assert(PrintDuel.stone_options(s,0,1).is_empty())
	var adviser := UnitInstance.new(card("P3-S33"),0,0,DEF)
	s.boards[0].place_unit(adviser,DEF,0)
	var magic := card("M2-93")
	s.boards[1].place_magic(magic,0)
	var opts := PrintDuel.resolve(PrintDuel.stone_options(s,0,1).values()[0])
	assert(adviser.card_data in s.graveyard[0] and opts.size() == 2)
	PrintDuel.resolve(opts.values()[0])
	assert(magic in s.graveyard[1] and PrintDuel.stone_options(s,0,1).is_empty())
	var revive := state()
	revive.add_stone(0,card("M1-127"))
	revive.add_stone(0,card("MS-EARTH"))
	revive.add_stone(0,card("MS-EARTH"))
	revive.deck[0] = [card("M1-98"),card("P1-31")]
	var search := PrintDuel.resolve(PrintDuel.stone_options(revive,0,0).values()[0])
	assert(search.size() == 1)
	PrintDuel.resolve(search.values()[0])
	assert(revive.stones[0].back() == card("P1-31") and revive.deck[0] == [card("M1-98")])
	print("PASS 撼天雷, 贾诩 and 焕发 targets, payment and conservation")

func pick(choices: Dictionary, text: String = "") -> Dictionary:
	for label: String in choices:
		if text.is_empty() or text in label.replace(" ",""): return PrintDuel.resolve(choices[label])
	assert(false,"缺少选项 %s，实际选项 %s" % [text,choices.keys()])
	return {}

func put(s: GameState, id: String, p: int = 0, zone: Enums.ZoneType = DEF, slot: int = 0) -> UnitInstance:
	var u := UnitInstance.new(card(id),p,slot,zone)
	assert(s.boards[p].place_unit(u,zone,slot))
	return u

func test_serial_targets() -> void:
	var s := state()
	var wood := card("M1-44")
	var mother := put(s,"M1-47")
	s.add_stone(0,wood)
	s.add_stone(0,wood)
	var actions := PrintDuel.activation_options(s,mother)
	assert(actions.size() == 2)
	var later: Callable = actions.values()[1]
	s.graveyard[0].append(s.take_stone(0,0))
	PrintDuel.resolve(later)
	PrintDuel.resolve(later)
	assert(s.hand[0] == [wood] and s.graveyard[0] == [wood] and s.stones[0].is_empty())
	var rebel := card("M1-78")
	s.add_stone(0,rebel)
	s.add_stone(0,rebel)
	var id := s.stone_id(0,1)
	var targets := PrintDuel.S12._field_targets(s,0,false,false,false,true,null)
	assert(targets.size() == 2)
	s.take_stone(0,0)
	assert(PrintDuel.S12._remove_field_card(s,targets[1],true))
	s.add_stone(0,rebel)
	assert(not PrintDuel.S12._remove_field_card(s,targets[1],true))
	s.deck[0] = [wood,wood]
	PrintDuel.Spells._recover(s,0,id)
	assert(s.removed[0] == [rebel] and s.stones[0] == [rebel] and s.hand[0] == [wood] and s.deck[0].size() == 2)
	var zhu := put(s,"P1-103",0,ATK)
	assert(s.leave_field(zhu,s.stones[0]) and s.pending_leave_triggers.is_empty())
	print("PASS recovery, banish, shifted duplicates and field-to-field movement")

func test_xun_yu() -> void:
	var s := state()
	var adviser := card("P3-S33")
	put(s,"P3-S33")
	s.hand[0] = [adviser,card("P1-21")]
	s.deck[0] = [card("P1-20")]
	for id: String in ["MS-FIRE","MS-FIRE","MS-WATER","P3-S04"]: s.add_stone(0,card(id))
	var choices := PrintDuel.leave_trigger_options(s)
	assert(choices.size() == 6)
	var label: String = choices.keys()[0]
	assert(label.begins_with("盖放") and adviser.card_name in label)
	assert(adviser.card_name not in EffectChain.public_label(label))
	pick(choices,"防守区2")
	var ambush: UnitInstance = s.boards[0].defense_slots[1]
	assert(ambush.face_down and ambush.card_data == adviser and ambush.entered_turn == s.current_turn)
	assert(s.hand[0] == [card("P1-21"),card("P1-20")] and not s.spirit_used(0))
	assert(s.pending_leave_triggers.is_empty() and not PrintDuel.Ambush.can_flip(s,ambush))
	print("PASS 荀彧 places a hidden adviser without revealing its name or replaying its triggers")

func test_search() -> void:
	var s := state()
	var skill := card("M10-70")
	s.hand[0] = [skill]
	s.deck[0] = [skill,card("M10-71"),card("M10-72"),card("P1-21")]
	s.add_stone(0,card("M8-42"))
	var choices := pick(PrintDuel.leave_trigger_options(s))
	assert(choices.size() == 2 and s.hand[0].is_empty() and s.deck[0].back() == skill)
	pick(pick(choices))
	assert(s.hand[0].size() == 2 and s.deck[0].count(skill) == 2)
	var dragon := state()
	var fire := card("SL-01")
	dragon.deck[0] = [fire,fire,fire,card("SL-02"),card("SL-03"),card("M1-01")]
	dragon.add_stone(0,card("SP-17"))
	choices = pick(PrintDuel.leave_trigger_options(dragon))
	choices = pick(pick(choices,"SL-01"),"SL-01")
	assert(choices.size() == 2)
	pick(pick(choices))
	assert(dragon.hand[0].size() == 4 and dragon.hand[0].count(fire) == 2)
	var device := state()
	for i in 11: device.deck[0].append(card("M10-01"))
	device.add_stone(0,card("SP-90"),true)
	choices = pick(PrintDuel.leave_trigger_options(device))
	for i in 3: choices = pick(choices)
	assert(choices.is_empty() and device.hand[0].size() == 3)
	assert(card("SP-136").primary_element == Enums.Element.DARK and card("SP-136").element_cost.has(Enums.Element.FIRE))
	var prince := state()
	prince.hand[0] = [card("M7-33")]
	prince.deck[0] = [card("M10-35"),card("M10-36"),card("M10-37")]
	for id: String in ["M7-32","MS-LIGHT","MS-LIGHT"]: prince.add_stone(0,card(id))
	choices = pick(PrintDuel.stone_options(prince,0,0))
	assert(choices.size() == 3 and not choices.has("结束检视并洗牌"))
	choices = pick(choices)
	assert(choices.has("结束检视并洗牌"))
	pick(choices)
	assert(prince.hand[0].size() == 2 and prince.deck[0].size() == 1 and prince.graveyard[0] == [card("M7-33")])
	print("PASS 项菲, 水莲, Device and 菲利普 multi-card searches")

func test_labors() -> void:
	var s := state()
	var hercules := put(s,"S12-A01")
	var lion := card("S12-A04")
	var spell := card("M1-98")
	assert(card("S12-A02").primary_element == Enums.Element.DARK and card("S12-A02").element_cost.has(Enums.Element.WATER))
	assert(hercules.card_data.total_cost == 4 and lion.total_cost == 1)
	s.deck[0] = [lion,spell]
	s.add_stone(0,card("S12-A02"),true)
	var choices := pick(PrintDuel.leave_trigger_options(s),"破坏法力石1")
	assert(choices.size() == 1 and s.stones[0].is_empty())
	pick(choices)
	assert(s.stones[0] == [lion] and s.pending_leave_triggers.is_empty())
	assert(PrintDuel.stone_options(s,0,0).is_empty())
	for i in 3: s.add_stone(0,card("MS-WATER"))
	pick(PrintDuel.stone_options(s,0,0))
	assert(s.removed[0] == [spell] and hercules.current_ap == 12 and hercules.max_dp == 12)
	s.deck[1] = [spell]
	TurnSteps.end_turn(s)
	TurnSteps.pass_start(s)
	assert(hercules.current_ap == 5 and hercules.max_dp == 3)
	print("PASS 十二功绩 uses printed attributes, searches from deck, exiles top and expires")

func test_stone_movement() -> void:
	var s := state()
	for id: String in ["M6-16","M4-41","M4-42"]: s.add_stone(0,card(id))
	pick(PrintDuel.stone_options(s,0,0),"攻击区2")
	var token: UnitInstance = s.boards[0].attack_slots[1]
	assert(token.current_ap == 1 and token.current_dp == 2 and "遗迹兽" in token.card_data.subtypes)
	assert(s.leave_field(token,s.graveyard[0]) and s.graveyard[0].is_empty())
	var opts := PrintDuel.stone_options(s,0,1)
	assert(opts.size() == 3)
	pick(opts,"防守区2")
	var worm: UnitInstance = s.boards[0].defense_slots[1]
	assert(s.stones[0].size() == 2 and worm.card_data == card("M4-41"))
	s.graveyard[0].append(card("M4-41"))
	assert(s.leave_field(worm,s.graveyard[0]))
	s.deck[1] = [card("M1-07")]
	TurnSteps.end_turn(s)
	TurnSteps.pass_start(s)
	assert(s.stones[0].size() == 3 and s.stones[0].back().id == "M4-41" and s.graveyard[0] == [card("M4-41")])
	var monkey := state()
	monkey.rules = DuelRules.new(DuelRules.PRACTICE)
	monkey.place_mana(0,Enums.Element.LIGHT)
	monkey.add_stone(0,card("P2-03"))
	monkey.add_stone(0,card("MS-EARTH"))
	assert(PrintDuel.stone_options(monkey,0,0).is_empty())
	monkey.player_hp[0] = 15
	monkey.deck[0] = [card("P2-01")]
	for i in 6: monkey.deck[0].append(card("M1-07"))
	pick(pick(PrintDuel.stone_options(monkey,0,0)),"攻击区3")
	assert(monkey.boards[0].attack_slots[2].card_data.id == "P2-01" and monkey.deck[0].size() == 1)
	assert(monkey.stones[0].size() == 5 and monkey.mana_zone[0].size() == 6 and monkey.graveyard[0].size() == 2)
	print("PASS 碎片 and 方尖碑沙虫 leave correctly, 灵明石猴 preserves non-card mana")

func test_swap() -> void:
	var s := state()
	var same := put(s,"M3-54")
	var different := put(s,"G2-82",0,ATK)
	different.record_attack()
	PrintDuel._m1_apply_temp_stats(s,different,2,2)
	different.take_damage(1)
	for id: String in ["M3-54","MS-EARTH","MS-LIGHT"]: s.add_stone(0,card(id))
	var original_serial := s.stone_id(0,0)
	var other_serial := s.stone_id(0,1)
	var choices := PrintDuel.stone_options(s,0,0)
	assert(choices.size() == 1 and same.card_data.card_name not in str(choices.keys()))
	pick(choices)
	assert(different == s.boards[0].attack_slots[0] and different.card_data == same.card_data)
	assert(different.has_attacked_this_turn and not different.can_attack())
	assert(different.current_ap == 6 and different.max_dp == 6 and different.current_dp == 5)
	# 804.4–7。保留法力石对应的目标和修正，不能抽走首张、把替换视为末尾另一张石。
	assert(s.stones[0] == [card("G2-82"),card("MS-EARTH"),card("MS-LIGHT")] and s.pending_leave_triggers.is_empty())
	assert(s.stone_id(0,0) == original_serial and s.stone_id(0,1) == other_serial)
	s.deck[1] = [card("M1-07")]
	TurnSteps.end_turn(s)
	TurnSteps.pass_start(s)
	assert(different.current_ap == 4 and different.current_dp == 4)
	var mulan := state()
	var heroine := put(mulan,"M10-03")
	mulan.add_stone(0,card("M8-36"))
	mulan.add_stone(0,card("MS-FIRE"))
	assert(PrintDuel.stone_options(mulan,0,0).is_empty())
	mulan.add_stone(0,card("MS-WIND"))
	pick(PrintDuel.stone_options(mulan,0,0))
	assert(heroine.card_data == card("M8-36"))
	assert(not heroine.allows_effect(1,card("M1-98")) and heroine.allows_effect(1,card("M10-71")))
	print("PASS replacement preserves damage, effects, pending target and prior attacks")

func test_equipment() -> void:
	var s := state()
	var knight := put(s,"AS-01")
	var ap := knight.current_ap
	s.deck[0] = [card("MS-WATER")]
	s.add_stone(0,card("S8-73"))
	pick(PrintDuel.stone_options(s,0,0))
	assert(knight.attached_arms.size() == 1 and knight.current_ap == ap+1 and s.stones[0] == [card("MS-WATER")])
	s.leave_field(knight,s.graveyard[0])
	assert(card("S8-73") in s.graveyard[0])
	var king := state()
	for id: String in ["S8-07","MS-FIRE","MS-FIRE","MS-EARTH"]: king.add_stone(0,card(id))
	king.deck[0] = [card("S8-09"),card("M1-07")]
	pick(pick(PrintDuel.stone_options(king,0,0)),"防守区3")
	var host: UnitInstance = king.boards[0].defense_slots[2]
	assert(host.card_data.id == "S8-09" and king.boards[0].shield_targets.get(0) == host)
	assert(king.boards[0].magic_slots[0].id == "S8-07" and king.stones[0].size() == 3)
	assert(king.deck[0] == [card("M1-07")] and not king.spirit_used(0))
	var heart := state()
	for id: String in ["M9-16","M9-21","MS-WIND","MS-WIND","MS-WATER","M4-42"]: heart.add_stone(0,card(id))
	heart.graveyard[0] = [card("M8-99")]
	heart.deck[0] = [card("MS-FIRE")]
	var b := heart.boards[0]
	var relic := put(heart,"M4-40")
	pick(pick(PrintDuel.stone_options(heart,0,0)),"己方防1")
	assert(b.shield_targets.get(0) == relic and heart.graveyard[0].is_empty())
	pick(PrintDuel.stone_options(heart,0,1),"法力石6")
	assert(b.shield_targets.is_empty() and b.shield_stones.get(0) == heart.stone_id(0,5))
	pick(PrintDuel.stone_options(heart,0,5),"攻击区1")
	var equipped: UnitInstance = b.attack_slots[0]
	assert(equipped.card_data.id == "M4-42" and b.shield_targets.get(0) == equipped and b.shield_stones.is_empty())
	assert(heart.stones[0].back().id == "MS-FIRE")
	assert(heart.leave_field(equipped,heart.stones[0]) and b.shield_stones.get(0) == heart.stone_id(0,6))
	heart.removed[0].append(heart.take_stone(0,6))
	assert(b.magic_slots[0] == null and b.shield_stones.is_empty() and heart.graveyard[0] == [card("M8-99")])
	print("PASS 石中剑, 万象 and 传承之心 on units and individual stones")

func test_granted_effects() -> void:
	var s := state()
	var robot := put(s,"AS-63")
	for id: String in ["GT-59","MS-EARTH","MS-EARTH","M4-73","MS-LIGHT"]: s.add_stone(0,card(id))
	var ap := robot.current_ap
	var thunder := PrintDuel.stone_options(s,0,3)
	assert(thunder.size() == 1)
	pick(PrintDuel.stone_options(s,0,0))
	assert(robot.current_ap == ap+2 and robot.temporary_unpreventable and PrintDuel.stone_options(s,0,3).is_empty())
	pick(thunder)
	assert(s.stones[0].size() == 5 and robot.current_dp == robot.max_dp)
	var battle := state()
	battle.current_turn = 3
	battle.player_hp[0] = 22
	var knight := put(battle,"M10-03",0,ATK)
	var foe := put(battle,"M9-16",1)
	battle.add_stone(0,card("M8-35"))
	battle.add_stone(0,card("MS-LIGHT"))
	assert(PrintDuel.stone_options(battle,0,0).is_empty())
	battle.add_stone(0,card("MS-WIND"))
	pick(PrintDuel.stone_options(battle,0,0))
	assert(CombatResolver.resolve_combat(battle,knight,Enums.TargetType.DEFENSE_ZONE,0).success)
	assert(battle.player_hp[0] == 22 and foe in battle.boards[1].face_up_units())
	pick(PrintDuel.leave_trigger_options(battle),"破坏")
	assert(battle.player_hp[0] == 24 and foe.card_data in battle.graveyard[1])
	var vehicle := state()
	vehicle.current_turn = 2
	var empty := put(vehicle,"P1-31",0,ATK)
	var hidden := put(vehicle,"P3-S33",1)
	hidden.face_down = true
	var report := CombatResolver.resolve_combat(vehicle,empty,Enums.TargetType.DEFENSE_ZONE,0)
	assert(report.success and report.damage_to_defender == 0 and hidden.current_dp == hidden.max_dp)
	print("PASS granted battle abilities, immunity and empty transport against ambush")

func test_riders_and_stone_bonuses() -> void:
	var s := state()
	var ship := put(s,"P1-31",0,ATK)
	var rider := card("P1-30")
	ship.mounted_spirits.append_array([card("P1-27"),rider])
	s.add_stone(0,card("M3-82"))
	pick(PrintDuel.stone_options(s,0,0),"乘员2")
	assert(ship.current_ap == ship.card_data.attack_power)
	PrintDuel._unmount_spirit(s,ship,0,DEF,0)
	PrintDuel._unmount_spirit(s,ship,0,DEF,1)
	var first: UnitInstance = s.boards[0].defense_slots[0]
	var second: UnitInstance = s.boards[0].defense_slots[1]
	assert(first.current_ap == first.card_data.attack_power and ship.rider_bonuses.is_empty())
	assert(second.current_ap == rider.attack_power+3 and second.current_dp == rider.defense_power+3)

	var experiment := state()
	experiment.hand[0] = [card("M9-13"),card("M1-07")]
	for i in 2: experiment.add_stone(0,card("M9-18"))
	var b := experiment.boards[0]
	b.place_magic(card("M8-99"),0)
	var target := put(experiment,"M4-41")
	b.shield_targets[0] = target
	b.shield_stat_applied[0] = false
	pick(PrintDuel.stone_options(experiment,0,0),"移至攻击区1")
	assert(target.current_zone == ATK)
	for i in 2:
		var actions := PrintDuel.stone_options(experiment,0,i)
		assert(actions.size() == 2-i)
		for label: String in actions:
			assert("回卡组底" in label and EffectChain.public_label(label).begins_with("一张手牌"))
		pick(actions)
		assert(PrintDuel.stone_options(experiment,0,i).is_empty())
	assert(experiment.stone_modifiers.size() == 2 and experiment.hand[0].is_empty())

	var xiang := state()
	xiang.add_stone(0,card("M8-40"))
	xiang.hand[0] = [card("M1-07"),card("M9-13")]
	var boosts := PrintDuel.stone_options(xiang,0,0)
	assert(boosts.size() == 1 and card("M9-13").card_name in EffectChain.public_label(boosts.keys()[0]))
	pick(boosts)
	var serial := xiang.stone_id(0,0)
	assert(not xiang.can_target_stone(0,serial,1) and xiang.can_target_stone(0,serial,0))
	var unit := put(xiang,"M8-40")
	xiang.take_stone(0,0,unit)
	assert(unit.current_ap == unit.card_data.attack_power+5 and not unit.allows_effect(1))
	assert(unit.allows_effect(0) and unit.immune_to_opponent_magic_effects())
	unit.clear_stone_effects()
	assert(unit.allows_effect(1))

	var beans := state()
	beans.current_turn = 3
	beans.add_stone(0,card("M5-41"))
	var fairy := put(beans,"M7-33",0,ATK)
	var guard := put(beans,"P3-S33",1)
	guard.face_down = true
	pick(PrintDuel.stone_options(beans,0,0))
	assert(fairy.temporary_flying and beans.graveyard[0] == [card("M5-41")])
	assert(ActionValidator.can_declare_attack(beans,fairy,Enums.TargetType.PLAYER,-1) == Enums.ActionResult.SUCCESS)
	put(beans,"M1-07",1,ATK,0)
	assert(ActionValidator.can_declare_attack(beans,fairy,Enums.TargetType.ATTACK_ZONE,0) == Enums.ActionResult.FAIL_GUARD_BLOCKED)
	var defense := state()
	for id: String in ["M3-112","MS-EARTH","MS-EARTH"]: defense.add_stone(0,card(id))
	for i in 2: put(defense,"M1-07",1,ATK,i)
	var moves := pick(PrintDuel.stone_options(defense,0,0))
	assert(not moves.has("停止移动"))
	var second_target := pick(moves)
	assert(defense.stones[0].size() == 3 and defense.boards[0].face_up_units().is_empty())
	assert(defense.boards[1].get_guard_units().is_empty() and not defense.effect_chain.is_open)
	pick(second_target,"停止移动")
	assert(defense.stones[0].size() == 2 and defense.boards[0].face_up_units()[0].card_data == card("M3-112"))
	assert(defense.boards[1].get_guard_units().size() == 1)
	print("PASS rider index changes, shared and per-card uses, hidden costs, immunity and flying versus a hidden guard")

func test_variant_stone_text() -> void:
	var fairy := state()
	var army := card("P1-15")
	var reserve := card("M9-13")
	fairy.hand[0] = [reserve,army]
	fairy.deck[0] = [card("M1-07"),card("M1-03")]
	var snow := card("P2-48")
	fairy.add_stone(0,snow)
	assert(PrintDuel.stone_options(fairy,0,0).is_empty())
	fairy.add_stone(0,card("MS-LIGHT"))
	fairy.add_stone(0,card("M8-40"))
	var earlier := PrintDuel.stone_options(fairy,0,2)
	assert(earlier.size() == 1)
	var job := PrintDuel.stone_options(fairy,0,0)
	assert(job.size() == 1 and army.card_name not in job.keys()[0])
	assert(fairy.queue_chain_effect(0,snow,"mana","军团",job.values()[0]))
	var cost := resolve_chain(fairy)
	assert(cost.size() == 1 and army.card_name in cost.keys()[0])
	pick(cost)
	assert(fairy.deck[0].back() == army and fairy.hand[0] == [reserve,card("M1-07")])
	assert(fairy.hand_for_stone(0).is_empty() and PrintDuel.stone_options(fairy,0,2).is_empty())
	pick(earlier)
	assert(fairy.stone_modifiers.is_empty() and reserve in fairy.hand[0])
	fairy.deck[1] = [card("M1-07")]
	TurnSteps.end_turn(fairy)
	TurnSteps.pass_start(fairy)
	assert(fairy.hand_for_stone(0) == fairy.hand[0] and not fairy.hand[0].is_empty())

	var mountain := state()
	var black := card("M5-68")
	mountain.deck[0] = [card("M1-98"),card("M1-84")]
	for id: String in ["M5-68","MS-DARK","MS-WIND","MS-WIND","MS-WIND"]: mountain.add_stone(0,card(id))
	assert(PrintDuel.stone_options(mountain,0,0).is_empty())
	var ally := put(mountain,"GT-40")
	ally.face_down = true
	assert(PrintDuel.stone_options(mountain,0,0).is_empty())
	ally.face_down = false
	var follow := pick(PrintDuel.stone_options(mountain,0,0),"攻击区1")
	assert(mountain.boards[0].attack_slots[0].card_data == black and follow.has("不检视"))
	var deck_targets := pick(follow,"检视牌库")
	assert(deck_targets.size() == 1)
	pick(deck_targets)
	assert(mountain.graveyard[0] == [card("M1-84")] and mountain.deck[0] == [card("M1-98")])
	assert(mountain.pending_leave_triggers.front().kind == "discard")

	var roar := state()
	var spell := card("S9-84")
	roar.add_stone(0,spell)
	var target := put(roar,"M1-07",1)
	assert(PrintDuel.stone_options(roar,0,0).is_empty())
	put(roar,"G1-34")
	put(roar,"M4-39",0,ATK)
	var other := put(roar,"M1-03",1,ATK)
	put(roar,"P3-S33",1,DEF,2).face_down = true
	var opts := PrintDuel.stone_options(roar,0,0)
	assert(opts.size() == 4)
	var next := EffectChain.additional_choices(opts.values()[0])
	assert(next.size() == 4 and not roar.used and not roar.effect_chain.is_open)
	for label: String in next:
		if "确认回手" not in label: assert(target.card_data.card_name not in label)
	var confirm := EffectChain.additional_choices(next.values()[1])
	assert(confirm.size() == 1 and other.card_data.card_name in confirm.keys()[0])
	assert(roar.queue_chain_effect(0,spell,"mana",confirm.keys()[0],confirm.values()[0]))
	roar.leave_field(target,roar.graveyard[1])
	resolve_chain(roar)
	assert(roar.hand[1] == [other.card_data] and roar.graveyard[1] == [target.card_data])
	assert(roar.stones[0].is_empty() and roar.graveyard[0] == [spell])
	print("PASS 清雪仙姬手牌免疫、黑山老妖移区检视、反抗的怒吼入链前选齐目标")

func test_legacy_placement() -> void:
	for id: String in ["SA-22","ST3-18"]:
		var turtle := state()
		turtle.add_stone(0,card(id))
		turtle.add_stone(0,card("MS-EARTH"))
		assert(PrintDuel.stone_options(turtle,0,0).is_empty())
		turtle.add_stone(0,card("MS-EARTH"))
		var options := PrintDuel.stone_options(turtle,0,0)
		assert(options.size() == 3)
		pick(options,"防守区3")
		assert(turtle.boards[0].defense_slots[2].card_data == card(id) and turtle.stones[0].size() == 2)
	var beast := state()
	put(beast,"M4-41")
	beast.deck[0] = [card("M1-03"),card("M1-07"),card("M1-98")]
	for id: String in ["KS-59","MS-DARK","MS-WIND","MS-WIND","MS-WIND"]: beast.add_stone(0,card(id))
	var stones := pick(PrintDuel.stone_options(beast,0,0),"攻击区1")
	assert(stones.size() == 2 and beast.player_hp[0] == 26)
	var more := pick(stones)
	assert(more.has("结束检视并洗牌"))
	pick(more,"结束检视")
	assert(beast.graveyard[0].size() == 1 and beast.deck[0].size() == 2)
	var sword := state()
	var host := put(sword,"AS-01")
	sword.deck[0] = [card("M1-03")]
	sword.add_stone(0,card("AS-04"))
	assert(PrintDuel.stone_options(sword,0,0).is_empty())
	sword.add_stone(0,card("MS-WIND"))
	pick(PrintDuel.stone_options(sword,0,0))
	assert(host.attached_arms[0].card == card("AS-04") and host.current_ap == host.card_data.attack_power+2)
	assert(sword.stones[0].size() == 1 and sword.deck[0].size() == 1)
	var colors := state()
	for id: String in ["MS-WIND","FH-105","QX-65"]: colors.add_stone(0,card(id))
	colors.active_player_id = 1
	assert(colors.begin_priority_window(0) and PrintDuel.stone_options(colors,0,1).is_empty())
	pick(PrintDuel.stone_options(colors,0,2))
	colors.finish_chain_resolution()
	colors.active_player_id = 0
	var elements := PrintDuel.stone_options(colors,0,1)
	assert(elements.size() == 6)
	pick(elements,"水属性")
	assert(colors.mana_zone[0] == [2,1,0])
	colors.take_stone(0,0)
	colors.deck[1] = [card("M1-01")]
	TurnSteps.end_turn(colors)
	TurnSteps.pass_start(colors)
	assert(colors.mana_zone[0] == [4,2] and colors.prior_stone_colors.is_empty())
	print("PASS 旧版巨龟、黑山老妖、石中剑和临时改色")

func test_legacy_targets() -> void:
	var s := state()
	s.current_turn = 3
	var ally := put(s,"KS-17")
	var zhou := put(s,"KS-19",0,ATK)
	var ship := put(s,"P1-31",1,ATK)
	for id: String in ["KS-18","KS-19","KS-20"]: s.add_stone(0,card(id))
	pick(PrintDuel.stone_options(s,0,0),ally.card_data.card_name)
	assert(ally.temporary_defense)
	assert(PrintDuel.stone_options(s,0,1).is_empty())
	s.deck[0] = [card("M1-07")]
	pick(PrintDuel.stone_options(s,0,2))
	assert(zhou.has_stealth and s.hand[0] == [card("M1-07")] and s.deck[0] == [card("KS-20")])
	s.active_player_id = 1
	s.current_phase = Enums.Phase.DRAW
	assert(s.begin_priority_window(0))
	pick(PrintDuel.stone_options(s,0,1))
	assert(ship.has_stealth)
	s.finish_chain_resolution()
	var guard := state()
	var plant := put(guard,"M1-44")
	var receiver := put(guard,"M1-07",0,ATK)
	guard.add_stone(0,card("KS-40"))
	pick(PrintDuel.stone_options(guard,0,0))
	assert(DamageResolver.adjusted_amount(guard,plant,2) == 0 and guard.damage_transfers.has(plant))
	assert(not DamageResolver.deal(guard,plant,2) and plant.current_dp == plant.max_dp)
	assert(receiver.current_dp == receiver.max_dp-2 and guard.damage_transfers.is_empty())
	DamageResolver.deal(guard,plant,1)
	assert(plant.current_dp == plant.max_dp-1)
	var fire := state()
	var hero := put(fire,"GT-01")
	var enemy := put(fire,"M1-07",1,ATK)
	fire.hand[0] = [card("ST-37")]
	for id: String in ["ST3-07","AS-72","MS-EARTH","MR-12"]: fire.add_stone(0,card(id))
	var paid := PrintDuel.stone_options(fire,0,0)
	assert(fire.queue_chain_effect(0,card("ST3-07"),"mana","甄姬",paid.values()[0]))
	assert(fire.graveyard[0] == [card("ST3-07")] and hero.current_ap == hero.card_data.attack_power)
	resolve_chain(fire)
	assert(hero.current_ap == hero.card_data.attack_power+2)
	pick(PrintDuel.stone_options(fire,0,0),"敌方")
	assert(enemy.current_ap == enemy.card_data.attack_power-1)
	pick(pick(PrintDuel.stone_options(fire,0,1),"敌方"))
	assert(enemy.effects_suppressed_this_turn and fire.graveyard[0].back() == card("ST-37"))
	print("PASS 旧版防守、抽牌阶段限定、周瑜保护、替代承伤、起动费用与舍弃歌魔法")

func test_battle_stones() -> void:
	var s := state()
	s.current_turn = 3
	var attacker := put(s,"M1-07",0,ATK)
	var guard := put(s,"M1-07",1)
	s.add_stone(0,card("FH-60"))
	assert(PrintDuel.stone_options(s,0,0).is_empty())
	var report := CombatResolver.resolve_combat(s,attacker,Enums.TargetType.DEFENSE_ZONE,0,null,true,true)
	assert(report.get("awaiting_response",false) and s.battle_defender == guard)
	var options := PrintDuel.stone_options(s,0,0)
	assert(options.size() == 1)
	pick(options)
	assert(attacker.current_dp == 1 and guard.current_dp == guard.max_dp)
	s.pass_response_priority(0)
	s.pass_response_priority(1)
	assert(CombatResolver.resume_combat(s).success)
	assert(s.battle_attacker == null and s.battle_defender == null)
	for ally: bool in [false,true]:
		s = state()
		s.current_turn = 3
		attacker = put(s,"M1-07",0,ATK)
		guard = put(s,"M1-07",1)
		for id: String in ["FH-114","MS-LIGHT","MS-LIGHT"]: s.add_stone(0,card(id))
		if ally: put(s,"M4-48",0,ATK,1)
		report = CombatResolver.resolve_combat(s,attacker,Enums.TargetType.DEFENSE_ZONE,0,null,true,true)
		assert(report.success and report.get("awaiting_response",false))
		var moves := str(PrintDuel.stone_options(s,0,0).keys())
		assert("3 点火焰伤害" in moves and ("破坏战斗" in moves) == ally)
	var thunder := PrintDuel.stone_options(s,0,0)
	assert(thunder.size() >= 4)
	pick(thunder,"敌方防1·爆锤力士·破坏此石，破坏战斗")
	s.pass_response_priority(0)
	s.pass_response_priority(1)
	var new_target := CombatResolver.resume_combat(s)
	assert(new_target.retarget.size() == 1 and new_target.retarget.has("对方玩家"))
	assert(PrintDuel.resolve(new_target.retarget["对方玩家"]).success)
	assert(s.graveyard[1] == [guard.card_data] and not attacker.can_attack())
	var ordinary := state()
	put(ordinary,"M1-07",1)
	ordinary.add_stone(0,card("FH-114"))
	ordinary.add_stone(0,card("MS-LIGHT"))
	pick(PrintDuel.stone_options(ordinary,0,0))
	assert(ordinary.graveyard[1] == [card("M1-07")])
	print("PASS 魔导地雷只选攻击者，撼天雷区分正常伤害与战斗限定破坏")

## 每个条件给出一组满足的实卡。既验证入口可触达，也排除把自动、规则和条件触发列成起动按钮。
func test_immediate_rules() -> void:
	var s := state()
	var star := card("M9-11")
	var mech := card("M9-13")
	s.add_stone(0,star)
	s.add_stone(0,star)
	s.active_player_id = 1
	s.hand[0] = [mech,mech,mech,card("M1-07")]
	s.deck[0] = [card("M1-01"),card("M1-02")]
	assert(PrintDuel.stone_options(s,0,0).is_empty())
	assert(s.queue_chain_effect(1,card("M1-07"),"field","原连锁",func() -> void: pass))
	var opts := PrintDuel.stone_options(s,0,0)
	assert(opts.size() == 1 and "天同" in opts.keys()[0])
	var first: Callable = opts.values()[0]
	assert(EffectChain.is_immediate_rule(first))
	assert(not s.queue_chain_effect(0,star,"mana","不能入链",first,true))
	assert(Responses.activated_effect_options(s,0).size() == 2 and BattleAI.choose_response(s,0,2).is_empty())
	assert(PrintDuel.resolve(first).is_empty())
	assert(s.response_player == 0 and s.active_player_id == 1 and s.effect_chain.items.size() == 1)
	assert(s.hand[0].count(mech) == 2 and s.hand[0].back() == card("M1-01"))
	PrintDuel.resolve(first)
	assert(s.hand[0].count(mech) == 2)
	pick(PrintDuel.stone_options(s,0,1))
	assert(s.hand[0].count(mech) == 1 and s.deck[0] == [mech,mech])
	assert(PrintDuel.stone_options(s,0,0).is_empty() and PrintDuel.stone_options(s,0,1).is_empty())
	assert(s.response_player == 0 and s.effect_chain.items[0].label == "原连锁")
	resolve_chain(s)
	var sword := state()
	sword.add_stone(0,card("G2-100"))
	put(sword,"G2-102",0,ATK)
	put(sword,"G2-106",1)
	assert(PrintDuel.stone_options(sword,0,0).is_empty())
	put(sword,"G2-106")
	pick(PrintDuel.stone_options(sword,0,0))
	assert(sword.hand[0] == [card("G2-106")] and sword.boards[1].defense_slots[0] != null)
	assert(sword.has_priority(0) and not sword.effect_chain.is_open)
	var blocked := state()
	blocked.add_stone(0,star)
	blocked.hand[0] = [mech]
	blocked.change_stone_color(0,blocked.stone_id(0,0),Enums.Element.FIRE)
	assert(PrintDuel.stone_options(blocked,0,0).is_empty())
	assert(not CardEffectRuntime.has_trigger(card("AS-72"),"ACTIVATE"))
	assert(CardEffectRuntime.has_trigger(card("AS-72"),"STONE_ACTIVATE"))
	assert(CardEffectRuntime.rules_for_trigger(card("KS-59"),"ACTIVATE").size() == 1)
	print("PASS 灵石规则效果立即处理，保留已有连锁及优先权，施诗共享两次，丝丝美只回收指定实卡")

func test_map_placements() -> void:
	var pairs := {
		"M8-66":"M8-04","M8-75":"M8-32","M8-81":"M8-43","M8-87":"M8-55",
		"M9-65":"M9-03","M9-74":"M9-13","M9-78":"M9-19","M9-89":"M9-50",
		"M10-69":"M10-10","M10-83":"M10-41","M10-95":"M10-52","M11-66":"M11-26",
		"M11-71":"M11-34","M12-83":"M12-81","M13-70":"M13-38","M14-66":"M14-36"
	}
	for id: String in pairs:
		var s := state()
		var source := card(id)
		var unit := card(pairs[id])
		s.add_stone(0,source)
		s.mana_zone[0].append_array([Enums.Element.NEUTRAL,Enums.Element.NEUTRAL,Enums.Element.NEUTRAL])
		s.deck[0] = [unit,card("M1-07"),unit]
		assert(PrintDuel.stone_options(s,0,0).is_empty(),"自由法力不能被选作实卡")
		s.add_stone(0,card("MS-WATER"))
		s.mana_zone[0].pop_back()
		if source.primary_element not in [Enums.Element.NEUTRAL,Enums.Element.WATER]:
			assert(PrintDuel.stone_options(s,0,0).is_empty(),id)
		s.mana_zone[0].pop_back()
		assert(PrintDuel.stone_options(s,0,0).is_empty())
		s.mana_zone[0].append(source.primary_element)
		var first := PrintDuel.stone_options(s,0,0)
		assert(first.size() == 2 and EffectChain.is_immediate_rule(first.values()[0]),id)
		var next := EffectChain.additional_choices(first.values()[0])
		assert(next.size() == 1 and s.graveyard[0].is_empty() and not s.effect_chain.is_open)
		var places := pick(next)
		assert(places.size() == 6 and s.graveyard[0] == [source,card("MS-WATER")],id)
		assert(s.stones[0].is_empty() and s.mana_zone[0] == [Enums.Element.NEUTRAL,source.primary_element])
		pick(places,"防守区2")
		assert(s.boards[0].defense_slots[1].card_data == unit and s.deck[0].count(unit) == 1 and s.deck[0].size() == 2)
		assert(s.has_priority(0) and not s.effect_chain.is_open)
	var stale := state()
	for i in 4: stale.add_stone(0,card("M8-75"))
	stale.deck[0] = [card("M1-07")]
	assert(PrintDuel.stone_options(stale,0,0).is_empty())
	stale.deck[0] = [card("M8-32"),card("GG2013-04")]
	var choices := pick(PrintDuel.stone_options(stale,0,0),"法力石2")
	assert(choices.size() == 3)
	stale.take_stone(0,1)
	stale.add_stone(0,card("M8-75"))
	assert(pick(choices,"法力石4").is_empty() and stale.graveyard[0].is_empty())
	var places := pick(pick(PrintDuel.stone_options(stale,0,0),"法力石2"),"法力石3")
	assert(places.size() == 12)
	pick(places,"GG2013-04")
	assert(stale.deck[0] == [card("M8-32")] and stale.stones[0].size() == 2)
	stale.add_stone(0,card("MS-WIND"))
	stale.add_stone(0,card("MS-WIND"))
	assert(PrintDuel.stone_options(stale,0,0).is_empty(),"场上已有天机")
	print("PASS 16 张河图检索、门槛、同名异版、重复实体、选石取消、失效和唯一限制")

func test_catalog() -> void:
	var activated := 0
	var triggered := 0
	var manual := RegEx.create_from_string("(?m)^起动[^\\n]*灵石|^灵石[^\\n]*起动")
	for c: CardData in CardDatabase.get_all_cards():
		if "灵石" not in c.effect_text: continue
		var s := state()
		s.player_hp[0] = 12
		s.hand[0] = [card("M9-13")]
		s.graveyard[0] = [card("P1-31"),card("GT-40"),card("M8-99"),card("S12-B04")]
		s.deck[0] = [card("M1-98"),card("M1-01"),card("M1-02"),card("S8-09"),card("P2-01"),card("S12-A04")]
		s.add_stone(0,c,true)
		for id: String in ["MS-FIRE","MS-WATER","MS-EARTH","MS-WIND","MS-LIGHT","MS-DARK"]:
			for i in 2: s.add_stone(0,card(id))
		for id: String in ["M4-41","M4-42"]: s.add_stone(0,card(id))
		for i in 3: s.graveyard[0].append(card("M1-42"))
		var enemy := put(s,"M1-07",1,ATK)
		match c.id:
			"M5-68": put(s,"GT-40")
			"P2-48": s.hand[0].append(card("P1-15"))
			"S9-84": put(s,"G1-34")
			"M3-54","G2-92": put(s,"G2-82")
			"M10-35": put(s,"M10-36")
			"M8-35","M8-36": put(s,"M10-03")
			"M7-21","GT-59": put(s,"AS-63")
			"M6-37": put(s,"M7-33")
			"M7-32": s.hand[0] = [card("M7-33")]
			"P2-72": put(s,"P2-01")
			"5TH-02": s.boards[0].place_magic(card("M8-77"),0)
			"SP-111": put(s,"P1-21")
			"P3-S34": put(s,"P3-S33")
			"P1-27","P1-30": put(s,"P1-31",0,ATK)
			"G2-189","M3-82": put(s,"P1-31",0,ATK).mounted_spirits.append(card("P1-30"))
			"M9-16","M9-15": put(s,"M4-41")
			"M9-18","M9-21":
				s.boards[0].place_magic(card("M8-99"),0)
				s.boards[0].shield_targets[0] = put(s,"M4-41")
				s.boards[0].shield_stat_applied[0] = false
			"GG2015-06","S12-B04": put(s,"M1-34")
			"S8-73","S8-73v1": put(s,"AS-01")
			"P1-06","P3-S04": s.hand[0] = [card("P3-S33")]
			"M5-52": s.graveyard[0].append(card("M1-44"))
			"M14-46": s.graveyard[0].append(card("M4-41"))
			"P2-17": s.graveyard[0].append(card("P2-11"))
			"M8-42": s.hand[0] = [card("M10-70")]
			"M8-63": s.hand[0] = [card("M7-65")]
			"P2-33": s.hand[0] = [card("P2-74")]
			"M7-22": s.graveyard[0].append(card("M6-45"))
			"M9-20": PrintDuel._m1_apply_temp_stats(s,enemy,1,1)
		var use_count := manual.search_all(c.effect_text).size()
		var actions := PrintDuel.stone_options(s,0,0)
		for label: String in actions.keys():
			if not EffectChain.is_immediate_rule(actions[label]): continue
			assert(c.id in ["M9-11","G2-100"] or c.card_name.begins_with("河图·"),c.id)
			actions.erase(label)
		assert((use_count > 0) == (not actions.is_empty()),"起动入口 %s · %s" % [c.id,actions.keys()])
		if use_count:
			activated += 1
			assert("法力区起动灵石" in PrintDuel.support(c),c.id)
			assert(actions.size() >= use_count,c.id)
			for label: String in actions: assert(actions[label].is_valid())
		var on_enter := false
		for line: String in c.effect_text.split("\n"):
			if "灵石" in line and ("此卡进场时" in line or "此卡使用进场时" in line):
				on_enter = true
		assert(s.pending_leave_triggers.size() == int(on_enter),c.id)
		if on_enter:
			var event: Dictionary = s.pending_leave_triggers.front()
			var options := PrintDuel.leave_trigger_options(s)
			assert(not options.is_empty(),"放石后缺少触发 · "+c.id)
			triggered += 1
			while not options.is_empty() and not s.is_game_over:
				options = pick(options)
			assert(s.pending_leave_triggers.is_empty() or not is_same(event,s.pending_leave_triggers.front()),c.id)
		if use_count and not s.is_game_over:
			var follow := pick(actions)
			while not follow.is_empty() and not s.is_game_over: follow = pick(follow)
			assert(s.stones[0].size() == s.mana_zone[0].size(),c.id)
			for index in s.stones[0].size(): assert(s.stones[0][index].primary_element == s.mana_zone[0][index],c.id)
	assert(activated >= 51 and triggered >= 51)
	print("PASS catalog: %d physical activation cards and %d entry events" % [activated,triggered])
