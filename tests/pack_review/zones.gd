extends "res://tests/pack_review/checks.gd"

## 不以终局中仍有该卡为唯一证据。逐步核对放置、置石、移位和再离场。
const Members := preload("res://core/M1Units.gd")
const Auras := preload("res://core/EarlyAuras.gd")
const Inventory := preload("res://tests/PrintInventory.gd")

func run() -> void:
	seed(519)
	CardDatabase.initialize()
	rose()
	grave_mute()
	end_step()
	passenger()
	extra()
	spell_failure()
	x_cost()
	var failed := 0
	for item: Dictionary in audits:
		if not item.ok:
			print("FAIL ",item.id," ",item.test," | ",item.want," | ",item.got)
			failed += 1
	F.dump("zones",{"checks":audits,"engine":Engine.get_version_info().string})
	print("ZONES_COMPLETE checks=",audits.size()," deviations=",failed)
	quit(1 if failed else 0)

func rose() -> void:
	for owner in 2:
		var s := setup("G1-50","a=51 h=* f=440 g=13 G=13")
		var original := Inventory.capture(s)
		var u: UnitInstance = s.boards[0].attack_slots[0]
		s.leave_field(u,s.graveyard[0],null,false,true,1)
		var options := PrintDuel.leave_trigger_options(s)
		check("只提供破坏瞬间的五个空位和放弃",[6,false],[options.size(),contains_choice(options,"攻击区1")],"规则","801.4")
		if options.is_empty(): continue
		var follow := PrintDuel.resolve(options.values()[0])
		check("己方与对方同名墓地牌分列，不可选刚被破坏的法拉度",[2,true,true,false],[follow.size(),contains_choice(follow,"己方墓地"),contains_choice(follow,"对方墓地"),contains_choice(follow,"法拉度")],"对象","200.4.e、826.3")
		check("选定全部对象前白玫瑰还在手中",true,F.data(code) in s.hand[0])
		choose(follow,"对方墓地" if owner else "己方墓地")
		check("白玫瑰进防守区，置石不耗通常一次",[true,4,false,owner],[s.boards[0].defense_slots[0]!=null,s.stones[0].size(),s.has_placed_mana_this_turn,s.stone_owner(0,3)])
		check("放置后按原主持牌数守恒",true,original==Inventory.capture(s))
		var serial := s.stone_id(0,3)
		s.move_stone_out(0,0,"hand")
		check("前石离场时，后石仍按原持有人识别",[2,owner],[s.stone_index(0,serial),s.stone_owner(0,2)],"归属","600.3")
		s.move_stone_out(0,2,"grave")
		check("被破坏的石由原主持有，原有同名牌完整",[1,1,true],[s.graveyard[0].count(F.data("13")),s.graveyard[1].count(F.data("13")),Inventory.capture(s)==original],"归属","600.3")
	var duel := setup("G1-50","a=* h=* f=440 g=07")
	duel.leave_field(duel.boards[0].attack_slots[0],duel.graveyard[0],null,false,true,1)
	var choice := false
	for item: Dictionary in duel.pending_leave_triggers: choice = choice or item.get("rose_hand",false)
	check("场上同名牌破坏时仍占位，不产生手牌规则",false,choice,"唯一","801.4、907.2")
	duel = setup(code,"a=51 h=* f=440")
	duel.leave_field(duel.boards[0].attack_slots[0],duel.graveyard[0],null,false,true,1)
	check("破坏瞬间空墓地，不允许指定刚被破坏的卡",true,duel.pending_leave_triggers.is_empty(),"对象","303.1.e、826.3")
	duel = setup(code,"a=51 h=* f=440 G=13")
	duel.leave_field(duel.boards[0].attack_slots[0],duel.graveyard[0],null,false,true,1)
	drain(duel,"对方墓地")
	check("只有对方墓地有牌也可置入法力区",4,duel.stones[0].size())
	if duel.stones[0].size()==4:
		var jack := UnitInstance.new(F.data("13"),0,1,ATK)
		duel.boards[0].place_unit(jack,ATK,1)
		duel.take_stone(0,3,jack)
		duel.leave_field(jack,duel.hand[0])
		check("石变战魂再回手，仍按原主处理",[[],["G1-13"]],[F.ids(duel.hand[0]),F.ids(duel.hand[1])],"归属","600.3")

func grave_mute() -> void:
	for id: String in ["G1-49","G1-50","G1-83"]:
		for mute: String in ["M2-91","G2-201"]:
			var s := setup(id,"a=* M="+mute+" h=51 t=47,06,07")
			s.leave_field(s.boards[0].attack_slots[0],s.graveyard[0],null,false,false,1)
			check("进入失效墓地不派发自身离场 · "+mute,true,s.pending_leave_triggers.is_empty(),"时点","600.4")
			s = setup(id,"a=* M="+mute+" h=51 t=47,06,07")
			s.leave_field(s.boards[0].attack_slots[0],s.hand[0],null,false,false,1)
			check("同一失效场面，回手仍有离场 · "+mute,false,s.pending_leave_triggers.is_empty(),"时点","600.4")
	var s := setup("G1-74","a=64 M=M2-91 h=*")
	cast(s)
	s.record_grave(1,F.data("10"),"chain")
	drain(s,"对方玩家")
	check("墓地效果失效不影响场上的龙人凭依",28,s.player_hp[1],"触发","600.4")

func end_step() -> void:
	for id: String in ["01","49","13"]:
		var s := setup("G1-08","a=15 h=*,"+id+" t=47,24,21")
		cast(s)
		drain(s)
		var u: UnitInstance = s.boards[0].attack_slots[1]
		if id=="13" and u:
			check("杰克可以在回合结束前搭载",true,Veh.attach(s,s.boards[0].attack_slots[0],u.card_data,u))
		TurnSteps.end_turn(s)
		if id=="01": check("柏骥不受魔法的延迟移出",true,u!=null and u in s.boards[0].face_up_units(),"待机","305.6")
		elif id=="49":
			check("己方魔法移出铃兰不触发我方以外的检索",[["G1-49"],[],0],[F.ids(s.removed[0]),F.ids(s.hand[0]),s.pending_leave_triggers.size()],"待机","305.6")
		else:
			check("到期的移出跟随乘员，载具继续占位",[["G1-13"],0],[F.ids(s.removed[0]),s.boards[0].attack_slots[0].mounted_spirits.size()],"待机","802.7、842.1")
	var s := setup("G1-83","a=*,M1-38,04 t=06,24,07")
	var queen: UnitInstance = s.boards[0].attack_slots[0]
	activate(s,"辰轩")
	check("取得王效果后可以搭载",true,Veh.attach(s,s.boards[0].attack_slots[1],queen.card_data,queen))
	s.next_turn(true)
	s.pass_response_priority(0)
	s.pass_response_priority(1)
	drain(s,"墨灵")
	check("回合末摩根脱离载具回手，仍可触发离场",true,queen.card_data in s.hand[0] and F.data("06") in s.hand[0],"待机","802.7")

func passenger() -> void:
	var s := setup("G1-27","a=15,13 h=*")
	var boat: UnitInstance = s.boards[0].attack_slots[0]
	var jack: UnitInstance = s.boards[0].attack_slots[1]
	check("乘员挂接",true,Veh.attach(s,boat,jack.card_data,jack))
	check("回手菜单区分载具和乘员",true,contains_choice(menu(s),"乘员1"),"对象","802.7")
	cast(s,"杰克")
	check("只回手乘员，载具独立留场",[["G1-13"],true,0],[F.ids(s.hand[0]),boat in s.boards[0].face_up_units(),boat.mounted_spirits.size()])
	s = setup("G1-28","d=15,13 h=*")
	boat = s.boards[0].defense_slots[0]
	jack = s.boards[0].defense_slots[1]
	Veh.attach(s,boat,jack.card_data,jack)
	check("移动战区的效果不能单独挪乘员",false,contains_choice(menu(s),"杰克"),"对象","802.6")
	s = setup("G1-19","a=15,13 h=*")
	boat = s.boards[0].attack_slots[0]
	jack = s.boards[0].attack_slots[1]
	cast(s,"杰克")
	Veh.attach(s,boat,jack.card_data,jack)
	check("乘员迷彩保护整个组群",[true,true],[boat.camouflaged,jack.camouflaged],"结界","803.1、803.2")
	Members.leave(s,jack,s.hand[0])
	check("乘员离场带走结界，解除载具的迷彩",[false,true,true],[boat.camouflaged,F.data("19") in s.hand[0],jack.card_data in s.hand[0]],"结界","802.4")
	s = setup("G1-37","a=15,14 h=*")
	boat = s.boards[0].attack_slots[0]
	var rider: UnitInstance = s.boards[0].attack_slots[1]
	cast(s,"戈娜")
	Veh.attach(s,boat,rider.card_data,rider)
	check("虎牙与戈娜的组群修正分别只计算一次",[[4,7],[6,7]],[stats(boat),stats(rider)],"结界","803.2")
	s = setup("G1-81","a=* A=12")
	var host: UnitInstance = s.boards[1].attack_slots[0]
	PrintDuel.attach_arm(host,F.data("AS-06"),0)
	activate(s,"流刃")
	check("我方拥有但在对方场上的武装可以指定，归还原主",[[],["AS-06"],[]],[F.ids(host.attached_arms),F.ids(s.hand[0]),F.ids(s.hand[1])],"归属","600.3、830.3")

func extra() -> void:
	var s := setup("G1-53","h=* l=18 g=07,11,21,24,G2-40")
	cast(s)
	check("额外构筑战魂改为移出，仅四张置底时不治疗",[["G2-40"],["G1-07","G1-11","G1-21","G1-24"],18],
		[F.ids(s.removed[0]),F.ids(s.deck[0].slice(-4)),s.player_hp[0]],"额外构筑","924.3")
	s = setup("G1-53","h=* l=18 g=07,11,21,24,31")
	cast(s)
	check("五张战魂均置底后治疗7点",[["G1-07","G1-11","G1-21","G1-24","G1-31"],25],
		[F.ids(s.deck[0].slice(-5)),s.player_hp[0]],"结算","826")
	s = setup("G1-27","h=* a=11")
	var host: UnitInstance = s.boards[0].attack_slots[0]
	preload("res://core/M23Enchants.gd").attach(s,0,F.data("G2-172"),host)
	s.leave_field(host,s.hand[0])
	check("额外构筑结界跟随宿主回手时改为移出",[true,false],[F.data("G2-172") in s.removed[0],F.data("G2-172") in s.hand[0]],"额外构筑","924.3")

func spell_failure() -> void:
	for id: String in ["G1-09","G1-10","G1-10-SP37","G1-17"]:
		var s := setup(id,"h=* a=13 m=S3-04 M=38 t=21,07")
		var part := "杰克" if id.begins_with("G1-10") else "攻击区 2" if id=="G1-17" else "魔力种子"
		check("首次指定合法目标或战位",true,declare(s,part))
		if id == "G1-09": FM.destroy(s,1,FM.entries(s,1,false)[0])
		if id.begins_with("G1-10"): s.boards[0].attack_slots[0].temporary_own_immunity = true
		if id == "G1-17": s.boards[0].place_unit(UnitInstance.new(F.data("07"),0,1,ATK),ATK,1)
		settle(s)
		check("响应后失效只送墓，不广播使用成功和抽牌",[1,0,2],[s.graveyard[0].count(F.data(id)),s.boards[0].magic_counters.get(0,0),s.deck[0].size()],"结算","303.5、305.7")
		s = setup(id,"h=* a=13 m=S3-04 M=38 t=21,07")
		cast(s,part)
		check("有效目标对照，灵能正好增加一枚",1,s.boards[0].magic_counters.get(0,0),"结算","305.2")
	var s := setup("G1-10","h=*")
	s.used["player_opponent_immunity_1"] = true
	check("仅有免疫玩家时不可指定",true,menu(s).is_empty(),"对象","831.1")

func x_cost() -> void:
	var s := setup("M3-106","A=03,64,13")
	var x := F.data(code)
	var enemy := s.boards[1]
	check("X 由另一效果参照时取零，固定暗二仍计费",[true,2],[x.variable_cost,x.total_cost],"费用","818.2")
	for i in 2: check("抗性挡住固定二费 · "+str(i+1),true,enemy.immune_to_opponent_magic_effects(enemy.attack_slots[i],x),"费用","917.2")
	Auras.attach(s,1,F.data("19"),enemy.attack_slots[2])
	check("仿生迷彩阻止固定部分不超过四费的变费牌",false,enemy.attack_slots[2].allows_effect(0,x),"费用","818.2")
