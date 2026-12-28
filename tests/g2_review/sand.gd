extends "res://tests/g2_review/basis.gd"

func _init() -> void:
	CardDatabase.initialize()
	_search()
	_armor()
	_deck()
	_nest()
	_limit()
	print("G2_SAND_OK")
	quit()

func _search() -> void:
	for mode: String in ["战魂","灵石","缺地","圣域","满区","封印","放弃","空库"]:
		var s := state()
		var bug := card("G2-81")
		var nest := card("G2-200")
		var board := s.boards[0]
		s.deck[0] = [card("G2-205"),nest] if mode != "空库" else []
		if mode == "圣域": assert(board.place_magic(card("G2-221"),0))
		if mode == "满区":
			for i in 3: assert(board.place_magic(card("G2-205"),i))
		if mode == "封印": s.used["g2_seal_iii_0"] = true
		s.mana_zone[0] = [EARTH,NEUTRAL,NEUTRAL]
		var options := {}
		if mode == "战魂":
			s.mana_zone[0].append(EARTH)
			s.hand[0] = [bug]
			assert(PrintDuel.deploy(s,0,bug,ATK,1,true))
			options = PrintDuel.entry_options(s,board.attack_slots[1])
		else:
			if mode == "缺地": s.mana_zone[0] = [FIRE]
			s.add_stone(0,bug)
			options = events(s)
		if mode == "缺地":
			assert(options.is_empty(),mode)
			continue
		assert(not labels(options,"不发动").is_empty(),mode)
		if mode == "放弃":
			pick(options,"不发动")
			assert(nest in s.deck[0] and not board.has_sanctuary())
			continue
		options = pick(options,"检视")
		if mode in ["圣域","封印","空库"]:
			assert(options.is_empty(),mode)
			continue
		assert(options.size() == 1)
		pick(options,"末地虫巢")
		assert(board.magic_slots[3 if mode == "满区" else 0] == nest and s.deck[0] == [card("G2-205")])
	print("G2-81 PASS 战魂与法力石进场、计入自身地石、放弃、圣域、第四张、空库和封印限制")

func _armor() -> void:
	for mode: String in ["完成","丢失","不足","锁墓","离场"]:
		var s := state()
		var u := unit(s,0,"G2-81")
		var a := card("G2-82")
		var b := card("G2-84")
		var c := card("G2-86")
		var ship := card("G2-83")
		s.graveyard[0] = [a,b,ship,b,c]
		if mode == "不足": s.graveyard[0].pop_back()
		if mode == "锁墓": unit(s,0,"G2-39",1)
		var choices := PrintDuel.activation_options(s,u)
		if mode in ["不足","锁墓"]:
			assert(choices.is_empty(),mode)
			continue
		assert(choices.size() == 4 and labels(choices,"巨颚").is_empty())
		for index in [4,1,5]:
			var key := labels(choices,"墓地%d" % index)[0]
			var action: Callable = choices[key]
			assert(not s.queue_chain_effect(0,u.card_data,"field",key,action,false,u))
			choices = EffectChain.additional_choices(action)
		assert(choices.size() == 1 and s.graveyard[0].size() == 5)
		assert(s.queue_chain_effect(0,u.card_data,"field",choices.keys()[0],choices.values()[0],false,u))
		if mode == "丢失": s.graveyard[0].erase(a)
		if mode == "离场": assert(s.leave_field(u,s.hand[0]))
		resolve_top(s)
		var expected: Array = [b,c,b] if mode == "丢失" else [b,a,c,b]
		assert(s.graveyard[0] == [ship] and s.deck[0] == expected,mode)
		var changed := mode == "完成"
		assert(u.current_ap == (8 if changed else 4) and u.current_dp == u.current_ap)
		assert(u.temporary_unpreventable == changed)
		assert(u.allows_effect(1,a) != changed and u.allows_effect(0,a))
		if mode != "离场":
			s.graveyard[0] = [a,b,c,c]
			assert(PrintDuel.activation_options(s,u).is_empty())
		end_turn(s)
		assert(u.current_ap == 4 and u.max_dp == 4 and u.allows_effect(1,a) and not u.temporary_unpreventable)
	print("G2-81 PASS 四张甲系战魂分次预选、同号区分、响应丢失、回底顺序、起动次数与回合还原")

func _deck() -> void:
	var bad: Array[String] = []
	DeckManager._validate_rule_line_constraints(["G2-200","G2-221"],[],bad)
	assert(bad.size() == 1 and "特定费用1以下" in bad[0])
	var good: Array[String] = []
	DeckManager._validate_rule_line_constraints(["G2-200","G2-173","G2-04"],[],good)
	assert(good.is_empty())
	var s := state()
	var nest := card("G2-200")
	s.hand[0] = [nest,nest]
	s.mana_zone[0] = [EARTH,EARTH]
	var choices := PrintDuel.player_choices(s,0,nest,null)
	assert(choices.size() == 3 and nest.is_sanctuary)
	pick(choices,"魔法区 2")
	assert(s.boards[0].magic_slots[1] == nest and s.hand[0].size() == 1)
	assert(PrintDuel.player_choices(s,0,nest,null).is_empty())
	print("G2-200 PASS 构筑按有色费用、手牌地二可选三槽、圣域禁止重复")

func _options(s: GameState) -> Dictionary:
	return CardEffectRuntime.magic_activation_options(s,0,0,card("G2-200"))

func _nest() -> void:
	for mode: String in ["通常","缺石","敌战魂","敌魔法","敌法力石","换石","目标占位"]:
		var s := state()
		var nest := card("G2-200")
		var sand := card("G2-84")
		assert(s.boards[0].place_magic(nest,0))
		for id: String in ["G2-84","G2-83","G2-92"]: s.add_stone(0,card(id))
		if mode in ["通常","换石","目标占位"]: s.add_stone(0,card("G2-87"))
		if mode == "敌战魂": unit(s,1,"G2-15")
		if mode == "敌魔法": assert(s.boards[1].place_magic(card("G2-172"),0))
		if mode == "敌法力石": s.add_stone(1,card("G2-15"))
		var choices := _options(s)
		if mode in ["缺石","敌法力石"]:
			assert(choices.is_empty(),mode)
			continue
		assert(choices.size() == 6 and labels(choices,"蠊兵").size() == 6,mode)
		var title := labels(choices,"防守区3")[0]
		assert(s.queue_chain_effect(0,nest,"magic",title,choices[title]))
		var amount: int = s.mana_count(0)
		if mode == "换石":
			s.take_stone(0,0)
			s.add_stone(0,sand)
		if mode == "目标占位": unit(s,0,"G2-04",2,DEF)
		s.deck[0] = [card("G2-60")]
		resolve_top(s)
		var moved := mode not in ["换石","目标占位"]
		assert(s.mana_count(0) == amount and (sand not in s.stones[0]) == moved)
		assert((card("G2-60") in s.stones[0]) == moved)
		if moved: assert(s.boards[0].defense_slots[2].card_data == sand and s.pending_leave_triggers.is_empty())
		assert(not s.has_summoned_spirit_this_turn and not s.has_placed_mana_this_turn)
	print("G2-200 PASS 地2无2、六费敌方战魂或魔法豁免、原四费门槛、特征过滤、同号石替换和补石")

func _limit() -> void:
	var s := state()
	var nest := card("G2-200")
	assert(s.boards[0].place_magic(nest,0))
	unit(s,1,"G2-15")
	s.add_stone(0,card("G2-84"))
	for i in 6: s.deck[0].append(card("G2-84"))
	for i in 5:
		assert(_options(s).size() == 6-i)
		first(_options(s))
	assert(_options(s).is_empty())
	s.boards[0].remove_magic(0)
	assert(s.boards[0].place_magic(nest,0))
	assert(_options(s).size() == 1)
	print("G2-200 PASS 第五次后封锁，离场后同槽同号重新计次")
