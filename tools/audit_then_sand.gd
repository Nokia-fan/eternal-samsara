extends "res://tools/audit_then_follow.gd"

## 通过裁判执行卡牌、选目标、响应和让过。p 始终是受测卡控制者。
const ROACH := ["M1-34","M1-34SP","G2-84","S8-58","S9-82","S11-B12"]
const BURIAL := ["M1-35","G2-89"]

func run() -> void:
	CardDatabase.initialize()
	seed(82616)
	for p in 2:
		for id: String in ROACH+BURIAL:
			for mode: String in ["破坏","回手","放弃","无石","第二张","同印第二张","手牌下石","额外下石","额外下石放弃","潜地转石"]:
				leave_case(p,id,mode)
		for id: String in ["M1-123","G2-206","S8-62"]:
			for mode: String in ["攻击区","防守区","甲系载具","非甲系","对方甲系","只有同印石","刚好两费","缺地","少一费","先回手","先破坏","对方回合","结束响应","对方结束响应","连续两张","同印旧石","前石先离开","本石被破坏","替换继承","灵石回到战区","手牌调整"]:
				burrow_case(p,id,mode)
		for id: String in ["M1-124","G2-207"]:
			for mode: String in ["对方战魂","我方战魂","防守转攻击","手牌下石","额外下石","甲系载具替换","选第二张","同名同印","同名异印","非甲系","没有战魂","只有载具","无空位","缺一地","总费不足","取消","战魂先回手","预定战位先占用","手牌甲系先使用","法力石先破坏","另一石先破坏","雨云兽","雨云兽放弃"]:
				sand_case(p,id,mode)
		for id: String in ["M3-90","KS-86","S11-A19"]:
			for mode: String in ["攻击区","防守区","恰好三费","缺风","总费不足","只有对方","只有载具","虔诚","先回手","先破坏","转防守区","回手再进场","对方回合","转法力区"]:
				rampage_case(p,id,mode)
		for id: String in ["M2-111","G2-255"]:
			for mode: String in ["四防战士","三防战士","四防豪杰","三防豪杰","五防战士","错特征","没有手牌","三费","四费","防守区","战区满","场上唯一","仅剩一格","最后一格被占","候选先用掉","候选换成另一张","同印再用","异印再用","对方回合","两张选后一张"]:
				war_case(p,id,mode)
		for id: String in ["M3-90","KS-86","S11-A19"]:
			for second: bool in [false,true]: rampage_pair(p,id,second)
			rampage_end_response(p,id)
			for again: String in ["M3-90","KS-86","S11-A19"]:
				for mode: String in ["同一连锁","结算以后","谴责反制后"]:
					rampage_limit(p,id,again,mode)
		rampage_forced_end(p)
		for id: String in ["M1-130","G2-216","G1-55","S8-110","S9-105","S11-D16","ST-52","SA-97","G1-56","ST-48"]:
			for mode: String in ["火球术","M2-111","G2-255","S11-C00","M2-87","G2-194","S8-81","圣域","己方战神之风"]:
				immune_link(p,id,mode)
			for shield: String in ["M2-87","G2-194","S8-81"]:
				late_rainbow(p,id,shield,true)
				if id in ["M1-130","G2-216"]: late_rainbow(p,id,shield,false)
	print("THEN SAND ",checked," 差异 ",failed)
	quit(2 if checked != 868 else (1 if failed else 0))

func options_for(d: Duel,kind: String,id: String) -> Array:
	var out := []
	for a: Dictionary in d.view(d.actor).actions:
		if a.kind == kind and a.get("id","") == id: out.append(a.text)
	return out

## 924.3 额外来源的石回手改为移出。与葬甲的「破坏」分开断言。
func leave_case(p: int,id: String,mode: String) -> void:
	var q := 1-p
	var charge := "下石" in mode
	var extra := mode.begins_with("额外")
	var shift := mode == "潜地转石"
	var d := duel(p if charge or shift else q)
	var s := d.s
	var recover := id in ROACH
	var target := "MS-DARK" if extra else "M1-03"
	var second := mode.ends_with("第二张")
	var decline := mode.ends_with("放弃")
	var bounce := mode == "回手"
	var top := c("M1-65")
	s.deck[p] = [top,c("P2-76")]
	var base := ["MS-EARTH","MS-FIRE"]
	if second: base = [target if mode == "同印第二张" else "M1-04"]
	if mode == "无石": base = []
	elif not charge and not shift: base.append(target)
	mana(s,p,base)
	unit(s,p,id)
	var spell := "M1-123" if shift else ("M1-112" if bounce else "G2-249")
	var caster := p if charge or shift else q
	if charge:
		# 真实下石后仍需能从手牌使用七费的 Moon Moves。
		mana(s,p,["MS-DARK","MS-DARK","MS-EARTH","MS-WIND","MS-FIRE","MS-WATER","MS-LIGHT"])
		if extra: s.extra_deck[p] = [c(target)]
		else: s.hand[p] = [c(target)]
	s.hand[caster].append(c(spell))
	d.advance()
	var ready: bool = not charge or (pick(d,"charge",target) and drain(d) and s.stones[p].back() == c(target))
	var size: int = s.stones[p].size()
	var last := s.stone_id(p,size-1) if size else -1
	var first := s.stone_id(p,0) if size else -1
	var label := ("回收" if recover else "破坏")+"法力石%d"%size
	var fired: bool = ready and pick(d,"play",spell,c(id).card_name)
	var menu := []
	var settled := finish_steps(d,["不发动"] if decline else [label],menu)
	var trigger := not shift and size > 0
	var resolve := trigger and not decline
	var replenish := resolve and not (extra and recover)
	var ok: bool = fired and settled and not locate(s,p,id) and has_label(menu,label) == trigger
	if trigger: ok = ok and has_label(menu,"不发动")
	ok = ok and s.stones[p].size() == size+int(shift)-int(resolve)+int(replenish)
	ok = ok and (c(id) in s.graveyard[p]) == (not shift and not bounce) and (c(id) in s.hand[p]) == bounce
	ok = ok and (c(id) in s.stones[p]) == shift
	ok = ok and (c(target) in s.hand[p]) == (resolve and recover and not extra)
	ok = ok and (c(target) in s.graveyard[p]) == (resolve and not recover)
	ok = ok and (c(target) in s.removed[p]) == (resolve and recover and extra)
	ok = ok and (top in s.stones[p]) == replenish and s.deck[p] == ([c("P2-76")] if replenish else [top,c("P2-76")])
	if size: ok = ok and (s.stone_index(p,last) < 0) == resolve
	if second: ok = ok and s.stone_index(p,first) == 0
	check(p,id+" "+mode,ok,[ready,fired,settled,has_label(menu,label),names(s.hand[p]),names(s.graveyard[p]),names(s.removed[p]),names(s.stones[p]),names(s.deck[p])])
	d.dispose()

## 结束阶段用两边都能响应的手牌保留观察点，避免自动让过后误读到下一回合。
func empty_end_window(d: Duel) -> bool:
	for i in 20:
		if d.s.current_phase != Enums.Phase.END: return false
		if d.s.effect_chain.items.is_empty() and d.prompt == "回合结束响应": return true
		if not proceed(d,["不发动"]): return false
	return false

func burrow_case(p: int,id: String,mode: String) -> void:
	var q := 1-p
	var away := mode in ["对方回合","对方结束响应"]
	var late := mode.ends_with("结束响应")
	var d := duel(q if away else p)
	var s := d.s
	var turn := s.current_turn
	var mat: String = {"甲系载具":"M1-42","非甲系":"P2-24","灵石回到战区":"M1-41"}.get(mode,"M1-39")
	var blocked := mode in ["非甲系","对方甲系","只有同印石","缺地","少一费"]
	var lost := mode in ["先回手","先破坏"]
	var twice := mode == "连续两张"
	var extra_copy := mode in ["只有同印石","同印旧石"]
	var replacement := mode == "替换继承"
	var shift := mode == "灵石回到战区"
	var break_stone := mode in ["前石先离开","本石被破坏"]
	var adjust := mode == "手牌调整"
	if mode == "刚好两费": mana(s,p,["MS-EARTH","MS-WIND"])
	if mode == "缺地": mana(s,p,["MS-WATER","MS-WIND","MS-FIRE"])
	if mode == "少一费": mana(s,p,["MS-EARTH"])
	if extra_copy: s.add_stone(p,c(mat))
	var initial: int = s.stones[p].size()
	var last := s.stone_id(p,initial-1)
	if mode != "只有同印石": unit(s,q if mode == "对方甲系" else p,mat,0,DEF if mode == "防守区" else ATK)
	s.hand[p] = [c(id)]
	s.deck[p] = [c("P2-05"),c("P2-76"),c("M1-65"),c("M1-04")]
	if twice:
		unit(s,p,mat,1)
		s.hand[p].append(c(id))
	if adjust:
		for i in 7: s.hand[p].append(c("M1-65"))
	if lost: s.hand[q] = [c("M1-112" if mode == "先回手" else "G2-249")]
	if away or late: s.hand[q] = [c("M1-04")]
	if replacement or shift: unit(s,q,"P2-24")
	if replacement: s.hand[p].append_array([c("M1-124"),c("M1-40")])
	if shift: s.graveyard[p] = [c("M1-34"),c("M1-35")]
	if break_stone:
		s.hand[p].append(c("M2-89"))
		s.graveyard[p] = [c("M2-40")]
	d.advance()
	var ready: bool = true
	if away and not late: ready = pick(d,"play","M1-04","攻击区 1") and d.actor == p
	if late:
		ready = pick(d,"end") and d.prompt == "回合结束响应"
		if away: ready = ready and d.actor == q and pick(d,"pass")
		ready = ready and d.actor == p
	var fired := ready and pick(d,"play",id,"己方攻1" if twice else "")
	if lost:
		ready = fired and d.actor == q and pick(d,"play","M1-112" if mode == "先回手" else "G2-249",c(mat).card_name)
	var settled := empty_end_window(d) if late else drain(d,["不发动"])
	if twice:
		ready = ready and settled and pick(d,"play",id,"己方攻2")
		settled = drain(d)
	var count := 0 if blocked or lost else (2 if twice else 1)
	var interim: int = s.stones[p].size()
	var before: bool = ready and settled and fired != blocked and s.deck[p].size() == 4
	before = before and interim == initial+count and s.stones[p].count(c(mat)) == count+int(extra_copy)
	before = before and (not count or locate(s,p,mat) == null)
	if replacement:
		ready = pick(d,"play","M1-124","替换法力石%d ·"%interim) and pick(d,"play","M1-124","蟹将") and drain(d,["螳刃"])
		ready = ready and c(mat) in s.hand[p] and c("M1-40") in s.stones[p] and s.deck[p].size() == 3
	if break_stone:
		var number := interim if mode == "本石被破坏" else 1
		ready = pick(d,"play","M2-89","破坏法力石%d ·"%number) and pick(d,"play","M2-89","攻击区3") and drain(d)
		ready = ready and locate(s,p,"M2-40") != null
	if shift:
		ready = pick(d,"skill",mat,"攻击区") and pick(d,"skill",mat,"蟹将") and drain(d)
		ready = ready and locate(s,p,mat) != null and locate(s,q,"P2-24").current_dp == 3
	var ended := late or pick(d,"end")
	var adjusted := false
	if adjust:
		for i in 16:
			if s.current_phase == Enums.Phase.HAND_ADJUST or not proceed(d,["不发动"]): break
		adjusted = s.hand[p].size() == 9 and c(mat) in s.hand[p] and c("P2-05") in s.hand[p] and pick(d,"adjust","M1-65")
	ended = ended and drain(d,["不发动"]) and s.current_turn == turn+1
	var draws := count+int(away)+int(replacement)
	var returned := count+int(mode == "先回手")-int(mode == "本石被破坏")
	var ok: bool = before and ready and ended and adjusted == adjust and s.deck[p].size() == 4-draws
	ok = ok and s.hand[p].count(c(mat)) == returned and (c("M1-40") in s.hand[p]) == replacement
	ok = ok and s.stones[p].count(c(mat)) == int(extra_copy) and (c(mat) in s.graveyard[p]) == (mode in ["本石被破坏","先破坏"])
	if extra_copy: ok = ok and s.stone_index(p,last) == initial-1
	if shift: ok = ok and not locate(s,p,mat)
	if adjust: ok = ok and s.hand[p].size() == 8 and c("M1-65") in s.graveyard[p]
	if blocked: ok = ok and c(id) in s.hand[p]
	check(p,id+" "+mode,ok,[fired,settled,before,ready,ended,interim-initial,names(s.hand[p]),names(s.graveyard[p]),s.deck[p].size(),s.stones[p].count(c(mat))])
	d.dispose()

## 沙怒的战区移动和抽牌在同一个「然后」之后。先判定替换是否真的完成。
func sand_case(p: int,id: String,mode: String) -> void:
	var q := 1-p
	var d := duel(p)
	var s := d.s
	var charge := mode.ends_with("下石")
	var extra := mode == "额外下石"
	var rain := mode.begins_with("雨云兽")
	var owner := p if rain or mode == "我方战魂" else q
	var move_id := "M2-27" if rain else ("M1-23" if mode == "只有载具" else "P2-24")
	var source := DEF if mode == "防守转攻击" else ATK
	var dest := ATK if source == DEF else DEF
	var old := "MS-DARK" if extra else "M1-03"
	if mode.begins_with("同名"): old = "M1-39"
	if mode == "总费不足": old = "M1-41"
	var mat: String = {"同名异印":"S9-81","甲系载具替换":"M1-42","非甲系":"M1-65","选第二张":"M1-40"}.get(mode,"M1-39")
	var forbidden := mode in ["同名同印","同名异印","非甲系","没有战魂","只有载具","无空位","缺一地","总费不足"]
	var broken := mode == "法力石先破坏"
	var spent := mode == "手牌甲系先使用"
	var shifted := mode == "另一石先破坏"
	var victim: UnitInstance
	if mode != "没有战魂": victim = unit(s,owner,move_id,0,source)
	if mode == "无空位": pack_board(s,owner)
	if mode in ["总费不足","缺一地"]: mana(s,p,["MS-EARTH"] if mode == "总费不足" else ["MS-EARTH","MS-WATER"])
	s.hand[p] = [c(id)]
	if mode == "选第二张": s.hand[p].append(c("M1-39"))
	s.hand[p].append(c(mat))
	if rain: s.hand[p].append(c("M1-60"))
	if extra: s.extra_deck[p] = [c(old)]
	elif charge: s.hand[p].append(c(old))
	else: s.add_stone(p,c(old))
	if broken or shifted:
		s.hand[p].append(c("M2-89"))
		s.graveyard[p] = [c("M2-40")]
	if mode == "战魂先回手": s.hand[q] = [c("M1-112")]
	if mode == "预定战位先占用": s.hand[q] = [c("M1-04")]
	s.deck[p] = [c("P2-05"),c("P2-76"),c("M1-04")]
	d.advance()
	var prep: bool = not charge or (pick(d,"charge",old) and drain(d) and s.stones[p].back() == c(old))
	var size: int = s.stones[p].size()
	var serial := s.stone_id(p,size-1)
	var first := pick(d,"play",id,"替换法力石%d ·"%size)
	var cancelled := mode == "取消"
	var parts := [c(move_id).card_name,"防守区3" if dest == DEF else "攻击区3"]
	var ready := first and (pick(d,"cancel") if cancelled else select_action(d,"play",id,parts,[]))
	if mode == "战魂先回手": ready = ready and answer_wind(d,q,move_id)
	if mode == "预定战位先占用": ready = ready and d.actor == q and pick(d,"play","M1-04","防守区 3")
	if spent: ready = ready and d.actor == p and pick(d,"play",mat,"攻击区 1")
	if broken or shifted:
		var number := size if broken else 1
		ready = ready and d.actor == p and pick(d,"play","M2-89","破坏法力石%d ·"%number) and pick(d,"play","M2-89","攻击区3")
	var menu := []
	var words := [c(mat).card_name,"不发动" if mode == "雨云兽放弃" else "牧鹰少女"]
	var settled := finish_steps(d,words,menu)
	var changed := not forbidden and not cancelled and not broken and not spent
	var moved := changed and mode not in ["战魂先回手","预定战位先占用"]
	var drawn := int(changed)+int(mode == "雨云兽")
	var idx := s.stone_index(p,serial)
	var ok: bool = prep and settled and ((not first) if forbidden else ready)
	ok = ok and s.deck[p].size() == 3-drawn and (c("P2-05") in s.hand[p]) == changed
	ok = ok and (c(old) in s.removed[p]) == (changed and extra) and (c(old) in s.hand[p]) == ((changed and not extra) or old == mat)
	ok = ok and (c(mat) in s.hand[p]) == (not changed and not spent)
	if broken: ok = ok and idx == -1 and c(old) in s.graveyard[p]
	else: ok = ok and idx >= 0 and s.stones[p][idx] == c(mat if changed else old)
	if victim: ok = ok and victim.current_zone == (dest if moved else source) and victim.slot_index == (2 if moved else 0)
	if rain: ok = ok and (locate(s,p,"M1-60") != null) == (mode == "雨云兽") and has_label(menu,"不发动")
	if spent: ok = ok and locate(s,p,mat) != null
	if mode == "选第二张": ok = ok and c("M1-39") in s.hand[p]
	if mode == "战魂先回手": ok = ok and c(move_id) in s.hand[q]
	if mode == "预定战位先占用": ok = ok and s.boards[q].defense_slots[2] == locate(s,q,"M1-04") and locate(s,q,"M1-04") != null
	if broken or shifted: ok = ok and locate(s,p,"M2-40") != null
	check(p,id+" "+mode,ok,[prep,first,ready,settled,idx,names(s.hand[p]),names(s.graveyard[p]),names(s.removed[p]),s.deck[p].size(),menu.slice(0,2)])
	d.dispose()

## KS-86 实卡写行动阶段结束。M3-90 和 S11-A19 写回合结束。分别采样，避免最终都在墓地就误判。
func rampage_case(p: int,id: String,mode: String) -> void:
	var q := 1-p
	var away := mode == "对方回合"
	var d := duel(q if away else p)
	var s := d.s
	var turn := s.current_turn
	var mat: String = {"只有载具":"M1-23","虔诚":"M1-69"}.get(mode,"M1-39")
	var owner := q if mode == "只有对方" else p
	var u := unit(s,owner,mat,0,DEF if mode == "防守区" else ATK)
	u.entered_turn = turn-1
	var base := u.current_ap
	var denied := mode in ["缺风","总费不足","只有对方","只有载具"]
	var missed := mode in ["先回手","先破坏"]
	var shift := mode == "转法力区"
	var reenter := mode == "回手再进场"
	if mode == "恰好三费": mana(s,p,["MS-WIND","MS-WIND","MS-FIRE"])
	if mode == "缺风": mana(s,p,["MS-WIND","MS-EARTH","MS-FIRE"])
	if mode == "总费不足": mana(s,p,["MS-WIND","MS-WIND"])
	s.hand[p] = [c(id)]
	# 保留一张瞬间，结束阶段自由时机才不会被自动跳过。
	s.hand[q] = [c("M1-04")]
	if away:
		s.hand[q].append(c("M1-04"))
		s.hand[p].append(c("M1-112"))
	if missed: s.hand[q].append(c("G2-249" if mode == "先破坏" else "M1-112"))
	if reenter: s.hand[p].append(c("M1-112"))
	if shift: s.hand[p].append(c("M1-123"))
	d.advance()
	var setup := not away or (pick(d,"play","M1-04","攻击区 1") and d.actor == p and not options_for(d,"play","M1-112").is_empty())
	var labels := options_for(d,"play",id)
	var fired := setup and pick(d,"play",id)
	var ready := fired
	if missed: ready = fired and d.actor == q and pick(d,"play","G2-249" if mode == "先破坏" else "M1-112",c(mat).card_name)
	var menu := []
	var settled := finish_steps(d,[c(mat).card_name,"不发动"],menu)
	var immediate: bool = locate(s,owner,mat) == u
	var ap := u.current_ap
	var boosted := not denied and not missed and mode != "虔诚"
	var ok: bool = setup and settled and ((not fired) if denied else ready)
	ok = ok and immediate == (not missed) and ap == base+5*int(boosted)
	if reenter:
		ready = pick(d,"play","M1-112",c(mat).card_name) and drain(d) and pick(d,"play",mat,"攻击区 1") and drain(d)
		ready = ready and locate(s,p,mat) != u and locate(s,p,mat) != null and locate(s,p,mat).current_ap == base
	if shift: ready = pick(d,"play","M1-123",c(mat).card_name) and drain(d) and c(mat) in s.stones[p]
	if mode == "转防守区": ready = pick(d,"move",mat,"防守区 2") and drain(d) and u.current_zone == DEF
	var window := pick(d,"end") and d.prompt == "回合结束响应" and s.current_turn == turn
	var early: bool = c(mat) in s.graveyard[owner]
	var ends := boosted and not reenter
	var early_expected := mode == "先破坏" or (ends and id == "KS-86")
	var ended := window and drain(d,["不发动"]) and s.current_turn == turn+1
	var dead: bool = c(mat) in s.graveyard[owner]
	ok = ok and (ready or denied) and ended and early == early_expected and dead == (ends or mode == "先破坏")
	if missed: ok = ok and (c(mat) in s.hand[p]) == (mode == "先回手")
	if reenter or denied or mode == "虔诚": ok = ok and locate(s,owner,mat) != null
	if shift: ok = ok and c(mat) not in s.stones[p] and s.deck[p].size() == 9
	check(p,id+" "+mode,ok,[setup,fired,settled,ready,immediate,base,ap,window,early,ended,dead,c(id).is_instant,labels.slice(0,1),menu.slice(0,1)])
	d.dispose()

func fill_except_one(s: GameState,p: int) -> void:
	for i in 3: unit(s,p,"P2-04",i)
	for i in 2: unit(s,p,"P2-04",i,DEF)

## 战神之风的手牌候选在结算时重查。防御力、特征、场上唯一、入场及抽牌分别验证。
func war_case(p: int,id: String,mode: String) -> void:
	var q := 1-p
	var away := mode == "对方回合"
	var d := duel(q if away else p)
	var s := d.s
	var mat: String = {"三防战士":"M1-40","四防豪杰":"M1-12","三防豪杰":"M1-14","五防战士":"M2-25",
		"错特征":"M1-04","场上唯一":"M1-14","候选换成另一张":"M1-40"}.get(mode,"M1-39")
	var retry := mode in ["同印再用","异印再用"]
	var again := id if mode == "同印再用" else ("G2-255" if id == "M2-111" else "M2-111")
	var block := mode in ["错特征","五防战士","没有手牌","三费","战区满","场上唯一"]
	var last := mode in ["仅剩一格","最后一格被占"]
	var steal := mode in ["候选先用掉","候选换成另一张"]
	var placed := not block and mode not in ["最后一格被占","候选先用掉"]
	var active := mode != "没有手牌"
	s.deck[p] = [c("P2-05"),c("P2-76")]
	s.hand[p] = [c(id)]
	if active: s.hand[p].append(c(mat))
	if retry: s.hand[p].append_array([c(again),c("M1-40")])
	if mode == "三费": mana(s,p,["MS-EARTH","MS-WIND","MS-FIRE"])
	if mode == "四费": mana(s,p,["MS-EARTH","MS-WIND","MS-FIRE","MS-WATER"])
	if mode == "战区满": pack_board(s,p)
	if mode == "场上唯一": unit(s,p,mat)
	if last: fill_except_one(s,p)
	if mode == "最后一格被占": s.hand[p].append(c("M1-04"))
	if mode == "候选换成另一张": s.hand[p].append(c("M1-39"))
	if mode == "两张选后一张": s.hand[p].insert(1,c("M1-40"))
	if away: s.hand[q] = [c("M1-04")]
	d.advance()
	var ready := not away or (pick(d,"play","M1-04","攻击区 1") and d.actor == p)
	var fired := ready and pick(d,"play",id)
	if mode == "最后一格被占": ready = fired and d.actor == p and pick(d,"play","M1-04","防守区 3")
	if steal: ready = fired and d.actor == p and pick(d,"play","M1-39","攻击区 1")
	if mode == "两张选后一张": ready = fired and s.hand[p].has(c("M1-40"))
	var menu := []
	var defense := last or mode == "防守区"
	var seat := "防守区3" if defense else "攻击区2"
	var settled := finish_steps(d,[c(mat).card_name+" · "+seat,"不发动"],menu)
	var ok: bool = ready and fired != block and settled and (c(id) in s.graveyard[p]) == fired
	ok = ok and s.deck[p].size() == 2-int(placed) and (c("P2-05") in s.hand[p]) == placed
	if placed:
		var u := locate(s,p,mat)
		ok = ok and u != null and u.current_zone == (DEF if defense else ATK) and u.slot_index == (2 if defense else 1)
	if steal: ok = ok and locate(s,p,"M1-39") != null and locate(s,p,"M1-39").slot_index == 0
	if mode == "最后一格被占": ok = ok and c(mat) in s.hand[p] and locate(s,p,"M1-04") != null
	if retry: ok = ok and c(again) in s.hand[p] and c("M1-40") in s.hand[p] and options_for(d,"play",again).is_empty()
	if mode == "两张选后一张": ok = ok and c("M1-40") in s.hand[p] and not locate(s,p,"M1-40")
	if block: ok = ok and c(id) in s.hand[p]
	check(p,id+" "+mode,ok,[ready,fired,settled,names(s.hand[p]),names(s.boards[p].face_up_units()),s.deck[p].size(),menu.slice(0,1)])
	d.dispose()

## 两张不同的战魂。记录宣言时选项和结算后各自的攻击力，检查是否错误地拆成两个对象。
func rampage_pair(p: int,id: String,second: bool) -> void:
	var d := duel(p)
	var s := d.s
	var a := unit(s,p,"M1-39")
	var b := unit(s,p,"P2-24",1)
	var original := [a.current_ap,b.current_ap]
	s.hand[p] = [c(id)]
	s.hand[1-p] = [c("M1-04")]
	d.advance()
	var name := "蟹将" if second else "独角"
	var labels := options_for(d,"play",id)
	var specified := pick(d,"play",id,name)
	var fired := specified or pick(d,"play",id)
	var menu := []
	var done := finish_steps(d,[name],menu)
	var powers := [a.current_ap,b.current_ap]
	var board := names(s.boards[p].face_up_units())
	var ok: bool = specified and fired and done and board.size() == 2 and powers == [original[0]+(0 if second else 5),original[1]+(5 if second else 0)]
	var window := pick(d,"end") and d.prompt == "回合结束响应"
	var dead := b if second else a
	var kept := a if second else b
	ok = ok and window and (dead.card_data in s.graveyard[p]) == (id == "KS-86")
	var ended := window and drain(d)
	ok = ok and ended and dead.card_data in s.graveyard[p] and locate(s,p,kept.card_data.id) == kept
	check(p,id+" 双目标选"+name,ok,[specified,fired,done,original,powers,board,names(s.graveyard[p]),labels,menu.slice(0,2)])
	d.dispose()

func rampage_end_response(p: int,id: String) -> void:
	var d := duel(p)
	var s := d.s
	var turn := s.current_turn
	var chosen := unit(s,p,"M1-39")
	var kept := unit(s,p,"M1-39",1)
	var base := chosen.current_ap
	s.used[kept] = true
	s.hand[p] = [c(id)]
	s.hand[1-p] = [c("M1-04")]
	d.advance()
	var fired := pick(d,"end") and d.prompt == "回合结束响应" and pick(d,"play",id,"我方攻1")
	var boosted := fired and pick(d,"pass") and chosen.current_ap == base+5 and s.current_turn == turn
	var passed := boosted and drain(d) and s.current_turn == turn+1 and not s.used.has(kept)
	var action_end := id == "KS-86"
	var survived: bool = s.boards[p].attack_slots[0] == chosen and chosen.current_ap == base
	var ok: bool = passed and survived == action_end and s.boards[p].attack_slots[1] == kept
	if action_end:
		ok = ok and pick(d,"end") and d.prompt == "回合结束响应"
	ok = ok and s.boards[p].attack_slots[0] == null and s.graveyard[p].count(chosen.card_data) == 1
	check(p,id+" 结束阶段响应",ok,[fired,boosted,passed,survived,names(s.graveyard[p])])
	d.dispose()

func rampage_forced_end(p: int) -> void:
	var d := duel(p)
	var s := d.s
	var chosen := unit(s,p,"M1-39")
	var kept := unit(s,p,"M1-39",1)
	mana(s,p,["MS-WIND","MS-WIND","MS-FIRE","MS-EARTH","MS-DARK"])
	s.hand[p] = [c("KS-86"),c("G1-75")]
	s.hand[1-p] = [c("M1-04")]
	d.advance()
	var fired := pick(d,"play","KS-86","我方攻1") and drain(d)
	var forced := fired and pick(d,"play","G1-75") and pick(d,"pass") and d.prompt == "回合结束响应"
	var ok := forced and s.boards[p].attack_slots[0] == null and s.graveyard[p].count(chosen.card_data) == 1
	ok = ok and s.boards[p].attack_slots[1] == kept
	check(p,"KS-86 效果结束行动阶段",ok,[fired,forced,names(s.graveyard[p])])
	d.dispose()

## 831.1、911.3。对方使用中的免疫、彩虹庇护和圣域，与己方使用中的免疫分别检验。
func immune_link(p: int,id: String,mode: String) -> void:
	var self_target := mode == "己方战神之风"
	var q := p if self_target else 1-p
	var d := duel(q)
	var s := d.s
	var rainbow := mode in ["M2-87","G2-194","S8-81"]
	var wind := mode in ["M2-111","G2-255"] or self_target
	var show := mode == "S11-C00"
	var sanctuary := mode == "圣域"
	var target := "M1-98"
	if wind: target = "M2-111" if self_target else mode
	if show: target = "S11-C00"
	if sanctuary: target = "M2-112"
	var runes := [c("M4-76"),c("M4-77"),c("M4-83"),c("M4-84")]
	s.hand[q] = [c(target)]
	if wind: s.hand[q].append(c("M1-39"))
	if show: s.deck[q] = runes.duplicate()+[c("P2-05"),c("P2-76")]
	if rainbow: assert(s.boards[q].place_magic(c(mode),0))
	s.hand[p].append_array([c(id),c("M1-04")])
	s.deck[p] = [c("M1-65"),c("M1-03"),c("M1-19"),c("M1-44"),c("M1-15"),c("M1-69"),c("M1-71")]
	d.advance()
	var fired := pick(d,"play",target,"对手" if target == "M1-98" else "")
	var ready: bool = fired and d.actor == p and s.effect_chain.items.size() == 1
	var offered := ready and has_label(options_for(d,"play",id),c(target).card_name)
	var tried := offered and pick(d,"play",id,c(target).card_name)
	var menu := []
	var settled := finish_steps(d,["菲薄天使","第1张","攻击区1","不发动"],menu)
	var allowed := mode == "火球术" or self_target
	var exile := id in ["G1-56","ST-48"]
	var inspect := id in ["M1-130","G2-216"]
	var ok: bool = ready and offered == allowed and tried == allowed and settled
	ok = ok and (c(id) in s.hand[p]) != allowed and (c(id) in s.graveyard[p]) == allowed
	ok = ok and (c(target) in s.removed[q]) == (allowed and exile)
	ok = ok and (c("M1-69") in s.hand[p]) == (allowed and inspect)
	if wind:
		ok = ok and (locate(s,q,"M1-39") != null) != allowed and (c("M1-39") in s.hand[q]) == allowed
		if not self_target: ok = ok and s.deck[q].size() == 9 and c("M1-04") in s.hand[q]
	if show: ok = ok and runes.all(func(card: CardData) -> bool: return card in s.hand[q])
	if sanctuary: ok = ok and c(target) in s.boards[q].magic_slots
	if target == "M1-98": ok = ok and s.player_hp[p] == (27 if rainbow else 30)
	check(p,id+" "+mode,ok,[fired,ready,offered,tried,settled,names(s.hand[p]),names(s.hand[q]),names(s.boards[q].face_up_units()),s.player_hp[p],s.deck[q].size(),menu.slice(0,1)])
	d.dispose()

## 对方先用火球术，本方合法入链反制，对方再连锁彩虹庇护。核查结算时取得的免疫。
func late_rainbow(p: int,id: String,shield: String,hit: bool) -> void:
	var q := 1-p
	var d := duel(q)
	var s := d.s
	var inspect := id in ["M1-130","G2-216"]
	s.hand[q] = [c("M1-98"),c(shield)]
	# 保留响应动作，方便在自动让过前验证三张牌均已入链。
	s.hand[p] = [c(id),c("M1-04")]
	var deck := [c("M1-65"),c("M1-03"),c("M1-19"),c("M1-44"),c("M1-15"),c("M1-69" if hit else "M1-08"),c("M1-71")]
	s.deck[p] = deck.duplicate()
	d.advance()
	var fired := pick(d,"play","M1-98","对手")
	var counter := fired and d.actor == p and pick(d,"play",id,"火球术")
	var covered: bool = counter and d.actor == q and pick(d,"play",shield) and s.effect_chain.items.size() == 3
	var menu := []
	var settled := finish_steps(d,["菲薄天使","第1张"],menu)
	var ok: bool = covered and settled and c(shield) in s.boards[q].magic_slots
	ok = ok and s.player_hp[p] == 27 and c("M1-98") in s.graveyard[q] and c(id) in s.graveyard[p]
	ok = ok and c("M1-98") not in s.removed[q] and c(id) not in s.hand[p]
	# 303.4.b、303.5.b。只丢失使用中的魔法对象时，检视、展示入手和回底仍结算。
	ok = ok and (c("M1-69") in s.hand[p]) == (inspect and hit)
	var expected_deck := [deck[6]] + deck.slice(0,5 if hit else 6) if inspect else deck
	var expected_shown := ["M1-69"] if inspect and hit else []
	ok = ok and s.deck[p] == expected_deck and displayed(d,q,p) == expected_shown and displayed(d,-1,p) == expected_shown
	check(p,id+" 后发"+shield+(("命中" if hit else "未命中") if inspect else ""),ok,[fired,counter,covered,settled,c(shield) in s.boards[q].magic_slots,s.player_hp[p],names(s.hand[p]),names(s.graveyard[p]),names(s.graveyard[q]),names(s.deck[p]),displayed(d,q,p)])
	d.dispose()

## 909.1、909.2。再留一张合法目标，区分「回合唯一」和没有可选战魂。
func rampage_limit(p: int,id: String,again: String,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var counter := mode == "谴责反制后"
	var pending := mode == "同一连锁"
	unit(s,p,"M1-39")
	unit(s,p,"P2-24",1)
	s.hand[p] = [c(id),c(again),c("M1-04")]
	if counter: s.hand[1-p] = [c("G1-55")]
	d.advance()
	var fired := pick(d,"play",id)
	var ready := fired
	if counter: ready = fired and d.actor == 1-p and pick(d,"play","G1-55","暴行")
	if pending:
		ready = ready and d.actor == p and s.effect_chain.items.size() == 1 and not options_for(d,"play","M1-04").is_empty()
	else:
		ready = ready and drain(d,["独角"]) and c(id) in s.graveyard[p]
		if counter: ready = ready and c("G1-55") in s.graveyard[1-p] and s.boards[p].face_up_units().size() == 2
	var valid: bool = ready and d.actor == p and c(again) in s.hand[p] and not s.boards[p].face_up_units().is_empty()
	var offered := valid and not options_for(d,"play",again).is_empty()
	var tried := offered and pick(d,"play",again)
	var settled := drain(d,["独角"])
	var ok: bool = valid and settled and offered == counter and tried == counter
	ok = ok and (c(again) in s.hand[p]) != counter
	if counter: ok = ok and s.graveyard[p].count(c(again)) == (2 if again == id else 1)
	check(p,id+" "+mode+again,ok,[valid,offered,tried,settled,c(id).is_round_unique,c(again).is_round_unique,names(s.hand[p]),names(s.graveyard[p])])
	d.dispose()
