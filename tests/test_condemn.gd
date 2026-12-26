extends SceneTree

const Responses := preload("res://core/PrintResponse.gd")
const COUNTERS := ["G1-55","S8-110","S9-105","S11-D16","ST-52","SA-97"]

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	CardDatabase.initialize()
	for id: String in COUNTERS + ["G1-56","ST-48"]:
		_four_links(id)
	_same_card()
	_counter_of_counter()
	_illegal_targets()
	_protection()
	print("PASS 谴责、神之寓言，指定连锁项、同名副本、失去目标、连续反制、彩虹庇护与 AI")
	quit()

func _card(id: String) -> CardData:
	var c := CardDatabase.get_card(id)
	assert(c,id)
	return c

func _state() -> GameState:
	var s := GameState.new()
	s.current_turn = 7
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	s.mana_zone = [[3,3,4,4,0,0],[4,4,4,0]]
	s.deck[0] = [_card("M1-07"),_card("M1-03")]
	s.boards[1].deploy_formation(_card("M1-144"))
	assert(s.boards[0].place_magic(_card("M1-140"),0))
	return s

func _queue(s: GameState, p: int, c: CardData, match_text: String = "") -> void:
	var responding := s.response_player >= 0
	var choices: Dictionary = Responses.options(s,p).get(c,{}) if responding else PrintDuel.player_choices(s,p,c,null)
	for label: String in choices:
		if match_text.is_empty() or match_text in label:
			assert(s.queue_chain_effect(p,c,"hand",label,choices[label],responding))
			return
	assert(false,"%s 无合法选项 %s %s" % [c.id,match_text,choices.keys()])

func _resolve(s: GameState) -> Array[int]:
	assert(not s.pass_response_priority(s.response_player))
	assert(s.pass_response_priority(s.response_player))
	var successful: Array[int] = []
	while not s.effect_chain.items.is_empty():
		var link := s.pop_chain_effect()
		var choices := PrintDuel.resolve(link.effect)
		while not choices.is_empty(): choices = PrintDuel.resolve(choices.values()[0])
		if s.complete_chain_card(): successful.append(link.chain_index)
	s.finish_chain_resolution()
	return successful

func _four_links(id: String) -> void:
	var s := _state()
	var quake := _card("M1-122")
	var spell := _card(id)
	var a := _card("M1-01")
	var b := _card("M1-04")
	s.hand = [[quake,a],[spell,b]]
	_queue(s,0,quake)
	_queue(s,1,b)
	_queue(s,0,a)
	assert(s.effect_chain.items.size() == 3 and Responses.options(s,1)[spell].size() == 1)
	assert(BattleAI.choose_response(s,1,0).is_empty())
	for level in [1,2]: assert(BattleAI.choose_response(s,1,level).card == spell)
	_queue(s,1,spell,"连锁 1")
	s.mana_zone[1].clear()
	assert(_resolve(s) == [4,3,2],id)
	assert(s.hand[0].is_empty() and s.deck[0].size() == 2)
	assert(s.boards[0].magic_slots[0] == _card("M1-140"))
	assert(s.boards[1].formation_slot == _card("M1-144"))
	assert(s.boards[0].defense_slots[0].card_data == a and s.boards[1].defense_slots[0].card_data == b)
	assert(s.graveyard[1] == [spell])
	if id in COUNTERS:
		assert(s.graveyard[0] == [quake] and s.removed[0].is_empty())
	else:
		assert(s.removed[0] == [quake] and s.graveyard[0].is_empty())

func _same_card() -> void:
	# 两份同名魔法在不同连锁位。两个反制都指定第一份，后结算者不得改指第二份。
	var s := _state()
	var magic := _card("M8-79")
	s.mana_zone[0].append(Enums.Element.WIND)
	var counter := _card("G1-55")
	s.hand = [[magic,magic],[counter,counter]]
	_queue(s,0,magic,"区 2")
	_queue(s,1,counter,"连锁 1")
	_queue(s,0,magic,"区 3")
	var choices: Dictionary = Responses.options(s,1)[counter]
	assert(choices.size() == 3)
	_queue(s,1,counter,"连锁 1")
	assert(_resolve(s) == [4,3])
	assert(s.boards[0].magic_slots == [_card("M1-140"),null,magic])
	assert(s.graveyard[0] == [magic] and s.graveyard[1] == [counter,counter])

func _counter_of_counter() -> void:
	var s := _state()
	var quake := _card("M1-122")
	var counter := _card("G1-55")
	s.hand = [[quake,counter],[counter]]
	_queue(s,0,quake)
	assert(not s.pass_response_priority(1))
	assert(BattleAI.choose_response(s,0,2).is_empty(),"AI 不应主动破坏自己的魔法")
	_queue(s,0,counter,"连锁 1")
	_queue(s,1,counter,"连锁 2")
	assert(_resolve(s) == [3,1])
	assert(s.hand[0] == [_card("M1-07")] and s.boards[1].formation_slot == null)
	assert(s.graveyard[0].count(counter) == 1 and s.graveyard[0].count(quake) == 1)

func _illegal_targets() -> void:
	var s := _state()
	var counter := _card("G1-55")
	var magic := _card("M1-140")
	s.hand = [[magic],[counter]]
	assert(s.queue_chain_effect(0,magic,"magic","在场魔法起动",s.draw_card.bind(0)))
	assert(not Responses.options(s,1).has(counter))
	s.finish_chain_resolution()
	assert(s.queue_chain_effect(0,magic,"hand_stone","作为法力石",s.draw_card.bind(0)))
	assert(not Responses.options(s,1).has(counter))
	s.finish_chain_resolution()
	s.hand[0] = [_card("M1-122")]
	s.mana_zone[1] = [4,0,0,0]
	_queue(s,0,_card("M1-122"))
	assert(not Responses.options(s,1).has(counter))
	s.finish_chain_resolution()

func _protection() -> void:
	var s := _state()
	var counter := _card("G1-55")
	var quake := _card("M1-122")
	s.hand = [[quake],[counter]]
	assert(s.boards[0].place_magic(_card("G2-194"),1))
	_queue(s,0,quake)
	assert(not Responses.options(s,1).has(counter))
	s.finish_chain_resolution()
