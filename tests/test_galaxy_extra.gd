extends SceneTree

const Magic := preload("res://core/FieldMagic.gd")
const Response := preload("res://core/PrintResponse.gd")
const LIGHT := Enums.Element.LIGHT
const ATK := Enums.ZoneType.ATTACK_ZONE

func _init() -> void:
	CardDatabase.initialize()
	_legal_deck()
	_cast_god_keys()
	_seal_blocks_extra()
	_bind_god_key()
	_discard_god_key_in_response()
	print("PASS 银河空刃 · 额外施放、门槛、神眷触发及三张上限")
	quit()

func _state() -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	return s

func _card(id: String) -> CardData:
	return CardDatabase.get_card(id)

func _legal_deck() -> void:
	var main := []
	for id: String in ["M2-48","M1-65","M1-66","M10-04","M10-05","M11-09"]:
		main.append_array([id,id,id])
	for number in range(98,115):
		for copy in 3:
			if main.size() < 50: main.append("M1-%d" % number)
	var extra := ["SP-154","M2-93","M2-94","M2-95","M3-95"]
	var legality := DeckManager.validate_deck(main,extra)
	assert(legality.is_legal,str(legality.errors))
	main[49] = extra.pop_back()
	assert(not DeckManager.validate_deck(main,extra).is_legal)
	extra.append(main[49])
	main[49] = main[0]
	main[0] = "M1-01"
	assert(DeckManager.validate_deck(main,extra).is_legal)
	main[1] = "M1-02"
	assert("至少放入 18 张" in str(DeckManager.validate_deck(main,extra).errors))

func _host(s: GameState,slot: int) -> UnitInstance:
	var u := UnitInstance.new(_card("M2-48"),0,slot,ATK)
	assert(s.boards[0].place_unit(u,ATK,slot))
	return u

func _cast_god_keys() -> void:
	var s := _state()
	var blade := _card("SP-154")
	var shield := _card("M2-93")
	var keys := [shield,_card("M2-94"),_card("M2-95"),_card("M3-95")]
	s.extra_deck[0] = keys.duplicate()
	var u := _host(s,0)
	s.mana_zone[0] = [LIGHT,LIGHT,LIGHT]
	assert(PrintDuel.zone_activation_options(s,0,shield,"extra").is_empty())
	s.extra_deck[0].append(blade)
	s.mana_zone[0] = [LIGHT,LIGHT]
	assert(PrintDuel.zone_activation_options(s,0,shield,"extra").is_empty())
	s.mana_zone[0].append(LIGHT)
	s.used["silence0"] = true
	assert(PrintDuel.zone_activation_options(s,0,shield,"extra").is_empty())
	s.used.erase("silence0")
	var appeared := false
	for entry: Dictionary in Response.activated_effect_options(s,0,true):
		if entry.card == shield:
			appeared = true
			assert(entry.source == "extra_spell" and not entry.get("immediate",false))
	assert(appeared)
	s.hand[0].append(shield)
	for i in 3:
		var card: CardData = keys[i]
		var choices := PrintDuel.zone_activation_options(s,0,card,"extra")
		assert(choices.size() == 1)
		assert(s.queue_chain_effect(0,card,"extra_spell",choices.keys()[0],choices.values()[0]))
		assert(card not in s.extra_deck[0] and s.hand[0] == [shield])
		assert(s.effect_chain.items.back().source_zone == "hand")
		assert(s.effect_chain.items.back().source_origin == "extra_deck")
		assert(not s.pass_response_priority(1) and s.pass_response_priority(0))
		PrintDuel.resolve(s.pop_chain_effect().effect)
		s.finish_chain_resolution()
		assert(u.attached_enchantments[i].card == card)
	assert(PrintDuel.zone_activation_options(s,0,keys[3],"extra").is_empty())
	assert(not PrintDuel.Spells.legal(s,0,shield))
	s.used.clear()
	assert(s.begin_priority_window(0))
	assert(not PrintDuel.zone_activation_options(s,0,keys[3],"extra").is_empty())
	assert(PrintDuel.zone_activation_options(s,1,keys[3],"extra").is_empty())
	var first: Dictionary = Magic.entries(s,0,false)[0]
	var bounced: CardData = first.card
	assert(Magic.return_to_hand(s,0,first,0,bounced))
	assert(bounced in s.removed[0])

func _seal_blocks_extra() -> void:
	var s := _state()
	var shield := _card("M2-93")
	var spear := _card("M2-94")
	s.mana_zone[0] = [LIGHT,LIGHT,LIGHT]
	s.extra_deck[0] = [_card("SP-154"),shield]
	s.hand[0] = [spear]
	var host := _host(s,0)
	s.used["g2_seal_iii_0"] = true
	assert(PrintDuel.zone_activation_options(s,0,shield,"extra").is_empty())
	assert(not PrintDuel.player_choices(s,0,spear,null).is_empty())
	assert(preload("res://core/M23Binding.gd").enter(s,host).keys().all(func(label: String) -> bool: return "额外卡组" not in label))
	s.used.erase("g2_seal_iii_0")
	var choices := PrintDuel.zone_activation_options(s,0,shield,"extra")
	assert(s.queue_chain_effect(0,shield,"extra_spell",choices.keys()[0],choices.values()[0]))
	s.used["g2_seal_iii_0"] = true
	assert(not s.pass_response_priority(1) and s.pass_response_priority(0))
	PrintDuel.resolve(s.pop_chain_effect().effect)
	s.finish_chain_resolution()
	assert(host.attached_enchantments.is_empty() and s.graveyard[0] == [shield])

func _bind_god_key() -> void:
	var s := _state()
	var shield := _card("M2-93")
	s.extra_deck[0] = [_card("SP-154"),shield]
	s.deck[0] = [_card("M2-48"),_card("M2-48")]
	var u := _host(s,0)
	var choices := preload("res://core/M23Binding.gd").enter(s,u)
	var chosen := false
	for label: String in choices:
		if "额外卡组" in label:
			PrintDuel.resolve(choices[label])
			chosen = true
			break
	assert(chosen and u.attached_enchantments.front().card == shield)
	assert(shield not in s.extra_deck[0] and s.hand[0].size() == 2)
	assert(int(s.used.get("galaxy_key_entries:0",0)) == 1)

func _discard_god_key_in_response() -> void:
	var s := _state()
	var shield := _card("M2-93")
	var gun := _card("M2-95")
	var blade := _card("SP-154")
	s.extra_deck = [[blade,shield],[blade,gun]]
	s.mana_zone[0] = [LIGHT,LIGHT,LIGHT]
	var u := _host(s,0)
	var options := PrintDuel.zone_activation_options(s,0,shield,"extra")
	assert(s.queue_chain_effect(0,shield,"extra_spell",options.keys()[0],options.values()[0]))
	var messenger := UnitInstance.new(_card("M2-50"),1,0,ATK)
	assert(s.boards[1].place_unit(messenger,ATK,0))
	var entry := preload("res://core/M23Entry.gd")._messenger.bind(s,messenger)
	assert(s.queue_chain_effect(1,messenger.card_data,"field","神眷遣使",entry,true,messenger))
	assert(not s.pass_response_priority(0) and s.pass_response_priority(1))
	options = PrintDuel.resolve(s.pop_chain_effect().effect)
	options = PrintDuel.resolve(options.values()[0])
	assert("舍弃额外神键" in str(options.keys()))
	PrintDuel.resolve(options.values()[0])
	assert(s.effect_chain.items.is_empty())
	assert(s.removed[0] == [shield] and s.graveyard[1] == [gun])
	assert(s.hand[1].is_empty() and u.attached_enchantments.is_empty())
	assert(not s.used.has("galaxy_key_entries:0") and not s.used.has("galaxy_key_entries:1"))
	s.finish_chain_resolution()
