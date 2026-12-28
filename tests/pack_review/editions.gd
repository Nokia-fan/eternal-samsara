extends "res://tests/pack_review/checks.gd"

## 固定出牌方和牌序，分别走真实印号。预期同时检查对手、牌区、身份和使用中的副本。
const Inventory := preload("res://tests/PrintInventory.gd")

func run() -> void:
	seed(57102)
	CardDatabase.initialize()
	names()
	quick()
	activations()
	special()
	var failed := 0
	for item: Dictionary in audits:
		if not item.ok:
			print("FAIL ",item.id," ",item.test," | ",item.want," | ",item.got)
			failed += 1
	F.dump("editions",{"checks":audits,"engine":Engine.get_version_info().string})
	print("EDITIONS_COMPLETE checks=",audits.size()," deviations=",failed)
	quit(1 if failed else 0)

func _same_limit(ids: Array,side: Array = []) -> bool:
	var result := DeckManager.validate_deck(ids,[],side)
	return result.errors.any(func(line: String) -> bool: return "超出同名卡" in line)

func names() -> void:
	code = "M3-19"
	check("两号原图题名",["黄道卫士—玛莉蒂丝","黄道卫士—玛莉蒂丝"],[F.data(code).card_name,F.data("G2-45").card_name],"校字")
	check("混用三张允许",false,_same_limit([code,code,"G2-45"]),"构筑","100.2")
	check("第四张同名在主卡组仍超限",true,_same_limit([code,code,"G2-45","G2-45"]),"构筑","100.2")
	check("第四张同名在备牌仍超限",true,_same_limit([code,code,"G2-45"],["G2-45"]),"构筑","100.2")
	var ship := setup("M3-29","a=* h=G2-38")
	var printed := "最强·最恶·无敌旗舰—真·海煞号"
	check("两版资料图和实拍同读最恶",[printed,printed],[F.data(code).card_name,F.data("G2-38").card_name],"校字")
	check("两版海煞号混用三张合法",false,_same_limit([code,"G2-38","G2-38"]),"构筑","100.2")
	check("主备牌合计第四张同名超限",true,_same_limit([code,code,"G2-38"],["G2-38"]),"构筑","100.2")
	check("场上已有 M3 版时不能另放 G2 版",false,ship.boards[0].allows_unit(F.data("G2-38")),"规则","907.2")
	var s := setup("M3-24","a=* h=G2-52")
	check("暴烈怒涛号与时空尖兵前缀各按题名",false,_same_limit([code,code,code,"G2-52","G2-52","G2-52"]),"构筑","202.1")
	check("原名不同，两号均可在场",true,s.boards[0].allows_unit(F.data("G2-52")),"规则","907.2")
	check("同本来名仍须场上唯一",false,s.boards[0].allows_unit(F.data(code)),"规则","907.2")

func _play(id: String,config: String) -> GameState:
	var s := setup(id,config)
	s.has_placed_mana_this_turn = true
	var start := Inventory.capture(s)
	var logs: Array[String] = []
	PrintDuel.prepare(s,0,logs,1)
	drain(s)
	check("AI 已宣言",true,not logs.is_empty(),"人机")
	check("结算清空",[0,false,-1,0],[s.effect_chain.items.size(),s.effect_chain.is_open,s.response_player,s.pending_leave_triggers.size()],"连锁","304")
	check("按原主核对全部区域",start,Inventory.capture(s),"守恒","600.3")
	return s

func quick() -> void:
	for id: String in ["M1-103","G2-187"]:
		var s := _play(id,"h=* H=M1-109 A=M1-28 F=1100")
		check("冰澈弹打对手，敌手牌不动",[[id],28,["M1-109"]],[F.ids(s.graveyard[0]),s.player_hp[1],F.ids(s.hand[1])],"人机")
	for id: String in ["M1-109","G2-176"]:
		var s := _play(id,"h=* a=M1-23,M1-28 t=M1-94,M1-92")
		check("深潜仅保护海底人载具并抽一",[[id],false,true,["M1-94"]],[F.ids(s.graveyard[0]),s.boards[0].attack_slots[0].has_stealth,s.boards[0].attack_slots[1].has_stealth,F.ids(s.hand[0])],"人机")
	for id: String in ["M1-110","G2-175"]:
		var s := _play(id,"h=* a=M1-28 A=M1-38 t=M1-95,M1-85")
		check("海流操控回手与抽牌",[[id],["M1-38"],["M1-95"]],[F.ids(s.graveyard[0]),F.ids(s.hand[1]),F.ids(s.hand[0])],"人机")
	for id: String in ["M1-111","G2-173"]:
		var s := _play(id,"h=* a=M1-28 A=M1-30")
		check("断水鳍锋回手海底人并造成四点物理伤害",[[id],["M1-28"],1],[F.ids(s.graveyard[0]),F.ids(s.hand[0]),s.boards[1].attack_slots[0].current_dp],"人机")
	for id: String in ["M1-132","G2-209"]:
		var s := _play(id,"h=* s=M1-149,M1-37 t=M1-80,M1-77,M1-20 f=-")
		check("回收反抗军石并重置另一枚石",[[id],["M1-20"],2,2],[F.ids(s.graveyard[0]),F.ids(s.deck[0]),s.hand[0].size(),s.stones[0].size()],"人机")
	for id: String in ["M1-135","G2-241"]:
		var s := _play(id,"h=*")
		check("狼血沸腾作为持续魔法",[[id],[]],[F.ids(s.boards[0].magic_slots),F.ids(s.graveyard[0])],"人机")
	for id: String in ["M3-96","G2-219"]:
		var s := _play(id,"h=*,07 t=13,24,07")
		check("使用中的虚幻的现世不计手牌，抽两张",[[id],["G1-07"],3],[F.ids(s.graveyard[0]),F.ids(s.deck[0]),s.hand[0].size()+s.boards[0].face_up_units().size()],"人机")

func activations() -> void:
	for id: String in ["G2-28","M1-26"]:
		var s := _play(id,"a=*,M1-36 A=M1-04")
		check("贝鲁夫未牺牲自己，选择另一己方战魂伤害敌人",[id,["M1-36"],["M1-04"]],[s.boards[0].attack_slots[0].card_data.id,F.ids(s.graveyard[0]),F.ids(s.graveyard[1])],"人机")
	for id: String in ["G2-83","M1-38"]:
		var s := _play(id,"a=* s=M1-34 t=M1-06,M1-20")
		check("巨颚转出沙怒战魂后补石",[["M1-06"],["M1-20"],2],[F.ids(s.stones[0]),F.ids(s.deck[0]),s.boards[0].face_up_units().size()],"人机")

func special() -> void:
	for id: String in ["G2-05","M2-02"]:
		var s := setup(id,"a=* t=10,07,M1-100,M1-101")
		var u: UnitInstance = s.boards[0].attack_slots[0]
		var options := PrintDuel.G1G2.entry_options(s,u) if id == "G2-05" else PrintDuel.entry_options(s,u)
		var labels := choose(options,"复燃")
		check("锻造师只检索指定两种卡",[["M1-101"],3,false],[F.ids(s.hand[0]),s.deck[0].size(),"火种" in str(labels)],"实卡")
	for id: String in ["M2-54","G2-127"]:
		var s := setup(id,"A=*")
		s.begin_priority_window(1)
		var offers := Response.activated_effect_options(s,1).filter(func(item: Dictionary) -> bool: return item.card == F.data(id))
		check("残酷天使两印均可响应",1,offers.size(),"响应")
		if offers.is_empty(): continue
		var item: Dictionary = offers.front()
		var action := BattleAI.choose_resolution_option(1,item.options)
		check("通过真正来源起动",true,s.queue_chain_effect(1,item.card,item.source,action.label,action.effect,true,item.get("source_unit")),"响应")
		settle(s)
		check("护盾三神圣伤害",[27,30,[id]],[s.player_hp[0],s.player_hp[1],F.ids(s.graveyard[1])],"响应")
