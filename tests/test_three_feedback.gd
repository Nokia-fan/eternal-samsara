extends SceneTree

const ATK := Enums.ZoneType.ATTACK_ZONE

func _initialize() -> void:
	CardDatabase.initialize()
	for p in 2:
		_ling(p)
		_guan(p)
	print("PASS 凌操替换与关羽放置青龙偃月 · 双席")
	quit()

func _state(p: int,element: Enums.Element) -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	s.active_player_id = p
	s.mana_zone[p] = [element,element,Enums.Element.LIGHT,Enums.Element.LIGHT]
	return s

func _put(s: GameState,p: int,id: String,i: int) -> UnitInstance:
	var u := UnitInstance.new(CardDatabase.get_card(id),p,i,ATK)
	assert(s.boards[p].place_unit(u,ATK,i))
	return u

func _ling(p: int) -> void:
	var s := _state(p,Enums.Element.WATER)
	var ling := CardDatabase.get_card("M13-19")
	var old := _put(s,p,"P1-39",0)
	old.attacks_performed_this_turn = 1
	old.current_ap = 2
	s.hand[p] = [ling]
	assert(PrintDuel.zone_activation_options(s,p,ling,"hand").is_empty())
	old.current_ap = 3
	var previous := old.card_data
	var choices := PrintDuel.zone_activation_options(s,p,ling,"hand")
	assert(choices.size() == 1 and EffectChain.is_immediate_rule(choices.values()[0]))
	PrintDuel.resolve(choices.values()[0])
	assert(s.boards[p].attack_slots[0] == old and old.card_data == ling)
	assert(s.hand[p] == [previous] and old.attacks_performed_this_turn == 1)
	assert(s.used.has("ling:%d" % p))

func _guan(p: int) -> void:
	for from_grave: bool in [false,true]:
		var s := _state(p,Enums.Element.WIND)
		var guan := CardDatabase.get_card("M14-25")
		var blade := CardDatabase.get_card("M14-28")
		var material := CardDatabase.get_card("M14-27")
		var host: UnitInstance
		if from_grave:
			s.graveyard[p] = [guan]
			_put(s,p,material.id,0)
			s.deck[p] = [blade]
		else:
			host = _put(s,p,guan.id,0)
			s.graveyard[p] = [material]
			s.hand[p] = [blade]
		var choices := PrintDuel.zone_activation_options(s,p,guan,"graveyard") if from_grave else PrintDuel.activation_options(s,host)
		var done := false
		var text := "卡组放置" if from_grave else "手牌放置"
		for label: String in choices:
			if text in label and "攻击区1" in label:
				PrintDuel.resolve(choices[label])
				done = true
				break
		assert(done,str(choices.keys()))
		assert(s.boards[p].attack_slots[0].card_data == blade and s.removed[p] == [guan,material])
		assert(s.mana_count(p) == 4 and not s.spirit_used(p))
