extends "res://tests/g2_review/basis.gd"

const Enchants := preload("res://core/M23Enchants.gd")
const Fantasy := preload("res://core/FantasyDamage.gd")
const Ward := preload("res://core/G2Immunity.gd")

func _init() -> void:
	CardDatabase.initialize()
	_spear()
	_ward()
	_crossbow()
	_pulse()
	_frost()
	print("G2_ENCHANTS_OK")
	quit()

func _cast(s: GameState, c: CardData, u: UnitInstance) -> void:
	s.hand[0].append(c)
	s.mana_zone[0] = [WATER,WATER,WATER,FIRE,FIRE,EARTH,WIND]
	var options := PrintDuel.player_choices(s,0,c,u)
	assert(options.size() == 1,c.id)
	assert(s.queue_chain_effect(0,c,"hand",options.keys()[0],options.values()[0]))
	resolve_top(s)
	assert(c not in s.hand[0] and c not in s.graveyard[0] and c not in s.boards[0].magic_slots)
	assert(Magic.has_named(s,0,c.card_name))

func _spear() -> void:
	for mode: String in ["通常","水缺","火缺","三石","无徽","封印","墓禁","移出禁","换墓","换宿主","重名","连锁中","双色","乘员"]:
		var s := state()
		var c := card("G2-172")
		var u := unit(s,0,"G2-46",1,DEF)
		var boat := unit(s,0,"G2-50")
		unit(s,0,"G2-04",1)
		unit(s,1,"G2-07")
		s.extra_deck[0] = [c]
		s.mana_zone[0] = [FIRE,WATER,DARK,EARTH]
		var water := card("G2-172" if mode == "双色" else "G2-183")
		var fire := card("G2-168")
		s.graveyard[0] = [water,card("G2-185"),fire]
		match mode:
			"水缺": s.graveyard[0].erase(water)
			"火缺": s.graveyard[0].erase(fire)
			"三石": s.mana_zone[0].pop_back()
			"无徽": s.mana_zone[0][3] = -1
			"封印": s.used["g2_seal_iii_0"] = true
			"墓禁": s.graveyard[0].append(card("G2-39"))
			"移出禁": unit(s,0,"M9-28",2)
			"重名": Enchants.attach(s,0,c,u)
			"乘员":
				assert(Groups.attach(s,boat,u.card_data,u))
				u = Groups.passenger(boat,0)
			"连锁中":
				assert(s.begin_priority_window(0))
				assert(not RESPONSE.activated_effect_options(s,0).is_empty())
		var options := PrintDuel.zone_activation_options(s,0,c,"extra")
		if mode in ["水缺","火缺","三石","无徽","封印","墓禁","移出禁","重名"]:
			assert(options.is_empty(),mode)
			continue
		assert(options.size() == 1 and labels(options,"睿穹").size() == 1,mode)
		assert(EffectChain.is_immediate_rule(options.values()[0]))
		var first_step := EffectChain.additional_choices(options.values()[0])
		assert(first_step.size() == 1 and labels(first_step,"水属性玄兵").size() == 1)
		var second := first(first_step)
		assert(second.size() == 1 and labels(second,"火属性玄兵").size() == 1)
		assert(s.removed[0].is_empty() and s.graveyard[0].size() == 3 and c in s.extra_deck[0])
		if mode == "换墓": s.graveyard[0].remove_at(1)
		if mode == "换宿主": assert(s.leave_field(u,s.hand[0]))
		first(second)
		if mode.begins_with("换"):
			assert(s.removed[0].is_empty() and s.extra_deck[0] == [c])
			continue
		assert(s.graveyard[0] == [card("G2-185")] and s.removed[0] == [water,fire])
		assert(s.extra_deck[0].is_empty() and s.mana_count(0) == 4 and s.effect_chain.items.is_empty())
		if mode == "连锁中": assert(s.response_player == 0)
		assert(u.current_ap == 8 and u.max_dp == 11 and u.strikes_first() and u.has_advance_keyword(),mode)
		if mode == "乘员":
			assert(boat.current_ap == 13 and boat.max_dp == 13 and boat.strikes_first())
			assert(not boat.allows_effect(1,card("G2-05")))
		else: assert(boat.current_ap == 7)
		s.refresh_print_effects()
		assert(u.current_ap == 8 and u.max_dp == 11 and u.g2_dragon_ward)
		assert(not DamageResolver.deal(s,u,2))
		assert(Magic.destroy(s,0,Magic.entries(s,0,false)[0]))
		s.refresh_print_effects()
		assert(u.current_ap == 2 and u.current_dp == 3 and u.max_dp == 5 and not u.g2_dragon_ward)
	print("G2-172 PASS 无四、双色不可重复用同张、墓地两类限制、末选前无移动、换墓、宿主、乘员、战斗修正及解除")

func _ward() -> void:
	var s := state()
	var u := unit(s,0,"G2-46")
	Enchants.attach(s,0,card("G2-172"),u)
	for player in 2:
		for id: String in ["G2-05","G2-08","G2-182","G2-166"]:
			assert(not u.allows_effect(player,card(id)),id)
			assert(u.allows_effect(player,card(id),true))
			assert(u.allows_effect(player,card(id),false,"keyword"))
		for id: String in ["G2-04","G2-105","G2-03","G2-190","G2-235"]:
			assert(u.allows_effect(player,card(id)),id)
	var x := card("G2-235")
	s.mana_zone[0] = [DARK,DARK,FIRE,WIND,EARTH,EARTH]
	s.hand[0] = [x]
	# 只断言入链信息与 818.2 费用参照，不代替黑灵咒独立结算测试。
	var action := EffectChain.with_x(4,preload("res://core/G2Targets.gd").no)
	assert(s.queue_chain_effect(0,x,"hand","X=4",action))
	assert(not s.pass_response_priority(1) and s.pass_response_priority(0))
	var link := s.pop_chain_effect()
	assert(link.total_cost == 6 and s.effect_chain.current_x == 4 and s.effect_chain.current_total == 6)
	assert(Ward.reference_total(s,0,x) == 2 and u.allows_effect(0,x))
	u.temporary_immunity_cost = 6
	assert(not u.allows_effect(0,x) and u.allows_effect(0,card("G2-106")))
	s.finish_chain_resolution()
	assert(s.effect_chain.current_total == -1 and s.effect_chain.current_x == -1)
	print("G2-172/105 PASS 双方三费至六费闭区间，排除特殊能力、载具、灵石，X=4入链总费六，外部参照二")

func _crossbow() -> void:
	for mode: String in ["双击","龙骨枪","刚解除","非龙人","对手回合","法术失效","全免疫"]:
		var s := state()
		var c := card("G2-183")
		var id := "G2-04" if mode == "非龙人" else ("G2-131" if mode == "全免疫" else "G2-46")
		var u := unit(s,0,id,0,DEF)
		unit(s,1,"G2-07")
		s.mana_zone[0] = [WATER,WATER,WIND,EARTH]
		if mode in ["非龙人","全免疫"]:
			s.hand[0] = [c]
			assert(PrintDuel.player_choices(s,0,c,null).is_empty())
			continue
		_cast(s,c,u)
		assert(u.get_max_attacks_per_turn() == 2 and u.has_advance_keyword())
		assert(not Enchants.fits(s,0,c,u))
		match mode:
			"双击":
				combat(s,u,PLAYER)
				assert(u.can_attack() and u.attacks_performed_this_turn == 1)
				combat(s,u,PLAYER)
				assert(s.player_hp[1] == 26 and not u.can_attack())
				continue
			"龙骨枪": Enchants.attach(s,0,card("G2-172"),u)
			"刚解除":
				combat(s,u,PLAYER)
				assert(Magic.destroy(s,0,Magic.entries(s,0)[0]))
			"对手回合": s.active_player_id = 1
			"法术失效": unit(s,1,"S3-01",1)
		s.refresh_print_effects()
		assert(u.get_max_attacks_per_turn() == 1,mode)
		if mode in ["刚解除","法术失效"]: assert(not u.has_advance_keyword())
	print("G2-183 PASS 手动结界、进击、连续两攻、回合切换、魔法失效、同组龙骨枪与解除")

func _pulse() -> void:
	var c := card("G2-182")
	for mode: String in ["破坏结界","破坏宿主","随回手","随移出","失效","使用中破坏","选一","牌库不足","没有符合"]:
		var s := state()
		var u := unit(s,0,"G2-04")
		for i in 13: s.deck[0].append(card("G2-04"))
		if mode != "没有符合":
			s.deck[0][1] = card("G2-41")
			s.deck[0][11] = card("G2-136")
		s.deck[0][12] = card("G2-42")
		if mode == "牌库不足": s.deck[0].resize(3)
		if mode == "使用中破坏":
			s.hand[0] = [c]
			s.mana_zone[0] = [WATER,WATER,WIND]
			var choices := PrintDuel.player_choices(s,0,c,u)
			assert(s.queue_chain_effect(0,c,"hand","结界",choices.values()[0]))
			var counter := card("G1-55")
			s.hand[1] = [counter]
			s.mana_zone[1] = [LIGHT,LIGHT,FIRE]
			var answers: Dictionary = RESPONSE.options(s,1)[counter]
			assert(s.queue_chain_effect(1,counter,"hand",answers.keys()[0],answers.values()[0],true))
			resolve_top(s)
			assert(events(s).is_empty() and s.graveyard[0] == [c] and s.graveyard[1] == [counter])
			continue
		_cast(s,c,u)
		if mode == "失效": unit(s,1,"S3-01")
		match mode:
			"破坏宿主": assert(s.leave_field(u,s.graveyard[0],null,false,true,1))
			"随回手": assert(s.leave_field(u,s.hand[0]))
			"随移出": assert(s.leave_field(u,s.removed[0]))
			_: assert(Magic.destroy(s,0,Magic.entries(s,0)[0]))
		if mode in ["失效","随回手","随移出"]:
			assert(events(s).is_empty(),mode)
			if mode == "随回手": assert(c in s.hand[0])
			if mode == "随移出": assert(c in s.removed[0])
			continue
		var pick_one := take(s,"检视")
		if mode == "没有符合":
			assert(pick_one.is_empty() and s.hand[0].is_empty())
			continue
		assert(labels(pick_one,"珀尔塞福涅").is_empty() and labels(pick_one,"结束").is_empty())
		var pick_two := pick(pick_one,"陶尔")
		if mode == "牌库不足":
			assert(pick_two.is_empty() and s.deck[0].size() == 2)
		elif mode == "选一":
			pick(pick_two,"结束选择")
			assert(s.hand[0] == [card("G2-41")] and s.deck[0].size() == 12)
		else:
			pick(pick_two,"波里克斯")
			assert(s.hand[0] == [card("G2-41"),card("G2-136")] and s.deck[0].size() == 11)
		assert(card("G2-42") not in s.hand[0] and c in s.graveyard[0])
	print("G2-182 PASS 破坏结界或基础卡、非破坏移动与使用中破坏、失效，顶十二最多二、无候选和短牌库")

func _frost() -> void:
	for mode: String in ["命中","少材料","同名","封印","满区","转移","防止","响应移走","来源离场","再次获得","回合清除"]:
		var s := state()
		var c := card("G2-186")
		var target := unit(s,1,"G2-105")
		var ally := unit(s,1,"G2-106",1)
		unit(s,1,"G2-03",2)
		unit(s,0,"G2-105")
		s.extra_deck[0] = [c]
		var first_card := card("G2-171")
		var second_card := first_card if mode == "同名" else card("G2-184")
		var third_card := card("G2-185")
		s.graveyard[0] = [first_card,second_card,third_card,card("G2-183")]
		if mode == "少材料": s.graveyard[0].erase(third_card)
		if mode == "封印": s.used["g2_seal_iii_0"] = true
		if mode == "满区":
			for i in 3: assert(s.boards[0].place_magic(card("G2-224"),i))
		var options := PrintDuel.zone_activation_options(s,0,c,"extra")
		if mode in ["少材料","封印"]:
			assert(options.is_empty(),mode)
			continue
		var where := 3 if mode == "满区" else 0
		var stage := pick(options,"魔法区%d"%(where+1))
		assert(stage.size() == 3 and labels(stage,"冰魄").is_empty())
		stage = pick(stage,"墓地3")
		stage = pick(stage,"墓地1")
		assert(stage.size() == 1 and s.removed[0].is_empty())
		pick(stage,"墓地2")
		assert(s.removed[0] == [third_card,first_card,second_card] and s.graveyard[0] == [card("G2-183")])
		assert(s.extra_deck[0].is_empty() and s.boards[0].magic_slots[where] == c)
		if mode == "转移": DamageResolver.set_redirect(s,target,ally)
		if mode == "防止": target.temporary_prevent_all_damage = true
		var fire := CardEffectRuntime.magic_activation_options(s,0,where,c)
		assert(fire.size() == 2)
		var title := labels(fire,"敌方攻1")[0]
		assert(s.queue_chain_effect(0,c,"magic",title,fire[title]))
		if mode == "响应移走": assert(s.leave_field(target,s.hand[1]))
		if mode == "来源离场": assert(Magic.destroy(s,0,Magic.entries(s,0)[0]))
		resolve_top(s)
		assert(CardEffectRuntime.magic_activation_options(s,0,where,c).is_empty())
		var direct := mode not in ["防止","转移","响应移走"]
		assert(target.current_dp == (3 if direct else 6) and Fantasy.has_piercing(s,target) == not direct,mode)
		assert(ally.current_dp == (5 if mode == "转移" else 8) and Fantasy.has_piercing(s,ally) == (mode != "转移"))
		if mode == "再次获得":
			target.temporary_piercing = true
			assert(not Fantasy.has_piercing(s,target))
		if mode == "回合清除":
			end_turn(s)
			assert(Fantasy.has_piercing(s,target))
	print("G2-186 PASS 玄术三张、同名副本、按序移出、少一张、第四张部署并起动一次、战魂专属、转移、防止及回合还原")
