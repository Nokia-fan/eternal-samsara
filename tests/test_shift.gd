extends SceneTree

const Shift := preload("res://core/PrintShift.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE

func _init() -> void:
	_run.call_deferred()

func make_card(id: String,name: String,effect: String = "变幻「Alpha」",unique: bool = false) -> CardData:
	var c := CardData.new(id,name,Enums.CardType.BATTLE_SPIRIT,Enums.Element.DARK,1,2,3)
	c.effect_text = effect
	c.is_unique_on_field = unique
	return c

func _run() -> void:
	CardDatabase.initialize()
	var s := GameState.new()
	s.current_phase = Enums.Phase.ACTION
	s.active_player_id = 0
	var old_card := make_card("OLD","旧形态 Alpha")
	var new_card := make_card("NEW","新形态","暗1无1变幻「Alpha」")
	s.hand[0] = [new_card]
	s.mana_zone[0] = [Enums.Element.DARK,Enums.Element.NEUTRAL]
	var old := UnitInstance.new(old_card,0,1,DEF)
	old.attacks_performed_this_turn = 1
	old.has_attacked_this_turn = true
	old.current_ap = 4
	old.current_dp = 2
	old.max_dp = 3
	old.is_frozen = true
	assert(s.boards[0].place_unit(old,DEF,1))
	var options := Shift.choices(s,0,new_card)
	assert(options.size()==1)
	var entry := PrintDuel.resolve(options.values()[0])
	var transformed: UnitInstance = s.boards[0].defense_slots[1]
	assert(transformed.card_data == new_card and transformed.current_zone == DEF and transformed.slot_index == 1)
	assert(transformed.attacks_performed_this_turn == 1 and transformed.has_attacked_this_turn)
	assert(transformed.current_ap == 4 and transformed.current_dp == 2 and transformed.max_dp == 3 and transformed.is_frozen)
	assert(s.hand[0] == [old_card] and s.shift_used(0))
	assert(Shift.choices(s,0,new_card).is_empty())
	assert(entry.is_empty())

	var same := GameState.new()
	same.current_phase = Enums.Phase.ACTION
	same.mana_zone[0] = [Enums.Element.DARK,Enums.Element.NEUTRAL]
	var identical := make_card("SAME","同名")
	var identical_hand := make_card("SAME2","同名")
	same.hand[0] = [identical_hand]
	same.boards[0].place_unit(UnitInstance.new(identical,0,0,ATK),ATK,0)
	assert(Shift.choices(same,0,identical_hand).is_empty())

	var unique_state := GameState.new()
	unique_state.current_phase = Enums.Phase.ACTION
	unique_state.mana_zone[0] = [Enums.Element.DARK,Enums.Element.NEUTRAL]
	var unique_old := make_card("UO","Alpha old")
	var unique_new := make_card("UN","Unique new", "暗1无1变幻「Alpha」", true)
	unique_state.hand[0] = [unique_new]
	unique_state.boards[0].place_unit(UnitInstance.new(unique_old,0,0,ATK),ATK,0)
	unique_state.boards[0].place_unit(UnitInstance.new(make_card("OTHER","Unique new"),0,1,ATK),ATK,1)
	assert(Shift.choices(unique_state,0,unique_new).is_empty())

	var no_mana := GameState.new()
	no_mana.current_phase = Enums.Phase.ACTION
	no_mana.hand[0] = [new_card]
	no_mana.boards[0].place_unit(UnitInstance.new(old_card,0,0,ATK),ATK,0)
	assert(Shift.choices(no_mana,0,new_card).is_empty())

	var draw_state := GameState.new()
	draw_state.current_phase = Enums.Phase.ACTION
	var shift_card := CardDatabase.get_card("M1-91")
	var old_wolf := make_card("WOLF","赤月烈爪")
	draw_state.hand[0] = [shift_card]
	draw_state.mana_zone[0] = [Enums.Element.DARK,Enums.Element.NEUTRAL]
	draw_state.deck[0] = [make_card("DRAW","抽到的牌")]
	draw_state.boards[0].place_unit(UnitInstance.new(old_wolf,0,2,ATK),ATK,2)
	assert(Shift.choices(draw_state,0,shift_card).size()==1)
	PrintDuel.resolve(Shift.choices(draw_state,0,shift_card).values()[0])
	assert(draw_state.boards[0].attack_slots[2].card_data == shift_card)
	assert(draw_state.hand[0].has(old_wolf) and draw_state.hand[0].has(CardDatabase.get_card("M1-91")) == false)
	assert(draw_state.hand[0].size()==2 and draw_state.used.has("shift"))
	_vehicle_shift()
	_printed_costs()
	_extra_origin()
	_removed_shifts()
	_invalid_shifts()
	_response_shift()
	print("PASS shift replacement, independent threshold, uniqueness, attack state, one-per-turn, and M1-91 draw")
	print("PASS M9-32, M9-33, SP-54 removed-zone exchange, immediate priority and invalidation")
	quit()

func _caesar(id: String, p: int = 0) -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	s.current_turn = 5
	s.mana_zone[p] = [Enums.Element.EARTH,Enums.Element.EARTH,0,1]
	var card := CardDatabase.get_card(id)
	var old := CardDatabase.get_card("M9-32" if id != "M9-32" else "M9-33")
	s.removed[p] = [card]
	assert(s.boards[p].place_unit(UnitInstance.new(old,p,0,ATK),ATK,0))
	return s

func _removed_shifts() -> void:
	for id: String in ["M9-32","M9-33","SP-54"]:
		var s := _caesar(id)
		var c := CardDatabase.get_card(id)
		var old: UnitInstance = s.boards[0].attack_slots[0]
		old.current_dp -= 1
		old.attacks_performed_this_turn = 1
		assert(Shift.choices(s,0,c).is_empty())
		s.hand[0] = [c]
		assert(Shift.choices(s,0,c).size() == 1)
		var opts := PrintDuel.zone_activation_options(s,0,c,"removed")
		assert(opts.size() == 1,id)
		var action: Callable = opts.values()[0]
		assert(EffectChain.is_immediate_rule(action))
		assert(not s.queue_chain_effect(0,c,"removed",opts.keys()[0],action))
		PrintDuel.resolve(action)
		var current: UnitInstance = s.boards[0].attack_slots[0]
		assert(current.card_data == c and current.current_dp == c.defense_power-1)
		assert(current.attacks_performed_this_turn == 1 and s.mana_zone[0].size() == 4)
		assert(s.removed[0] == [old.card_data] and s.hand[0] == [c])
		assert(s.has_priority(0) and s.effect_chain.items.is_empty())
		assert(Shift.removed_choices(s,0,old.card_data).is_empty())
		s.used.clear()
		PrintDuel.resolve(action)
		assert(s.boards[0].attack_slots[0] == current)
	# 从手牌发动时保留同名移出牌，原战魂正常回手。
	var hand := _caesar("SP-54")
	var sheep := CardDatabase.get_card("SP-54")
	hand.hand[0] = [sheep]
	PrintDuel.resolve(Shift.choices(hand,0,sheep).values()[0])
	assert(hand.hand[0] == [CardDatabase.get_card("M9-32")] and hand.removed[0] == [sheep])

func _invalid_shifts() -> void:
	var c := CardDatabase.get_card("M9-33")
	for mode: String in ["source","mana","target","lock","turn","priority","duplicate"]:
		var s := _caesar(c.id)
		s.hand[0] = [c]
		var action: Callable = Shift.removed_choices(s,0,c).values()[0]
		var old: UnitInstance = s.boards[0].attack_slots[0]
		match mode:
			"source": s.removed[0].clear()
			"mana": s.mana_zone[0] = [3,0,0,0]
			"target":
				s.boards[0].remove_unit(ATK,0)
				assert(s.boards[0].place_unit(UnitInstance.new(old.card_data,0,0,ATK),ATK,0))
			"lock": old.cannot_be_moved_by_card_effect_this_turn = true
			"turn": s.current_turn += 1
			"priority": assert(s.begin_priority_window(1))
			"duplicate": assert(s.boards[0].place_unit(UnitInstance.new(CardDatabase.get_card("SP-54"),0,1,DEF),DEF,1))
		var before: UnitInstance = s.boards[0].attack_slots[0]
		var removed := s.removed[0].duplicate()
		PrintDuel.resolve(action)
		assert(s.boards[0].attack_slots[0] == before and not s.used.has("shift"),mode)
		assert(s.hand[0] == [c] and s.removed[0] == removed,mode)
	var other := _caesar("M9-32")
	var wolf := CardDatabase.get_card("M1-91")
	other.removed[0] = [wolf]
	other.mana_zone[0] = [Enums.Element.DARK,0]
	assert(other.boards[0].place_unit(UnitInstance.new(make_card("WOLF","赤月烈爪"),0,1,ATK),ATK,1))
	assert(Shift.removed_choices(other,0,wolf).is_empty())

func _response_shift() -> void:
	var s := _caesar("SP-54",1)
	var c := CardDatabase.get_card("SP-54")
	s.used["shift"] = true
	assert(Shift.removed_choices(s,1,c).is_empty())
	s.current_phase = Enums.Phase.COMBAT_SUB
	s.pending_combat = {"defender":s.boards[1].attack_slots[0]}
	assert(s.begin_priority_window(1))
	var responses := preload("res://core/PrintResponse.gd").activated_effect_options(s,1)
	assert(responses.size() == 1 and responses[0].source == "removed" and responses[0].immediate)
	var opts: Dictionary = responses[0].options
	assert(opts.size() == 1)
	PrintDuel.resolve(opts.values()[0])
	assert(s.battle_defender == s.boards[1].attack_slots[0] and s.battle_defender.card_data == c)
	assert(s.has_priority(1) and s.hand[1].is_empty() and s.removed[1] == [CardDatabase.get_card("M9-32")])
	assert(Shift.removed_choices(s,1,s.removed[1][0]).is_empty())

func _extra_origin() -> void:
	for id: String in ["M9-33","SP-54"]:
		var s := _caesar("M9-32")
		s.removed[0].clear()
		var incoming := CardDatabase.get_card("M9-32")
		var old := CardDatabase.get_card(id)
		s.boards[0].remove_unit(ATK,0)
		assert(s.boards[0].place_unit(UnitInstance.new(old,0,0,ATK),ATK,0))
		s.hand[0] = [incoming]
		var opts := Shift.choices(s,0,incoming)
		assert(opts.size() == 1)
		PrintDuel.resolve(opts.values()[0])
		assert(s.removed[0] == [old] and s.hand[0].is_empty())
		assert(s.boards[0].attack_slots[0].card_data == incoming and s.shift_used(0))
		assert(s.has_priority(0) and s.effect_chain.items.is_empty())

func _printed_costs() -> void:
	for id: String in ["PN-04","M5-72","G1-69"]:
		var data := CardDatabase.get_card(id)
		assert(Shift._shift_threshold(data,[5,5,6]),id)
		assert(not Shift._shift_threshold(data,[5,5]),id)
		assert(not Shift._shift_threshold(data,[5,6,6]),id)
	var both := CardDatabase.get_card("M1-147")
	assert(Shift._shift_threshold(both,[0,5,6,6]))
	assert(not Shift._shift_threshold(both,[0,0,6,6]))
	assert(Shift._shift_entries(CardDatabase.get_card("FH-42").effect_text).is_empty())

func _vehicle_shift() -> void:
	for p in 2:
		var s := GameState.new()
		s.print_mode = true
		s.current_phase = Enums.Phase.ACTION
		s.active_player_id = 1-p
		var old := UnitInstance.new(CardDatabase.get_card("M1-29"),p,1,DEF)
		var next := CardDatabase.get_card("G2-23")
		var rider := CardDatabase.get_card("M1-31")
		assert(s.boards[p].place_unit(old,DEF,1))
		old.mounted_spirits.append(rider)
		old.rider_bonuses[0] = 2
		s.hand[p] = [next]
		s.mana_zone[p] = [1,1,6,6,6]
		assert(s.begin_priority_window(p))
		var options := Shift.choices(s,p,next)
		assert(options.size() == 1)
		PrintDuel.resolve(options.values()[0])
		var current: UnitInstance = s.boards[p].defense_slots[1]
		assert(current.card_data == next and current.mounted_spirits == [rider])
		assert(current.rider_bonuses.get(0) == 2 and s.graveyard[p].is_empty())
		assert(s.hand[p] == [old.card_data] and s.has_priority(p) and s.shift_used(p))
