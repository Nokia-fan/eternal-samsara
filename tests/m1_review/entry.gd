extends "res://tests/m1_review/law.gd"

## 209.4.e、209.4.f、303、826。独立验证可以不触发、未检视时不泄露及中途对象失效。
const Inventory := preload("res://tests/PrintInventory.gd")

func run() -> void:
	_decline()
	_mandatory()
	_hidden()
	_invalidated()
	_grave_copy()
	_inventory()

func _decline() -> void:
	for id: int in [2,5,6,7,8,11,12,14,16,18,19,30,49,53,54,55,63,64,71,83]:
		var s := state([16,84])
		var u := put(s,id)
		stones(s,"火",1)
		s.graveyard[0] = cards([9,129])
		s.deck[0] = cards([33,77,1,22])
		var foe := put(s,77,0,1)
		assert(s.boards[1].place_magic(card(125),0))
		var choices := PrintDuel.entry_options(s,u)
		check(id,"可选择发动或放弃进场效果",choices.size() >= 2 and str(choices.keys()).count("不发动") == 1,choices.keys())
		var next := choose(choices,"不发动")
		check(id,"放弃后不取牌、不洗牌、不受伤、不改变战区",next.is_empty() and s.hand[0] == cards([16,84]) and s.deck[0] == cards([33,77,1,22]) and s.graveyard[0] == cards([9,129]) and s.boards[1].magic_slots[0] == card(125) and s.boards[1].attack_slots[0] == foe and foe.current_dp == 3 and s.player_hp[1] == 30 and s.pending_leave_triggers.is_empty())

func _mandatory() -> void:
	var s := state()
	var singer := put(s,22)
	var offer := PrintDuel.entry_options(s,singer,false)
	check(22,"从其他区放置，进场抽牌没有放弃项",offer.size()==1 and "不发动" not in str(offer.keys()))
	choose(offer)
	check(22,"未消耗手牌部署，抽走卡组顶",s.hand[0]==[card(1)] and not s.spirit_used(0))
	s = state()
	var firefly := put(s,52)
	s.deck[0] = cards([1,20,50,54,55])
	offer = PrintDuel.entry_options(s,firefly)
	check(52,"进场必检视，仅展示顶四范围内的两张琉璃",offer.size()==2 and "不发动" not in str(offer.keys()) and "幻惑夜蛾" not in str(offer.keys()))
	choose(offer,"展示并加入手牌 · 月舞彩蝶")
	check(52,"所选卡加入手牌，未选与范围外的留在卡组",s.hand[0]==cards([54]) and s.deck[0].size()==4 and s.deck[0].has(card(55)) and s.deck[0].has(card(50)))

func _hidden() -> void:
	for id: int in [5,30]:
		var s := state()
		var source := put(s,id)
		s.deck[0] = cards([33,1,31,2])
		var yes := PrintDuel.entry_options(s,source)
		s.deck[0] = cards([16,17,18,19])
		var no := PrintDuel.entry_options(s,source)
		check(id,"未知牌面是否命中都给相同的第一层决定",yes.keys() == no.keys() and "雪凌" not in str(yes.keys()))
		var next := choose(no,"检视")
		if id==30:
			check(30,"没有海底人时，仅向操作者显示顶四",next.size()==1 and "企鹅" in str(next.keys()) and "企鹅" not in EffectChain.public_label(next.keys()[0]))
			choose(next)
		check(id,"未命中也完成检视，不会凭空取牌",s.deck[0].size()==4 and s.hand[0].is_empty() and s.graveyard[0].is_empty())
	var s := state()
	var eva := put(s,83)
	s.mana_zone[1] = [Enums.Element.LIGHT]
	s.free_mana_count[1] = 1
	check(83,"只有自由法力不视为对方多一张法力石",PrintDuel.entry_options(s,eva).is_empty())
	s.add_stone(1,card(144))
	check(83,"无法力纹章的实体石仍计入张数",s.mana_count(1)==1 and not PrintDuel.entry_options(s,eva).is_empty())

func _invalidated() -> void:
	var s := state()
	var master := put(s,8)
	var foe := put(s,7,0,1)
	s.graveyard[0] = cards([9])
	var next := choose(PrintDuel.entry_options(s,master),"防守区 1")
	put(s,18,0,0,DEF)
	choose(next,"爆锤")
	check(8,"所选空位失效时奴兽不动，后段2点不发生",s.graveyard[0]==cards([9]) and foe.current_dp==3)
	s = state([84])
	var dragon := put(s,12)
	next = choose(PrintDuel.entry_options(s,dragon),"对手")
	s.hand[0].clear()
	choose(next,"建造")
	check(12,"未能完成舍弃时，后段火伤不发生",s.player_hp[1] == 30 and s.graveyard[0].is_empty())
	s = state([16])
	var snake := put(s,19)
	var players := PrintDuel.entry_options(s,snake)
	check(19,"指定玩家时不把哪张武侠一并泄露",players.size()==3 and "章鱼" not in str(players.keys()))
	next = choose(players,"自己")
	check(19,"展示前不能提前受伤，后续必做项没有再次放弃",s.player_hp[0]==30 and next.size()==1 and "不发动" not in str(next.keys()))
	next = choose(next,"章鱼")
	check(19,"自己可承受2点冰霜伤害，被展示的章鱼仍有顶底选择",s.player_hp[0]==28 and s.player_hp[1]==30 and next.size()==2)

func _grave_copy() -> void:
	for id: int in [8,13,15,24,26,64,71]:
		var s := state()
		var source := put(s,id)
		var target := put(s,25,1)
		put(s,7,0,1)
		var which: int = {8:9,13:98,15:98,24:23,26:27,64:36,71:130}[id]
		s.graveyard[0] = cards([which,3,which])
		var active := id in [13,15,24,26]
		var picks := PrintDuel.activation_options(s,source) if active else PrintDuel.entry_options(s,source)
		var name := "魔法3" if id in [13,15] else "墓地3"
		check(id,"同编号副本分开选择，允许指定靠后的那张",name in str(picks.keys()),picks.keys())
		var next := choose(picks,name)
		if id in [8,13,15]: choose(next,"爆锤")
		check(id,"第三张离墓，首张和夹在中间的热盾守卫保留原顺序",s.graveyard[0] == cards([which,3]))
		if id == 26: check(26,"装载指定的乘员后，载具攻击力加一",target.mounted_spirits == [card(27)] and target.current_ap == 8)
		s = state()
		source = put(s,id)
		put(s,25,1)
		put(s,"G2-39",2)
		put(s,7,0,1)
		s.graveyard[0] = cards([which])
		picks = PrintDuel.activation_options(s,source) if active else PrintDuel.entry_options(s,source)
		check(id,"墓地封锁时不得移动非黄道卡",card(which).card_name not in str(picks.keys()),picks.keys())

func _inventory() -> void:
	var s := state()
	var host := put(s,25)
	var rider := put(s,27,0,1)
	var old := Inventory.capture(s)
	assert(Groups.attach(s,host,card(27),rider))
	check(27,"乘员改变控制者，实卡按原主只算一次",Inventory.capture(s)==old)
	rider.attached_enchantments.append({"owner_id":1,"card":card(126)})
	rider.attached_arms.append({"owner_id":0,"card":card(97)})
	var now := Inventory.capture(s)
	check(27,"乘员身上的魔法及武装分别归原主",Inventory.difference(old[0],now[0])=="M1-97+1" and Inventory.difference(old[1],now[1])=="M1-126+1")
	var token := CardData.new("TOKEN-测试","指示物",BS,Enums.Element.NEUTRAL,0,0,4)
	assert(s.boards[1].place_unit(UnitInstance.new(token,1,1,ATK),ATK,1))
	check(27,"指示物不计实卡，移出区仍算实卡",Inventory.capture(s)==now and s.move_card_to_removed(1,card(27),"deck") and Inventory.capture(s)==now)
