extends "res://tools/audit_then_journey.gd"

## P3-X 剩余九张。p 始终是被测卡的控制者，敌方发动时由另一席先行动。
func run() -> void:
	CardDatabase.initialize()
	seed(82610)
	for p in 2:
		for id: String in ["P3-X23","P3-X33"]:
			for mode: String in ["战斗","效果","睡美人","自然伤害","放弃","无手牌","特征不符","少费","回手"]:
				salvation(p,id,mode)
		for mode: String in ["西游战魂","同回合两次","禁止无效"]:
			salvation(p,"P3-X23",mode)
		for mode: String in ["战区满","仅一位","同名唯一"]:
			salvation(p,"P3-X33",mode)
		for mode: String in ["战斗","效果","自然伤害","恰好三费","放弃","非妖魔","少火","总费不足","回手","场上唯一"]:
			nine_case(p,mode)
		for mode: String in ["在场受击","在场无手牌"]:
			nine_on_field(p,mode)
		for mode: String in ["对方回手","我方回手","效果破坏","放弃","战斗破坏"]:
			firefly_case(p,mode)
		for mode: String in ["攻击区","防守区","两风","缺风","先回手","未起动"]:
			roc_case(p,mode)
		for mode: String in ["手牌","墓地","战区","额外","非悟空","无候选"]:
			ear_case(p,mode)
		for mode: String in ["攻击区","防守区","两张","放弃","无目标","离场归还","未吸取离场"]:
			jade_case(p,mode)
		for mode: String in ["战伤加石","进场加石","战魂和魔法","普通下石","不加石","放弃","战区满","场上唯一"]:
			stone_ape_case(p,mode)
		for mode: String in ["五费","六费","五费魔法","四费","八费妖魔","四费妖魔","非妖魔","异色","战区满","空手","放弃放置","放弃抽牌"]:
			kingdom_case(p,mode)
		# 交叉验证同一破坏入口，韩梅梅保护自己和队友分开测。
		for mode: String in ["战斗","自然伤害","效果","睡美人"]:
			flower_case(p,mode,false)
			flower_case(p,mode,true)
		for mode: String in ["普通","双方旧墓","仅防守区","连锁先回手"]:
			princess_case(p,mode)
	print("THEN WEST ",checked," 差异 ",failed)
	quit(2 if checked != 184 else (1 if failed else 0))

const SKIP_WORDS := ["不发动","放弃","跳过","取消"]

func contains_label(labels: Array,word: String) -> bool:
	for label: String in labels:
		if word in label: return true
	return false

func hit_case(d: Duel,mode: String,target: String) -> bool:
	if mode == "睡美人": return pick(d,"skill","M7-55")
	if mode in ["效果","效果破坏"]:
		return pick(d,"play","P3-X15","攻击区 1")
	if mode in ["自然伤害","同回合两次"]: return pick(d,"skill","P3-X20",target)
	if "回手" in mode: return pick(d,"play","M1-112",target)
	return pick(d,"attack","P3-X01" if mode == "禁止无效" else "P3-X15",target)

func prepare_hit(s: GameState,q: int,mode: String) -> void:
	if mode in ["效果","效果破坏"]:
		s.hand[q].append(c("P3-X15"))
	elif mode == "睡美人": unit(s,q,"M7-55")
	elif mode in ["自然伤害","同回合两次"]:
		unit(s,q,"P3-X20")
		if mode == "同回合两次": unit(s,q,"P3-X15",1)
	elif "回手" in mode: s.hand[q].append(c("M1-112"))
	else: unit(s,q,"P3-X01" if mode == "禁止无效" else "P3-X15")

func salvation(p: int,id: String,mode: String) -> void:
	var actor := p if mode == "回手" and id == "P3-X23" else 1-p
	var d := duel(actor)
	var s := d.s
	var yang := id == "P3-X23"
	var hero := unit(s,p,id,0,ATK if mode == "睡美人" else DEF)
	var mat := "P2-76" if yang else "P2-15"
	if mode == "西游战魂": mat = "P2-24"
	if mode == "特征不符": mat = "M1-04" if yang else "P2-24"
	if mode != "无手牌": s.hand[p] = [c(mat)]
	if mode == "同回合两次": s.hand[p].append(c(mat))
	if mode == "少费": mana(s,p,["MS-LIGHT","MS-EARTH","MS-FIRE"])
	if mode == "同名唯一": unit(s,p,mat,1)
	if mode in ["战区满","仅一位"]:
		for i in 3: unit(s,p,"M1-04",i)
		unit(s,p,"M1-04",1,DEF)
		if mode == "战区满": unit(s,p,"M1-04",2,DEF)
	prepare_hit(s,actor,mode)
	d.advance()
	var fired := hit_case(d,mode,c(id).card_name)
	var menu := []
	var words := SKIP_WORDS if mode == "放弃" else ["11点自然伤害",c(mat).card_name,"进场","破坏"]
	var settled := finish_steps(d,words,menu)
	var active := mode in ["战斗","效果","睡美人","自然伤害","西游战魂","同回合两次","仅一位"]
	var saved := locate(s,p,id) == hero and hero.current_dp == hero.max_dp
	var left := s.hand[p].count(c(mat))
	var ok: bool = fired and settled and saved == active
	if active:
		ok = ok and contains_label(menu,c(mat).card_name) and c(id) not in s.graveyard[p]
		ok = ok and left == int(mode == "同回合两次")
		if yang: ok = ok and s.graveyard[p].count(c(mat)) == 1
		else:
			ok = ok and locate(s,p,mat) != null and c(mat) not in s.graveyard[p]
			if mode == "仅一位": ok = ok and s.boards[p].defense_slots[2] == locate(s,p,mat)
	elif mode == "回手":
		ok = ok and c(id) in s.hand[p] and left == 1 and not locate(s,p,id) and c(id) not in s.graveyard[p]
	else:
		ok = ok and c(id) in s.graveyard[p] and left == int(mode != "无手牌") and not locate(s,p,id)
		if mode == "放弃": ok = ok and contains_label(menu,c(mat).card_name) and contains_label(menu,"不发动")
	if mode == "同回合两次":
		var again := pick(d,"attack","P3-X15",c(id).card_name) and drain(d,words)
		ok = ok and again and not locate(s,p,id) and c(id) in s.graveyard[p] and s.hand[p].count(c(mat)) == 1
	check(p,id+" "+mode,ok,[fired,settled,saved,names(s.hand[p]),names(s.graveyard[p]),names(s.boards[p].face_up_units()),menu.slice(0,2)])
	d.dispose()

func nine_case(p: int,mode: String) -> void:
	var id := "P3-X03"
	var d := duel(1-p)
	var s := d.s
	var victim := "M1-04" if mode == "非妖魔" else "P2-05"
	unit(s,p,victim,0,DEF)
	if mode == "场上唯一": unit(s,p,id,1)
	if mode == "恰好三费": mana(s,p,["MS-FIRE","MS-EARTH","MS-WATER"])
	if mode == "少火": mana(s,p,["MS-WIND","MS-EARTH","MS-WATER"])
	if mode == "总费不足": mana(s,p,["MS-FIRE","MS-EARTH"])
	s.hand[p] = [c(id)]
	prepare_hit(s,1-p,mode)
	d.advance()
	var fired := hit_case(d,mode,c(victim).card_name)
	var menu := []
	var settled := finish_steps(d,SKIP_WORDS if mode == "放弃" else ["11点自然伤害","九灵元圣","攻击区","进场","破坏"],menu)
	var active := mode in ["战斗","效果","自然伤害","恰好三费"]
	var count := names(s.boards[p].face_up_units()).count(id)
	var ok: bool = fired and settled and c(victim) in (s.hand[p] if mode == "回手" else s.graveyard[p])
	ok = ok and count == int(active or mode == "场上唯一") and (c(id) in s.hand[p]) != active
	ok = ok and s.deck[p].size() == 10-int(active) and s.hand[p].count(c("M1-04")) == int(active)
	if mode == "放弃": ok = ok and contains_label(menu,"九灵元圣") and contains_label(menu,"不发动")
	check(p,id+" "+mode,ok,[fired,settled,count,names(s.hand[p]),names(s.graveyard[p]),s.deck[p].size(),menu.slice(0,3)])
	d.dispose()

## 九灵元圣已在战区，手里没有第二张。不能把手里的其他妖魔当成九灵元圣放置。
func nine_on_field(p: int,mode: String) -> void:
	var id := "P3-X03"
	var d := duel(1-p)
	var s := d.s
	unit(s,p,id,0,DEF)
	unit(s,1-p,"P3-X15")
	if mode == "在场受击": s.hand[p] = [c("P2-35")]
	var old: Array = s.hand[p].duplicate()
	d.advance()
	var fired := pick(d,"attack","P3-X15","九灵元圣")
	var menu := []
	var settled := finish_steps(d,["黑熊精","放置","抽一张","离场"],menu)
	var ok: bool = fired and settled and c(id) in s.graveyard[p] and not locate(s,p,id)
	ok = ok and not locate(s,p,"P2-35") and s.hand[p] == old and s.deck[p].size() == 10
	check(p,id+" "+mode,ok,[fired,settled,names(s.hand[p]),names(s.boards[p].face_up_units()),s.deck[p].size(),menu.slice(0,3)])
	d.dispose()

func firefly_case(p: int,mode: String) -> void:
	var id := "P3-X02"
	var action := "对方回手" if mode == "放弃" else mode
	var actor := p if mode == "我方回手" else 1-p
	var d := duel(actor)
	var s := d.s
	unit(s,p,id,0,DEF)
	var crab := unit(s,1-p,"P2-24",1)
	crab.adjust_counters(2,2)
	assert(crab.has_advance_keyword() and crab.current_ap == 8)
	prepare_hit(s,actor,action)
	d.advance()
	var fired := hit_case(d,action,c(id).card_name)
	var menu := []
	var settled := finish_steps(d,SKIP_WORDS if mode == "放弃" else ["蟹将","移出","进场","破坏"],menu)
	var active := mode not in ["战斗破坏","放弃"]
	var before := [crab.has_advance_keyword(),crab.current_ap,crab.current_dp]
	var zones := [names(s.hand[p]),names(s.removed[p]),names(s.graveyard[p])]
	var ok: bool = fired and settled and not locate(s,p,id) and (c(id) in s.removed[p]) == active
	ok = ok and (c(id) in s.hand[p]) == (mode == "放弃") and (c(id) in s.graveyard[p]) == (mode == "战斗破坏")
	ok = ok and before == ([false,6,6] if active else [true,8,8])
	if mode == "放弃": ok = ok and contains_label(menu,"不发动")
	if active and settled:
		var turn := s.current_turn
		var ended := pick(d,"end") and drain(d) and s.current_turn > turn
		ok = ok and ended and crab.has_advance_keyword() and crab.current_ap == 8 and crab.current_dp == 8
	check(p,id+" "+mode,ok,[fired,settled,zones,before,menu.slice(0,3)])
	d.dispose()

func roc_case(p: int,mode: String) -> void:
	var id := "P3-X10"
	var d := duel(p)
	var s := d.s
	var original := unit(s,p,id,0,DEF if mode == "防守区" else ATK)
	original.take_damage(2)
	if mode == "两风": mana(s,p,["MS-WIND","MS-WIND"])
	if mode == "缺风": mana(s,p,["MS-WIND","MS-WATER"])
	if mode == "先回手": s.hand[1-p] = [c("M1-112")]
	d.advance()
	var fired := mode != "未起动" and pick(d,"skill",id)
	var answered := mode == "先回手" and d.actor == 1-p and s.effect_chain.is_open and pick(d,"play","M1-112",c(id).card_name)
	var menu := []
	var settled := finish_steps(d,["攻击区","放置"],menu)
	var now := locate(s,p,id)
	var active := mode in ["攻击区","防守区","两风"]
	var ok: bool = settled and c(id) not in s.removed[p] and c(id) not in s.graveyard[p]
	if mode == "先回手":
		ok = ok and fired and answered and not now and c(id) in s.hand[p]
	else:
		ok = ok and fired == active and now != null and now.current_dp == (8 if active else 6)
		if not active: ok = ok and now == original
	var attacked := now != null and pick(d,"attack",id,"对方玩家") and drain(d)
	if mode != "先回手": ok = ok and attacked and s.player_hp[1-p] == (30 if active else 20)
	check(p,id+" "+mode,ok,[fired,answered,settled,names(s.boards[p].face_up_units()),names(s.removed[p]),names(s.hand[p]),attacked,s.player_hp[1-p],menu.slice(0,2)])
	d.dispose()

func ear_case(p: int,mode: String) -> void:
	var id := "P3-X11"
	var d := duel(p)
	var s := d.s
	var hero := unit(s,p,id)
	assert(not hero.flies() and not hero.blocks_effect_move())
	var model := c("M10-02" if mode == "额外" else "P2-07")
	match mode:
		"手牌": s.hand[p] = [model]
		"墓地": s.graveyard[p] = [model]
		"战区": unit(s,p,model.id,1)
		"额外": s.extra_deck[p] = [model]
		"非悟空": s.hand[p] = [c("P2-24")]
	unit(s,1-p,"P2-24",0,DEF)
	d.advance()
	var fired := pick(d,"skill",id)
	var menu := []
	var settled := finish_steps(d,[model.card_name,"展示"],menu)
	var shown := displayed(d,1-p,p)
	var gained := hero.blocks_effect_move() if mode == "额外" else hero.flies()
	var active := mode not in ["无候选","非悟空"]
	var ok: bool = settled and gained == active and (not active or fired)
	if mode == "手牌": ok = ok and model in s.hand[p] and contains_label(shown,model.card_name)
	if mode == "额外": ok = ok and model in s.extra_deck[p]
	if mode == "战区": ok = ok and locate(s,p,model.id) != null
	if mode == "墓地": ok = ok and model in s.graveyard[p]
	if not active: ok = ok and not fired and shown.is_empty()
	if active and gained and settled:
		var repeated := pick(d,"skill",id)
		var turn := s.current_turn
		var ended := not repeated and pick(d,"end") and drain(d)
		ok = ok and ended and s.current_turn > turn and not hero.flies() and not hero.blocks_effect_move()
		if not ok: menu.push_front([repeated,ended,turn,s.current_turn,hero.flies(),hero.blocks_effect_move()])
	check(p,id+" "+mode,ok,[fired,settled,gained,shown,menu.slice(0,3)])
	d.dispose()

func jade_case(p: int,mode: String) -> void:
	var id := "P3-X19"
	var d := duel(p)
	var s := d.s
	var hero := unit(s,p,id)
	hero.face_down = true
	hero.entered_turn = s.current_turn-2
	var target := "P2-26"
	var active := mode not in ["放弃","无目标","未吸取离场"]
	if mode not in ["无目标","未吸取离场"]: unit(s,1-p,target,1,DEF if mode == "防守区" else ATK)
	if mode == "两张": unit(s,1-p,"P2-24")
	if mode == "离场归还": unit(s,1-p,"P3-X15",0)
	if mode == "未吸取离场":
		s.hand[p] = [c("M1-112")]
		unit(s,1-p,"P2-24")
	d.advance()
	var fired := pick(d,"skill",id,"翻开")
	var menu := []
	var settled := finish_steps(d,["万圣龙姬","移出"] if active else SKIP_WORDS,menu)
	var removed := target in names(s.removed[1-p]) and not locate(s,1-p,target)
	var ok: bool = fired and settled and not hero.face_down and removed == active
	if mode == "放弃": ok = ok and contains_label(menu,"万圣龙姬") and contains_label(menu,"不发动") and locate(s,1-p,target) != null
	if mode == "两张": ok = ok and locate(s,1-p,"P2-24") != null
	var copied := settled and pick(d,"skill",id) and drain(d)
	ok = ok and copied == active and s.deck[p].size() == (8 if active else 10) and s.hand[p].count(c("M1-04")) == (2 if active else 0)
	var left := false
	if mode in ["离场归还","未吸取离场"]:
		if active:
			# 万圣龙姬本身不能被魔法移动，改用战斗让玉儿离场。
			left = pick(d,"attack",id,"妖风白象") and finish_steps(d,["移回","归还"],menu) and c(id) in s.graveyard[p]
		else:
			left = pick(d,"play","M1-112","玉儿") and finish_steps(d,["移回","归还"],menu) and c(id) in s.hand[p]
		ok = ok and left and (c(target) in s.hand[1-p]) == active and c(target) not in s.removed[1-p]
		if not active: ok = ok and locate(s,1-p,"P2-24") != null
	check(p,id+" "+mode,ok,[fired,settled,removed,copied,s.deck[p].size(),left,names(s.removed[1-p]),names(s.hand[1-p]),menu.slice(0,3)])
	d.dispose()

## 用实际战魂效果加石，再看手牌中的碧空尽能否放置。普通下石、拒绝猛犸加石为对照。
func stone_ape_case(p: int,mode: String) -> void:
	var id := "P3-X20"
	var q := 1-p
	var d := duel(q)
	var s := d.s
	var entry := mode in ["进场加石","战区满"]
	var ordinary := mode == "普通下石"
	var spell := mode == "战魂和魔法"
	var first := "P2-37" if entry else "M3-14"
	var other := "P2-76" if spell else "P2-24"
	s.hand[p] = [c(id)]
	if mode == "战区满": pack_board(s,p)
	if mode == "场上唯一": unit(s,p,id)
	if entry:
		mana(s,q,["MS-EARTH","MS-EARTH","MS-FIRE"])
		s.hand[q] = [c(first)]
	else: unit(s,q,first)
	if ordinary: s.hand[q] = [c("M1-04")]
	if spell: assert(s.boards[q].place_magic(c(other),0))
	else: unit(s,q,other,1)
	var initial: int = s.stones[q].size()
	d.advance()
	var fired := false
	if entry: fired = pick(d,"play",first,"攻击区 1")
	elif ordinary: fired = pick(d,"charge","M1-04")
	else: fired = pick(d,"attack",first,"对方玩家")
	var menu := []
	var words := ["放入法力区","放置进法力区","碧空尽","攻击区","破坏"]
	if mode == "放弃": words = ["放入法力区"]+SKIP_WORDS
	if mode == "不加石": words = SKIP_WORDS
	var settled := finish_steps(d,words,menu)
	var active := mode in ["战伤加石","进场加石","战魂和魔法"]
	var delta: int = s.stones[q].size()-initial
	var count := names(s.boards[p].face_up_units()).count(id)
	var ok: bool = fired and settled and delta == int(mode != "不加石")
	ok = ok and s.deck[q].size() == (10 if ordinary or mode == "不加石" else 9)
	ok = ok and count == int(active or mode == "场上唯一") and (c(id) in s.hand[p]) != active
	ok = ok and (c(first) in s.graveyard[q]) == active and (c(other) in s.graveyard[q]) == active
	ok = ok and (locate(s,q,first) != null) != active
	ok = ok and ((c(other) in s.boards[q].magic_slots) if spell else (locate(s,q,other) != null)) != active
	if mode == "放弃": ok = ok and contains_label(menu,"碧空尽")
	check(p,id+" "+mode,ok,[fired,settled,delta,count,names(s.hand[p]),names(s.graveyard[q]),menu.slice(0,4)])
	d.dispose()

func kingdom_case(p: int,mode: String) -> void:
	var id := "P3-X37"
	var q := 1-p
	var d := duel(q)
	var s := d.s
	assert(s.boards[p].place_magic(c(id),0))
	var entry: String = {"四费":"P1-41","六费":"P2-24","五费魔法":"P2-76"}.get(mode,"P3-X14")
	var mat: String = {"八费妖魔":"P3-X10","四费妖魔":"P3-X22","非妖魔":"P2-24"}.get(mode,"P2-35")
	s.hand[q] = [c(entry)]
	if mode != "空手": s.hand[p] = [c(mat)]
	if mode == "异色": mana(s,p,["MS-WIND","MS-WATER","MS-LIGHT","MS-FIRE","MS-FIRE"])
	if mode == "战区满": pack_board(s,p)
	d.advance()
	var fired := pick(d,"play",entry,"" if mode == "五费魔法" else "攻击区 1")
	var menu := []
	var words := [c(mat).card_name,"放置","攻击区","抽一张","抽牌"]
	if mode == "放弃放置": words = SKIP_WORDS
	if mode == "放弃抽牌": words = [c(mat).card_name,"放置","攻击区","不抽"]+SKIP_WORDS
	var settled := finish_steps(d,words,menu)
	var active := mode in ["五费","六费","五费魔法","八费妖魔","放弃抽牌"]
	var draw := active and mode != "放弃抽牌"
	var entered := c(entry) in s.boards[q].magic_slots if mode == "五费魔法" else locate(s,q,entry) != null
	var ok: bool = fired and settled and entered and c(id) in s.boards[p].magic_slots
	ok = ok and (locate(s,p,mat) != null) == active and (c(mat) in s.hand[p]) == (not active and mode != "空手")
	ok = ok and s.hand[p].count(c("M1-04")) == int(draw) and s.deck[p].size() == 10-int(draw)
	if mode == "放弃放置": ok = ok and contains_label(menu,"放置")
	if mode == "放弃抽牌": ok = ok and contains_label(menu,"抽")
	check(p,id+" "+mode,ok,[fired,settled,entered,names(s.hand[p]),locate(s,p,mat) != null,s.deck[p].size(),menu.slice(0,4)])
	d.dispose()

func flower_case(p: int,mode: String,ally: bool) -> void:
	var id := "SP-143"
	var d := duel(1-p)
	var s := d.s
	var target := "P2-29" if ally else id
	var host := unit(s,p,target)
	if ally: unit(s,p,id,1,ATK)
	prepare_hit(s,1-p,mode)
	d.advance()
	var fired := hit_case(d,mode,c(target).card_name)
	var menu := []
	var settled := finish_steps(d,["11点自然伤害","无效此次破坏",c(target).card_name,"进场","破坏"],menu)
	var held := locate(s,p,target) == host and host.current_dp == host.max_dp
	var ok: bool = fired and settled and held and locate(s,p,id) != null and contains_label(menu,"无效此次破坏")
	ok = ok and s.deck[p].size() == 9 and s.hand[p].count(c("M1-04")) == 1
	check(p,id+" "+("保护心莲" if ally else "保护自己")+mode,ok,[fired,settled,held,names(s.graveyard[p]),names(s.removed[p]),s.deck[p].size(),menu.slice(-3)])
	d.dispose()

## 破坏当下和结束回合分开取样，确认要移回的是本次被破坏的战魂。
func princess_case(p: int,mode: String) -> void:
	var id := "M7-55"
	var q := 1-p
	var d := duel(p)
	var s := d.s
	unit(s,p,id)
	unit(s,q,"P2-24",0,DEF if mode == "仅防守区" else ATK)
	if mode == "双方旧墓":
		s.graveyard[p] = [c("P2-26")]
		s.graveyard[q] = [c("P2-35")]
	if mode == "连锁先回手": s.hand[q] = [c("M1-112")]
	d.advance()
	var fired := pick(d,"skill",id)
	var answered := fired and d.actor == q and s.effect_chain.is_open and pick(d,"play","M1-112","蟹将")
	var menu := []
	var settled := finish_steps(d,["蟹将","万圣龙姬"],menu)
	var destroyed := mode in ["普通","双方旧墓"]
	var before := [names(s.graveyard[p]),names(s.graveyard[q]),names(s.hand[p]),names(s.hand[q])]
	var ok: bool = settled and (c("P2-24") in s.graveyard[q]) == destroyed
	ok = ok and (c("P2-24") in s.hand[q]) == (mode == "连锁先回手")
	ok = ok and (locate(s,q,"P2-24") != null) == (mode == "仅防守区")
	if mode == "仅防守区": ok = ok and not fired
	else: ok = ok and fired and (mode != "连锁先回手" or answered)
	var turn := s.current_turn
	var ended := pick(d,"end") and drain(d) and s.current_turn > turn
	ok = ok and ended and c("P2-24") not in s.graveyard[q] and s.hand[q].count(c("P2-24")) == int(mode != "仅防守区")
	if mode == "双方旧墓": ok = ok and c("P2-26") in s.graveyard[p] and c("P2-35") in s.graveyard[q]
	check(p,id+" "+mode,ok,[fired,answered,settled,before,ended,names(s.hand[q]),menu.slice(0,2)])
	d.dispose()
