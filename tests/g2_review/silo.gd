extends "res://tests/g2_review/basis.gd"

func _init() -> void:
	CardDatabase.initialize()
	_crossbones()
	_shoot()
	_aim()
	_thunder()
	print("G2_SILO_OK")
	quit()

func _crossbones() -> void:
	for mode: String in ["达标","缺地","五费","移走"]:
		var s := state()
		var u := unit(s,0,"G2-95")
		var foe := unit(s,1,"G2-61" if mode == "五费" else "G2-60")
		var shield := unit(s,1,"G2-71",1)
		s.mana_zone[0] = [EARTH,WATER] if mode == "缺地" else [EARTH,EARTH]
		if mode in ["五费","缺地"]:
			assert(PrintDuel.activation_options(s,u).is_empty(),mode)
			continue
		DamageResolver.set_redirect(s,shield,foe)
		assert(DamageResolver.hit(s,shield,4,u,true).target == foe)
		activate(s,u,"十字骷髅")
		if mode == "移走": assert(s.leave_field(foe,s.hand[1]))
		resolve_top(s)
		if mode == "移走":
			assert(u.current_ap == 4 and u.current_dp == 4 and not u.temporary_unpreventable)
			continue
		assert(u.current_ap == 14 and u.max_dp == 14)
		assert(not u.allows_effect(1,card("G2-04")) and not u.allows_effect(0,card("G2-04")))
		assert(not u.allows_effect(1,card("G2-253")) and not u.allows_effect(0,card("G2-205")))
		assert(u.allows_effect(1,card("G2-03")) and u.allows_effect(1,card("G2-04"),true))
		assert(DamageResolver.hit(s,shield,4,u,true).received_by(shield) == 4)
		assert(not DamageResolver.deal(s,u,1))
		activate(s,u,"十字骷髅")
		resolve_top(s)
		assert(u.current_ap == 14 and u.max_dp == 14 and u.current_dp == 13)
		assert(PrintDuel.activation_options(s,u).is_empty())
		end_turn(s)
		assert(u.current_ap == 4 and u.max_dp == 4 and u.allows_effect(1,card("G2-04")))
		assert(not u.temporary_untransferable and not u.temporary_unpreventable)
	print("G2-95 PASS 地二、敌方六费、响应移走、攻防变更保留伤害、两次限制、免疫与不可代受")

func _shoot() -> void:
	for mode: String in ["命中","防止","离场","代受","玩家"]:
		var s := state()
		var u := unit(s,0,"G2-96")
		var foe := unit(s,1,"G2-03")
		var other := unit(s,1,"G2-60",1)
		unit(s,1,"G2-55",2)
		if mode == "代受": DamageResolver.set_redirect(s,foe,other)
		if mode == "玩家": DamageResolver.set_redirect_to_owner(s,foe)
		if mode == "防止": foe.temporary_prevent_all_damage = true
		var choices := PrintDuel.activation_options(s,u)
		assert(choices.size() == 2 and labels(choices,"踏浪号").is_empty())
		activate(s,u,"敌方攻1")
		if mode == "离场": assert(s.leave_field(foe,s.hand[1]))
		resolve_top(s)
		var success := mode in ["命中","代受","玩家"]
		assert(u.temporary_activation_immunity == success,mode)
		assert(foe.temporary_activation_immunity == (mode == "命中"))
		assert(other.temporary_activation_immunity == (mode == "代受"))
		assert(s.player_hp[1] == (27 if mode == "玩家" else 30))
		if mode == "命中":
			var more := PrintDuel.activation_options(s,u)
			assert(more.size() == 1 and labels(more,"敌方攻2").size() == 1)
			activate(s,u,"敌方攻2")
			resolve_top(s)
			assert(foe.current_dp == 3 and other.current_dp == 4)
			unit(s,1,"G2-04",0,DEF)
			assert(PrintDuel.activation_options(s,u).is_empty())
	print("G2-96 PASS 战魂及载具、宇际踏浪号过滤、伤害转移、防止及目标离场、起动两次")

func _aim() -> void:
	var s := state()
	var u := unit(s,0,"G2-96")
	var ally := unit(s,0,"G2-71",1,DEF)
	var foe := unit(s,1,"G2-60")
	var magic := card("G2-205")
	assert(s.boards[0].place_magic(magic,0))
	s.boards[0].deploy_formation(card("G2-257"))
	var top := card("G2-04")
	s.deck[0] = [top,top]
	s.add_stone(0,top)
	var old_serial := s.stone_id(0,0)
	activate(s,u,"敌方攻1")
	resolve_top(s)
	s.add_stone(0,top)
	assert(s.boards[0].place_magic(card("G2-203"),1))
	var later := unit(s,0,"G2-04",1)
	var inspect := func() -> Dictionary:
		var c := card("G2-04")
		assert(not ally.allows_effect(0,c) and not ally.allows_effect(1,c))
		assert(not foe.allows_effect(0,c) and not foe.allows_effect(1,c))
		assert(later.allows_effect(1,c))
		assert(s.player_immune_to(0,0) and s.player_immune_to(0,1) and not s.player_immune_to(1,0))
		assert(s.deck_immune_to_activation(0))
		PrintDuel._put_top_into_mana(s,0)
		assert(s.deck[0].size() == 2 and s.stones[0].size() == 2)
		assert(not s.can_target_stone(0,old_serial,1) and s.can_target_stone(0,s.stone_id(0,1),1))
		assert(Magic.entries(s,0,true,c,true).size() == 1 and Magic.entries(s,0,true,c,false).size() == 1)
		assert(not preload("res://core/Formations.gd").move_by_effect(s,0,1,true))
		assert(ally.can_defend() and ally.allows_effect(1,c,false,"defense"))
		return {}
	s.with_effect_scope("activation",1,inspect)
	assert(not s.player_immune_to(0,1) and not s.deck_immune_to_activation(0))
	assert(ally.allows_effect(1,top,false,"trigger") and foe.allows_effect(1,top,false,"spell"))
	assert(s.boards[0].remove_magic(0) == magic and s.boards[0].place_magic(magic,0))
	s.with_effect_scope("activation",1,func() -> Dictionary:
		assert(Magic.entries(s,0,true,top,true).size() == 2)
		return {})
	end_turn(s)
	assert(not ally.temporary_activation_immunity and not foe.temporary_activation_immunity)
	assert(ally.allows_effect(1,top,false,"activation"))
	print("G2-96 PASS 双方起动、场上与后入场区分、卡组、玩家、魔法位、石、阵型、防守例外及回合清理")

func _thunder() -> void:
	for mode: String in ["命中","初伤","响应受伤","护盾","代受"]:
		var s := state()
		var u := unit(s,0,"G2-105")
		var foe := unit(s,1,"G2-96" if mode == "护盾" else "G2-60")
		var other := unit(s,1,"G2-15",1)
		unit(s,1,"G2-03",2)
		if mode == "代受": DamageResolver.set_redirect(s,foe,other)
		if mode == "初伤": DamageResolver.deal(s,foe,1)
		var choices := PrintDuel.activation_options(s,u)
		assert(labels(choices,"敌方攻3").is_empty())
		if mode == "初伤":
			assert(labels(choices,"敌方攻1").is_empty())
			continue
		activate(s,u,"敌方攻1")
		if mode == "响应受伤": DamageResolver.deal(s,foe,1)
		resolve_top(s)
		assert(PrintDuel.activation_options(s,u).is_empty())
		if mode == "响应受伤":
			assert(foe.current_dp == 6 and foe.temporary_immunity_cost == -1)
		elif mode == "护盾":
			assert(foe.current_dp == 4 and foe.temporary_immunity_cost == -1)
			assert(DamageResolver.hit(s,foe,3,u,true).received_by(foe) == 3)
			assert(DamageResolver.hit(s,foe,3,u,false).received_by(foe) == 0)
		else:
			var t := other if mode == "代受" else foe
			assert(t.current_dp == (4 if mode == "代受" else 1))
			assert(not t.allows_effect(1,card("G2-60")) and not t.allows_effect(0,card("G2-60")))
			assert(t.allows_effect(0,u.card_data))
			end_turn(s)
			assert(t.allows_effect(0,card("G2-60")))
	print("G2-105 PASS 未受伤及响应复核、神圣伤害按防御减一、六费免疫、代受和仅战斗穿盾")
