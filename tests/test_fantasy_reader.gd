extends SceneTree

const Reader = preload("res://core/FantasyReader.gd")
const Responses = preload("res://core/PrintResponse.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const READERS := [
	"M8-18","M8-34","M8-56","M9-05","M9-24","M9-51","M10-16","M10-53",
	"M11-27","M11-50","M12-17","M12-34","M13-01","M13-36","G2-131","NOID-04","NOID-05"
]

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	CardDatabase.initialize()
	assert(not Reader.handles(_card("M8-36")))
	for id: String in READERS:
		_test_reader(id)
	_test_private_placement(0)
	_test_private_placement(1)
	_test_no_target()
	_test_resolution()
	_test_immunity()
	print("PASS F·R · 17 versions, immunity, priority, private hand placement and entry triggers")
	quit()

func _card(id: String) -> CardData:
	var c := CardDatabase.get_card(id)
	assert(c != null,id)
	return c

func _state() -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.active_player_id = 0
	s.current_phase = Enums.Phase.ACTION
	s.current_turn = 5
	for p in 2:
		s.mana_zone[p] = [0,0,6]
		s.deck[p] = [_card("M1-07"),_card("M1-03")]
	return s

func _place(s: GameState, p: int, id: String, z: Enums.ZoneType = DEF, i: int = 0) -> UnitInstance:
	var u := UnitInstance.new(_card(id),p,i,z)
	assert(s.boards[p].place_unit(u,z,i))
	return u

func _pick(choices: Dictionary, part: String) -> Dictionary:
	for label: String in choices:
		if part in label: return PrintDuel.resolve(choices[label])
	assert(false,"未提供 %s，选项 %s" % [part,choices.keys()])
	return {}

func _test_reader(id: String) -> void:
	var s := _state()
	var c := _card(id)
	assert(Reader.handles(c) and c.is_instant and c.attack_power == 0 and c.defense_power == 6,id)
	s.hand[0] = [c]
	s.mana_zone[0] = [0,0,1,1,2,2,3,3,4,4,5,5,6]
	assert(PrintDuel.deploy(s,0,c,DEF,0,true),id)
	var u: UnitInstance = s.boards[0].defense_slots[0]
	assert(u.is_fantasy_reader() and u.immune_to_card_effects(),id)
	assert(not u.can_receive_stat_modifiers())
	for side in 2:
		assert(not u.allows_effect(side,_card("M1-112")))
		assert(not u.allows_effect(side,_card("M8-35"),true))
	u.suppress_effects_this_turn()
	assert(not u.effects_suppressed_this_turn)
	var other := _card("M8-34" if id == "M8-18" else "M8-18")
	s.hand[0] = [other]
	assert(not s.boards[0].allows_unit(other))
	assert(Reader.activation_options(s,u).is_empty(),id)
	s.hand[0] = [_card("M8-36")]
	for mana: Array in [[],[0,0],[6,6],[6,6,6],[1,2,4]]:
		s.mana_zone[0] = mana
		assert(Reader.activation_options(s,u).size() == int(mana.size() >= 3),id)
	assert(s.begin_priority_window(1))
	assert(PrintDuel.activation_options(s,u).is_empty())
	assert(not s.pass_response_priority(1))
	assert(Responses.activated_effect_options(s,0).size() == 1,id)
	s.finish_chain_resolution()
	u.face_down = true
	assert(not u.is_fantasy_reader() and Reader.activation_options(s,u).is_empty())

func _start(s: GameState, u: UnitInstance) -> void:
	var actions := PrintDuel.activation_options(s,u)
	assert(actions.size() == 1)
	var label: String = actions.keys()[0]
	assert("小红帽" not in label and "花木兰" not in label)
	assert(s.queue_chain_effect(u.owner_id,u.card_data,"field",label,actions[label],s.response_player >= 0,u))
	assert(not s.pass_response_priority(1-u.owner_id))
	assert(Reader.activation_options(s,u).is_empty())
	assert(s.pass_response_priority(u.owner_id))

func _test_private_placement(p: int) -> void:
	var s := _state()
	var u := _place(s,p,"M8-18")
	var target := _place(s,1-p,"M1-07")
	s.hand[p] = [_card("M8-36"),_card("M11-01"),_card("M1-07"),_card("M8-34")]
	if p == 1:
		assert(PrintDuel.activation_options(s,u).is_empty())
		assert(s.begin_priority_window(1))
	_start(s,u)
	assert(s.hand[p].size() == 4)
	var cards := PrintDuel.resolve(s.pop_chain_effect().effect)
	assert(cards.size() == 2)
	var positions := _pick(cards,"小红帽")
	assert(positions.size() == 5)
	assert(_pick(positions,"攻击区3").is_empty())
	s.finish_chain_resolution()
	assert(s.active_player_id == 0 and not s.spirit_used(p))
	assert(s.boards[p].attack_slots[2].card_data == _card("M11-01"))
	assert(s.hand[p].size() == 3 and _card("M11-01") not in s.hand[p])
	assert(s.mana_zone[p] == [0,0,6] and s.pending_leave_triggers.size() == 1)
	var triggers := PrintDuel.leave_trigger_options(s)
	assert(triggers.size() == 1)
	PrintDuel.resolve(triggers.values()[0])
	assert(s.pending_leave_triggers.is_empty() and target.card_data in s.graveyard[1-p])
	assert(s.begin_priority_window(p))
	assert(Reader.activation_options(s,u).is_empty())
	s.finish_chain_resolution()
	TurnSteps.end_turn(s)
	TurnSteps.pass_start(s)
	assert(s.begin_priority_window(p))
	assert(Reader.activation_options(s,u).size() == 1)
	s.finish_chain_resolution()

func _test_no_target() -> void:
	var s := _state()
	var u := _place(s,0,"M9-05")
	for hand: Array in [[],[_card("M1-07")],[_card("M8-34")]]:
		s.hand[0] = hand
		assert(Reader.activation_options(s,u).is_empty())
	s.hand[0] = [_card("M8-36")]
	_place(s,0,"M8-36",ATK)
	assert(Reader.activation_options(s,u).is_empty())
	for i in [1,2]:
		_place(s,0,"M1-07",ATK,i)
		_place(s,0,"M1-07",DEF,i)
	s.hand[0] = [_card("M11-01")]
	assert(Reader.activation_options(s,u).is_empty() and not s.used.has(u))

func _test_resolution() -> void:
	var s := _state()
	var u := _place(s,0,"G2-131")
	s.has_summoned_spirit_this_turn = true
	s.hand[0] = [_card("M8-36")]
	_start(s,u)
	s.mana_zone[0].pop_back()
	var cards := PrintDuel.resolve(s.pop_chain_effect().effect)
	var positions := _pick(cards,"花木兰")
	_pick(positions,"防守区2")
	s.finish_chain_resolution()
	assert(s.hand[0].is_empty() and s.boards[0].defense_slots[1].card_data == _card("M8-36"))
	assert(s.spirit_used(0) and s.mana_zone[0].size() == 2)
	s = _state()
	u = _place(s,0,"M9-05")
	s.hand[0] = [_card("M8-36")]
	_start(s,u)
	s.hand[0].clear()
	assert(PrintDuel.resolve(s.pop_chain_effect().effect).is_empty())
	s.finish_chain_resolution()
	s.hand[0] = [_card("M8-36")]
	assert(PrintDuel.activation_options(s,u).is_empty())

func _test_immunity() -> void:
	var s := _state()
	var reader := _place(s,0,"M8-18")
	var ally := _place(s,0,"M1-45",ATK)
	s.add_stone(0,_card("M8-35"))
	s.add_stone(0,_card("M8-36"))
	assert(PrintDuel.stone_options(s,0,0).is_empty() and PrintDuel.stone_options(s,0,1).is_empty())
	var choices := PrintDuel.activation_options(s,ally)
	assert(not choices.is_empty() and "未梦" not in str(choices.keys()))
	s.hand[0] = [_card("M1-112")]
	s.mana_zone[0] = [2,2,6]
	assert(not PrintDuel.cast(s,0,_card("M1-112"),reader))
	s.active_player_id = 1
	var enemy := _place(s,1,"M11-01")
	assert(PrintDuel.entry_options(s,enemy).is_empty())
	s.hand[1] = [_card("M1-118")]
	s.mana_zone[1] = [0,0,2,2]
	assert(PrintDuel.player_choices(s,1,_card("M1-118"),reader).is_empty())
	assert(not PrintDuel.cast(s,1,_card("M1-118"),reader))
	assert(reader in s.boards[0].face_up_units() and reader.current_dp == 6)
	for id: String in ["M8-20","M8-40","M12-29"]:
		var protected_unit := UnitInstance.new(_card(id))
		protected_unit.suppress_effects_this_turn()
		assert(not protected_unit.effects_suppressed_this_turn,id)
	ally.suppress_effects_this_turn()
	assert(ally.effects_suppressed_this_turn)
