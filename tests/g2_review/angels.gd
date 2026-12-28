extends "res://tests/g2_review/basis.gd"
const Early := preload("res://core/EarlyCombat.gd")

func _init() -> void:
	CardDatabase.initialize()
	_qilin()
	_halt()
	_bounce()
	_recruit()
	_wings()
	print("G2_ANGELS_OK")
	quit()

func _qilin() -> void:
	var s := state()
	var u := unit(s,0,"G2-48",1,DEF)
	assert(u.current_ap == 3 and u.max_dp == 3)
	assert(not ActionValidator.has_advance(s,u) and not u.flies())
	s.add_stone(0,card("G2-04"),false,true)
	assert(u.current_ap == 5 and u.max_dp == 5 and ActionValidator.has_advance(s,u))
	assert(Early.regeneration(u) == 0 and not u.flies())
	s.add_stone(0,card("G2-85"),false,true)
	assert(u.current_ap == 7 and u.max_dp == 7 and Early.regeneration(u) == 3)
	s.add_stone(0,card("G2-71"),false,true)
	assert(u.current_ap == 9 and u.max_dp == 9 and u.flies())
	s.refresh_print_effects()
	s.refresh_print_effects()
	assert(u.current_ap == 9 and u.max_dp == 9 and Early.regeneration(u) == 3)
	assert(not DamageResolver.deal(s,u,5))
	assert(u.current_dp == 7)
	s.take_stone(0,1)
	assert(u.current_ap == 7 and u.current_dp == 5 and u.max_dp == 7 and Early.regeneration(u) == 0)
	s.take_stone(0,0)
	assert(u.current_ap == 5 and u.current_dp == 3 and not ActionValidator.has_advance(s,u) and u.flies())
	s.take_stone(0,0)
	assert(u.current_ap == 3 and u.current_dp == 1 and not u.flies())
	print("G2-48 PASS 逐石达标、三段叠加、再生、重复刷新及撤销保留既有伤害")

func _halt() -> void:
	for mode: String in ["战斗","特殊","无门槛","不可防止","预估","失效"]:
		var s := state()
		var u := unit(s,1,"G2-71",0,DEF)
		var hitter := unit(s,0,"G2-04")
		var reserve := unit(s,0,"G2-04",2)
		unit(s,0,"G2-03",1)
		if mode != "无门槛": s.mana_zone[1] = [WIND]
		if mode == "特殊": DamageResolver.deal(s,u,2,hitter)
		elif mode == "预估": CombatResolver.preview_attack(s,hitter,GUARD,0)
		else:
			hitter.temporary_unpreventable = mode == "不可防止"
			u.effects_suppressed_this_turn = mode == "失效"
			combat(s,hitter,GUARD)
		if mode != "战斗":
			assert(s.pending_leave_triggers.is_empty(),mode)
			continue
		assert(labels(events(s),"不能攻击").size() == 2 and labels(events(s),"不发动").is_empty())
		take(s,"敌方攻3")
		assert(reserve.no_attack_this_turn and not reserve.can_attack())
		end_turn(s)
		assert(not reserve.no_attack_this_turn)
	print("G2-71 PASS 实际战斗才触发、必须选择、仅敌战魂、阻攻按回合结束重置")

func _bounce() -> void:
	for mode: String in ["发动","放弃","无风","无防止"]:
		var s := state()
		var u := unit(s,0,"G2-72")
		var hitter := unit(s,1,"G2-04")
		if mode != "无风": s.mana_zone[0] = [WIND]
		DamageResolver.deal(s,u,0 if mode == "无防止" else 2,hitter)
		if mode in ["发动","放弃"]:
			take(s,"移回手牌" if mode == "发动" else "不发动")
		assert(s.pending_leave_triggers.is_empty())
		assert((u.card_data in s.hand[0]) == (mode == "发动"))
	print("G2-72 PASS 特殊伤害被防止也能回手，可放弃，零伤和无风不触发")

func _recruit() -> void:
	for n in 4:
		var s := state()
		var u := unit(s,0,"G2-73")
		var opponent := unit(s,1,"G2-04")
		s.mana_zone[0] = [WIND,WIND]
		s.deck[0] = [card("G2-08"),card("G2-71"),card("G2-72"),card("G2-74"),card("G2-72"),card("G2-249")]
		if n == 0: s.deck[0] = [card("G2-08"),card("G2-71")]
		DamageResolver.deal(s,u,2,opponent)
		assert(s.pending_leave_triggers.is_empty())
		DamageResolver.deal(s,u,2,opponent,false,true)
		if n == 3:
			take(s,"不发动")
			assert(s.deck[0][0] == card("G2-08") and s.deck[0].size() == 6)
			continue
		var choices := take(s,"检视卡组")
		if n == 0:
			assert(choices.is_empty() and s.deck[0].size() == 2)
			continue
		assert(labels(choices,"完成").is_empty())
		assert(labels(choices,card("G2-08").card_name).is_empty())
		assert(labels(choices,card("G2-71").card_name).is_empty())
		assert(labels(choices,card("G2-74").card_name).size() == 5)
		choices = pick(choices,"神怡天使 · 攻击区2")
		if n >= 2:
			choices = pick(choices,"神怡天使 · 防守区3")
			assert(choices.is_empty())
		else: pick(choices,"完成")
		assert(s.boards[0].face_up_units().size() == 1+n and s.deck[0].size() == 6-n)
		assert(not s.has_summoned_spirit_this_turn)
	print("G2-73 PASS 仅战斗防止，可放弃，选一至二张或无合法对象，攻击力、特征、重复副本及六槽过滤")

func _wings() -> void:
	var s := state()
	var u := unit(s,0,"G2-72",0,DEF)
	var other := unit(s,1,"G2-72",0,DEF)
	var third := unit(s,0,"G2-04",1,DEF)
	assert(not u.flies() and not ActionValidator.has_advance(s,u))
	var aura := unit(s,0,"G2-74")
	assert(u.flies() and ActionValidator.has_advance(s,u))
	assert(aura.flies() and ActionValidator.has_advance(s,aura))
	assert(not third.flies() and not other.flies())
	assert(ActionValidator.can_declare_attack(s,u,PLAYER,0) == Enums.ActionResult.FAIL_GUARD_BLOCKED)
	s.leave_field(aura,s.hand[0])
	assert(not u.flies() and not ActionValidator.has_advance(s,u))
	print("G2-74 PASS 自身、同阵营、异阵营、攻防区变化、效果离场及护卫优先")
