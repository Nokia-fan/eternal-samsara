extends "res://tools/audit_then_journey.gd"

## P3-X 的「然后」。通过两个座位的裁判菜单操作，分别检查前段、后段和目标去向。
func run() -> void:
	CardDatabase.initialize()
	seed(82609)
	for p in 2:
		for mode: String in ["正常","混合","逆序","缺水","非水","非西游","没有战魂","满场","先用掉"]:
			pearl_case(p,mode)
		for mode: String in ["我方","对方","混合","非魔法","空墓","缺地"]:
			pig_case(p,mode)
		for mode: String in ["手牌","墓地","无结界","无对手","非结界","缺光"]:
			brow_case(p,mode)
		for mode: String in ["攻击区","防守区","两张","只差两点","无目标"]:
			spider_case(p,mode)
		for mode: String in ["三防","六防","两张","无目标","放弃"]:
			elephant_case(p,mode)
		for mode: String in ["破坏","放弃","无魔法","非神或天庭","空墓"]:
			gate_case(p,mode)
	print("THEN PILGRIMS ",checked," 差异 ",failed)
	quit(2 if checked != 72 else (1 if failed else 0))

func drawn(s: GameState,p: int,active: bool) -> bool:
	return s.deck[p].size() == (9 if active else 10) and s.hand[p].count(c("M1-04")) == (1 if active else 0)

func pearl_case(p: int,mode: String) -> void:
	var id := "P3-X28"
	var d := duel(p)
	var s := d.s
	s.hand[p] = [c(id)]
	if mode in ["混合","非水"]: s.hand[p].append(c("P2-05"))
	if mode == "非西游": s.hand[p].append(c("P1-23"))
	if mode == "先用掉": s.hand[p].append(c("P2-15"))
	var active := mode in ["正常","混合","逆序"]
	if active or mode in ["满场","缺水"]: s.hand[p].append(c("P2-24"))
	if mode == "逆序": s.hand[p].append(c("P2-05"))
	if mode == "缺水": mana(s,p,["MS-WATER","MS-FIRE","MS-LIGHT","MS-EARTH"])
	if mode == "满场": pack_board(s,p)
	d.advance()
	var fired := pick(d,"play",id)
	var spent := mode == "先用掉" and fired and d.actor == p and s.effect_chain.is_open and not s.effect_chain.items.is_empty() and pick(d,"play","P2-15","攻击区 2")
	var menu := []
	var settled := finish_steps(d,["蟹将","攻击区"],menu)
	var ok: bool = settled and drawn(s,p,active) and (not active or fired)
	ok = ok and (locate(s,p,"P2-24") != null) == active and (c("P2-24") in s.hand[p]) == (mode in ["满场","缺水"])
	if mode in ["混合","逆序","非水"]:
		ok = ok and c("P2-05") in s.hand[p] and not locate(s,p,"P2-05")
		for label: String in menu:
			if "独角紫火鬼王" in label: ok = false
	if mode == "缺水": ok = ok and not fired and c(id) in s.hand[p]
	if mode == "非西游": ok = ok and c("P1-23") in s.hand[p] and not locate(s,p,"P1-23")
	if mode == "先用掉": ok = ok and spent and locate(s,p,"P2-15") != null
	check(p,id+" "+mode,ok,[fired,spent,settled,names(s.hand[p]),names(s.boards[p].face_up_units()),s.deck[p].size(),menu.slice(0,3)])
	d.dispose()

func pig_case(p: int,mode: String) -> void:
	var id := "P3-X14"
	var d := duel(p)
	var s := d.s
	var hero := unit(s,p,id)
	var owner := 1-p if mode == "对方" else p
	var active := mode in ["我方","对方","混合"]
	if mode in ["混合","非魔法"]: s.graveyard[owner].append(c("P2-24"))
	if active or mode == "缺地": s.graveyard[owner].append(c("P2-76"))
	if mode == "缺地": mana(s,p,["MS-WATER","MS-FIRE","MS-LIGHT"])
	d.advance()
	var fired := pick(d,"skill",id)
	var menu := []
	var settled := finish_steps(d,["七星宝剑"],menu)
	var value := 9 if active else 5
	var counters := hero.counter_list()
	var ok: bool = settled and (not active or fired) and drawn(s,p,active)
	ok = ok and counters.size() == int(active) and hero.current_ap == value and hero.current_dp == value
	if active and counters.size() == 1: ok = ok and counters[0].ap == 4 and counters[0].dp == 4
	ok = ok and s.removed[owner] == ([c("P2-76")] if active else []) and (c("P2-76") in s.graveyard[owner]) == (mode == "缺地")
	if mode in ["混合","非魔法"]: ok = ok and c("P2-24") in s.graveyard[owner]
	check(p,id+" "+mode,ok,[fired,settled,names(s.graveyard[owner]),names(s.removed[owner]),hero.counter_list().size(),hero.current_ap,hero.current_dp,s.deck[p].size(),menu.slice(0,2)])
	d.dispose()

func brow_case(p: int,mode: String) -> void:
	var id := "P3-X27"
	var d := duel(p)
	var s := d.s
	unit(s,p,id)
	var host := unit(s,1-p,"P2-24") if mode != "无对手" else null
	var mat := c("P2-76" if mode == "非结界" else "P2-87")
	var origin: Array = s.graveyard[p] if mode == "墓地" else s.hand[p]
	if mode != "无结界": origin.append(mat)
	if mode == "缺光": mana(s,p,["MS-FIRE","MS-WATER","MS-EARTH","MS-WIND"])
	d.advance()
	var fired := pick(d,"skill",id)
	var menu := []
	var settled := finish_steps(d,["金刚镯","蟹将"],menu)
	var active := mode in ["手牌","墓地"]
	var b := s.boards[p]
	var index := b.magic_slots.find(mat)
	var linked: bool = host != null and index >= 0 and b.shield_targets.get(index) == host
	if host:
		for e: Dictionary in host.attached_enchantments:
			if e.card == mat and e.owner_id == p: linked = true
	var ok: bool = settled and (not active or fired) and drawn(s,p,active) and linked == active
	ok = ok and (mat in origin) == (not active and mode != "无结界")
	check(p,id+" "+mode,ok,[fired,settled,linked,names(s.hand[p]),names(s.graveyard[p]),s.deck[p].size(),menu.slice(0,2)])
	d.dispose()

func spider_case(p: int,mode: String) -> void:
	var id := "P3-X17"
	var d := duel(p)
	var s := d.s
	var u := unit(s,p,id)
	u.face_down = true
	u.entered_turn = s.current_turn-2
	var active := mode != "无目标"
	s.player_hp[p] = 28 if mode == "只差两点" else 20
	var other := unit(s,1-p,"P2-23") if mode == "两张" else null
	var host := unit(s,1-p,"P2-24",1,DEF if mode == "防守区" else ATK) if active else null
	d.advance()
	var fired := pick(d,"skill",id,"翻开")
	var menu := []
	var settled := finish_steps(d,["蟹将"],menu)
	var healed: int = s.player_hp[p]
	var suppressed := host != null and host.effects_suppressed_this_turn and locate(s,1-p,"P2-24") == host
	var ok: bool = fired and settled and not u.face_down and suppressed == active and (not other or not other.effects_suppressed_this_turn)
	ok = ok and healed == (30 if mode == "只差两点" else (26 if active else 20))
	var turn := s.current_turn
	var ended := settled and pick(d,"end") and drain(d) and s.current_turn > turn
	ok = ok and ended and (c("P2-24") in s.graveyard[1-p]) == active and not locate(s,1-p,"P2-24")
	if other: ok = ok and locate(s,1-p,"P2-23") == other
	check(p,id+" "+mode,ok,[fired,settled,suppressed,healed,ended,names(s.graveyard[1-p]),menu.slice(0,2)])
	d.dispose()

func elephant_case(p: int,mode: String) -> void:
	var id := "P3-X15"
	var d := duel(p)
	var s := d.s
	var target := "P2-23" if mode == "三防" else "P2-24"
	if mode == "两张": unit(s,1-p,"P2-23")
	if mode != "无目标": unit(s,1-p,target,1)
	s.hand[p] = [c(id)]
	d.advance()
	var fired := pick(d,"play",id,"攻击区 1")
	var menu := []
	var settled := finish_steps(d,["不发动","放弃","取消","不破坏"] if mode == "放弃" else [c(target).card_name,"破坏"],menu)
	var active := mode in ["三防","六防","两张"]
	var ok: bool = fired and settled and locate(s,p,id) != null and s.player_hp[1-p] == 30-(c(target).defense_power if active else 0)
	ok = ok and (c(target) in s.graveyard[1-p]) == active and (locate(s,1-p,target) != null) == (mode == "放弃")
	if mode == "两张": ok = ok and locate(s,1-p,"P2-23") != null
	if mode == "放弃": ok = ok and not menu.is_empty()
	check(p,id+" "+mode,ok,[fired,settled,locate(s,p,id) != null,names(s.graveyard[1-p]),s.player_hp[1-p],menu.slice(0,3)])
	d.dispose()

func gate_case(p: int,mode: String) -> void:
	var id := "P3-X34"
	var d := duel(p)
	var s := d.s
	var active := mode in ["破坏","放弃","无魔法"]
	var mat := c("P2-49" if active else "P2-24")
	if mode != "空墓": s.graveyard[p].append(mat)
	if mode != "无魔法": assert(s.boards[1-p].place_magic(c("P2-76"),0))
	s.hand[p] = [c(id)]
	d.advance()
	var cast := pick(d,"play",id) and drain(d) and c(id) in s.boards[p].magic_slots
	var fired := cast and pick(d,"skill",id)
	var menu := []
	var settled := finish_steps(d,["放弃","不发动","不破坏"] if mode == "放弃" else ["七星宝剑","破坏"],menu)
	var ok: bool = cast and settled and drawn(s,p,active) and (not active or fired)
	ok = ok and (mat in s.removed[p]) == active and (mat in s.graveyard[p]) == (mode == "非神或天庭")
	ok = ok and (c("P2-76") in s.graveyard[1-p]) == (mode == "破坏")
	ok = ok and (c("P2-76") in s.boards[1-p].magic_slots) == (mode not in ["破坏","无魔法"])
	if mode == "放弃": ok = ok and not menu.is_empty()
	check(p,id+" "+mode,ok,[cast,fired,settled,names(s.graveyard[p]),names(s.removed[p]),s.deck[p].size(),names(s.graveyard[1-p]),menu.slice(0,3)])
	d.dispose()
