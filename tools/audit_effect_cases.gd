extends "res://tools/audit_priority_rules.gd"

## 与 docs/rules/official_adjustments_audit.md 的选定条目对照。差异返回 1，检查未跑全返回 2。
const DEATH := ["S11-C-20","S11-D24","S11C-20","S9-132","ST2-55","WD-72"]
const RIVALS := ["QX-74","S8-90","P1-83","SP-40"]

func run() -> void:
	CardDatabase.initialize()
	seed(357)
	for p in 2:
		empty_deck(p)
		for id: String in DEATH:
			for response in [false,true]: test_spell(p,id,response)
		for id: String in RIVALS: return_stone(p,id)
		two_enemies(p)
		wolf(p)
		seven_stones(p)
		observe_lock(p)
		costs(p)
		shifts(p)
		control_cards(p)
	control_data()
	print("CASES ",checked," 差异 ",failed)
	quit(2 if checked != 101 else (1 if failed else 0))

func empty_deck(p: int) -> void:
	for mode: String in ["双空","牌库余一","墓地余一","无圣域"]:
		var s := state(p)
		s.deck[p].clear()
		if mode == "牌库余一": s.deck[p].append(c("M1-04"))
		if mode == "墓地余一": s.graveyard[p].append(c("M1-04"))
		if mode != "无圣域": assert(s.boards[p].add_magic(c("M5-80")))
		s.start_turn()
		var before_draw := s.is_game_over and s.winner_id == p
		TurnSteps.pass_start(s)
		var expected := p if mode == "双空" else (-1 if mode == "牌库余一" else 1-p)
		var ok: bool = s.winner_id == expected and s.is_game_over == (expected >= 0)
		if mode == "牌库余一": ok = ok and s.hand[p] == [c("M1-04")]
		# 双空情况下胜者必须是圣域持有者。对照验证正常抽牌和抽空败北。
		if mode == "双空": ok = ok and before_draw and s.hand[p].is_empty()
		check(p,"L357 M5-80 "+mode,ok,["胜方",s.winner_id,"打开窗口前获胜",before_draw])

func test_spell(p: int,id: String,response: bool) -> void:
	var s := state(1-p if response else p)
	var target := unit(s,1-p,"M1-65",0,DEF)
	s.hand[p] = [c(id)]
	if response: assert(s.begin_priority_window(p))
	var opts: Dictionary = Responses.options(s,p,not response).get(c(id),{})
	var entered := queue(s,p,id,opts)
	if entered: settle(s)
	var destroyed := target not in s.boards[1-p].face_up_units() and s.graveyard[1-p] == [c("M1-65")]
	var ok: bool = opts.is_empty() and not destroyed if response else entered and destroyed
	if not response: ok = ok and c(id).card_type == Enums.CardType.SPELL and s.graveyard[p] == [c(id)]
	check(p,"L578 "+id+(" 对方窗口" if response else " 我方使用"),ok,[TYPES_FOR_LOG[c(id).card_type],opts.size(),entered,destroyed])

const TYPES_FOR_LOG := ["战魂","载具","魔法","持续魔法","阵型","法力石"]

func return_stone(p: int,id: String) -> void:
	var s := state(p)
	s.hand[p] = [c(id)]
	unit(s,p,"M1-65")
	var before := s.stones[p].size()
	var entered := queue(s,p,id,Responses.options(s,p,true).get(c(id),{}))
	if entered: settle(s)
	var charged: bool = entered and s.stones[p].size() == before+1 and s.stones[p].back() == c("M1-65")
	TurnSteps.end_turn(s)
	var ok: bool = charged and s.stones[p].size() == before and s.boards[p].face_up_units().is_empty()
	ok = ok and s.deck[p].size() == 9 and s.hand[p] == [c("M1-65"),c("M1-04")]
	check(p,"L063 "+id,ok,[charged,s.hand[p].size(),s.boards[p].get_guard_units().size(),s.deck[p].size()])

func two_enemies(p: int) -> void:
	var s := state(p)
	var hero := unit(s,p,"P1-63")
	unit(s,1-p,"M1-04")
	unit(s,1-p,"M1-65",0,DEF)
	var ap := hero.current_ap
	var dp := hero.current_dp
	var used := activate(s,hero,PrintDuel.activation_options(s,hero))
	var change := [hero.current_ap-ap,hero.current_dp-dp]
	check(p,"L001 P1-63 两名敌人",used and change == [6,6],change)

func wolf(p: int) -> void:
	var s := state(p)
	var hero := unit(s,p,"M6-09")
	unit(s,p,"M1-65",0,DEF)
	unit(s,1-p,"M1-04")
	unit(s,1-p,"M1-65",0,DEF)
	var used := activate(s,hero,PrintDuel.activation_options(s,hero))
	var now := [s.graveyard[p].size(),s.graveyard[1-p].size(),30-s.player_hp[1-p]]
	var empty := s.boards[p].face_up_units().is_empty() and s.boards[1-p].face_up_units().is_empty()
	check(p,"L283 M6-09 四张战魂",used and empty and now == [2,2,12],now)

func seven_stones(p: int) -> void:
	var s := state(p)
	while not s.stones[p].is_empty(): s.take_stone(p,0)
	for i in 7: s.add_stone(p,c("M1-45"))
	s.hand[p] = [c("M12-66")]
	s.deck[p][0] = c("M1-66")
	s.deck[p][1] = c("M1-03")
	var entered := queue(s,p,"M12-66",Responses.options(s,p,true).get(c("M12-66"),{}))
	if entered: settle(s)
	var result := [s.stones[p].size(),s.stones[p].count(c("M1-66")),s.hand[p].count(c("M1-45")),s.deck[p].size()]
	check(p,"L542 M12-66 七石",entered and result == [7,1,1,9] and s.hand[p].size() == 1,result)

## L599 项目裁定。暗影魔龙封锁手牌期间，仍允许用实际携带的额外法力石下费。
func observe_lock(p: int) -> void:
	var s := state(p)
	s.rules = DuelRules.new(DuelRules.MODERN)
	s.hand[p] = [c("M1-04")]
	var water := c("MS-WATER")
	s.extra_deck[p] = [water,c("MS-FIRE")]
	var before := s.stones[p].size()
	var dragon := unit(s,1-p,"G1-70")
	assert(s.mana_placement(p,c("M1-04")).is_valid())
	assert(s.begin_priority_window(1-p))
	var used := activate(s,dragon,PrintDuel.activation_options(s,dragon))
	var hand := s.mana_placement(p,c("M1-04")).is_valid()
	var absent := s.mana_placement(p,c("MS-DARK"),true).is_valid()
	var action := s.mana_placement(p,water,true)
	var queued := action.is_valid() and s.queue_chain_effect(p,water,"extra_stone","放置水石",action,false)
	if queued: settle(s)
	var placed: bool = s.stones[p].size() == before+1 and s.stones[p].back() == water
	var spent: bool = s.extra_deck[p] == [c("MS-FIRE")] and s.hand[p] == [c("M1-04")]
	var second := s.mana_placement(p,c("MS-FIRE"),true).is_valid()
	var ok := used and c("G1-70") in s.graveyard[1-p] and not hand and not absent
	check(p,"L599 G1-70 封手期间额外下石结算",ok and queued and placed and spent and not second,
		["手牌",hand,"未携带暗石",absent,"水石入场",placed,"仅扣水石",spent,"再次下石",second])

func costs(p: int) -> void:
	for id: String in ["M5-21","ST3-10","MR-60","MR-62"]:
		var water := id in ["M5-21","ST3-10"]
		var group := "L551" if water else ("L457" if id == "MR-60" else "L595")
		var sets := [[1,0],[2,0],[2,1]] if water else [[3,0],[2,2],[4,0]]
		for pair: Array in sets:
			var s := state(p)
			while not s.stones[p].is_empty(): s.take_stone(p,0)
			for i in pair[0]: s.add_stone(p,c("MS-WATER" if water else "MS-FIRE"))
			for i in pair[1]: s.add_stone(p,c("MS-WIND"))
			s.hand[p] = [c(id)]
			var paid := s.can_pay_hand(p,c(id))
			check(p,group+" "+id+" 手牌费用",paid == (pair == sets.back()),[pair,paid])

func shifts(p: int) -> void:
	const Shift := preload("res://core/PrintShift.gd")
	for pair: Array in [["L243","M8-39"],["L245","M8-62"],["L247","SP-32"]]:
		for id: String in ["M3-59","M5-55","M1-04"]:
			var s := state(p)
			var hero := unit(s,p,id)
			assert(hero in s.boards[p].face_up_units())
			var incoming := c(pair[1])
			s.hand[p] = [incoming]
			var offered := not Shift.choices(s,p,incoming).is_empty()
			check(p,pair[0]+" "+pair[1]+" 变幻 "+id,offered == ("女武神" in hero.card_data.card_name),[incoming.transfiguration_name,offered])

func control_cards(p: int) -> void:
	for id: String in ["G1-24","G1-57"]:
		var s := state(1-p)
		s.hand[p] = [c(id)]
		assert(s.begin_priority_window(p))
		var shown := not play(s,p,id).is_empty()
		var ok := shown == (id == "G1-57") and shown == c(id).is_instant
		check(p,("L223 " if id == "G1-24" else "L225 ")+id+" 瞬间",ok and (id != "G1-57" or not c(id).has_piercing),shown)

func control_data() -> void:
	check(0,"L215 M8-57 载具",c("M8-57").card_type == Enums.CardType.VEHICLE,c("M8-57").card_type)
	check(0,"L227 G1-32 攻击力",c("G1-32").attack_power == 1,c("G1-32").attack_power)
	for row: Array in [["L229","G1-14","钢心司令—戈娜"],["L233","G1-23","菱光彩蝶—小宇"],["L235","G1-68","黑夜猎人—菲斯特"]]:
		check(0,row[0]+" "+row[1]+" 卡名",c(row[1]).card_name == row[2],c(row[1]).card_name)
	var traits := c("G1-20").subtypes
	check(0,"L231 G1-20 特征","天行者" in traits and "流云" in traits and "战士" not in traits,traits)
	check(0,"L529 M12-81 特征","星武装机" in c("M12-81").subtypes,c("M12-81").subtypes)
