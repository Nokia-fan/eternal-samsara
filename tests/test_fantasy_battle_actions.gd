extends SceneTree

const Battle := preload("res://core/FantasyBattleActions.gd")
const Responses := preload("res://core/PrintResponse.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const WATER := Enums.Element.WATER

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	CardDatabase.initialize()
	_guard()
	_xerxes()
	_queen()
	_ten_attacks()
	_lion()
	_lost_targets()
	_victoria()
	_colony()
	_replaced_stone()
	print("PASS SP-77, M10-12, M11-29 guard, protection and SP-29 attack limit")
	print("PASS M12-29 and SP-95 battle windows, sequential banish, fire damage and colony stones")
	quit()

func _state() -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.current_turn = 7
	s.current_phase = Enums.Phase.ACTION
	for p in 2: s.deck[p] = [_c("M1-01"),_c("M1-02")]
	return s

func _c(id: String) -> CardData:
	var c := CardDatabase.get_card(id)
	assert(c,id)
	return c

func _unit(s: GameState, id: String, p: int, slot: int = 0) -> UnitInstance:
	var unit := UnitInstance.new(_c(id),p,slot,ATK)
	assert(s.boards[p].place_unit(unit,ATK,slot))
	return unit

func _battle(s: GameState, attacker: UnitInstance) -> void:
	var result := CombatResolver.resolve_combat(s,attacker,Enums.TargetType.ATTACK_ZONE,0,null,false,true)
	assert(result.get("awaiting_response",false) and s.has_priority(0),str(result))

func _queue(s: GameState, u: UnitInstance, needle: String) -> void:
	var opts := PrintDuel.activation_options(s,u)
	for label: String in opts:
		if needle not in label: continue
		assert(s.queue_chain_effect(u.owner_id,u.card_data,"field",label,opts[label],s.effect_chain.is_open,u))
		return
	assert(false,needle+" "+str(opts.keys()))

func _resolve(s: GameState) -> void:
	assert(not s.pass_response_priority(s.response_player))
	assert(s.pass_response_priority(s.response_player))
	PrintDuel.resolve(s.pop_chain_effect().effect)
	s.finish_chain_resolution()

func _lion() -> void:
	var s := _state()
	var lion := _unit(s,"M12-29",0)
	var target := _unit(s,"M8-20",1)
	_unit(s,"M1-01",1,1)
	s.graveyard[0] = [_c("M1-118"),_c("M1-38"),_c("M1-123"),_c("M1-125")]
	assert(PrintDuel.activation_options(s,lion).is_empty())
	_battle(s,lion)
	assert(PrintDuel.activation_options(s,lion).size() == 4)
	_queue(s,lion,"尖刺藤蔓 · 7点火焰伤害 → 敌方")
	assert(s.removed[0].is_empty())
	_resolve(s)
	assert(s.removed[0] == [_c("M1-125")] and _c("M1-123") in s.graveyard[0])
	assert(target.card_data in s.graveyard[1] and s.boards[1].attack_slots[1].current_dp == 3)
	assert(not Battle.has_combat_activation(s))

func _lost_targets() -> void:
	for lose_spell: bool in [true,false]:
		var s := _state()
		var lion := _unit(s,"M12-29",0,1)
		var ship := _unit(s,"M1-24",0)
		var defender := _unit(s,"M8-20",1)
		s.graveyard[1] = [_c("M1-123")]
		s.graveyard[0] = [_c("M1-123")]
		_battle(s,ship)
		assert(PrintDuel.activation_options(s,lion).size() == 1)
		_queue(s,lion,"敌方")
		if lose_spell:
			s.graveyard[0].clear()
		else:
			assert(s.leave_field(defender,s.hand[1]))
			defender = _unit(s,"M8-20",1)
		_resolve(s)
		assert(defender.current_dp == 7 and s.removed[0].size() == int(not lose_spell))
		assert(s.graveyard[1] == [_c("M1-123")])

func _victoria() -> void:
	var s := _state()
	var ship := _unit(s,"M1-24",0)
	var queen := _unit(s,"SP-95",1)
	for id: String in ["MS-FIRE","MS-EARTH","MS-LIGHT"]: s.add_stone(0,_c(id))
	s.mana_zone[1] = [WATER,WATER]
	_battle(s,ship)
	assert(PrintDuel.activation_options(s,queen).is_empty())
	s.pass_response_priority(0)
	assert(PrintDuel.activation_options(s,queen).size() == 2)
	assert(not Responses.activated_effect_options(s,1).is_empty())
	_queue(s,queen,"4点火焰伤害 → 敌方")
	s.mana_zone[1].clear()
	_resolve(s)
	assert(ship.current_dp == 2 and queen.current_dp == 9)
	s.mana_zone[1] = [WATER,WATER,0]
	s.pass_response_priority(0)
	assert(PrintDuel.activation_options(s,queen).size() == 3)
	_queue(s,queen,"殖民 · 对方法力石1")
	_resolve(s)
	assert(s.mana_zone[0][0] == WATER and s.colony_stones.size() == 1)

func _colony() -> void:
	var s := _state()
	var queen := _unit(s,"SP-95",0)
	s.mana_zone[0] = [WATER,WATER,0]
	for id: String in ["MS-FIRE","MS-FIRE","MS-EARTH"]: s.add_stone(1,_c(id))
	assert(PrintDuel.activation_options(s,queen).is_empty())
	s.add_stone(1,_c("MS-LIGHT"))
	var serial := s.stone_id(1,1)
	s.stone_modifiers[s.stone_id(1,2)] = {"immune":true}
	assert(PrintDuel.activation_options(s,queen).size() == 3)
	_queue(s,queen,"殖民 · 对方法力石2")
	s.take_stone(1,0)
	_resolve(s)
	assert(s.stone_index(1,serial) == 0 and s.mana_zone[1] == [WATER,3,4])
	assert(s.leave_field(queen,s.hand[0]))
	assert(s.mana_zone[1] == [0,3,4] and s.colony_stones.has(serial))
	var placements := PrintDuel.placement_options(s,0,queen.card_data,s.hand[0])
	PrintDuel.resolve(placements.values()[0])
	var next: UnitInstance = s.boards[0].defense_slots[0]
	assert(PrintDuel.activation_options(s,next).is_empty() and s.mana_zone[1][0] == WATER)
	s.change_stone_color(1,serial,Enums.Element.WIND)
	s.refresh_colonies()
	assert(s.mana_zone[1][0] == WATER and s.prior_stone_colors[serial] == 0)
	next.suppress_effects_this_turn()
	s.refresh_colonies()
	assert(s.mana_zone[1][0] == Enums.Element.WIND and s.colony_stones.has(serial))
	s.take_stone(1,0)
	assert(s.colony_stones.is_empty())

func _replaced_stone() -> void:
	var s := _state()
	var queen := _unit(s,"SP-95",0)
	for id: String in ["MS-FIRE","MS-EARTH","MS-LIGHT"]: s.add_stone(1,_c(id))
	s.mana_zone[0] = [WATER,0,0]
	assert(PrintDuel.activation_options(s,queen).is_empty())
	s.mana_zone[0] = [WATER,WATER,0]
	_queue(s,queen,"殖民 · 对方法力石3")
	s.add_stone(1,s.take_stone(1,2))
	_resolve(s)
	assert(s.colony_stones.is_empty() and s.mana_zone[1] == [0,3,4])
	assert(PrintDuel.activation_options(s,queen).is_empty())

func _guard() -> void:
	var s := _state()
	var card := _c("SP-77")
	s.extra_deck[0] = [card]
	s.mana_zone[0] = [WATER]
	assert(Battle.extra_options(s,0,card).is_empty())
	var napoleon := _unit(s,"M10-11",0)
	var extra := Battle.extra_options(s,0,card)
	assert(extra.size() == 5 and EffectChain.is_immediate_rule(extra.values()[0]))
	s.mana_zone[0].clear()
	PrintDuel.resolve(extra.values()[0])
	assert(s.extra_deck[0] == [card])
	s.mana_zone[0] = [WATER]
	PrintDuel.resolve(Battle.extra_options(s,0,card).values()[0])
	assert(s.extra_deck[0].is_empty() and s.boards[0].face_up_units().size() == 2)
	assert(napoleon in s.boards[0].face_up_units())
	for lost: bool in [false,true]:
		s = _state()
		var attacker := _unit(s,"M8-20",0)
		var guard := _unit(s,"SP-77",1)
		s.mana_zone[1] = [WATER,WATER]
		s.hand[1] = [_c("M1-07"),_c("M1-04")]
		_battle(s,attacker)
		s.pass_response_priority(0)
		_queue(s,guard,"破坏亲卫队")
		assert(s.graveyard[1].is_empty() and s.hand[1].size() == 2)
		if lost: assert(s.leave_field(attacker,s.hand[0]))
		assert(not s.pass_response_priority(0))
		assert(s.pass_response_priority(1))
		var opts := PrintDuel.resolve(s.pop_chain_effect().effect)
		if lost:
			assert(opts.is_empty() and s.graveyard[1].is_empty() and s.hand[1].size() == 2)
		else:
			assert(opts.size() == 2 and s.graveyard[1] == [card])
			PrintDuel.resolve(opts.values()[1])
			assert(attacker.current_dp == 2 and s.hand[1] == [_c("M1-07"),_c("M1-01"),_c("M1-02")])
			assert(s.graveyard[1] == [card,_c("M1-04")])
		s.finish_chain_resolution()

func _xerxes() -> void:
	var s := _state()
	var u := _unit(s,"M10-12",1)
	var ally := _unit(s,"M1-07",1,1)
	var other := _unit(s,"M1-07",1,2)
	assert(s.begin_priority_window(1))
	s.mana_zone[1] = [WATER,0]
	assert(PrintDuel.activation_options(s,u).is_empty())
	s.mana_zone[1] = [WATER,WATER]
	_queue(s,u,"攻2 · 爆锤力士 → 我方攻1")
	assert(ally in s.boards[1].face_up_units())
	_resolve(s)
	assert(not u.allows_effect(0,_c("M1-01")) and u.allows_effect(1,_c("M1-01")))
	assert(s.graveyard[1] == [ally.card_data])
	assert(s.begin_priority_window(1))
	_queue(s,u,"攻3 · 爆锤力士 → 我方玩家")
	_resolve(s)
	assert(s.used.get("player_opponent_immunity_1",false) and other not in s.boards[1].face_up_units())
	assert(s.begin_priority_window(1))
	assert(PrintDuel.activation_options(s,u).is_empty())

func _queen() -> void:
	var s := _state()
	var queen := _unit(s,"M11-29",0)
	var ship := _unit(s,"M1-24",1)
	_unit(s,"M8-18",1,1)
	assert(PrintDuel.activation_options(s,queen).size() == 1)
	_queue(s,queen,"双方免疫")
	_resolve(s)
	assert(queen.immune_to_card_effects() and ship.immune_to_card_effects())
	assert(not ship.allows_effect(0,queen.card_data) and not ship.allows_effect(1,ship.card_data))
	queen.clear_stone_effects()
	ship.clear_stone_effects()
	assert(not queen.immune_to_card_effects() and not ship.immune_to_card_effects())

func _ten_attacks() -> void:
	var s := _state()
	var u := _unit(s,"SP-29",0)
	s.mana_zone[0] = [WATER,WATER,0,0]
	for i in 10:
		var result := CombatResolver.resolve_combat(s,u,Enums.TargetType.PLAYER,0)
		assert(result.success,str(i))
	assert(not CombatResolver.resolve_combat(s,u,Enums.TargetType.PLAYER,0).success)
	u.attacks_performed_this_turn = 1
	s.mana_zone[0].pop_back()
	ActionValidator.refresh_attack_limit(s,u)
	assert(not u.can_attack())
	s.mana_zone[0].append(0)
	ActionValidator.refresh_attack_limit(s,u)
	assert(u.can_attack())
	u.suppress_effects_this_turn()
	ActionValidator.refresh_attack_limit(s,u)
	assert(not u.can_attack())
