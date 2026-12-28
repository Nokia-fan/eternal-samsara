extends "res://tests/g2_review/basis.gd"
## G2-50、53、55–57。真实起动、额外放置、载具结界与单张实体离场。
const VALID := Enums.ActionResult.SUCCESS
const INVALID := Enums.ActionResult.FAIL_INVALID_TARGET

func _init() -> void:
	CardDatabase.initialize()
	_ark()
	_kid()
	_waterproof()
	_broadside()
	_shield()
	print("G2_FLEET_OK")
	quit()

func _ark() -> void:
	for id: String in ["G2-50","M1-148"]:
		var s := state()
		var tickets := card(id)
		s.hand[0] = [tickets]
		s.mana_zone[0] = [WATER,WATER,WATER,WATER,WATER,WATER]
		assert(not s.can_pay_hand(0,tickets))
		var captain := unit(s,0,"G2-49",2)
		assert(s.can_pay_hand(0,tickets) and s.hand_total(0,tickets) == 6)
		assert(PrintDuel.deploy(s,0,tickets,ATK,0))
		var host: UnitInstance = s.boards[0].attack_slots[0]
		assert(Groups.attach(s,host,captain.card_data,captain))
		assert(s.hand_total(0,tickets) == 6)
		s.removed[0] = [tickets,card("G2-03")]
		s.removed[1] = [card("G2-04"),card("G2-249")]
		activate(s,host,"无限冒险号")
		assert(host in s.boards[0].face_up_units())
		assert(resolve_top(s).is_empty())
		assert(s.removed[0].size() == 4 and host not in s.boards[0].face_up_units())
		assert(s.hand_total(0,tickets) == 9)
		end_turn(s)
		assert(s.current_phase == Enums.Phase.END_EFFECTS)
		var choices := take(s,"攻击区2")
		assert(labels(choices,"完成").is_empty() and labels(choices,"结界").size() == 2 and labels(choices,"结界对方").size() == 1)
		choices = pick(choices,"结界己方")
		assert(labels(choices,"完成").size() == 1)
		choices = pick(choices,"结界对方")
		assert(choices.is_empty())
		var back: UnitInstance = s.boards[0].attack_slots[1]
		assert(back and back.card_data.id == id and back != host)
		assert(back.mounted_spirits == [captain.card_data,card("G2-04")])
		assert(s.removed[0] == [tickets,card("G2-03")] and s.removed[1] == [card("G2-249")])
		var foreign := Groups.passenger(back,1)
		assert(foreign.owner_id == 0 and foreign.true_owner() == 1)
		s.leave_field(back,s.hand[0])
		assert(card("G2-04") in s.hand[1] and captain.card_data in s.hand[0])
	var stale := state()
	var ark := unit(stale,0,"G2-50")
	stale.removed[0] = [ark.card_data]
	activate(stale,ark,"无限冒险号")
	resolve_top(stale)
	stale.hand[0].append(stale.removed[0].pop_back())
	end_turn(stale)
	assert(stale.pending_leave_triggers.is_empty() and stale.removed[0] == [ark.card_data])
	assert(stale.boards[0].face_up_units().is_empty())
	print("G2-50 PASS 减费、起动、同号独立、跨区和原拥有者、M1-148")

func _kid() -> void:
	for mode: String in ["成功","不足水二","四费","原九费","非星舰","唯一","放弃","放置入场"]:
		var s := state()
		s.hand[1] = [card("G2-53"),card("G2-56")]
		if mode == "原九费":
			s.hand[1][1] = card("G2-50")
			unit(s,1,"G2-49",2)
		if mode == "非星舰": s.hand[1][1] = card("G2-03")
		if mode == "唯一": unit(s,1,"G2-53",2)
		s.deck[1] = [card("G2-01"),card("G2-02")]
		s.mana_zone[1] = [WATER,NEUTRAL] if mode == "不足水二" else [WATER,WATER]
		s.mana_zone[0] = [WATER,WATER,WATER,WATER,WATER,WATER]
		var opponent := card("G2-20") if mode == "四费" else card("G2-48")
		if mode == "放置入场":
			s.graveyard[0] = [opponent]
			pick(PrintDuel.placement_options(s,0,opponent,s.graveyard[0]),"攻击区1")
		else:
			s.hand[0] = [opponent]
			assert(PrintDuel.deploy(s,0,opponent,ATK,0,true))
		if mode in ["成功","放置入场"]:
			assert(s.pending_leave_triggers[0].owner_id == 1)
			take(s,"防守区2")
			var host: UnitInstance = s.boards[1].defense_slots[1]
			assert(host.card_data.id == "G2-56" and host.mounted_spirits == [card("G2-53")])
			assert(s.hand[1] == [card("G2-01"),card("G2-02")])
			assert(not s.spirit_used(1))
			assert(not labels(events(s),"永动探索号").is_empty())
			take(s,"不发动")
		elif mode == "放弃":
			take(s,"不发动")
			assert(s.hand[1].size() == 2 and s.deck[1].size() == 2)
		else:
			assert(s.pending_leave_triggers.is_empty(),mode)
	print("G2-53 PASS 对方使用或放置、原费用筛选、星舰、双条件、唯一及触发顺序")

func _waterproof() -> void:
	var s := state()
	var ship := unit(s,1,"G2-55")
	var rival := unit(s,0,"G2-55")
	assert(Groups.attach(s,ship,card("G2-53")))
	var rider := Groups.passenger(ship,0)
	for target: UnitInstance in [ship,rider]:
		assert(not target.allows_effect(0,card("G2-04")))
		assert(not target.allows_effect(1,card("G2-04")))
		assert(target.allows_effect(0,card("G2-60")) and target.allows_effect(1,card("G2-200")) == false)
	assert(ActionValidator.can_declare_attack(s,rival,FRONT,0) == INVALID)
	s.boards[1].move_between_zones(ship,DEF,2)
	assert(ship.allows_effect(0,card("G2-04")) and rider.allows_effect(1,card("G2-04")))
	assert(ActionValidator.can_declare_attack(s,rival,GUARD,2) == VALID)
	unit(s,1,"G2-48",1)
	# 项目护卫优先，保留与卡面第二段相冲突的反例。
	assert(ActionValidator.can_declare_attack(s,rival,FRONT,1) == Enums.ActionResult.FAIL_GUARD_BLOCKED)
	assert(ActionValidator.can_declare_attack(s,rival,PLAYER,0) == Enums.ActionResult.FAIL_GUARD_BLOCKED)
	s.boards[1].move_between_zones(ship,ATK,2)
	ship.effects_suppressed_this_turn = true
	assert(ActionValidator.can_declare_attack(s,rival,FRONT,2) == VALID)
	assert(rider.allows_effect(0,card("G2-04")))
	print("G2-55 PASS 攻防切换、组群、双色、自方、失效及护卫冲突")

func _broadside() -> void:
	var s := state()
	var ship := unit(s,0,"G2-56")
	var rider := unit(s,0,"G2-51",2)
	var target := unit(s,1,"G2-60")
	var same := unit(s,1,"G2-60",1)
	var enemy := unit(s,1,"G2-50",2)
	assert(not Groups.attach(s,ship,card("G2-04")))
	assert(s.pending_leave_triggers.is_empty())
	assert(Groups.attach(s,ship,rider.card_data,rider))
	assert(labels(events(s),"敌方攻").size() == 3)
	take(s,"敌方攻1")
	assert(target.current_dp == 2 and target.card_data.subtypes.is_empty())
	assert(same.current_dp == 7 and not same.card_data.subtypes.is_empty())
	assert(not target.allows_effect(0,ship.card_data) and not target.allows_effect(1,same.card_data))
	assert(target.allows_effect(0,card("G2-249")))
	assert(Groups.attach(s,ship,card("G2-53")))
	assert(labels(events(s),"敌方攻1").is_empty())
	take(s,"敌方攻3")
	assert(enemy.current_dp == 5 and enemy.card_data.subtypes.is_empty())
	s.leave_field(enemy,s.hand[1])
	assert(card("G2-50") in s.hand[1] and "机械" in card("G2-50").subtypes)
	end_turn(s)
	assert(target.card_data == same.card_data and target.allows_effect(0,ship.card_data))
	var denied := state()
	ship = unit(denied,0,"G2-56")
	target = unit(denied,1,"G2-73")
	assert(Groups.attach(denied,ship,card("G2-53")))
	take(denied,"5点")
	assert(target.current_dp == 1 and not target.card_data.subtypes.is_empty())
	print("G2-56 PASS 真实搭载、伤害、同号隔离、免疫、回手与回合清理、护盾全防")

func _shield() -> void:
	var s := state()
	var ship := unit(s,0,"G2-57")
	var other := unit(s,0,"G2-50",1)
	var fish := unit(s,0,"G2-35",2)
	var attacker := unit(s,1,"G2-04")
	assert(s.boards[0].shield_value_for(ship) == 3)
	assert(s.boards[0].shield_value_for(other) == 6)
	assert(s.boards[0].shield_value_for(fish) == 0)
	s.apply_damage_to_player(0,3)
	assert(s.player_hp[0] == 27)
	assert(Groups.attach(s,ship,card("G2-51")))
	s.apply_damage_to_player(0,3)
	assert(s.player_hp[0] == 27)
	assert(DamageResolver.hit(s,0,5,attacker,false).amount == 0)
	assert(DamageResolver.hit(s,0,5,attacker,true).amount == 5)
	assert(DamageResolver.hit(s,0,5,attacker,false,false,true).amount == 5)
	ship.effects_suppressed_this_turn = true
	assert(DamageResolver.hit(s,0,5,attacker,false).amount == 5)
	assert(s.boards[0].shield_value_for(other) == 3)
	print("G2-57 PASS 机械与非机械、空载与有乘员、特殊伤害与战斗伤害、护盾叠加")
