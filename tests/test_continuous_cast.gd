extends SceneTree

const Responses := preload("res://core/PrintResponse.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE

func card(id: String) -> CardData:
	return CardDatabase.get_card(id)

func _state(p: int) -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.active_player_id = p
	s.current_phase = Enums.Phase.ACTION
	for e in 6:
		for i in 10: s.mana_zone[p].append(e)
	for side in 2:
		for i in 12: s.deck[side].append(card("M1-01"))
	return s

func _resolve(s: GameState,p: int) -> Dictionary:
	assert(not s.pass_response_priority(1-p) and s.pass_response_priority(p))
	var follow := PrintDuel.resolve(s.pop_chain_effect().effect)
	while not follow.is_empty(): follow = PrintDuel.resolve(follow.values()[0])
	s.finish_chain_resolution()
	return follow

func _cast(s: GameState,p: int,c: CardData) -> void:
	s.hand[p].append(c)
	var opts: Dictionary = Responses.options(s,p,true).get(c,{})
	assert(not opts.is_empty() and PrintDuel.has_menu(c),c.id)
	var mana := s.mana_zone[p].duplicate()
	assert(s.queue_chain_effect(p,c,"hand",opts.keys()[0],opts.values()[0]),c.id)
	assert(c not in s.hand[p] and c not in s.boards[p].magic_slots and s.response_player == 1-p,c.id)
	_resolve(s,p)
	assert(c in s.boards[p].magic_slots and c not in s.graveyard[p] and s.mana_zone[p] == mana,c.id)

func _activate(s: GameState,p: int,c: CardData) -> void:
	var slot := s.boards[p].magic_slots.find(c)
	var opts := CardEffectRuntime.magic_activation_options(s,p,slot,c)
	assert(not opts.is_empty(),c.id)
	assert(s.queue_chain_effect(p,c,"magic",opts.keys()[0],opts.values()[0],false,null,slot))
	_resolve(s,p)
	assert(CardEffectRuntime.magic_activation_options(s,p,slot,c).is_empty(),c.id)

func _init() -> void:
	CardDatabase.initialize()
	var count := 0
	for c: CardData in CardDatabase.get_all_playable_cards():
		if c.card_type != Enums.CardType.CONTINUOUS_SPELL or c.is_extra_deck or c.is_enchant: continue
		var s := _state(0)
		for p in 2:
			for i in 2:
				var u := UnitInstance.new(card(["M2-48","M1-01"][i]),p,i,ATK)
				assert(s.boards[p].place_unit(u,ATK,i))
		_cast(s,0,c)
		count += 1
	assert(count >= 347)
	for p in 2:
		_limits(p)
		_effects(p)
	print("PASS continuous ",count," · hand, chain, field, limits and both seats")
	quit()

func _limits(p: int) -> void:
	var s := _state(p)
	var c := card("M4-76")
	s.hand[p].append(c)
	s.mana_zone[p] = [0,0,0]
	assert(PrintDuel.player_choices(s,p,c,null).is_empty())
	s.mana_zone[p][0] = Enums.Element.WATER
	s.boards[p].sea_replaces_magic = true
	assert(PrintDuel.player_choices(s,p,c,null).is_empty())
	s.boards[p].sea_replaces_magic = false
	s.used["silence%d" % p] = true
	assert(PrintDuel.player_choices(s,p,c,null).is_empty())
	s.used.clear()
	assert(s.begin_priority_window(p))
	assert(not Responses.options(s,p).has(c))
	s = _state(p)
	for i in 3: assert(s.boards[p].add_magic(card("S11-C07")))
	_cast(s,p,c)
	assert(s.boards[p].magic_count() == 4)
	s.hand[p].append(c)
	assert(PrintDuel.player_choices(s,p,c,null).is_empty())
	assert(not PrintDuel.Spells.ordinary_continuous(card("M14-74")))
	assert(not PrintDuel.Spells.ordinary_continuous(card("S11-C03")))

func _effects(p: int) -> void:
	var s := _state(p)
	_cast(s,p,card("M4-76"))
	s.player_hp[p] = 20
	PrintDuel.FantasyEvents.end_turn(s)
	PrintDuel.resolve(PrintDuel.leave_trigger_options(s).values()[0])
	assert(s.player_hp[p] == 24)
	s = _state(p)
	_cast(s,p,card("P3-X29"))
	s.hand[p].append(card("M4-71"))
	assert(PrintDuel.player_choices(s,p,card("M4-71"),null).is_empty())
	s.hand[p].append(card("P3-X06"))
	_activate(s,p,card("P3-X29"))
	assert(s.boards[p].defense_slots[0].face_down and card("P3-X06") not in s.hand[p])
	s = _state(p)
	_cast(s,p,card("M4-74"))
	s.deck[p].append(card("M1-13"))
	_activate(s,p,card("M4-74"))
	assert(s.hand[p] == [card("M1-13")])
	s = _state(p)
	_cast(s,p,card("M8-78"))
	var enemy := UnitInstance.new(card("M11-21"),1-p,0,ATK)
	assert(s.boards[1-p].place_unit(enemy,ATK,0))
	var before := enemy.current_dp
	_activate(s,p,card("M8-78"))
	assert(enemy.current_dp == before-3)
	var copy := UnitInstance.new(enemy.card_data,1-p,1,ATK)
	assert(s.boards[1-p].place_unit(copy,ATK,1))
	for u: UnitInstance in [enemy,copy]:
		var check := func() -> Dictionary: return {"immune":s.player_immune_to(p,1-p)}
		assert(s.with_effect_scope("activation",1-p,check,false,u.card_data,u).immune == (u == enemy))
