extends "res://tools/audit_then_follow.gd"

## 破坏后放置、起动后响应与破坏保护。p 为被测卡的控制者。
func run() -> void:
	CardDatabase.initialize()
	seed(82615)
	for p in 2:
		for id: String in ["M3-106","G2-235"]:
			for mode: String in ["刚好三费","刚好四费","五费防守","六费","缺暗","少一费","错特征","无对象","战区满","唯一重复","免疫","魔抗","古岩","先回手","先破坏","先占位","战骸先回底","取消","两个费用","同名两版","同名反序"]:
				curse_case(p,id,mode)
			for ally: String in RESCUE:
				for choice: String in ["保护","放弃"]:
					curse_case(p,id,ally+choice,ally)
		for id: String in ["M3-20","G2-44"]:
			for mode: String in ["战魂","自己","我方玩家","对方玩家","无魔法","只有对方魔法","取消","两张魔法","第二次起动","先破坏魔法","先破坏另一张","伤害对象先回手","奇伦先回手","奇伦先被破坏","结界","结界先破坏","宿主先回手","不能反制战魂"]:
				chiron_case(p,id,mode)
		for id: String in ["M4-59","S6-08","S12-C09","P2-24"]:
			for mode: String in ["敌方回手","己方回手","敌方破坏","己方破坏"]:
				spell_immunity(p,id,mode)
		for mode: String in ["双方都有","仅己方","仅对方","放弃","空移出区"]:
			king_case(p,mode)
		for id: String in ["M2-50","G2-119"]:
			for mode: String in ["三费战魂","两费战魂","四费战魂","三费载具","三费魔法","七费魔法","手牌结界","额外结界","额外舍弃","双方额外","无神键","错特征","放弃","只剩一光","缺光"]:
				messenger_case(p,id,mode)
		for id: String in ["M1-127","G2-202","GG2014-07","GG2014-07v2"]:
			for stone: bool in [false,true]:
				for mode: String in ["正常","旧规则","无额外石","同名两张","不反制","少一光","总费不足","来源先离场","另一张先离场"]:
					deny_case(p,id,stone,mode)
	print("THEN INTERRUPT ",checked," 差异 ",failed)
	quit(2 if checked != 490 else (1 if failed else 0))

## 被破坏的战魂、在场的保护者、可从手牌放置的战魂。
const RESCUE := {
	"韩梅梅":["P2-29","SP-143",""],"白马义从":["P1-01","P3-S17",""],
	"孙策":["P1-01","","M12-03"],"唐三藏":["P3-X33","","P2-15"],"哑忍天使":["M12-25","","M1-69"]
}

func labels_for(d: Duel,kind: String,id: String) -> Array:
	var labels := []
	for a: Dictionary in d.view(d.actor).actions:
		if a.kind == kind and a.get("id","") == id: labels.append(a.text)
	return labels

func curse_case(p: int,id: String,mode: String,ally: String = "") -> void:
	var q := 1-p
	var d := duel(p)
	var s := d.s
	var bone: String = {"刚好四费":"M3-71","五费防守":"M3-72","六费":"M4-59","唯一重复":"M3-72","两个费用":"M3-71","魔抗":"M4-59"}.get(mode,"M3-70")
	var x: int = {"M3-70":1,"M3-71":2,"M3-72":3,"M4-59":4}[bone]
	s.hand[p] = [c(id)]
	s.graveyard[p] = [c("M1-65") if mode == "错特征" else c(bone)]
	if mode == "两个费用": s.graveyard[p].push_front(c("M3-70"))
	if mode == "同名两版": s.graveyard[p].append(c("G2-162"))
	if mode == "同名反序": s.graveyard[p].push_front(c("G2-162"))
	if mode == "战区满": pack_board(s,p)
	if mode == "唯一重复": unit(s,p,bone,2)
	var target: String = {"免疫":"M4-59","魔抗":"P3-X23","古岩":"M12-27"}.get(mode,"P2-24")
	var helper := ""
	if ally != "":
		target = RESCUE[ally][0]
		helper = RESCUE[ally][2]
		if helper != "": s.hand[q] = [c(helper)]
		if RESCUE[ally][1] != "": unit(s,q,RESCUE[ally][1],1)
	if mode != "无对象": unit(s,q,target)
	if mode in ["刚好三费","刚好四费","五费防守","六费","缺暗","少一费"]:
		var stones := ["MS-DARK","MS-WATER" if mode == "缺暗" else "MS-DARK"]
		for i in x: stones.append("MS-WIND")
		if mode == "少一费": stones.pop_back()
		mana(s,p,stones)
	if mode == "先回手": s.hand[q] = [c("M1-112")]
	if mode == "先破坏": s.hand[q] = [c("G2-249")]
	if mode == "先占位": s.hand[p].append(c("P1-41"))
	if mode == "战骸先回底":
		s.hand[p].append(c("GT-156"))
		s.graveyard[p].append_array([c("M1-65"),c("M1-03"),c("M1-08")])
	var old := s.graveyard[p].duplicate()
	d.advance()
	var blocked := mode in ["缺暗","少一费","错特征","无对象","战区满","唯一重复","免疫","魔抗"]
	var first := pick(d,"play",id,c(target).card_name)
	var dest := "防守区2" if mode == "五费防守" else "攻击区1"
	var choices := labels_for(d,"play",id) if first else []
	var cancelled := mode == "取消"
	var parts := ["X=%d"%x,c(bone).card_name,dest]
	if mode.begins_with("同名") and has_label(choices,bone): parts.append(bone)
	var ready := first and (pick(d,"cancel") if cancelled else select_action(d,"play",id,parts,[]))
	if mode == "先回手": ready = ready and answer_wind(d,q,target)
	if mode == "先破坏": ready = ready and d.actor == q and pick(d,"play","G2-249",c(target).card_name)
	if mode == "先占位": ready = ready and d.actor == p and pick(d,"play","P1-41","攻击区 1")
	if mode == "战骸先回底": ready = ready and d.actor == p and pick(d,"play","GT-156","选定4张")
	var menu := []
	var words := ["无效此次破坏","第1张"]
	if helper != "": words.push_front(c(helper).card_name)
	if mode.ends_with("放弃"): words = ["不发动"]
	var settled := finish_steps(d,words,menu)
	var saved := mode.ends_with("保护") or mode == "古岩"
	var dead := not blocked and not cancelled and not saved and mode != "先回手"
	var revived := dead and mode not in ["先破坏","先占位","战骸先回底"]
	var actual := locate(s,p,bone)
	var ok: bool = settled and ((not first) if blocked else ready)
	ok = ok and (c(target) in s.graveyard[q]) == dead and (c(target) in s.hand[q]) == (mode == "先回手")
	ok = ok and (locate(s,q,target) != null) == (not dead and mode not in ["先回手","无对象"])
	if blocked or cancelled:
		ok = ok and c(id) in s.hand[p] and s.graveyard[p] == old
	else:
		ok = ok and c(id) in s.graveyard[p] and (actual != null) == revived
		ok = ok and (c(bone) in s.graveyard[p]) == (not revived and mode != "战骸先回底")
		if revived and actual:
			ok = ok and actual.current_zone == (DEF if mode == "五费防守" else ATK) and actual.slot_index == (1 if mode == "五费防守" else 0)
	if ally != "": ok = ok and has_label(menu,"不发动")
	if helper != "": ok = ok and (locate(s,q,helper) != null) == saved and (c(helper) in s.hand[q]) != saved
	if ally == "白马义从": ok = ok and (c("P3-S17") in s.removed[q]) == saved
	if ally == "韩梅梅": ok = ok and has_label(menu,"无效此次破坏") and s.hand[q].size() == int(saved)
	if mode == "先占位": ok = ok and locate(s,p,"P1-41") != null
	if mode == "战骸先回底": ok = ok and c(bone) in s.deck[p] and s.deck[p].size() == 14
	# 当前选择页为「战骸 × 空战位」。两种印号应各有六个战位选项，交换墓地顺序复查。
	if mode in ["两个费用","同名两版","同名反序"]:
		ok = ok and choices.size() == 12
		if mode == "两个费用": ok = ok and c("M3-70") in s.graveyard[p]
		else: ok = ok and c("G2-162") in s.graveyard[p]
	check(p,id+" "+mode,ok,[first,ready,settled,choices.size(),names(s.graveyard[q]),names(s.removed[q]),names(s.graveyard[p]),names(s.boards[p].face_up_units()),menu.slice(0,2)])
	d.dispose()

func chiron_case(p: int,id: String,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var q := 1-p
	var source := unit(s,p,id)
	var victim := unit(s,q,"P2-24")
	var v := victim.current_dp
	var own := source.current_dp
	var shield := mode in ["结界","结界先破坏","宿主先回手"]
	var empty := mode in ["无魔法","只有对方魔法"]
	var extra := mode in ["两张魔法","第二次起动","先破坏另一张"]
	var magic := "M2-93" if shield else "M1-127"
	if shield:
		unit(s,p,"M1-65",1)
		s.hand[p] = [c(magic)]
		s.player_hp[p] = 20
	elif not empty: assert(s.boards[p].place_magic(c(magic),0))
	if extra: assert(s.boards[p].place_magic(c("M2-92"),1))
	if mode == "只有对方魔法": assert(s.boards[q].place_magic(c(magic),0))
	var response: String = {"先破坏魔法":magic,"结界先破坏":magic,"先破坏另一张":"M2-92","奇伦先被破坏":id,
		"伤害对象先回手":"P2-24","奇伦先回手":id,"宿主先回手":"M1-65"}.get(mode,"")
	var counter := "M1-112" if mode.ends_with("回手") else "G2-249"
	if response != "": s.hand[q] = [c(counter)]
	if mode == "不能反制战魂": s.hand[q] = [c("M3-97"),c("M1-04")]
	d.advance()
	var prepared := not shield or (pick(d,"play",magic,"神眷骑士") and drain(d) and locate(s,p,"M1-65").attached_enchantments.size() == 1)
	var first := pick(d,"skill",id,c(magic).card_name)
	var target := mode if mode.ends_with("玩家") else ("奇伦" if mode == "自己" else "蟹将")
	var ready := first and (pick(d,"cancel") if mode == "取消" else pick(d,"skill",id,target))
	if response != "":
		ready = ready and d.actor == q and s.effect_chain.items.size() == 1 and pick(d,"play",counter,c(response).card_name)
	if mode == "不能反制战魂":
		ready = ready and d.actor == q and s.effect_chain.items.size() == 1 and labels_for(d,"play","M3-97").is_empty()
	var settled := drain(d)
	var spent := not empty and mode != "取消"
	var hit := spent and mode not in ["先破坏魔法","结界先破坏","宿主先回手","伤害对象先回手"]
	var ok: bool = prepared and settled and ((not first) if empty else ready)
	ok = ok and s.graveyard[p].count(c(magic)) == int(spent and mode != "宿主先回手")
	ok = ok and s.player_hp[q] == (27 if mode == "对方玩家" else 30)
	ok = ok and s.player_hp[p] == (20 if mode == "宿主先回手" else (23 if shield else (27 if mode == "我方玩家" else 30)))
	ok = ok and victim.current_dp == v-(3 if hit and target == "蟹将" else 0)
	if mode == "伤害对象先回手": ok = ok and c("P2-24") in s.hand[q]
	if mode == "奇伦先回手": ok = ok and c(id) in s.hand[p]
	if mode == "奇伦先被破坏": ok = ok and c(id) in s.graveyard[p]
	# 802.4 结界跟随宿主回手，不会触发神键—盾的送墓治疗。
	if mode == "宿主先回手": ok = ok and c("M1-65") in s.hand[p] and c(magic) in s.hand[p]
	if mode == "自己": ok = ok and source.current_dp == own-3
	if mode == "取消": ok = ok and not labels_for(d,"skill",id).is_empty()
	if mode == "第二次起动": ok = ok and not pick(d,"skill",id)
	if extra: ok = ok and (c("M2-92") in s.graveyard[p]) == (mode == "先破坏另一张")
	check(p,id+" "+mode,ok,[prepared,first,ready,settled,v,victim.current_dp,s.player_hp[p],s.player_hp[q],names(s.graveyard[p]),names(s.hand[p])])
	d.dispose()

## 同一张战魂分别被己方和对方的单体魔法选择。
func spell_immunity(p: int,id: String,mode: String) -> void:
	var q := 1-p if mode.begins_with("敌方") else p
	var d := duel(p)
	var s := d.s
	var target := unit(s,q,id)
	var bounce := mode.ends_with("回手")
	var spell := "M1-112" if bounce else "G2-249"
	s.hand[p] = [c(spell)]
	d.advance()
	var fired := pick(d,"play",spell,c(id).card_name)
	var settled := drain(d)
	var allowed := id == "P2-24" or (id == "S12-C09" and q == p)
	var ok: bool = settled and fired == allowed and (locate(s,q,id) == target) != allowed
	ok = ok and (c(id) in s.hand[q]) == (allowed and bounce) and (c(id) in s.graveyard[q]) == (allowed and not bounce)
	check(p,id+" "+mode,ok,[fired,settled,names(s.graveyard[q]),names(s.hand[q])])
	d.dispose()

func king_case(p: int,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var id := "M4-59"
	var apply := mode != "放弃"
	s.hand[p] = [c(id)]
	s.graveyard[p] = [c("M1-65")]
	s.graveyard[1-p] = [c("P2-24")]
	if mode not in ["仅对方","空移出区"]: s.removed[p] = [c("P2-05"),c("P2-76")]
	if mode not in ["仅己方","空移出区"]: s.removed[1-p] = [c("M1-03"),c("M1-04")]
	var old := s.removed.duplicate(true)
	var grave := s.graveyard.duplicate(true)
	d.advance()
	var fired := pick(d,"play",id,"攻击区 1")
	var menu := []
	var settled := finish_steps(d,["进场"] if apply else ["不发动","放弃"],menu)
	var ok: bool = fired and settled and locate(s,p,id) != null
	if not apply: ok = ok and (has_label(menu,"不发动") or has_label(menu,"放弃"))
	for side in 2:
		var expected: Array = grave[side].duplicate()
		if apply: expected.append_array(old[side])
		ok = ok and expected.size() == s.graveyard[side].size() and expected.all(func(card: CardData) -> bool: return card in s.graveyard[side])
		ok = ok and s.removed[side] == ([] if apply else old[side])
	check(p,id+" "+mode,ok,[fired,settled,names(s.graveyard[p]),names(s.graveyard[1-p]),names(s.removed[p]),names(s.removed[1-p]),menu.slice(0,3)])
	d.dispose()

## 分开检查被反制牌的使用区域和神眷遣使舍弃神键的区域。924.3 只改变来自额外的回底去向。
func messenger_case(p: int,id: String,mode: String) -> void:
	var q := 1-p
	var d := duel(q)
	var s := d.s
	var from_extra := mode in ["额外结界","双方额外"]
	var pay_extra := mode in ["额外舍弃","双方额外"]
	var subject: String = {"两费战魂":"M1-65","四费战魂":"M1-41","三费载具":"M1-23","三费魔法":"M1-112","七费魔法":"G2-249",
		"手牌结界":"M2-95","额外结界":"M2-95","双方额外":"M2-95"}.get(mode,"M1-04")
	var key := "M2-93"
	var aim := "攻击区 1"
	var host: UnitInstance
	if subject == "M2-95":
		host = unit(s,q,"M1-65")
		aim = "神眷骑士"
	if subject in ["M1-112","G2-249"]:
		host = unit(s,q,"P2-24")
		aim = "蟹将"
	if from_extra: s.extra_deck[q] = [c("SP-154"),c(subject)]
	else: s.hand[q] = [c(subject)]
	s.deck[q] = [c("P2-05"),c("P2-76")]
	s.hand[p] = [c(id)]
	if pay_extra: s.extra_deck[p] = [c("SP-154"),c(key)]
	elif mode == "错特征": s.hand[p].append(c("M1-127"))
	elif mode != "无神键": s.hand[p].append(c(key))
	if mode in ["只剩一光","缺光"]: mana(s,p,["MS-LIGHT" if mode == "只剩一光" else "MS-WATER"])
	d.advance()
	var fired := pick(d,"skill" if from_extra else "play",subject,aim)
	var reply := fired and d.actor == p and s.effect_chain.items.size() == 1 and pick(d,"play",id,"攻击区 1")
	var menu := []
	var settled := finish_steps(d,["不发动"] if mode == "放弃" else ["无效并","舍弃"],menu)
	var optional := mode not in ["四费战魂","三费载具","七费魔法","无神键","错特征","缺光"]
	var negated := optional and mode != "放弃"
	var removed := negated and (from_extra or id == "G2-119")
	var ok: bool = fired and settled and reply == (mode != "缺光") and (locate(s,p,id) != null) == reply
	ok = ok and has_label(menu,"无效并") == optional and (c(key) in s.graveyard[p]) == negated
	ok = ok and (c(subject) in s.removed[q]) == removed and s.deck[q] == ([c("P2-05"),c("P2-76"),c(subject)] if negated and not removed else [c("P2-05"),c("P2-76")])
	if mode == "放弃": ok = ok and c(key) in s.hand[p]
	if not optional and mode not in ["错特征","无神键"]: ok = ok and c(key) in s.hand[p]
	if mode == "错特征": ok = ok and c("M1-127") in s.hand[p]
	if pay_extra: ok = ok and c(key) not in s.extra_deck[p]
	if subject == "M2-95": ok = ok and host.attached_enchantments.is_empty()
	elif subject in ["M1-112","G2-249"]: ok = ok and (locate(s,q,"P2-24") == host) == negated
	else: ok = ok and (locate(s,q,subject) != null) != negated
	check(p,id+" "+mode,ok,[fired,reply,settled,names(s.graveyard[p]),names(s.deck[q]),names(s.removed[q]),names(s.boards[q].face_up_units()),menu.slice(0,3)])
	d.dispose()

## 同名焕发并列时追踪起动的实体。手牌充能受封锁，按裁定新规则的额外下石不受影响。
func deny_case(p: int,id: String,stone: bool,mode: String) -> void:
	var q := 1-p
	var d := duel(q)
	var s := d.s
	var two := mode in ["同名两张","另一张先离场"]
	var unit_id := "M1-04"
	var extra_stone := "MS-DARK"
	var carries := mode not in ["旧规则","无额外石"]
	if mode == "旧规则": s.rules = DuelRules.new(DuelRules.CLASSIC)
	if carries: s.extra_deck[q] = [c(extra_stone)]
	var denial := "M3-97"
	var gone := mode == "来源先离场"
	var other := mode == "另一张先离场"
	var other_spell := "M2-89" if stone else "G2-249"
	var expected := mode not in ["不反制","少一光","总费不足"]
	if stone:
		var stones := [id,"MS-EARTH","MS-EARTH","MS-FIRE","MS-WATER","MS-WIND"]
		if two: stones.insert(1,id)
		mana(s,q,stones)
	else:
		assert(s.boards[q].place_magic(c(id),0))
		if two: assert(s.boards[q].place_magic(c(id),1))
	s.deck[q] = [c("P2-05"),c("P2-76")]
	s.hand[q] = [c(unit_id)]
	if gone or other:
		s.hand[q].append(c(other_spell))
		if stone: s.graveyard[q] = [c("M2-40")]
	s.hand[p] = [c(denial)]
	if mode == "少一光": mana(s,p,["MS-LIGHT","MS-WATER","MS-FIRE"])
	if mode == "总费不足": mana(s,p,["MS-LIGHT","MS-LIGHT"])
	d.advance()
	var fired := pick(d,"skill",id,"破坏此石" if stone else "破坏焕发")
	var blocked := fired and d.actor == p and mode != "不反制" and pick(d,"play",denial,"焕发")
	var ready := fired and blocked == expected
	if gone or other:
		ready = ready and d.actor == q and s.effect_chain.items.size() == 2
		if stone:
			ready = ready and pick(d,"play",other_spell,"破坏法力石2" if other else "破坏法力石1") and pick(d,"play",other_spell,"蹬天 · 攻击区3")
		else:
			ready = ready and pick(d,"play",other_spell,"魔法区2" if other else "魔法区1")
	var menu := []
	var settled := finish_steps(d,["放进法力区"],menu)
	var can_play := not labels_for(d,"play",unit_id).is_empty()
	var can_charge := not labels_for(d,"charge",unit_id).is_empty()
	var on_field: int = s.stones[q].count(c(id)) if stone else s.boards[q].magic_slots.count(c(id))
	var ok: bool = ready and settled and d.actor == q and can_play != expected
	ok = ok and on_field == int(two and not other) and (c(denial) in s.graveyard[p]) == expected
	ok = ok and s.graveyard[q].count(c(id)) == int(gone or other or not expected)
	ok = ok and (c("P2-05") in s.stones[q]) != expected
	if expected: ok = ok and s.deck[q] == ([c("P2-05"),c("P2-76")] if gone else [c(id),c("P2-05"),c("P2-76")])
	else: ok = ok and s.deck[q] == [c("P2-76")]
	if stone and (gone or other): ok = ok and locate(s,q,"M2-40") != null
	var actual := false
	var extra_ok := false
	var previous: int = s.stones[q].count(c(extra_stone))
	if expected:
		if can_charge: actual = pick(d,"charge",unit_id)
		extra_ok = pick(d,"charge",extra_stone) and drain(d)
		ok = ok and not actual and c(unit_id) in s.hand[q] and c(unit_id) not in s.stones[q]
		ok = ok and extra_ok == carries and s.stones[q].count(c(extra_stone)) == previous+int(carries)
		ok = ok and c(extra_stone) not in s.extra_deck[q]
	else:
		ok = ok and can_charge and pick(d,"play",unit_id,"攻击区 1") and drain(d) and locate(s,q,unit_id) != null
	var tag := id+("灵石" if stone else "魔法")+mode
	check(p,denial+" "+tag,ok,[fired,blocked,ready,settled,can_play,actual,extra_ok,on_field,names(s.deck[q]),names(s.graveyard[q]),menu.slice(0,1)])
	if mode in ["正常","旧规则","无额外石"]:
		# 入口可见性与裁判实际执行分开统计。错误菜单应消失，即使点击会被拒绝。
		check(p,denial+" "+tag+"充能菜单",ready and settled and not can_charge,["显示手牌充能",can_charge,"可执行",actual,"额外下石",extra_ok])
	d.dispose()
