extends "res://tools/audit_adjustment_final.gd"

const Shift := preload("res://core/PrintShift.gd")

func run() -> void:
	CardDatabase.initialize()
	for p in 2:
		_shift_er(p)
		_er_scope(p)
		_resolution(p)
		_changed_controller(p)
		_s12_scope(p)
	print("DIABIEL_ER ",checked," 差异 ",failed)
	quit(1 if failed or checked != 18 else 0)

func _shift_er(p: int) -> void:
	var s := state(p)
	var er := c("AS-106")
	s.hand[p] = [er]
	unit(s,p,"S12-C02")
	reset_mana(s,p,2,6)
	var two := Shift.choices(s,p,er)
	reset_mana(s,p,3,5)
	var five := Shift.choices(s,p,er)
	reset_mana(s,p,3,6)
	var six := Shift.choices(s,p,er)
	check(p,"L275 AS-106 唯一突袭，变幻暗三无三",er.has_piercing and er.is_unique_on_field and two.is_empty() and five.is_empty() and six.size() == 1,[two.keys(),five.keys(),six.keys()])
	if not six.is_empty(): PrintDuel.resolve(six.values()[0])
	var placed: UnitInstance = s.boards[p].attack_slots[0]
	check(p,"L275 AS-106 变幻不入链",placed != null and placed.card_data == er and s.effect_chain.items.is_empty(),s.hand[p])

func _er_scope(p: int) -> void:
	var s := state(p)
	var q := 1-p
	var hero := unit(s,p,"AS-106")
	var ally := unit(s,p,"M1-07",1)
	var foe := unit(s,q,"M1-07")
	var other := unit(s,q,"M1-07",1,DEF)
	var immune := unit(s,q,"S12-C03",1)
	var vehicle := unit(s,q,"GT-30",2)
	var fragile := unit(s,q,"M1-65",2,DEF)
	var before := [hero.current_dp,ally.current_dp,immune.current_dp,vehicle.current_dp]
	var hp := foe.current_dp
	var options := PrintDuel.activation_options(s,hero)
	var played := activate(s,hero,options)
	check(p,"L275 AS-106 对方攻防两区分别受三点",played and options.size() == 1 and foe.current_dp == hp-3 and other.current_dp == hp-3 and fragile.card_data in s.graveyard[q],[options.keys(),foe.current_dp,other.current_dp,s.graveyard[q]])
	check(p,"L275 AS-106 保留己方、载具及免疫战魂",before == [hero.current_dp,ally.current_dp,immune.current_dp,vehicle.current_dp] and s.player_hp[p] == 30 and s.graveyard[p].is_empty(),before)
	check(p,"L275 AS-106 同一实例限一次",PrintDuel.activation_options(s,hero).is_empty(),s.used.keys())

func _resolution(p: int) -> void:
	var s := state(p)
	var hero := unit(s,p,"AS-106")
	var old := unit(s,1-p,"M1-07")
	var options := PrintDuel.activation_options(s,hero)
	assert(options.size() == 1)
	var action: Callable = options.values()[0]
	assert(s.queue_chain_effect(p,hero.card_data,"field",options.keys()[0],action,false,hero))
	s.leave_field(old,s.hand[1-p])
	s.leave_field(hero,s.hand[p])
	var newcomer := unit(s,1-p,"M1-07")
	var hp := newcomer.current_dp
	settle(s)
	check(p,"L275 AS-106 来源移回手后仍按结算时在场战魂处理",old.current_dp == hp and newcomer.current_dp == hp-3,[old.current_dp,newcomer.current_dp])
	PrintDuel.resolve(action)
	check(p,"L275 AS-106 旧命令不能重复扣防",newcomer.current_dp == hp-3,newcomer.current_dp)

func _changed_controller(p: int) -> void:
	var s := state(p)
	var q := 1-p
	var hero := unit(s,p,"AS-106")
	var ally := unit(s,p,"M1-07",1)
	var enemy := unit(s,q,"M1-07")
	var hp := ally.current_dp
	var options := PrintDuel.activation_options(s,hero)
	assert(s.queue_chain_effect(p,hero.card_data,"field",options.keys()[0],options.values()[0],false,hero))
	s.hand[q] = [c("M12-54")]
	var answers := play(s,q,"M12-54")
	for label: String in answers.keys():
		if hero.card_data.card_name not in label: answers.erase(label)
	assert(queue(s,q,"M12-54",answers))
	settle(s)
	check(p,"L275 AS-106 金钵夺取来源仍按原起动方结算",hero.owner_id == q and enemy.current_dp == hp-3 and ally.current_dp == hp,[hero.owner_id,enemy.current_dp,ally.current_dp])

func _s12_scope(p: int) -> void:
	var s := state(p)
	var hero := unit(s,p,"S12-C06")
	var ally := unit(s,p,"M1-07",1)
	var foe := unit(s,1-p,"M1-07")
	var hp := ally.current_dp
	var played := activate(s,hero,PrintDuel.activation_options(s,hero))
	check(p,"L275 S12-C06 保留该印双方其他战魂各三点",played and ally.current_dp == hp-3 and foe.current_dp == hp-3,[played,ally.current_dp,foe.current_dp])
