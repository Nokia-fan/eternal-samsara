extends "res://tools/audit_then_visibility.gd"

## 复用联机裁判。卡牌移动要检查起点、终点和后续效果，不能只核对菜单。
func run() -> void:
	CardDatabase.initialize()
	seed(82604)
	for p in 2:
		for id: String in ["G1-53","GT-156"]:
			for mode: String in ["刚好","不足","少一张","同印新牌","场上有战魂","额外"]:
				rewind(p,id,mode)
		for id: String in ["M1-110","G2-175","M1-111","G2-173"]:
			for mode: String in ["正常","战魂先回手","载具先回手"]:
				sea(p,id,mode)
		for id: String in ["M2-86","S8-82","S11-A20"]:
			for mode: String in ["正常","占位","先回手","先破坏"]:
				rain(p,id,mode)
		for id: String in ["M2-90","M3-79"]:
			for mode: String in ["正常","先回手","先破坏"]:
				sacrifice(p,id,mode)
		for id: String in ["M2-86","S8-82","S11-A20"]:
			blocked_rain(p,id)
		for id: String in ["M2-52","G2-117","G1-01","S7-23","G1-82"]:
			for valid in [true,false]:
				recover(p,id,valid)
		for valid in [true,false]:
			borrow(p,valid)
		for id: String in ["M2-75","G2-171"]:
			for mode: String in ["命中","致死","先破坏魔法","战魂先回手"]:
				twister(p,id,mode)
		for id: String in ["M3-83","G2-180"]:
			for mode: String in ["正常","无黑潮","先用掉"]:
				abyss(p,id,mode)
	print("THEN MOVEMENT ",checked," 差异 ",failed)
	quit(2 if checked != 142 else (1 if failed else 0))

func drain(d: Duel,words: Array = []) -> bool:
	for i in 24:
		if finished(d): return true
		if not proceed(d,words): return false
	return false

func rewind(p: int,id: String,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var required := 4 if id == "GT-156" else 5
	var list := [c("M1-65"),c("M1-04"),c("M1-03"),c("M1-08")].slice(0,required-1)
	list.append(c("M1-15"))
	if mode == "不足": list.pop_back()
	if mode == "额外": list[required-1] = c("M10-02")
	s.graveyard[p] = list.duplicate()
	s.hand[p] = [c(id)]
	if mode == "场上有战魂": unit(s,p,"M1-11")
	if mode == "同印新牌": s.hand[p].append(c("M1-15"))
	s.player_hp[p] = 16
	s.deck[p] = [c("M1-05")]
	# 保留双方响应机会，在发出响应前验证选中的战魂仍在墓地。
	s.hand[1-p] = [c("M1-04")]
	d.advance()
	var fired := pick(d,"play",id)
	var pending: bool = fired and s.graveyard[p].size() == list.size() and s.effect_chain.items.size() == 1
	for i in mini(s.graveyard[p].size(),list.size()):
		pending = pending and s.graveyard[p][i].id == list[i].id
	if mode in ["少一张","同印新牌"] and pending:
		assert(s.move_card_to_removed(p,s.graveyard[p][required-1],"graveyard",required-1))
		if mode == "同印新牌": assert(s.discard_card(p,c("M1-15")))
	var settled := drain(d,["第1张"])
	var complete := mode in ["刚好","场上有战魂"]
	var expected := [c("M1-05")]
	if mode != "不足": expected.append_array(list.slice(0,required if complete else required-1))
	var moved: bool = s.deck[p] == expected and (list.back() in s.removed[p]) == (mode in ["少一张","额外","同印新牌"])
	if mode != "不足":
		for card: CardData in list.slice(0,required if complete else required-1):
			if card in s.graveyard[p]: moved = false
	var field := locate(s,p,"M1-11") != null
	if mode == "场上有战魂": moved = moved and field
	if mode == "同印新牌": moved = moved and c("M1-15") in s.graveyard[p]
	var result := [fired,pending,settled,s.deck[p].size()-1,s.removed[p].size(),s.player_hp[p],field,c("M1-15") in s.graveyard[p],s.deck[p].back().id]
	var ok: bool = settled and moved and s.player_hp[p] == (23 if complete else 16)
	ok = ok and ((not fired and s.graveyard[p] == list) if mode == "不足" else pending)
	check(p,id+" 时光倒流 "+mode,ok,result)
	d.dispose()

## 海流操控的载具是使用条件，断水鳍锋的载具是必须由本效果移回手牌的对象。
func sea(p: int,id: String,mode: String) -> void:
	var q := 1-p
	var d := duel(p)
	var s := d.s
	var draw := id in ["M1-110","G2-175"]
	var carrier := unit(s,p,"M1-30")
	var target := unit(s,q,"M1-11")
	s.hand[p] = [c(id)]
	s.deck[p] = [c("M1-08"),c("M1-15")]
	if mode == "载具先回手":
		unit(s,q,"M1-30",0,DEF)
		s.hand[q] = [c("M1-110")]
	if mode == "战魂先回手": s.hand[q] = [c("M1-112")]
	d.advance()
	var fired := pick(d,"play",id,"炎狱督军")
	var answered := mode == "正常"
	if fired and d.actor == q:
		if mode == "战魂先回手": answered = pick(d,"play","M1-112","炎狱督军")
		if mode == "载具先回手": answered = pick(d,"play","M1-110","对方攻击区 1")
	var settled := drain(d)
	var back := c("M1-30") in s.hand[p]
	var enemy_back := c("M1-11") in s.hand[q]
	var drew := c("M1-08") in s.hand[p]
	var ok := fired and answered and settled and back == (not draw or mode == "载具先回手")
	ok = ok and (carrier in s.boards[p].face_up_units()) != back and (target in s.boards[q].face_up_units()) != enemy_back
	ok = ok and enemy_back == (draw or mode == "战魂先回手") and drew == (draw and mode != "战魂先回手")
	if not enemy_back: ok = ok and target.current_dp == (1 if mode == "正常" else 5)
	check(p,id+" "+mode+" 载具或战魂回手",ok,[fired,answered,settled,back,enemy_back,drew,target.current_dp])
	d.dispose()

func rain(p: int,id: String,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var q := 1-p
	var mover := unit(s,p,"M1-65")
	var target := unit(s,q,"M1-11")
	var second := unit(s,q,"M1-08",0,DEF)
	s.hand[p] = [c(id)]
	if mode == "占位":
		unit(s,p,"M1-65",1,DEF)
		unit(s,p,"M1-65",2,DEF)
		s.hand[p].append(c("M1-04"))
	if mode == "先回手": s.hand[q] = [c("M1-112")]
	if mode == "先破坏": s.hand[q] = [c("G2-249")]
	d.advance()
	var options := []
	for a: Dictionary in d.actions:
		if a.kind == "play" and a.get("id","") == id: options.append(a.text)
	var aimed := pick(d,"play",id,"神眷骑士 · 移动至防1")
	# 若异印仅提供无目标的通用入口，也走完该入口，记录伤害和实际移动结果。
	var fired := aimed or pick(d,"play",id)
	var answered := mode == "正常"
	if fired and mode == "占位" and d.actor == p:
		answered = pick(d,"play","M1-04","防守区 1")
	if fired and mode in ["先回手","先破坏"] and d.actor == q:
		answered = pick(d,"play",s.hand[q][0].id,"神眷骑士")
	var settled := drain(d)
	var moved := mover in s.boards[p].get_guard_units()
	var ok := aimed and fired and answered and settled and moved == (mode == "正常")
	if mode == "占位": ok = ok and mover in s.boards[p].get_attack_units() and locate(s,p,"M1-04") in s.boards[p].get_guard_units()
	if mode == "先回手": ok = ok and c("M1-65") in s.hand[p]
	if mode == "先破坏": ok = ok and c("M1-65") in s.graveyard[p]
	var amount := 2 if mode == "正常" else 0
	ok = ok and target.current_dp == 5-amount and second.current_dp == 4-amount
	check(p,id+" 暴雨箭 "+mode,ok,[aimed,fired,answered,settled,moved,target.current_dp,second.current_dp,options.slice(0,1)])
	d.dispose()

func sacrifice(p: int,id: String,mode: String) -> void:
	var q := 1-p
	var d := duel(p)
	var s := d.s
	var material := "M1-44" if id == "M2-90" else "M1-04"
	var actor := unit(s,p,material)
	s.player_hp[p] = 18
	s.hand[p] = [c(id)]
	if mode != "正常": s.hand[q] = [c("M1-112" if mode == "先回手" else "G2-249")]
	d.advance()
	var fired := pick(d,"play",id,c(material).card_name)
	if fired and id == "M2-90": fired = pick(d,"play",id,"对方")
	var stayed := actor in s.boards[p].face_up_units()
	var answered := mode == "正常"
	if fired and mode != "正常" and d.actor == q: answered = pick(d,"play",s.hand[q][0].id,c(material).card_name)
	var settled := drain(d)
	var ok := fired and answered and settled and (stayed or mode == "正常")
	ok = ok and c(material) in (s.hand[p] if mode == "先回手" else s.graveyard[p])
	var benefit := id == "M3-79" and mode == "正常"
	ok = ok and s.deck[p].size() == (7 if benefit else 10) and s.hand[p].count(c("M1-04")) == ((3 if benefit else 0)+(1 if material == "M1-04" and mode == "先回手" else 0))
	ok = ok and s.player_hp[p] == (23 if benefit else 18) and s.player_hp[q] == (27 if mode == "正常" and id == "M2-90" else 30)
	check(p,id+" 破坏己方战魂 "+mode,ok,[fired,answered,settled,s.player_hp[p],s.player_hp[q],s.deck[p].size()])
	d.dispose()

func blocked_rain(p: int,id: String) -> void:
	var d := duel(p)
	var s := d.s
	var units := []
	for side in 2:
		for zone: Enums.ZoneType in [ATK,DEF]:
			for slot in 3: units.append(unit(s,side,"M1-65",slot,zone))
	s.hand[p] = [c(id)]
	d.advance()
	var fired := pick(d,"play",id)
	var settled := drain(d)
	var harmed := units.filter(func(u: UnitInstance) -> bool: return u.current_dp < 3).size()
	check(p,id+" 双方满场，无可移动战魂不得造成伤害",settled and harmed == 0,[fired,settled,harmed])
	d.dispose()

func recover(p: int,id: String,valid: bool) -> void:
	var d := duel(p)
	var s := d.s
	var material: String = {"M2-52":"M2-93","G2-117":"M2-93","G1-01":"G2-168","S7-23":"G2-168","G1-82":"M3-40"}[id] if valid else "M1-65"
	s.hand[p] = [c(id)]
	s.graveyard[p] = [c(material)]
	s.deck[p] = [c("M1-08"),c("M1-15")]
	d.advance()
	var fired := pick(d,"play",id,"攻击区 1")
	var settled := drain(d,[c(material).card_name])
	var ok := fired and settled and locate(s,p,id) != null
	if valid:
		ok = ok and s.hand[p] == [c(material),c("M1-08")] and s.graveyard[p].is_empty()
	else:
		ok = ok and s.hand[p].is_empty() and s.graveyard[p] == [c(material)]
	check(p,id+" 墓地回手再抽一 "+material,ok,[fired,settled,c(material) in s.hand[p],c("M1-08") in s.hand[p]])
	d.dispose()

func borrow(p: int,valid: bool) -> void:
	var d := duel(p)
	var s := d.s
	var material := "P3-S14" if valid else "M1-65"
	s.graveyard[p] = [c(material)]
	s.graveyard[1-p] = [c("M1-03")]
	s.hand[p] = [c("P3-S44")]
	d.advance()
	var fired := pick(d,"play","P3-S44")
	var settled := drain(d,["攻击区"])
	var paid := c(material) in s.removed[p]
	var borrowed := locate(s,p,"M1-03")
	var taken := borrowed != null and borrowed.true_owner() == 1-p and c("M1-03") not in s.graveyard[1-p]
	var ok := settled and paid == valid and taken == valid and locate(s,p,material) == null
	if valid: ok = ok and fired
	if not valid: ok = ok and c(material) in s.graveyard[p] and c("M1-03") in s.graveyard[1-p]
	check(p,"P3-S44 借尸还魂 "+material,ok,[fired,settled,paid,taken,locate(s,p,material) != null])
	d.dispose()

func twister(p: int,id: String,mode: String) -> void:
	var q := 1-p
	var d := duel(p)
	var s := d.s
	var magic := c("M4-69")
	assert(s.boards[p].place_magic(magic,0))
	var target := unit(s,q,"M1-65" if mode == "致死" else "M1-11")
	s.hand[p] = [c(id)]
	if mode == "先破坏魔法": s.hand[q] = [c("G2-249")]
	if mode == "战魂先回手": s.hand[q] = [c("M1-112")]
	d.advance()
	var picked := pick(d,"play",id,magic.card_name)
	var fired := picked and pick(d,"play",id,target.card_data.card_name)
	var answered := true
	if mode == "先破坏魔法": answered = d.actor == q and pick(d,"play","G2-249",magic.card_name)
	if mode == "战魂先回手": answered = d.actor == q and pick(d,"play","M1-112",target.card_data.card_name)
	var settled := drain(d)
	var ok := fired and answered and settled and magic not in s.boards[p].magic_slots
	ok = ok and magic in (s.graveyard[p] if mode == "先破坏魔法" else s.hand[p])
	match mode:
		"致死": ok = ok and target.card_data in s.removed[q] and target.card_data not in s.graveyard[q]
		"战魂先回手": ok = ok and target.card_data in s.hand[q]
		_: ok = ok and target.current_dp == (2 if mode == "命中" else 5) and target in s.boards[q].face_up_units()
	check(p,id+" 暴怒龙卷 "+mode,ok,[picked,fired,answered,settled,magic in s.hand[p],target.current_dp,target.card_data in s.removed[q]])
	d.dispose()

func abyss(p: int,id: String,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var target := unit(s,1-p,"M1-11")
	s.hand[p] = [c(id),c("M1-65")]
	if mode != "无黑潮": s.hand[p].append(c("M1-23"))
	s.deck[p] = [c("M1-08"),c("M1-15")]
	d.advance()
	var fired := pick(d,"play",id,target.card_data.card_name)
	var spent := mode == "先用掉" and d.actor == p and pick(d,"play","M1-23","攻击区 1")
	var settled := drain(d,["鱼雷虎鲨"])
	var done := mode == "正常"
	var ok := settled and c("M1-65") in s.hand[p] and (c("M1-23") in s.graveyard[p]) == done
	ok = ok and (target.card_data in s.removed[1-p]) == done and (target in s.boards[1-p].face_up_units()) != done
	ok = ok and (c("M1-08") in s.hand[p]) == done and s.deck[p].size() == (1 if done else 2)
	if mode != "无黑潮": ok = ok and fired
	if mode == "先用掉": ok = ok and spent and locate(s,p,"M1-23") != null
	check(p,id+" 深渊 "+mode,ok,[fired,spent,settled,c("M1-23") in s.graveyard[p],target.card_data in s.removed[1-p],c("M1-08") in s.hand[p]])
	d.dispose()
