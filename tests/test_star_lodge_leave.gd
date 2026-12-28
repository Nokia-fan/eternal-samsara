extends SceneTree

const ATK := Enums.ZoneType.ATTACK_ZONE
const WIND := Enums.Element.WIND

func _initialize() -> void:
	CardDatabase.initialize()
	for p in 2:
		_check(p)
	print("PASS 星宿离场 · 双席亢宿、心宿、毕宿")
	quit()

func _put(s: GameState,p: int,id: String,slot: int) -> UnitInstance:
	var unit := UnitInstance.new(CardDatabase.get_card(id),p,slot,ATK)
	assert(s.boards[p].place_unit(unit,ATK,slot))
	return unit

func _check(p: int) -> void:
	var s := GameState.new()
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	s.active_player_id = p
	s.mana_zone[p] = [WIND,WIND,WIND,WIND,WIND]
	var q := 1-p
	var home := _put(s,p,"SS-03",0)
	var heart := _put(s,p,"SS-06",1)
	var enemy := _put(s,q,"M1-01",0)
	s.leave_field(home,s.deck[p],null,false,false,q)
	assert(home.card_data in s.hand[p] and s.deck[p].is_empty())
	var choices := PrintDuel.leave_trigger_options(s)
	assert(choices.size() == 1)
	PrintDuel.resolve(choices.values()[0])
	assert(enemy.card_data in s.hand[q])

	s.deck[p] = [CardDatabase.get_card("M1-01")]
	s.leave_field(heart,s.deck[p],null,false,false,q)
	choices = PrintDuel.leave_trigger_options(s)
	var look := PrintDuel.resolve(choices.values()[0])
	assert(not look.is_empty())
	PrintDuel.resolve(look.values().back())
	choices = PrintDuel.leave_trigger_options(s)
	assert(choices.size() == 1 and "抽一张" in str(choices.keys()))
	var hands := s.hand[p].size()
	PrintDuel.resolve(choices.values()[0])
	assert(s.hand[p].size() == hands + 1 and not s.is_game_over)

	heart = _put(s,p,"SS-06",1)
	s.mana_zone[p] = [WIND,WIND,WIND]
	s.deck[p] = [heart.card_data]
	s.leave_field(heart,s.graveyard[p],null,false,false,-1,true)
	choices = PrintDuel.leave_trigger_options(s)
	look = PrintDuel.resolve(choices.values()[0])
	assert(look.size() == 4)
	PrintDuel.resolve(look.values()[0])
	assert(s.boards[p].attack_slots[0].card_data == heart.card_data)

	var bi := _put(s,p,"SS-22",2)
	s.leave_field(bi,s.graveyard[p],null,false,true,q)
	choices = PrintDuel.leave_trigger_options(s)
	assert(not choices.is_empty())
	PrintDuel.resolve(choices.values()[0])
	assert(s.boards[p].defense_slots[0].card_data == bi.card_data)
	s.leave_field(s.boards[p].defense_slots[0],s.graveyard[p],null,false,true,q)
	assert(PrintDuel.leave_trigger_options(s).is_empty())
