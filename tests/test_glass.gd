extends SceneTree
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE

func c(n: int) -> CardData:
	return CardDatabase.get_card("M1-%02d" % n)

func _init() -> void:
	CardDatabase.initialize()
	var s := GameState.new()
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	s.mana_zone[0] = [2,2,0,0]
	s.deck[0] = [c(1),c(2),c(50),c(3),c(51)]
	s.deck[1] = [c(4)]
	s.hand[0] = [c(52)]
	assert(PrintDuel.deploy(s,0,c(52),ATK,0,true))
	var options := PrintDuel.entry_options(s,s.boards[0].attack_slots[0])
	assert(options.size()==1)
	PrintDuel.resolve(options.values()[0])
	assert(s.hand[0]==[c(50)] and s.deck[0].size()==4 and c(51) in s.deck[0])
	assert(PrintDuel.deploy(s,0,c(50),ATK,1))
	assert(not s.has_instant(0,c(22)))
	var fish := UnitInstance.new(c(17),0,0,DEF)
	s.boards[0].place_unit(fish,DEF,0)
	assert(s.has_instant(0,c(22)))
	var victim := UnitInstance.new(c(7),1,1,ATK)
	s.boards[1].place_unit(victim,ATK,1)
	victim.record_attack()
	var move := PrintDuel.entry_options(s,UnitInstance.new(c(54),0,2,ATK))
	assert(move.size()==4 and move.keys()[-1].begins_with("不发动"))
	PrintDuel.resolve(move.values()[0])
	assert(s.boards[1].defense_slots[0]==victim and not victim.can_attack())
	PrintDuel.resolve(PrintDuel.entry_options(s,UnitInstance.new(c(55),0,2,ATK)).values()[0])
	assert(s.hand[1]==[c(7)])
	s.boards[1].place_magic(c(114),0)
	PrintDuel.resolve(PrintDuel.entry_options(s,UnitInstance.new(c(53),0,2,ATK)).values()[0])
	assert(s.hand[1].has(c(114)))
	TurnSteps.end_turn(s)
	assert(s.turn_start_order_player() == 0 and s.pending_turn_start.size() == 2)
	assert(s.hand[0].is_empty() and s.deck[1] == [c(4)])
	# 两张强制回手都等待控制者排序，选第二张时不得被原来格位的遍历顺序覆盖。
	PrintDuel.resolve(s.turn_start_options().values()[1])
	assert(s.hand[0] == [c(50),c(52)] and s.deck[1].size() == 1)
	TurnSteps.pass_start(s)
	assert(s.hand[0].has(c(50)) and s.hand[0].has(c(52)) and s.boards[0].defense_slots[0]==fish)
	print("PASS glass search, movement, returns and conditional instant")
	quit()
