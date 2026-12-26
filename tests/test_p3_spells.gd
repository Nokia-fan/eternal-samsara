extends SceneTree
## 实卡、玩家双方和连锁中的明暗变化。禁用时不得回退到自动编译或通用文本效果。
const P3 := preload("res://core/PrintP3.gd")
const Responses := preload("res://core/PrintResponse.gd")
const Ambush := preload("res://core/PrintAmbush.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE

func _init() -> void:
	_run.call_deferred()

func _state(p: int,id: String) -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.active_player_id = p
	s.current_turn = 5+p
	s.current_phase = Enums.Phase.ACTION
	for side in 2:
		s.mana_zone[side] = [2,2,2,2,0,0,1,1]
		s.deck[side] = [CardDatabase.get_card("M1-07")]
	s.hand[p].append(CardDatabase.get_card(id))
	return s

func _place(s: GameState,p: int,id: String,i: int,zone: Enums.ZoneType = ATK) -> UnitInstance:
	var u := UnitInstance.new(CardDatabase.get_card(id),p,i,zone)
	assert(s.boards[p].place_unit(u,zone,i))
	return u

func _cover(s: GameState,p: int,id: String = "M13-14") -> UnitInstance:
	var active := s.active_player_id
	s.active_player_id = p
	var card := CardDatabase.get_card(id)
	s.hand[p].append(card)
	assert(PrintDuel.deploy(s,p,card,DEF,0,true,[],true))
	s.active_player_id = active
	s.has_summoned_spirit_this_turn = false
	var u: UnitInstance = s.boards[p].defense_slots[0]
	assert(u.face_down)
	return u

func _declare(s: GameState,p: int,c: CardData,options: Dictionary) -> void:
	assert(options.size() == 1)
	assert(s.queue_chain_effect(p,c,"hand",options.keys()[0],options.values()[0],s.response_player == p))
	assert(not s.pass_response_priority(1-p))
	assert(s.pass_response_priority(p))

func _resolve(s: GameState) -> void:
	var follow := PrintDuel.resolve(s.pop_chain_effect().effect)
	assert(follow.is_empty())
	s.finish_chain_resolution()

func _unavailable(s: GameState,p: int,c: CardData) -> void:
	assert(PrintDuel.player_choices(s,p,c,null).is_empty())
	assert(PrintDuel.G1G2.spell_choices(s,p,c).is_empty())
	assert(CardEffectRuntime.spell_choices(s,p,c).is_empty())
	assert(c in s.hand[p] and s.effect_chain.items.is_empty())

func _knife(p: int,enemy: String,phase: Enums.Phase) -> void:
	var s := _state(p,P3.KNIFE)
	var c: CardData = s.hand[p][0]
	var target := _place(s,1-p,enemy,0)
	var hp := target.current_dp
	assert(s.boards[1-p].immune_to_opponent_magic_effects(target,c))
	var strategist := _cover(s,p,"P3-S07")
	# 有盖放牌但没有另一张可读攻击力的战魂。载具和受伤者本身均不合格。
	_place(s,p,"M1-23",1)
	_unavailable(s,p,c)
	Ambush.reveal(s,strategist)
	assert("策士" in strategist.card_data.subtypes and strategist.current_ap == 3)
	s.active_player_id = 1-p
	s.current_phase = phase
	assert(s.begin_priority_window(1-p) and not s.pass_response_priority(1-p))
	var choices: Dictionary = Responses.options(s,p)[c]
	assert("周瑜" in choices.keys()[0] and "X=3" in choices.keys()[0])
	_declare(s,p,c,choices)
	assert(target.current_dp == hp)
	_resolve(s)
	assert(target.current_dp == hp-3 and c in s.graveyard[p])
	assert(s.current_phase == phase and s.has_priority(1-p))

func _references(p: int) -> void:
	var s := _state(p,P3.KNIFE)
	var c: CardData = s.hand[p][0]
	var enemy := _place(s,1-p,"M3-47",0)
	var other := _place(s,1-p,"M1-07",1)
	_unavailable(s,p,c)
	var own := _cover(s,p,"P3-S01")
	var hidden := _cover(s,1-p)
	assert(PrintDuel.player_choices(s,p,c,hidden).is_empty())
	var choices := PrintDuel.player_choices(s,p,c,enemy)
	for label: String in choices:
		assert(own.card_data.card_name not in label and hidden.card_data.card_name not in label)
		assert(other.card_data.card_name in label)
	_declare(s,p,c,choices)
	other.current_ap = 2
	_resolve(s)
	assert(enemy.current_dp == enemy.max_dp-2 and hidden.face_down and own.face_down)

func _lost_target(p: int,lose_reference: bool) -> void:
	var s := _state(p,P3.KNIFE)
	var c: CardData = s.hand[p][0]
	var reference := _place(s,p,"P3-S07",0)
	var target := _place(s,1-p,"M3-47",0)
	_declare(s,p,c,PrintDuel.player_choices(s,p,c,target))
	if lose_reference:
		reference.face_down = true
	else:
		assert(s.leave_field(target,s.hand[1-p]))
		target = _place(s,1-p,"M3-47",0)
	_resolve(s)
	assert(c in s.graveyard[p] and target.current_dp == target.max_dp)

func _havoc(p: int) -> void:
	var s := _state(p,P3.HAVOC)
	var c: CardData = s.hand[p][0]
	var immune := _place(s,1-p,"M3-47",0)
	var shield := _place(s,1-p,"M1-70",1)
	var resist := _place(s,1-p,"P3-X01",2,DEF)
	var vehicle := _place(s,1-p,"M1-23",1,DEF)
	var hidden := _cover(s,1-p)
	_unavailable(s,p,c)
	var monkey := _place(s,p,"P3-X01",0)
	monkey.face_down = true
	_unavailable(s,p,c)
	monkey.face_down = false
	s.mana_zone[p] = [2]
	_unavailable(s,p,c)
	s.mana_zone[p] = [2,2,2,2]
	s.damage_transfers[shield] = immune
	assert(s.boards[1-p].shield_value_for(shield) > 0)
	_declare(s,p,c,PrintDuel.player_choices(s,p,c,null))
	_resolve(s)
	for u: UnitInstance in [immune,shield,resist]:
		assert(u.current_dp == u.max_dp-12 and u.card_data in s.graveyard[1-p])
	assert(hidden.face_down and hidden.current_dp == hidden.max_dp)
	assert(vehicle.current_dp == vehicle.max_dp and monkey.current_dp == monkey.max_dp)
	assert(s.removed[p] == [c] and s.graveyard[p].is_empty() and s.removed[1-p].is_empty())
	assert(s.graveyard[1-p].size() == 3 and s.pending_damage_prevention_triggers.is_empty())

func _all_at_resolution(p: int) -> void:
	var s := _state(p,P3.HAVOC)
	var c: CardData = s.hand[p][0]
	_place(s,p,"P3-X01",0)
	var hidden := _cover(s,1-p)
	var visible := _place(s,1-p,"M13-14",0)
	_declare(s,p,c,PrintDuel.player_choices(s,p,c,null))
	Ambush.reveal(s,hidden)
	visible.face_down = true
	_resolve(s)
	assert(hidden.current_dp == hidden.max_dp-12 and visible.current_dp == visible.max_dp)
	assert(visible in s.boards[1-p].attack_slots and visible.face_down and c in s.removed[p])

func _ordinary_magic(p: int) -> void:
	var s := _state(p,"G1-10")
	var c: CardData = s.hand[p][0]
	var enemy := _place(s,1-p,"M3-47",0)
	_place(s,1-p,"P3-X01",1)
	assert(not CardDatabase.get_card("M8-25").immune_to_opponent_effects)
	assert(enemy.immune_to_opponent_battle_spirit_effects() and enemy.allows_effect(1-p,c))
	# 火种只剩对玩家造成伤害，卡萨斯自身被压制后才能选它。
	assert(PrintDuel.player_choices(s,p,c,null).size() == 1)
	enemy.effects_suppressed_this_turn = true
	var choices := PrintDuel.player_choices(s,p,c,null)
	assert(choices.size() == 2)
	choices.erase(choices.keys()[0])
	_declare(s,p,c,choices)
	enemy.effects_suppressed_this_turn = false
	_resolve(s)
	assert(enemy.current_dp == enemy.max_dp and c in s.graveyard[p])

func _same_name_and_prevention(p: int) -> void:
	for id: String in P3.IDS:
		var s := _state(p,id)
		var c: CardData = s.hand[p][0]
		s.hand[p].append(c)
		_place(s,p,"P3-S07" if id == P3.KNIFE else "P3-X01",0)
		var guard := _place(s,1-p,"M1-45",0)
		assert(s.boards[1-p].prevents_special_damage(guard))
		_declare(s,p,c,PrintDuel.player_choices(s,p,c,null))
		assert(s.hand[p] == [c] and s.graveyard[p].is_empty() and s.removed[p].is_empty())
		_resolve(s)
		assert(s.hand[p] == [c])
		if id == P3.KNIFE:
			assert(guard.current_dp == guard.max_dp and s.graveyard[p] == [c] and s.removed[p].is_empty())
		else:
			assert(guard.current_dp == guard.max_dp-12 and s.removed[p] == [c] and s.graveyard[p].is_empty())

func _run() -> void:
	CardDatabase.initialize()
	for p in 2:
		_knife(p,"M3-47",Enums.Phase.TURN_START)
		_knife(p,"P3-X01",Enums.Phase.END)
		_references(p)
		_lost_target(p,true)
		_lost_target(p,false)
		_havoc(p)
		_all_at_resolution(p)
		_ordinary_magic(p)
		_same_name_and_prevention(p)
	print("PASS P3-S38/P3-X35 · 双向瞬间、盖放、攻击力、效果归属、抗性与全场伤害")
	quit()
