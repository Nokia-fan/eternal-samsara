extends SceneTree

const ATK := Enums.ZoneType.ATTACK_ZONE
const FIRE := Enums.Element.FIRE
const EARTH := Enums.Element.EARTH

func _initialize() -> void:
	CardDatabase.initialize()
	for p in 2:
		_swap(p)
		_copy(p,false)
		_copy(p,true)
	print("PASS 星宿与毕宿起动 · 双席替换、墓地对象、用量和回合修正")
	quit()

func _state(p: int) -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.active_player_id = p
	s.current_phase = Enums.Phase.ACTION
	s.current_turn = 4
	return s

func _unit(s: GameState,p: int,id: String) -> UnitInstance:
	var unit := UnitInstance.new(CardDatabase.get_card(id),p,0,ATK)
	assert(s.boards[p].place_unit(unit,ATK,0))
	return unit

func _swap(p: int) -> void:
	var s := _state(p)
	var source := _unit(s,p,"SS-13")
	var initial := source.card_data
	var stone := CardDatabase.get_card("SS-22")
	s.add_stone(p,stone)
	var serial := s.stone_id(p,0)
	s.mana_zone[p] = [Enums.Element.LIGHT,FIRE,FIRE,EARTH]
	assert(PrintDuel.activation_options(s,source).is_empty())
	s.mana_zone[p].append(EARTH)
	source.current_dp -= 1
	source.has_attacked_this_turn = true
	source.attacks_performed_this_turn = 1
	var options := PrintDuel.activation_options(s,source)
	_queue(s,p,source,options)
	_finish(s,p)
	assert(s.boards[p].attack_slots[0] == source and source.card_data == stone)
	assert(s.stone_id(p,0) == serial and s.stones[p][0] == initial)
	assert(source.has_attacked_this_turn and source.current_dp == stone.defense_power-1)

func _copy(p: int,missing: bool) -> void:
	var s := _state(p)
	var source := _unit(s,p,"SS-22")
	var reference := CardDatabase.get_card("SS-13")
	s.graveyard[p] = [CardDatabase.get_card("M1-01")]
	assert(PrintDuel.activation_options(s,source).is_empty())
	s.graveyard[p].append(reference)
	_queue(s,p,source,PrintDuel.activation_options(s,source))
	if missing: s.graveyard[p].erase(reference)
	_finish(s,p)
	assert(source.current_ap == source.card_data.attack_power + (0 if missing else reference.attack_power))
	assert(source.current_dp == source.card_data.defense_power + (0 if missing else reference.defense_power))
	assert(PrintDuel.activation_options(s,source).is_empty())
	s.current_phase = Enums.Phase.END_EFFECTS
	s.deck[1-p] = [CardDatabase.get_card("M1-02")]
	s.complete_end_effects()
	assert(source.current_ap == source.card_data.attack_power and source.current_dp == source.card_data.defense_power)

func _queue(s: GameState,p: int,source: UnitInstance,options: Dictionary) -> void:
	assert(options.size() == 1,str(options.keys()))
	assert(s.queue_chain_effect(p,source.card_data,"field",options.keys()[0],options.values()[0],false,source))

func _finish(s: GameState,p: int) -> void:
	assert(not s.pass_response_priority(1-p) and s.pass_response_priority(p))
	PrintDuel.resolve(s.pop_chain_effect().effect)
	s.finish_chain_resolution()
