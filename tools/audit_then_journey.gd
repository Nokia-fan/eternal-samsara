extends "res://tools/audit_then_movement.gd"

## 西游卡的「然后」。交换两个玩家座位，通过联机裁判的动作和后续选择完成整条连锁。
func run() -> void:
	CardDatabase.initialize()
	seed(82607)
	for p in 2:
		for id: String in ["P2-03","P2-52"]:
			for mode: String in ["十四点","十五点","十六点","战区满","场上唯一"]:
				stone_move(p,id,mode)
		stone_move(p,"P2-03","无悟空")
		stone_move(p,"P2-52","光不足")
		stone_move(p,"P2-52","总费不足")
		for id: String in ["P2-05","P2-48"]:
			for mode: String in ["正常","另一张","混合","不合格","没有手牌"]:
				show_card(p,id,mode)
		show_card(p,"P2-48","军团载具")
		show_card(p,"P2-48","光不足")
		for kind: String in ["战魂","灵石"]:
			for mode: String in ["正常","非西游","属性错误","没有魔法","放弃","同名唯一"]:
				magic_entry(p,"P2-33",kind,mode)
		for mode: String in ["正常","两张魔法","非魔法","没有魔法","放弃"]:
			magic_entry(p,"P2-46","战魂",mode)
		for id: String in ["P2-19","P2-20","P2-21"]:
			for mode: String in ["四张","五张混合","只有三张","军团不足","水不足","总费不足","普通七费"]:
				dragon(p,id,mode)
		for mode: String in ["墓地","墓地末位异名","法力区","法力区非末位","可选两张","异名","无候选"]:
			recover_sage(p,mode)
		for mode: String in ["两张","同名两张","对方空场","只有一张","混入非水族","空墓"]:
			hydra(p,mode)
		hydra_replaced(p)
		for mode: String in ["手牌","墓地","无哪吒","光不足","战区满"]:
			prince(p,mode)
		for mode: String in ["手牌","墓地","非专用","无结界","费用不足","连续空起动"]:
			general(p,mode)
		for mode: String in ["正常","双方魔法","无己方魔法","水不足"]:
			fox(p,mode)
		for mode: String in ["舍弃","放弃","异名","无手牌"]:
			crab(p,mode)
	print("THEN JOURNEY ",checked," 差异 ",failed)
	quit(2 if checked != 192 else (1 if failed else 0))

func names(pool: Array) -> Array:
	var list := []
	for it in pool:
		if it is UnitInstance: list.append(it.card_data.id)
		elif it: list.append(it.id)
	return list

func mana(s: GameState,p: int,stones: Array) -> void:
	s.stones[p].clear()
	s.mana_zone[p].clear()
	for id: String in stones: s.add_stone(p,c(id))

func pack_board(s: GameState,p: int) -> void:
	for zone: Enums.ZoneType in [ATK,DEF]:
		for i in 3:
			if s.boards[p].is_slot_empty(zone,i): unit(s,p,"P2-04",i,zone)

func finish_steps(d: Duel,words: Array,log: Array) -> bool:
	for i in 32:
		if finished(d): return true
		for a: Dictionary in d.view(d.actor).actions:
			if a.kind == "choose": log.append(a.text)
		if not proceed(d,words): return false
	return false

func stone_move(p: int,id: String,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var monkey := id == "P2-03"
	var target := "P2-01" if monkey else id
	var damage := 14 if mode == "十四点" else (16 if mode == "十六点" else 15)
	s.apply_damage_to_player(p,8,false,1-p)
	s.apply_damage_to_player(p,damage-8,false,1-p)
	assert(s.player_hp[p] == 30-damage)
	var stones := ["MS-LIGHT","MS-FIRE","MS-WIND"]
	if mode == "光不足": stones[0] = "MS-WATER"
	if mode == "总费不足": stones.pop_back()
	mana(s,p,stones+[id])
	var old := s.stones[p].duplicate()
	if mode == "战区满": pack_board(s,p)
	if mode == "场上唯一": unit(s,p,target)
	s.deck[p] = []
	for i in 6: s.deck[p].append(c("P2-04"))
	if monkey and mode != "无悟空": s.deck[p].insert(2,c("P2-01"))
	var initial := s.deck[p].size()
	d.advance()
	var fired := pick(d,"skill",id)
	var menu := []
	var settled := finish_steps(d,["攻击区","放置"],menu)
	var active := mode in ["十五点","十六点"]
	var actual := names(s.boards[p].face_up_units()).count(target)
	var added := s.stones[p].count(c("P2-04"))
	var ok: bool = settled and actual == (1 if active or mode == "场上唯一" else 0)
	if active:
		ok = ok and fired and c(id) not in s.stones[p] and added == (5 if monkey else 1)
		ok = ok and s.deck[p].size() == (1 if monkey else 5)
		if monkey:
			ok = ok and s.stones[p].size() == 5 and c(id) in s.graveyard[p] and c(target) not in s.deck[p]
		else: ok = ok and s.stones[p].size() == old.size() and c(id) not in s.graveyard[p]
	else:
		# 没有可放的悟空时前段仍可能破坏旧石。只判定未放置时不能补石。
		ok = ok and added == 0 and s.deck[p].size() == initial
		if not monkey or mode == "十四点": ok = ok and s.stones[p] == old
	check(p,id+" 灵石 "+mode,ok,[fired,settled,damage,actual,added,s.deck[p].size(),names(s.stones[p]),menu.slice(0,1)])
	d.dispose()

func show_card(p: int,id: String,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var stone := id == "P2-48"
	var u: UnitInstance
	if stone:
		if mode == "光不足": mana(s,p,["MS-WATER","MS-FIRE"])
		s.add_stone(p,c(id))
	else: u = unit(s,p,id)
	var mat := "P2-23" if stone else "P2-01"
	if mode == "另一张": mat = "P2-24" if stone else "P2-55"
	if mode == "军团载具": mat = "P1-32"
	if mode in ["不合格","混合"]: s.hand[p].append(c("P2-06"))
	if mode not in ["不合格","没有手牌"]: s.hand[p].append(c(mat))
	var hand := s.hand[p].duplicate()
	s.deck[p] = [c("P2-76"),c("P2-77")]
	var deck := s.deck[p].duplicate()
	var reveals := []
	s.card_revealed.connect(func(seat: int,card: CardData) -> void:
		if seat == p: reveals.append(card.id)
	)
	var before := 0 if stone else u.current_dp
	d.advance()
	var fired := pick(d,"skill",id)
	var menu := []
	var settled := finish_steps(d,[c(mat).card_name],menu)
	var active := mode in ["正常","另一张","混合"]
	var shown := displayed(d,1-p,p)
	var expected := [mat] if active else []
	var audience := displayed(d,-1,p)
	var ok: bool = settled and reveals == expected and shown == expected and audience == expected
	if active: ok = ok and fired
	if active and stone:
		hand.erase(c(mat))
		deck.append(c(mat))
		hand.append(deck.pop_front())
	var bonus := 0 if stone else u.current_dp-before
	var protected := not s.hand[p].is_empty() and s.hand_for_stone(p).is_empty()
	ok = ok and s.hand[p] == hand and s.deck[p] == deck and protected == (stone and active)
	ok = ok and bonus == (6 if active and not stone else 0)
	check(p,id+" 展示 "+mode,ok,[fired,settled,reveals,shown,audience,names(s.hand[p]),names(s.deck[p]),bonus,protected,menu.slice(0,1)])
	d.dispose()

func magic_entry(p: int,id: String,kind: String,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var gold := id == "P2-33"
	var stone := kind == "灵石"
	var mat: String = {"非西游":"FH-100","属性错误":"P2-67","非魔法":"P2-23"}.get(mode,"P2-76")
	s.hand[p] = [c(id)]
	if mode == "两张魔法": s.hand[p].append(c("P2-77"))
	if mode != "没有魔法": s.hand[p].append(c(mat))
	if mode == "同名唯一": assert(s.boards[p].place_magic(c(mat),0))
	var hand := s.hand[p].slice(1)
	s.deck[p] = [c("P2-23"),c("P2-24"),c("P2-04")]
	d.advance()
	var fired := pick(d,"charge" if stone else "play",id,"" if stone else "攻击区 1")
	var words := [c(mat).card_name]
	if mode == "放弃": words = ["不发动","放弃","取消"]
	var menu := []
	var settled := finish_steps(d,words,menu)
	var active := mode in ["正常","两张魔法"]
	if active:
		hand.erase(c(mat))
		hand.append_array([c("P2-23"),c("P2-24")])
	var arrived := c(id) in s.stones[p] if stone else locate(s,p,id) != null
	var ok: bool = fired and arrived and settled and hand == s.hand[p] and s.deck[p].size() == (1 if active else 3)
	ok = ok and (c(mat) in s.graveyard[p]) == (not gold and active)
	ok = ok and s.boards[p].magic_slots.count(c(mat)) == (1 if gold and (active or mode == "同名唯一") else 0)
	check(p,id+" "+kind+" "+mode,ok,[fired,arrived,settled,names(s.hand[p]),names(s.graveyard[p]),names(s.boards[p].magic_slots),menu.slice(0,2)])
	d.dispose()

## 三位龙王共用相同的手牌规则。五费局面排除普通七费使用。
func dragon(p: int,id: String,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var stones := ["MS-WATER","MS-WATER","MS-FIRE","MS-FIRE","MS-FIRE"]
	var ordinary := mode == "普通七费"
	if ordinary: stones.append_array(["MS-WATER","MS-WIND"])
	if mode == "水不足": stones[1] = "MS-WIND"
	if mode == "总费不足": stones.pop_back()
	mana(s,p,stones)
	var count := 4
	if mode in ["只有三张","军团不足"]: count = 3
	if mode == "五张混合": count = 5
	if ordinary: count = 0
	var army := []
	for i in count: army.append(c("P2-23" if i < 3 else "P2-24"))
	var other := [c("P2-05")] if mode in ["五张混合","军团不足"] else []
	s.graveyard[p] = other + army
	s.hand[p] = [c(id)]
	s.deck[p] = [c("P2-76"),c("P2-77")]
	d.advance()
	var fired := pick(d,"play",id,"攻击区 1") if ordinary else pick(d,"skill",id)
	if not fired and not ordinary: fired = pick(d,"play",id)
	var menu := []
	var settled := finish_steps(d,["攻击区","虾兵","蟹将"],menu)
	var active := mode in ["四张","五张混合"]
	var put := locate(s,p,id) != null
	var moved := names(s.deck[p].slice(2))
	var expected := names(army) if active else []
	moved.sort()
	expected.sort()
	var ok: bool = settled and fired == (active or ordinary) and put == (active or ordinary)
	ok = ok and s.deck[p].slice(0,2) == [c("P2-76"),c("P2-77")] and moved == expected
	ok = ok and s.graveyard[p] == (other if active else other+army) and s.hand[p] == ([] if put else [c(id)])
	check(p,id+" 手牌规则 "+mode,ok,[fired,settled,put,moved,names(s.graveyard[p])])
	d.dispose()

func recover_sage(p: int,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	s.hand[p] = [c("P2-06")]
	if mode in ["墓地","墓地末位异名","可选两张"]: s.graveyard[p] = [c("P2-01")]
	if mode == "异名": s.graveyard[p] = [c("P2-05")]
	if mode in ["法力区","法力区非末位","可选两张"]: s.add_stone(p,c("P2-55"))
	if mode in ["墓地末位异名","法力区非末位"]: s.add_stone(p,c("P2-05"))
	var initial := s.graveyard[p].duplicate()
	var stones := s.stones[p].duplicate()
	var target := "P2-01" if mode in ["墓地","墓地末位异名"] else "P2-55"
	d.advance()
	var fired := pick(d,"skill","P2-06",c(target).card_name) or pick(d,"skill","P2-06")
	var menu := []
	var settled := finish_steps(d,[c(target).card_name],menu)
	var active := mode not in ["异名","无候选"]
	var ok: bool = settled and fired == active and s.hand[p] == ([c(target)] if active else [c("P2-06")])
	if active:
		initial.erase(c(target))
		stones.erase(c(target))
		initial.append(c("P2-06"))
	# 同时核对原有石，避免多取最后一张石（尤其是转去移出区的额外石）被误记为成功。
	ok = ok and s.graveyard[p] == initial and s.stones[p] == stones and s.removed[p].is_empty()
	check(p,"P2-06 取回大圣 "+mode,ok,[fired,settled,names(s.hand[p]),names(s.graveyard[p]),names(s.stones[p].slice(-2)),names(s.removed[p])])
	d.dispose()

func hydra(p: int,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var hero := unit(s,p,"P2-25")
	var enemy: UnitInstance
	if mode != "对方空场": enemy = unit(s,1-p,"M1-04")
	s.deck[1-p] = [c("M1-03"),c("M1-08")]
	if mode != "空墓": s.graveyard[p].append(c("P2-23"))
	if mode in ["两张","对方空场"]: s.graveyard[p].append(c("P2-24"))
	if mode == "同名两张": s.graveyard[p].append(c("P2-23"))
	if mode == "混入非水族": s.graveyard[p].append(c("P2-05"))
	var initial := s.graveyard[p].duplicate()
	s.deck[p] = [c("P2-76")]
	d.advance()
	var fired := pick(d,"skill","P2-25")
	if fired and d.prompt == "选择目标": fired = pick(d,"skill","P2-25")
	var menu := []
	var settled := finish_steps(d,["虾兵","蟹将"],menu)
	var active := mode in ["两张","同名两张","对方空场"]
	var bottom := names(s.deck[p].slice(1))
	var expected := names(initial) if active else []
	bottom.sort()
	expected.sort()
	var immune := hero.immune_to_opponent_effects()
	var ok: bool = settled and immune == active and bottom == expected and s.deck[p].front() == c("P2-76")
	ok = ok and s.graveyard[p] == ([] if active else initial) and locate(s,1-p,"M1-04") == enemy and s.deck[1-p] == [c("M1-03"),c("M1-08")]
	ok = ok and hero.allows_effect(1-p,c("M1-04")) != active and hero.allows_effect(1-p,c("M1-98")) != active
	if active: ok = ok and fired
	check(p,"P2-25 水族置底 "+mode,ok,[fired,settled,bottom,names(s.graveyard[p]),immune,names(s.deck[1-p]),locate(s,1-p,"M1-04") != null])
	d.dispose()

func hydra_replaced(p: int) -> void:
	var d := duel(p)
	var s := d.s
	var hero := unit(s,p,"P2-25")
	var shrimp := c("P2-23")
	var crab_card := c("P2-24")
	s.graveyard[p] = [shrimp,crab_card]
	s.hand[p] = [shrimp]
	s.deck[p] = [c("P2-76")]
	d.advance()
	var declared := pick(d,"skill","P2-25","虾兵") and d.prompt == "选择目标" and pick(d,"skill","P2-25","蟹将")
	var replaced := false
	if declared and not s.effect_chain.items.is_empty():
		replaced = s.move_card_to_removed(p,shrimp,"graveyard",0) and s.discard_card(p,shrimp)
	var settled := finish_steps(d,[],[])
	var ok: bool = declared and replaced and settled and s.graveyard[p] == [shrimp]
	ok = ok and s.deck[p] == [c("P2-76"),crab_card] and s.removed[p] == [shrimp] and not hero.immune_to_opponent_effects()
	check(p,"P2-25 响应期间同印副本进墓不继承指定",ok,[declared,replaced,settled,names(s.graveyard[p]),names(s.deck[p]),names(s.removed[p])])
	d.dispose()

func prince(p: int,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	mana(s,p,["MS-LIGHT","MS-FIRE","MS-WATER"] if mode == "光不足" else ["MS-LIGHT","MS-LIGHT","MS-WATER"])
	var small := unit(s,p,"P2-23")
	var big := unit(s,p,"P2-24",1)
	if mode == "战区满": pack_board(s,p)
	s.graveyard[p] = [c("P2-50")]
	if mode == "墓地": s.graveyard[p].append(c("P2-51"))
	elif mode != "无哪吒": s.hand[p] = [c("P2-51")]
	var initial := s.graveyard[p].duplicate()
	var hand := s.hand[p].duplicate()
	d.advance()
	var fired := pick(d,"skill","P2-50")
	var entered_chain := s.effect_chain.is_open
	var menu := []
	var settled := finish_steps(d,["威灵显赫","攻击区"],menu)
	var active := mode in ["手牌","墓地"]
	var placed := locate(s,p,"P2-51")
	var protected := not small.allows_effect(1-p,c("P2-13"),false,"activation") and not small.allows_effect(1-p,c("P1-104"),false,"rule")
	var ok: bool = settled and not entered_chain and (placed != null) == active and protected == active
	ok = ok and big.allows_effect(1-p,c("P2-13"),false,"activation") and big.allows_effect(1-p,c("P1-104"),false,"rule")
	if active:
		ok = ok and fired and s.removed[p] == [c("P2-50")] and s.graveyard[p].is_empty() and s.hand[p].is_empty()
		ok = ok and not placed.allows_effect(1-p,c("P2-13"),false,"activation") and not placed.allows_effect(1-p,c("P1-104"),false,"rule")
		ok = ok and small.allows_effect(p,c("P2-13"),false,"activation") and small.allows_effect(1-p,c("P2-13"),false,"trigger")
		small.clear_stone_effects()
		ok = ok and small.allows_effect(1-p,c("P2-13"),false,"activation") and small.allows_effect(1-p,c("P1-104"),false,"rule")
	elif mode == "光不足":
		ok = ok and not fired and s.graveyard[p] == initial and s.hand[p] == hand
	else:
		ok = ok and s.hand[p] == hand and c("P2-51") not in s.removed[p]
	check(p,"P2-50 墓地规则 "+mode,ok,[fired,settled,names(s.removed[p]),placed != null,protected])
	d.dispose()

func general(p: int,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	if mode == "费用不足": mana(s,p,["MS-LIGHT","MS-LIGHT"])
	var hero := unit(s,p,"P2-51")
	var mat := "P2-74" if mode == "非专用" else "P2-91"
	if mode == "墓地": s.graveyard[p].append(c(mat))
	elif mode not in ["无结界","连续空起动"]: s.hand[p].append(c(mat))
	var hand := s.hand[p].duplicate()
	var grave := s.graveyard[p].duplicate()
	s.deck[p] = [c("P2-23"),c("P2-24")]
	d.advance()
	if mode == "连续空起动":
		s.deck[p] = []
		for i in 7: s.deck[p].append(c("P2-04"))
		var count := 0
		for i in 7:
			if not pick(d,"skill","P2-51") or not drain(d): break
			count += 1
		check(p,"P2-51 连续无专用结界",finished(d) and s.hand[p].is_empty() and s.deck[p].size() == 7,[count,s.hand[p].size(),s.deck[p].size()])
		d.dispose()
		return
	var fired := pick(d,"skill","P2-51")
	var menu := []
	var settled := finish_steps(d,[c(mat).card_name],menu)
	var active := mode in ["手牌","墓地"]
	var attached := []
	for entry: Dictionary in hero.attached_enchantments: attached.append(entry.card.id)
	var ok: bool = settled and attached == ([mat] if active else []) and s.deck[p].size() == (1 if active else 2)
	ok = ok and s.hand[p] == ([c("P2-23")] if active else hand) and s.graveyard[p] == ([] if active else grave)
	if active: ok = ok and fired
	check(p,"P2-51 专用结界 "+mode,ok,[fired,settled,attached,names(s.hand[p]),names(s.graveyard[p])])
	d.dispose()

func fox(p: int,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var q := 1-p
	if mode == "水不足": mana(s,p,["MS-WATER","MS-FIRE","MS-FIRE","MS-WIND"])
	unit(s,p,"P2-13")
	var enemy := unit(s,q,"P2-24")
	var before := enemy.current_dp
	if mode != "无己方魔法": assert(s.boards[p].place_magic(c("P2-76"),0))
	if mode in ["双方魔法","无己方魔法"]: assert(s.boards[q].place_magic(c("P2-77"),0))
	d.advance()
	var fired := pick(d,"skill","P2-13")
	var menu := []
	var settled := finish_steps(d,["七星宝剑","蟹将"],menu)
	var active := mode in ["正常","双方魔法"]
	var ok: bool = settled and (c("P2-76") in s.graveyard[p]) == active and c("P2-77") not in s.graveyard[q]
	ok = ok and locate(s,q,"P2-24") == enemy and enemy.current_dp == before-(2 if active else 0)
	if active: ok = ok and fired
	check(p,"P2-13 破坏后伤害 "+mode,ok,[fired,settled,names(s.graveyard[p]),names(s.graveyard[q]),before,enemy.current_dp,names(s.removed[q])])
	d.dispose()

func crab(p: int,mode: String) -> void:
	var q := 1-p
	var d := duel(q)
	var s := d.s
	var defender := unit(s,p,"P2-24",0,DEF)
	var attacker := unit(s,q,"M1-04")
	var before := defender.current_dp
	var damage := attacker.current_ap
	if mode != "无手牌": s.hand[p] = [c("P2-23" if mode == "异名" else "P2-24")]
	var hand := s.hand[p].duplicate()
	d.advance()
	var fired := pick(d,"attack","M1-04","蟹将")
	var menu := []
	var active := mode == "舍弃"
	var settled := finish_steps(d,["舍弃","防止"] if active else ["不发动","放弃","不舍弃"],menu)
	var ok: bool = fired and settled and damage > 0 and locate(s,p,"P2-24") == defender
	ok = ok and defender.current_dp == before-(0 if active else damage) and s.hand[p] == ([] if active else hand)
	if mode == "放弃": ok = ok and not menu.is_empty()
	ok = ok and (c("P2-24") in s.graveyard[p]) == active
	check(p,"P2-24 防止战斗伤害 "+mode,ok,[fired,settled,damage,before,defender.current_dp,names(s.hand[p]),names(s.graveyard[p]),menu.slice(0,2)])
	d.dispose()
