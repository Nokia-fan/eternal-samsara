extends "res://tools/audit_adjustment_final.gd"

func run() -> void:
	CardDatabase.initialize()
	for p in 2:
		_belt_settlement(p)
		_akuni_protection(p)
		_pipa_payment(p)
		_shadow_dragon_window(p)
		_automatic_battle(p)
		_armor_traits(p)
		_warship_riders(p)
		_demon_shift(p)
	print("CLOSING EXTRA ",checked," 差异 ",failed)
	quit(1 if failed or checked != 32 else 0)

func _demon_shift(p: int) -> void:
	var s := state(p)
	var card := c("S12-C09")
	s.hand[p] = [card]
	unit(s,p,"S12-C02")
	var shift := preload("res://core/PrintShift.gd")
	reset_mana(s,p,2,7)
	var two := shift.choices(s,p,card)
	reset_mana(s,p,3,6)
	var six := shift.choices(s,p,card)
	reset_mana(s,p,3,7)
	var seven := shift.choices(s,p,card)
	check(p,"L294 变幻也按暗三无四",two.is_empty() and six.is_empty() and seven.size() == 1,[two.keys(),six.keys(),seven.keys()])
	var board := state(p)
	var hero := unit(board,p,"S12-C09")
	var magic := c("M1-112")
	board.hand[p] = [magic]
	check(p,"L294 对手魔法不可选，自身魔法可选",not hero.allows_effect(1-p,magic) and hero.allows_effect(p,magic),hero.card_data.effect_text)
	var cast := PrintDuel.cast(board,p,magic,hero)
	check(p,"L294 我方上升气流能将迪亚波罗移回手牌",cast and card in board.hand[p] and hero not in board.boards[p].face_up_units(),board.hand[p])

func _belt_settlement(p: int) -> void:
	var q := 1-p
	var s := state(q)
	var hero := unit(s,p,"M1-65")
	var attacker := unit(s,q,"M1-07")
	s.add_stone(p,c("S12-B05"))
	s.add_stone(p,c("S12-B05"))
	var one := c("S12-B01")
	var two := c("S12-B02")
	var top := c("M1-04")
	var last := c("M1-07")
	s.deck[p] = [one,top,two,c("M1-65"),last]
	var ap := hero.current_ap
	var dp := hero.current_dp
	assert(Timing.begin(s,attacker,ATTACK,0).success)
	assert(pass_window(s).awaiting_response)
	var opts := choose_key(PrintDuel.leave_trigger_options(s),"展示")
	opts = choose_key(opts,"继续")
	var minimum := not opts.has("结束选择 · 已选 0 张")
	opts = choose_key(opts,one.card_name)
	opts = choose_key(opts,two.card_name)
	opts = choose_key(opts,"卡组底 · 第1张 · "+hero.card_data.card_name)
	choose_key(opts,"+10/+10")
	var ordered: bool = s.deck[p] == [last,c("M1-65"),top]
	check(p,"L304 展示、两张移出、回底重排与全体修正",
		minimum and ordered and s.removed[p] == [one,two] and hero.current_ap == ap+10 and hero.current_dp == dp+10,[ordered,s.removed[p],hero.current_ap,hero.current_dp])
	check(p,"L304 同名灵石不能再次触发",not PrintDuel.ClosingBattle.declared(s,attacker,hero),s.pending_leave_triggers.size())

func _akuni_protection(p: int) -> void:
	var q := 1-p
	var s := state(q)
	var caster := c("M2-67")
	var first := c("M1-65")
	s.add_stone(p,c("M9-08"))
	s.deck[p][0] = first
	s.deck[p][1] = first
	s.graveyard[p].append(first)
	s.with_effect_scope("trigger",q,preload("res://core/M23Actions.gd").top.bind(s,p,2),false,caster)
	for i in 2: choose_key(PrintDuel.leave_trigger_options(s),"卡组底")
	check(p,"L341 同名只回本次送墓副本",s.graveyard[p] == [first] and s.deck[p].slice(-2) == [first,first],s.deck[p].size())
	var size := s.deck[p].size()
	var mill := preload("res://core/M23Actions.gd").top.bind(s,p,1)
	s.with_effect_scope("trigger",q,mill,false,caster)
	var stopped := s.deck[p].size() == size
	s.with_effect_scope("spell",q,mill,false,c("M1-113"))
	var unaffected := s.deck[p].size() == size-1
	TurnSteps.end_turn(s)
	var expired := not s.deck_immune_to_effect(p,caster,q)
	check(p,"L341 只阻挡对方战魂且回合结束解除",stopped and unaffected and expired,[stopped,unaffected,expired])

func _pipa_payment(p: int) -> void:
	var q := 1-p
	for zone in ["hand","battle","arm"]:
		var s := state(q)
		var attacker := unit(s,q,"M1-65")
		var guard := unit(s,p,"M1-07")
		var source: UnitInstance
		var card := c("DF-16")
		match zone:
			"hand": s.hand[p].append(card)
			"battle": source = unit(s,p,"DF-16",1)
			"arm":
				source = guard
				PrintDuel.attach_arm(guard,card,p,null,s)
		assert(Timing.begin(s,attacker,ATTACK,0).success)
		assert(pass_window(s).awaiting_response)
		s.pass_response_priority(q)
		var opts := PrintDuel.zone_activation_options(s,p,card,"hand") if zone == "hand" else PrintDuel.activation_options(s,source)
		var ap := attacker.current_dp
		choose_key(opts,attacker.card_data.card_name)
		check(p,"L495 王凝移出支付和火伤 "+zone,card in s.removed[p] and ap-attacker.current_dp == 3 and s.has_priority(p),opts.keys())

func _shadow_dragon_window(p: int) -> void:
	var q := 1-p
	for other_dragon: bool in [false,true]:
		var s := state(q)
		var dragon := unit(s,p,"ST3-27")
		if other_dragon: unit(s,p,"M1-13",1)
		s.current_phase = Enums.Phase.DRAW
		s.start_turn()
		s.pass_response_priority(q)
		s.pass_response_priority(p)
		var correct := s.is_draw_response_window() and s.hand[q].size() == 1 and s.active_player_id == q
		s.pass_response_priority(q)
		correct = activate(s,dragon,PrintDuel.activation_options(s,dragon)) and correct
		assert(s.response_player == q)
		s.pass_response_priority(q)
		s.pass_response_priority(p)
		correct = correct and s.current_phase == Enums.Phase.ACTION and s.active_player_id == (p if other_dragon else q)
		var turn := s.current_turn
		s.next_turn()
		correct = correct and s.active_player_id == q and s.current_phase == Enums.Phase.END
		s.pass_response_priority(q)
		s.pass_response_priority(p)
		correct = correct and s.current_turn == turn+1 and s.active_player_id == p and dragon.card_data in s.removed[p]
		check(p,"L043 真抽牌窗口、移出代价和回合交接 · 有龙 "+str(other_dragon),correct,[s.current_phase,s.active_player_id])

func _automatic_battle(p: int) -> void:
	var q := 1-p
	var s := state(q)
	var attacker := unit(s,q,"M1-07")
	var defender := unit(s,p,"M1-65")
	s.add_stone(p,c("S12-B05"))
	s.deck[p][0] = c("S12-B01")
	var battle := CombatResolver.resolve_combat(s,attacker,ATTACK,0,null,false,false)
	check(p,"L304 自动对局也结算腰带",battle.success and c("S12-B01") in s.removed[p] and defender.temporary_ap_bonus == 5,s.removed[p])
	s = state(q)
	attacker = unit(s,q,"M1-07")
	unit(s,p,"FH-60")
	battle = CombatResolver.resolve_combat(s,attacker,ATTACK,0,null,false,false)
	check(p,"L487 自动对局移出地雷后重选攻击目标",battle.success and c("FH-60") in s.removed[p] and attacker.current_dp == 1,[battle.success,attacker.current_dp])

func _armor_traits(p: int) -> void:
	var expected: Array[String] = ["恶魔","魔装"]
	var matching := 0
	for id in ["ST2-28","ST2-29","ST2-30","ST3-30"]:
		if c(id).subtypes == expected: matching += 1
	check(p,"L033 四张同号实卡的魔装特征",matching == 4,matching)

func _warship_riders(p: int) -> void:
	var q := 1-p
	var s := state(q)
	var host := unit(s,p,"P1-32")
	var destroyer := unit(s,q,"M1-65")
	var first := c("P1-39")
	var second := c("P1-41")
	assert(PrintDuel.Groups.attach(s,host,first))
	assert(PrintDuel.Groups.attach(s,host,second))
	s.graveyard[p].append(first)
	assert(s.leave_field(host,s.graveyard[p],destroyer,false,true,q))
	for card: CardData in [first,second]:
		choose_key(PrintDuel.leave_trigger_options(s),"战魂回手 · "+card.card_name)
	check(p,"L157 多个乘员依次回手，保留墓地同名旧卡",
		s.hand[p] == [first,second] and s.graveyard[p] == [first,host.card_data],[s.hand[p],s.graveyard[p]])
