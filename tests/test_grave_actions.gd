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
		_queen(p)
		_ice(p)
		_jeya(p)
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

func _queen(p: int) -> void:
	var id := "M14-52"
	var spell := c("M14-73")
	assert(spell.magic_resist == 6)
	for field in [false,true]:
		for count in 3:
			var s := state(p)
			var queen := put(s,p,id)
			assert(s.blocks_effect_move(queen,1-p) and not s.blocks_effect_move(queen,p))
			assert(s.leave_field(queen,s.graveyard[p],null,false,false,-1,true,false))
			var a := put(s,1-p,"M1-04")
			var b := put(s,1-p,"M1-65",DEF)
			var hidden := put(s,1-p,"M1-04",DEF,1)
			hidden.face_down = true
			put(s,1-p,"M1-20",ATK,1)
			s.graveyard[p].append(c("M1-135"))
			assert(options(s,p,id).is_empty())
			if field: assert(s.boards[p].add_magic(spell))
			else: s.graveyard[p].append(spell)
			var path := ["移出场上" if field else "移出墓地"]
			assert(EffectChain.additional_choices(pick(options(s,p,id),path[0])).size() == 3)
			if count == 0: path.append("不破坏")
			else:
				path.append("炎马斥候")
				path.append("只破坏一张" if count == 1 else "神眷骑士")
			queue(s,p,id,path)
			assert(s.removed[p].is_empty() and c(id) in s.graveyard[p])
			resolve(s,p,["防守区2"])
			assert(s.removed[p] == [spell] and s.boards[p].defense_slots[1].card_data == c(id))
			assert((a.card_data in s.graveyard[1-p]) == (count > 0))
			assert((b.card_data in s.graveyard[1-p]) == (count > 1))
			assert(s.boards[1-p].defense_slots[1] == hidden)
	for replace_spell in [true,false]:
		var s := state(p)
		s.graveyard[p].append(c(id))
		assert(s.boards[p].add_magic(spell))
		var enemy := put(s,1-p,"M1-04")
		queue(s,p,id,["移出场上","炎马斥候","只破坏一张"])
		if replace_spell:
			s.boards[p].remove_magic(0)
			assert(s.boards[p].add_magic(spell))
			resolve(s,p)
			assert(s.removed[p].is_empty() and c(id) in s.graveyard[p] and options(s,p,id).is_empty())
		else:
			s.leave_field(enemy,s.hand[1-p])
			enemy = put(s,1-p,"M1-04")
			resolve(s,p,["攻击区1"])
		assert(s.boards[1-p].attack_slots[0] == enemy)
	for zone: String in ["hand","deck"]:
		var s := state(p)
		s.graveyard[p].append(c(id))
		var src := s.hand[p] if zone == "hand" else s.deck[p]
		src.push_front(c(id))
		assert(s.discard_card(p,c(id),zone,0))
		assert(s.deck[p].back() == c(id) and s.graveyard[p].count(c(id)) == 1)

func _ice(p: int) -> void:
	var id := "M12-14"
	var ice := c(id)
	for extra in [false,true]:
		var s := state(p)
		s.graveyard[p] = [ice]
		assert(options(s,p,id).is_empty())
		var materials := s.extra_deck[p] if extra else s.graveyard[p]
		materials.append(ice)
		var title := "额外卡组" if extra else "移出墓地1"
		queue(s,p,id,[title])
		assert(s.removed[p].is_empty())
		resolve(s,p,["攻击区2"])
		assert(s.removed[p] == [ice] and s.graveyard[p].is_empty() and s.extra_deck[p].is_empty())
		assert(s.boards[p].attack_slots[1].card_data == ice)
		s.graveyard[p] = [ice,ice]
		assert(options(s,p,id).is_empty())
	var s := state(p)
	s.graveyard[p] = [ice]
	s.extra_deck[p] = [ice]
	s.active_player_id = 1-p
	assert(s.begin_priority_window(p))
	queue(s,p,id,["额外卡组"])
	assert(s.move_card_to_removed(p,ice,"extra"))
	resolve(s,p)
	assert(s.graveyard[p] == [ice] and s.removed[p] == [ice])

func _jeya(p: int) -> void:
	var id := "M8-39"
	var s := state(p)
	s.graveyard[p] = [c(id)]
	var block := put(s,p,"M9-28")
	assert(options(s,p,id).is_empty())
	s.boards[p].remove_unit(ATK,block.slot_index)
	queue(s,p,id,["从墓地移出"])
	assert(s.removed[p].is_empty())
	resolve(s,p)
	assert(s.removed[p] == [c(id)] and s.graveyard[p].is_empty())
	var unit := put(s,p,id)
	var opts := PrintDuel.activation_options(s,unit)
	assert(s.queue_chain_effect(p,c(id),"field","移出",pick(opts,"移出婕亚"),false,unit))
	resolve(s,p)
	assert(s.removed[p].count(c(id)) == 2 and s.boards[p].attack_slots[0] == null)
