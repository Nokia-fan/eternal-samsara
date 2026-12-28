extends SceneTree

const Extra := preload("res://core/ExtraSpirits.gd")
const Match := preload("res://tools/wheel/engine/Match.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const WATER := Enums.Element.WATER
const EARTH := Enums.Element.EARTH
const LIGHT := Enums.Element.LIGHT

func _initialize() -> void:
	CardDatabase.initialize()
	var materials := {}
	for c: CardData in CardDatabase.get_all_playable_cards():
		if c.card_type == Enums.CardType.BATTLE_SPIRIT and not c.is_extra_deck:
			materials[c.card_name] = c
	for id: String in Extra.FUSIONS:
		_fusion(id,materials[Extra.FUSIONS[id][0]])
	_fusion_blockers()
	for p in 2:
		_ship(p,"M10-14","G2-26",4,"hand")
		_ship(p,"M10-15","G2-25",3,"graveyard")
	print("PASS 额外放置 · ",Extra.FUSIONS.size()," 张夜月共鸣、两艘载具双席响应")
	quit()

func _state() -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	return s

func _add_unit(s: GameState, p: int, c: CardData, slot: int, zone: Enums.ZoneType = ATK) -> UnitInstance:
	var u := UnitInstance.new(c,p,slot,zone)
	assert(s.boards[p].place_unit(u,zone,slot))
	return u

func _fusion(id: String, partner: CardData) -> void:
	var s := _state()
	var extra := CardDatabase.get_card(id)
	var first := CardDatabase.get_card("M9-60")
	s.extra_deck[0] = [extra]
	_add_unit(s,0,first,0)
	_add_unit(s,0,partner,1)
	var element: Enums.Element = Extra.FUSIONS[id][1]
	s.mana_zone[0] = [element,element,element]
	assert(PrintDuel.zone_activation_options(s,0,extra,"extra").is_empty(),id)
	s.mana_zone[0].append(element)
	var choices := PrintDuel.zone_activation_options(s,0,extra,"extra")
	assert(choices.size() == 6,id)
	for label: String in choices:
		if not label.ends_with("攻击区1"): continue
		assert(EffectChain.is_immediate_rule(choices[label]))
		PrintDuel.resolve(choices[label])
		break
	assert(s.boards[0].attack_slots[0].card_data == extra and s.boards[0].attack_slots[1] == null,id)
	assert(s.deck[0] == [first,partner] and s.extra_deck[0].is_empty(),id)

func _fusion_blockers() -> void:
	var s := _state()
	var extra := CardDatabase.get_card("M9-45")
	var first := CardDatabase.get_card("M9-60")
	var partner := CardDatabase.get_card("M9-42")
	s.extra_deck[0] = [extra]
	var base := _add_unit(s,0,first,0)
	_add_unit(s,0,partner,1)
	s.mana_zone[0] = [EARTH,EARTH,LIGHT,LIGHT]
	s.used["g2_seal_iii_0"] = true
	assert(PrintDuel.zone_activation_options(s,0,extra,"extra").is_empty())
	s.used.erase("g2_seal_iii_0")
	var other := _add_unit(s,0,CardDatabase.get_card("SP-152"),2)
	assert(PrintDuel.zone_activation_options(s,0,extra,"extra").is_empty())
	s.boards[0].remove_unit(ATK,other.slot_index)
	var choices := PrintDuel.zone_activation_options(s,0,extra,"extra")
	assert(not choices.is_empty())
	s.boards[0].remove_unit(ATK,base.slot_index)
	PrintDuel.resolve(choices.values()[0])
	assert(s.extra_deck[0] == [extra] and s.deck[0].is_empty() and s.boards[0].attack_slots[1].card_data == partner)

func _ship(p: int, id: String, material_id: String, mana: int, source: String) -> void:
	var duel := Match.new()
	var s := duel.s
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	s.active_player_id = p
	var ship := CardDatabase.get_card(id)
	var material := CardDatabase.get_card(material_id)
	s.extra_deck[p] = [ship]
	var pile := s.hand[p] if source == "hand" else s.graveyard[p]
	pile.append(material)
	s.mana_zone[p].resize(mana)
	s.mana_zone[p].fill(WATER)
	assert(PrintDuel.zone_activation_options(s,p,ship,"extra").is_empty(),id)
	s.active_player_id = 1-p
	assert(s.begin_priority_window(p))
	duel.advance()
	var picked := -1
	for i in duel.actions.size():
		var action: Dictionary = duel.actions[i]
		if action.get("id") != id: continue
		assert(action.zone == "extra")
		picked = i
		break
	assert(picked >= 0 and duel.actor == p,id)
	assert(duel.play(p,duel.step,picked).is_empty())
	assert(s.extra_deck[p].is_empty() and pile.is_empty() and s.removed[p] == [material],id)
	assert(s.boards[p].has_unit_named(ship.card_name) and s.effect_chain.items.is_empty(),id)
	duel.dispose()
