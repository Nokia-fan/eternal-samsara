extends "res://tests/g2_review/basis.gd"

func _init() -> void:
	CardDatabase.initialize()
	_origins()
	_field()
	_generation()
	_leave()
	print("G2_FAMINE_OK")
	quit()

func _origins() -> void:
	for mode: String in ["卡组","墓地","手牌","战区","低费","少光","己方","失效","两次"]:
		var s := state()
		var u := unit(s,0,"G2-134")
		s.mana_zone[0] = [LIGHT] if mode == "少光" else [LIGHT,LIGHT]
		if mode == "失效": u.effects_suppressed_this_turn = true
		var p := 0 if mode == "己方" else 1
		var c := card("G2-254" if mode == "低费" else "G2-203")
		match mode:
			"墓地":
				s.graveyard[1] = [c]
				preload("res://core/M1Earth.gd")._place_wood(s,1,c)
			"手牌":
				s.active_player_id = 1
				s.hand[1] = [c]
				assert(s.place_card_as_mana(1,c))
				assert(s.hand[1].is_empty() and s.stones[1] == [c] and s.has_placed_mana_this_turn)
			"战区":
				var victim := unit(s,1,"G2-60")
				assert(s.leave_field(victim,s.stones[1]))
			_:
				s.deck[p] = [c,card("G2-60")]
				PrintDuel._put_top_into_mana(s,p)
				if mode == "两次": PrintDuel._stone(s,p,card("G2-60"))
		var expected := 2 if mode == "两次" else 1 if mode in ["卡组","墓地"] else 0
		assert(s.pending_leave_triggers.size() == expected,mode)
		if expected:
			assert(labels(events(s),"不发动").is_empty())
			take(s,"对方法力石1")
			assert(c in s.graveyard[1] and c not in s.stones[1])
			if expected > 1: take(s,"对方法力石1")
			assert(s.pending_leave_triggers.is_empty())
	print("G2-134 PASS 从卡组和墓地进入会触发，同次多张逐次结算。手牌、战区、己方、少光和三费不触发")

func _field() -> void:
	for mode: String in ["单位","己方","魔法","阵型","结界","武装"]:
		var s := state()
		unit(s,0,"G2-134")
		s.mana_zone[0] = [LIGHT,LIGHT]
		var rival := unit(s,1,"G2-04")
		var ally := unit(s,0,"G2-60",1)
		assert(s.boards[1].place_magic(card("G2-200"),0))
		assert(s.boards[1].place_magic(card("G2-205"),1))
		s.boards[1].deploy_formation(card("G2-257"))
		if mode == "结界": rival.attached_enchantments.append({"card":card("G2-182"),"owner_id":1,"serial":3})
		if mode == "武装": PrintDuel.attach_arm(rival,card("QX-47"))
		s.add_stone(1,card("G2-60"),false,false,"deck")
		var choices := events(s)
		assert(labels(choices,"末地虫巢").is_empty())
		match mode:
			"单位":
				pick(choices,"对方攻1")
				assert(rival.card_data in s.graveyard[1])
			"己方":
				pick(choices,"我方攻2")
				assert(ally.card_data in s.graveyard[0])
			"魔法":
				pick(choices,"神恩之地")
				assert(card("G2-205") in s.graveyard[1])
			"阵型":
				pick(choices,"对方阵型")
				assert(card("G2-257") in s.removed[1] and not s.boards[1].formation_slot)
			"结界":
				pick(choices,"星界脉搏")
				assert(card("G2-182") in s.graveyard[1] and rival in s.boards[1].face_up_units())
			"武装":
				pick(choices,"武装")
				assert(card("QX-47") in s.graveyard[1] and rival.attached_arms.is_empty())
	print("G2-134 PASS 选我方、对方、战魂、魔法、阵型、结界与武装。对方圣域不能成为对象")

func _generation() -> void:
	var s := state()
	unit(s,0,"G2-134")
	s.mana_zone[0] = [LIGHT,LIGHT]
	var c := card("G2-60")
	s.add_stone(1,c,false,false,"deck")
	var choices := events(s)
	s.take_stone(1,0)
	s.add_stone(1,c)
	pick(choices,"对方法力石1")
	assert(c in s.stones[1] and s.graveyard[1].is_empty())
	print("G2-134 PASS 已离场的同名法力石不能替代原目标")

func _leave() -> void:
	for mode: String in ["战斗","对方效果","己方效果","无来源","场内","四张","少光","失效"]:
		var s := state()
		var u := unit(s,0,"G2-134",0,DEF)
		s.mana_zone[0] = [LIGHT] if mode == "少光" else [LIGHT,LIGHT]
		var rival := unit(s,1,"G2-15")
		if mode == "失效": u.effects_suppressed_this_turn = true
		s.hand[1] = [card("G2-04"),card("G2-04"),card("G2-60"),card("G2-60")]
		if mode != "四张": s.hand[1].append_array([card("G2-60"),card("M1-84")])
		if mode == "战斗":
			s.active_player_id = 1
			combat(s,rival,GUARD)
		elif mode == "场内":
			assert(s.leave_field(u,s.stones[0]))
		else:
			var actor := 0 if mode == "己方效果" else -1 if mode == "无来源" else 1
			assert(s.leave_field(u,s.hand[0],null,false,false,actor))
		if mode not in ["战斗","对方效果","无来源"]:
			assert(s.pending_leave_triggers.is_empty(),mode)
			continue
		assert(s.pending_leave_triggers.size() == 1 and s.pending_leave_triggers[0].owner_id == 1,mode)
		assert(events(s).size() == 6)
		var choices := take(s,"手牌6")
		assert(choices.size() == 5)
		assert(pick(choices,"手牌2").is_empty())
		assert(s.hand[1].size() == 4 and s.hand[1].count(card("G2-04")) == 1)
		assert(card("M1-84") in s.graveyard[1])
		assert(s.pending_leave_triggers.any(func(item: Dictionary) -> bool: return item.kind == "discard"))
	print("G2-134 PASS 对方实选弃至四张，登记真实舍弃触发，己方效果及场内移动不触发")
