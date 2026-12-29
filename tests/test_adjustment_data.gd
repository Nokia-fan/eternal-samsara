extends SceneTree

const Response := preload("res://core/PrintResponse.gd")
const Shift := preload("res://core/PrintShift.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const DARK := Enums.Element.DARK
const FIRE := Enums.Element.FIRE
const WIND := Enums.Element.WIND
const WATER := Enums.Element.WATER
const ANY := Enums.Element.NEUTRAL

var failures := 0

func _init() -> void:
	_run.call_deferred()

func _check(condition: bool,message: String) -> bool:
	if not condition:
		printerr(message)
		failures += 1
	return condition

func _state(p: int) -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.active_player_id = p
	s.current_turn = 8
	s.current_phase = Enums.Phase.ACTION
	return s

func _unit(s: GameState,p: int,id: String,zone: Enums.ZoneType,i: int) -> UnitInstance:
	var u := UnitInstance.new(CardDatabase.get_card(id),p,i,zone)
	s.boards[p].place_unit(u,zone,i)
	return u

func _run() -> void:
	CardDatabase.initialize()
	for p in 2:
		for id: String in ["S11-C-20","S11-D24","S11C-20","S9-132","ST2-55","WD-72"]:
			_curse(p,id)
		_shift(p,"M8-39",WIND,2)
		_shift(p,"M8-62",DARK,1)
		_shift(p,"SP-32",DARK,2)
		_fees(p)
		_ants(p)
	if failures == 0: print("PASS official adjustment costs, Valkyrie shifts, Death Curse and Fire Ant Army for both seats")
	quit(int(failures != 0))

func _curse(p: int,id: String) -> void:
	var s := _state(1-p)
	var c := CardDatabase.get_card(id)
	var target := _unit(s,1-p,"M1-03",DEF,0)
	var attacker := _unit(s,1-p,"M1-04",ATK,0)
	var own_defender := _unit(s,p,"M1-04",DEF,0)
	s.hand[p].append(c)
	var colored := 3 if id == "WD-72" else 2
	s.mana_zone[p] = [DARK,DARK,ANY,ANY] if colored == 2 else [DARK,DARK,DARK,ANY]
	_check(c.card_type == Enums.CardType.SPELL and c.primary_element == DARK and not c.is_instant and c.element_cost[DARK] == colored,id+" 魔法、属性费用和瞬间")
	s.begin_priority_window(p)
	_check(not Response.options(s,p).has(c),id+" 不能在对方回合响应")
	s.pass_response_priority(p)
	s.pass_response_priority(1-p)
	s.active_player_id = p
	s.mana_zone[p].pop_back()
	_check(not Response.options(s,p,true).has(c),id+" 少一费不能施放")
	s.mana_zone[p].append(ANY)
	var choices: Dictionary = Response.options(s,p,true).get(c,{})
	_check(choices.size() == 2,id+" 只能指定双方防守区战魂")
	for label: String in choices:
		if target.card_data.card_name not in label: continue
		if not _check(s.queue_chain_effect(p,c,"hand",label,choices[label]),id+" 己方行动阶段可通常使用"): return
		_resolve(s)
		_check(target.card_data in s.graveyard[1-p] and c in s.graveyard[p],id+" 咒杀术及其目标进墓")
		_check(s.boards[1-p].attack_slots[0] == attacker and s.boards[p].defense_slots[0] == own_defender,id+" 保留其他战魂")
		return
	_check(false,id+" 没有敌方防守区目标")

func _shift(p: int,id: String,color: Enums.Element,generic: int) -> void:
	var s := _state(p)
	var c := CardDatabase.get_card(id)
	var target := _unit(s,p,"M3-59",DEF,0)
	var non_target := _unit(s,p,"M1-04",ATK,0)
	s.hand[p].append(c)
	s.mana_zone[p] = [color,ANY]
	for _n in generic - 1: s.mana_zone[p].append(ANY)
	_check(Shift.choices(s,p,c).is_empty(),id+" 少一点指定属性")
	s.mana_zone[p] = [color,color]
	for _n in generic - 1: s.mana_zone[p].append(ANY)
	_check(Shift.choices(s,p,c).is_empty(),id+" 少一点总法力")
	s.mana_zone[p].append(ANY)
	var choices := Shift.choices(s,p,c)
	if not _check(choices.size() == 1,id+" 费用满足时只指定名称含女武神的战魂"): return
	PrintDuel.resolve(choices.values()[0])
	_check(s.boards[p].defense_slots[0].card_data == c and target.card_data in s.hand[p],id+" 变幻交换")
	_check(s.boards[p].attack_slots[0] == non_target,id+" 非女武神留场")

func _fees(p: int) -> void:
	var s := _state(p)
	for id: String in ["MR-60","MR-62"]:
		var c := CardDatabase.get_card(id)
		s.mana_zone[p] = [FIRE,FIRE,FIRE]
		_check(not s.can_pay_hand(p,c),id+" 三火不够")
		s.mana_zone[p] = [FIRE,FIRE,WIND,WIND]
		_check(not s.can_pay_hand(p,c),id+" 其他法力不能替代火")
		s.mana_zone[p] = [FIRE,FIRE,FIRE,FIRE]
		_check(s.can_pay_hand(p,c),id+" 四火可支付")
	for id: String in ["M5-21","ST3-10"]:
		var c := CardDatabase.get_card(id)
		s.mana_zone[p] = [WATER]
		_check(not s.can_pay_hand(p,c),id+" 一水不够")
		s.mana_zone[p].append(WATER)
		_check(not s.can_pay_hand(p,c),id+" 两水不够")
		s.mana_zone[p].append(FIRE)
		_check(s.can_pay_hand(p,c),id+" 两水一无可支付")

func _ants(p: int) -> void:
	var s := _state(p)
	var c := CardDatabase.get_card("MR-60")
	var victim := _unit(s,p,"M1-03",ATK,0)
	var guard := _unit(s,p,"M1-04",DEF,0)
	var immune := _unit(s,p,"M1-04",DEF,1)
	var enemy := _unit(s,1-p,"M1-03",ATK,0)
	immune.temporary_own_immunity = true
	s.mana_zone[p] = [FIRE,FIRE,FIRE,FIRE]
	s.hand[p].append(c)
	var choices: Dictionary = Response.options(s,p,true).get(c,{})
	if not _check(choices.size() == 1,"火蚁大军有通常施放入口"): return
	if not _check(s.queue_chain_effect(p,c,"hand",choices.keys()[0],choices.values()[0]),"火蚁大军进连锁"): return
	_resolve(s)
	_check(victim.card_data in s.graveyard[p] and guard.card_data in s.graveyard[p],"火蚁大军破坏己方双区战魂")
	_check(s.boards[p].defense_slots[1] == immune and s.boards[1-p].attack_slots[0] == enemy,"免疫与敌方战魂留场")
	_check(s.mana_count(p,FIRE) == 6 and s.mana_count(p) == 6 and s.mana_zone[p].size() == 4,"实际破坏两张才获得两火，石区不变")
	s.next_turn()
	s.pass_response_priority(p)
	s.pass_response_priority(1-p)
	_check(s.current_turn == 9 and s.mana_count(p,FIRE) == 4,"火蚁大军额外法力回合交接后到期")

func _resolve(s: GameState) -> void:
	s.pass_response_priority(s.response_player)
	s.pass_response_priority(s.response_player)
	var item := s.pop_chain_effect()
	if _check(not item.is_empty(),"连锁必须可结算"):
		PrintDuel.resolve(item.effect)
		s.finish_chain_resolution()
