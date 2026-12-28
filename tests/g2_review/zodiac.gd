extends "res://tests/g2_review/basis.gd"

func _init() -> void:
	CardDatabase.initialize()
	_owl()
	_twelve()
	_aura()
	_judgement()
	print("G2_ZODIAC_OK")
	quit()

func _scene() -> GameState:
	var s := state()
	s.extra_deck[0] = [card("G2-40"),card("G2-39")]
	s.mana_zone[0] = [WATER,WATER,WIND,EARTH,LIGHT]
	s.hand[0] = [card("G2-41")]
	s.graveyard[0] = [card("G2-42")]
	s.removed[0] = [card("G2-43")]
	return s

func _actions(s: GameState) -> Dictionary:
	return PrintDuel.zone_activation_options(s,0,card("G2-40"),"extra")

func _owl() -> void:
	for mode: String in ["三区","十五伤","十四伤","六费","五费","水一","少一石","同名","无雅典娜","封印","唯一","满区","腾两格","腾一格","移走一张","重复名另有一份"]:
		var s := _scene()
		if mode in ["十五伤","十四伤","六费","五费","水一"]: s.mana_zone[0] = [WATER,WATER]
		match mode:
			"十五伤": s.player_hp[0] = 15
			"十四伤": s.player_hp[0] = 16
			"六费": unit(s,1,"G2-60")
			"五费": unit(s,1,"G2-41")
			"水一":
				s.player_hp[0] = 10
				s.mana_zone[0] = [WATER,FIRE,FIRE,FIRE,FIRE]
			"少一石": s.mana_zone[0].pop_back()
			"同名": s.removed[0] = [card("M3-118")]
			"无雅典娜": s.extra_deck[0].pop_back()
			"封印": s.used["g2_seal_iii_0"] = true
			"唯一": unit(s,0,"G2-39")
			"重复名另有一份": s.graveyard[0].append(card("M3-118"))
			"满区","腾两格","腾一格":
				for i in 3:
					unit(s,0,"G2-43" if i == 0 and mode != "满区" else "G2-04",i)
					unit(s,0,"G2-42" if i == 1 and mode == "腾两格" else "G2-04",i,DEF)
		var options := _actions(s)
		if mode in ["十四伤","五费","水一","少一石","同名","无雅典娜","封印","唯一","满区","腾一格"]:
			assert(options.is_empty(),mode)
			continue
		if mode == "腾两格":
			assert(labels(options,"墓地").is_empty() and labels(options,"移出区").is_empty())
		var next := pick(options,"手牌")
		assert(labels(next,"陶尔").is_empty())
		next = pick(next,"防2" if mode == "腾两格" else "墓地")
		next = pick(next,"攻1" if mode == "腾两格" else "移出区")
		assert(next.size() == (2 if mode == "腾两格" else 6),mode)
		next = pick(next,"防守区2")
		assert(labels(next,"防守区2").is_empty() and s.extra_deck[0].size() == 2)
		assert(s.hand[0] == [card("G2-41")] and s.deck[0].is_empty())
		if mode == "移走一张": s.removed[0].clear()
		next = pick(next,"攻击区1")
		if mode == "移走一张":
			assert(next.is_empty() and s.extra_deck[0].size() == 2 and s.hand[0].size() == 1)
			continue
		assert(s.boards[0].defense_slots[1].card_data.id == "G2-40")
		assert(s.boards[0].attack_slots[0].card_data.id == "G2-39")
		assert(s.extra_deck[0].is_empty() and not s.spirit_used(0))
		assert(s.deck[0] == [card("G2-41"),card("G2-42"),card("G2-43")])
		assert(s.graveyard[0].is_empty() == (mode not in ["腾两格","重复名另有一份"]))
		next = pick(next,"检视")
		next = pick(next,"阿斯托利亚")
		pick(next,"结束选择")
		assert(s.hand[0] == [card("G2-43")] and s.deck[0].size() == 2)
	print("G2-40 PASS 四个牌区、三名不同、15伤和六费减免及边界、水二、额外锁、满区限制及两格腾位")

func _twelve() -> void:
	for mode: String in ["五张","无候选","二张"]:
		var s := _scene()
		for i in 12: s.deck[0].append(card("G2-04"))
		if mode != "无候选":
			for i in 6: s.deck[0][i*2] = card("G2-44")
		var next := _actions(s)
		for name: String in ["墓地","手牌","移出区","防守区1","攻击区3","检视"]:
			next = pick(next,name)
		assert(labels(next,"珀尔塞福涅").is_empty() and labels(next,"结束").is_empty())
		if mode == "无候选":
			assert(s.deck[0].size() == 15 and next.is_empty())
			continue
		assert(labels(next,"奇伦").size() == 6)
		var count := 5 if mode == "五张" else 2
		for i in count: next = pick(next,"奇伦")
		if count == 2: next = pick(next,"结束选择")
		assert(next.is_empty() and s.hand[0].size() == count)
		assert(s.hand[0].count(card("G2-44")) == count and s.deck[0].size() == 15-count)
		assert(card("G2-41") in s.deck[0] and card("G2-42") in s.deck[0])
	print("G2-40 PASS 两张同进后检视顶十二，最多五张，可提前停，候选零不误入手，不触及第十三张")

func _aura() -> void:
	var s := state()
	var goddess := unit(s,0,"G2-39")
	var outsider := unit(s,0,"G2-04",1)
	assert(goddess.allows_effect(1,card("G2-04")))
	var knight := unit(s,0,"G2-41",2)
	var vessel := unit(s,0,"G2-50",0,DEF)
	assert(Groups.attach(s,vessel,card("G2-136")))
	var rider := Groups.passenger(vessel,0)
	s.refresh_print_effects()
	assert(goddess.immune_to_card_effects())
	assert(not goddess.allows_effect(0,card("G2-183")) and not goddess.allows_effect(1,card("G2-05")))
	assert(outsider.current_ap == 2 and outsider.max_dp == 2)
	assert(knight.current_ap == 8 and knight.max_dp == 6 and rider.current_ap == 8 and rider.max_dp == 7)
	for member: UnitInstance in [knight,rider]:
		assert(not member.allows_effect(0,card("G2-04")))
		assert(member.allows_effect(0,card("G2-60")) and member.allows_effect(0,card("G2-172")))
		assert(member.allows_effect(1,card("G2-04")))
	assert(not DamageResolver.deal(s,knight,1))
	s.graveyard[0] = [card("G2-43"),card("G2-04")]
	assert(not s.move_card_to_removed(0,card("G2-04"),"graveyard"))
	assert(s.move_card_to_removed(0,card("G2-43"),"graveyard"))
	assert(s.leave_field(goddess,s.graveyard[0],null,false,true,1))
	assert(knight.current_ap == 5 and knight.max_dp == 3 and knight.current_dp == 2)
	assert(knight.allows_effect(0,card("G2-04")))
	assert(not s.move_card_to_removed(0,card("G2-04"),"graveyard"))
	s.graveyard[0].erase(goddess.card_data)
	assert(s.move_card_to_removed(0,card("G2-04"),"graveyard"))
	print("G2-39 PASS 英灵在场免疫、卫士和乘员加值、己方非水与双色、叠加撤销保留伤害、场上与墓地规则")

func _judgement() -> void:
	for mode: String in ["通常","来源离场","无手牌","替换手牌","免疫对方","己方免疫","防御改变","响应移走","桉杏"]:
		var s := state()
		var goddess := unit(s,0,"G2-39")
		var heavy := unit(s,1,"G2-93" if mode == "桉杏" else "G2-113")
		unit(s,1,"G2-133",1)
		unit(s,1,"G2-106",2)
		unit(s,1,"G2-132",0,DEF)
		if mode == "桉杏":
			unit(s,1,"G2-77",1,DEF)
			s.removed[1] = [card("G2-76")]
			s.refresh_print_effects()
		assert(heavy.max_dp == 8)
		assert(not DamageResolver.deal(s,heavy,1))
		if mode == "免疫对方": heavy.temporary_opponent_immunity = true
		if mode == "己方免疫": heavy.temporary_own_immunity = true
		s.hand[0] = [card("G2-41"),card("G2-04"),card("G2-45")]
		if mode == "无手牌": s.hand[0] = [card("G2-04")]
		var choices := PrintDuel.activation_options(s,goddess)
		if mode in ["无手牌","己方免疫"]:
			assert(choices.is_empty(),mode)
			continue
		assert(choices.size() == 1 and labels(choices,"敌方攻1").size() == 1,mode)
		activate(s,goddess,"敌方攻1")
		assert(s.hand[0].size() == 3)
		if mode == "响应移走": assert(s.leave_field(heavy,s.graveyard[1]))
		if mode == "防御改变": PrintDuel._m1_apply_temp_stats(s,heavy,0,-1)
		if mode == "来源离场": assert(s.leave_field(goddess,s.graveyard[0]))
		if mode == "替换手牌": s.hand[0] = [card("G2-04")]
		var discard := resolve_top(s)
		if mode == "替换手牌":
			assert(discard.is_empty() and heavy in s.boards[1].face_up_units())
			continue
		assert(discard.size() == 2 and labels(discard,"火云").is_empty())
		pick(discard,"陶尔")
		s.finish_chain_resolution()
		assert(card("G2-41") in s.graveyard[0] and s.hand[0].size() == 2)
		assert((heavy in s.boards[1].face_up_units()) == (mode == "防御改变"),mode)
		if mode == "桉杏": assert(events(s).is_empty() and s.removed[1] == [card("G2-76")])
		assert(PrintDuel.activation_options(s,goddess).is_empty())
	print("G2-39 PASS 原费用及完整防御八的双门槛、先选对象后结算舍弃、835归属、来源离场和失去对象")
