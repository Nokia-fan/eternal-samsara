extends "res://tests/pack_review/checks.gd"

## 跨组群反例。先以实卡布置，使用真实结算和触发队列；只为制造边界直接布置已有伤害等标志。
const EC := preload("res://core/EarlyCombat.gd")
const Auras := preload("res://core/EarlyAuras.gd")
const Members := preload("res://core/M1Units.gd")

func run() -> void:
	seed(581)
	CardDatabase.initialize()
	aura_loss()
	priority()
	shift_and_rainbow()
	replacement_tokens()
	var failed := 0
	for item: Dictionary in audits:
		if not item.ok:
			print("FAIL ",item.id," ",item.test," | ",item.want," | ",item.got)
			failed += 1
	F.dump("boundaries",{"checks":audits,"engine":Engine.get_version_info().string})
	print("BOUNDARIES_COMPLETE checks=",audits.size()," deviations=",failed)
	quit(1 if failed else 0)

func aura_loss() -> void:
	var s := setup("G1-47","a=* g=* A=07")
	var u: UnitInstance = s.boards[0].attack_slots[0]
	check("墓地一名军团姬，场上有两防",[2,2],stats(u))
	u.current_dp = 1
	activate(s)
	drain(s)
	check("移出同名牌后防御降到零，实际腾空槽位",[true,["G1-47"],["G1-47"]],[s.boards[0].attack_slots[0]==null,F.ids(s.removed[0]),F.ids(s.graveyard[0])],"自动式","801.1、209.6")
	TurnSteps.end_turn(s)
	check("跨回合没有零防单位复活",true,s.boards[0].attack_slots[0]==null)
	s = setup("G1-37","a=21 h=*")
	cast(s)
	u = s.boards[0].attack_slots[0]
	u.current_dp = 2
	FM.destroy(s,0,FM.entries(s,0,false)[0])
	check("失去结界的战魂防御力为零，结界和战魂各落墓一次",[true,1,1],[s.boards[0].attack_slots[0]==null,s.graveyard[0].count(F.data("21")),s.graveyard[0].count(F.data("37"))],"结界","801.1、802.5")
	s = setup("G1-34","a=* f=3300")
	u = s.boards[0].attack_slots[0]
	check("被压制前满足地二无二",[4,4],stats(u))
	u.suppress_effects_this_turn()
	check("失去效果，立即撤销自身自动修正",[3,1],stats(u),"自动式","209.6")
	s = setup("S3-01","a=* A=S1-03 M=S1-04")
	var bird: UnitInstance = s.boards[1].attack_slots[0]
	check("鸟受神速，艾奥罗斯在场时魔法失效",4,bird.current_ap)
	s.boards[0].attack_slots[0].suppress_effects_this_turn()
	check("艾奥罗斯失效时立即恢复神速的光环",5,bird.current_ap,"自动式","209.6")
	s = setup("G1-35","a=* A=21")
	u = s.boards[0].attack_slots[0]
	u.suppress_effects_this_turn()
	check("剑战虎被压制后无自动免疫",false,u.tiger_immune,"自动式")

func priority() -> void:
	var s := setup("G1-22","a=01 D=20 H=* F=-")
	var report := CombatResolver.resolve_combat(s,s.boards[0].attack_slots[0],DEFENDER,0,null,true,true)
	check("仅手牌弃置规则也打开战斗自由时机二",true,report.get("awaiting_response",false),"优先权","503.7.a")
	if report.get("awaiting_response",false):
		s.pass_response_priority(0)
		var found := false
		for entry: Dictionary in Response.activated_effect_options(s,1):
			if entry.card != F.data("22"): continue
			found = true
			choose(entry.options,"雨艺")
			s.rule_action_resolved(1)
			break
		check("响应方有可用的手牌规则",true,found)
		for i in 3:
			if s.response_player < 0: break
			s.pass_response_priority(s.response_player)
		CombatResolver.resume_combat(s)
		check("舍弃成功，雨艺防止本次战斗伤害",[[2,4],["G1-22"]],[stats(s.boards[1].defense_slots[0]),F.ids(s.graveyard[1])])
	s = setup("G1-65","a=01 D=*")
	report = CombatResolver.resolve_combat(s,s.boards[0].attack_slots[0],DEFENDER,0,null,true,true)
	check("仅场上起动也能取得响应窗口",true,report.get("awaiting_response",false),"优先权","503.7.a")
	s = setup("G1-07","a=01 D=*")
	report = CombatResolver.resolve_combat(s,s.boards[0].attack_slots[0],DEFENDER,0,null,true,true)
	check("没有行动时不额外打断战斗",false,report.get("awaiting_response",false))

func shift_and_rainbow() -> void:
	for lotus: String in ["M3-16","G2-58"]:
		var s := setup(lotus,"a=*,S1-03 h=S1-01 f=00000")
		check("法力石视为任意属性也适用于变幻",false,Shift.choices(s,0,F.data("S1-01")).is_empty(),"费用","913.4")
		check("五枚火石不修改实体属性",[0,0,0,0,0],s.mana_zone[0])
		s = setup(lotus,"a=*,34 f=0000")
		check("法力石可以充抵地二无二",[4,4],stats(s.boards[0].attack_slots[1]))
		s = setup(lotus,"a=*,S1-03 h=S1-01 f=0000")
		check("允许改色仍须满足总门槛",true,Shift.choices(s,0,F.data("S1-01")).is_empty())
	var s := setup("S1-01","h=* a=S1-03 f=22200")
	var old: UnitInstance = s.boards[0].attack_slots[0]
	PrintDuel.attach_arm(old,F.data("M1-97"))
	s.exile_on_leave[old] = true
	choose(Shift.choices(s,0,F.data(code)))
	var now: UnitInstance = s.boards[0].attack_slots[0]
	var arm_count := s.graveyard[0].count(F.data("M1-97")) + s.removed[0].count(F.data("M1-97"))
	if now: arm_count += F.ids(now.attached_arms).count("M1-97")
	check("替换时旧形改为移出，武装不消失",1,arm_count,"替换","804")
	check("替换受离场改向时仍保持一张实体在原位",true,now != null,"替换","804")

func replacement_tokens() -> void:
	var s := setup("G1-17","h=* a=M1-97")
	cast(s,"攻击区2")
	var token: UnitInstance = s.boards[0].attack_slots[1]
	if not token:
		for member: UnitInstance in s.boards[0].face_up_units():
			if member.card_data.id.begins_with("TOKEN-"): token = member
	check("实际召唤水龙替代指示物",true,token!=null)
	if not token: return
	check("不能作为魔法结界基底",false,token.allows_enchant(0,F.data("37")),"结界","828.8.3")
	check("战区灵魂武装也不能结界于指示物",false,contains_choice(PrintDuel.activation_options(s,s.boards[0].attack_slots[0]),"水龙"),"结界","828.8.3")
