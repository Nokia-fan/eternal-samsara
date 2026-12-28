extends "res://tests/g2_review/basis.gd"
const Seals := preload("res://core/G2Seals.gd")
const Fantasy := preload("res://core/FantasyEvents.gd")

func _init() -> void:
	CardDatabase.initialize()
	_lamb()
	_open()
	_third()
	_plague()
	_war()
	_death()
	_martyrs()
	_earthquake()
	_horn()
	print("G2_SEALS_OK")
	quit()

func _lamb() -> void:
	var c := card("G2-232")
	var s := state()
	s.extra_deck[0] = [c]
	s.mana_zone[0] = [WIND,EARTH,-1]
	assert(PrintDuel.zone_activation_options(s,0,c,"extra").is_empty())
	s.mana_zone[0].append(DARK)
	var options := PrintDuel.zone_activation_options(s,0,c,"extra")
	assert(options.size() == 3 and EffectChain.is_immediate_rule(options.values()[0]))
	pick(options,"魔法区1")
	assert(s.boards[0].magic_slots[0] == c and s.extra_deck[0].is_empty())
	assert(s.mana_count(0) == 3 and s.effect_chain.items.is_empty())
	var source := unit(s,0,"G2-04")
	source.attached_enchantments.append({"card":card("G2-182"),"owner_id":0,"serial":12})
	assert(s.boards[0].place_magic(card("G2-205"),1))
	assert(s.boards[0].place_magic(card("G2-203"),2))
	assert(_activation(s).size() == 3)
	_crack(s,"神恩之地")
	assert(s.boards[0].place_magic(card("G2-204"),1))
	_crack(s,"尖刺藤蔓")
	assert(_activation(s).is_empty())
	var suppressed := state()
	unit(suppressed,1,"S3-01")
	assert(suppressed.boards[0].place_magic(c,0))
	assert(_activation(suppressed).is_empty())
	var bad: Array[String] = []
	var main := ["G2-132","G2-132","G2-132","G2-133","G2-133","G2-133","G2-134","G2-135"]
	DeckManager._validate_rule_line_constraints(main,["G2-232"],bad)
	assert(bad.size() == 1 and "9 张" in bad[0])
	bad.clear()
	main.append("G2-135")
	DeckManager._validate_rule_line_constraints(main,["G2-232"],bad)
	assert(bad.is_empty())
	print("G2-232 PASS 额外构筑规则、无三门槛、魔法区目标与结界区分、两次限制、失效和八/九张构筑")

func _open() -> void:
	for mode: String in ["己回合","敌回合","选一张","一张","满区","封印","失效"]:
		var s := state()
		var board := s.boards[0]
		var c := card("G2-232")
		assert(board.place_magic(c,0))
		s.extra_deck[0] = [card("G2-225"),card("G2-226"),card("G2-227"),card("G2-186")]
		if mode == "敌回合": s.active_player_id = 1
		if mode == "失效": unit(s,1,"S3-01")
		if mode == "封印": s.used["g2_seal_iii_0"] = true
		if mode in ["一张","满区"]: assert(board.place_magic(card("G2-205"),1))
		if mode == "满区": assert(board.place_magic(card("G2-203"),2))
		s.start_turn()
		var options := s.turn_start_options()
		if mode in ["封印","失效"]:
			assert(options.is_empty(),mode)
			continue
		assert(options.size() == 3 and labels(options,"天霜龙啸").is_empty() and labels(options,"完成").is_empty(),mode)
		if mode == "选一张":
			pick(pick(options,"饥荒"),"完成")
			assert(s.extra_deck[0].size() == 3 and board.magic_slots == [c,card("G2-227"),null])
		elif mode in ["一张","满区"]:
			var start := board.magic_count()
			var follow := pick(options,"饥荒")
			assert(not follow.is_empty())
			pick(follow,"战争")
			assert(board.magic_count() == start+2)
			assert(board.magic_slots[start] == card("G2-227") and board.magic_slots[start+1] == card("G2-226"))
		else:
			var more := pick(options,"饥荒")
			assert(more.size() == 3)
			pick(more,"战争")
			assert(board.magic_slots == [c,card("G2-227"),card("G2-226")])
		assert(s.pending_turn_start.is_empty() and s.effect_chain.is_open)
	print("G2-232 PASS 双方回合开始均触发、一至二张、扩展至第五位、静默与封印限制")

func _activation(s: GameState) -> Dictionary:
	return CardEffectRuntime.magic_activation_options(s,0,0,card("G2-232"))

func _crack(s: GameState, text: String) -> void:
	var options := _activation(s)
	var title := labels(options,text)[0]
	assert(s.queue_chain_effect(0,card("G2-232"),"magic",title,options[title]))
	resolve_top(s)

func _scene(seal: String, lights: int = 3, neutral: int = 4) -> GameState:
	var s := state()
	assert(s.boards[0].place_magic(card("G2-232"),0))
	assert(s.boards[0].place_magic(card(seal),1))
	for i in lights: s.mana_zone[0].append(LIGHT)
	for i in neutral: s.mana_zone[0].append(WIND)
	return s

func _third() -> void:
	for mode: String in ["复活","放弃","缺光","其他来源","无对象","墓地禁止"]:
		var s := _scene("G2-227",1 if mode == "缺光" else 2,0)
		if mode != "无对象": s.graveyard[0] = [card("G2-134")]
		if mode == "墓地禁止": unit(s,0,"G2-39")
		if mode == "其他来源":
			assert(Magic.destroy(s,0,Magic.entries(s,0,false)[1]))
		else: _crack(s,"饥荒")
		assert(card("G2-227") in s.graveyard[0])
		if mode == "复活": take(s,"攻击区2")
		elif mode == "放弃": take(s,"不发动")
		else: assert(events(s).is_empty(),mode)
		var success := mode == "复活"
		assert((s.boards[0].attack_slots[1] != null) == success,mode)
		for origin: String in ["deck","extra"]:
			for id: String in ["G2-04","G2-205","G2-249"]:
				assert(s.can_enter_from(1,card(id),origin) != success)
			assert(s.can_enter_from(1,card("G2-03"),origin))
			assert(s.can_enter_from(0,card("G2-04"),origin))
		assert(s.can_enter_from(1,card("G2-04"),"grave"))
		s.extra_deck[1] = [card("G2-39")]
		assert(PrintDuel.placement_options(s,1,card("G2-39"),s.extra_deck[1]).is_empty() == success)
		if success:
			end_turn(s)
			assert(s.can_enter_from(1,card("G2-04"),"deck"))
	print("G2-227 PASS 只有指定来源、光二、成功复活后才限敌方当回合卡组或额外卡组中的战魂和魔法")

func _plague() -> void:
	for mode: String in ["己回合","敌回合","缺光","移出","静默"]:
		var s := _scene("G2-225",1 if mode == "缺光" else 2,0)
		s.graveyard[0] = [card("G2-132")]
		_crack(s,"瘟疫")
		take(s,"防守区2")
		assert(s.boards[0].defense_slots[1].card_data.id == "G2-132")
		if mode == "移出": assert(s.move_card_to_removed(0,card("G2-225"),"graveyard"))
		if mode == "静默": assert(s.boards[1].place_magic(card("G2-201"),0))
		s.player_hp[1] = 20
		s.heal_by_magic(1,5)
		assert(s.player_hp[1] == 20)
		if mode == "敌回合": s.active_player_id = 1
		end_turn(s)
		var expected := 20 if mode == "缺光" else 18 if mode in ["移出","静默"] else 17
		assert(s.player_hp[1] == expected,mode)
	print("G2-225/132 PASS 复活无需光，双方回合末光二伤害2、封印墓地加1、移出和安宁树海对照，禁止敌方魔法治疗")

func _war() -> void:
	for mode: String in ["空抽","伤害","保护解除","先治疗","攻击区","少光","移出封印","静默","认输"]:
		var s := _scene("G2-226",1 if mode == "少光" else 2,0)
		s.graveyard[0] = [card("G2-133")]
		_crack(s,"战争")
		take(s,"攻击区1" if mode == "攻击区" else "防守区1")
		var war: UnitInstance = s.boards[0].face_up_units()[0]
		assert(not war.allows_effect(0,card("G2-04")) and war.allows_effect(1,card("G2-04")))
		assert(war.has_advance_keyword() == (mode != "少光"))
		assert(preload("res://core/FantasyDamage.gd").has_piercing(s,war) == (mode != "少光"))
		assert(DamageResolver.hit(s,1,13,war,true).amount == 0)
		var target := unit(s,1,"G2-60")
		assert(DamageResolver.hit(s,1,13,war,true).amount == 13)
		assert(DamageResolver.hit(s,target,13,war,true).amount == 13)
		if mode == "空抽":
			assert(not s.draw_card(0) and not s.is_game_over and s.hand[0].is_empty())
			assert(s.leave_field(war,s.hand[0]))
			assert(not s.is_game_over and not s.draw_card(0) and s.is_game_over)
			continue
		if mode == "认输":
			s.trigger_loss(0,"玩家认输")
			assert(s.is_game_over and s.winner_id == 1)
			continue
		if mode == "静默": assert(s.boards[1].place_magic(card("G2-201"),0))
		s.apply_damage_to_player(0,30)
		assert(s.player_hp[0] == 0)
		if mode in ["攻击区","少光","静默"]:
			assert(s.is_game_over and s.winner_id == 1,mode)
			continue
		assert(not s.is_game_over,mode)
		if mode == "移出封印":
			assert(s.move_card_to_removed(0,card("G2-226"),"graveyard"))
			assert(s.is_game_over)
		elif mode in ["保护解除","先治疗"]:
			if mode == "先治疗": s.heal_by_magic(0,5)
			assert(s.leave_field(war,s.graveyard[0]))
			assert(s.is_game_over == (mode == "保护解除"))
	print("G2-226/133 PASS 战争条件进击和突袭、己方免疫、敌方五费、空库与零生命，缺光、移区、墓地失效、治疗和认输对照")

func _death() -> void:
	var s := _scene("G2-228",0,0)
	s.graveyard[0] = [card("G2-135")]
	var target := unit(s,1,"G2-04")
	target.temporary_opponent_immunity = true
	unit(s,1,"G2-133",1)
	unit(s,1,"G2-03",2)
	_crack(s,"死亡")
	var options := events(s)
	assert(labels(options,"敌方攻1").size() == 6)
	assert(labels(options,"敌方攻2").is_empty() and labels(options,"敌方攻3").is_empty())
	take(s,"防守区3 · 破坏敌方攻1")
	assert(card("G2-04") in s.graveyard[1] and s.boards[0].defense_slots[2].card_data.id == "G2-135")
	print("G2-228 PASS 预选复活格和敌方战魂，按对方效果处理，不破载具或对方免己方效果的战争")

func _martyrs() -> void:
	var s := _scene("G2-229")
	var rider := unit(s,0,"G2-132")
	var war := unit(s,0,"G2-133",1)
	var other := unit(s,0,"G2-04",2)
	_crack(s,"殉道")
	assert(labels(events(s),"不发动").is_empty())
	take(s,"殉道")
	assert(not DamageResolver.deal(s,rider,10) and rider.current_dp == 8)
	assert(not DamageResolver.deal(s,war,1) and war.current_dp == 8)
	assert(not DamageResolver.deal(s,other,1) and other.current_dp == 1)
	assert(not rider.allows_effect(1,other.card_data,false,"activation"))
	assert(not rider.allows_effect(1,other.card_data,false,"automatic"))
	assert(rider.allows_effect(1,other.card_data,false,"trigger"))
	var newcomer := unit(s,0,"G2-135",0,DEF)
	assert(not newcomer.temporary_prevent_all_damage and not newcomer.allows_effect(1,other.card_data,false,"activation"))
	assert(s.move_card_to_removed(0,card("G2-229"),"graveyard"))
	assert(rider.allows_effect(1,other.card_data,false,"activation"))
	assert(DamageResolver.hit(s,rider,3,null,false,false,true).amount == 3)
	assert(rider.temporary_prevent_all_damage and DamageResolver.hit(s,rider,8).amount == 0)
	end_turn(s)
	assert(not rider.temporary_prevent_all_damage and DamageResolver.hit(s,rider,8).amount == 8)
	print("G2-229 PASS 只保护结算时可作用的天启，墓地规则另查，新入场、移出、不可防止和跨回合对照")

func _earthquake() -> void:
	for mode: String in ["成功","缺光","缺总数"]:
		var s := _scene("G2-230",1 if mode == "缺光" else 2,2 if mode == "缺总数" else 4)
		unit(s,1,"G2-04")
		unit(s,1,"G2-60",1)
		unit(s,1,"G2-132",2)
		unit(s,1,"G2-03",0,DEF)
		var immune := unit(s,1,"G2-84",1,DEF)
		immune.temporary_opponent_immunity = true
		_crack(s,"天地异变")
		if mode != "成功":
			assert(events(s).is_empty())
			continue
		take(s,"天地异变")
		assert(s.graveyard[1].size() == 2 and card("G2-04") in s.graveyard[1] and card("G2-60") in s.graveyard[1])
		assert(s.boards[1].face_up_units().size() == 3)
	print("G2-230 PASS 光二无三，破坏非光战魂，保留光战魂、载具和免疫对象")

func _horn() -> void:
	for mode: String in ["转移","选一张","满区","缺光","缺总数","禁止治疗"]:
		var s := _scene("G2-231",2 if mode == "缺光" else 3,3 if mode == "缺总数" else 4)
		s.player_hp[0] = 5
		var t := unit(s,1,"G2-04")
		t.has_attacked_this_turn = true
		t.current_dp -= 1
		unit(s,1,"G2-60",1)
		unit(s,1,"G2-03",2)
		if mode == "禁止治疗": unit(s,1,"G2-132",0,DEF)
		if mode == "满区":
			for i in 3:
				unit(s,0,"G2-04",i)
				unit(s,0,"G2-04",i,DEF)
		_crack(s,"天使号角")
		if mode in ["缺光","缺总数"]:
			assert(events(s).is_empty() and s.player_hp[0] == 5)
			continue
		var choices := take(s,"天使号角")
		assert(labels(choices,"敌方攻3").is_empty())
		assert(s.player_hp[0] == (5 if mode == "禁止治疗" else 30))
		assert(labels(choices,"完成").is_empty())
		if mode == "满区":
			assert(choices.is_empty() and t.owner_id == 1)
			continue
		var placements := pick(choices,"敌方攻1")
		if mode in ["选一张","禁止治疗"]:
			pick(placements,"完成")
			assert(s.boards[0].face_up_units().size() == 1 and t.owner_id == 0)
			continue
		assert(s.boards[0].defense_slots[0] == t and t.current_dp == 1 and t.has_attacked_this_turn)
		assert(t.owner_id == 0 and t.true_owner() == 1)
		assert(pick(placements,"敌方攻2").is_empty())
		end_turn(s)
		assert(t.owner_id == 0 and t in s.boards[0].face_up_units())
		assert(s.leave_field(t,s.graveyard[0]))
		assert(t.card_data in s.graveyard[1] and t.card_data not in s.graveyard[0])
	print("G2-231 PASS 光三无四、治疗上限与禁疗、满区与转移一至多张、保留身份和攻击状态、跨回合及归还原拥有者")
