extends SceneTree

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	CardDatabase.initialize()
	_fairy()
	_alexander()
	_empress()
	_beast()
	_ghost()
	_fisher()
	_bear()
	_hela()
	_plant()
	_lucifer()
	print("PASS fantasy archive, two-spell banish, permanent counters, legal revival, paid draw")
	quit()

func _c(id: String) -> CardData:
	var c := CardDatabase.get_card(id)
	assert(c,id)
	return c

func _state(id: String, mana: Array) -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.current_turn = 7
	s.current_phase = Enums.Phase.ACTION
	s.active_player_id = 0
	s.mana_zone[0] = mana.duplicate()
	for p in 2: s.deck[p] = [_c("M1-03"),_c("M1-07")]
	var unit := UnitInstance.new(_c(id),0,0,Enums.ZoneType.ATTACK_ZONE)
	assert(s.boards[0].place_unit(unit,Enums.ZoneType.ATTACK_ZONE,0))
	return s

func _opts(s: GameState) -> Dictionary:
	return PrintDuel.activation_options(s,s.boards[0].attack_slots[0])

func _queue(s: GameState, needle: String = "") -> void:
	var u: UnitInstance = s.boards[0].attack_slots[0]
	var opts := _opts(s)
	for label: String in opts:
		if not needle.is_empty() and needle not in label: continue
		assert(s.queue_chain_effect(0,u.card_data,"field",label,opts[label],s.effect_chain.is_open,u))
		return
	assert(false,"缺少 "+u.card_data.id+" 起动选项 "+needle)

func _resolve(s: GameState) -> void:
	assert(not s.pass_response_priority(1) and s.pass_response_priority(0))
	var choices := PrintDuel.resolve(s.pop_chain_effect().effect)
	while not choices.is_empty(): choices = PrintDuel.resolve(choices.values()[0])
	s.finish_chain_resolution()

func _fairy() -> void:
	for hand: bool in [true,false]:
		var s := _state("M11-13",[2,2,0,0])
		s.graveyard[0] = [_c("M1-122"),_c("M1-122")]
		s.hand[0] = [_c("M3-04")]
		s.extra_deck[0] = [_c("M12-07"),_c("M11-08")]
		assert(_opts(s).size() == 1)
		s.extra_deck[0].append(_c("M11-14"))
		assert(_opts(s).size() == 2)
		_queue(s,"从手牌" if hand else "M11-14")
		assert(s.removed[0].is_empty() and _c("M3-04").card_name not in s.effect_chain.items[0].label)
		_resolve(s)
		assert(s.removed[0].size() == 2 and s.graveyard[0].is_empty())
		assert(s.boards[0].defense_slots[0].card_data.id == ("M3-04" if hand else "M11-14"))
		assert(s.hand[0].is_empty() == hand and not s.has_summoned_spirit_this_turn)

func _alexander() -> void:
	for behind: bool in [true,false]:
		var s := _state("M9-27",[3,3,4])
		s.extra_deck[0] = [_c("M9-28"),_c("M11-14")]
		assert(_opts(s).is_empty())
		if behind:
			s.mana_zone[0] = []
			s.mana_zone[1] = [4]
		else: s.mana_zone[0].append(4)
		assert(_opts(s).size() == 1)
		_queue(s)
		assert(s.extra_deck[0].size() == 2)
		_resolve(s)
		assert(s.boards[0].defense_slots[0].card_data.id == "M9-28" and _opts(s).is_empty())

func _zone(s: GameState, id: String) -> Dictionary:
	return PrintDuel.zone_activation_options(s,0,_c(id),"hand" if id == "M12-28" else "extra_deck")

func _rule(s: GameState, id: String) -> void:
	var was_open := s.effect_chain.is_open
	var opts := _zone(s,id)
	assert(opts.size() == 1,id+str(opts.keys()))
	var action: Callable = opts.values()[0]
	assert(EffectChain.is_immediate_rule(action))
	var choices := PrintDuel.resolve(action)
	assert(not choices.is_empty())
	PrintDuel.resolve(choices.values()[0])
	assert(s.boards[0].defense_slots[0].card_data.id == id)
	assert(s.effect_chain.is_open == was_open and s.has_priority(0) and not s.has_summoned_spirit_this_turn)

func _empress() -> void:
	var s := _state("M1-03",[3,3])
	s.hand[0] = [_c("M12-28"),_c("M1-147"),_c("M9-07")]
	assert(_zone(s,"M12-28").is_empty())
	s.mana_zone[0].append(1)
	_rule(s,"M12-28")
	assert(s.graveyard[0] == [_c("M1-147")] and s.hand[0] == [_c("M9-07"),_c("M1-03")])
	assert(s.deck[0] == [_c("M1-07")])
	s.hand[0].append_array([_c("M12-28"),_c("M1-147")])
	assert(_zone(s,"M12-28").is_empty())

func _beast() -> void:
	var s := _state("M1-03",[3,3,1])
	s.extra_deck[0] = [_c("SP-97")]
	s.graveyard[0] = [_c("M9-27"),_c("M1-01"),_c("M2-36")]
	assert(_zone(s,"SP-97").is_empty())
	s.active_player_id = 1
	assert(s.begin_priority_window(0))
	_rule(s,"SP-97")
	assert(s.graveyard[0] == [_c("M9-27"),_c("M1-01")] and s.extra_deck[0].is_empty())
	assert(s.deck[0] == [_c("M1-03"),_c("M1-07"),_c("M2-36")] and s.removed[0].is_empty())

func _ghost() -> void:
	var s := _state("M9-05",[])
	s.extra_deck[0] = [_c("M11-52")]
	s.graveyard[0] = [_c("M11-51"),_c("M1-122")]
	assert(_zone(s,"M11-52").is_empty())
	s.graveyard[0].append(_c("M1-122"))
	s.boards[0].attack_slots[0].face_down = true
	assert(_zone(s,"M11-52").is_empty())
	s.boards[0].attack_slots[0].face_down = false
	var stale: Callable = _zone(s,"M11-52").values()[0]
	s.graveyard[0].pop_back()
	assert(PrintDuel.resolve(stale).is_empty() and s.removed[0].is_empty())
	s.graveyard[0].append(_c("M1-122"))
	_rule(s,"M11-52")
	assert(s.removed[0] == [_c("M11-51"),_c("M1-122"),_c("M1-122")])
	assert(s.extra_deck[0].is_empty() and s.graveyard[0].is_empty())

func _fisher() -> void:
	for missing: bool in [false,true]:
		var s := _state("M11-16",[2,2,1])
		s.extra_deck[0] = [_c("M11-08"),_c("M9-07")]
		s.graveyard[0] = [_c("M1-122"),_c("M1-122")]
		assert(_opts(s).is_empty())
		s.mana_zone[0].append(1)
		s.graveyard[0].pop_back()
		s.graveyard[1] = [_c("M1-122")]
		assert(_opts(s).is_empty())
		s.graveyard[0].append(_c("M1-122"))
		assert(_opts(s).size() == 1)
		_queue(s)
		assert(s.removed[0].is_empty() and s.extra_deck[0].size() == 2)
		if missing: s.graveyard[0].pop_back()
		_resolve(s)
		assert(s.graveyard[1].size() == 1 and s.graveyard[0].is_empty())
		assert(s.removed[0].size() == (1 if missing else 2))
		assert(s.extra_deck[0].size() == (2 if missing else 1))
		if not missing: assert(s.boards[0].defense_slots[0].card_data.id == "M11-08")

func _bear() -> void:
	var s := _state("M11-30",[])
	var u: UnitInstance = s.boards[0].attack_slots[0]
	s.graveyard[0] = [_c("M1-03")]
	assert(_opts(s).is_empty())
	s.graveyard[1] = [_c("M1-04"),_c("M1-140")]
	_queue(s,"M1-140")
	_resolve(s)
	assert(s.removed[1] == [_c("M1-140")] and s.removed[0].is_empty())
	assert(u.current_ap == 4 and u.current_dp == 4 and _opts(s).is_empty())
	TurnSteps.end_turn(s)
	TurnSteps.pass_start(s)
	assert(u.current_ap == 4 and u.current_dp == 4)
	assert(s.begin_priority_window(0) and _opts(s).is_empty())

func _hela() -> void:
	var s := _state("M13-02",[0,5,5])
	s.graveyard[0] = [_c("G2-164"),_c("M12-30"),_c("M10-17")]
	assert(_opts(s).is_empty())
	s.mana_zone[0] = [0,0,3,3]
	assert(_opts(s).is_empty())
	s.mana_zone[0] = [0,0,5,5]
	assert(_opts(s).size() == 1)
	_queue(s)
	_resolve(s)
	assert(s.boards[0].defense_slots[0].card_data.id == "G2-164" and s.graveyard[0].size() == 2)
	assert(not s.has_summoned_spirit_this_turn)

func _plant() -> void:
	for from_hand: bool in [false,true]:
		var s := _state("M13-42",[4,4,3,3])
		var target := _c("M9-25" if from_hand else "SP-143")
		var source := s.hand[0] if from_hand else s.extra_deck[0]
		source.append(target)
		s.graveyard[0] = [_c("M13-03"),_c("M1-122")]
		assert(_opts(s).is_empty())
		s.graveyard[0].append(_c("M11-01"))
		if from_hand:
			s.mana_zone[0] = [4,4,3,2]
			assert(_opts(s).is_empty())
			s.mana_zone[0] = [4,4,3,3]
		_queue(s)
		if from_hand: assert(target.card_name not in s.effect_chain.items[0].label)
		_resolve(s)
		assert(source.is_empty() and s.boards[0].defense_slots[0].card_data == target)
		assert(s.removed[0] == [_c("M11-01")] and s.graveyard[0].size() == 2)
	var s := _state("M13-42",[4,4,3,3])
	s.graveyard[0] = [_c("M11-01"),_c("M9-25")]
	assert(_opts(s).is_empty())
	s.hand[0] = [_c("M9-25")]
	_queue(s,"M11-01")
	s.graveyard[0].erase(_c("M11-01"))
	_resolve(s)
	assert(s.hand[0].size() == 1 and s.removed[0].is_empty() and s.boards[0].face_up_units().size() == 1)

func _lucifer() -> void:
	for mode: String in ["墓地","手牌","失去目标","保留魔法","同槽换牌"]:
		var s := _state("M13-43",[5,5])
		s.graveyard[1] = [_c("M9-25")]
		s.graveyard[0] = [_c("M1-98"),_c("M1-01")]
		assert(s.boards[1].place_magic(_c("M1-140"),0))
		assert(_opts(s).is_empty())
		var source := s.hand[0] if mode == "手牌" else s.graveyard[0]
		source.append(_c("M9-25"))
		_queue(s,"不破坏" if mode == "保留魔法" else "破坏对方")
		assert(s.deck[0].size() == 2 and s.removed[0].is_empty())
		if mode == "失去目标": source.erase(_c("M9-25"))
		if mode == "同槽换牌":
			s.boards[1].remove_magic(0)
			assert(s.boards[1].place_magic(_c("M1-140"),0))
		_resolve(s)
		if mode == "失去目标":
			assert(s.hand[0].is_empty() and s.deck[0].size() == 2 and s.removed[0].is_empty())
		else:
			assert(s.removed[0] == [_c("M9-25")] and s.hand[0] == [_c("M1-03")])
		assert((s.boards[1].magic_slots[0] == null) == (mode in ["墓地","手牌"]))
