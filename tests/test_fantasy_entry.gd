extends SceneTree

const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	CardDatabase.initialize()
	_alexander()
	_caesar()
	_zhao()
	_balor()
	print("PASS fantasy entry, spirit abilities, Caesar pair, magic generation, draw before damage")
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

func _alexander() -> void:
	var s := _state([5,5])
	var guard := _unit(s,"M1-03",1)
	guard.has_defended_this_turn = true
	var resistant := _unit(s,"M13-37",1,1)
	_unit(s,"M8-57",1,2)
	_unit(s,"M1-04",1,0,DEF)
	assert(s.boards[1].place_magic(_c("M1-140"),0))
	s.extra_deck[0] = [_c("M9-31")]
	PrintDuel.resolve(PrintDuel.placement_options(s,0,_c("M9-31"),s.extra_deck[0]).values()[0])
	assert(s.pending_leave_triggers.size() == 1)
	assert(PrintDuel.leave_trigger_options(s).is_empty())
	s.mana_zone[0] = [5,5,0]
	var options := PrintDuel.leave_trigger_options(s)
	assert(options.size() == 3)
	_pick(options,guard.card_data.card_name)
	assert(s.graveyard[1] == [_c("M1-03")] and s.pending_leave_triggers.is_empty())
	assert(resistant in s.boards[1].face_up_units() and s.boards[1].magic_slots[0] == _c("M1-140"))
	s = _state([5,5,0])
	var u := _unit(s,"M9-31")
	resistant = _unit(s,"M13-37",1)
	_pick(PrintDuel.entry_options(s,u),resistant.card_data.card_name)
	assert(s.graveyard[1] == [_c("M13-37")])
	s = _state([5,5,0])
	u = _unit(s,"M9-31")
	var ordinary := _unit(s,"M1-04",1)
	_unit(s,"M10-54",1,1)
	s.mana_zone[1] = [5,5]
	options = PrintDuel.entry_options(s,u)
	s.mana_zone[1].clear()
	_pick(options,ordinary.card_data.card_name)
	assert(ordinary in s.boards[1].face_up_units())

func _caesar() -> void:
	var s := _state([])
	var u := _unit(s,"M9-32")
	s.extra_deck[0] = [_c("M9-33"),_c("M9-07")]
	assert(PrintDuel.entry_options(s,u).is_empty())
	s.extra_deck[0].append(_c("SP-54"))
	var options := PrintDuel.entry_options(s,u)
	assert(options.size() == 2 and s.removed[0].is_empty())
	_pick(options,"移出额外")
	assert(s.extra_deck[0] == [_c("M9-07")] and s.removed[0] == [_c("M9-33"),_c("SP-54")])

func _zhao() -> void:
	for mode: String in ["放弃","单张","两张","换牌","跨阵营"]:
		var s := _state([2])
		var u := _unit(s,"M10-17")
		assert(s.boards[1].place_magic(_c("M4-96"),0))
		assert(s.boards[1].place_magic(_c("M1-140"),1))
		var side := 0 if mode == "跨阵营" else 1
		assert(s.boards[side].place_magic(_c("M4-92"),2))
		assert(PrintDuel.entry_options(s,u).is_empty())
		s.mana_zone[0].append(2)
		var options := PrintDuel.entry_options(s,u)
		assert(options.size() == 4)
		if mode == "换牌":
			s.boards[1].remove_magic(1)
			assert(s.boards[1].place_magic(_c("M1-140"),1))
		if mode == "放弃": _pick(options,"不发动")
		elif mode == "单张": _pick(options,"饮血蔷薇")
		else: _pick(options,"、")
		assert(s.boards[1].magic_slots[0] == _c("M4-96"))
		assert((s.boards[1].magic_slots[1] == null) == (mode in ["单张","两张","跨阵营"]))
		assert((s.boards[side].magic_slots[2] == null) == (mode in ["两张","换牌","跨阵营"]))

func _balor() -> void:
	for mode: String in ["打4","放弃伤害","抽空","缺暗"]:
		var s := _state([5,5])
		s.player_hp[1] = 4
		if mode == "抽空": s.deck[0].clear()
		if mode == "缺暗": s.mana_zone[0] = [5,0,0,0,0]
		var u := _unit(s,"M14-54")
		var options := PrintDuel.entry_options(s,u,false)
		if mode == "缺暗":
			assert(options.is_empty() and s.hand[0].is_empty())
			continue
		assert(options.size() == 1 and s.hand[0].is_empty())
		var follow := _pick(options,"抽1")
		assert(s.player_hp[1] == 4)
		if mode == "抽空":
			assert(follow.is_empty() and s.is_game_over and s.winner_id == 1)
			continue
		assert(follow.size() == 2 and s.hand[0] == [_c("M1-07")])
		_pick(follow,"不造成" if mode == "放弃伤害" else "4点")
		assert(s.is_game_over == (mode == "打4"))
		assert(s.player_hp[1] == (0 if mode == "打4" else 4))
	var s := _state([5,5,6,6,6])
	s.hand[0] = [_c("M14-54")]
	assert(PrintDuel.deploy(s,0,_c("M14-54"),ATK,0))
	assert(s.player_hp[1] == 26 and s.hand[0] == [_c("M1-07")])
