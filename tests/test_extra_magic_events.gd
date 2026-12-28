extends SceneTree

func _init() -> void:
	CardDatabase.initialize()
	_tablet()
	var s := _state("M13-63")
	s.deck[0] = [CardDatabase.get_card("M1-01"),CardDatabase.get_card("M1-02")]
	assert(_put(s,0,"M13-10"))
	_choose(PrintDuel.leave_trigger_options(s),"抽二张牌")
	assert(s.hand[0].size() == 2 and s.extra_deck[0].is_empty() and s.boards[0].magic_slots[0].id == "M13-63")
	_chain(false)
	_chain(true)
	_chain_revive()
	_blade()
	print("PASS 额外魔法事件进场 · 汉谟拉比法典、暴蛇王绞灭之锁、光辉之圣剑")
	quit()

func _state(id: String) -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	s.extra_deck[0] = [CardDatabase.get_card(id)]
	return s

func _put(s: GameState, p: int, id: String) -> UnitInstance:
	var card := CardDatabase.get_card(id)
	s.hand[p].append(card)
	var options := PrintDuel.placement_options(s,p,card,s.hand[p])
	assert(not options.is_empty(),id)
	for label: String in options:
		if "攻击区1" not in label: continue
		PrintDuel.resolve(options[label])
		return s.boards[p].attack_slots[0]
	return null

func _choose(options: Dictionary, clue: String) -> Dictionary:
	for label: String in options:
		if clue in label:
			return PrintDuel.resolve(options[label])
	assert(false,"未找到 " + clue + " · " + str(options.keys()))
	return {}

func _tablet() -> void:
	var s := _state("M9-100")
	var relic := CardDatabase.get_card("M5-43")
	var other := CardDatabase.get_card("M1-01")
	s.deck[0] = [relic,relic,relic,relic,other,other,other,other,other,other,relic]
	assert(_put(s,1,"M11-06"))
	var choices := _choose(PrintDuel.leave_trigger_options(s),"检视牌库顶")
	assert(s.extra_deck[0].is_empty() and s.boards[0].magic_slots[0].id == "M9-100")
	assert(choices.size() == 5 and "第11张" not in str(choices.keys()))
	for i in 3:
		choices = _choose(choices,"第1张")
	assert(choices.is_empty() and s.stones[0] == [relic,relic,relic] and s.deck[0].size() == 8)
	s = _state("M9-100")
	for i in 6:
		s.add_stone(0,relic)
	assert(_put(s,1,"M11-06"))
	assert(PrintDuel.leave_trigger_options(s).is_empty() and s.extra_deck[0].size() == 1)

func _chain(from_grave: bool) -> void:
	var s := _state("M11-63")
	var victim := _put(s,1,"M11-47")
	assert(victim)
	if from_grave:
		var faridun := CardDatabase.get_card("M11-06")
		s.graveyard[0].append(faridun)
		assert(s.move_card_to_removed(0,faridun,"graveyard"))
	else:
		var faridun := _put(s,0,"M11-06")
		assert(s.leave_field(faridun,s.graveyard[0]))
	_choose(PrintDuel.leave_trigger_options(s),"结界于对方")
	assert(s.extra_deck[0].is_empty() and s.boards[0].magic_slots[0].id == "M11-63")
	assert(s.boards[0].shield_targets[0] == victim)

func _blade() -> void:
	var s := _state("M11-79")
	var host := _put(s,0,"M11-47")
	_choose(PrintDuel.leave_trigger_options(s),"结界于己方")
	assert(s.extra_deck[0].is_empty() and s.boards[0].magic_slots[0].id == "M11-79")
	assert(s.boards[0].shield_targets[0] == host)

func _chain_revive() -> void:
	var s := _state("M11-63")
	var victim := _put(s,1,"M11-47")
	var faridun := CardDatabase.get_card("M11-06")
	s.graveyard[0].append(faridun)
	_choose(PrintDuel.placement_options(s,0,faridun,s.graveyard[0]),"攻击区1")
	_choose(PrintDuel.leave_trigger_options(s),"结界于对方")
	assert(s.extra_deck[0].is_empty() and s.boards[0].shield_targets[0] == victim)
