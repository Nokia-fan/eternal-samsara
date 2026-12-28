extends SceneTree

const Match := preload("res://tools/wheel/engine/Match.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const D := Enums.Element.DARK
const L := Enums.Element.LIGHT
const F := Enums.Element.FIRE

func card(id: String) -> CardData:
	return CardDatabase.get_card(id)

func _initialize() -> void:
	CardDatabase.initialize()
	for p in 2:
		for id: String in ["M10-98","M14-74","M9-71","M9-98","SP-64","M2-93"]:
			_play(p,id)
	_stale()
	_eden()
	print("PASS extra magic · both seats")
	quit()

func _eden() -> void:
	var s := GameState.new()
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	var eden := card("M10-93")
	var host := UnitInstance.new(card("M2-48"),0,0,ATK)
	assert(s.boards[0].place_unit(host,ATK,0))
	s.extra_deck[0] = [eden,card("M10-92"),card("M11-78")]
	s.mana_zone[0] = [L,L,D,D]
	var choices := PrintDuel.zone_activation_options(s,0,eden,"extra")
	assert(choices.size() == 2)
	PrintDuel.resolve(choices.values()[0])
	assert(host.attached_enchantments.size() == 1 and s.extra_deck[0].size() == 2)
	assert(PrintDuel.zone_activation_options(s,0,eden,"extra").is_empty())
	PrintDuel.FantasyEvents.end_turn(s)
	assert(host.attached_enchantments.is_empty() and s.extra_deck[0].size() == 3)

func _play(p: int,id: String) -> void:
	var duel := Match.new()
	var s := duel.s
	s.print_mode = true
	s.active_player_id = p
	s.current_turn = 5
	s.current_phase = Enums.Phase.ACTION
	var spell := card(id)
	s.extra_deck[p] = [spell]
	s.mana_zone[p] = [D,D,L,L,F,F]
	var b := s.boards[p]
	var source := s.hand[p] if p == 0 else s.graveyard[p]
	if id == "M10-98": source.append(card("M10-54"))
	if id == "M9-98": s.graveyard[p] = [card("M6-91"),card("M6-91"),card("M5-85")]
	if id in ["M9-71","SP-64","M2-93"]:
		var host := UnitInstance.new(card({"M9-71":"M9-08","SP-64":"M8-04","M2-93":"M2-48"}[id]),p,0,ATK)
		assert(b.place_unit(host,ATK,0))
		if id == "SP-64":
			host.attached_enchantments.append({"card":card("M9-04"),"owner_id":p})
			for i in 3: s.extra_deck[p].append(card("M9-69"))
		if id == "M2-93":
			s.extra_deck[p].append(card("SP-154"))
			s.extra_deck[1-p] = [card("M14-74")]
			s.mana_zone[1-p] = [L,L,L]
	duel.advance()
	var index := -1
	for i in duel.actions.size():
		var action := duel.actions[i]
		if action.get("id") == id and action.zone == "extra":
			index = i
			break
	assert(index >= 0,id+str(duel.actions))
	assert(duel.play(p,duel.step,index).is_empty())
	if id == "M2-93":
		assert(s.effect_chain.items.size() == 1 and duel.actor == 1-p)
		if duel.actor == 1-p:
			assert(duel.actions.back().kind == "pass")
			assert(duel.play(duel.actor,duel.step,duel.actions.size()-1).is_empty())
		assert(b.face_up_units()[0].attached_enchantments[0].card == spell)
		assert(s.hand[p].is_empty() and s.extra_deck[p] == [card("SP-154")])
	else:
		assert(b.has_magic_named(spell.card_name) and not s.effect_chain.is_open,id)
	assert(spell not in s.extra_deck[p])
	if id == "M10-98": assert(source.is_empty() and b.has_unit_named(card("M10-54").card_name))
	if id in ["M9-98","SP-64"]: assert(s.removed[p].size() == 3)
	if id == "M9-71":
		PrintDuel.FantasyEvents.end_turn(s)
		assert(spell in s.removed[p] and b.magic_count() == 0)
	duel.dispose()
	print("OK ",id," seat ",p)

func _stale() -> void:
	var s := GameState.new()
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	var c := card("M10-98")
	s.extra_deck[0] = [c]
	s.hand[0] = [card("M10-54")]
	s.mana_zone[0] = [D,L,L,L]
	assert(PrintDuel.zone_activation_options(s,0,c,"extra").is_empty())
	s.mana_zone[0][1] = D
	var choices := PrintDuel.zone_activation_options(s,0,c,"extra")
	assert(choices.size() == 6)
	s.hand[0].clear()
	PrintDuel.resolve(choices.values()[0])
	assert(s.extra_deck[0] == [c] and s.boards[0].magic_count() == 0)
