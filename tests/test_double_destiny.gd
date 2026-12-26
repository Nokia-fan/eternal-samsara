extends SceneTree

const Destiny := preload("res://core/DoubleDestiny.gd")

func _init() -> void:
	_run.call_deferred()

func _c(id: String) -> CardData:
	var c := CardDatabase.get_card(id)
	assert(c,id)
	return c

func _state(c: CardData) -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.current_turn = 7
	s.active_player_id = 0
	s.current_phase = Enums.Phase.ACTION
	s.hand[0] = [c,_c("M1-01")]
	s.deck[0] = [_c("M1-02"),_c("M1-03")]
	s.player_hp[0] = 18
	s.mana_zone[0] = [c.primary_element,c.primary_element,6]
	return s

func _take(options: Dictionary, text: String) -> Dictionary:
	for label: String in options:
		if text in label: return PrintDuel.resolve(options[label])
	assert(false,text+str(options.keys()))
	return {}

func _run() -> void:
	CardDatabase.initialize()
	for id: String in Destiny.COLORS:
		_place(_c(id))
		_entry(_c(id))
	_stale()
	_unit_protection()
	print("PASS double destiny hand selection, immediate placement and entry triggers")
	quit()

func _place(c: CardData) -> void:
	var s := _state(c)
	s.hand[0].append(_c("M11-20"))
	assert(Destiny.hand_options(s,0,c).is_empty())
	s.destiny_sea_active[0] = true
	s.hand[0].pop_back()
	assert(Destiny.hand_options(s,0,c).is_empty())
	s.hand[0].append_array([c,_c("M11-20"),_c("M11-20")])
	s.mana_zone[0].pop_back()
	assert(Destiny.hand_options(s,0,c).is_empty())
	s.mana_zone[0].append(6)
	var options := PrintDuel.zone_activation_options(s,0,c,"hand")
	assert(options.size() == 2,c.id+str(options.keys()))
	assert(EffectChain.is_immediate_rule(options.values()[0]))
	options = _take(options,c.id)
	assert(options.size() == 2 and s.destiny_sea[0].is_empty())
	options = _take(options,"M11-20")
	options = _take(options,"M11-20")
	assert(options.size() == 1)
	options = _take(options,"展示并盖放")
	assert(s.destiny_sea[0] == [c,_c("M11-20"),_c("M11-20")])
	assert(options.size() == 6 and s.hand[0].size() == 2)
	_take(options,"防守区1")
	assert(s.hand[0] == [_c("M1-01")] and s.boards[0].defense_slots[0].card_data == c)
	assert(not s.has_summoned_spirit_this_turn and not s.effect_chain.is_open)
	assert(s.pending_leave_triggers.size() == 1,c.id)
	var entry := PrintDuel.leave_trigger_options(s)
	var next := _take(entry,"抽2")
	assert(s.pending_leave_triggers.is_empty() and s.hand[0].size() == 3 and s.deck[0].is_empty())
	match c.id:
		"M13-20":
			assert(next.size() == 2 and s.player_hp[0] == 18)
			_take(next,"治疗我方")
			assert(s.player_hp[0] == 26)
		"M13-27":
			s.destiny_sea[0].clear()
			s.apply_damage_to_player(0,4)
			assert(s.player_hp[0] == 18)
			s.apply_damage_to_player(0,4)
			assert(s.player_hp[0] == 14)
		"M13-51":
			assert(not s.can_exile_grave(0,1) and s.can_exile_grave(0,0) and s.can_exile_grave(1,0))

func _unit_protection() -> void:
	var c := _c("M13-27")
	var s := _state(c)
	var u := UnitInstance.new(c,0,0,Enums.ZoneType.ATTACK_ZONE)
	assert(s.boards[0].place_unit(u,u.current_zone,0))
	var ally := UnitInstance.new(_c("M9-16"),0,1,Enums.ZoneType.ATTACK_ZONE)
	assert(s.boards[0].place_unit(ally,ally.current_zone,1))
	_take(PrintDuel.entry_options(s,u),"攻击区2")
	assert(s.deck[0].is_empty() and not s.used.has("M13-27:next:0"))
	assert(not DamageResolver.deal(s,ally,2) and ally.current_dp == 8)
	assert(not DamageResolver.deal(s,ally,2) and ally.current_dp == 6)

func _entry(c: CardData) -> void:
	var s := _state(c)
	var u := UnitInstance.new(c,0,0,Enums.ZoneType.ATTACK_ZONE)
	assert(s.boards[0].place_unit(u,u.current_zone,0))
	s.mana_zone[0] = []
	assert(Destiny.entry_options(s,u).is_empty() == (c.id != "M14-39"))
	s.mana_zone[0] = [c.primary_element,c.primary_element]
	s.deck[0].pop_back()
	assert(_take(Destiny.entry_options(s,u),"抽2").is_empty())
	assert(s.is_game_over and s.winner_id == 1 and s.used.is_empty())

func _stale() -> void:
	var c := _c("M13-51")
	var s := _state(c)
	s.destiny_sea_active[0] = true
	s.hand[0].append(c)
	var options := _take(Destiny.hand_options(s,0,c),c.id)
	s.hand[0].pop_back()
	assert(_take(options,"展示并盖放").is_empty())
	assert(s.destiny_sea[0].is_empty() and c in s.hand[0])
