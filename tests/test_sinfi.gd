extends SceneTree

const LIGHT := Enums.Element.LIGHT

func _initialize() -> void:
	CardDatabase.initialize()
	for p in 2: _run(p)
	for p in 2: _match(p)
	print("PASS 辛菲特利双席 · 额外材料、起动3、回合清理")
	quit()

func _run(p: int) -> void:
	var s := GameState.new()
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	s.current_turn = 3
	s.active_player_id = p
	var bear := CardDatabase.get_card("M11-46")
	var hero := CardDatabase.get_card("M11-45")
	var ally := CardDatabase.get_card("M4-53")
	assert(bear.is_extra_deck and bear.attack_power == 8 and bear.defense_power == 8)
	assert("战士" in ally.subtypes or "英灵" in ally.subtypes or "精灵" in ally.subtypes,str(ally.subtypes))
	s.extra_deck[p] = [bear]
	s.graveyard[p] = [hero,ally]
	s.mana_zone[p] = [LIGHT,LIGHT,LIGHT,Enums.Element.FIRE]
	assert(PrintDuel.zone_activation_options(s,p,bear,"extra").is_empty())
	s.mana_zone[p][3] = LIGHT
	var opts := PrintDuel.zone_activation_options(s,p,bear,"extra")
	assert(opts.size() == 6,str(opts.keys()))
	PrintDuel.resolve(opts.values()[0])
	assert(s.removed[p].size() == 2 and s.graveyard[p].is_empty() and s.extra_deck[p].is_empty())
	var unit: UnitInstance = s.boards[p].face_up_units()[0]
	s.removed[p].append_array([ally,ally])
	for i in 3:
		var actions := PrintDuel.activation_options(s,unit)
		assert(not actions.is_empty())
		assert(s.queue_chain_effect(p,bear,"field",actions.keys()[0],actions.values()[0],false,unit))
		assert(not s.pass_response_priority(1-p) and s.pass_response_priority(p))
		PrintDuel.resolve(s.pop_chain_effect().effect)
		s.finish_chain_resolution()
	assert(PrintDuel.activation_options(s,unit).is_empty())
	assert(unit.current_ap == 17 and unit.max_dp == 17 and unit.temporary_magic_resist == 8)
	assert(s.deck[p].size() == 3 and s.removed[p].size() == 1)
	s.current_phase = Enums.Phase.END_EFFECTS
	s.deck[1-p] = [ally]
	s.complete_end_effects()
	assert(unit.current_ap == 8 and unit.max_dp == 8 and unit.temporary_magic_resist == 0)

func _match(p: int) -> void:
	var duel := preload("res://tools/wheel/engine/Match.gd").new()
	var s := duel.s
	s.print_mode = true
	s.active_player_id = p
	s.current_turn = 3
	s.current_phase = Enums.Phase.ACTION
	s.extra_deck[p] = [CardDatabase.get_card("M11-46")]
	s.graveyard[p] = [CardDatabase.get_card("M11-45"),CardDatabase.get_card("M4-53")]
	s.mana_zone[p] = [LIGHT,LIGHT,LIGHT,LIGHT]
	duel.advance()
	var picked := -1
	for i in duel.actions.size():
		var action: Dictionary = duel.actions[i]
		if action.get("id") == "M11-46" and action.get("zone") == "extra":
			picked = i
			break
	assert(picked >= 0 and duel.actor == p)
	assert(duel.play(p,duel.step,picked).is_empty())
	assert(s.removed[p].size() == 2 and s.extra_deck[p].is_empty())
	assert(s.boards[p].face_up_units()[0].card_data.id == "M11-46")
