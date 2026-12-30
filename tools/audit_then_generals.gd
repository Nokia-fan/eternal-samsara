extends "res://tools/audit_then_movement.gd"

## 三国牌。只通过联机裁判给玩家的指令发动，独立核对移动、展示和后续结果。
func run() -> void:
	CardDatabase.initialize()
	seed(82606)
	for p in 2:
		for card: String in ["P1-15","M1-04","P1-32","P3-S06","P3-S10","P3-S23","P3-S31","七次"]:
			zhao_yun(p,card)
		for mode: String in ["十九点","二十点","二十一点","战魂","放弃","无关羽","异名","混合","满场","先用掉"]:
			ride(p,mode)
		for mode: String in ["展示两张","同名两张","不足两张","非三国","三国载具","放弃"]:
			xiao_qiao(p,mode)
		for mode: String in ["另一武将","选自己","无其他战魂","非武将","放弃"]:
			zhang_he(p,mode)
		for mode: String in ["一张暗","两张暗","无暗","放弃"]:
			yu_ji(p,mode)
		for id: String in ["P1-02","P1-03"]:
			for mode: String in ["场上曹操","墓地曹操","没有曹操","火不足","总数不足","普通七费"]:
				bodyguard(p,id,mode)
		for mode: String in ["二费战魂","四费战魂","四费魔法","无吕布","超费"]:
			gate(p,mode)
		for id: String in ["P3-S01","P3-S13"]:
			for mode: String in ["一张","两张","提前结束","不发动后续","放弃","无候选","非三国","属性不足","满场","只剩一位"]:
				reinforce(p,id,mode)
		for mode: String in ["战区","搭载","分别放置","只取一张","第十一张","非武将","属性不足","非三国载具","无载具","放弃","满场"]:
			zhou_yu(p,mode)
	print("THEN GENERALS ",checked," 差异 ",failed)
	quit(2 if checked != 162 else (1 if failed else 0))

func ids(pool: Array) -> Array:
	var result := []
	for item in pool:
		if item is UnitInstance: result.append(item.card_data.id)
		elif item: result.append(item.id)
	return result

func has_action(d: Duel,kind: String,id: String,word: String = "") -> bool:
	for a: Dictionary in d.view(d.actor).actions:
		if a.kind == kind and a.get("id","") == id and (word.is_empty() or word in a.text): return true
	return false

## 未提供放弃时仍走完裁判的强制选项，方便定位实际去向。
func resolve_choices(d: Duel,words: Array,log: Array) -> bool:
	for i in 32:
		if finished(d): return true
		for a: Dictionary in d.view(d.actor).actions:
			if a.kind == "choose": log.append(a.text)
		if not proceed(d,words): return false
	return false

func decline(words: Array) -> Array:
	return ["不发动","放弃","不破坏","不使用","跳过","取消"] + words

func zhao_yun(p: int,material: String) -> void:
	var d := duel(p)
	var s := d.s
	var u := unit(s,p,"P1-41")
	var limit := material == "七次"
	var mat := c("P1-15" if limit else material)
	var extra := mat.is_extra_deck
	var wanted := 7 if limit else (1 if material == "P1-15" else 0)
	for i in (8 if limit else 1): s.graveyard[p].append(mat)
	s.deck[p] = [c("M1-08")]
	d.advance()
	var first := pick(d,"attack","P1-41","攻击对方玩家") and drain(d) and s.player_hp[1-p] < 30
	var before := has_action(d,"attack","P1-41")
	var fired := 0
	for i in (8 if limit else 1):
		if not pick(d,"skill","P1-41",mat.card_name): break
		fired += 1
		if not drain(d): break
	var attack := has_action(d,"attack","P1-41","攻击对方玩家")
	var hp := s.player_hp[1-p]
	var second := attack and pick(d,"attack","P1-41","攻击对方玩家") and drain(d) and s.player_hp[1-p] < hp
	var ok := first and not before and finished(d) and u.get_max_attacks_per_turn() == 1+wanted and attack == (wanted > 0) and second == attack
	ok = ok and s.deck[p].front() == c("M1-08") and s.deck[p].count(mat) == wanted
	if extra:
		# 按 924.3 已执行移动时应改为移出，实际未置底时不能增加攻击次数。
		ok = ok and s.removed[p].count(mat) == fired and s.graveyard[p].count(mat) == 1-fired
	else:
		ok = ok and fired == wanted and s.graveyard[p].count(mat) == (8 if limit else 1)-wanted
	check(p,"P1-41 赵云 "+material,ok,[fired,s.graveyard[p].size(),s.deck[p].count(mat),s.removed[p].count(mat),u.get_max_attacks_per_turn(),first,before,attack,second,hp,s.player_hp[1-p]])
	d.dispose()

func ride(p: int,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var q := 1-p
	# 「已受到20点伤害」按累计达到20点判断，单次伤害不必达到20点。
	var damage := 19 if mode == "十九点" else (21 if mode == "二十一点" else 20)
	s.apply_damage_to_player(p,10,false,q)
	assert(s.player_hp[p] == 20)
	s.apply_damage_to_player(p,damage-10,false,q)
	assert(s.player_hp[p] == 30-damage)
	var spirit := mode == "战魂"
	if spirit: unit(s,q,"M1-03")
	else: assert(s.boards[q].place_magic(c("M1-104"),0))
	s.hand[p] = [c("P1-90")]
	if mode in ["异名","混合"]: s.hand[p].append(c("P1-23"))
	if mode not in ["异名","无关羽"]: s.hand[p].append(c("P1-39"))
	if mode == "满场":
		for zone: Enums.ZoneType in [ATK,DEF]:
			for i in 3: unit(s,p,"M1-65",i,zone)
	d.advance()
	var fired := pick(d,"play","P1-90")
	var interrupt := mode == "先用掉"
	var spent := interrupt and fired and s.effect_chain.is_open and not s.effect_chain.items.is_empty() and d.actor == p and pick(d,"play","P1-39","攻击区 2")
	var words := ["凌统","热盾守卫","星夜宁静","关羽","攻击区"]
	var menus := []
	var settled := resolve_choices(d,decline(words) if mode == "放弃" else words,menus)
	var active := damage >= 20 and mode in ["二十点","二十一点","战魂","放弃","混合"]
	var destroy := active and mode != "放弃"
	var enemy := c("M1-03" if spirit else "M1-104")
	var preserved := locate(s,q,enemy.id) != null if spirit else enemy in s.boards[q].magic_slots
	var guan := locate(s,p,"P1-39")
	var ok := settled and (guan != null) == (active or interrupt) and locate(s,p,"P1-23") == null
	ok = ok and (enemy in s.graveyard[q]) == destroy and preserved != destroy
	if active: ok = ok and fired and c("P1-39") not in s.hand[p]
	if interrupt: ok = ok and spent and guan == s.boards[p].attack_slots[1]
	if mode in ["异名","混合"]: ok = ok and c("P1-23") in s.hand[p]
	if mode in ["满场","十九点"]: ok = ok and c("P1-39") in s.hand[p]
	check(p,"P1-90 千里走单骑 "+mode,ok,[damage,fired,spent,settled,guan != null,locate(s,p,"P1-23") != null,enemy in s.graveyard[q],menus.slice(0,3)])
	d.dispose()

func xiao_qiao(p: int,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var second: String = {"同名两张":"P1-15","非三国":"M1-04","三国载具":"P1-32"}.get(mode,"P1-23")
	var pair := [c("P1-15")]
	if mode != "不足两张": pair.append(c(second))
	s.hand[p] = [c("P1-35")] + pair
	var top := [c("M1-08"),c("M1-15"),c("M1-07"),c("M1-03")]
	s.deck[p] = top.duplicate()
	d.advance()
	var fired := pick(d,"play","P1-35","攻击区 1")
	var menus := []
	var words := ["虎豹骑","凌统"]
	var settled := resolve_choices(d,decline(words) if mode == "放弃" else words,menus)
	var active := mode in ["展示两张","同名两张"]
	var shown := displayed(d,1-p,p)
	var expected := ids(pair) if active else []
	shown.sort()
	expected.sort()
	var watch := displayed(d,-1,p)
	watch.sort()
	var ok := fired and settled and locate(s,p,"P1-35") != null and shown == expected and watch == expected
	if active:
		var bottom := ids(s.deck[p].slice(1))
		bottom.sort()
		ok = ok and s.hand[p] == top.slice(0,3) and s.deck[p].size() == 3 and s.deck[p].front() == top[3] and bottom == expected
	else: ok = ok and s.hand[p] == pair and s.deck[p] == top
	check(p,"P1-35 小乔 "+mode,ok,[fired,settled,shown,ids(s.hand[p]),ids(s.deck[p]),menus.slice(0,3)])
	d.dispose()

func zhang_he(p: int,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var ally := "P3-S14" if mode == "非武将" else "P1-23"
	if mode != "无其他战魂": unit(s,p,ally,1)
	s.hand[p] = [c("P1-73")]
	s.deck[p] = [c("M1-08"),c("M1-15")]
	d.advance()
	var fired := pick(d,"play","P1-73","攻击区 1")
	var menus := []
	var words := ["张郃","凌统"] if mode == "选自己" else ["凌统","黄月英"]
	var settled := resolve_choices(d,decline(words) if mode == "放弃" else words,menus)
	var active := mode in ["另一武将","选自己"]
	var ok := fired and settled and locate(s,p,"P1-73") != null
	ok = ok and (locate(s,p,ally) != null) == (not active and mode != "无其他战魂")
	ok = ok and s.hand[p] == ([c(ally),c("M1-08")] if active else []) and s.deck[p].size() == (1 if active else 2)
	check(p,"P1-73 张郃 "+mode,ok,[fired,settled,ids(s.boards[p].face_up_units()),ids(s.hand[p]),menus.slice(0,3)])
	d.dispose()

func yu_ji(p: int,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	s.hand[p] = [c("P1-75")]
	s.player_hp[p] = 20
	s.deck[p] = [c("M1-08"),c("M1-15"),c("M1-07")]
	if mode == "两张暗": s.deck[p].append(c("P1-73"))
	if mode != "无暗": s.deck[p].append(c("P1-63"))
	var expected := ids(s.deck[p])
	var active := mode in ["一张暗","两张暗"]
	if active: expected.erase("P1-63")
	expected.sort()
	d.advance()
	var fired := pick(d,"play","P1-75","攻击区 1")
	var menus := []
	var words := ["吕布"]
	var settled := resolve_choices(d,decline(words) if mode == "放弃" else words,menus)
	var actual := ids(s.deck[p])
	actual.sort()
	var ok := fired and settled and locate(s,p,"P1-75") != null and s.player_hp[p] == (23 if active else 20)
	ok = ok and s.graveyard[p] == ([c("P1-63")] if active else []) and actual == expected
	check(p,"P1-75 于吉 "+mode,ok,[fired,settled,ids(s.graveyard[p]),s.player_hp[p],menus.slice(0,3)])
	d.dispose()

## 翻开者上个己方回合已盖放。战区仅剩一位时，放置第一张成功仍应询问后续。
func cover(s: GameState,p: int,id: String,mode: String) -> void:
	var u := unit(s,p,id)
	u.face_down = true
	u.entered_turn = s.current_turn-2
	if mode in ["满场","只剩一位"]:
		for zone: Enums.ZoneType in [ATK,DEF]:
			for i in 3:
				if mode == "只剩一位" and zone == DEF and i == 2: continue
				if s.boards[p].is_slot_empty(zone,i): unit(s,p,"M1-65",i,zone)

func set_stones(s: GameState,p: int,stones: Array) -> void:
	s.stones[p].clear()
	s.mana_zone[p].clear()
	for id: String in stones: s.add_stone(p,c(id))

func reinforce(p: int,id: String,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var q := 1-p
	cover(s,p,id,mode)
	if mode == "属性不足":
		set_stones(s,p,["MS-WIND","MS-WIND","MS-FIRE","MS-FIRE","MS-WATER"])
	var first := "P1-15"
	if mode == "属性不足": first = "P1-23"
	if mode == "非三国": first = "M1-04"
	if mode != "无候选": s.hand[p].append(c(first))
	if mode in ["两张","提前结束","只剩一位"]: s.hand[p].append(c("P1-23"))
	var expected := s.hand[p].duplicate()
	var count := 2 if mode == "两张" else (1 if mode in ["一张","提前结束","不发动后续","只剩一位"] else 0)
	var follow := count > 0 and mode != "不发动后续"
	for i in count: expected.pop_front()
	unit(s,q,"M1-03")
	unit(s,q,"M1-08",0,DEF)
	assert(s.boards[q].place_magic(c("M1-104"),0))
	s.graveyard[q] = [c("M1-04"),c("M1-98")]
	d.advance()
	var fired := pick(d,"skill",id,"翻开")
	var words := ["虎豹骑","凌统","移出对方","破坏对方"]
	if mode == "放弃": words.push_front("不发动")
	if mode == "提前结束": words.push_front("结束放置")
	if mode == "不发动后续": words.push_front("不发动后续")
	var menus := []
	var settled := resolve_choices(d,words,menus)
	var got := ids(s.boards[p].face_up_units())
	var banish := id == "P3-S01" and follow
	var destroy := id == "P3-S13" and follow
	var ok := fired and settled and id in got and s.hand[p] == expected and "M1-04" not in got
	ok = ok and ("P1-15" in got) == (count > 0) and ("P1-23" in got) == (count > 1)
	ok = ok and (c("M1-104") in s.boards[q].magic_slots) != banish and c("M1-98") in s.graveyard[q]
	for card: String in ["M1-104","M1-04"]:
		ok = ok and (c(card) in s.removed[q]) == banish
	ok = ok and (c("M1-04") in s.graveyard[q]) != banish
	for card: String in ["M1-03","M1-08"]:
		ok = ok and (locate(s,q,card) == null) == destroy and (c(card) in s.graveyard[q]) == destroy
	check(p,id+" 翻开放置 "+mode,ok,[fired,settled,got,ids(s.hand[p]),ids(s.removed[q]),ids(s.graveyard[q]),menus.slice(-2)])
	d.dispose()

func zhou_yu(p: int,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	cover(s,p,"P3-S07",mode)
	if mode == "属性不足": set_stones(s,p,["MS-WATER","MS-WATER","MS-WIND","MS-FIRE"])
	var ship := "M1-30" if mode == "非三国载具" else "P1-32"
	if mode != "无载具": s.hand[p].append(c(ship))
	var ally := "P3-S14" if mode == "非武将" else "P1-15"
	s.deck[p] = []
	if mode == "第十一张":
		for i in 9: s.deck[p].append(c("M1-65"))
	s.deck[p].append(c(ally))
	if mode in ["分别放置","只取一张"]: s.deck[p].append(c("P1-23"))
	while s.deck[p].size() < 10: s.deck[p].append(c("M1-65"))
	s.deck[p].append(c("P1-26"))
	var expected := ids(s.deck[p])
	var valid := mode not in ["无载具","非三国载具","放弃","满场"]
	var recruit := valid and mode not in ["非武将","属性不足"]
	if recruit: expected.erase(ally)
	if mode == "分别放置": expected.erase("P1-23")
	expected.sort()
	d.advance()
	var fired := pick(d,"skill","P3-S07","翻开")
	var menus := []
	var words := ["放置虎豹骑","放置国士之风","艨艟战舰"]
	if mode == "放弃": words.push_front("不发动")
	if mode == "只取一张": words.push_front("结束检视")
	var board := mode in ["搭载","分别放置"]
	if board: words.push_front("虎豹骑 搭载至")
	var settled := resolve_choices(d,words,menus)
	var host := locate(s,p,ship)
	var riders := ids(host.mounted_spirits) if host else []
	var actual := ids(s.deck[p])
	actual.sort()
	var ok := fired and settled and locate(s,p,"P3-S07") != null and (host != null) == valid
	ok = ok and (c(ship) in s.hand[p]) == (not valid and mode != "无载具") and actual == expected
	ok = ok and (locate(s,p,ally) != null) == (recruit and not board) and riders == ([ally] if board else [])
	ok = ok and (locate(s,p,"P1-23") != null) == (mode == "分别放置") and locate(s,p,"P1-26") == null
	for label: String in menus:
		if "孙权" in label: ok = false
	check(p,"P3-S07 周瑜 "+mode,ok,[fired,settled,ids(s.boards[p].face_up_units()),riders,actual.size(),menus.slice(-2)])
	d.dispose()

## 单独配置五张石，排除用七费普通召唤成功掩盖手牌规则缺失。
func bodyguard(p: int,id: String,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var stones := ["MS-FIRE","MS-FIRE","MS-FIRE","MS-WATER","MS-WATER"]
	if mode == "火不足": stones[2] = "MS-WATER"
	if mode == "总数不足": stones.pop_back()
	var ordinary := mode == "普通七费"
	if ordinary: stones.append_array(["MS-WIND","MS-WIND"])
	set_stones(s,p,stones)
	var in_play := mode == "场上曹操"
	if in_play: unit(s,p,"P1-01",0,DEF)
	elif not ordinary: s.graveyard[p] = [c("P1-23" if mode == "没有曹操" else "P1-01")]
	var grave := s.graveyard[p].duplicate()
	s.hand[p] = [c(id)]
	d.advance()
	var offered := has_action(d,"skill",id)
	var playable := has_action(d,"play",id)
	var fired := pick(d,"play",id,"攻击区 1") if ordinary else pick(d,"skill",id)
	if not ordinary and not fired and playable: fired = pick(d,"play",id)
	var menus := []
	var settled := resolve_choices(d,["曹操","攻击区"],menus)
	var active := mode in ["场上曹操","墓地曹操"]
	var ok := settled and fired == (ordinary or active) and (locate(s,p,id) != null) == (ordinary or active)
	if active:
		ok = ok and s.hand[p] == [c("P1-01")] and locate(s,p,"P1-01") == null and s.graveyard[p].is_empty()
	else:
		ok = ok and s.graveyard[p] == grave and s.hand[p] == ([] if ordinary else [c(id)])
	check(p,id+" "+mode,ok,[offered,playable,fired,settled,ids(s.hand[p]),ids(s.graveyard[p]),ids(s.boards[p].face_up_units())])
	d.dispose()

func gate(p: int,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var q := 1-p
	var spell := c("P1-98")
	if mode != "无吕布": unit(s,p,"P1-63")
	s.graveyard[p] = [spell]
	s.deck[p] = [c("M1-08"),c("M1-15"),c("M1-07")]
	var target: String = {"四费战魂":"P1-23","四费魔法":"M1-104","超费":"P1-02"}.get(mode,"M1-03")
	if mode == "四费魔法": assert(s.boards[q].place_magic(c(target),0))
	else: unit(s,q,target)
	d.advance()
	var offered := has_action(d,"skill",spell.id)
	var fired := pick(d,"skill",spell.id)
	var menus := []
	var settled := resolve_choices(d,[c(target).card_name],menus)
	var active := mode not in ["无吕布","超费"]
	var present := c(target) in s.boards[q].magic_slots if mode == "四费魔法" else locate(s,q,target) != null
	var ok := settled and fired == active and (spell in s.removed[p]) == active and (spell in s.graveyard[p]) != active
	ok = ok and present != active and (c(target) in s.graveyard[q]) == active
	ok = ok and s.hand[p] == ([c("M1-08"),c("M1-15")] if active else []) and s.deck[p].size() == (1 if active else 3)
	check(p,"P1-98 墓地规则 "+mode,ok,[offered,fired,settled,ids(s.removed[p]),ids(s.graveyard[q]),ids(s.hand[p])])
	d.dispose()
