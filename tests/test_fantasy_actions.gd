extends SceneTree

const Responses := preload("res://core/PrintResponse.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const PLAYER := Enums.TargetType.PLAYER

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	CardDatabase.initialize()
	_yuefei()
	_bianque()
	_lanling()
	_xiaoming()
	_response()
	_opponent_turn()
	_gods()
	_whip()
	_apartment()
	_pi_enchant()
	_changjin()
	_mozart()
	_meng_tian()
	_next_hit()
	print("PASS Fantasy actions, priority, swaps, damage transfer and attack limits")
	quit()

func _c(id: String) -> CardData:
	var card := CardDatabase.get_card(id)
	assert(card,id)
	return card

func _state(mana: Array = [], active: int = 0) -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.current_turn = 7+active
	s.active_player_id = active
	s.current_phase = Enums.Phase.ACTION
	s.mana_zone[0] = mana.duplicate()
	for p in 2: s.deck[p] = [_c("M1-01"),_c("M1-02"),_c("M1-98"),_c("M1-03")]
	return s

func _unit(s: GameState, id: String, p: int = 0, slot: int = 0, zone: Enums.ZoneType = ATK) -> UnitInstance:
	var u := UnitInstance.new(_c(id),p,slot,zone)
	assert(s.boards[p].place_unit(u,zone,slot))
	return u

func _queue(s: GameState, u: UnitInstance, needle: String = "") -> void:
	var opts := PrintDuel.activation_options(s,u)
	for label: String in opts:
		if not needle.is_empty() and needle not in label: continue
		assert(s.queue_chain_effect(u.owner_id,u.card_data,"field",label,opts[label],s.effect_chain.is_open,u))
		return
	assert(false,"未找到起动选项 "+u.card_data.id+" "+needle+" "+str(opts.keys()))

func _resolve(s: GameState) -> void:
	assert(not s.pass_response_priority(s.response_player))
	assert(s.pass_response_priority(s.response_player))
	var options := PrintDuel.resolve(s.pop_chain_effect().effect)
	while not options.is_empty(): options = PrintDuel.resolve(options.values()[0])
	s.finish_chain_resolution()

func _yuefei() -> void:
	var s := _state([1,1])
	var hero := _unit(s,"M8-19")
	var target := _unit(s,"M10-17",1)
	_unit(s,"M8-57",1,1)
	assert(PrintDuel.activation_options(s,hero).is_empty())
	s.mana_zone[0] = [1,0,0]
	assert(PrintDuel.activation_options(s,hero).is_empty())
	s.mana_zone[0] = [1,1,0]
	assert(PrintDuel.activation_options(s,hero).size() == 1)
	_queue(s,hero,"我方玩家")
	assert(s.graveyard[0].is_empty() and s.graveyard[1].is_empty())
	s.mana_zone[0].clear()
	_resolve(s)
	assert(s.graveyard[0] == [_c("M8-19")] and s.graveyard[1].is_empty())
	s.apply_damage_to_player(0,2)
	s.apply_damage_to_player(0,3)
	assert(s.player_hp[0] == 30 and target.current_dp == 2)
	TurnSteps.end_turn(s)
	TurnSteps.pass_start(s)
	s.apply_damage_to_player(0,2)
	assert(s.player_hp[0] == 28)

	s = _state([1,1,6])
	hero = _unit(s,"M8-19")
	var ally := _unit(s,"M1-04",0,1)
	target = _unit(s,"M10-17",1)
	_queue(s,hero,ally.card_data.card_name)
	_resolve(s)
	assert(not DamageResolver.deal(s,ally,1) and not DamageResolver.deal(s,ally,3))
	assert(ally.current_dp == ally.max_dp and target.current_dp == 3)
	s.apply_damage_to_player(0,2)
	assert(s.player_hp[0] == 28)

	s = _state([1,1,6])
	hero = _unit(s,"M8-19")
	_unit(s,"M1-20",1)
	assert(PrintDuel.activation_options(s,hero).is_empty())
	_unit(s,"M10-17",1,1)
	_queue(s,hero)
	assert(s.leave_field(hero,s.hand[0]))
	_resolve(s)
	s.apply_damage_to_player(0,1)
	assert(s.player_hp[0] == 29 and s.hand[0] == [_c("M8-19")])

func _bianque() -> void:
	for restricted: bool in [false,true]:
		var s := _state([1,1,6,6])
		var u := _unit(s,"M8-22",0,1,DEF)
		u.record_attack()
		u.take_damage(1)
		s.player_hp[0] = 14
		if restricted: s.extra_deck[0] = [_c("SP-105")]
		s.graveyard[0] = [_c("M8-22"),_c("M1-04"),_c("M8-74")]
		assert(PrintDuel.activation_options(s,u).is_empty())
		s.graveyard[0].append(_c("M8-19"))
		for insufficient: Array in [[],[1,1,0],[1,0,0,0]]:
			s.mana_zone[0] = insufficient
			assert(PrintDuel.activation_options(s,u).is_empty())
		s.mana_zone[0] = [1,1,0,6]
		assert(PrintDuel.activation_options(s,u).size() == 1)
		_queue(s,u)
		assert(s.player_hp[0] == 14 and u.card_data.id == "M8-22")
		_resolve(s)
		assert(s.boards[0].defense_slots[1] == u and u.card_data.id == "M8-19")
		assert(u.current_dp == 4 and u.max_dp == 5 and u.attacks_performed_this_turn == 1)
		assert(s.graveyard[0].count(_c("M8-22")) == 2 and _c("M8-19") not in s.graveyard[0])
		assert(s.player_hp[0] == (14 if restricted else 24))
	var s := _state([1,1,6,6])
	var u := _unit(s,"M8-22")
	_unit(s,"M8-19",0,1)
	s.player_hp[0] = 14
	s.graveyard[0] = [_c("M8-19")]
	assert(PrintDuel.activation_options(s,u).is_empty())
	s.graveyard[0].append(_c("M8-57"))
	_queue(s,u)
	s.graveyard[0].clear()
	_resolve(s)
	assert(s.player_hp[0] == 14 and u.card_data.id == "M8-22")
	s.graveyard[0].append(_c("M8-57"))
	assert(PrintDuel.activation_options(s,u).is_empty())

func _lanling() -> void:
	var s := _state([1,1,6])
	var u := _unit(s,"M8-20")
	assert(PrintDuel.activation_options(s,u).is_empty())
	s.mana_zone[0].append(0)
	assert(CombatResolver.resolve_combat(s,u,PLAYER,-1).success)
	assert(not u.can_attack() and s.player_hp[1] == 30)
	for i in 2:
		_queue(s,u)
		assert(s.graveyard[1].size() == i)
		_resolve(s)
		assert(s.graveyard[1].size() == i+1 and u.get_max_attacks_per_turn() == i+2)
		assert(not u.allows_effect(1,_c("M1-98")) and not u.allows_effect(0,_c("M1-98")))
		assert(u.can_attack() and CombatResolver.resolve_combat(s,u,PLAYER,-1).success)
		assert(s.player_hp[1] == 30)
	_queue(s,u)
	_resolve(s)
	assert(s.graveyard[1] == [_c("M1-01"),_c("M1-02"),_c("M1-98")])
	assert(u.get_max_attacks_per_turn() == 3 and PrintDuel.activation_options(s,u).is_empty())
	TurnSteps.end_turn(s)
	TurnSteps.pass_start(s)
	assert(u.get_max_attacks_per_turn() == 1 and u.allows_effect(1,_c("M1-98")))

func _xiaoming() -> void:
	var s := _state([4])
	var u := _unit(s,"M13-37")
	s.hand[0] = [_c("M10-17"),_c("M8-57")]
	assert(PrintDuel.activation_options(s,u).is_empty())
	s.mana_zone[0].append(4)
	_queue(s,u,"手牌")
	assert(u.current_ap == 5 and s.player_hp[1] == 30)
	assert(_c("M10-17").card_name not in s.effect_chain.items[0].label)
	_resolve(s)
	assert(u.current_ap == 10 and u.current_dp == 12 and s.hand[0].size() == 2)
	assert(PrintDuel.activation_options(s,u).is_empty() and s.player_hp[1] == 30)
	u.temporary_max_attacks_per_turn = 2
	assert(CombatResolver.resolve_combat(s,u,PLAYER,-1).success and s.player_hp[1] == 20)
	assert(CombatResolver.resolve_combat(s,u,PLAYER,-1).success and s.player_hp[1] == 15)
	TurnSteps.end_turn(s)
	TurnSteps.pass_start(s)
	assert(u.current_ap == 5 and u.max_dp == 5)
	s = _state([4,4])
	u = _unit(s,"M13-37")
	var ally := _unit(s,"M10-17",0,1)
	ally.take_damage(3)
	_queue(s,u,ally.card_data.card_name)
	_resolve(s)
	assert(u.current_ap == 10 and u.current_dp == 12 and ally.current_dp == 4)

func _response() -> void:
	for id: String in ["M8-19","M8-20","M8-22","M13-37"]:
		var s := _state([1,1,4,4],1)
		var u := _unit(s,id)
		_unit(s,"M10-17",1)
		s.graveyard[0] = [_c("M8-19")]
		assert(PrintDuel.activation_options(s,u).is_empty())
		assert(s.begin_priority_window(0))
		assert(Responses.activated_effect_options(s,0).size() == 1)
		_queue(s,u)
		assert(s.active_player_id == 1 and s.response_player == 1)
		_resolve(s)
		assert(s.active_player_id == 1)

func _opponent_turn() -> void:
	for id: String in ["M8-38","M8-57","M12-30"]:
		var own := _state([3,3,5,5])
		var source := _unit(own,id)
		own.hand[1] = [_c("M1-06")]
		_unit(own,"M10-17",1)
		assert(PrintDuel.activation_options(own,source).is_empty())

	var s := _state([],1)
	var u := _unit(s,"M8-38")
	assert(s.begin_priority_window(0))
	assert(PrintDuel.activation_options(s,u).size() == 5)
	_queue(s,u,"防守区2")
	assert(s.boards[0].defense_slots[1] == null)
	_resolve(s)
	var wall: UnitInstance = s.boards[0].defense_slots[1]
	assert(wall.card_data.card_type == Enums.CardType.BATTLE_SPIRIT and wall.card_data.primary_element == Enums.Element.NEUTRAL)
	assert(wall.current_ap == 0 and wall.current_dp == 8)
	assert(s.leave_field(wall,s.graveyard[0]) and s.graveyard[0].is_empty())

	for free: bool in [false,true]:
		s = _state([5],1)
		s.mana_zone[1] = [1]
		u = _unit(s,"M8-57")
		var enemy := _unit(s,"M9-16",1)
		s.hand[1] = [_c("M1-06")]
		assert(s.begin_priority_window(0))
		assert(PrintDuel.activation_options(s,u).is_empty())
		s.mana_zone[0] = [] if free else [5,5,6,6]
		_queue(s,u)
		assert(s.hand[1].size() == 1 and enemy.current_dp == 8)
		_resolve(s)
		assert(s.hand[1].is_empty() and s.graveyard[1] == [_c("M1-06")] and enemy.current_dp == 4)

	for enemy_id: String in ["M1-03","M10-17","M9-10"]:
		s = _state([3,6],1)
		u = _unit(s,"M12-30")
		var foe := _unit(s,enemy_id,1)
		assert(s.begin_priority_window(0))
		assert(PrintDuel.activation_options(s,u).is_empty())
		s.mana_zone[0] = [3,3]
		if enemy_id == "M9-10":
			assert(PrintDuel.activation_options(s,u).is_empty())
			continue
		_queue(s,u)
		_resolve(s)
		assert(s.graveyard[0] == [_c("M12-30")])
		assert((foe.card_data in s.graveyard[1]) == (enemy_id == "M1-03"))
	s = _state([3,3],1)
	u = _unit(s,"M12-30")
	_unit(s,"M10-17",1)
	_unit(s,"M1-04",1,1)
	assert(s.begin_priority_window(0))
	assert(PrintDuel.activation_options(s,u).size() == 3)
	_queue(s,u,"P2 攻1")
	_resolve(s)
	assert(s.graveyard[0].is_empty() and s.graveyard[1] == [_c("M1-04")])

func _gods() -> void:
	var s := _state([4,0])
	var u := _unit(s,"M12-35")
	var ally := _unit(s,"M10-17",0,1)
	_unit(s,"M1-04",0,2)
	assert(PrintDuel.activation_options(s,u).is_empty())
	s.mana_zone[0] = [4,4]
	assert(PrintDuel.activation_options(s,u).size() == 2)
	ally.record_attack()
	_queue(s,u,ally.card_data.card_name)
	_resolve(s)
	assert(ally.can_attack() and ally.get_max_attacks_per_turn() == 2)
	ally.current_ap += 1
	assert(not ally.can_attack())
	ally.current_ap -= 1
	assert(not ally.can_attack())

	s = _state([4,0])
	u = _unit(s,"M12-36")
	ally = _unit(s,"M10-17",0,1)
	_unit(s,"M8-57",0,2)
	assert(PrintDuel.activation_options(s,u).is_empty())
	s.mana_zone[0] = [4,4]
	assert(PrintDuel.activation_options(s,u).size() == 2)
	_queue(s,u,ally.card_data.card_name)
	_resolve(s)
	assert(DamageResolver.adjusted_amount(s,ally,4) == 0)
	assert(not DamageResolver.deal(s,ally,4) and ally.current_dp == 7)
	assert(not DamageResolver.deal(s,ally,2) and ally.current_dp == 5)

func _whip() -> void:
	var c := _c("M10-74")
	for prevented: bool in [false,true]:
		var s := _state()
		s.extra_deck[0] = [c]
		assert(PrintDuel.zone_activation_options(s,0,c,"extra_deck").is_empty())
		_unit(s,"M10-12")
		var edison := _unit(s,"M9-52",0,1,DEF)
		_unit(s,"M8-19",0,2)
		_unit(s,"M8-57",0,0,DEF)
		var place := PrintDuel.zone_activation_options(s,0,c,"extra_deck")
		assert(place.size() == 3)
		assert(EffectChain.is_immediate_rule(place.values()[0]))
		PrintDuel.resolve(place.values()[0])
		assert(s.extra_deck[0].is_empty() and s.boards[0].magic_slots[0] == c)
		assert(not s.effect_chain.is_open and s.has_priority(0))
		s.mana_zone[0] = [1,4,4,0]
		assert(PrintDuel.zone_activation_options(s,0,c,"field").is_empty())
		s.mana_zone[0] = [1,1,4,4]
		if prevented: preload("res://core/FantasyDamage.gd").protect_next(s,edison)
		var opts := PrintDuel.zone_activation_options(s,0,c,"field")
		assert(opts.size() == 2)
		for label: String in opts:
			if edison.card_data.card_name in label:
				assert(s.queue_chain_effect(0,c,"magic",label,opts[label]))
				break
		assert(s.effect_chain.is_open and not edison.temporary_attack_from_defense)
		_resolve(s)
		assert(PrintDuel.zone_activation_options(s,0,c,"field").is_empty())
		assert(edison.temporary_piercing == (not prevented))
		assert(edison.temporary_attack_from_defense == (not prevented))
		assert(edison.get_max_attacks_per_turn() == (1 if prevented else 2))
		if not prevented:
			assert(CombatResolver.resolve_combat(s,edison,PLAYER,-1).success)
			assert(s.player_hp[1] == 15)

func _apartment() -> void:
	var s := _state()
	var b := s.boards[0]
	var u := _unit(s,"M8-37")
	var c := _c("M8-80")
	var first := _unit(s,"M1-03",1)
	var second := _unit(s,"M9-16",1,1)
	var third := _unit(s,"M10-17",1,2)
	_unit(s,"M1-04",1,0,DEF)
	_unit(s,"M8-57",1,1,DEF)
	_unit(s,"M13-37",1,2,DEF)
	s.extra_deck[0] = [_c("M9-97")]
	assert(PrintDuel.activation_options(s,u).is_empty())
	s.extra_deck[0].append(c)
	_queue(s,u)
	assert(c in s.extra_deck[0] and b.magic_slots[0] == null)
	_resolve(s)
	assert(c not in s.extra_deck[0] and b.magic_slots[0] == c and b.shield_targets[0] == u)
	var guardian := _unit(s,"P2-16",0,1)
	assert(PrintDuel.zone_activation_options(s,0,c,"field").is_empty())
	assert(s.leave_field(guardian,s.graveyard[0]))
	s.deck[1] = [_c("M1-98"),_c("M1-01"),_c("M1-02"),_c("M1-03")]
	var initial := first.current_dp
	for target: UnitInstance in [first,second,third]:
		var options := PrintDuel.zone_activation_options(s,0,c,"field")
		assert(options.size() == s.deck[1].size(),str(options.keys()))
		for label: String in options:
			if target != first: assert(first.card_data.card_name not in label)
			if target.card_data.card_name not in label: continue
			assert(s.queue_chain_effect(0,c,"magic",label,options[label]))
			break
		assert(s.effect_chain.is_open and s.deck[1].size() == options.size())
		_resolve(s)
		assert(first.current_dp == initial)
	assert(second.current_dp == 1 and third not in s.boards[1].face_up_units())
	assert(s.deck[1] == [_c("M1-03")] and PrintDuel.zone_activation_options(s,0,c,"field").is_empty())
	assert(b.remove_magic(0) == c)
	s.extra_deck[0].append(c)
	assert(PrintDuel.activation_options(s,u).is_empty())

func _pi_enchant() -> void:
	var s := _state([4,0])
	var b := s.boards[0]
	var u := _unit(s,"M9-55")
	var enemy := _unit(s,"M9-16",1)
	_unit(s,"M10-02",1,1)
	var c := _c("M9-97")
	s.extra_deck[0] = [c,c,c,c,_c("M8-80")]
	assert(PrintDuel.activation_options(s,u).is_empty())
	s.mana_zone[0] = [4,4]
	assert(PrintDuel.activation_options(s,u).size() == 2)
	_queue(s,u,"对方")
	assert(s.extra_deck[0].size() == 5)
	_resolve(s)
	assert(b.shield_targets[0] == enemy and b.magic_slots[0] == c)
	assert(s.leave_field(enemy,s.graveyard[1]))
	assert(b.magic_slots[0] == null and c in s.graveyard[0] and enemy.current_dp == 8)
	enemy = _unit(s,"M9-16",1)
	_queue(s,u,"对方")
	assert(s.leave_field(enemy,s.graveyard[1]))
	_unit(s,"M1-03",1)
	_resolve(s)
	assert(b.magic_slots[0] == null and s.extra_deck[0].size() == 4)
	_queue(s,u,"我方")
	_resolve(s)
	assert(b.shield_targets[0] == u and s.extra_deck[0].size() == 3)
	assert(PrintDuel.activation_options(s,u).is_empty())

func _changjin() -> void:
	for missing: bool in [false,true]:
		var s := _state([0,0,6])
		var u := _unit(s,"M9-06")
		s.player_hp[0] = 18
		s.extra_deck[0] = [_c("M9-07")]
		assert(PrintDuel.activation_options(s,u).is_empty())
		s.mana_zone[0].append(1)
		var opts := PrintDuel.activation_options(s,u)
		assert(opts.size() == 1 and s.graveyard[0].is_empty())
		assert(not s.queue_chain_effect(0,u.card_data,"mana",opts.keys()[0],opts.values()[0]))
		assert(s.graveyard[0].is_empty())
		_queue(s,u)
		assert(s.graveyard[0] == [_c("M9-06")] and s.boards[0].face_up_units().is_empty())
		assert(s.player_hp[0] == 18 and s.hand[0].is_empty())
		if missing: s.extra_deck[0].clear()
		_resolve(s)
		if missing:
			assert(s.player_hp[0] == 18 and s.hand[0].is_empty())
		else:
			assert(s.player_hp[0] == 24 and s.hand[0] == [_c("M1-01")])
			assert(s.extra_deck[0].is_empty() and s.boards[0].face_up_units()[0].card_data.id == "M9-07")
	for top: String in ["M1-01","M1-06","M1-98"]:
		var s := _state()
		var u := _unit(s,"M9-07")
		var enemy := _unit(s,"M10-17",1)
		s.deck[0] = [_c(top)]
		_queue(s,u)
		assert(s.graveyard[0].is_empty())
		_resolve(s)
		assert(s.graveyard[0] == [_c(top)] and s.deck[0].is_empty())
		if top == "M1-01":
			assert(u.current_ap == 13 and u.max_dp == 12 and enemy.current_dp == 7)
		else:
			assert(u.current_ap == 7 and u.max_dp == 6 and enemy.current_dp == 1)

func _mozart() -> void:
	for choice: String in ["不发动","卡组顶","卡组底"]:
		var s := _state([1])
		var u := _unit(s,"M9-09")
		s.hand[0] = [_c("M1-07")]
		assert(PrintDuel.entry_options(s,u).is_empty())
		s.mana_zone[0] = [0]
		var opts := PrintDuel.entry_options(s,u)
		assert(opts.size() == 2)
		if choice == "不发动":
			PrintDuel.resolve(opts.values()[1])
			assert(s.hand[0] == [_c("M1-07")] and s.deck[0].size() == 4)
			continue
		var follow := PrintDuel.resolve(opts.values()[0])
		assert(s.hand[0].size() == 3 and follow.size() == 6)
		for label: String in follow:
			if choice in label and "M1-07" in label: PrintDuel.resolve(follow[label])
		assert(s.hand[0] == [_c("M1-01"),_c("M1-02")])
		assert(s.deck[0][0 if choice == "卡组顶" else -1].id == "M1-07")

func _meng_tian() -> void:
	for top: String in ["M1-01","M1-07","M1-98"]:
		var s := _state([0,1,1,1])
		var u := _unit(s,"M9-10")
		s.deck[0] = [_c(top)]
		assert(not u.allows_effect(0,_c("M1-45")))
		assert(PrintDuel.activation_options(s,u).is_empty())
		s.mana_zone[0] = [0,0,1,1]
		_queue(s,u)
		_resolve(s)
		assert(s.graveyard[0] == [_c(top)])
		assert(u.current_ap == (11 if top == "M1-01" else 1))
		assert(u.immune_to_opponent_battle_spirit_effects() == (top != "M1-01"))
		assert(u.allows_effect(1,_c("M1-98")) and u.allows_effect(0,_c("M1-07")))
		TurnSteps.end_turn(s)
		TurnSteps.pass_start(s)
		assert(u.current_ap == 1 and not u.immune_to_opponent_battle_spirit_effects())

func _next_hit() -> void:
	for top: String in ["M1-01","M1-98"]:
		var s := _state([3,1,5])
		var u := _unit(s,"M9-14")
		s.deck[1] = [_c(top)]
		assert(PrintDuel.activation_options(s,u).is_empty())
		s.mana_zone[0].append(4)
		_queue(s,u)
		_resolve(s)
		assert(s.graveyard[1] == [_c(top)] and u.current_ap == 10)
		var expected := 20 if top == "M1-01" else 10
		u.temporary_max_attacks_per_turn = 2
		assert(CombatResolver.preview_attack(s,u,PLAYER,-1).damage_dealt == expected)
		assert(CombatResolver.resolve_combat(s,u,PLAYER,-1).damage_dealt == expected)
		assert(CombatResolver.resolve_combat(s,u,PLAYER,-1).damage_dealt == 10)
