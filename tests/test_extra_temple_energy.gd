extends SceneTree

const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const LIGHT := Enums.Element.LIGHT
const Responses := preload("res://core/PrintResponse.gd")

func _initialize() -> void:
	CardDatabase.initialize()
	for p in 2:
		_temple(p)
		_energy(p)
	print("PASS 无限神殿与元气爆发 · 双席、法力、次数、战位、专用魔法和额外封锁")
	quit()

func _state(p: int) -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.active_player_id = p
	s.current_turn = 6
	s.current_phase = Enums.Phase.ACTION
	return s

func _unit(s: GameState,p: int,id: String,zone: Enums.ZoneType,slot: int) -> UnitInstance:
	var unit := UnitInstance.new(CardDatabase.get_card(id),p,slot,zone)
	assert(s.boards[p].place_unit(unit,zone,slot),id)
	return unit

func _temple(p: int) -> void:
	var s := _state(p)
	var temple := CardDatabase.get_card("M12-84")
	var legend := CardDatabase.get_card("SP-144")
	var payment := _unit(s,p,"M6-22",ATK,0)
	for zone: Enums.ZoneType in [ATK,DEF]:
		for slot in range(1 if zone == ATK else 0,3):
			_unit(s,p,"M1-01",zone,slot)
	s.extra_deck[p] = [temple,legend]
	s.mana_zone[p] = [LIGHT,LIGHT,LIGHT]
	assert(PrintDuel.zone_activation_options(s,p,temple,"extra").is_empty())
	s.mana_zone[p].append(LIGHT)
	var choices := PrintDuel.zone_activation_options(s,p,temple,"extra")
	assert(choices.size() == 1 and "攻击区1" in str(choices.keys()))
	assert(EffectChain.is_immediate_rule(choices.values()[0]))
	var offered := false
	for item: Dictionary in Responses.activated_effect_options(s,p,true):
		if item.card == temple and item.immediate: offered = true
	assert(offered)
	payment.current_ap = 6
	PrintDuel.resolve(choices.values()[0])
	assert(payment.card_data not in s.removed[p] and legend in s.extra_deck[p])
	payment.current_ap = 5
	choices = PrintDuel.zone_activation_options(s,p,temple,"extra")
	PrintDuel.resolve(choices.values()[0])
	assert(s.boards[p].attack_slots[0].card_data == legend)
	assert(s.removed[p] == [payment.card_data] and s.extra_deck[p] == [temple])
	assert(s.mana_count(p) == 4 and s.used.has("temple:%d" % p))
	s.boards[p].remove_unit(DEF,0)
	_unit(s,p,"M6-22",DEF,0)
	s.boards[p].remove_unit(ATK,0)
	s.extra_deck[p].append(legend)
	assert(PrintDuel.zone_activation_options(s,p,temple,"extra").is_empty())
	s.used.clear()
	s.current_turn += 1
	assert(not PrintDuel.zone_activation_options(s,p,temple,"extra").is_empty())

func _energy(p: int) -> void:
	var s := _state(p)
	var energy := CardDatabase.get_card("M10-100")
	var bird := CardDatabase.get_card("M10-32")
	var sword := CardDatabase.get_card("M10-80")
	var cannon := CardDatabase.get_card("M10-81")
	var draw := CardDatabase.get_card("M1-02")
	s.extra_deck[p] = [energy,sword,cannon]
	s.deck[p] = [draw,draw,draw]
	assert(PrintDuel.zone_activation_options(s,p,energy,"extra").is_empty())
	var unit := _unit(s,p,bird.id,ATK,0)
	PrintDuel.queue_placement_entry(s,unit)
	var choices := PrintDuel.leave_trigger_options(s)
	assert(choices.size() == 1 and "抽一张牌" in str(choices.keys()))
	choices = PrintDuel.resolve(choices.values()[0])
	assert(s.hand[p] == [draw] and s.deck[p].size() == 2)
	assert(choices.size() == s.boards[p].magic_destinations().size() + 1 and sword.card_name in str(choices.keys()) and cannon.card_name not in str(choices.keys()),str(choices.keys())+" "+str(sword.subtypes))
	PrintDuel.resolve(choices.values()[0])
	assert(s.boards[p].magic_slots[0] == sword and s.extra_deck[p] == [energy,cannon])
	var bomber := _unit(s,p,"M10-31",ATK,1)
	s.used["g2_seal_iii_%d" % p] = true
	PrintDuel.queue_placement_entry(s,bomber)
	choices = PrintDuel.leave_trigger_options(s)
	assert(choices.size() == 1)
	assert(PrintDuel.resolve(choices.values()[0]).is_empty())
	assert(s.hand[p] == [draw,draw] and cannon in s.extra_deck[p])
	s.used.clear()
	PrintDuel.queue_placement_entry(s,bomber)
	choices = PrintDuel.leave_trigger_options(s)
	choices = PrintDuel.resolve(choices.values()[0])
	var declined := false
	for label: String in choices:
		if label.begins_with("不放置"):
			PrintDuel.resolve(choices[label])
			declined = true
			break
	assert(declined and s.hand[p].size() == 3 and cannon in s.extra_deck[p])
