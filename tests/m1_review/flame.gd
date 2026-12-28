extends "res://tests/m1_review/law.gd"

func run() -> void:
	_single_target()
	_aoe()
	_inspection()
	_wounds()
	_revival()
	_discard()
	_destroy()

func _single_target() -> void:
	for id: Variant in [6,11,"G2-06"]:
		var s := state()
		var source := put(s,id)
		var victim := put(s,25,0,1)
		var guard := put(s,15,1,1)
		var sage := put(s,20,2,1)
		var ward := put(s,21,0,1,DEF)
		ward.temporary_immunity_cost = 4
		var opts := PrintDuel.entry_options(s,source)
		var labels := str(opts.keys())
		check(id,"目标须为战魂，排除载具和对方免疫者",victim.card_data.card_name not in labels and sage.card_data.card_name not in labels and source.card_data.card_name in labels,labels)
		check(id,"按来源费用核对4费以下免疫",((ward.card_data.card_name in labels) == (card(id).id != "M1-06")),labels)
		choose(opts,guard.card_data.card_name)
		check(id,"敌方5防，刀客打3、督军打5",guard.current_dp == (2 if card(id).id == "M1-06" else 0) and (s.graveyard[1].has(card(15)) == (card(id).id != "M1-06")),guard.current_dp)
	var s := state()
	var source := put(s,6)
	var u := put(s,8,0,1)
	var opts := PrintDuel.entry_options(s,source)
	u.temporary_enemy_spirit_immunity = true
	choose(opts,u.card_data.card_name)
	check(6,"已选定后新获免疫，结算时重检",u.current_dp == 4)
	s = state()
	source = put(s,6)
	u = put(s,45,0,1)
	choose(PrintDuel.entry_options(s,source),u.card_data.card_name)
	check(6,"防止特殊伤害不等于不能成为目标，白杨护卫保持3防",u.current_dp == 3)

func _aoe() -> void:
	var s := state([19])
	var monkey := put(s,2)
	var ship := put(s,10,0,1)
	var rider := put(s,4,1,1)
	var ordinary := put(s,7,2,1)
	var protected := put(s,8,0,1,DEF)
	protected.temporary_immunity_cost = 4
	assert(Groups.attach(s,ship,rider.card_data,rider))
	var head: CardData = s.deck[1][0]
	choose(PrintDuel.entry_options(s,monkey),"飞蛇")
	check(2,"群体火焰作用于乘员和战魂，排除载具和低费免疫者",ship.current_dp == 6 and ship.mounted_spirits.is_empty() and rider.current_dp <= 0 and ordinary.current_dp == 1 and protected.current_dp == 4)
	check(19,"被展示时舍弃对方牌顶，手牌中的飞蛇保留",s.graveyard[1].has(head) and s.hand[0] == [card(19)])
	s = state([2])
	monkey = put(s,2)
	put(s,6,0,1)
	choose(choose(PrintDuel.entry_options(s,monkey),"猕猴"),"猕猴")
	check(2,"展示另一猕猴时可以给场上武侠授予突袭",monkey.temporary_piercing)

func _inspection() -> void:
	var s := state([4,3],"火火火")
	assert(PrintDuel.deploy(s,0,card(4),ATK,0,true))
	check(4,"闪现部署后仍能部署第二张战魂",not s.spirit_used(0) and PrintDuel.deploy(s,0,card(3),DEF,1,true))
	check(4,"攻击炎马有突袭，热盾有防守",card(4).has_piercing and card(3).has_defense)
	for id: Variant in [5,"G2-04"]:
		s = state()
		var u := put(s,id)
		s.deck[0] = cards([20,9,118,25])
		var inspect := PrintDuel.entry_options(s,u)
		check(id,"同意检视前不提前看见卡组",inspect.size() == 2 and "轰天火龙卷" not in str(inspect.keys()))
		var opts := choose(inspect,"检视")
		check(id,"火属性与双色含火均可被舍弃，排除水",opts.size() == 2 and "轰天火龙卷" in str(opts.keys()))
		choose(opts,"轰天火龙卷")
		check(id,"双色卡由卡组舍弃，余三张留在卡组",s.graveyard[0] == [card(118)] and s.deck[0].size() == 3 and not s.deck[0].has(card(118)))
	s = state([11])
	s.graveyard[0] = cards([3,4,5,10])
	check(11,"三张赤炎战魂加赤炎载具不达门槛",not ActionValidator.is_m1_11_special_deploy(s,0,card(11)))
	s.graveyard[0].append(card(6))
	check(11,"墓地四张赤炎战魂，无石放置并保留通常部署",PrintDuel.deploy(s,0,card(11),ATK,0,true) and not s.spirit_used(0) and s.mana_count(0) == 0)

func _wounds() -> void:
	var s := state()
	var defender := put(s,3)
	var outgoing := PrintDuel._hit(s,defender,3)
	check(3,"受伤致死仍可指定对手、自己或不发动",s.graveyard[0] == [card(3)] and outgoing.size() == 3)
	choose(outgoing,"对手")
	check(3,"只造成1点，触发出队",s.player_hp[1] == 29 and s.pending_unit_damage_triggers.is_empty())
	s = state()
	defender = put(s,3)
	choose(PrintDuel._hit(s,defender,1),"不发动")
	check(3,"可不发动，不影响玩家生命",s.player_hp == [30,30] and defender.current_dp == 2)
	for id: int in [7,14]:
		s = state()
		var source := put(s,id)
		choose(PrintDuel.entry_options(s,source),"自己")
		check(id,"可以选择自己，爆锤3点，剑侍1点",s.player_hp[0] == (27 if id == 7 else 29))
		s = state()
		source = put(s,id)
		s.used["player_opponent_immunity_1"] = true
		var targets := PrintDuel.entry_options(s,source)
		check(id,"免疫对方效果的玩家不能成为伤害目标",targets.size() == 2 and "自己" in str(targets.keys()) and "对手" not in str(targets.keys()))

func _revival() -> void:
	var s := state()
	var master := put(s,8)
	var target := put(s,4,0,1)
	var protected := put(s,15,1,1)
	protected.temporary_immunity_cost = 4
	s.graveyard[0] = cards([9,9,7])
	var opts := PrintDuel.entry_options(s,master)
	check(8,"两张奴兽分别有五个放置位置，另可不发动",opts.size() == 11 and "墓地1" in str(opts.keys()) and "墓地2" in str(opts.keys()))
	var victims := choose(opts,"防守区 2")
	check(8,"尚未指定后段目标时奴兽留墓，不能成为伤害目标",s.graveyard[0] == cards([9,9,7]) and "赤炎奴兽" not in str(victims.keys()))
	check(8,"来源4费，不可给4费以下免疫者造成伤害",protected.card_data.card_name not in str(victims.keys()))
	choose(victims,target.card_data.card_name)
	check(8,"复活一张奴兽再击破2防，保留另一张，未占部署",s.boards[0].defense_slots[1].card_data == card(9) and s.graveyard[0] == cards([9,7]) and s.graveyard[1] == [card(4)] and not s.spirit_used(0))

func _discard() -> void:
	for id: Variant in [12,"G2-07"]:
		var s := state([84],"光火")
		var source := put(s,id)
		var hand := choose(PrintDuel.entry_options(s,source),"对手")
		check(id,"先指定玩家，舍弃的手牌在效果结算时选择",s.hand[0] == [card(84)] and s.player_hp[1] == 30 and "建造" in str(hand.keys()))
		choose(hand,"建造")
		check(id,"舍弃指定手牌并引发建造，不额外消耗法力",s.graveyard[0] == [card(84)] and s.pending_leave_triggers.size() == 1 and s.mana_count(0) == 2)
		event(s,"防守区 3")
		check(id,"对方受4点，建造能从墓地进场",s.player_hp[1] == 26 and s.boards[0].defense_slots[2].card_data == card(84))
	var s := state([19])
	stones(s,"光火",1)
	s.deck[1] = cards([84,10])
	var snake := put(s,19)
	choose(choose(PrintDuel.entry_options(s,snake),"对手"),"飞蛇")
	check(19,"展示飞蛇的舍弃牌顶能触发对方建造",s.player_hp[1] == 28 and s.graveyard[1] == [card(84)] and s.pending_leave_triggers.size() == 1)
	event(s,"防守区 1")
	check(19,"被舍弃的建造由对方控制",s.boards[1].defense_slots[0].card_data == card(84))

func _destroy() -> void:
	for id: int in [23,24]:
		var s := state()
		var vehicle := put(s,id)
		var ally := put(s,4,0,1,DEF)
		fight(s,vehicle,ally)
		check(id,"空载可以攻击但战斗伤害为0，受攻战魂保留2防",ally.current_dp == 2 and s.removed[1].is_empty())
	for id: Variant in [9,23,24,75,"G2-102"]:
		var s := state()
		var u := put(s,id)
		if u.card_data.card_type == VE:
			put(s,27,1)
			activate(s,u,"搭载战魂")
		var victim := put(s,4,0,1,DEF)
		fight(s,u,victim)
		check(id,"击破敌战魂移出，不能同时进墓",s.removed[1] == [card(4)] and s.graveyard[1].is_empty())
		s = state()
		u = put(s,id)
		if u.card_data.card_type == VE:
			put(s,27,1)
			activate(s,u,"搭载战魂")
		victim = put(s,23,0,1,DEF)
		fight(s,u,victim)
		check(id,"载具被击破时正常进墓",s.graveyard[1] == [card(23)] and s.removed[1].is_empty())
