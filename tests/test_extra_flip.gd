extends "res://tests/test_feedback_ui.gd"

const Ambush := preload("res://core/PrintAmbush.gd")
const Responses := preload("res://core/PrintResponse.gd")
const WIND := Enums.Element.WIND
const FIRE := Enums.Element.FIRE
const EARTH := Enums.Element.EARTH
const WATER := Enums.Element.WATER

func run() -> void:
	GameSettings.set_val("auto_pass_empty", false, false)
	CardDatabase.initialize()
	_deck_rules()
	_flip_matrix()
	_choices()
	_three_cost()
	_pang_tong()
	_machine_placements()
	_guan_suo()
	_combat()
	_placement_rule()
	_burrow_attack()
	arena = load("res://scenes/DuelArena.tscn").instantiate()
	root.add_child(arena)
	TurnSteps.keep_opening(arena)
	await frame()
	await _ui_flip()
	await _ui_second_seat()
	await _ui_attack()
	arena.queue_free()
	await frame()
	print("PASS extra deck reveal rules, personal effects, combat, AI and duel controls")
	quit()

func _state(p: int = 0) -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	s.active_player_id = p
	s.current_turn = 3+p
	for side in 2:
		s.extra_deck[side] = [card("SP-133")]
		for n in 8: s.deck[side].append(card("M1-07"))
	return s

func _cover(s: GameState, id: String, p: int = 0, slot: int = 0) -> UnitInstance:
	var u := UnitInstance.new(card(id),p,slot,DEF)
	u.face_down = true
	u.entered_turn = s.current_turn-2
	assert(s.boards[p].place_unit(u,DEF,slot))
	return u

func _option(s: GameState, text: String) -> Callable:
	var opts := PrintDuel.leave_trigger_options(s)
	for label: String in opts:
		if text in label: return opts[label]
	assert(false,"缺少选项 %s，实际选项 %s" % [text,opts.keys()])
	return Callable()

func _deck_rules() -> void:
	var main: Array = []
	for id: String in ["P3-S05","P3-S08","P3-S14","P3-S16","P3-S29","P3-S33"]:
		main.append_array([id,id,id])
	main.append_array(DeckManager.get_preset_decks()["M1 · 赤炎"].main.slice(0,32))
	assert(DeckManager.validate_deck(main,["SP-133","M14-70"]).is_legal)
	assert(not DeckManager.validate_deck(main,["SP-133","SP-133"]).is_legal)
	main[2] = "M1-42"
	assert("三国演义" in str(DeckManager.validate_deck(main,["SP-133"]).errors))

func _flip_matrix() -> void:
	var cases := 0
	var three := 0
	for c: CardData in CardDatabase.get_all_cards():
		if not c.has_ambush or "三国" not in c.subtypes: continue
		if c.total_cost == 3: three += 1
		for p in 2:
			for location in 5:
				var s := _state(p)
				var side := (location-1)%2
				if location in [1,2]: s.extra_deck[side].append(card("M14-70"))
				if location in [3,4]: assert(s.boards[side].place_magic(card("M14-70"),1))
				var u := _cover(s,c.id,p)
				assert(s.pending_leave_triggers.is_empty())
				Ambush.flip(s,u)
				assert(not u.face_down)
				var expected := location == 0 or c.total_cost > 3
				var events := s.pending_leave_triggers
				assert((not events.is_empty() and events[0].card == card("SP-133")) == expected,c.id)
				if expected:
					assert(events[0].owner_id == p)
					var draw := _option(s,"抽五张牌")
					PrintDuel.resolve(draw)
					PrintDuel.resolve(draw)
					assert(s.hand[p].size() == 5 and s.deck[p].size() == 3)
					assert(s.removed[p] == [card("SP-133")] and card("SP-133") not in s.extra_deck[p])
				else:
					assert(s.hand[p].is_empty() and card("SP-133") in s.extra_deck[p])
				assert(s.hand[1-p].is_empty() and card("SP-133") in s.extra_deck[1-p])
				if c.id in ["P3-S16","P3-S34"]:
					assert(events.is_empty(),"姜维、贾诩没有后续的自身翻开效果")
				else:
					assert(events.size() == 1 and events[0].kind == "flip" and events[0].unit == u)
				Ambush.reveal(s,u)
				assert(events.all(func(e: Dictionary) -> bool: return e.kind == "flip" and e.card == c))
				cases += 1
	assert(three >= 7)
	print("PASS %d 三国 reveal cases, including %d different cost-three spirits" % [cases,three])

func _choices() -> void:
	var s := _state()
	Ambush.flip(s,_cover(s,"P3-S16"))
	PrintDuel.resolve(_option(s,"不发动"))
	Ambush.flip(s,_cover(s,"P3-S34",0,1))
	PrintDuel.resolve(_option(s,"抽五张牌"))
	assert(s.hand[0].size() == 5 and s.pending_leave_triggers.is_empty())
	s = _state()
	s.mana_zone[0] = [FIRE,FIRE,WATER]
	s.graveyard[0] = [card("P3-S38"),card("M14-70")]
	s.removed[1] = [card("M14-70")]
	Ambush.flip(s,_cover(s,"P3-S05"))
	PrintDuel.resolve(_option(s,"不发动"))
	PrintDuel.resolve(_option(s,"借刀杀人"))
	assert(s.hand[0] == [card("P3-S38"),card("M1-07")] and card("SP-133") in s.extra_deck[0])
	Ambush.flip(s,_cover(s,"P3-S33",0,1))
	var stale := _option(s,"抽五张牌")
	s.extra_deck[0].clear()
	PrintDuel.resolve(stale)
	assert(s.hand[0].size() == 2 and s.removed[0].is_empty())
	PrintDuel.resolve(_option(s,"抽一张牌"))
	Ambush.flip(s,_cover(s,"P3-S05",0,2))
	assert(s.pending_leave_triggers.size() == 1 and s.pending_leave_triggers[0].kind == "flip") # 对手不响应
	s = _state()
	Ambush.flip(s,_cover(s,"P3-X06"))
	assert(s.pending_leave_triggers[0].card.id == "P3-X06")
	s = _state()
	s.deck[0].resize(5)
	Ambush.flip(s,_cover(s,"P3-S33"))
	PrintDuel.resolve(_option(s,"抽五张牌"))
	assert(not s.is_game_over and s.hand[0].size() == 5)
	PrintDuel.resolve(_option(s,"抽一张牌"))
	assert(s.is_game_over and s.winner_id == 1)
	for ai: bool in [false,true]:
		s = _state(1)
		s.deck[1].resize(4)
		Ambush.flip(s,_cover(s,"P3-S33",1))
		if ai:
			PrintDuel.resolve_ai_leave_triggers(s)
			assert(not s.is_game_over and s.hand[1].size() == 1 and card("SP-133") in s.extra_deck[1])
		else:
			PrintDuel.resolve(_option(s,"抽五张牌"))
			assert(s.is_game_over and s.hand[1].size() == 4 and PrintDuel.leave_trigger_options(s).is_empty())
	# 三国演义抽到的牌必须能被后续的翻开效果选用。
	s = _state()
	s.mana_zone[0] = [FIRE,FIRE,WIND,WIND]
	s.deck[0][4] = card("P3-S05")
	Ambush.flip(s,_cover(s,"P3-S01"))
	PrintDuel.resolve(_option(s,"抽五张牌"))
	PrintDuel.resolve(_option(s,"荀攸"))
	assert(s.boards[0].has_unit_named(card("P3-S05").card_name))

func _three_cost() -> void:
	for p in 2:
		for side in 2:
			for in_extra: bool in [false,true]:
				var s := _state(p)
				s.mana_zone[p] = [FIRE,FIRE,WATER]
				s.graveyard[p] = [card("P3-S38")]
				if in_extra: s.extra_deck[side].append(card("M14-70"))
				else: assert(s.boards[side].place_magic(card("M14-70"),0))
				Ambush.flip(s,_cover(s,"P3-S05",p))
				PrintDuel.resolve(_option(s,"借刀杀人"))
				assert(s.hand[p] == [card("P3-S38"),card("M1-07")] and card("SP-133") in s.extra_deck[p])
				assert(s.pending_leave_triggers.is_empty() and s.removed[p].is_empty())
				s.mana_zone[p] = [WATER,WATER,FIRE]
				Ambush.flip(s,_cover(s,"P3-S08",p,1))
				PrintDuel.resolve(_option(s,"舍弃对方牌库顶三张"))
				assert(s.graveyard[1-p].size() == 3 and s.deck[1-p].size() == 5)

func _pang_tong() -> void:
	for blocked: bool in [false,true]:
		var s := _state()
		if blocked: s.extra_deck[1].append(card("M14-70"))
		var spell := card("P1-92")
		if blocked: s.graveyard[0] = [spell]
		else: s.deck[0][4] = spell
		s.hand[0] = [card("M2-93"),card("P3-S38")]
		var target := UnitInstance.new(card("P3-S06"),1,0,ATK)
		assert(s.boards[1].place_unit(target,ATK,0))
		_cover(s,"P3-S16",1)
		var old_dp := target.current_dp
		var old_ap := target.current_ap
		# 911.2 不能同时铺三张圣域。仍铺满三格，测试庞统结界时不另占魔法位。
		for i in 3: assert(s.boards[0].place_magic(card(["G1-18","G1-26","G1-38"][i]),i))
		Ambush.flip(s,_cover(s,"P3-S15"))
		if not blocked: PrintDuel.resolve(_option(s,"抽五张牌"))
		assert(PrintDuel.leave_trigger_options(s).size() == 2)
		PrintDuel.resolve(_option(s,"墓地 驱虫" if blocked else "手牌 驱虫"))
		assert(s.deck[0].size() == (6 if blocked else 1) and spell not in s.hand[0] and s.graveyard[0].is_empty())
		assert(target.current_dp == old_dp-4 and target.current_ap == old_ap-4)
		assert(target.attached_enchantments.size() == 1 and target.attached_arms.is_empty())
		assert(s.leave_field(target,s.graveyard[1]))
		assert(s.graveyard[0] == [spell] and target.attached_enchantments.is_empty())

func _machine_placements() -> void:
	var huang := card("P3-S14")
	assert(huang.total_cost == 4 and "策士" in huang.subtypes)
	var machines: Array[String] = []
	for c: CardData in CardDatabase.get_all_cards():
		if not c.is_extra_deck or "机械" not in c.subtypes: continue
		for p in 2:
			var s := _state(p)
			s.mana_zone[p] = [WIND,WIND,c.primary_element,EARTH]
			s.extra_deck[p].append_array([c,card("P3-S19")])
			s.extra_deck[1-p].append_array([card("M14-70"),card("M9-23")])
			Ambush.flip(s,_cover(s,huang.id,p))
			PrintDuel.resolve(_option(s,"抽五张牌"))
			var opts := PrintDuel.leave_trigger_options(s)
			assert(opts.size() == 6 and not str(opts.keys()).contains("关索"),c.id)
			var another := _option(s,"防守区2")
			PrintDuel.resolve(_option(s,"攻击区2"))
			PrintDuel.resolve(another)
			var placed: UnitInstance = s.boards[p].attack_slots[1]
			assert(placed and placed.card_data == c and not placed.face_down and placed.entered_turn == s.current_turn,c.id)
			assert(s.boards[p].defense_slots[1] == null and s.extra_deck[p] == [card("P3-S19")])
			assert(not s.spirit_used(p) and s.hand[p].size() == 5 and s.mana_zone[p].size() == 4)
		machines.append(c.id)
	for id in ["G2-113","M10-14","M10-15","M14-09","P3-S06","P3-S10","P3-S23","P3-S31"]:
		assert(id in machines,id)
	# 官网 L329。加农炮改为元素，风属性法力足额也不能由黄月英放置。
	var cannon := card("M9-23")
	assert(cannon.is_extra_deck and "元素" in cannon.subtypes and cannon.id not in machines)
	for p in 2:
		var invalid := _state(p)
		invalid.mana_zone[p] = [WIND,WIND,WIND,EARTH]
		invalid.extra_deck[p].append(cannon)
		Ambush.flip(invalid,_cover(invalid,huang.id,p))
		PrintDuel.resolve(_option(invalid,"抽五张牌"))
		assert(PrintDuel.leave_trigger_options(invalid).is_empty() and invalid.extra_deck[p] == [cannon])
	for mana: Array in [[WIND,WIND,FIRE],[WIND,FIRE,FIRE,EARTH],[WIND,WIND,WATER,EARTH]]:
		var s := _state()
		s.mana_zone[0] = mana
		s.extra_deck[0].append(card("P3-S06"))
		Ambush.flip(s,_cover(s,huang.id))
		PrintDuel.resolve(_option(s,"抽五张牌"))
		assert(s.hand[0].size() == 5 and s.extra_deck[0] == [card("P3-S06")])
		assert(PrintDuel.leave_trigger_options(s).is_empty())
	var s := _state()
	s.mana_zone[0] = [WIND,WIND,FIRE,EARTH]
	s.extra_deck[0].append_array([card("P3-S06"),card("P3-S10"),card("P3-S23")])
	assert(s.boards[0].place_unit(UnitInstance.new(card("P3-S23"),0,1,ATK),ATK,1))
	Ambush.flip(s,_cover(s,huang.id))
	PrintDuel.resolve(_option(s,"不发动"))
	var labels := str(PrintDuel.leave_trigger_options(s).keys())
	assert("火兽" in labels and "流马" not in labels and "速射连弩" not in labels)
	PrintDuel.resolve(_option(s,"不发动"))
	assert(s.extra_deck[0].size() == 4 and s.hand[0].is_empty())
	print("PASS 黄月英 placed each of %d extra machines for both seats and rejected illegal choices" % machines.size())

func _guan_suo() -> void:
	var s := _state()
	s.extra_deck[0].push_front(card("P3-S19"))
	s.extra_deck[1].append(card("M14-70"))
	s.mana_zone[0] = [WIND,WIND,EARTH,EARTH]
	Ambush.flip(s,_cover(s,"P3-S13"))
	PrintDuel.resolve(_option(s,"抽五张牌"))
	PrintDuel.resolve(_option(s,"关索 · 攻击区1"))
	assert(s.boards[0].attack_slots[0].card_data == card("P3-S19") and s.extra_deck[0].is_empty())
	assert(s.pending_leave_triggers[0].card.id == "P3-S13")
	s = _state()
	s.extra_deck[0].append(card("P3-S19"))
	s.hand[0] = [card("P1-39")]
	s.mana_zone[0] = [WIND,WIND,EARTH,EARTH,WATER,FIRE]
	assert(PrintDuel.deploy(s,0,card("P1-39"),DEF,0,true))
	PrintDuel.resolve(_option(s,"关索 · 防守区2"))
	assert(s.boards[0].defense_slots[1].card_data == card("P3-S19") and s.extra_deck[0] == [card("SP-133")])
	assert(s.pending_leave_triggers.is_empty())

func _combat() -> void:
	for blocked: bool in [true,false]:
		var s := _state(1)
		s.mana_zone[0] = [FIRE,WATER,EARTH]
		if blocked: s.extra_deck[1].append(card("M14-70"))
		var u := _cover(s,"P3-S29")
		var attacker := UnitInstance.new(card("M1-07"),1,0,ATK)
		assert(s.boards[1].place_unit(attacker,ATK,0))
		assert(CombatResolver.resolve_combat(s,attacker,Enums.TargetType.DEFENSE_ZONE,0).success)
		assert(not u.face_down and u.card_data in s.graveyard[0])
		if not blocked: PrintDuel.resolve(_option(s,"抽五张牌"))
		PrintDuel.resolve(_option(s,"对手 · 6 点伤害"))
		assert(s.player_hp[1] == 24 and s.hand[0].size() == (0 if blocked else 5))

func _placement_rule() -> void:
	var s := _state()
	var burrow := card("M14-70")
	s.extra_deck[0].append(burrow)
	s.mana_zone[0] = [EARTH,WIND]
	assert(PrintDuel.zone_activation_options(s,0,burrow,"extra").is_empty())
	s.mana_zone[0].append(EARTH)
	assert(s.begin_priority_window(1))
	assert(not s.pass_response_priority(1))
	var actions := Responses.activated_effect_options(s,0)
	assert(actions.size() == 1 and actions[0].immediate and actions[0].card == burrow)
	var opts: Dictionary = actions[0].options
	assert(opts.size() == 1)
	PrintDuel.resolve(opts.values()[0])
	PrintDuel.resolve(opts.values()[0])
	assert(burrow not in s.extra_deck[0] and s.boards[0].magic_slots.count(burrow) == 1)
	assert(s.effect_chain.items.is_empty() and s.effect_chain.consecutive_passes == 0)
	s.extra_deck[0].append(burrow)
	assert(PrintDuel.zone_activation_options(s,0,burrow,"extra").is_empty())

func _burrow_attack() -> void:
	var s := _state()
	var b := s.boards[1]
	var burrow := card("M14-70")
	s.extra_deck[1].append(burrow)
	var spider := _cover(s,"SP-160",1,1)
	assert(not PrintDuel.ExtraRules.queue_burrow_attack(s,1))
	s.extra_deck[1].erase(burrow)
	# 第二格应是普通持续魔法。M2-93 现在需要宿主，送墓还会排入治疗事件。
	assert(b.place_magic(burrow,0) and b.place_magic(card("G1-26"),1))
	assert(b.magic_effect_target(0) == null and not b.is_slot_empty(Enums.ZoneType.MAGIC_ZONE,0))
	Ambush.flip(s,_cover(s,"SP-112"))
	var labels := str(PrintDuel.leave_trigger_options(s).keys())
	assert("潜穴吞食" not in labels and "魔法2" in labels)
	PrintDuel.resolve(_option(s,"魔法2"))
	assert(b.magic_slots == [burrow,null,null])
	assert(PrintDuel.ExtraRules.queue_burrow_attack(s,1))
	PrintDuel.resolve(_option(s,"保留盖放"))
	assert(spider.face_down)
	s.mana_zone[1] = [EARTH,EARTH]
	var attacker := UnitInstance.new(card("M1-07"),0,0,ATK)
	assert(s.boards[0].place_unit(attacker,ATK,0))
	assert(CombatResolver.resolve_combat(s,attacker,Enums.TargetType.DEFENSE_ZONE,1).success)
	assert(not spider.face_down and s.hand[1].size() == 1 and s.player_hp[0] == 27)

func _ui_flip() -> void:
	var s := set_state()
	s.mana_zone[0] = [WIND,WIND,EARTH,WATER]
	s.extra_deck[0] = [card("SP-133"),card("P3-S31"),card("P3-S06")]
	s.extra_deck[1] = [card("M14-70")]
	s.deck[0] = [card("M1-07"),card("M1-08"),card("M1-09"),card("M1-10"),card("M1-11")]
	var u := _cover(s,"P3-S14")
	arena._refresh_ui()
	await frame()
	await press(arena.p0_def_slots[0])
	await press(button(arena.activation_panel,"翻开埋伏"))
	assert(u.face_down and "黄月英" not in arena._effect_chain_summary() and s.pending_leave_triggers.is_empty())
	await both_pass()
	assert(not u.face_down and s.hand[0].is_empty())
	await press(button(arena,"抽五张牌"),true)
	assert(s.hand[0].size() == 5 and s.removed[0] == [card("SP-133")])
	await press(button(arena,"木牛 · 防守区2"))
	assert(s.boards[0].defense_slots[1].card_data == card("P3-S31"))
	assert(s.extra_deck[0] == [card("P3-S06")] and not s.spirit_used(0))
	assert(not arena.effect_choice_open and not arena.response_window_running)

func _ui_second_seat() -> void:
	var s := set_state()
	s.mana_zone[1] = [FIRE,FIRE,WIND]
	s.graveyard[1] = [card("P3-S38")]
	s.extra_deck[1] = [card("SP-133")]
	s.deck[1] = [card("M1-07")]
	Ambush.reveal(s,_cover(s,"P3-S05",1))
	arena._refresh_ui()
	await frame()
	await press(button(arena,"保留三国演义"))
	await press(button(arena,"收回 借刀杀人"),true)
	assert(s.hand[1] == [card("P3-S38"),card("M1-07")] and s.extra_deck[1] == [card("SP-133")])
	assert(s.pending_leave_triggers.is_empty() and not arena.effect_choice_open)

func _ui_attack() -> void:
	var s := set_state()
	var attacker := UnitInstance.new(card("M1-07"),0,0,ATK)
	assert(s.boards[0].place_unit(attacker,ATK,0))
	assert(s.boards[1].place_magic(card("M14-70"),2))
	s.mana_zone[1] = [EARTH,EARTH]
	s.deck[1] = [card("M1-07")]
	var target := _cover(s,"P3-S16",1)
	var spider := _cover(s,"SP-160",1,1)
	arena._refresh_ui()
	await frame()
	arena._resolve_player_attack(arena.p0_atk_slots[0],Enums.TargetType.DEFENSE_ZONE,0)
	for stage: String in ["before","first"]:
		for p in 2:
			assert(s.pending_combat.get("stage") == stage)
			assert(spider.face_down and target.face_down and s.pending_leave_triggers.is_empty())
			await pass_priority(p)
	await frame()
	assert(spider.face_down and target.face_down and s.pending_leave_triggers.size() == 1)
	await press(button(arena,"翻开西游 · 防守区2"))
	await press(button(arena,"对手受 3 点伤害"))
	assert(not spider.face_down and target.face_down and s.hand[1].size() == 1 and s.player_hp[0] == 27)
	await pass_priority(0)
	await pass_priority(1)
	await frame()
	assert(not target.face_down and s.pending_leave_triggers.is_empty() and s.pending_combat.is_empty())
