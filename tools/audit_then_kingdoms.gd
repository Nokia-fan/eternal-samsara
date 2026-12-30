extends "res://tools/audit_then_movement.gd"

var flood_cases := 0
var flood_placement_passes := 0

## 三国实卡。逐步使用联机裁判返回的命令。正反例比较实际去向、抽牌和失效状态。
func run() -> void:
	CardDatabase.initialize()
	seed(82605)
	for p in 2:
		for id: String in ["P1-06","P3-S04"]:
			for stone in [false,true]:
				for mode: String in ["正常","不合格","满场","放弃"]:
					entry(p,id,stone,mode)
				if id == "P3-S04": entry(p,id,stone,"盖放")
		for id: String in ["P3-S02","P3-S43","P3-S36"]:
			for mode: String in ["正常","无候选","不合格","满场","先用掉"]:
				from_hand(p,id,mode)
		for mode: String in ["关羽","关羽不抽","非三国和虎豹骑","七费和关羽","仅七费","场上关羽无合法手牌","场上关羽放虎豹骑","先用掉关羽"]:
			from_hand(p,"P3-S36",mode)
		choose_material(p)
		from_hand(p,"P3-S43","属性不足")
		for id: String in ["P3-S05","P1-26"]:
			for mode: String in ["正常","不合格","空墓"]:
				recover_then_draw(p,id,mode)
	print("水淹七军 前段放置符合预期 ",flood_placement_passes,"/",flood_cases)
	print("THEN KINGDOMS ",checked," 差异 ",failed)
	quit(2 if checked != 98 or flood_cases != 26 else (1 if failed else 0))

func fill(s: GameState,p: int,leave_first: bool = false) -> void:
	for zone: Enums.ZoneType in [ATK,DEF]:
		for i in 3:
			if leave_first and zone == ATK and i == 0: continue
			if s.boards[p].is_slot_empty(zone,i): unit(s,p,"M1-65",i,zone)

func offers(d: Duel) -> Array:
	var out := []
	for a: Dictionary in d.actions:
		if a.kind == "choose": out.append(a.text)
	return out

func entry(p: int,id: String,stone: bool,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var other := id == "P3-S04"
	var valid := "P3-S14" if other else "P1-01"
	var material := ("P1-01" if other else "P3-S14") if mode == "不合格" else valid
	if mode == "满场": fill(s,p,not stone)
	s.hand[p] = [c(id),c(material)]
	s.deck[p] = [c("M1-08"),c("M1-15")]
	d.advance()
	var fired := pick(d,"charge" if stone else "play",id,"" if stone else "攻击区 1")
	var menu := []
	var selected := false
	var settled := true
	var active := mode in ["正常","盖放"]
	var label := "盖放" if mode == "盖放" else "放置"
	for i in 15:
		if finished(d): break
		var opts := offers(d)
		if not opts.is_empty() and not selected:
			menu = opts.slice(0,2)
			if mode == "放弃":
				selected = pick(d,"choose","","不发动") or pick(d,"choose","","放弃")
			elif active:
				selected = pick(d,"choose","",label+c(material).card_name)
			if selected: continue
		if not proceed(d,[]): settled = false; break
	var placed: UnitInstance
	for u: UnitInstance in s.boards[p].get_attack_units()+s.boards[p].get_guard_units():
		if u.card_data == c(material): placed = u
	var arrived := c(id) in s.stones[p] if stone else locate(s,p,id) != null
	var ok: bool = fired and arrived and settled and finished(d) and (placed != null) == active
	if active or mode == "放弃": ok = ok and selected
	if placed: ok = ok and placed.face_down == (mode == "盖放")
	ok = ok and s.hand[p] == ([c("M1-08")] if active else [c(material)]) and s.deck[p].size() == (1 if active else 2)
	check(p,id+(" 灵石 " if stone else " 战魂 ")+mode,ok,[fired,arrived,selected,placed != null,c("M1-08") in s.hand[p],menu])
	d.dispose()

func from_hand(p: int,id: String,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var flood := id == "P3-S36"
	var pang := id == "P3-S02"
	var target := unit(s,1-p,"M1-03")
	var guard := unit(s,1-p,"M1-08",0,DEF)
	if pang: unit(s,p,id)
	else: s.hand[p].append(c(id))
	var material := "P1-23" if id == "P3-S43" else "P1-15"
	if mode == "不合格": material = "P1-15" if id == "P3-S43" else "M1-04"
	if mode == "先用掉" and id == "P3-S43": material = "P3-S26"
	if mode in ["关羽","关羽不抽","七费和关羽","先用掉关羽"]: material = "P1-39"
	if mode == "仅七费": material = "P1-02"
	if mode == "场上关羽无合法手牌": material = "M1-04"
	var prior: UnitInstance
	if mode in ["场上关羽无合法手牌","场上关羽放虎豹骑"]: prior = unit(s,p,"P1-39")
	# 不合法的牌排在合法牌前，防止自动选第一张掩盖条件缺失。
	var excluded := ""
	if mode == "非三国和虎豹骑": excluded = "M1-04"
	if mode == "七费和关羽": excluded = "P1-02"
	if not excluded.is_empty(): s.hand[p].append(c(excluded))
	if mode == "属性不足":
		s.stones[p] = [c("MS-EARTH"),c("MS-EARTH"),c("MS-FIRE"),c("MS-WATER")]
		s.mana_zone[p] = [Enums.Element.EARTH,Enums.Element.EARTH,Enums.Element.FIRE,Enums.Element.WATER]
	if mode == "满场": fill(s,p)
	if mode != "无候选": s.hand[p].append(c(material))
	s.deck[p] = [c("M1-08"),c("M1-15"),c("M1-07")]
	d.advance()
	var fired := pick(d,"skill" if pang else "play",id)
	var interrupt := mode in ["先用掉","先用掉关羽"]
	var spent := interrupt and fired and s.effect_chain.is_open and not s.effect_chain.items.is_empty() and d.actor == p and pick(d,"play",material,"攻击区 2")
	var menu := []
	var declined := false
	for i in 24:
		if finished(d): break
		var opts := offers(d)
		if not opts.is_empty(): menu.append(opts.slice(0,2))
		if mode == "关羽不抽" and locate(s,p,material) != null and not declined:
			for word: String in ["不抽","不发动","放弃","跳过","取消"]:
				if pick(d,"choose","",word):
					declined = true
					break
			if declined: continue
		if not proceed(d,[c(material).card_name,"抽二","抽2","攻击区"]): break
	var settled := finished(d)
	var active := mode in ["正常","关羽","关羽不抽","非三国和虎豹骑","七费和关羽","场上关羽放虎豹骑"]
	var placed := locate(s,p,material) != null
	# 前段只核对本次效果的放置。先前在场与响应中自行打出的关羽都不算。
	var placement_ok := settled and placed == (active or interrupt)
	if active or interrupt: placement_ok = placement_ok and fired
	if interrupt: placement_ok = placement_ok and spent and s.boards[p].attack_slots[1] == locate(s,p,material)
	if prior: placement_ok = placement_ok and locate(s,p,"P1-39") == prior
	if not excluded.is_empty():
		placement_ok = placement_ok and c(excluded) in s.hand[p] and locate(s,p,excluded) == null
	placement_ok = placement_ok and (c(material) in s.hand[p]) == (not active and not interrupt and mode != "无候选")
	if flood:
		flood_cases += 1
		if placement_ok: flood_placement_passes += 1
		else: print("放置差异 P",p," ",mode)
	var draws := 2 if mode in ["关羽","七费和关羽"] else (1 if active and not flood else 0)
	var ok := placement_ok and s.deck[p].size() == 3-draws
	if mode == "关羽不抽": ok = ok and declined
	ok = ok and (c("M1-08") in s.hand[p]) == (draws > 0) and (c("M1-15") in s.hand[p]) == (draws == 2)
	if flood:
		ok = ok and target.effects_suppressed_this_turn == active and guard.effects_suppressed_this_turn == active
	check(p,id+" "+mode+" "+material,ok,[fired,spent,settled,placed,3-s.deck[p].size(),target.effects_suppressed_this_turn,guard.effects_suppressed_this_turn,menu])
	d.dispose()

## 两张均合法，要求主动选第二张，再明确选防守区，不能由座位决定。
func choose_material(p: int) -> void:
	var d := duel(p)
	var s := d.s
	s.hand[p] = [c("P3-S43"),c("P1-23"),c("P3-S26")]
	s.deck[p] = [c("M1-08"),c("M1-15")]
	d.advance()
	var fired := pick(d,"play","P3-S43")
	var menu := []
	for i in 24:
		if finished(d): break
		var opts := offers(d)
		if not opts.is_empty(): menu.append(opts.slice(0,2))
		if not proceed(d,["防守区","张宝"]): break
	var chosen := locate(s,p,"P3-S26")
	var other := locate(s,p,"P1-23")
	var ok := fired and finished(d) and chosen != null and chosen.current_zone == DEF and other == null
	ok = ok and s.hand[p] == [c("P1-23"),c("M1-08")] and s.deck[p] == [c("M1-15")]
	check(p,"P3-S43 两张可选 选张宝进防守区",ok,[fired,finished(d),chosen != null,other != null,menu])
	d.dispose()

func recover_then_draw(p: int,id: String,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var flip := id == "P3-S05"
	var material := "P3-S37" if flip else "P1-32"
	if mode == "不合格": material = "M1-98" if flip else "M1-30"
	if mode != "空墓": s.graveyard[p] = [c(material)]
	s.deck[p] = [c("M1-08"),c("M1-15")]
	if flip:
		var hidden_unit := unit(s,p,id)
		hidden_unit.face_down = true
		hidden_unit.entered_turn = s.current_turn - 2
	else: s.add_stone(p,c(id))
	d.advance()
	var fired := pick(d,"skill",id,"翻开" if flip else "")
	var settled := drain(d,[c(material).card_name])
	var valid := mode == "正常"
	var ok: bool = settled and (c("M1-08") in s.hand[p]) == valid
	if flip: ok = ok and fired and locate(s,p,id) != null
	if valid:
		ok = ok and fired and s.graveyard[p].is_empty() and (c(material) in s.hand[p] if flip else s.deck[p].back() == c(material))
	else:
		ok = ok and s.deck[p].size() == 2 and (c(material) in s.graveyard[p]) == (mode != "空墓")
	check(p,id+" "+mode+" 移动后抽牌",ok,[fired,settled,c(material) in s.graveyard[p],c("M1-08") in s.hand[p],s.deck[p].back().id])
	d.dispose()
