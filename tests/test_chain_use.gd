extends SceneTree

const Responses := preload("res://core/PrintResponse.gd")
const Shift := preload("res://core/PrintShift.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	CardDatabase.initialize()
	_check_reveal()
	_check_stone()
	_check_copies()
	_check_discard_cost()
	_check_interruption()
	_check_rule_shift()
	_check_spell()
	_check_dream()
	print("PASS in-use copies, reveal, deployment failure, nested spell and successful use events")
	quit()

func _card(id: String) -> CardData:
	var card := CardDatabase.get_card(id)
	assert(card != null,id)
	return card

func _state() -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.current_turn = 3
	s.mana_zone = [[0,0,0,0],[5,5,5,5]]
	s.current_phase = Enums.Phase.ACTION
	assert(s.begin_priority_window(0))
	return s

func _unit(s: GameState,p: int,id: String,slot: int = 0) -> UnitInstance:
	var u := UnitInstance.new(_card(id),p,slot,ATK)
	assert(s.boards[p].place_unit(u,ATK,slot))
	return u

func _play(s: GameState,p: int,card: CardData,label: String) -> void:
	var choices: Dictionary = Responses.options(s,p)[card]
	assert(choices.has(label),label)
	assert(s.queue_chain_effect(p,card,"hand",label,choices[label],true))

func _pass_both(s: GameState) -> void:
	assert(not s.pass_response_priority(s.response_player))
	assert(s.pass_response_priority(s.response_player))

func _check_reveal() -> void:
	var lion := _card("M1-01")
	for count in [1,2]:
		var s := _state()
		var turtle := _unit(s,0,"M1-17")
		for i in count: s.hand[0].append(lion)
		assert(not s.queue_chain_effect(0,lion,"hand","无效宣言",Callable()))
		assert(s.hand[0].size() == count and s.has_priority(0))
		_play(s,0,lion,"防守区 1")
		assert(s.hand[0].size() == count-1 and s.graveyard[0].is_empty())
		assert(not s.pass_response_priority(1))
		var reveal := PrintDuel.activation_options(s,turtle)
		if count == 1:
			assert(reveal.is_empty() and Responses.activated_effect_options(s,0).is_empty())
			assert(not s.discard_card(0,lion))
			assert(not s.queue_chain_effect(0,lion,"hand","不存在的第二张",s.draw_card.bind(0)))
			assert(s.pass_response_priority(0))
		else:
			assert(not reveal.is_empty(),"另一张同名的武侠仍能展示")
			assert(not Responses.options(s,0).has(lion),"同名副本不能重复使用普通战魂名额")
			assert(not s.queue_chain_effect(0,lion,"hand","再次部署",s.draw_card.bind(0)))
			var label: String = reveal.keys()[0]
			assert(s.queue_chain_effect(0,turtle.card_data,"field",label,reveal[label],true,turtle))
			_pass_both(s)
			var follow := PrintDuel.resolve(s.pop_chain_effect().effect)
			assert(follow.size() == 1 and lion.card_name in follow.keys()[0])
			PrintDuel.resolve(follow.values()[0])
		PrintDuel.resolve(s.pop_chain_effect().effect)
		s.finish_chain_resolution()
		assert(s.hand[0].size() == count-1 and s.boards[0].defense_slots[0].card_data == lion)
		assert(s.player_hp[1] == (30 if count == 1 else 27))

func _check_stone() -> void:
	for card: CardData in [_card("M1-01"),_card("M13-55")]:
		var s := GameState.new()
		s.print_mode = true
		s.current_phase = Enums.Phase.ACTION
		s.hand[0] = [card]
		s.mana_zone[0] = [5,5,5]
		s.graveyard[0] = [_card("M1-96")]
		var turtle := _unit(s,0,"M1-17")
		var place := s.mana_placement(0,card)
		assert(place.is_valid() and s.hand[0] == [card])
		assert(s.queue_chain_effect(0,card,"hand_stone","手牌充能",place))
		assert(s.hand[0].is_empty() and s.stones[0].is_empty())
		assert(not s.pass_response_priority(1))
		assert(PrintDuel.activation_options(s,turtle).is_empty() and not s.discard_card(0,card))
		assert(s.pass_response_priority(0))
		PrintDuel.resolve(s.pop_chain_effect().effect)
		assert(s.stones[0] == [card] and PrintDuel.complete_link_options(s).is_empty())
		s.finish_chain_resolution()
		assert(s.graveyard[0] == [_card("M1-96")] and not s.spirit_used(0))

func _check_copies() -> void:
	var flash := _card("M1-04")
	for same_slot in [false,true]:
		var s := _state()
		s.hand[0] = [flash,flash]
		_play(s,0,flash,"防守区 1")
		assert(not s.pass_response_priority(1))
		_play(s,0,flash,"防守区 1" if same_slot else "防守区 2")
		assert(s.hand[0].is_empty() and s.effect_chain.items.size() == 2)
		_pass_both(s)
		for i in 2:
			PrintDuel.resolve(s.pop_chain_effect().effect)
			assert(PrintDuel.complete_link_options(s).is_empty())
		s.finish_chain_resolution()
		assert(s.boards[0].get_guard_units().size() == (1 if same_slot else 2))
		assert(s.graveyard[0].count(flash) == int(same_slot) and not s.spirit_used(0))
		assert(s.hand[0].is_empty())
	var both := _state()
	for player in 2:
		both.mana_zone[player] = [0,0,0]
		both.hand[player] = [flash]
		_play(both,player,flash,"防守区 1")
	_pass_both(both)
	for player: int in [1,0]:
		PrintDuel.resolve(both.pop_chain_effect().effect)
		assert(both.boards[player].defense_slots[0].card_data == flash)
		assert(both.hand[player].is_empty() and both.graveyard[player].is_empty())
	both.finish_chain_resolution()

func _check_discard_cost() -> void:
	var s := _state()
	var unit := _unit(s,0,"M8-51")
	var flash := _card("M1-04")
	s.hand[0] = [flash]
	s.deck[0] = [_card("M1-01")]
	_play(s,0,flash,"防守区 1")
	assert(not s.pass_response_priority(1))
	assert(CardEffectRuntime.activation_options(s,unit).is_empty(),"使用中的牌不能用于舍弃")
	s.hand[0].append(unit.card_data)
	var choices := CardEffectRuntime.activation_options(s,unit)
	assert(not choices.is_empty(),"场上战魂的同名手牌可以支付舍弃费用")
	assert(s.queue_chain_effect(0,unit.card_data,"field",choices.keys()[0],choices.values()[0],true,unit))
	_pass_both(s)
	PrintDuel.resolve(s.pop_chain_effect().effect)
	assert(s.graveyard[0] == [unit.card_data] and s.hand[0] == [_card("M1-01")])
	PrintDuel.resolve(s.pop_chain_effect().effect)
	s.finish_chain_resolution()
	assert(s.boards[0].defense_slots[0].card_data == flash)

func _check_interruption() -> void:
	var s := _state()
	var flash := _card("M1-04")
	s.hand[0] = [flash,flash]
	_play(s,0,flash,"防守区 1")
	assert(not s.pass_response_priority(1))
	_play(s,0,flash,"防守区 2")
	_pass_both(s)
	s.pop_chain_effect()
	s.trigger_loss(1,"回归测试")
	s.finish_chain_resolution()
	s.finish_chain_resolution()
	assert(s.graveyard[0] == [flash,flash] and s.hand[0].is_empty() and not s.effect_chain.is_open)

func _check_rule_shift() -> void:
	var s := GameState.new()
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	var day := _card("M8-69")
	var night := _card("M8-72")
	s.hand[0] = [night]
	s.mana_zone[0] = [0,1]
	assert(s.boards[0].place_magic(day,0))
	var choices := Shift.choices(s,0,night)
	assert(choices.size() == 1)
	var plays := PrintDuel.player_choices(s,0,night,null)
	assert(plays.size() == 1 and not plays.has(choices.keys()[0]))
	PrintDuel.resolve(choices.values()[0])
	assert(s.hand[0] == [day] and s.boards[0].magic_slots[0] == night and s.used.has("shift"))
	assert(s.effect_chain.items.is_empty() and s.has_priority(0) and s.graveyard[0].is_empty())

func _check_spell() -> void:
	var s := _state()
	var spell := _card("M1-118")
	var target := _unit(s,1,"M1-04")
	s.hand[0] = [spell,spell]
	s.mana_zone[0] = [0,0,2,2]
	var choices: Dictionary = Responses.options(s,0)[spell]
	# 303.2.b、826.3。先指定战魂，再指定玩家，最后才把一份手牌送入连锁。
	var stage: Callable = choices.values()[0]
	assert(EffectChain.awaiting_targets(stage))
	assert(not s.queue_chain_effect(0,spell,"hand",choices.keys()[0],stage,true))
	var follow := EffectChain.additional_choices(stage)
	assert(follow.size() == 2 and s.hand[0] == [spell,spell] and s.effect_chain.items.is_empty())
	assert(s.queue_chain_effect(0,spell,"hand",follow.keys()[0],follow.values()[0],true))
	assert(s.hand[0]==[spell] and s.hand[1].is_empty() and s.player_hp[1]==30)
	_pass_both(s)
	assert(PrintDuel.resolve(s.pop_chain_effect().effect).is_empty())
	s.finish_chain_resolution()
	assert(s.graveyard[0] == [spell] and s.hand[0] == [spell])
	assert(s.hand[1] == [target.card_data] and s.player_hp[1] == 27)

func _check_dream() -> void:
	var dream := _card("M13-55")
	var knight := _card("M1-96")
	for blocked in [false,true]:
		var s := _state()
		s.graveyard = [[knight],[knight]]
		s.mana_zone[0] = [5,5,5]
		s.hand[1] = [dream]
		assert(not s.pass_response_priority(0))
		_play(s,1,dream,"攻击区 1")
		if blocked: _unit(s,1,"M1-04")
		_pass_both(s)
		var entry := PrintDuel.resolve(s.pop_chain_effect().effect)
		assert(entry.is_empty(),"进场菜单不得重复生成使用成功事件")
		var choices := PrintDuel.complete_link_options(s)
		assert(PrintDuel.complete_link_options(s).is_empty())
		if blocked:
			assert(choices.is_empty() and s.graveyard[1] == [knight,dream] and not s.spirit_used(1))
		else:
			assert(not choices.is_empty())
			PrintDuel.resolve(choices.values()[0])
			assert(s.graveyard[1].is_empty() and s.boards[1].has_unit_named(knight.card_name))
		assert(s.graveyard[0] == [knight] and s.hand[1].is_empty())
		s.finish_chain_resolution()
