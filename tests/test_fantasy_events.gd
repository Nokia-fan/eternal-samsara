extends SceneTree

const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	CardDatabase.initialize()
	_turn_end()
	_she()
	_extras()
	_protection()
	_field_stones()
	_da_vinci()
	_pi_seal()
	_poet_and_captain()
	print("PASS fantasy end phase, optional replacements, revive, immunity and suppressed triggers")
	quit()

func _c(id: String) -> CardData:
	var card := CardDatabase.get_card(id)
	assert(card,id)
	return card

func _state(mana: Array) -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.active_player_id = 0
	s.current_turn = 7
	s.current_phase = Enums.Phase.ACTION
	s.mana_zone[0] = mana.duplicate()
	s.deck[0] = [_c("M1-07"),_c("M1-03")]
	return s

func _unit(s: GameState, id: String, p: int = 0, slot: int = 0, zone: Enums.ZoneType = ATK) -> UnitInstance:
	var unit := UnitInstance.new(_c(id),p,slot,zone)
	assert(s.boards[p].place_unit(unit,zone,slot))
	return unit

func _pick(options: Dictionary, part: String) -> Dictionary:
	for label: String in options:
		if part in label: return PrintDuel.resolve(options[label])
	assert(false,"没有找到 "+part+" "+str(options.keys()))
	return {}

func _turn_end() -> void:
	var s := _state([4,4])
	var unit := _unit(s,"G2-132")
	s.deck[1] = [_c("M1-03")]
	TurnSteps.end_turn(s)
	TurnSteps.pass_start(s)
	assert(s.player_hp[1] == 28 and s.active_player_id == 1)
	s.heal_by_magic(1,2)
	assert(s.player_hp[1] == 28)
	TurnSteps.end_turn(s)
	TurnSteps.pass_start(s)
	assert(s.player_hp[1] == 26)
	unit.effects_suppressed_this_turn = true
	s.heal_by_magic(1,2)
	assert(s.player_hp[1] == 28)
	unit.effects_suppressed_this_turn = false
	s.player_hp[1] = 2
	TurnSteps.end_turn(s)
	TurnSteps.pass_start(s)
	assert(s.is_game_over and s.active_player_id == 0)
	s = _state([5,5])
	_unit(s,"M11-51")
	for i in 8: s.hand[1].append(_c("M1-01"))
	s.deck[1] = [_c("M1-07")]
	TurnSteps.end_turn(s)
	TurnSteps.pass_start(s)
	assert(s.removed[1].size() == 2 and s.hand[1].size() == 7 and _c("M1-07") in s.hand[1])

func _she() -> void:
	var s := _state([1])
	_unit(s,"M8-21")
	var ally := _unit(s,"M1-03",0,1)
	s.extra_deck[0] = [_c("M8-23")]
	assert(s.leave_field(ally,s.graveyard[0]))
	_pick(_pick(PrintDuel.leave_trigger_options(s),"移出"),"攻击区1")
	assert(s.removed[0] == [_c("M8-21")] and s.extra_deck[0].is_empty())
	var hero: UnitInstance = s.boards[0].attack_slots[0]
	assert(hero.card_data.id == "M8-23")
	PrintDuel.resolve_ai_leave_triggers(s)
	var foe := _unit(s,"M1-03",1)
	assert(s.leave_field(foe,s.graveyard[1],hero,false,true))
	assert(PrintDuel.leave_trigger_options(s).is_empty())
	s.mana_zone[0].append(1)
	for skip in [true,false]:
		foe = _unit(s,"M1-03",1)
		assert(s.leave_field(foe,s.graveyard[1],hero,false,true))
		s.used["prevent_player_dmg1"] = true
		_pick(PrintDuel.leave_trigger_options(s),"不发动" if skip else "物理伤害")
		assert(s.player_hp[1] == 30 - (0 if skip else foe.card_data.total_cost))

func _extras() -> void:
	for pair: Array in [["M10-17","M10-18"],["M10-19","M10-20"],["M8-20","M9-14"]]:
		var s := _state([2,2,1,1])
		var ally := _unit(s,pair[0])
		var foe := _unit(s,"M1-07",1)
		s.extra_deck[0] = [_c(pair[1])]
		assert(s.leave_field(ally,s.graveyard[0],ally,false,true))
		assert(s.pending_leave_triggers.is_empty())
		ally = _unit(s,pair[0])
		assert(s.leave_field(ally,s.graveyard[0],foe,false,true))
		_pick(PrintDuel.leave_trigger_options(s),"攻击区1")
		var incoming: UnitInstance = s.boards[0].attack_slots[0]
		assert(incoming.card_data.id == pair[1] and s.extra_deck[0].is_empty())
		PrintDuel.resolve_ai_leave_triggers(s)
		if pair[1] == "M10-18":
			assert(s.leave_field(incoming,s.graveyard[0]))
			_pick(_pick(PrintDuel.leave_trigger_options(s),"M10-17"),"防守区1")
			assert(s.deck[0].back().id == "M10-17" and s.boards[0].defense_slots[0].card_data.id == pair[1])
		if pair[1] == "M10-20":
			assert(PrintDuel.entry_options(s,foe).is_empty())
			incoming.effects_suppressed_this_turn = true
			assert(not PrintDuel.entry_options(s,foe).is_empty())

func _protection() -> void:
	var s := _state([])
	var defender := _unit(s,"M10-02",0,0,DEF)
	assert(defender.blocks_effect_move() and not defender.allows_enchant(0,_c("M1-112")))
	s.apply_damage_to_player(0,4)
	assert(s.player_hp[0] == 30)
	s.apply_damage_to_player(0,4,true)
	assert(s.player_hp[0] == 26)
	var scout := _unit(s,"M9-28")
	s.graveyard[0] = [_c("M1-03")]
	assert(not s.move_card_to_removed(0,_c("M1-03"),"graveyard"))
	scout.effects_suppressed_this_turn = true
	assert(s.move_card_to_removed(0,_c("M1-03"),"graveyard"))
	for id: String in ["M9-33","M9-55"]:
		var protected := _unit(s,id,0,1)
		assert(not protected.allows_effect(1,_c("M1-112")))
		assert(protected.allows_effect(0,_c("M1-112")))
		assert(s.leave_field(protected,s.graveyard[0]))

func _field_stones() -> void:
	var s := _state([2,0])
	var chef := _unit(s,"M8-35")
	var wu := _unit(s,"M10-03",0,1)
	var mulan := _unit(s,"M8-36",0,2)
	assert(PrintDuel.activation_options(s,chef).is_empty() and PrintDuel.activation_options(s,mulan).is_empty())
	s.mana_zone[0].append(2)
	_pick(PrintDuel.activation_options(s,chef),"攻2")
	assert(wu.temporary_heal_on_hit and PrintDuel.activation_options(s,chef).is_empty())
	var foe := _unit(s,"M1-03",1)
	s.player_hp[0] = 20
	s.extra_deck[0] = [_c("SP-105")]
	preload("res://core/PrintStones.gd").record_hit(s,wu,foe,1)
	_pick(PrintDuel.leave_trigger_options(s),"破坏")
	assert(s.player_hp[0] == 20 and foe.card_data in s.graveyard[1])
	wu.current_dp -= 1
	wu.attacks_performed_this_turn = 1
	_pick(PrintDuel.activation_options(s,mulan),"攻2")
	assert(mulan.card_data.id == "M10-03" and wu.card_data.id == "M8-36")
	assert(wu.max_dp - wu.current_dp == 1 and wu.temporary_heal_on_hit and wu.has_attacked_this_turn)
	assert(not wu.allows_effect(1,_c("M1-98")) and wu.allows_effect(1,_c("M10-71")))
	assert(PrintDuel.activation_options(s,wu).is_empty() and s.pending_leave_triggers.is_empty())

func _da_vinci() -> void:
	for attach in [false,true]:
		var s := _state([5,5,1])
		_unit(s,"M8-58")
		var carrier := _unit(s,"M8-57",0,1)
		s.graveyard[0] = [_c("M8-60")]
		s.start_turn()
		assert(s.current_phase == Enums.Phase.TURN_START)
		_pick(s.turn_start_options(),"结界" if attach else "防守区1")
		TurnSteps.pass_start(s)
		assert(s.graveyard[0].is_empty() and s.pending_turn_start.is_empty() and s.hand[0].size() == 1)
		if attach:
			assert(s.boards[0].shield_targets[0] == carrier)
			s.leave_field(carrier,s.hand[0])
			assert(_c("M8-60") in s.graveyard[0])
		else:
			assert(s.boards[0].defense_slots[0].card_data.id == "M8-60")
	var s := _state([5,0])
	_unit(s,"M8-59")
	var protected := _unit(s,"M1-03",0,1)
	assert(not s.blocks_effect_move(protected,1))
	s.mana_zone[0].append(5)
	assert(s.blocks_effect_move(protected,1) and not s.blocks_effect_move(protected,0))

func _poet_and_captain() -> void:
	var s := _state([0,1])
	var red := _unit(s,"M11-01")
	var poet := _c("M13-04")
	s.hand[0] = [poet]
	assert(PrintDuel.zone_activation_options(s,0,poet,"hand").is_empty())
	s.mana_zone[0].append(0)
	red.current_dp -= 1
	_pick(PrintDuel.zone_activation_options(s,0,poet,"hand"),"替换")
	assert(red.card_data == poet and red.max_dp-red.current_dp == 1 and s.hand[0] == [_c("M11-01")])
	s.extra_deck[0] = [_c("M13-05")]
	assert(s.leave_field(red,s.graveyard[0],null,false,true))
	_pick(_pick(PrintDuel.leave_trigger_options(s),"移出杜甫"),"攻击区1")
	assert(s.removed[0] == [poet] and s.boards[0].attack_slots[0].card_data.id == "M13-05" and s.hand[0].size() == 2)
	s = _state([0,0,1])
	var captain := _c("M13-06")
	s.hand[0] = [captain]
	var ally := _unit(s,"M8-22")
	var foe := _unit(s,"M1-07",1)
	assert(s.leave_field(ally,s.graveyard[0],foe,false,true))
	_pick(PrintDuel.leave_trigger_options(s),"防守区1")
	assert(s.hand[0].size() == 2 and captain not in s.hand[0] and s.boards[0].defense_slots[0].blocks_effect_move())
	s = _state([])
	_unit(s,"SP-54")
	ally = _unit(s,"M1-03",0,1)
	foe = _unit(s,"M1-01",1)
	s.hand[1] = [_c("M1-03")]
	assert(s.leave_field(ally,s.graveyard[0],foe,false,true))
	_pick(PrintDuel.leave_trigger_options(s),"随机舍弃")
	assert(s.hand[1].is_empty() and s.graveyard[1] == [_c("M1-03")])

func _pi_seal() -> void:
	var s := _state([4,4])
	var zu := _unit(s,"M9-55")
	var foe := _unit(s,"M1-03",1)
	var b := s.boards[0]
	s.extra_deck[0] = [_c("M9-97"),_c("M9-97")]
	var base := foe.current_ap
	PrintDuel._m1_apply_temp_stats(s,foe,2,2)
	foe.current_dp -= 1
	assert(foe.current_ap == base+2)
	_pick(PrintDuel.activation_options(s,zu),"对方")
	assert(foe.effects_suppressed_this_turn and foe.blocks_effect_move() and not foe.can_receive_stat_modifiers())
	assert(foe.current_ap == base and foe.current_dp == foe.card_data.defense_power-1)
	s.extra_deck[0].append(b.remove_magic(0))
	assert(not foe.effects_suppressed_this_turn and not foe.blocks_effect_move() and foe.current_ap == base+2)
	_pick(PrintDuel.activation_options(s,zu),"对方")
	s.deck[1] = [_c("M1-01")]
	TurnSteps.end_turn(s)
	TurnSteps.pass_start(s)
	assert(foe.effects_suppressed_this_turn and foe.blocks_effect_move())
	b.remove_magic(0)
	assert(not foe.effects_suppressed_this_turn and foe.current_ap == base)
