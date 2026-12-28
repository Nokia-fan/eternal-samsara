extends "res://tests/m1_review/law.gd"

func run() -> void:
	dance()
	field()
	swarmed()
	recheck()
	ice()

func next_choice(options: Dictionary, text: String) -> Dictionary:
	var chosen := option(options,text)
	assert(EffectChain.awaiting_targets(chosen))
	return EffectChain.additional_choices(chosen)

func dance() -> void:
	var s := state([115,50,51,57],"水地光")
	var ally := put(s,7)
	var c := card(115)
	var first := PrintDuel.player_choices(s,0,c,null)
	check(115,"三点异色法力可支付 X=1、2、3。没有零费琉璃时不可空用",first.size()==3 and "X=0" not in str(first.keys()) and c.variable_cost)
	var selected := next_choice(first,"X=2")
	check(115,"入链前指定回手对象，不公开手中的琉璃战魂",selected.size()==4 and "爆锤" in str(selected.keys()) and "星瓢" not in str(selected.keys()))
	queue(s,c,selected,"爆锤")
	var link: Dictionary=s.effect_chain.items[0]
	check(115,"入链时X=2，总费用2，尚未放置或回手",link.x==2 and link.total_cost==2 and s.hand[0]==cards([50,51,57]) and ally in s.boards[0].face_up_units())
	var menu := begin_resolution(s)
	check(115,"可放置两张琉璃战魂之一，战位各五个，不能放置龙蜓载具",menu.size()==10 and "龙蜓" not in str(menu.keys()) and "星瓢" in str(menu.keys()))
	consume(s,menu,"星瓢 → 防守区3")
	check(115,"放置成功后才回手，星瓢不占部署，使用中的魔法在最后送墓",s.boards[0].defense_slots[2] and s.boards[0].defense_slots[2].card_data==card(51) and s.hand[0]==cards([50,57,7]) and s.graveyard[0]==cards([115]) and not s.spirit_used(0))
	var strict := state([115,57],"火火火火火火")
	check(115,"只有载具时不可发动",PrintDuel.player_choices(strict,0,c,null).is_empty())
	var before := state([115,52],"火火火")
	var target := put(before,4)
	queue(before,c,next_choice(PrintDuel.player_choices(before,0,c,null),"X=3"),"炎马斥候")
	before.discard_card(0,card(52))
	begin_resolution(before)
	before.finish_chain_resolution()
	check(115,"结算时无可放置的手牌，前段失败，不能回手",target in before.boards[0].face_up_units() and before.graveyard[0]==cards([52,115]) and before.hand[0].is_empty())
	var full := state([115,50],"地")
	for z: Enums.ZoneType in [ATK,DEF]:
		for slot in 3: put(full,4,slot,0,z)
	check(115,"先放后回，六格已满不能预支回手后的空格",PrintDuel.player_choices(full,0,c,null).is_empty())

func field() -> void:
	for destination: String in ["石","额外石","魔法","结界","武装","乘员","阵型","限制返库的战魂"]:
		var s := state([115,50],"风")
		var pick := ""
		var expected: CardData
		var arm: UnitInstance
		match destination:
			"石":
				s.add_stone(0,card(39))
				pick="法力石2"
				expected=card(39)
			"额外石":
				pick="法力石1"
				expected=card("MS-WIND")
			"魔法":
				expected=card(125)
				assert(s.boards[0].place_magic(expected,0))
				pick=expected.card_name
			"结界":
				arm=put(s,6)
				expected=card(121)
				preload("res://core/M23Enchants.gd").attach(s,0,expected,arm)
				pick=expected.card_name
			"武装":
				arm=put(s,96)
				expected=card(97)
				PrintDuel.attach_arm(arm,expected,0)
				pick=expected.card_name
			"乘员":
				arm=put(s,23)
				expected=card(27)
				assert(Groups.attach(s,arm,expected))
				pick=expected.card_name
			"阵型":
				expected=card(144)
				s.boards[0].formation_slot=expected
				pick=expected.card_name
			"限制返库的战魂":
				arm=put(s,"G2-73")
				expected=arm.card_data
				pick=expected.card_name
		var c := card(115)
		var opts := next_choice(PrintDuel.player_choices(s,0,c,null),"X=1")
		queue(s,c,opts,pick)
		consume(s,begin_resolution(s),"疾蜂 → 防守区3")
		var expected_dest: Array = s.removed[0] if destination in ["额外石","阵型"] else s.hand[0]
		var seated: UnitInstance = s.boards[0].defense_slots[2]
		check(115,"场上卡牌各区去向正确 · "+destination,seated and seated.card_data==card(50) and expected in expected_dest and s.graveyard[0]==cards([115]),[destination,s.hand[0],s.removed[0],s.graveyard[0]])
		if destination=="乘员": check(115,"乘员单独离场，原载具不再获得 +1/+1",arm.mounted_spirits.is_empty() and arm.current_ap==4 and arm.max_dp==3)
		if destination=="武装": check(115,"武装离开后不再保留加成",arm.attached_arms.is_empty() and arm.max_dp==arm.card_data.defense_power)
		if destination=="结界": check(115,"解除结界后立即撤销防御修正",arm.attached_enchantments.is_empty() and arm.max_dp==arm.card_data.defense_power)

func swarmed() -> void:
	var s := state([116,50,57,51],"风风光地暗")
	var u := put(s,59)
	var v := put(s,7,0,1)
	put(s,"G1-01",1,1)
	put(s,38,2,1)
	var c := card(116)
	var options := PrintDuel.player_choices(s,0,c,null)
	check(116,"只移动场上的战魂，排除载具及对方受保护的柏骥",options.size()==6 and "巨颚" not in str(options.keys()) and "柏骥" not in str(options.keys()))
	var one := next_choice(options,"爆锤力士 → 防守区2")
	check(116,"选满首张方可结束，不能再次选同一张",one.size()==4 and "确认移动1张" in str(one.keys()) and "爆锤" not in str(one.keys()))
	var two := next_choice(one,"乌云 → 防守区1")
	check(116,"公开目标先全部确定，明确确认后才使用",two.size()==1 and s.hand[0].size()==4 and s.effect_chain.items.is_empty() and u.current_zone==ATK and v.current_zone==ATK)
	queue(s,c,two,"确认移动2张")
	var first := begin_resolution(s)
	check(116,"敌我同时换区，手牌琉璃三种各五个空位，首次不能选零张",first.size()==15 and "结束" not in str(first.keys()) and u.current_zone==DEF and v.current_zone==DEF and s.pending_leave_triggers.size()==1)
	var second := consume(s,first,"疾蜂 → 攻击区1")
	check(116,"第一张就位后可停止，也可继续放置载具",second.size()==9 and "结束放置" in str(second.keys()) and "龙蜓" in str(second.keys()))
	var third := consume(s,second,"龙蜓 → 攻击区2")
	consume(s,third,"结束放置")
	check(116,"手牌保留未放置者，魔法送墓，不占普通部署及载具机会",s.hand[0]==cards([51]) and s.graveyard[0]==cards([116]) and not s.spirit_used(0) and not s.used.has("vehicle_0"))
	event(s)
	check(116,"换区引发乌云真实触发且不会消耗主动移动",u.max_dp==6 and u.last_move_turn!=s.current_turn)
	var no_spirit := state([116,50],"风风光地暗")
	put(no_spirit,38)
	check(116,"无任何能移动的战魂，不能仅放置琉璃",PrintDuel.player_choices(no_spirit,0,c,null).is_empty())
	var no_glass := state([116,38],"风风光地暗")
	put(no_glass,7)
	check(116,"无手牌琉璃不得仅移动",PrintDuel.player_choices(no_glass,0,c,null).is_empty())

func recheck() -> void:
	var s := state([116,50],"风风水地光")
	var a := put(s,7,0,1)
	var b := put(s,6,1,1)
	var d := put(s,3,0,1,DEF)
	var c := card(116)
	var options := PrintDuel.player_choices(s,0,c,null)
	var one := next_choice(options,"爆锤力士 → 防守区2")
	check(116,"第二张候选不得争同一格，可以使用前一步空出的战位","灼刃刀客 → 防守区2" not in str(one.keys()) and "热盾守卫 → 攻击区1" in str(one.keys()))
	var two := next_choice(one,"热盾守卫 → 攻击区1")
	var three := next_choice(two,"灼刃刀客 → 防守区1")
	queue(s,c,three,"确认移动3张")
	var menu := begin_resolution(s)
	check(116,"三次移动按选择顺序衔接，战位、对象一致",a.slot_index==1 and a.current_zone==DEF and b.slot_index==0 and b.current_zone==DEF and d.current_zone==ATK and d.slot_index==0)
	consume(s,menu,"疾蜂 → 攻击区1")
	var lost := state([116,57],"风风水地光")
	var original := put(lost,7,0,1)
	var next := next_choice(PrintDuel.player_choices(lost,0,c,null),"爆锤")
	queue(lost,c,next,"确认移动1张")
	lost.leave_field(original,lost.hand[1])
	consume(lost,begin_resolution(lost),"龙蜓 → 攻击区3")
	check(116,"丢失公开移动目标时，手牌为另一独立区域，仍放置琉璃载具",lost.boards[0].attack_slots[2] and lost.boards[0].attack_slots[2].card_data==card(57) and lost.hand[1]==cards([7]))

func ice() -> void:
	var s := state([39])
	var king := put(s,43)
	s.add_stone(0,card(4))
	s.used["stone_hand_immunity_0"]=true
	consume(s,activate(s,king,"替换"),"独角")
	check(43,"清雪仙姬只阻止法力石效果，不能封锁战魂起动",s.hand[0]==cards([4]) and s.stones[0]==cards([39]))
	var spell := state([132],"光地")
	spell.add_stone(0,card(80))
	spell.used["stone_hand_immunity_0"]=true
	consume(spell,play(spell,132),"乌玛")
	check(132,"普通魔法的后续置石也不被法力石免疫阻止",spell.hand[0]==cards([1,2]) and spell.stones[0].back()==card(80))
