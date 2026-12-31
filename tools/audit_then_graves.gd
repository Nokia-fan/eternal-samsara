extends "res://tools/audit_then_journey.gd"

## 通过联机裁判选择对象、传递优先权。分别检查移动的实际去向和「然后」后的动作。
const DECLINE := ["不发动","放弃","取消"]

func run() -> void:
	CardDatabase.initialize()
	seed(82612)
	for p in 2:
		for mode: String in ["正常","逆序","同印","额外在前","额外在后","全额外","目标回手","来源回手"]:
			beacon_case(p,mode)
		for id: String in ["M2-38","G2-80"]:
			for mode: String in ["正常","额外混合","全额外","无法返库","空墓","放弃","五地不足"]:
				seed_case(p,id,mode)
		for id: String in ["M2-46","G2-108"]:
			for mode: String in ["正常","第二张","额外机械","非机械","空墓","缺光"]:
				smith_case(p,id,mode)
		for mode: String in ["正常","同印","额外在前","额外在后","全额外","仅一张","满场","中途取消"]:
			summon_pair(p,"M2-120",mode)
		for id: String in ["M2-63","G2-158","M2-64","G2-157"]:
			for mode: String in ["正常","同印","仅一张","特征不符","缺暗","总费不足","满场","中途取消"]:
				summon_pair(p,id,mode)
		for id: String in ["M1-34","M1-34SP","G2-84","M1-35","G2-89"]:
			for mode: String in ["新规手牌","旧规手牌","额外石","非末位","放弃"]:
				beetle_case(p,id,mode)
		for id: String in ["M2-42","M2-43","G2-88"]:
			for mode: String in ["普通","同印石","少一石","异色","满场","中途取消"]:
				break_stones(p,id,mode)
		for id: String in ["M2-40","M2-41"]:
			for mode: String in ["发动","不放置","放弃后段","仅一位","满场"]:
				stone_revival(p,id,mode)
		for id: String in ["M1-101","G2-167","M1-133","M2-89","M2-82","G2-179"]:
			var modes := ["正常","满场","空墓","特征不符","费用不足","占位","原牌移出","同印新牌"]
			match id:
				"M1-101","G2-167": modes += ["载具","目标回手","先复活","同印抢先","同印另选"]
				"M1-133": modes += ["场上唯一","先复活"]
				"M2-89": modes += ["四费甲系","先复活","先破石"]
				_: modes += ["无乘员","乘员移出","乘员同印新牌","载具特征不符"]
			for mode: String in modes: revival_spell(p,id,mode)
		for spell: String in ["G1-53","GT-156"]:
			for id: String in ["M1-72","M1-101","G2-167","M1-133","M2-89","M2-82","G2-179"]:
				rewind_response(p,id,spell,"取走所选")
				if id in ["M1-72","M1-101","G2-167","M1-133"]:
					rewind_response(p,id,spell,"同印取走所选")
					rewind_response(p,id,spell,"同印取走另一张")
	print("THEN GRAVES ",checked," 差异 ",failed)
	quit(2 if checked != 456 else (1 if failed else 0))

func exact_pool(pool: Array,expected: Array) -> bool:
	var a := names(pool)
	var b := names(expected)
	a.sort()
	b.sort()
	return a == b

func respond_wind(d: Duel,q: int,card: CardData) -> bool:
	return d.actor == q and d.s.effect_chain.is_open and d.s.effect_chain.items.size() == 1 and pick(d,"play","M1-112",card.card_name)

func beacon_case(p: int,mode: String) -> void:
	var id := "M1-72"
	var d := duel(p)
	var s := d.s
	var source := unit(s,p,id)
	var target := unit(s,1-p,"P2-24")
	var first := c("M10-02" if mode in ["额外在前","全额外"] else "M1-04")
	var second := c("P3-S10" if mode in ["额外在后","全额外"] else "M1-17")
	if mode == "同印": second = first
	s.graveyard[p] = [first,second,c("P2-76")]
	s.deck[p] = [c("P2-05")]
	var bottom := s.deck[p].duplicate()
	var removed := []
	for card: CardData in ([second,first] if mode == "逆序" else [first,second]):
		if card.id in ["M10-02","P3-S10"]: removed.append(card)
		else: bottom.append(card)
	if mode in ["目标回手","来源回手"]: s.hand[1-p] = [c("M1-112")]
	d.advance()
	var fired := pick(d,"skill",id,"返底 2 张")
	for pos: int in ([2,1] if mode == "逆序" else [1,2]):
		fired = fired and pick(d,"skill",id,"墓地%d"%pos)
	fired = fired and pick(d,"skill",id,"蟹将")
	if mode == "目标回手": fired = fired and respond_wind(d,1-p,target.card_data)
	if mode == "来源回手": fired = fired and respond_wind(d,1-p,source.card_data)
	var settled := drain(d)
	var ok: bool = fired and settled and s.deck[p] == bottom and exact_pool(s.removed[p],removed) and s.graveyard[p] == [c("P2-76")]
	ok = ok and (target.card_data in s.hand[1-p]) == (mode == "目标回手") and (source.card_data in s.hand[p]) == (mode == "来源回手")
	ok = ok and target.current_dp == (4 if removed.is_empty() and mode != "目标回手" else 6)
	check(p,id+" "+mode,ok,[fired,settled,names(s.deck[p]),names(s.removed[p]),target.current_dp])
	d.dispose()

func seed_case(p: int,id: String,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var stones := ["MS-EARTH","MS-EARTH","MS-EARTH","MS-EARTH","MS-EARTH","MS-FIRE","MS-FIRE","MS-WIND"]
	if mode == "五地不足": stones[0] = "MS-WIND"
	mana(s,p,stones)
	s.player_hp[p] = 9
	s.hand[p] = [c(id)]
	var grave := [c("P2-05"),c("M1-17")]
	if mode in ["额外混合","全额外"]: grave[1] = c("P3-S10")
	if mode == "全额外": grave[0] = c("M10-02")
	if mode == "无法返库": grave[1] = c("G2-73")
	if mode == "空墓": grave.clear()
	s.graveyard[p] = grave.duplicate()
	var expected := s.deck[p].duplicate()
	var remain := []
	var removed := []
	for card: CardData in grave:
		if mode in ["五地不足","放弃"] or card.id == "G2-73": remain.append(card)
		elif card.id in ["M10-02","P3-S10"]: removed.append(card)
		else: expected.append(card)
	d.advance()
	var fired := pick(d,"play",id,"攻击区 1")
	var menu := []
	var settled := finish_steps(d,DECLINE if mode == "放弃" else ["墓地洗入"],menu)
	var active := mode != "五地不足"
	var ok := settled and fired == active and (locate(s,p,id) != null) == active
	if not active: expected.append(c(id))
	ok = ok and exact_pool(s.deck[p]+s.hand[p],expected) and s.graveyard[p] == remain and exact_pool(s.removed[p],removed)
	ok = ok and s.player_hp[p] == (30 if mode == "正常" else 9) and s.hand[p].size() == (7 if mode == "正常" else int(not active))
	check(p,id+" "+mode,ok,[fired,settled,s.player_hp[p],s.hand[p].size(),names(s.removed[p]),names(s.graveyard[p]),menu.slice(0,2)])
	d.dispose()

func smith_case(p: int,id: String,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	mana(s,p,["MS-WIND" if mode == "缺光" else "MS-LIGHT"])
	s.hand[p] = [c(id)]
	var mat := c("P3-S10" if mode == "额外机械" else "M1-79")
	var grave := []
	if mode == "第二张": grave.append(c("M2-17"))
	if mode != "空墓": grave.append(c("P2-24") if mode == "非机械" else mat)
	s.graveyard[p] = grave.duplicate()
	var active := mode in ["正常","第二张","额外机械"]
	if active:
		grave.pop_back()
		grave.append(c(id))
	d.advance()
	var fired := pick(d,"skill",id,mat.card_name if active else "手牌规则")
	var settled := drain(d)
	var hand := [mat] if active else [c(id)]
	if mode == "额外机械": hand.clear()
	var ok: bool = settled and fired == active and s.hand[p] == hand and s.graveyard[p] == grave
	ok = ok and s.removed[p] == ([mat] if mode == "额外机械" else [])
	check(p,id+" "+mode,ok,[fired,settled,names(s.hand[p]),names(s.graveyard[p]),names(s.removed[p])])
	d.dispose()

func summon_pair(p: int,id: String,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var bottom := id == "M2-120"
	var stones := ["MS-DARK","MS-DARK","MS-FIRE","MS-WIND"]
	if mode == "缺暗": stones[0] = "MS-WIND"
	if mode == "总费不足": stones.pop_back()
	mana(s,p,stones)
	var pair := [c("M2-63"),c("M2-65")]
	if id in ["M2-63","G2-158"]: pair = [c("M2-104"),c("M2-105")]
	if bottom: pair = [c("M3-04"),c("M4-42")]
	if mode == "同印": pair[1] = pair[0]
	if mode == "仅一张": pair.pop_back()
	if mode == "特征不符": pair[1] = c("P2-24")
	if mode in ["额外在前","全额外"]: pair[0] = c("M10-27")
	if mode in ["额外在后","全额外"]: pair[1] = c("M11-15")
	if mode == "满场": pack_board(s,p)
	s.hand[p] = [c(id)]
	s.graveyard[p] = pair.duplicate()
	s.deck[p] = [c("P2-05")]
	var expected := s.deck[p].duplicate()
	var removed := []
	var active := mode in ["正常","同印","额外在前","额外在后","全额外"]
	if active:
		for card: CardData in pair:
			if bottom and card.id not in ["M10-27","M11-15"]: expected.append(card)
			else: removed.append(card)
	var placed := active and (not bottom or removed.is_empty())
	d.advance()
	var first := pick(d,"skill",id,"手牌规则")
	var ok := first == (active or mode == "中途取消")
	if mode == "中途取消": ok = ok and pick(d,"cancel")
	elif active: ok = ok and pick(d,"skill",id,"手牌规则") and pick(d,"skill",id,"攻击区1")
	var settled := drain(d,DECLINE)
	ok = ok and settled and (locate(s,p,id) != null) == placed and s.hand[p] == ([] if placed else [c(id)])
	ok = ok and s.graveyard[p] == ([] if active else pair) and exact_pool(s.removed[p],removed) and s.deck[p] == expected
	check(p,id+" "+mode,ok,[first,settled,names(s.hand[p]),names(s.deck[p]),names(s.removed[p]),names(s.boards[p].face_up_units())])
	d.dispose()

func beetle_case(p: int,id: String,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var recover := id in ["M1-34","M1-34SP","G2-84"]
	var extra := mode == "额外石"
	s.rules = DuelRules.new(DuelRules.CLASSIC if mode == "旧规手牌" else DuelRules.MODERN)
	mana(s,p,["MS-WIND","M1-17","MS-WIND"])
	unit(s,p,id)
	var stone := c("MS-WATER" if extra else "P2-24")
	s.hand[p] = [c("M1-112")]
	if extra: s.extra_deck[p] = [stone]
	else: s.hand[p].append(stone)
	s.deck[p] = [c("M1-04"),c("P2-76")]
	d.advance()
	var charged := pick(d,"charge",stone.id) and drain(d)
	charged = charged and s.stones[p].size() == 4 and s.stones[p].back() == stone and s.extra_deck[p].is_empty()
	var stones := s.stones[p].duplicate()
	var deck := s.deck[p].duplicate()
	var index := 1 if mode == "非末位" else 3
	var hand := [c(id)]
	var grave := [c("M1-112")]
	var removed := []
	if charged and mode != "放弃":
		var selected: CardData = stones.pop_at(index)
		if not recover: grave.append(selected)
		elif extra: removed.append(selected)
		else: hand.append(selected)
		if not (recover and extra): stones.append(deck.pop_front())
	var fired := charged and pick(d,"play","M1-112",c(id).card_name)
	var menu := []
	var settled := finish_steps(d,DECLINE if mode == "放弃" else ["法力石%d"%(index+1)],menu)
	var ok: bool = fired and settled and s.deck[p] == deck and s.stones[p] == stones and s.mana_zone[p].size() == stones.size()
	ok = ok and exact_pool(s.graveyard[p],grave) and exact_pool(s.hand[p],hand) and s.removed[p] == removed
	check(p,id+" "+mode,ok,[charged,fired,settled,names(s.hand[p]),names(s.stones[p]),names(s.removed[p]),names(s.graveyard[p]),names(s.deck[p])])
	d.dispose()

func break_stones(p: int,id: String,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var two := id == "M2-42"
	var ids := ["M4-42","P2-24"] if two else ["M4-42","M2-42","M2-43"]
	if mode == "同印石": ids.fill("M4-42")
	if mode == "少一石": ids.pop_back()
	if mode == "异色": ids[-1] = "M1-04"
	if mode == "满场": pack_board(s,p)
	mana(s,p,ids)
	var stones := s.stones[p].duplicate()
	s.hand[p] = [c(id)]
	d.advance()
	var active := mode in ["普通","同印石"] or (mode == "异色" and two)
	var first := pick(d,"skill",id,"破坏法力石1")
	var ok := first == (active or mode == "中途取消")
	if mode == "中途取消": ok = ok and pick(d,"cancel")
	elif active:
		for i in range(1,ids.size()): ok = ok and pick(d,"skill",id,"破坏法力石%d"%(i+1))
		ok = ok and pick(d,"skill",id,"防守区2")
	var settled := drain(d,DECLINE)
	var body := locate(s,p,id)
	ok = ok and settled and (body != null) == active and s.hand[p] == ([] if active else [c(id)])
	if body: ok = ok and body.current_zone == DEF and body.slot_index == 1
	ok = ok and s.stones[p] == ([] if active else stones) and exact_pool(s.graveyard[p],stones if active else [])
	check(p,id+" "+mode,ok,[first,settled,names(s.stones[p]),names(s.graveyard[p]),body != null])
	d.dispose()

func stone_revival(p: int,id: String,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var target := unit(s,1-p,"P2-24")
	mana(s,p,[id,"M4-42"])
	s.hand[p] = [c("M2-42")]
	if mode == "满场": pack_board(s,p)
	if mode == "仅一位":
		for i in 3: unit(s,p,"M1-04",i,DEF)
		for i in 2: unit(s,p,"M1-04",i,ATK)
	d.advance()
	var fired := pick(d,"skill","M2-42","破坏法力石1")
	if fired: fired = pick(d,"skill","M2-42","破坏法力石2") and pick(d,"skill","M2-42","攻击区3")
	var words := ["放置"+c(id).card_name,"蟹将","自然伤害2","移动敌方"]
	if mode == "不放置": words = DECLINE
	if mode == "放弃后段": words = [words[0]]+DECLINE
	var menu := []
	var settled := finish_steps(d,words,menu)
	var placed := mode in ["发动","放弃后段"]
	var active := mode != "满场"
	var ok := settled and fired == active and (locate(s,p,id) != null) == placed and (locate(s,p,"M2-42") != null) == active
	ok = ok and (c(id) in s.graveyard[p]) == (active and not placed) and s.stones[p].size() == (0 if active else 2)
	ok = ok and target.current_dp == (4 if mode == "发动" and id == "M2-40" else 6)
	ok = ok and target.current_zone == (DEF if mode == "发动" and id == "M2-41" else ATK)
	check(p,id+" "+mode,ok,[fired,settled,locate(s,p,id) != null,target.current_dp,target.current_zone,menu.slice(0,3)])
	d.dispose()

func cast_revival(d: Duel,id: String,slot: int = 1,grave: int = 1,stone: int = 1) -> bool:
	match id:
		"M1-101","G2-167":
			if d.s.graveyard[d.actor].size() < grave: return false
			var name: String = d.s.graveyard[d.actor][grave-1].card_name
			var choice := "墓地%d %s → 攻击区%d"%[grave,name,slot]
			return pick(d,"play",id,choice) and pick(d,"play",id,"蟹将")
		"M1-133": return pick(d,"play",id,"攻击区 %d"%slot)
		"M2-89":
			var name := c("M2-40" if grave == 1 else "M2-41").card_name
			return pick(d,"play",id,"破坏法力石%d"%stone) and pick(d,"play",id,"%s · 攻击区%d"%[name,slot])
		_: return pick(d,"play",id,"鱼雷虎鲨") and pick(d,"play",id,"深渊水手") and pick(d,"play",id,"攻击区%d"%slot)

## “移出”和“新牌”只在已入链时用公开移区动作构造边界，其余分支均靠裁判菜单响应。
func change_grave(d: Duel,p: int,index: int,replace: bool) -> bool:
	var s := d.s
	if not s.effect_chain.is_open or s.effect_chain.items.size() != 1 or index >= s.graveyard[p].size(): return false
	var old: CardData = s.graveyard[p][index]
	if not s.move_card_to_removed(p,old,"graveyard",index): return false
	if replace and not s.discard_card(p,c(old.id)): return false
	return names(s.removed[p]) == [old.id]

func revival_spell(p: int,id: String,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var fire := id in ["M1-101","G2-167"]
	var vortex := id in ["M2-82","G2-179"]
	var draw := id == "M1-133"
	var pebble := id == "M2-89"
	var q := 1-p
	var target := unit(s,q,"P2-24")
	var mat := c("M1-10" if mode == "载具" else "M1-04")
	if draw: mat = c("M1-79")
	if pebble:
		mat = c("M2-40")
		mana(s,p,["M4-42","MS-WIND","MS-WIND","MS-WIND"])
	if vortex: mat = c("M1-23")
	s.deck[p] = [c("P2-05"),c("P2-76")]
	s.hand[p] = [c(id)]
	s.graveyard[p] = [mat]
	if vortex and mode != "无乘员": s.graveyard[p].append(c("M1-27"))
	var rival := mode in ["先复活","同印抢先","同印另选","先破石"]
	var change := mode in ["原牌移出","同印新牌","乘员移出","乘员同印新牌"]
	if rival: s.hand[p].append(c(id))
	if mode in ["同印抢先","同印另选"]: s.graveyard[p].append(mat)
	if mode == "先破石": s.graveyard[p].append(c("M2-41"))
	if mode == "占位": s.hand[p].append(c("P1-41"))
	if mode == "目标回手": s.hand[q] = [c("M1-112")]
	if change:
		s.hand[q] = [c("M1-04")]
		if "新牌" in mode: s.hand[p].append(c("M1-27") if "乘员" in mode else mat)
	if mode == "空墓": s.graveyard[p].clear()
	if mode == "特征不符": s.graveyard[p][1 if vortex else 0] = c("P2-24")
	if mode == "载具特征不符": s.graveyard[p][0] = c("M1-10")
	if mode == "四费甲系": s.graveyard[p][0] = c("M1-41")
	if mode == "场上唯一": unit(s,p,mat.id)
	if mode == "满场": pack_board(s,p)
	if mode == "费用不足": mana(s,p,["MS-WIND","MS-WIND"])
	var grave := names(s.graveyard[p])
	var stones := names(s.stones[p])
	var legal := mode not in ["空墓","满场","费用不足","特征不符","场上唯一","无乘员","载具特征不符","四费甲系"]
	d.advance()
	if not legal:
		var offered := pick(d,"play",id)
		var intact: bool = finished(d) and s.hand[p] == [c(id)] and names(s.graveyard[p]) == grave and names(s.stones[p]) == stones
		check(p,id+" "+mode,not offered and intact,[offered,intact,d.prompt])
		d.dispose()
		return
	var fired := cast_revival(d,id)
	var answered := fired
	if change: answered = fired and change_grave(d,p,1 if "乘员" in mode else 0,"新牌" in mode)
	if mode == "目标回手": answered = fired and respond_wind(d,q,target.card_data)
	if mode == "占位": answered = fired and d.actor == p and pick(d,"play","P1-41","攻击区 1")
	if rival:
		answered = fired and d.actor == p and cast_revival(d,id,2,2 if mode in ["同印另选","先破石"] else 1,2 if pebble and mode != "先破石" else 1)
	var settled := drain(d,DECLINE)
	var first := mode not in ["占位","原牌移出","同印新牌","先复活","同印抢先","先破石"]
	var second_id := "M2-41" if mode == "先破石" else mat.id
	var count := int(first)+int(rival and second_id == mat.id)
	var board := s.boards[p]
	var field := names(board.face_up_units())
	var ok: bool = fired and answered and settled and field.count(mat.id) == count
	if first: ok = ok and board.attack_slots[0] != null and board.attack_slots[0].card_data.id == mat.id
	if rival: ok = ok and board.attack_slots[1] != null and board.attack_slots[1].card_data.id == second_id
	if mode == "占位": ok = ok and board.attack_slots[0] != null and board.attack_slots[0].card_data.id == "P1-41"
	if mode == "先破石": grave.erase(second_id)
	if mode == "原牌移出": grave.erase(mat.id)
	if mode == "乘员移出": grave.erase("M1-27")
	for i in count: grave.erase(mat.id)
	for i in 1+int(rival): grave.append(id)
	var damage := 0
	if fire:
		if mode == "目标回手": ok = ok and target.card_data in s.hand[q]
		else: damage = count*mat.total_cost
		ok = ok and maxi(0,target.current_dp) == 6-damage
	if draw:
		ok = ok and names(s.hand[p]) == (["P2-05"] if count else []) and s.deck[p].size() == 2-count
	if pebble:
		# 第一张的后段目标或战位丢失，仍要处理可破坏的石。两次指向同一块石则只能破坏一次。
		grave.append("M4-42")
		stones.pop_front()
		if mode == "先复活":
			grave.append("MS-WIND")
			stones.pop_front()
		ok = ok and names(s.stones[p]) == stones
	var mounted := []
	if vortex:
		var host := locate(s,p,mat.id)
		if host:
			for i in host.mounted_spirits.size():
				var rider := preload("res://core/VehicleGroups.gd").passenger(host,i)
				mounted.append(rider.card_data.id if rider else "?")
		var boarded := first and "乘员" not in mode
		if boarded: grave.erase("M1-27")
		ok = ok and mounted == (["M1-27"] if boarded else [])
	var actual := names(s.graveyard[p])
	grave.sort()
	actual.sort()
	ok = ok and actual == grave
	check(p,id+" "+mode,ok,[fired,answered,settled,field,actual,mounted,target.current_dp,names(s.hand[p]),s.stones[p].size()])
	d.dispose()

## 实战对照。两印时光倒流各自选足张数，连锁中取走原对象或另一张同印牌。
func rewind_response(p: int,id: String,spell: String,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var required := 5 if spell == "G1-53" else 4
	var twin := mode != "取走所选"
	var kept := mode == "同印取走另一张"
	var target := unit(s,1-p,"P2-24")
	var beacon := id == "M1-72"
	var vortex := id in ["M2-82","G2-179"]
	var mat := c("M1-04")
	if id == "M1-133": mat = c("M1-79")
	if id == "M2-89": mat = c("M2-40")
	if vortex: mat = c("M1-27")
	var cards := [mat]
	if twin: cards.append(mat)
	if beacon:
		unit(s,p,id)
		cards.append(c("M1-17"))
	if vortex: cards.append(c("M1-23"))
	var offset := cards.size()
	var fillers := [c("M1-65"),c("M1-03"),c("M1-08"),c("M1-15")].slice(0,required-1)
	cards.append_array(fillers)
	s.graveyard[p] = cards
	s.deck[p] = [c("P2-05"),c("P2-76")]
	s.hand[p] = [c(spell)] if beacon else [c(id),c(spell)]
	s.player_hp[p] = 16
	mana(s,p,["M4-42","MS-LIGHT","MS-LIGHT","MS-WATER","MS-WATER","MS-WIND"])
	d.advance()
	var fired := false
	if beacon:
		fired = pick(d,"skill",id,"返底 2 张") and pick(d,"skill",id,"墓地1") and pick(d,"skill",id,"墓地%d"%offset) and pick(d,"skill",id,"蟹将")
	else: fired = cast_revival(d,id)
	var answered := fired and d.actor == p and s.effect_chain.items.size() == 1
	if beacon or twin:
		answered = answered and pick(d,"play",spell,"墓地%d · "%(2 if kept else 1))
		for i in fillers.size():
			answered = answered and pick(d,"play",spell,"墓地%d · "%(offset+i+1))
	else:
		answered = answered and pick(d,"play",spell,"选定%d张"%required)
	var settled := drain(d,["第1张"])
	var expected := [c("P2-05"),c("P2-76"),mat]+fillers
	var grave := [c(spell)]
	if twin and not kept: grave.append(mat)
	var ok := fired and answered and settled and s.player_hp[p] == 23
	if beacon:
		if kept: expected.append(mat)
		expected.append(c("M1-17"))
		ok = ok and target.current_dp == (4 if kept else 6)
	else:
		grave.append(c(id))
		ok = ok and (locate(s,p,mat.id) != null) == kept
		if id == "M1-133" and kept: expected.pop_front()
		if id == "M2-89":
			grave.append(c("M4-42"))
			ok = ok and s.stones[p].size() == 5
		if id in ["M1-101","G2-167"]: ok = ok and target.current_dp == (3 if kept else 6)
		if vortex:
			var host := locate(s,p,"M1-23")
			ok = ok and host != null and host.mounted_spirits.is_empty()
	ok = ok and names(s.deck[p]) == names(expected) and exact_pool(s.graveyard[p],grave)
	ok = ok and names(s.hand[p]) == (["P2-05"] if id == "M1-133" and kept else [])
	check(p,id+" "+spell+mode,ok,[fired,answered,settled,s.player_hp[p],names(s.deck[p]),names(s.hand[p]),names(s.graveyard[p]),names(s.boards[p].face_up_units()),target.current_dp])
	d.dispose()
