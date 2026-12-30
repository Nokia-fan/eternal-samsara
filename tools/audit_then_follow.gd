extends "res://tools/audit_then_journey.gd"

## 303.5、826、838。核对两段在真实连锁中的先后、对象去向和后续收益。
func run() -> void:
	CardDatabase.initialize()
	seed(82611)
	for p in 2:
		for id: String in ["M2-54","G2-127","M1-10","G2-03","M1-26","G2-28"]:
			for mode: String in ["正常","材料先回手","杨戬自救","杨戬放弃","韩梅梅自救","韩梅梅放弃"]:
				offering(p,id,mode)
			if id in ["M2-54","G2-127"]:
				for mode: String in ["自毁","自毁加盾","我方玩家","零护盾","来源先回手"]:
					offering(p,id,mode)
			elif id in ["M1-26","G2-28"]:
				for mode: String in ["后段先回手","来源先回手","自毁","伤害载具"]:
					offering(p,id,mode)
			else: offering(p,id,"没有战魂")
		for id: String in ["M3-01","G2-10"]:
			for mode: String in ["机械","暗属性","各一次","白马保护","白马放弃","先回手","免疫起动","无材料"]:
				emperor(p,id,mode)
		for id: String in ["M2-66","G2-136"]:
			for mode: String in ["五费","六费","缺水","载具","本体回手","对方回手","免疫"]:
				twins_case(p,id,mode)
		for id: String in ["M2-68","G2-155"]:
			for mode: String in ["正常","自己","放弃","非吸血鬼","仅对方"]:
				singer(p,id,mode)
		for id: String in ["M2-25","G2-62"]:
			for mode: String in ["圣剑","异印","无圣剑","缺风","少一费","满场"]:
				perseus(p,id,mode)
		for id: String in ["M2-54","G2-127","M1-10","G2-03","M1-26","G2-28"]:
			for mat: String in ["P1-67","P1-68"]:
				immune_target(p,id,mat,false)
				if id in ["M1-26","G2-28"]: immune_target(p,id,mat,true)
		for id: String in ["M1-79","G2-114","M2-34","M2-77","G2-184"]:
			for mode: String in ["正常","已有同印","回场前满场"]:
				delayed(p,id,mode)
			if id != "M2-34":
				delayed(p,id,"先回手")
				delayed(p,id,"再次移出")
			if id in ["M2-77","G2-184"]:
				delayed(p,id,"离场不触发")
				delayed(p,id,"进场不触发")
		for id: String in ["M2-65","G2-156"]:
			for mode: String in ["三张","满场","已有移出","免疫起动","仅两张","混入载具","缺暗","四费","中途取消"]:
				mammon_case(p,id,mode)
		for mode: String in ["对方玩家","我方玩家","双方魔法","仅对方魔法","无魔法","放弃"]:
			angel_guard(p,mode)
	print("THEN FOLLOW ",checked," 差异 ",failed)
	quit(2 if checked != 350 else (1 if failed else 0))

## 同一个起动可能同时列出多组前段、后段组合。动作必须同时匹配全部关键词。
func select_action(d: Duel,kind: String,id: String,parts: Array,labels: Array) -> bool:
	var offered: Array = d.view(d.actor).actions
	for i in offered.size():
		var a: Dictionary = offered[i]
		if a.kind != kind or a.get("id","") != id: continue
		labels.append(a.text)
		if parts.all(func(part: String) -> bool: return part in a.text):
			return d.play(d.actor,d.step,i).is_empty()
	return false

func has_label(labels: Array,word: String) -> bool:
	for label: String in labels:
		if word in label: return true
	return false

func answer_wind(d: Duel,q: int,target: String) -> bool:
	return d.actor == q and d.s.effect_chain.is_open and d.s.effect_chain.items.size() == 1 and pick(d,"play","M1-112",c(target).card_name)

func offering(p: int,id: String,mode: String) -> void:
	var q := 1-p
	var d := duel(p)
	var s := d.s
	var angel := id in ["M2-54","G2-127"]
	var giant := id in ["M1-10","G2-03"]
	var captain := not angel and not giant
	var source := unit(s,p,id)
	var ap := source.current_ap
	var dp := source.current_dp
	var self_cost := mode.begins_with("自毁")
	var yang := mode.begins_with("杨戬")
	var han := mode.begins_with("韩梅梅")
	var saved := mode.ends_with("自救")
	var to_player := p if mode == "我方玩家" else q
	var mat := "M1-17" if angel else "M1-04"
	if self_cost: mat = id
	if mode == "零护盾": mat = "M1-04"
	if yang:
		mat = "P3-X23"
		s.hand[p] = [c("P2-76")]
	if han:
		mat = "P2-29"
		unit(s,p,"SP-143",2)
	if angel and (yang or han or mode == "自毁加盾"):
		assert(s.boards[p].place_magic(c("S11-C07"),0))
	if not self_cost and mode != "没有战魂": unit(s,p,mat,1)
	var target := "M2-34" if mode == "伤害载具" else "P2-24"
	var victim := unit(s,q,target)
	var original := victim.current_dp
	var shield := 0 if mode == "零护盾" else (1 if yang or han else 2)
	if self_cost: shield = 4 if mode == "自毁加盾" else 3
	if angel: assert(s.boards[p].shield_value_for(locate(s,p,mat)) == shield)
	var response: String = {"材料先回手":mat,"后段先回手":target,"来源先回手":id}.get(mode,"")
	if not response.is_empty(): s.hand[q] = [c("M1-112")]
	d.advance()
	var words := ["破坏",c(mat).card_name]
	if angel: words.append("我方玩家" if to_player == p else "对方玩家")
	if giant: words.append("+2/+2")
	if captain: words.append(c(target).card_name)
	var labels := []
	var fired := select_action(d,"skill",id,words,labels)
	var ready := mode == "没有战魂" or fired
	if not response.is_empty():
		ready = fired and locate(s,p,mat) != null and answer_wind(d,q,response)
	var menu := []
	var settled := finish_steps(d,["不发动"] if mode.ends_with("放弃") else ["舍弃七星宝剑","无效此次破坏"],menu)
	var destroyed := not saved and mode not in ["没有战魂","材料先回手"]
	var ok: bool = ready and settled and fired == (mode != "没有战魂")
	ok = ok and (c(mat) in s.graveyard[p]) == destroyed and (c(mat) in s.hand[p]) == (mode == "材料先回手")
	ok = ok and (locate(s,p,mat) != null) == saved
	if not self_cost: ok = ok and (locate(s,p,id) == source) == (mode != "来源先回手")
	if mode == "来源先回手": ok = ok and c(id) in s.hand[p]
	if yang or han:
		ok = ok and has_label(menu,"不发动") and has_label(menu,"无效")
		if yang: ok = ok and (c("P2-76") in s.graveyard[p]) == saved and (c("P2-76") in s.hand[p]) != saved
		if han: ok = ok and s.deck[p].size() == 10-int(saved) and s.hand[p].count(c("M1-04")) == int(saved)
	if angel:
		ok = ok and s.player_hp[to_player] == 30-(shield if destroyed else 0) and s.player_hp[1-to_player] == 30
	if giant:
		ok = ok and source.current_ap == ap+2*int(destroyed) and source.current_dp == dp+2*int(destroyed)
		ok = ok and source.group_protected_this_turn == destroyed
	if captain:
		if mode == "后段先回手": ok = ok and c(target) in s.hand[q] and not locate(s,q,target)
		else: ok = ok and locate(s,q,target) == victim and victim.current_dp == original-2*int(destroyed)
	var result := [fired,ready,settled,names(s.graveyard[p]),names(s.hand[p]),s.player_hp[to_player],source.current_ap-ap,original-victim.current_dp,menu.slice(0,2)]
	if not fired and mode != "没有战魂": result.append(labels.slice(0,3))
	check(p,id+" "+mode,ok,result)
	d.dispose()

## 李玄飞两个起动各限一次。暗属性华雄能由白马义从保护，陷阵营免疫起动。
func emperor(p: int,id: String,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var hero := unit(s,p,id)
	var mech := mode == "机械"
	var mat := "M1-79" if mech else ("P1-68" if mode == "免疫起动" else "P1-62")
	if mode != "无材料": unit(s,p,mat,1)
	if mode == "各一次": unit(s,p,"M1-79",2)
	if mode.begins_with("白马"): unit(s,p,"P3-S17",2)
	if mode == "先回手": s.hand[1-p] = [c("M1-112")]
	d.advance()
	var labels := []
	var fired := select_action(d,"skill",id,["机械" if mech else "暗属性",c(mat).card_name],labels)
	var ready := mode != "先回手" or (fired and answer_wind(d,1-p,mat))
	var menu := []
	var settled := finish_steps(d,["不发动"] if mode == "白马放弃" else ["移出白马","无效此次破坏"],menu)
	var active := mode in ["机械","暗属性","各一次","白马放弃"]
	var ok: bool = ready and settled and fired == (mode not in ["免疫起动","无材料"])
	ok = ok and (c(mat) in s.graveyard[p]) == active and (c(mat) in s.hand[p]) == (mode == "先回手")
	if mode == "各一次":
		var second := pick(d,"skill",id,"破坏机械") and drain(d)
		ok = ok and second and c("M1-79") in s.graveyard[p]
	if mode.begins_with("白马"):
		ok = ok and has_label(menu,"白马") and has_label(menu,"不发动") and (c("P3-S17") in s.removed[p]) == (mode == "白马保护")
		ok = ok and (locate(s,p,mat) != null) == (mode == "白马保护")
	var value := 10 if mode == "各一次" else (7 if active else 4)
	ok = ok and hero.current_ap == value and hero.current_dp == value
	check(p,id+" "+mode,ok,[fired,ready,settled,hero.current_ap,hero.current_dp,names(s.graveyard[p]),names(s.removed[p]),menu.slice(0,2),labels.slice(0,1)])
	d.dispose()

func twins_case(p: int,id: String,mode: String) -> void:
	var q := 1-p
	var d := duel(p)
	var s := d.s
	var target: String = {"六费":"P2-24","载具":"M2-34","免疫":"P1-68"}.get(mode,"P2-35")
	unit(s,p,id)
	unit(s,q,target)
	if mode == "缺水": mana(s,p,["MS-DARK","MS-DARK","MS-FIRE","MS-EARTH","MS-WIND"])
	if mode.ends_with("回手"): s.hand[q] = [c("M1-112")]
	d.advance()
	var fired := pick(d,"skill",id,c(target).card_name)
	var ready := not mode.ends_with("回手") or (fired and locate(s,p,id) != null and answer_wind(d,q,id if mode == "本体回手" else target))
	var settled := drain(d)
	var active := mode == "五费"
	var ok: bool = ready and settled and fired == (active or mode.ends_with("回手"))
	ok = ok and (c(id) in s.removed[p]) == active and (c(target) in s.removed[q]) == active
	ok = ok and (locate(s,p,id) != null) == (not active and mode != "本体回手") and (c(id) in s.hand[p]) == (mode == "本体回手")
	ok = ok and (locate(s,q,target) != null) == (not active and mode != "对方回手") and (c(target) in s.hand[q]) == (mode == "对方回手")
	check(p,id+" "+mode,ok,[fired,ready,settled,names(s.removed[p]),names(s.removed[q]),names(s.hand[p]),names(s.hand[q])])
	d.dispose()

func singer(p: int,id: String,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var mat := "M1-04" if mode == "非吸血鬼" else "SA-36"
	var owner := 1-p if mode == "仅对方" else p
	if mode != "自己": unit(s,owner,mat,1)
	s.hand[p] = [c(id)]
	d.advance()
	var fired := pick(d,"play",id,"攻击区 1")
	var menu := []
	var settled := finish_steps(d,["侍女艾伦"] if mode == "正常" else (["硬核"] if mode == "自己" else ["不发动","放弃"]),menu)
	var hero := locate(s,p,id)
	var active := mode == "正常"
	var self_return := mode == "自己"
	var ok: bool = fired and settled and (c(id) in s.hand[p]) == self_return
	if self_return: ok = ok and not hero
	else:
		var value := 5 if active else 3
		ok = ok and hero != null and hero.current_ap == value and hero.current_dp == value
		ok = ok and (c(mat) in s.hand[owner]) == active and (locate(s,owner,mat) != null) != active
	if mode == "放弃": ok = ok and has_label(menu,"不发动") and has_label(menu,"侍女艾伦")
	if mode in ["非吸血鬼","仅对方"]: ok = ok and not has_label(menu,c(mat).card_name)
	var ap := hero.current_ap if hero else 0
	if active:
		var turn := s.current_turn
		var ended := pick(d,"end") and drain(d) and s.current_turn > turn
		ok = ok and ended and hero.current_ap == 3 and hero.current_dp == 3
	check(p,id+" "+mode,ok,[fired,settled,ap,names(s.hand[p]),menu.slice(0,3)])
	d.dispose()

func perseus(p: int,id: String,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var sword := "M2-83" if (id == "M2-25") != (mode == "异印") else "G2-193"
	var stones := ["MS-WIND","MS-WIND","MS-WATER","MS-DARK"]
	if mode == "缺风": stones[1] = "MS-EARTH"
	if mode == "少一费": stones.pop_back()
	mana(s,p,stones)
	if mode == "满场": pack_board(s,p)
	s.hand[p] = [c(id)]
	s.graveyard[p] = [c("P2-76")]
	if mode != "无圣剑": s.graveyard[p].append(c(sword))
	var before: Array = s.graveyard[p].duplicate()
	d.advance()
	var fired := pick(d,"skill",id,"取回") or pick(d,"play",id,"取回")
	var settled := drain(d)
	var active := mode in ["圣剑","异印"]
	var ok: bool = settled and fired == active and (locate(s,p,id) != null) == active
	ok = ok and s.hand[p] == [c(sword if active else id)] and s.graveyard[p] == ([c("P2-76")] if active else before)
	check(p,id+" "+mode,ok,[fired,settled,names(s.hand[p]),names(s.graveyard[p])])
	d.dispose()

## 高顺与陷阵营都写「免疫起动式效果」。分别查前段和后段的指定是否合法。
func immune_target(p: int,id: String,mat: String,enemy: bool) -> void:
	var d := duel(p)
	var s := d.s
	var src := unit(s,p,id)
	var target := unit(s,1-p if enemy else p,mat,1)
	var other := unit(s,p,"M1-04",2) if enemy else unit(s,1-p,"P2-24")
	var dp := target.current_dp
	var ap := src.current_ap
	var words := ["破坏",c(mat).card_name]
	if id in ["M1-26","G2-28"]: words.append(other.card_data.card_name)
	if id in ["M2-54","G2-127"]: words.append("对方玩家")
	d.advance()
	var labels := []
	var fired := select_action(d,"skill",id,words,labels)
	var menu := []
	var settled := finish_steps(d,["不发动"],menu)
	var ok: bool = not fired and settled and target.current_dp == dp and src.current_ap == ap
	ok = ok and locate(s,target.owner_id,mat) == target and locate(s,other.owner_id,other.card_data.id) == other
	check(p,id+" "+("后段指定" if enemy else "前段破坏")+mat,ok,[fired,settled,names(s.graveyard[p]),names(s.graveyard[1-p]),target.current_dp,ap,src.current_ap,menu.slice(0,2)])
	d.dispose()

## 602.2。同印牌共享 CardData，不能用同印或第二次移出的牌代替原目标。
func delayed(p: int,id: String,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var spell := id in ["M2-77","G2-184"]
	var mat := "M1-04" if spell else id
	if mode == "离场不触发": mat = "P2-04"
	if mode == "进场不触发": mat = "P2-37"
	var original := unit(s,p,mat)
	original.take_damage(1)
	if spell: s.hand[p] = [c(id)]
	if mode == "回场前满场":
		pack_board(s,p)
		s.hand[p].append(c("SA-36"))
	if mode == "已有同印": s.removed[p] = [c(mat)]
	if mode == "先回手": s.hand[1-p] = [c("M1-112")]
	if mode == "离场不触发": s.hand[p].append(c("P2-11"))
	if mode == "进场不触发": mana(s,p,["MS-WATER","MS-WATER","MS-EARTH","MS-EARTH"])
	if mode == "再次移出":
		s.deck[p] = []
		assert(s.boards[p].place_magic(c("M1-128"),0))
		unit(s,p,"M8-32",1)
		unit(s,p,"P2-24",2)
		s.hand[p].append(c("M2-65"))
	var stones: int = s.stones[p].size()
	d.advance()
	var fired := pick(d,"play",id,c(mat).card_name) if spell else pick(d,"skill",id,"移出")
	var ready := mode != "先回手" or (fired and answer_wind(d,1-p,mat))
	var menu := []
	var settled := finish_steps(d,["放置","攻击区"],menu)
	var first := names(s.removed[p]).count(mat)
	var earlier := int(mode == "已有同印")
	var ok: bool = fired and ready and settled and first == earlier+int(mode != "先回手")
	ok = ok and not names(s.boards[p].face_up_units()).has(mat) and (c(mat) in s.hand[p]) == (mode == "先回手")
	if spell: ok = ok and c(id) in s.graveyard[p]
	if mode == "回场前满场":
		ready = pick(d,"play","SA-36","攻击区 1") and drain(d) and s.boards[p].face_up_units().size() == 6
	if mode == "再次移出": ready = banish_again(d,p,mat)
	var turn := s.current_turn
	var ended := pick(d,"end") and finish_steps(d,["防守区","放置"],menu) and s.current_turn > turn
	var back := mode not in ["先回手","回场前满场","再次移出"]
	var returned: UnitInstance
	for u: UnitInstance in s.boards[p].face_up_units():
		if u.card_data.id == mat: returned = u
	var remaining := names(s.removed[p]).count(mat)
	ok = ok and ready and ended and (returned != null) == back and remaining == first-int(back)
	if back: ok = ok and returned.current_dp == c(mat).defense_power and returned.current_zone == DEF
	if mode == "已有同印": ok = ok and s.removed[p] == [c(mat)]
	if mode == "离场不触发": ok = ok and not locate(s,p,"P2-11") and c("P2-11") in s.hand[p] and s.deck[p].size() == 10
	if mode == "进场不触发": ok = ok and s.stones[p].size() == stones and s.deck[p].size() == 10
	check(p,id+" "+mode,ok,[fired,ready,settled,first,ended,remaining,names(s.boards[p].face_up_units()),names(s.hand[p]),menu.slice(0,3)])
	d.dispose()

## 用时空传送器替换天机抽牌，取回唯一的移出牌。重新使用后由玛蒙的手牌规则移出三个战魂。
func banish_again(d: Duel,p: int,mat: String) -> bool:
	var s := d.s
	if not pick(d,"skill","M8-32","抽") or not drain(d) or not s.removed[p].is_empty(): return false
	if mat not in names(s.hand[p]) or not pick(d,"play",mat,"攻击区 1") or not drain(d): return false
	if not pick(d,"skill","M2-65","手牌规则"): return false
	if not finish_mammon(d,"M2-65"): return false
	return locate(s,p,"M2-65") != null and names(s.removed[p]).count(mat) == 1 and s.removed[p].size() == 3

func finish_mammon(d: Duel,id: String) -> bool:
	for word: String in ["我方攻2","我方攻3","攻击区1"]:
		if not pick(d,"skill",id,word): return false
	return drain(d)

## 选择三张再决定位置，放置可以利用移出后空出的格子。中途取消不能移走部分战魂。
func mammon_case(p: int,id: String,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var stones := ["MS-DARK","MS-DARK","MS-WIND","MS-WATER","MS-FIRE"]
	if mode == "缺暗": stones[1] = "MS-LIGHT"
	if mode == "四费": stones.pop_back()
	mana(s,p,stones)
	s.hand[p] = [c(id)]
	var third: String = {"混入载具":"M2-34","免疫起动":"P1-68"}.get(mode,"M1-17")
	unit(s,p,"M1-04")
	unit(s,p,"P2-24",1)
	if mode != "仅两张": unit(s,p,third,2)
	if mode == "满场":
		for i in 3: unit(s,p,"P2-29",i,DEF)
	if mode == "已有移出":
		s.removed[p] = [c("P2-05")]
		s.removed[1-p] = [c("P2-35")]
	var field := names(s.boards[p].face_up_units())
	var before := names(s.removed[p])
	d.advance()
	var fired := pick(d,"skill",id,"我方攻1")
	var active := mode in ["三张","满场","已有移出","免疫起动"]
	var ready := true
	if mode == "中途取消":
		ready = fired and pick(d,"skill",id,"第2张") and pick(d,"cancel") and drain(d)
	elif fired:
		ready = finish_mammon(d,id)
	var hero := locate(s,p,id)
	var ap := hero.current_ap if hero else 0
	var ok: bool = ready and fired == (active or mode == "中途取消") and (hero != null) == active
	if active:
		var expected := before+["M1-04","P2-24",third]
		expected.sort()
		var actual := names(s.removed[p])
		actual.sort()
		ok = ok and actual == expected and c(id) not in s.hand[p] and s.boards[p].attack_slots[0] == hero
		ok = ok and ap == (8 if mode == "已有移出" else 6) and hero.current_dp == ap
		ok = ok and names(s.boards[p].face_up_units()).count("P2-29") == (3 if mode == "满场" else 0)
	else:
		ok = ok and names(s.boards[p].face_up_units()) == field and names(s.removed[p]) == before and c(id) in s.hand[p]
	check(p,id+" "+mode,ok,[fired,ready,names(s.removed[p]),names(s.boards[p].face_up_units()),ap])
	d.dispose()

func angel_guard(p: int,mode: String) -> void:
	var id := "M2-49"
	var d := duel(p)
	var s := d.s
	var mine := mode not in ["无魔法","仅对方魔法"]
	var enemy := mode in ["双方魔法","仅对方魔法"]
	if mine: assert(s.boards[p].place_magic(c("P2-76"),0))
	if enemy: assert(s.boards[1-p].place_magic(c("S11-C07"),0))
	s.hand[p] = [c(id)]
	d.advance()
	var fired := pick(d,"play",id,"攻击区 1")
	var menu := []
	var recipient := p if mode == "我方玩家" else 1-p
	var words := ["不发动","放弃"] if mode == "放弃" else ["七星宝剑","我方玩家" if recipient == p else "对方玩家"]
	var settled := finish_steps(d,words,menu)
	var active := mine and mode != "放弃"
	var ok: bool = fired and settled and locate(s,p,id) != null
	ok = ok and (c("P2-76") in s.graveyard[p]) == active and (c("P2-76") in s.boards[p].magic_slots) == (mine and not active)
	ok = ok and s.player_hp[recipient] == (27 if active else 30) and s.player_hp[1-recipient] == 30
	if enemy: ok = ok and c("S11-C07") in s.boards[1-p].magic_slots
	if mode == "放弃": ok = ok and has_label(menu,"七星宝剑") and has_label(menu,"不发动")
	check(p,id+" "+mode,ok,[fired,settled,names(s.graveyard[p]),s.player_hp,menu.slice(0,4)])
	d.dispose()
