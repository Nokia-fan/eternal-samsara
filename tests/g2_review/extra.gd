extends "res://tests/g2_review/basis.gd"
## 601.3–4、802.7、815、826、924。检验真实区域变化和回合状态。
const Extra := preload("res://core/G2Extra.gd")

func _init() -> void:
	CardDatabase.initialize()
	_woods()
	_revive()
	_defense()
	_grey()
	_wards()
	print("G2_EXTRA_OK")
	quit()

func _scene(id: String) -> GameState:
	var s := state()
	s.extra_deck[0] = [card(id)]
	s.mana_zone[0] = [EARTH,EARTH,FIRE]
	if id == "G2-93": s.mana_zone[0].append(WIND)
	if id == "G2-151": s.mana_zone[0] = [DARK,DARK,EARTH,LIGHT]
	return s

func _extra(s: GameState) -> Dictionary:
	return PrintDuel.zone_activation_options(s,0,s.extra_deck[0][0],"extra")

func _woods() -> void:
	for id: String in ["G2-93","G2-94"]:
		for mode: String in ["手墓","两手","两墓","少费","少地","缺牌","锁墓","封印三","满区","替空位","失效材料","乘员","唯一","异印"]:
			var s := _scene(id)
			var a := card("G2-79" if id == "G2-93" else "G2-76")
			var b := card("G2-75" if id == "G2-93" else "G2-77")
			if mode == "异印":
				a = card("M1-46" if id == "G2-93" else "M2-36")
				b = card("M1-45" if id == "G2-93" else "M3-52")
			s.hand[0] = [a]
			s.graveyard[0] = [b]
			match mode:
				"两手":
					s.hand[0].push_front(b)
					s.graveyard[0] = []
				"两墓":
					s.hand[0] = []
					s.graveyard[0].push_front(a)
				"少费": s.mana_zone[0].pop_back()
				"少地": s.mana_zone[0][0] = DARK
				"缺牌": s.graveyard[0] = [a]
				"锁墓": unit(s,0,"G2-39")
				"封印三": s.used["g2_seal_iii_0"] = true
				"唯一": unit(s,0,id)
				"满区","替空位":
					for j in 3:
						unit(s,0,"G2-04",j)
						unit(s,0,b.id if j == 1 and mode == "替空位" else "G2-04",j,DEF)
					if mode == "替空位": s.graveyard[0] = []
				"乘员":
					s.hand[0] = []
					assert(Groups.attach(s,unit(s,0,"G2-50"),a))
			var options := _extra(s)
			if mode in ["少费","少地","缺牌","锁墓","封印三","满区","唯一"]:
				assert(options.is_empty(),id+mode)
				continue
			assert(options.size() == 1 and labels(options,a.card_name).size() == 1,id+mode)
			var action: Callable = options.values()[0]
			assert(EffectChain.is_immediate_rule(action))
			var step := EffectChain.additional_choices(action)
			var slots := pick(step,b.card_name)
			assert(s.removed[0].is_empty() and s.extra_deck[0].size() == 1)
			if mode == "替空位": assert(slots.size() == 1)
			if mode == "失效材料": s.graveyard[0].clear()
			pick(slots,"防守区2")
			if mode == "失效材料":
				assert(s.extra_deck[0].size() == 1 and s.hand[0] == [a] and s.removed[0].is_empty())
				continue
			var placed: UnitInstance = s.boards[0].defense_slots[1]
			assert(placed and placed.card_data == card(id) and placed.entered_turn == s.current_turn,id+mode)
			assert(s.removed[0] == [a,b] and s.extra_deck[0].is_empty())
			assert(s.hand[0].is_empty() and s.graveyard[0].is_empty())
			assert(not s.spirit_used(0) and s.pending_leave_triggers.is_empty(),id+mode)
			if id == "G2-94": assert(Groups.own_defenses(placed) == 2)
			if mode == "乘员": assert(s.boards[0].attack_slots[0].mounted_spirits.is_empty())
		print(id+" PASS 三区选材、异印、手牌或墓地各两张、乘员、满区腾位、失效、费用与唯一条件")

func _revive() -> void:
	for mode: String in ["战破","效破","取消","己方","任务移除","没送墓","无木灵","旧副本","封墓","失效","额外木灵"]:
		var s := state()
		var c := card("G2-93")
		var u := unit(s,0,c.id,0,DEF)
		var other := unit(s,1,"G2-105")
		var wood := card("G2-75")
		s.graveyard[0] = [c]
		s.removed[0] = [card("G2-04"),wood]
		match mode:
			"无木灵": s.removed[0] = [card("G2-04")]
			"额外木灵": s.removed[0] = [card("G2-94")]
			"封墓": unit(s,0,"G2-39",1)
			"失效": u.effects_suppressed_this_turn = true
		match mode:
			"战破":
				s.active_player_id = 1
				combat(s,other,GUARD)
			"己方": assert(s.leave_field(u,s.graveyard[0],null,false,true,0))
			"任务移除": assert(s.leave_field(u,s.graveyard[0],null,false,false,1))
			"没送墓": assert(s.leave_field(u,s.removed[0],other,false,true,1))
			_: assert(s.leave_field(u,s.graveyard[0],other,false,true,1))
		if mode in ["己方","任务移除","没送墓","无木灵","封墓","失效","额外木灵"]:
			assert(events(s).is_empty(),mode)
			continue
		assert(s.graveyard[0].size() == 2 and labels(events(s),"白杨").size() == 1,mode)
		if mode == "取消":
			take(s,"不发动")
			assert(s.graveyard[0].size() == 2 and s.deck[0].is_empty())
			continue
		var options := take(s,"白杨")
		if mode == "旧副本":
			assert(s.move_card_to_removed(0,s.graveyard[0][1],"graveyard",1))
			pick(options,"攻击区3")
			assert(s.boards[0].attack_slots[2] == null and s.deck[0].is_empty())
			continue
		pick(options,"攻击区3")
		assert(s.boards[0].attack_slots[2].card_data.id == c.id and s.graveyard[0] == [c])
		assert(s.deck[0] == [wood] and s.removed[0] == [card("G2-04")])
	print("G2-93 PASS 对方战破或效果破坏且确实送墓，选择木灵回底，旧副本、非破坏、己方、墓地锁及取消")

func _defense() -> void:
	for mode: String in ["两次","失去木灵","失去战魂","自身离场","保护回合","交换对照","免疫"]:
		var s := state()
		var c := card("G2-94")
		var u := unit(s,0,c.id)
		var t := unit(s,0,"G2-131" if mode == "免疫" else "G2-60",1)
		var material := card("G2-76")
		s.removed[0] = [material,card("G2-04"),card("G2-77"),card("G2-75")]
		var source := card("M8-51")
		if mode == "交换对照":
			assert(not DamageResolver.deal(s,t,1))
			assert(PrintDuel.exchange_stats_this_turn(s,0,source,t))
			assert(t.current_ap == 7 and t.max_dp == 3 and t.current_dp == 2)
			end_turn(s)
			assert(t.current_ap == 3 and t.max_dp == 7)
			continue
		for n in (2 if mode == "两次" else 1):
			var choices := PrintDuel.activation_options(s,u)
			assert(choices.size() == 3-n and labels(choices,"火云").is_empty())
			var next := EffectChain.additional_choices(choices.values()[0])
			if mode == "免疫":
				assert(labels(next,"己方攻2").is_empty() and not labels(next,"己方攻1").is_empty())
				break
			var label := labels(next,"己方攻2")[0]
			assert(s.queue_chain_effect(0,c,"field",label,next[label],false,u))
			if mode == "失去木灵": s.removed[0].erase(material)
			if mode == "失去战魂": assert(s.leave_field(t,s.hand[0]))
			if mode == "自身离场": assert(s.leave_field(u,s.graveyard[0]))
			resolve_top(s)
			if mode == "失去木灵":
				assert(s.deck[0].is_empty() and not t.temporary_stat_exchange_blocked and t.max_dp == 7)
				continue
			assert(s.deck[0][0] == material)
			if mode == "失去战魂":
				assert(t.max_dp == 7 and not t.temporary_stat_exchange_blocked)
				continue
			assert(t.max_dp == 17+10*n and t.current_ap == 3 and t.temporary_stat_exchange_blocked)
			assert(not PrintDuel.exchange_stats_this_turn(s,0,source,t))
		if mode == "两次": assert(PrintDuel.activation_options(s,u).is_empty() and s.deck[0].size() == 2)
		if mode == "保护回合":
			end_turn(s)
			assert(t.max_dp == 7 and not t.temporary_stat_exchange_blocked)
			assert(PrintDuel.exchange_stats_this_turn(s,0,source,t))
	print("G2-94 PASS 两次起动、回底、叠加、防御上限、交换拦截与回合失效、移出区或战区丢失及来源离场")

func _grey() -> void:
	for mode: String in ["两张","三张","无暗二","少石","同名","仅两位","唯一冲突","锁墓","封印三","末选前丢失","只选两张"]:
		var s := _scene("G2-151")
		var a := card("G2-153")
		var b := card("G2-154")
		var d := card("G2-148")
		s.graveyard[0] = [a,b,card("G2-04"),card("M2-67")]
		match mode:
			"三张","只选两张": s.graveyard[0].append(d)
			"少石": s.mana_zone[0].pop_back()
			"无暗二": s.mana_zone[0][0] = WATER
			"同名": s.graveyard[0].erase(b)
			"仅两位":
				for j in 3: unit(s,0,"G2-04",j)
				unit(s,0,"G2-04",0,DEF)
			"唯一冲突": unit(s,0,b.id,2)
			"锁墓": unit(s,0,"G2-39")
			"封印三": s.used["g2_seal_iii_0"] = true
		var choices := _extra(s)
		if mode in ["少石","无暗二","同名","仅两位","唯一冲突","锁墓","封印三"]:
			assert(choices.is_empty(),mode)
			continue
		var second := pick(choices,"墓地1")
		assert(labels(second,"墓地4").is_empty() and labels(second,"完成").is_empty())
		var follow := pick(second,"墓地2")
		if mode == "三张":
			assert(not labels(follow,"完成").is_empty())
			follow = pick(follow,"墓地5")
			s.deck[0] = [card("G2-04"),card("G2-155")]
		var seats := pick(follow,"完成")
		seats = pick(seats,"防守区1")
		assert(seats.size() == 5 and labels(seats,"防守区1").is_empty())
		seats = pick(seats,"攻击区2")
		if mode == "三张": seats = pick(seats,"防守区3")
		assert(s.boards[0].face_up_units().is_empty())
		if mode == "末选前丢失": s.graveyard[0].erase(a)
		pick(seats,"攻击区1")
		if mode == "末选前丢失":
			assert(s.boards[0].face_up_units().is_empty() and s.extra_deck[0].size() == 1)
			continue
		var punk: UnitInstance = s.boards[0].defense_slots[0]
		assert(punk.card_data.id == "G2-151" and s.extra_deck[0].is_empty())
		assert(s.boards[0].attack_slots[1].card_data == a and not s.spirit_used(0))
		var remain := [card("G2-04"),card("M2-67")]
		if mode == "只选两张": remain.append(d)
		assert(s.graveyard[0] == remain)
		for u: UnitInstance in s.boards[0].face_up_units():
			assert("吸血鬼" in u.card_data.subtypes)
			assert(not u.allows_effect(1,card("G2-05"),false,"automatic"))
			assert(not u.allows_effect(1,card("G2-05"),false,"trigger"))
			assert(u.allows_effect(1,card("G2-05"),false,"activation"))
			assert(u.allows_effect(0,card("G2-05"),false,"trigger"))
		if mode == "三张":
			assert(s.boards[0].attack_slots[0].card_data == d)
			assert(not s.pending_leave_triggers.is_empty())
			take(s,"不发动")
		assert(s.leave_field(punk,s.graveyard[0]))
		assert(s.boards[0].attack_slots[1].allows_effect(1,card("G2-05"),false,"trigger"))
	print("G2-151 PASS 不同名灰瞳下限、额外同进三或四张、空间与墓地限制、进场触发和自动触发免疫")

func _wards() -> void:
	var s := state()
	var punk := unit(s,0,"G2-151")
	var grey := unit(s,0,"G2-149",1)
	var human := unit(s,0,"G2-79",2)
	assert(s.boards[1].place_magic(card("G2-191"),0))
	s.mana_zone[1] = [EARTH]
	s.refresh_print_effects()
	assert(grey.can_defend() and not human.can_defend())
	var bird := unit(s,1,"G2-09")
	assert(s.leave_field(bird,s.graveyard[1],null,false,true,0))
	var choices := events(s)
	assert(labels(choices,"云松").size() == 1 and labels(choices,"血影").is_empty() and labels(choices,"庞克").is_empty())
	pick(choices,"不发动")
	assert(s.leave_field(punk,s.removed[0]))
	s.refresh_print_effects()
	assert(not grey.can_defend())
	var other := unit(s,1,"G2-09")
	assert(s.leave_field(other,s.graveyard[1],null,false,true,0))
	take(s,"血影")
	assert(grey.card_data in s.graveyard[0])
	print("G2-151 PASS 实际万物归元阵和火凤自动与触发免疫，庞克离场后恢复适用")
