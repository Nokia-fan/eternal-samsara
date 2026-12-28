extends "res://tests/g2_review/basis.gd"
## 303.2、601.4、802.6–7、918.1。驾驶员和圣骸同在场上，换区不发生第二次进场。
func _init() -> void:
	CardDatabase.initialize()
	_pilot()
	_sword()
	_kevin()
	print("G2_PILOTS_OK")
	quit()

func _pilot() -> void:
	for id: String in ["G2-97","G2-99","G2-100","G2-101","G2-109"]:
		for mode: String in ["换防","原位","同名","响应","失效","石免疫","中途免疫","乘员"]:
			var s := state()
			var u := unit(s,0,id)
			var ally := unit(s,0,"G2-98" if mode == "同名" else "G2-50",1)
			var target := card("G2-98")
			if mode == "乘员": assert(Groups.attach(s,ally,u.card_data,u))
			if mode == "失效": u.effects_suppressed_this_turn = true
			s.add_stone(0,card("G2-105"))
			s.add_stone(0,target)
			s.add_stone(0,card("G2-04"))
			var serial := s.stone_id(0,1)
			if mode == "石免疫": s.used["g2_aim_stone:%d" % serial] = true
			var choices := PrintDuel.activation_options(s,ally if mode == "乘员" else u)
			if mode in ["同名","失效","石免疫","乘员"]:
				assert(labels(choices,"换装").is_empty(),id+" "+mode)
				continue
			assert(labels(choices,"换装").size() == 5 and labels(choices,"真破苍").is_empty())
			activate(s,u,"攻击区1" if mode == "原位" else "防守区3")
			if mode == "响应":
				assert(s.take_stone(0,1) == target)
				s.add_stone(0,target)
			if mode == "中途免疫": s.used["g2_aim_stone:%d" % serial] = true
			resolve_top(s)
			assert(not s.has_placed_mana_this_turn and not s.spirit_used(0))
			if mode in ["响应","中途免疫"]:
				assert(s.boards[0].attack_slots[0] == u and target in s.stones[0] and s.stones[0].size() == 3)
				assert(labels(PrintDuel.activation_options(s,u),"换装").is_empty())
				continue
			var result: UnitInstance = s.boards[0].attack_slots[0] if mode == "原位" else s.boards[0].defense_slots[2]
			assert(result and result.card_data == target and s.stone_index(0,serial) == -1)
			assert(s.stones[0] == [card("G2-105"),card("G2-04"),u.card_data])
			assert(s.mana_zone[0] == [LIGHT,FIRE,LIGHT] and s.pending_leave_triggers.is_empty())
		print(id," PASS 指定圣骸石、原位和换位，场上唯一、免疫和移出后同名石，乘员不能自行换区")

func _sword() -> void:
	for mode: String in ["战区","法力区","墓地","乘员","石免疫","封墓","不可移动","响应"]:
		var s := state()
		var c := card("G2-100")
		var pilot := unit(s,0,c.id)
		var host := unit(s,0,"G2-50",1)
		var target := unit(s,0,"G2-106",2)
		unit(s,1,"G2-106")
		s.add_stone(0,c)
		s.graveyard[0] = [c]
		if mode == "乘员": assert(Groups.attach(s,host,target.card_data,target))
		if mode == "石免疫": target.temporary_stone_immunity = true
		if mode == "封墓": assert(s.boards[1].place_magic(card("G2-201"),0))
		if mode == "不可移动": target.cannot_be_moved_by_card_effect_this_turn = true
		if mode == "响应":
			s.add_stone(0,card("G2-98"))
			activate(s,pilot,"换装")
			assert(not s.pass_response_priority(1))
			var offers := RESPONSE.activated_effect_options(s,0)
			assert(offers.any(func(e: Dictionary) -> bool: return e.source == "field" and e.source_unit == pilot and not labels(e.options,"移回手牌").is_empty()))
		var field := PrintDuel.activation_options(s,pilot)
		var stone := PrintDuel.stone_options(s,0,0)
		var grave := PrintDuel.zone_activation_options(s,0,c,"graveyard")
		assert(PrintDuel.zone_activation_options(s,0,c,"hand").is_empty())
		assert(PrintDuel.zone_activation_options(s,0,c,"removed").is_empty())
		if mode == "不可移动":
			assert(field.is_empty() and stone.is_empty() and grave.is_empty())
			continue
		assert(labels(field,"移回手牌").size() == 1)
		assert(stone.is_empty() == (mode == "石免疫"))
		assert(grave.is_empty() == (mode == "封墓"))
		var options := grave if mode == "墓地" else (stone if mode == "法力区" else field)
		var title := labels(options,"移回手牌")[0]
		assert(EffectChain.is_immediate_rule(options[title]))
		pick(options,"移回手牌")
		assert(s.hand[0] == [target.card_data] and s.boards[1].face_up_units().size() == 1)
		assert(host.mounted_spirits.is_empty() and host in s.boards[0].face_up_units())
		assert(s.has_priority(0) and s.effect_chain.items.size() == (1 if mode == "响应" else 0))
		s.hand[0].clear()
		unit(s,0,"G2-106",2)
		assert(labels(PrintDuel.activation_options(s,pilot),"移回手牌").is_empty())
		assert(PrintDuel.stone_options(s,0,0).is_empty() and PrintDuel.zone_activation_options(s,0,c,"graveyard").is_empty())
		if mode == "响应":
			resolve_top(s)
			assert(s.boards[0].attack_slots[0].card_data == card("G2-98"))
	print("G2-100 PASS 战区、法力石、墓地共用一次，真实立即规则、乘员、免疫、失效及连锁保留")

func _enemy_menu(s: GameState, enemy: UnitInstance) -> Dictionary:
	assert(s.begin_priority_window(enemy.owner_id))
	var options := PrintDuel.activation_options(s,enemy)
	s.finish_chain_resolution()
	assert(not options.is_empty())
	return options

func _kevin() -> void:
	var s := state()
	var thunder := unit(s,0,"G2-105")
	var pilot := unit(s,0,"G2-101",1)
	s.add_stone(0,card("G2-98"))
	var enemy := unit(s,1,"G2-96")
	assert(labels(_enemy_menu(s,enemy),"真破苍").is_empty())
	activate(s,pilot,"防守区3")
	resolve_top(s)
	assert(s.stones[0] == [pilot.card_data])
	assert(not thunder.allows_effect(1,enemy.card_data,false,"trigger"))
	assert(labels(_enemy_menu(s,enemy),"真破苍").is_empty())
	assert(thunder.allows_effect(1,card("G2-220"),false,"spell"))
	assert(thunder.allows_effect(0,enemy.card_data,false,"activation"))
	s.graveyard[0] = [s.take_stone(0,0)]
	assert(labels(_enemy_menu(s,enemy),"真破苍").size() == 1)
	print("G2-101 PASS 在场及作石时真破苍雷免疫敌方触发、起动，普通魔法、己方与凯文落墓另判")
