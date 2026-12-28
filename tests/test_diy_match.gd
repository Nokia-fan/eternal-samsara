extends SceneTree

const Match := preload("res://tools/wheel/engine/Match.gd")
const DIY := ["SP-162","SP-163","SP-164","SP-165","SP-166"]
const CODE := "res://deliverables/三国DIY卡组码.txt"

func _initialize() -> void:
	CardDatabase.initialize()
	var main: Array = []
	for id: String in DIY + ["P1-04","P1-05","P1-06","P1-07","P1-14","P1-15","P1-16","P1-62","P1-64","P1-65","P1-104"]:
		for i in 3: main.append(id)
	main.append_array(["P1-96","P1-98"])
	var code := DeckManager.export_deck_to_code("三国 DIY · 魏武与虎牢关",main,[])
	var deck := DeckManager.import_deck_from_code(code)
	assert(deck.main == main and Match.validate(deck).is_empty(),Match.validate(deck))
	if "--code" in OS.get_cmdline_user_args(): print(code)
	elif FileAccess.file_exists(CODE): assert(FileAccess.get_file_as_string(CODE).strip_edges() == code)
	for p in 2:
		for id: String in DIY: _play(p,id)
	seed(162166)
	_mirror(deck)
	print("PASS DIY 50 cards, 5 plays x 2 seats")
	quit()

func _mirror(deck: Dictionary) -> void:
	var duel := Match.new()
	duel.start([deck,deck],{"opening":5,"limit":8,"draw":true,"extra":true})
	var used := {}
	while not duel.s.is_game_over and duel.step < 1200:
		var index := -1
		var best := 100
		for i in duel.actions.size():
			var action := duel.actions[i]
			var rank := ["keep","adjust","choose","defend","pass","charge","play","attack","end"].find(action.kind)
			if rank < 0: continue
			if action.kind == "play" and action.id not in DIY: rank += 1
			if rank < best:
				best = rank
				index = i
		assert(index >= 0,str(duel.actions))
		var selected := duel.actions[index]
		if selected.kind == "play" and selected.id in DIY: used[selected.id] = true
		var result := duel.play(duel.actor,duel.step,index)
		assert(result.is_empty(),result)
	assert(duel.s.is_game_over and not used.is_empty())
	print("PASS DIY mirror ",duel.step," decisions ",used.keys())
	duel.dispose()

func _play(p: int,id: String) -> void:
	var duel := Match.new()
	var s := duel.s
	s.print_mode = true
	s.active_player_id = p
	s.current_turn = 5
	s.current_phase = Enums.Phase.ACTION
	var c := CardDatabase.get_card(id)
	s.hand[p].append(c)
	for i in 4:
		s.mana_zone[p].append_array([Enums.Element.FIRE,Enums.Element.DARK])
		s.deck[p].append(CardDatabase.get_card("P1-15"))
	if id == "SP-164":
		var unit := UnitInstance.new(CardDatabase.get_card("P1-15"),p,0,Enums.ZoneType.ATTACK_ZONE)
		assert(s.boards[p].place_unit(unit,unit.current_zone,0))
	duel.advance()
	var index := -1
	for i in duel.actions.size():
		var action := duel.actions[i]
		if action.kind == "play" and action.id == id:
			index = i
			break
	assert(index >= 0,id + str(duel.actions))
	assert(duel.play(p,duel.step,index).is_empty())
	for i in 12:
		if duel.actions.is_empty(): break
		if duel.actions[0].kind == "choose":
			assert(duel.play(duel.actor,duel.step,0).is_empty())
		elif duel.actions.back().kind == "pass":
			assert(duel.play(duel.actor,duel.step,duel.actions.size()-1).is_empty())
		else: break
	assert(c not in s.hand[p] and not s.effect_chain.is_open,id)
	if c.card_type == Enums.CardType.BATTLE_SPIRIT:
		assert(s.boards[p].has_unit_named(c.card_name),id)
	else:
		assert(s.boards[p].has_sanctuary(),id)
	duel.dispose()
