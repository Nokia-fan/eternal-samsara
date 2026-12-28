extends "res://tests/g1_review/rules.gd"

## G1 冻结样本之外的独立裁定。复用摆局器、链式选择和记录格式，不读取运行结果生成预期。
const FM := preload("res://core/FieldMagic.gd")
const Veh := preload("res://core/VehicleGroups.gd")
const DMG := preload("res://core/DamageResolver.gd")
const DEFENDER := Enums.TargetType.DEFENSE_ZONE
const KINGS := ["G1-04","G1-05","G1-57","G1-58","G1-59","G1-60","G2-16","G2-137","G2-138","G2-145",
	"M1-01","M1-85","M1-86","M1-147","M3-74"]

func run() -> void:
	seed(1227)
	CardDatabase.initialize()
	test_fees()
	eagles()
	rocks()
	angels()
	ship()
	revisit()
	hatch_targets()
	kings()
	cross_pack()
	var failed := 0
	for item: Dictionary in audits:
		if not item.ok:
			print("FAIL ",item.id," ",item.test," | ",item.want," | ",item.got)
			failed += 1
	F.dump("supplement",{"checks":audits,"engine":Engine.get_version_info().string})
	print("PACK_CHECKS_COMPLETE checks=",audits.size()," deviations=",failed)
	quit(1 if failed else 0)

func setup(id: String, config: String) -> GameState:
	var s := trial(id,config)
	s.refresh_print_effects()
	return s

func drain(s: GameState,prefer: String = "") -> Array:
	var steps := []
	for i in 32:
		if s.pending_leave_triggers.is_empty() or s.is_game_over: return steps
		var event: Dictionary = s.pending_leave_triggers.front()
		var opts := PrintDuel.leave_trigger_options(s)
		if opts.is_empty():
			if not s.pending_leave_triggers.is_empty() and is_same(s.pending_leave_triggers[0],event):
				s.pending_leave_triggers.pop_front()
		else: steps.append_array(choose(opts,prefer))
	assert(false,"事件循环 "+code)
	return steps

func stats(u: UnitInstance) -> Array:
	return [u.current_ap,u.current_dp] if u else []

func can(s: GameState, id: String, owner: int = 0) -> bool:
	return s.can_pay_hand(owner,F.data(id))

func contains_choice(opts: Dictionary,part: String) -> bool:
	for label: String in opts:
		if part in label: return true
	return false

func hatch_targets() -> void:
	# 303.2、303.4、826.4。置底的场上目标在宣言时指定，不把新放置的战魂算进候选。
	for start: Array in [["13",false,false],["03",true,false],["S1-02",false,true],["03,S1-02",true,true]]:
		var game := setup("G1-26","m=* a="+str(start[0])+" t=07,12,24,13,S1-01,34")
		var choices := CardEffectRuntime.magic_activation_options(game,0,0,F.data("G1-26"))
		var available := [contains_choice(choices,"宣言龙"),contains_choice(choices,"宣言鸟")]
		check("孵化只列有合法置底目标的特征 · "+str(start[0]),[start[1],start[2]],available,"起动","303.2、303.4")
		check("宣言前不泄露卡组候选",[false,false],
			[contains_choice(choices,"水晶龙公主"),contains_choice(choices,"武装雄鹰")])
		if start[1] and start[2]:
			check("龙和鸟分别绑定原有战魂",true,choices.size()==2 and choices.keys().all(
				func(text: String) -> bool:
					return ("宣言龙" in text and "柏骥" in text) or ("宣言鸟" in text and "巨鹰" in text)
			))

func test_fees() -> void:
	# 费用按底图独立录入。默认黑色用异色支付，再逐个去掉一枚有色门槛。
	var printed := [["22000","22200","22200","22","2200","222000"],
		["330000","33","300","333000","330","3300"],["444000","4400","44400","440","440","44400"]]
	var names := [["武装雄鹰","巨鹰","神速之鹰","神速","风灵回归","撼地暴风"],
		["巨石守卫长","土蜘蛛","大地古灵","泥石流","守卫石阵","磁石巨人"],
		["座天使-艾奥罗斯","座天使-维娅","座天使-达菲罗斯","灵核凝聚","神圣干涉","圣刃号"]]
	for i in 3:
		for j in 6:
			var id := "S%d-%02d" % [i+1,j+1]
			var mana: String = printed[i][j]
			var s := setup(id,"h=* f="+mana)
			var card := F.data(id)
			check("编号、名称与费用",[id,names[i][j],mana.length()],[card.id,card.card_name,card.total_cost],"卡面")
			check("特定属性刚好且余量用异色补足",true,can(s,id),"法力")
			check("数量足够但少一指定属性",false,can(setup(id,"h=* f=0"+mana.substr(1)),id),"法力")
			check("合计差一",false,can(setup(id,"h=* f="+mana.left(-1)),id),"法力")
			check("底边无徽章与产出属性",-1 if id in ["S1-05","S2-03"] else i+2,card.produced_mana(),"法力")
	for mark: String in ["S1-05","S2-03"]:
		var s := setup(mark,"s=* f=22 h=S2-05")
		check("无徽章法力石占位但不支付无属性门槛",[3,2,false],[s.stones[0].size(),s.mana_count(0),can(s,"S1-05")],"法力")
		s.add_stone(0,F.data("MS-FIRE"),false,true)
		check("新增一枚有效石后总数正确且仍差一",[4,3,false],[s.stones[0].size(),s.mana_count(0),can(s,"S1-05")],"法力")
		s.add_stone(0,F.data("MS-WATER"),false,true)
		check("补齐后不扣法力",true,can(s,"S1-05") and s.mana_count(0)==4,"法力")

func eagles() -> void:
	var s := setup("S1-01","h=* a=S1-03 f=22000")
	check("正常部署与变幻的风门槛不同",true,can(s,code) and Shift.choices(s,0,F.data(code)).is_empty(),"变幻")
	check("从手牌正常使用",true,PrintDuel.deploy(s,0,F.data(code),ATK,1))
	check("正常进场没有变幻指示物",[4,3],stats(s.boards[0].attack_slots[1]))
	s = setup(code,"h=* a=S1-03 f=22200")
	choose(Shift.choices(s,0,F.data(code)))
	var u: UnitInstance = s.boards[0].attack_slots[0]
	check("变幻时旧形回手，新形原位",[true,["S1-03"],true],[u.card_data == F.data(code),F.ids(s.hand[0]),s.shift_used(0)],"变幻")
	check("变幻才获得指示物",[5,4],stats(u))
	check("登记为可独立移走的战斗修正指示物",["+1/+1"],u.counter_list().map(func(item: Dictionary) -> String: return item.name),"变幻","828.7")
	TurnSteps.end_turn(s)
	check("指示物跨回合",[5,4],stats(u))
	s = setup("S1-02","h=* a=S1-03 A=13 M=18 f=2200")
	check("变幻比正常使用少一风",true,not can(s,code) and not Shift.choices(s,0,F.data(code)).is_empty(),"变幻")
	var steps := choose(Shift.choices(s,0,F.data(code)))
	drain(s)
	check("变幻不会触发使用进场",true,steps.size()==1 and F.data("18") in s.boards[1].magic_slots and s.hand[1].is_empty())
	s = setup(code,"a=* A=13,M1-25 M=18")
	var opts := PrintDuel.entry_options(s,s.boards[0].attack_slots[0])
	check("可选双方战魂和魔法，不包括载具",true,contains_choice(opts,"杰克") and contains_choice(opts,"巨鹰") and contains_choice(opts,"魔力冰晶") and not contains_choice(opts,F.data("M1-25").card_name))
	choose(opts,"魔力冰晶")
	check("魔法只回到拥有者手中",["G1-18"],F.ids(s.hand[1]))
	s = setup(code,"a=* M=M1-106,M2-91 m=G2-201")
	opts = PrintDuel.entry_options(s,s.boards[0].attack_slots[0])
	check("对方免疫战魂的魔法与双方安宁树海均不能选",false,contains_choice(opts,"魔法区"))
	s = setup(code,"a=* M=18")
	opts = PrintDuel.entry_options(s,s.boards[0].attack_slots[0])
	s.boards[1].remove_magic(0)
	s.boards[1].place_magic(F.data("18"),0)
	choose(opts,"魔力冰晶")
	check("响应中替换同名同格，旧对象失效",true,F.data("18") in s.boards[1].magic_slots and s.hand[1].is_empty(),"连锁")
	s = setup("S1-03","a=*,S1-02,13 D=11")
	u = s.boards[0].attack_slots[0]
	choose(PrintDuel.activation_options(s,u),"飞翔")
	check("起动减一攻并获飞翔",[3,true],[u.current_ap,u.temporary_flying])
	check("同一实例不能重复起动",false,contains_choice(PrintDuel.activation_options(s,u),"飞翔"))
	check("获得飞翔后可以越过护卫直击玩家",OK_PLAY,ActionValidator.can_declare_attack(s,u,PLAYER,-1),"904.2")
	var ally: UnitInstance = s.boards[0].attack_slots[1]
	check("鸟特殊伤害减一，战斗伤害照常",[1,2],[DMG.adjusted_amount(s,ally,2),DMG.adjusted_amount(s,ally,2,null,true)])
	check("非鸟没有减免",2,DMG.adjusted_amount(s,s.boards[0].attack_slots[2],2))
	TurnSteps.end_turn(s)
	check("回合末撤销自减及飞翔",[4,false],[u.current_ap,u.temporary_flying])
	s = setup("S1-04","a=S1-03,13 m=* h=M1-63,S1-02 f=22000")
	check("四费鸟得到瞬间，五费鸟没有",[true,false],[s.has_instant(0,F.data("M1-63")),s.has_instant(0,F.data("S1-02"))])
	check("仅鸟加攻",[5,F.data("13").attack_power],[s.boards[0].attack_slots[0].current_ap,s.boards[0].attack_slots[1].current_ap])
	FM.destroy(s,0,FM.entries(s,0)[0])
	drain(s)
	check("破坏才抽一并撤销两项加成",[4,false,3],[s.boards[0].attack_slots[0].current_ap,s.has_instant(0,F.data("M1-63")),s.hand[0].size()])
	s = setup(code,"m=*")
	FM.banish(s,0,FM.entries(s,0)[0])
	drain(s)
	check("直接移出不抽牌",true,s.hand[0].is_empty())
	search_test("S1-05","S1-01,13,S1-03,S2-06,07,S1-02,11","S1-01","S1-03","S1-02")
	s = setup("S1-06","a=13,M1-25 A=07,S2-01 t=*,24 f=222000")
	s.start_turn()
	check("抽牌前未入手",true,s.hand[0].is_empty())
	s.pass_response_priority(0)
	s.pass_response_priority(1)
	check("刚摸到也有使用时机",true,s.after_draw_window and Response.options(s,0).has(F.data(code)))
	cast(s)
	check("双方战魂回手，载具和不可移动者留场",[["G1-13"],["G1-07"],true,true],[F.ids(s.hand[0]),F.ids(s.hand[1]),F.data("M1-25") == s.boards[0].attack_slots[1].card_data,F.data("S2-01")==s.boards[1].attack_slots[1].card_data])
	s.pass_response_priority(0)
	s.pass_response_priority(1)
	check("完成窗口不会再抽一次",[Enums.Phase.ACTION,1],[s.current_phase,s.deck[0].size()])
	s = setup(code,"h=*")
	check("行动阶段不开放",true,menu(s).is_empty())
	s.active_player_id = 1
	s.start_turn()
	s.pass_response_priority(1)
	check("对方摸卡阶段不能使用",false,Response.options(s,0).has(F.data(code)))

func search_test(id: String,top: String,one: String,two: String,hidden: String) -> void:
	var s := setup(id,"h=*,* t="+top)
	var expected := F.ids(s.deck[0])
	expected.sort()
	var steps := cast(s)
	var cards := F.ids(s.hand[0])
	var known := str(steps)
	check("顶五可选两张指定特征的战魂",true,one in cards and two in cards and cards.size()==3,"检索")
	check("第六张不会成为选项",false,F.data(hidden).card_name in known,"检索")
	var combined := F.ids(s.deck[0])+cards
	combined.erase(id)
	combined.sort()
	check("检索前后无凭空增减牌",expected,combined)
	check("同一回合另一张不能再用",true,menu(s).is_empty())
	s = setup(id,"h=* t="+top)
	var single := cast(s,"选定1张")
	check("最多两张可取一张，合法候选存在时不能取零张",[1,6,false],[s.hand[0].size(),s.deck[0].size(),"选定0张" in str(single)],"检索","832.1")
	s = setup(id,"h=* t=07,13,21,23,24,"+hidden)
	cast(s)
	check("顶五无合格对象时只洗牌",[0,6],[s.hand[0].size(),s.deck[0].size()],"检索","832.1")

func rocks() -> void:
	var s := setup("S2-01","d=* m=S2-05 D=07")
	var u: UnitInstance = s.boards[0].defense_slots[0]
	check("防守区岩石可以攻击对方护卫",OK_PLAY,ActionValidator.can_declare_attack(s,u,DEFENDER,0))
	check("对方效果不得移动，己方仍可移动",[true,false],[s.blocks_effect_move(u,1),s.blocks_effect_move(u,0)])
	var ap := u.current_ap
	var dp := u.max_dp
	CombatResolver.resolve_combat(s,u,DEFENDER,0)
	check("实际交战仅加一攻防",[ap+1,dp+1],[u.current_ap,u.max_dp])
	check("同回合第二次交战不重复",0,preload("res://core/EarlyCombat.gd").battle_bonus(s,u))
	TurnSteps.end_turn(s)
	check("回合末仅去临时加成",[ap,dp],[u.current_ap,u.max_dp])
	s = setup(code,"a=*")
	check("攻击区不触发防守区能力",0,preload("res://core/EarlyCombat.gd").battle_bonus(s,s.boards[0].attack_slots[0]))
	# 缺普通「巨石守卫」的已确认印号，依实卡文字构造同名输入，不能作为天然配对成功的证据。
	s = setup(code,"h=* a=S2-06 f=3330")
	var donor := F.data("S2-06").duplicate() as CardData
	check("未改名的磁石巨人不匹配",true,Shift.choices(s,0,F.data(code)).is_empty(),"变幻")
	donor.card_name = "巨石守卫"
	s.boards[0].attack_slots[0].card_data = donor
	check("模拟同名输入，地三无一可以变幻",true,not Shift.choices(s,0,F.data(code)).is_empty(),"模拟前置")
	s.mana_zone[0][2] = 0
	check("模拟同名输入，地二无二不行",true,Shift.choices(s,0,F.data(code)).is_empty(),"模拟前置")
	s = setup("S2-02","h=*,07 t=13,11,24 f=330")
	check("土蜘蛛属于战魂",Enums.CardType.BATTLE_SPIRIT,F.data(code).card_type,"卡面")
	check("第一次从手牌部署",true,PrintDuel.deploy(s,0,F.data(code),ATK,0))
	check("使用进场抽一张并保留普通名额",[["G1-07","G1-13"],false],[F.ids(s.hand[0]),s.has_summoned_spirit_this_turn])
	check("还能正常部署萤火虫",true,PrintDuel.deploy(s,0,F.data("07"),ATK,1) and s.has_summoned_spirit_this_turn)
	s = setup(code,"h=07,* f=330")
	PrintDuel.deploy(s,0,F.data("07"),ATK,0)
	check("先使用普通战魂仍可使用土蜘蛛",true,PrintDuel.deploy(s,0,F.data(code),ATK,1))
	s = setup(code,"h=08,* t=13,11")
	cast(s)
	drain(s)
	check("效果放置不能抽一张",true,s.hand[0].is_empty() and s.deck[0].size()==2 and s.boards[0].attack_slots[0]!=null)
	search_test("S2-03","S2-06,13,S1-03,S2-02,07,S2-01,11","S2-02","S2-06","S2-01")
	s = setup("S2-04","h=* a=S2-02,07 A=12,M1-25 D=13")
	var foe: UnitInstance = s.boards[1].attack_slots[0]
	var car: UnitInstance = s.boards[1].attack_slots[1]
	var before := foe.current_dp
	var untouched := car.current_dp
	check("只可指定自己的岩石",true,menu(s).size()==1 and contains_choice(menu(s),"土蜘蛛"))
	cast(s)
	check("己方岩石破坏，己方其他单位和对方载具无伤",true,F.data("S2-02") in s.graveyard[0] and car.current_dp==untouched and s.boards[0].attack_slots[1].current_dp==F.data("07").defense_power)
	check("两战区战魂均受三点，低防被击破",[before-3,0],[foe.current_dp, s.boards[1].defense_slots[0].current_dp if s.boards[1].defense_slots[0] else 0])
	TurnSteps.end_turn(s)
	check("此次伤害回合末不清除",before-3,foe.current_dp)
	s = setup(code,"h=* a=07 A=S2-02")
	check("对方岩石不能充当己方对象",true,menu(s).is_empty())
	s = setup("S2-05","h=* d=S2-06,13 a=S2-02")
	u = s.boards[0].defense_slots[0]
	var original := u.max_dp
	cast(s)
	check("防区岩石加防、可防守并能攻击",[original+1,true,true],[u.max_dp,u.can_defend(),ActionValidator.has_advance(s,u)])
	check("非岩石和攻击区无防守区加成",true,not s.boards[0].defense_slots[1].rock_defense and not s.boards[0].attack_slots[0].rock_defense)
	choose(PrintDuel.zone_activation_options(s,0,F.data(code),"field",0))
	check("破坏抽一且加成即时撤销",[original,false,false,["G1-07"]],[u.max_dp,u.can_defend(),ActionValidator.has_advance(s,u),F.ids(s.hand[0])])
	s = setup("S2-06","a=* A=M1-97,13")
	u = s.boards[0].attack_slots[0]
	check("没有混入后印的突袭和防守",[false,false],[u.card_data.has_piercing,u.can_defend()],"卡面")
	var opts := PrintDuel.entry_options(s,u,false)
	check("非使用进场也可找对方武装",true,contains_choice(opts,"恶梦战马") and not contains_choice(opts,"杰克"))
	choose(opts,"恶梦战马")
	check("武装不再占对方战位",true,s.boards[1].attack_slots[0]==null and F.ids(u.attached_arms)==["M1-97"])
	s.leave_field(u,s.graveyard[0],null,false,true)
	check("磁石巨人离场后武装回其拥有者墓地",true,F.data("M1-97") in s.graveyard[1] and F.data("M1-97") not in s.graveyard[0])

func angels() -> void:
	var s := setup("S3-01","a=* f=44400 A=07,07,13")
	CombatResolver.resolve_combat(s,s.boards[0].attack_slots[0],PLAYER,-1)
	var opts := PrintDuel.leave_trigger_options(s)
	check("同费最低者可分别指定",true,contains_choice(opts,"攻1") and contains_choice(opts,"攻2") and not contains_choice(opts,"攻3"))
	choose(opts,"攻2")
	check("只移动选定的副本到对方卡组底",true,s.boards[1].attack_slots[0]!=null and s.boards[1].attack_slots[1]==null and s.deck[1].back()==F.data("07"))
	s = setup(code,"a=* f=4440 A=13")
	CombatResolver.resolve_combat(s,s.boards[0].attack_slots[0],PLAYER,-1)
	check("少一点合计费用没有置底",true,events(s).is_empty())
	s = setup(code,"a=S1-03,* m=S1-04,S3-05,S3-04 h=10 f=0000")
	var bird: UnitInstance = s.boards[0].attack_slots[0]
	check("场上可失效魔法失效，不能失效的加费保留",[4,4],[bird.current_ap,s.hand_total(0,F.data("10"))])
	s.leave_field(s.boards[0].attack_slots[1],s.hand[0])
	check("艾奥罗斯离场后神速恢复",5,bird.current_ap)
	s = setup("S3-02","a=* h=10 f=44400 H=55 F=444")
	var u: UnitInstance = s.boards[0].attack_slots[0]
	var base := stats(u)
	var declared := declare(s,"对方玩家")
	var replies := Response.options(s,1)
	var counter: Dictionary = replies.get(F.data("55"),{})
	check("对方可回应火种",true,declared and not counter.is_empty(),"连锁")
	if not counter.is_empty():
		s.queue_chain_effect(1,F.data("55"),"hand",counter.keys()[0],counter.values()[0])
	settle(s)
	drain(s)
	check("仅实际结算的反制计一次",[base[0]+1,base[1]+1],stats(u),"连锁")
	TurnSteps.end_turn(s)
	check("合计修正回合末撤销",base,stats(u))
	s = setup(code,"a=* h=S3-01,S3-03,07 f=444")
	s.leave_field(s.boards[0].attack_slots[0],s.graveyard[0],null,false,true,1)
	opts = PrintDuel.leave_trigger_options(s)
	check("破坏触发仅要求指定属性且必须是座天使",true,contains_choice(opts,"艾奥罗斯") and contains_choice(opts,"达菲罗斯") and not contains_choice(opts,"萤火虫"))
	choose(opts,"达菲罗斯")
	check("低于原合计费仍放置且不占普通使用",true,s.boards[0].has_unit_named(F.data("S3-03").card_name) and not s.has_summoned_spirit_this_turn)
	s = setup(code,"a=* h=S3-01 f=440000")
	s.leave_field(s.boards[0].attack_slots[0],s.graveyard[0],null,false,true,1)
	check("总数足够但光不足不能放置",true,events(s).is_empty())
	s = setup("S3-03","h=S1-05,* f=44220 t=S1-01,13,07,24,11")
	cast(s)
	check("四费魔法结算可以从手牌放置",true,contains_choice(PrintDuel.leave_trigger_options(s),"达菲罗斯"))
	drain(s,"达菲罗斯")
	check("效果放置不消费部署名额",true,s.boards[0].has_unit_named(F.data(code).card_name) and not s.has_summoned_spirit_this_turn)
	s = setup(code,"h=10,* f=4400")
	cast(s,"对方玩家")
	check("两费魔法不触发放置",true,events(s).is_empty())
	s = setup(code,"a=*,11 A=13,07 f=4440 H=10,10 F=00 T=11,13")
	for i in 2:
		s.active_player_id = 1
		var enemy_menu := menu(s,1)
		choose(enemy_menu,"对方玩家")
		opts = PrintDuel.leave_trigger_options(s)
		check("第%d次对方魔法不能重复选择同目标" % (i+1),[i==0,true],[contains_choice(opts,"杰克"),contains_choice(opts,"萤火虫")])
		choose(opts,"杰克" if i==0 else "萤火虫")
	check("两张目标各只减二攻",[F.data("13").attack_power-2,F.data("07").attack_power-2],[s.boards[1].attack_slots[0].current_ap,s.boards[1].attack_slots[1].current_ap])
	s = setup("S3-04","h=*,10 f=4400 M=S3-04 t=13,07,11,24,30,31,S3-02,S3-03")
	cast(s)
	check("自身成功结算，双方各记一次",[1,1],[s.boards[0].magic_counters.get(0,0),s.boards[1].magic_counters.get(0,0)])
	check("不满三点不能起动",true,PrintDuel.zone_activation_options(s,0,F.data(code),"field",0).is_empty())
	s.boards[0].magic_counters[0] = 3
	var trace := choose(PrintDuel.zone_activation_options(s,0,F.data(code),"field",0))
	check("移除三个，检视前七只取座天使",[0,true,false],[s.boards[0].magic_counters.get(0,0),F.data("S3-02") in s.hand[0],"达菲罗斯" in str(trace)])
	s.boards[0].magic_counters[0] = 3
	check("同一张每回合只能起动一次",true,PrintDuel.zone_activation_options(s,0,F.data(code),"field",0).is_empty())
	FM.banish(s,0,FM.entries(s,0)[0])
	s.boards[0].place_magic(F.data(code),0)
	check("同格重放不能沿用旧指示物",0,s.boards[0].magic_counters.get(0,0))
	s = setup("S3-05","m=* a=S3-02 h=10 H=10 f=00 F=00")
	var fire := F.data("10")
	check("一张座天使时双方魔法各加二",[4,4,false,false],[s.hand_total(0,fire),s.hand_total(1,fire),can(s,"10"),can(s,"10",1)])
	F.place(s,"S3-01",0,ATK,1)
	check("两张座天使时只抵消己方，魔法本身不失效",[2,4,true,false],[s.hand_total(0,fire),s.hand_total(1,fire),can(s,"10"),can(s,"10",1)])
	s.boards[1].place_magic(F.data(code),0)
	check("对方同名卡另加二，印刷值未改变",[4,6,2],[s.hand_total(0,fire),s.hand_total(1,fire),fire.total_cost])
	check("战魂费用不变",F.data("S3-02").total_cost,s.hand_total(0,F.data("S3-02")))

func ship() -> void:
	var s := setup("S3-06","a=*,50,13")
	var host: UnitInstance = s.boards[0].attack_slots[0]
	check("实卡为二攻七防三载位",[2,7],stats(host),"卡面")
	var opts := PrintDuel.activation_options(s,host)
	check("只开放圣灵乘员",[true,false],[contains_choice(opts,"白玫瑰"),contains_choice(opts,"杰克")])
	s = setup(code,"a=*")
	host = s.boards[0].attack_slots[0]
	host.mounted_spirits.assign(F.cards("50,51,M1-64"))
	s.refresh_print_effects()
	var one := Veh.passenger(host,0)
	choose(PrintDuel.activation_options(s,host),"起动1")
	check("载具与既有乘员均不能成为对方魔法对象",true,host.untargetable_magic and one.untargetable_magic)
	check("同一张起动一不能重复，起动二仍能用",[false,true],[contains_choice(PrintDuel.activation_options(s,host),"起动1"),contains_choice(PrintDuel.activation_options(s,host),"起动2")])
	for n in 2: choose(PrintDuel.activation_options(s,host),"乘员1")
	check("移位后放置两个不同乘员",[["M1-64"],true,true],[F.ids(host.mounted_spirits),s.boards[0].has_unit_named(F.data("50").card_name),s.boards[0].has_unit_named(F.data("51").card_name)])
	check("剩第三名乘员时次数用尽",false,contains_choice(PrintDuel.activation_options(s,host),"起动2"))
	TurnSteps.end_turn(s)
	check("载具及离开组群的原乘员保护均到期",[false,false,false],[host.untargetable_magic,one.untargetable_magic,Veh.passenger(host,0).untargetable_magic])

func revisit() -> void:
	var s := setup("G1-08","h=*,01,21,15")
	var declarations := menu(s)
	check("宣言不公开手牌和战位",true,declarations.size()==1 and not contains_choice(declarations,"柏骥"),"时点","303.4.b")
	var steps := cast(s,"柏骥")
	check("结算选择四费战魂及六个空位，排除五费战魂和载具",true,not steps.is_empty() and steps[0].size()==6 and "柏骥" in str(steps) and "且风" not in str(steps) and "必沉号" not in str(steps),"时点","303.4.b")
	check("只移走选中的战魂，未占普通名额",[["G1-21","G1-15"],false],[F.ids(s.hand[0]),s.has_summoned_spirit_this_turn])
	var on: Dictionary = {"G1-19":"13","G1-37":"21","G1-72":"64","G1-73":"64","G1-74":"64","G1-79":"63"}
	var boosts: Dictionary = {"G1-37":[2,2],"G1-72":[0,2],"G1-73":[2,0]}
	for id: String in on:
		var base: String = on[id]
		s = setup(id,"h=*,* a="+base+" m=18,26,38")
		var host: UnitInstance = s.boards[0].attack_slots[0]
		var original := stats(host)
		check("魔法区满时仍可选合法宿主",true,not menu(s).is_empty(),"结界","405.2")
		cast(s)
		check("结界在宿主下方，原魔法区不变",[[id],["G1-18","G1-26","G1-38"]],[F.ids(host.attached_enchantments),F.ids(s.boards[0].magic_slots)],"结界","405.2、802.1")
		if F.data(id).is_unique_on_field:
			check("同名唯一结界已在战魂下时不能再用",true,menu(s).is_empty(),"结界","907.3")
		if id == "G1-19": check("进场抽一张",["G1-19","G1-07"],F.ids(s.hand[0]))
		var delta: Array = boosts.get(id,[0,0])
		check("只加一次印刷的组群修正",[original[0]+delta[0],original[1]+delta[1]],stats(host),"结界")
		if id == "G1-72": check("银鬃得到再生二",2,host.enchanted_regeneration)
		if id in ["G1-37","G1-73"]:
			TurnSteps.end_turn(s)
			TurnSteps.pass_start(s)
			check("跨回合继续突袭或先攻",true,host.enchanted_piercing if id=="G1-37" else host.strikes_first(),"结界","803.1、900")
		var entries := FM.entries(s,0)
		var enchant := {}
		for item: Dictionary in entries:
			if item.zone=="enchant" and item.card==F.data(id): enchant = item
		check("其他效果可找到宿主下的结界",true,not enchant.is_empty())
		if not enchant.is_empty():
			check("可独立移走结界",true,FM.destroy(s,0,enchant),"结界","802.5")
			check("同一条旧记录不能移除第二次",false,FM.destroy(s,0,enchant),"结界")
			check("即时撤销修正",original,stats(host),"结界","802.5")
			check("撤销授权的突袭、先攻、再生或迷彩",[false,false,0,false],[host.enchanted_piercing,host.enchanted_first,host.enchanted_regeneration,host.camouflaged])
		for destroy: bool in [false,true]:
			s = setup(id,"h=* a="+base)
			cast(s)
			host = s.boards[0].attack_slots[0]
			var pile := s.graveyard[0] if destroy else s.hand[0]
			s.leave_field(host,pile,null,false,destroy)
			check("宿主与结界均只移动一次 · "+("破坏" if destroy else "回手"),[1,1,0],[pile.count(F.data(base)),pile.count(F.data(id)),FM.entries(s,0).size()],"结界","802.4")
			if id=="G1-19" and not destroy: check("回手不应抹掉进场已抽的萤火虫",true,F.data("07") in s.hand[0] and s.hand[0].size()==3)
	s = setup("G1-19","h=* a=15")
	cast(s)
	check("海底人载具也能结界",["G1-19"],F.ids(s.boards[0].attack_slots[0].attached_enchantments))
	s = setup("G1-22","h=* a=20,07")
	var hand_opts := PrintDuel.zone_activation_options(s,0,F.data(code),"hand")
	check("手牌详情直列合法天行者，排除萤火虫",[true,false],[contains_choice(hand_opts,"雨艺"),contains_choice(hand_opts,"萤火虫")])
	choose(hand_opts,"雨艺")
	check("仅指定战魂得到防止",[true,false],[s.boards[0].attack_slots[0].prevent_all_damage,s.boards[0].attack_slots[1].prevent_all_damage])
	s = setup("G1-29","h=* a=11")
	check("按同名官网调整不选己方",true,menu(s).is_empty(),"版本","原图未限对方，调整未标系列")
	s = setup(code,"h=* A=11")
	cast(s)
	check("对方三费目标回卡组底",true,s.boards[1].attack_slots[0]==null and s.deck[1].back()==F.data("11"))
	s = setup("G1-37","h=* a=34")
	cast(s)
	check("虎牙与阿蛮自身地二无二同时成立",[6,6],stats(s.boards[0].attack_slots[0]))
	s = setup("G1-58","a=* g=79")
	choose(PrintDuel.entry_options(s,s.boards[0].attack_slots[0]),"愤怒的爪痕")
	check("从墓地移到本人下方，未另占魔法位",[[],["G1-79"],[]],[F.ids(s.graveyard[0]),F.ids(s.boards[0].attack_slots[0].attached_enchantments),F.ids(s.boards[0].magic_slots)])
	s = setup("G1-79","h=* a=63 A=11")
	cast(s)
	var wolf: UnitInstance = s.boards[0].attack_slots[0]
	var target: UnitInstance = s.boards[1].attack_slots[0]
	var choices := PrintDuel.activation_options(s,wolf)
	var selected := ""
	for label: String in choices:
		if "絮飞" in label and "愤怒的爪痕" in label: selected = label
	check("从宿主打开起动",true,not selected.is_empty())
	if not selected.is_empty():
		var queued := s.queue_chain_effect(0,wolf.card_data,"field",selected,choices[selected],false,wolf)
		check("入链时来源恢复为魔法，不能当战魂起动反制",true,queued and s.effect_chain.items.back().card==F.data(code) and s.effect_chain.items.back().source_zone=="magic","连锁")
		check("双方响应前不结算",4,target.current_dp)
		settle(s)
		check("造成两点伤害且限定一次",[2,false],[target.current_dp,contains_choice(PrintDuel.activation_options(s,wolf),"愤怒的爪痕")])
	s = setup(code,"h=* a=63 D=07")
	cast(s)
	CombatResolver.resolve_combat(s,s.boards[0].attack_slots[0],DEFENDER,0)
	drain(s)
	check("组群击破战魂后抽一张",["G1-07"],F.ids(s.hand[0]))

func kings() -> void:
	code = "G1-83"
	var pool := []
	for card: CardData in CardDatabase.get_all_cards():
		if card.id.get_slice("-",0) not in ["G1","G2","S1","S2","S3","M1","M2","M3"]: continue
		if "王" in card.subtypes and card.card_type==Enums.CardType.BATTLE_SPIRIT: pool.append(card.id)
	pool.sort()
	var printed_kings := KINGS.duplicate()
	printed_kings.sort()
	check("本轮战魂的精确王特征集合",printed_kings,pool,"复制")
	for id: String in KINGS:
		var s := setup(code,"a=*,"+id+" t=07,24,13,33,34,32,06")
		var witch: UnitInstance = s.boards[0].attack_slots[0]
		var donor: UnitInstance = s.boards[0].attack_slots[1]
		var options := PrintDuel.activation_options(s,witch)
		var caption := F.data(id).card_name
		check(id+" 可以作为王效果来源",true,contains_choice(options,caption),"复制")
		choose(options,caption)
		check(id+" 不改名、不取走王、不照抄攻防",true,witch.card_data==F.data(code) and witch.current_ap==0 and witch.max_dp==4 and donor in s.boards[0].face_up_units(),"复制","834")
		check(id+" 获得效果的对象是摩根",true,witch.has_skill(id),"复制")
		check(id+" 先攻突袭抗性按来源取得",[donor.card_data.first_strike,donor.card_data.has_piercing,donor.card_data.magic_resist],[witch.strikes_first(),witch.granted_piercing(),witch.temporary_magic_resist],"复制")
		if id=="G1-05": check("复制防守",true,witch.can_defend(),"复制")
		if id=="G1-60": check("复制双击",2,witch.get_max_attacks_per_turn(),"复制")
		check(id+" 同一回合不再重复复制",false,contains_choice(PrintDuel.activation_options(s,witch),"获得王"),"复制")
		s.leave_field(donor,s.hand[0])
		check(id+" 复制来源离场后保留快照",true,witch.has_skill(id),"复制")
		TurnSteps.end_turn(s)
		check(id+" 回手的是摩根，原王不重复回手",[1,1],[s.hand[0].count(F.data(code)),s.hand[0].count(F.data(id))],"复制")

func cross_pack() -> void:
	var s := setup("M3-07","a=* A=S1-03 h=S1-01 f=22200")
	var fox: UnitInstance = s.boards[0].attack_slots[0]
	var bird: UnitInstance = s.boards[1].attack_slots[0]
	choose(PrintDuel.entry_options(s,fox),"攻击区2")
	check("阿紫控制神速之鹰，不改拥有者",[0,1,true],[bird.owner_id,bird.true_owner(),s.boards[0].attack_slots[1]==bird],"跨包","804.5")
	choose(Shift.choices(s,0,F.data("S1-01")))
	var shifted: UnitInstance = s.boards[0].attack_slots[1]
	check("替换前的鸟回对方手，武装雄鹰进场放指示物",[["S1-03"],[5,4]],[F.ids(s.hand[1]),stats(shifted)],"跨包","804.5")
	TurnSteps.end_turn(s)
	drain(s)
	check("继承回合末待机，只将新鸟还给新鸟拥有者",[1,0,1,true],
		[s.hand[0].count(F.data("S1-01")),s.hand[1].count(F.data("S1-01")),s.hand[1].count(F.data("S1-03")),s.boards[0].attack_slots[1]==null],"跨包","804.5")
	s = setup("M2-118","h=27 a=* t=07,11")
	cast(s)
	drain(s)
	check("上升气流使魔宠因效果离场，回手后抽一张",["M2-118","G1-07"],F.ids(s.hand[0]),"跨包")
	s = setup(code,"a=05 D=* T=07,11")
	CombatResolver.resolve_combat(s,s.boards[0].attack_slots[0],DEFENDER,0)
	drain(s)
	check("被辰轩战斗破坏不触发因效果离场",[[code],[],["G1-07","G1-11"]],[F.ids(s.graveyard[1]),F.ids(s.hand[1]),F.ids(s.deck[1])],"跨包")
	s = setup("M3-109","a=01 D=71 M=*")
	CombatResolver.resolve_combat(s,s.boards[0].attack_slots[0],DEFENDER,0)
	drain(s)
	check("骷髅领主因战斗破坏送墓，死亡气息仅造成两点", [28,true],[s.player_hp[0],F.data("71") in s.graveyard[1]],"跨包")
	s = setup(code,"h=75 f=55555 D=71 M=*")
	cast(s)
	drain(s)
	check("暗黑破坏魔法送墓亡灵，死亡气息不发动",[30,true],[s.player_hp[0],F.data("71") in s.graveyard[1]],"跨包")
	for tree: String in ["M2-91","G2-201"]:
		s = setup(tree,"m=* g=M3-71 h=76 A=13")
		cast(s,"攻击区1")
		drain(s)
		check("百鬼夜行置入无头骑士，墓地失效压住自身进场",[true,true],[s.boards[0].attack_slots[0]!=null,s.boards[1].attack_slots[0]!=null],"跨包","600.4")
		s = setup(tree,"m=* a=71 g=M3-70")
		s.leave_field(s.boards[0].attack_slots[0],s.graveyard[0],null,false,true,1)
		drain(s)
		check("骷髅领主送墓时自身失效，不得放置战法师",[true,0],[F.data("M3-70") in s.graveyard[0],s.boards[0].face_up_units().size()],"跨包","600.4")
		s = setup(tree,"M=* a=21 m=80 t=07,24")
		s.leave_field(s.boards[0].attack_slots[0],s.graveyard[0],null,false,true,1)
		drain(s)
		check("墓地失效不阻止场上的圣杯观察英灵送墓",["G1-07"],F.ids(s.hand[0]),"跨包","600.4")
	s = setup("S2-06","a=* A=M1-97")
	var magnet: UnitInstance = s.boards[0].attack_slots[0]
	choose(PrintDuel.entry_options(s,magnet),"恶梦战马")
	check("结界对方战马后不能复制实体",[1,null,[4,4]],[magnet.attached_arms.size(),s.boards[1].attack_slots[0],stats(magnet)],"跨包")
	s.leave_field(magnet,s.hand[0])
	check("磁石巨人回手，灵魂武装按原主归还",[[code],["M1-97"]],[F.ids(s.hand[0]),F.ids(s.hand[1])],"跨包","802.4")
	s = setup("S2-06","a=* A=M1-97")
	magnet = s.boards[0].attack_slots[0]
	choose(PrintDuel.entry_options(s,magnet),"恶梦战马")
	var release := PrintDuel.activation_options(s,magnet)
	check("场上唯一武装占同名，但解放自身可选空位",[false,true],[s.boards[0].allows_unit(F.data("M1-97")),contains_choice(release,"防区3")],"跨包","827.2、907.2")
	choose(release,"防区3")
	var horse: UnitInstance = s.boards[0].defense_slots[2]
	check("原主为对方的战马解放至己方防守区",[true,[3,3],0],[horse!=null and horse.true_owner()==1,stats(magnet),magnet.attached_arms.size()],"跨包")
	if horse:
		s.leave_field(horse,s.hand[0])
		check("解放后战马仍归原主手牌",[[],["M1-97"]],[F.ids(s.hand[0]),F.ids(s.hand[1])],"跨包")
	for zone: String in ["top","bottom","banish","stone"]:
		s = setup("S2-06","a=* A=M1-97 T=07,11")
		magnet = s.boards[0].attack_slots[0]
		choose(PrintDuel.entry_options(s,magnet),"恶梦战马")
		match zone:
			"top","bottom":
				s.leave_field(magnet,s.deck[0],null,zone=="top")
				var sequence := ["M1-97","G1-07","G1-11"] if zone=="top" else ["G1-07","G1-11","M1-97"]
				check("归各自卡组，保留"+zone+"顺序",sequence,F.ids(s.deck[1]),"跨包","802.4")
			"banish":
				s.leave_field(magnet,s.removed[0])
				check("基底移出，武装进原主移出区",[[code],["M1-97"]],[F.ids(s.removed[0]),F.ids(s.removed[1])],"跨包","802.4")
			"stone":
				s.leave_field(magnet,s.stones[0])
				check("基底转石，武装失去合格基底破坏",[[code],["M1-97"]],[F.ids(s.stones[0]),F.ids(s.graveyard[1])],"跨包","802.8")
	s = setup("S3-01","a=* A=M3-119,01 f=44400 F=1")
	var dragon: UnitInstance = s.boards[1].attack_slots[0]
	check("岚龙在场减一，改变战斗伤害后最低费用集合",4,dragon.field_total_cost(),"跨包")
	CombatResolver.resolve_combat(s,s.boards[0].attack_slots[0],Enums.TargetType.PLAYER,0)
	var labels := str(drain(s,"岚龙"))
	check("最低费用比较使用场上合计法力",true,"岚龙" in labels and "柏骥" in labels and s.deck[1].back()==F.data("M3-119"),"跨包")
