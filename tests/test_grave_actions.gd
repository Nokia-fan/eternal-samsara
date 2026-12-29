extends SceneTree

const Response := preload("res://core/PrintResponse.gd")
const MatchEngine := preload("res://tools/wheel/engine/Match.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const WIND := Enums.Element.WIND
const WATER := Enums.Element.WATER
const FIRE := Enums.Element.FIRE

func c(id: String) -> CardData:
	return CardDatabase.get_card(id)

func state(p: int) -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.active_player_id = p
	s.current_turn = 5
	s.current_phase = Enums.Phase.ACTION
	for q in 2:
		for i in 10: s.deck[q].append(c("M1-65"))
	return s

func put(s: GameState,p: int,id: String,z: Enums.ZoneType = ATK,i: int = 0) -> UnitInstance:
	var u := UnitInstance.new(c(id),p,i,z)
	assert(s.boards[p].place_unit(u,z,i))
	return u

func options(s: GameState,p: int,id: String,zone: String = "graveyard") -> Dictionary:
	return PrintDuel.zone_activation_options(s,p,c(id),zone)

func pick(choices: Dictionary,fragment: String) -> Callable:
	for title: String in choices:
		if fragment in title: return choices[title]
	assert(false,"缺少选项 "+fragment+" / "+str(choices.keys()))
	return Callable()

func queue(s: GameState,p: int,id: String,path: Array,zone: String = "graveyard") -> void:
	var choices := {}
	for entry: Dictionary in Response.activated_effect_options(s,p,s.response_player == -1):
		if entry.card == c(id) and entry.source == zone:
			assert(not entry.get("immediate",false))
			choices = entry.options
	var action: Callable
	for label: String in path:
		action = pick(choices,label)
		if EffectChain.awaiting_targets(action):
			assert(not s.queue_chain_effect(p,c(id),zone,label,action))
			choices = EffectChain.additional_choices(action)
	assert(s.queue_chain_effect(p,c(id),zone,path.back(),action,s.response_player >= 0))
	assert(s.response_player == 1-p and s.effect_chain.items.back().source_zone == zone)

func resolve(s: GameState,p: int,path: Array = []) -> void:
	assert(not s.pass_response_priority(1-p) and s.pass_response_priority(p))
	var choices := PrintDuel.resolve(s.pop_chain_effect().effect)
	for label: String in path:
		choices = PrintDuel.resolve(pick(choices,label))
	assert(choices.is_empty(),str(choices.keys()))
	s.finish_chain_resolution()

func _initialize() -> void:
	CardDatabase.initialize()
	for p in 2:
		_sea(p)
	print("PASS 墓地起动 · 双席、连锁、门槛、对象和次数")
	quit()

func _sea(p: int) -> void:
	var id := "M12-02"
	for hand in [true,false]:
		var s := state(p)
		var other := put(s,1-p,"M1-04")
		s.graveyard[p] = [c(id),c(id)]
		s.mana_zone[p] = [WATER,WATER,FIRE,FIRE,FIRE]
		assert(options(s,p,id).is_empty())
		var from_zone := s.hand[p] if hand else s.graveyard[p]
		from_zone.append(c("M1-16"))
		s.mana_zone[p][0] = FIRE
		assert(options(s,p,id).is_empty())
		s.mana_zone[p][0] = WATER
		s.mana_zone[p].pop_back()
		assert(options(s,p,id).is_empty())
		s.mana_zone[p].append(FIRE)
		if not hand:
			s.active_player_id = 1-p
			assert(s.begin_priority_window(p))
		var action := pick(options(s,p,id),"复活海渊")
		assert(not s.queue_chain_effect(p,c(id),"field","错区",action))
		assert(not options(s,p,id).is_empty())
		queue(s,p,id,["手牌" if hand else "墓地水族"])
		assert(s.graveyard[p].count(c(id)) == 2 and not other.effects_suppressed_this_turn)
		resolve(s,p,["防守区2","攻击区3"])
		assert(s.boards[p].defense_slots[1].card_data == c(id) and other.effects_suppressed_this_turn)
		assert(s.boards[p].attack_slots[2].card_data == c("M1-16") and c("M1-16") not in from_zone)
		assert(s.graveyard[p].count(c(id)) == 1)
		s.leave_field(s.boards[p].defense_slots[1],s.graveyard[p])
		s.current_turn += 2
		s.active_player_id = p
		s.used.clear()
		s.hand[p].append(c("M1-16"))
		assert(options(s,p,id).is_empty())
	var b := state(p)
	b.graveyard[p] = [c(id),c("M1-16")]
	b.mana_zone[p] = [WATER,WATER,FIRE,FIRE,FIRE]
	for i in 3: put(b,p,"M1-65",DEF,i)
	put(b,p,"M1-65")
	put(b,p,"M1-65",ATK,1)
	assert(options(b,p,id).is_empty())
	b.boards[p].remove_unit(ATK,1)
	queue(b,p,id,["墓地水族"])
	assert(b.move_card_to_removed(p,c("M1-16"),"graveyard"))
	resolve(b,p)
	assert(c(id) in b.graveyard[p])
	b.hand[p].append(c("M1-16"))
	assert(options(b,p,id).is_empty())
