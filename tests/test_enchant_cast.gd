extends SceneTree

const Magic := preload("res://core/FieldMagic.gd")
const Responses := preload("res://core/PrintResponse.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE

func card(id: String) -> CardData:
	return CardDatabase.get_card(id)

func _state(p: int) -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.active_player_id = p
	s.current_phase = Enums.Phase.ACTION
	for e in 6:
		for i in 10: s.mana_zone[p].append(e)
	for side in 2:
		for i in 12: s.deck[side].append(card("M1-01"))
	return s

func _resolve(s: GameState,p: int) -> Dictionary:
	assert(not s.pass_response_priority(1-p) and s.pass_response_priority(p))
	var follow := PrintDuel.resolve(s.pop_chain_effect().effect)
	while not follow.is_empty(): follow = PrintDuel.resolve(follow.values()[0])
	s.finish_chain_resolution()
	return follow

func put(s: GameState,p: int,id: String,i: int = 0) -> UnitInstance:
	var u := UnitInstance.new(card(id),p,i,ATK)
	s.boards[p].place_unit(u,ATK,i)
	return u

func use(s: GameState,p: int,id: String,index: int = 0) -> void:
	var c := card(id)
	s.hand[p].append(c)
	var opts: Dictionary = Responses.options(s,p,true).get(c,{})
	assert(opts.size() > index,id)
	assert(s.queue_chain_effect(p,c,"hand",opts.keys()[index],opts.values()[index]),id)
	_resolve(s,p)
	assert(c not in s.hand[p],id)
	if not c.is_enchant: assert(c in s.graveyard[p],id)

func _with_sea(p: int) -> void:
	var s := _state(p)
	s.extra_deck[p] = [card("M11-80"),card("M1-145")]
	assert(PrintDuel.activate_destiny_sea(s,p))
	var host := put(s,p,"M1-32")
	for id: String in ["M1-135","G2-241","M1-140"]:
		var spell := card(id)
		s.hand[p].append(spell)
		assert(not s.permits_card(p,spell) and not Responses.options(s,p,true).has(spell),id)
		assert(spell in s.hand[p])
	assert(not s.permits_card(p,card("M1-145")) and not PrintDuel.Formations.available(s,p,card("M1-145")))
	var base := host.current_ap
	use(s,p,"M1-120")
	assert(host.current_ap == base+2 and host.attached_enchantments[0].card == card("M1-120"))
	use(s,p,"M7-71")
	assert(host.current_ap == base+4 and s.boards[p].magic_count() == 0)
	var magic := Magic.entries(s,p)
	assert(magic.size() == 2 and magic[1].card == card("M7-71"))
	assert(Magic.destroy(s,p,magic[1]))
	assert(host.current_ap == base+2 and host.attached_enchantments.size() == 1)
	assert(s.boards[p].next_magic_slot() < 0 and s.destiny_sea[p].is_empty())

func _init() -> void:
	CardDatabase.initialize()
	for id: String in preload("res://core/AttachmentSpells.gd").IDS: assert(not card(id).is_enchant and card(id).card_type == Enums.CardType.SPELL,id)
	assert(card("P3-X32").total_cost == 3 and card("P3-X32").element_cost[Enums.Element.LIGHT] == 2)
	for p in 2:
		_with_sea(p)
		var s := _state(p)
		var anchor := put(s,p,"M10-01")
		var enemy := put(s,1-p,"M1-32")
		use(s,p,"P3-X31")
		assert(s.boards[p].shield_targets.values().has(enemy) and not enemy.can_attack())
		s.leave_field(anchor,s.graveyard[p])
		s.hand[p].append(card("P3-X32"))
		assert(PrintDuel.player_choices(s,p,card("P3-X32"),null).is_empty())
		s = _state(p)
		var ally := put(s,p,"M1-32")
		var foe := put(s,1-p,"M1-32")
		var ap := foe.current_ap
		use(s,p,"M7-71",1)
		assert(foe.current_ap == ap+2 and ally.current_ap == ap)
		use(s,p,"P1-94",1)
		assert(foe.card_data in s.hand[1-p] and s.deck[p].back() == card("M7-71"))
		s = _state(p)
		ally = put(s,p,"M5-56")
		foe = put(s,1-p,"M5-56")
		ap = ally.current_ap
		use(s,p,"M5-87")
		assert(ally.current_ap == ap+3 and foe.current_ap == ap)
		assert(not CardEffectRuntime.enchant_host_matches(card("P1-77"),put(s,p,"M8-19",1)))
		assert(CardEffectRuntime.enchant_host_matches(card("P1-77"),put(s,p,"M10-17",2)))
		assert(CardEffectRuntime.enchant_host_matches(card("M14-58"),UnitInstance.new(card("M1-32"),p,0,ATK)))
		s = _state(p)
		ally = put(s,p,"M1-32")
		foe = put(s,1-p,"M1-32")
		var c := card("M7-67")
		s.hand[p].append(c)
		var opts := PrintDuel.player_choices(s,p,c,null)
		assert(opts.size()==1 and PrintDuel.player_choices(s,p,c,ally).is_empty())
		assert(s.queue_chain_effect(p,c,"hand",opts.keys()[0],opts.values()[0]))
		s.leave_field(foe,s.graveyard[1-p])
		put(s,1-p,"M1-32")
		_resolve(s,p)
		assert(c not in s.boards[p].magic_slots and c in s.graveyard[p])
		s = _state(p)
		ally = put(s,p,"GG2015-02")
		s.hand[p].append(card("GG2015-01"))
		use(s,p,"AS-80")
		assert(ally.attached_arms.size()==1 and s.used.has("soul_arm_%d" % p))
		s = _state(p)
		ally = put(s,p,"M1-12")
		ap = ally.current_ap
		use(s,p,"QX-68")
		use(s,p,"MR-74")
		assert(ally.current_ap == ap+5 and card("QX-68") in s.graveyard[p])
		s = _state(p)
		use(s,p,"WD-92")
		assert(s.hand[p].size()==1 and s.deck[p].size()==9)
		var hp := s.player_hp[1-p]
		use(s,p,"S8-45")
		assert(s.player_hp[1-p]==hp-2)
		s = _state(p)
		s.hand[p] = [card("KS-27"),card("M1-01")]
		use(s,p,"SP-82")
		assert(s.hand[p].size()==3 and s.boards[p].face_up_units()[0].mounted_spirits.size()==1)
	print("PASS enchant cast")
	quit()
