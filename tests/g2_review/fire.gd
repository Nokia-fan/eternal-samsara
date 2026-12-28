extends "res://tests/g2_review/basis.gd"
## G2-09、15、16、34。正式规则引擎的击破、连带触发、受伤及弃牌事件。

func _init() -> void:
	CardDatabase.initialize()
	_phoenix()
	_rage()
	_emperor()
	_citadel()
	print("G2_FIRE_AND_CITADEL_OK")
	quit()

func _phoenix() -> void:
	var s := state()
	var u := unit(s,0,"G2-09")
	var ally := unit(s,0,"G2-04",2)
	var enemy := unit(s,1,"G2-04")
	var protected := unit(s,1,"G2-131",1)
	assert(s.boards[0].place_magic(card("G2-200"),0))
	assert(s.boards[1].place_magic(card("G2-200"),0))
	assert(s.boards[1].place_magic(card("M1-106"),1))
	assert(s.boards[1].place_magic(card("G2-205"),2))
	s.mana_zone[0] = [EARTH,WIND,WATER]
	s.deck[0] = [card("G2-03")]
	assert(s.leave_field(u,s.graveyard[0],enemy,false,true))
	var options := events(s)
	assert(labels(options,"不发动").is_empty())
	assert(labels(options,"取代").is_empty())
	assert(labels(options,"水 ·").size() == 2 and labels(options,"地 ·").size() == 2)
	assert(labels(options,"末地虫巢").size() == 1 and labels(options,"神恩之地").size() == 1)
	assert(labels(options,protected.card_data.card_name).is_empty())
	var next := pick(options,"破坏敌方魔法")
	assert(s.graveyard[1] == [card("G2-205")] and card("G2-200") in s.boards[0].magic_slots)
	assert(card("G2-200") in s.boards[1].magic_slots and card("M1-106") in s.boards[1].magic_slots)
	assert(labels(next,"水 ·").is_empty())
	next = pick(next,"风 ·")
	assert(s.hand[0] == [card("G2-03")])
	pick(next,"破坏敌方攻")
	assert(enemy.card_data in s.graveyard[1] and ally in s.boards[0].face_up_units())
	assert(s.pending_leave_triggers.is_empty())
	assert(pick(options,"风 ·").is_empty() and not s.is_game_over)
	for mode: String in ["回手","失效","无法力","放弃","抽空"]:
		s = state()
		u = unit(s,0,"G2-09")
		enemy = unit(s,1,"G2-04")
		u.effects_suppressed_this_turn = mode == "失效"
		if mode != "无法力": s.mana_zone[0] = [WIND] if mode != "放弃" else [EARTH]
		if mode == "回手": s.leave_field(u,s.hand[0])
		else: s.leave_field(u,s.graveyard[0],enemy,false,true)
		if mode == "放弃":
			take(s,"不发动")
			assert(enemy in s.boards[1].face_up_units())
		elif mode == "抽空":
			take(s,"抽一")
			assert(s.is_game_over and s.winner_id == 1)
		else: assert(s.pending_leave_triggers.is_empty(),mode)
	print("G2-09 PASS 三色独立、双边过滤、重放作废、非破坏、抽空及放弃")

func _rage() -> void:
	var s := state()
	var u := unit(s,0,"G2-15")
	var enemy := unit(s,1,"G2-04")
	var resistant := unit(s,1,"G2-15",1)
	s.deck[1] = [card("G2-04"),card("G2-249"),card("G2-03"),card("G2-200"),card("G2-07")]
	s.hand[1] = [card("G2-21"),card("G2-21")]
	var forecast := CombatResolver.preview_attack(s,u,PLAYER,0)
	assert(forecast.success and s.pending_leave_triggers.is_empty())
	combat(s,u,PLAYER)
	assert(s.player_hp[1] == 18 and s.graveyard[1].is_empty())
	var choices := take(s,"舍弃对方")
	assert(s.deck[1] == [card("G2-07")] and s.graveyard[1].size() == 4)
	assert(labels(choices,resistant.card_data.card_name+" · 剩1次").is_empty())
	assert(labels(choices,"破坏").size() == 1)
	choices = pick(choices,"剩2次")
	assert(s.hand[1].size() == 1 and s.removed[1].size() == 1)
	choices = pick(choices,"破坏")
	assert(enemy.card_data == s.graveyard[1].back() and resistant in s.boards[1].face_up_units())
	assert(pick(choices,"剩1次").is_empty())
	assert(s.hand[1].is_empty() and s.removed[1] == [card("G2-21"),card("G2-21")])
	assert(resistant.allows_effect(0,u.card_data))
	for mode: String in ["不足四张","不发动","代受","非战斗","阻挡","失效"]:
		s = state()
		u = unit(s,0,"G2-15")
		enemy = unit(s,1,"G2-04")
		s.deck[1] = [card("G2-04")]
		if mode == "非战斗":
			DamageResolver.apply_hit(s,1,DamageResolver.hit(s,1,3,u,false,true),u)
		else:
			u.effects_suppressed_this_turn = mode == "失效"
			if mode == "代受": DamageResolver.set_redirect(s,1,enemy)
			if mode == "阻挡": s.used["prevent_player_dmg1"] = true
			combat(s,u,PLAYER)
		if mode == "不足四张":
			pick(take(s,"舍弃对方"),"不发动")
			assert(s.deck[1].is_empty() and s.graveyard[1].size() == 1 and not s.is_game_over)
		elif mode == "不发动":
			take(s,"不发动")
			assert(s.deck[1].size() == 1)
		else: assert(s.pending_leave_triggers.is_empty(),mode)
	print("G2-15 PASS 可选弃四、逐张统计两类魔法、重复手牌、免疫及代受")

func _emperor() -> void:
	for id: String in ["G2-16","M1-147","G1-83"]:
		var s := state()
		var ruler := unit(s,0,id)
		if id == "G1-83":
			ruler.copied_kings.append("M1-147")
		var target := unit(s,1,"G2-04")
		var victim := unit(s,1,"G2-60",1)
		victim.current_dp -= 2
		var safe := unit(s,1,"G2-131",2)
		assert(s.leave_field(target,s.graveyard[1],ruler,false,true))
		var choices := events(s)
		assert(labels(choices,safe.card_data.card_name).is_empty())
		assert(labels(choices,"1点").size() == 2)
		choices = pick(choices,"对方玩家")
		assert(s.player_hp[1] == 29)
		pick(choices,"敌方攻2")
		assert(victim.card_data in s.graveyard[1])
		# 双色水火的第二个击破再次允许向玩家及战魂造成伤害。
		choices = take(s,"我方玩家")
		assert(s.player_hp[0] == 29 and not labels(choices,"5点").is_empty())
		pick(choices,"不发动")
		assert(s.pending_leave_triggers.is_empty())
		if id == "G1-83": continue
		s.leave_field(ruler,s.graveyard[0],null,false,true)
		if ruler.has_element(FIRE): take(s,"对方玩家")
		assert(s.pending_leave_triggers.is_empty())
	var s := state()
	var ruler := unit(s,0,"G2-16")
	var other := unit(s,1,"G2-03")
	s.leave_field(other,s.graveyard[1],ruler,false,true)
	assert(s.pending_leave_triggers.is_empty())
	other = unit(s,1,"G2-04")
	ruler.effects_suppressed_this_turn = true
	s.leave_field(other,s.graveyard[1],ruler,false,true)
	assert(s.pending_leave_triggers.is_empty())
	ruler.effects_suppressed_this_turn = false
	other = unit(s,1,"G2-04")
	other.temporary_element = WATER
	s.leave_field(other,s.graveyard[1],ruler,false,true)
	assert(labels(events(s),"1点").is_empty())
	take(s,"不发动")
	var host := unit(s,1,"G2-50")
	assert(Groups.attach(s,host,card("G2-04")))
	s.leave_field(unit(s,1,"G2-08",2),s.graveyard[1],ruler,false,true)
	pick(take(s,"乘员1"),"不发动")
	assert(host.mounted_spirits.is_empty() and host in s.boards[1].face_up_units())
	take(s,"不发动")
	assert(s.pending_leave_triggers.is_empty())
	print("G2-16 PASS 两段触发、连锁击破、再版和复制、临时属性、附属战魂")

func _citadel() -> void:
	for mode: String in ["致死","放弃","存活","预防","免疫","代受","玩家","非战斗","空载"]:
		var s := state()
		var u := unit(s,0,"G2-34")
		if mode != "空载": assert(Groups.attach(s,u,card("G2-28")))
		s.player_hp[0] = 20
		var v := unit(s,1,"G2-04")
		if mode == "存活":
			v.current_dp = 16
			v.max_dp = 16
		if mode == "预防": u.current_ap = 0
		if mode == "免疫": v.temporary_opponent_immunity = true
		if mode == "代受": DamageResolver.set_redirect(s,1,v)
		if mode == "非战斗": DamageResolver.deal(s,v,1,u)
		else: combat(s,u,PLAYER if mode in ["玩家","代受"] else FRONT)
		if mode in ["预防","免疫","玩家","非战斗","空载"]:
			assert(s.pending_leave_triggers.is_empty(),mode)
			assert(s.player_hp[0] == 20)
			if mode == "免疫": assert(v.card_data in s.graveyard[1])
			continue
		assert(s.graveyard[1].is_empty() and s.removed[1].is_empty(),mode)
		if mode == "放弃":
			take(s,"不发动")
			assert(v.card_data in s.graveyard[1] and s.player_hp[0] == 20)
		else:
			take(s,"毒浪 · 移出")
			assert(s.removed[1] == [v.card_data] and s.player_hp[0] == 22,mode)
		assert(v not in s.boards[1].attack_slots and s.pending_leave_triggers.is_empty())
	print("G2-34 PASS 致死前的选择、存活、放弃、免疫、代受目标及玩家排除")
