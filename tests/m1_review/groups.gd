extends SceneTree

## 组合校验只使用引擎的搭载、移动、变幻、防守与离场入口。
const Groups := preload("res://core/VehicleGroups.gd")
const Shift := preload("res://core/PrintShift.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE

func _init() -> void:
	run.call_deferred()

func state() -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	s.current_turn = 7
	s.active_player_id = 0
	return s

func card(id: String) -> CardData:
	var c := CardDatabase.get_card(id)
	assert(c,id)
	return c

func put(s: GameState, id: String, slot: int = 0, side: int = 0, zone: Enums.ZoneType = ATK) -> UnitInstance:
	var unit := UnitInstance.new(card(id),side,slot,zone)
	assert(s.boards[side].place_unit(unit,zone,slot))
	return unit

func run() -> void:
	CardDatabase.initialize()
	test_conditions()
	test_bonuses()
	test_formation()
	test_detach()
	test_rescue()
	test_extra_passengers()
	test_defense()
	test_shift()
	print("PASS M1 · 组群、搭载、解放、替换、乘员去向与防守次数")
	quit()

func test_conditions() -> void:
	var s := state()
	var ship := put(s,"M1-23")
	var sailor := put(s,"M1-27",1)
	var other := put(s,"M1-27",2)
	var ally := put(s,"M1-31",1,0,DEF)
	assert(not Groups.can_attach(s,ship,ally.card_data,ally))
	assert(not Groups.attach(s,ship,ally.card_data,ally) and s.boards[0].defense_slots[1] == ally)
	var options := PrintDuel.activation_options(s,ship)
	assert(options.size() == 2)
	PrintDuel.resolve(options.values()[1])
	assert(s.boards[0].attack_slots[1] == sailor and s.boards[0].attack_slots[2] == null)
	assert(not Groups.can_attach(s,ship,sailor.card_data,sailor))
	PrintDuel.resolve(options.values()[0])
	assert(Groups.passenger(ship,0) == other and ship.mounted_spirits.size() == 1)
	var holy := put(s,"S3-06",0,0,DEF)
	assert(not Groups.can_attach(s,holy,sailor.card_data,sailor))
	assert(Groups.can_attach(s,holy,card("G1-50")))
	var imposed := CardData.new()
	CardDatabase._populate_print_card(imposed,{"id":"TEST-1","name":"组群验证","type":"载具","ap":4,"dp":4,
		"effect":"场上唯一 『机械』和『海盗』载具（∞）"},"")
	var synthetic := UnitInstance.new(imposed,0,2,DEF)
	assert(s.boards[0].place_unit(synthetic,DEF,2))
	assert(synthetic.card_data.boarding_capacity > 60)
	assert(not Groups.can_attach(s,synthetic,sailor.card_data,sailor))
	assert(Groups.can_attach(s,synthetic,card("M1-21")))
	var choice := CardData.new()
	CardDatabase._populate_print_card(choice,{"id":"TEST-2","name":"组群验证乙","type":"载具","ap":4,"dp":4,
		"effect":"「海底人」或「谋士」载具(2)"},"")
	assert(Groups.matches(UnitInstance.new(choice),card("M1-31")))
	assert(not Groups.matches(UnitInstance.new(choice),card("M1-27")))

func test_bonuses() -> void:
	var s := state()
	var ship := put(s,"M1-23")
	var sailor := put(s,"M1-27",1)
	ship.current_dp -= 1
	sailor.current_dp -= 1
	sailor.record_attack()
	assert(Groups.attach(s,ship,sailor.card_data,sailor))
	assert([ship.current_ap,ship.current_dp,ship.max_dp] == [5,3,4])
	Groups.refresh(s)
	assert([ship.current_ap,ship.current_dp,ship.max_dp] == [5,3,4])
	assert(Groups.release(s,ship,0,DEF,1))
	assert([ship.current_ap,ship.current_dp,ship.max_dp] == [4,2,3])
	assert(s.boards[0].defense_slots[1] == sailor and sailor.current_dp == 2 and not sailor.can_attack())
	var foe := put(s,"M1-06",0,1)
	assert(CombatResolver.preview_attack(s,ship,Enums.TargetType.PLAYER,0).damage_dealt == 0)
	assert(foe.current_dp == 3)
	var jaw := put(s,"M1-38",2)
	assert(Groups.attach(s,jaw,card("M1-21")))
	assert(jaw.current_ap == 6)
	assert(Groups.release(s,jaw,0,DEF,0) and jaw.current_ap == 4)

func test_formation() -> void:
	var s := state()
	var ship := put(s,"M1-30")
	var dono := put(s,"M1-31",1)
	var lance := put(s,"M1-32",2)
	assert(dono.current_dp == 5 and lance.current_ap == 4)
	assert(s.blocks_effect_move(dono,1) and not s.blocks_effect_move(dono,0))
	assert(Groups.attach(s,ship,dono.card_data,dono))
	assert(Groups.attach(s,ship,lance.card_data,lance))
	assert(Groups.members(ship) == [ship.card_data,dono.card_data,lance.card_data])
	assert(ship.current_dp == 7 and ship.current_ap == 6)
	assert(dono.current_ap == 3 and dono.current_dp == 5 and lance.current_ap == 4 and lance.current_dp == 6)
	assert(not s.boards[0].allows_unit(dono.card_data))
	assert(s.blocks_effect_move(ship,1) and not s.blocks_effect_move(ship,0))
	var advisor := put(s,"M1-33",1)
	assert(ship.current_ap == 7 and ship.current_dp == 8)
	s.leave_field(advisor,s.hand[0])
	assert(ship.current_ap == 6 and ship.current_dp == 7)
	var enemy := put(s,"M1-06",0,1,DEF)
	var hit := CombatResolver.resolve_combat(s,ship,Enums.TargetType.DEFENSE_ZONE,0,null,false)
	assert(hit.success and hit.counter_damage_to_attacker == 0 and hit.piercing_damage_dealt == 3)
	assert(s.graveyard[1].has(enemy.card_data) and s.player_hp[1] == 27)

func test_detach() -> void:
	for destination: String in ["hand","deck","removed","grave"]:
		var s := state()
		var ship := put(s,"M1-24")
		var sailor := card("M1-27")
		assert(Groups.attach(s,ship,sailor))
		var pile: Array = {"hand":s.hand[0],"deck":s.deck[0],"removed":s.removed[0],"grave":s.graveyard[0]}[destination]
		s.leave_field(ship,pile)
		assert(pile.has(sailor) and pile.has(ship.card_data) and pile.size() == 2)
		assert(ship.mounted_spirits.is_empty() and ship.mounted_units.is_empty())
		if destination != "grave": assert(s.graveyard[0].is_empty())

func test_rescue() -> void:
	for decision: String in ["yes","no","hand"]:
		var s := state()
		var ship := put(s,"M1-28")
		assert(Groups.attach(s,ship,card("M1-31")))
		s.deck[0] = [card("M1-04")]
		if decision == "hand":
			s.leave_field(ship,s.hand[0])
			assert(s.hand[0].size() == 2 and s.deck[0].size() == 1 and s.pending_leave_triggers.is_empty())
			continue
		s.leave_field(ship,s.graveyard[0],null,false,true)
		assert(s.pending_leave_triggers.size() == 1)
		var options := PrintDuel.leave_trigger_options(s)
		assert(options.size() == 2)
		var chosen: Callable = options.values()[0 if decision == "yes" else 1]
		PrintDuel.resolve(chosen)
		PrintDuel.resolve(chosen)
		assert(s.pending_leave_triggers.is_empty())
		if decision == "yes":
			assert(s.hand[0] == [card("M1-31"),card("M1-04")] and s.deck[0].is_empty())
		else:
			assert(s.graveyard[0].size() == 2 and s.hand[0].is_empty() and s.deck[0].size() == 1)

func test_extra_passengers() -> void:
	var s := state()
	var ship := put(s,"M1-38")
	assert(Groups.attach(s,ship,card("M2-16")))
	assert(Groups.attach(s,ship,card("M3-25")))
	s.deck[0] = [card("M1-17")]
	s.leave_field(ship,s.graveyard[0],null,false,true)
	assert(s.pending_leave_triggers.size() == 2)
	PrintDuel.resolve_ai_leave_triggers(s,-1)
	assert(s.hand[0] == [card("M1-17"),card("M3-25")])
	assert(s.graveyard[0].has(card("M2-16")) and not s.graveyard[0].has(card("M3-25")))

func test_defense() -> void:
	var s := state()
	var guard := put(s,"M1-38",0,1,DEF)
	var unit := put(s,"M1-03",1,1,DEF)
	assert(Groups.attach(s,guard,unit.card_data,unit))
	assert(Groups.attach(s,guard,card("M1-03")))
	var left := put(s,"M1-07",2,1,DEF)
	for i in 3:
		var attacker := put(s,"M1-65",i)
		var options := CombatResolver.defense_candidates(s,attacker,Enums.TargetType.DEFENSE_ZONE,2)
		assert(options.has(guard) == (i < 2))
		var hit := CombatResolver.resolve_combat(s,attacker,Enums.TargetType.DEFENSE_ZONE,2,guard,false)
		assert(hit.success and (hit.target_unit == guard) == (i < 2))
	assert(unit.has_defended_this_turn and left.current_dp < left.max_dp)
	var synthetic := CardData.new("TEST-3","连守",Enums.CardType.BATTLE_SPIRIT,Enums.Element.EARTH,8,3,8)
	synthetic.has_defense = true
	synthetic.effect_text = "防守 防守 防守 防守 防守\n另行卡文"
	var five := UnitInstance.new(synthetic,0)
	for i in 5:
		assert(Groups.can_defend(s,five))
		Groups.record_defense(s,five)
	assert(not Groups.can_defend(s,five))
	five.reset_turn_flags()
	assert(Groups.can_defend(s,five))
	var guard2 := put(s,"M1-150",0,0,DEF)
	assert(s.boards[0].place_magic(card("M2-93"),0))
	s.boards[0].shield_targets[0] = guard2
	Groups.record_defense(s,guard2)
	assert(Groups.can_defend(s,guard2))
	Groups.record_defense(s,guard2)
	assert(not Groups.can_defend(s,guard2))

func test_shift() -> void:
	var s := state()
	var ship := put(s,"M1-29")
	var rider := card("M1-31")
	assert(Groups.attach(s,ship,rider))
	ship.current_dp -= 2
	var candidate := card("G2-23")
	s.hand[0] = [candidate]
	s.mana_zone[0] = [Enums.Element.WATER,Enums.Element.WATER,Enums.Element.WATER,Enums.Element.WATER,Enums.Element.WATER]
	var choices := Shift.choices(s,0,candidate)
	assert(choices.size() == 1)
	PrintDuel.resolve(choices.values()[0])
	var current: UnitInstance = s.boards[0].attack_slots[0]
	assert(current.card_data == candidate and current.mounted_spirits == [rider])
	assert(current.max_dp == candidate.defense_power+2 and current.current_dp == candidate.defense_power)
	assert(s.hand[0] == [ship.card_data] and s.graveyard[0].is_empty())
