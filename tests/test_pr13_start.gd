extends "res://tools/audit_priority_rules.gd"

func run() -> void:
	CardDatabase.initialize()
	for p in 2:
		var s := state(1-p)
		s.deck[p].clear()
		assert(s.boards[p].add_magic(c("M5-80")))
		s.start_turn()
		check(p,"泡沫悲歌 · 对方回合开始",s.is_game_over and s.winner_id == p and s.current_phase == Enums.Phase.TURN_START and s.hand[1-p].is_empty(),s.winner_id)
		mountain(p,true)
		mountain(p,false)
	print("回合开始与积石 ",checked," 差异 ",failed)
	quit(0 if checked == 10 and not failed else 1)

func mountain(p: int,match_at_six: bool) -> void:
	var s := state(p)
	while not s.stones[p].is_empty(): s.take_stone(p,0)
	for i in 7: s.add_stone(p,c("M1-45"))
	var first := s.stone_id(p,0)
	var chosen := s.stone_id(p,1)
	s.hand[p] = [c("M12-66")]
	var cards := [c("M1-04"),c("M1-03"),c("M1-04"),c("M1-03"),c("M1-04"),c("M1-66" if match_at_six else "M1-03"),c("M1-66")]
	s.deck[p].assign(cards)
	var options := Responses.options(s,p,true).get(c("M12-66"),{}) as Dictionary
	assert(options.size() == 7)
	assert(s.queue_chain_effect(p,c("M12-66"),"hand",options.keys()[1],options.values()[1],false))
	assert(not s.pass_response_priority(s.response_player))
	assert(s.pass_response_priority(s.response_player))
	var link := s.pop_chain_effect()
	options = PrintDuel.resolve(link.effect)
	for i in 10:
		if options.is_empty(): break
		options = PrintDuel.resolve(options.values().back())
	assert(options.is_empty())
	s.complete_chain_card()
	var rest := cards.slice(0,5 if match_at_six else 6)
	rest.reverse()
	rest.push_front(cards[6])
	check(p,"按序列回收第二张石",s.stone_index(p,first) == 0 and s.stone_index(p,chosen) == -1 and s.hand[p] == [c("M1-45")],s.hand[p].size())
	check(p,"顶六边界、无目标和逆序回底",s.deck[p] == rest and s.stones[p].count(c("M1-66")) == int(match_at_six),s.deck[p].size())
