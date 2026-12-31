extends "res://tools/audit_then_journey.gd"

## 规则 303、806、807、812、813 和 826。按印号指定公开目标，进入结算后才展开牌顶。
const SOUL := ["M2-106","G2-252"]
const SPELL := ["M2-107","G2-254"]
const GRAVE := ["M3-101","G2-251"]
const BATTLE := ["M2-97","G2-218","G2-197"]
const ORDER := ["G2-197","G2-198"]
const IGNORE := ["不发动","放弃"]

func run() -> void:
	CardDatabase.initialize()
	seed(82614)
	for p in 2:
		for id: String in SOUL+SPELL+GRAVE+BATTLE+["G2-198"]:
			for mode: String in ["首张","末张","少一张","只剩一张","没找到","范围外","逆序回底","改选第二张","同印后张","目标离开"]:
				inspect_top(p,id,mode)
			if id in BATTLE or id == "G2-198": inspect_top(p,id,"空暝")
			if id in GRAVE or id == "G2-198":
				for mode: String in ["取走所选","移走另一张","前张离开"]:
					inspect_top(p,id,mode)
		for id: String in BATTLE:
			for own: bool in [false,true]:
				for vehicle: bool in [false,true]:
					for stage: String in ["before","first","second"]:
						combat_menu(p,id,own,vehicle,stage)

		for id: String in ["M2-12","G2-47"]:
			for mode: String in ["第一张魔法","第二张魔法","两张魔法","同印魔法","无魔法","仅余魔法","仅余战魂","目标回手","来源回手","展示规则"]:
				elder(p,id,mode)
		for id: String in ["M3-37","G2-68","M3-36","G2-67"]:
			for mode: String in ["找到娘娘","首张娘娘","多张妖精","展示规则","放弃"]:
				ladies(p,id,mode)
		for id: String in ["M2-07","G2-17"]:
			for mode: String in ["舍一张","舍两张","同印后张","仅余四张","放弃"]:
				assassin(p,id,mode)

		for id: String in ["M2-47","G2-115","M2-92","G2-205"]:
			for mode: String in ["命中","无符合","展示规则","放弃"]:
				reveal_top(p,id,mode)
		for id: String in ["M2-47","G2-115"]:
			for mode: String in ["放置","异特征","满场","最后一格被占","来源回手"]:
				child(p,id,mode)
		for id: String in ["M2-48","G2-120"]:
			for mode: String in ["手牌","额外","放弃","无神键"]:
				knight(p,id,mode)
		for id: String in ["M12-29","SP-95","SP-119"]:
			for own: bool in [false,true]:
				for vehicle: bool in [false,true]:
					for stage: String in ["before","first","second"]:
						combat_skill(p,id,own,vehicle,stage)
		for id: String in ["M3-37","G2-68"]:
			for mode: String in ["无妖精","一张妖精","两张妖精","三张妖精","末张娘娘"]:
				lady_stop(p,id,mode)
	print("THEN INSPECTION ",checked," 差异 ",failed)
	quit(2 if checked != 558 else (1 if failed else 0))

func wait_for_window(d: Duel,p: int,stage: String) -> bool:
	for step in 15:
		if d.actor == p and d.s.pending_combat.get("stage","") == stage and d.s.effect_chain.items.is_empty(): return true
		if not pick(d,"pass"): return false
	return false

func offer_labels(d: Duel,id: String,kind: String = "play") -> Array:
	var out := []
	for a: Dictionary in d.view(d.actor).actions:
		if a.kind == kind and a.get("id","") == id: out.append(a.text)
	return out

func has_word(labels: Array,word: String) -> bool:
	for label: String in labels:
		if word in label: return true
	return false

## 单独核对开放时机与攻守对象。不只检查按钮，还试用提前出现的选项。
func combat_menu(p: int,id: String,own: bool,vehicle: bool,stage: String) -> void:
	var active := p if own else 1-p
	var d := duel(active)
	var s := d.s
	var attacker := unit(s,active,"M1-23" if vehicle else "P2-24")
	var defender := unit(s,1-active,"M1-65",0,DEF)
	s.hand[p] = [c(id)]
	s.deck[p] = [c("M1-67"),c("M1-03"),c("M1-08"),c("M1-15"),c("M1-17"),c("P2-05"),c("P2-76")]
	d.advance()
	var ready := pick(d,"attack",attacker.card_data.id,"神眷骑士") and wait_for_window(d,p,stage)
	var labels := offer_labels(d,id)
	var can_attack := stage == "second" and (id != "G2-197" or (not own and not vehicle))
	var can_defend := stage == "second" and (id == "G2-218" or (id == "G2-197" and own))
	var ok := ready and has_word(labels,attacker.card_data.card_name) == can_attack and has_word(labels,defender.card_data.card_name) == can_defend
	var chosen := defender if can_defend else attacker
	var fired := ready and not labels.is_empty() and pick(d,"play",id,chosen.card_data.card_name if stage == "second" else "")
	var settled := drain(d,IGNORE)
	ok = ok and settled and fired == (can_attack or can_defend)
	if fired and stage == "second":
		if id == "G2-197": ok = ok and chosen.card_data == s.deck[1-p].back() and not s.boards[1-p].allows_unit(chosen.card_data)
		else: ok = ok and chosen.card_data in s.hand[chosen.owner_id]
	var tag := str({"first":"时机一","before":"战斗前","second":"时机二"}[stage])+("我攻" if own else "敌攻")+("载具" if vehicle else "战魂")
	check(p,id+" "+tag,ok,[ready,labels,fired,settled,displayed(d,1-p,p)])
	d.dispose()

func declare_search(d: Duel,id: String,index: int) -> bool:
	if id in SOUL or id in BATTLE: return pick(d,"play",id,"蟹将")
	if id in SPELL: return pick(d,"play",id,"熔火封印")
	if id in GRAVE: return pick(d,"play",id,"对方墓地%d ·"%index) and pick(d,"play",id,"游龙剑侍")
	return pick(d,"play",id,"跳雷") and pick(d,"play",id,"墓地%d ·"%index)

func interrupt_search(d: Duel,q: int,id: String,index: int) -> bool:
	if d.actor != q or d.s.effect_chain.items.size() != 1: return false
	if id in SOUL or id in BATTLE: return pick(d,"play","M1-112","蟹将")
	if id in SPELL: return pick(d,"play","G2-249","熔火封印")
	return pick(d,"play","M1-101","墓地%d "%index) and pick(d,"play","M1-101","蟹将")

## 检视期间同时检查对手和旁观席，只有实际加入手牌的一张可以展示。
func finish_search(d: Duel,p: int,cards: Array,chosen: Array,reverse: bool,which: int) -> bool:
	var private_ok := true
	for step in 40:
		var visible := chosen if not chosen.is_empty() and chosen[0] in d.s.hand[p] else []
		private_ok = private_ok and hidden(d,p,cards,visible)
		if finished(d): return private_ok
		var options := []
		for a: Dictionary in d.view(d.actor).actions:
			if a.kind == "choose": options.append(a.text)
		if has_word(options,"展示并加入手牌"):
			if not pick(d,"choose","","[%d]"%which): return false
		elif reverse and has_word(options,"放回卡组底"):
			if not pick(d,"choose","",options.back()): return false
		elif not proceed(d,IGNORE): return false
	return false

func inspect_top(p: int,id: String,mode: String) -> void:
	var q := 1-p
	var battle := id in BATTLE
	var d := duel(q if battle else p)
	var s := d.s
	var size := 6 if battle or id == "G2-198" else 4
	var ids := ["M1-03","M1-08","M1-19","M1-17","P2-05","P2-76","M1-05","M1-06"].slice(0,size+1)
	var good := "M1-67" if size == 6 else "M2-63"
	var pos := 0
	if mode == "少一张": ids.resize(size-1)
	if mode == "只剩一张": ids.resize(1)
	if mode == "范围外": pos = size
	if mode == "末张": pos = size-1
	if mode in ["改选第二张","同印后张"]:
		ids[0] = good if mode == "同印后张" else ("M1-69" if size == 6 else "M2-64")
		pos = 2
	if mode == "空暝": good = "SP-135"
	if mode != "没找到": ids[pos] = good
	var deck := []
	for code: String in ids: deck.append(c(code))
	var found := mode not in ["没找到","范围外"] and (mode != "空暝" or id in ORDER)
	var chosen := [c(good)] if found else []
	var rest := deck.slice(0,size)
	if found: rest.remove_at(pos)
	if mode == "逆序回底": rest.reverse()
	var expected := (deck.slice(size) if deck.size() > size else [])+rest
	var full := found and deck.size() >= size
	var twin := mode in ["取走所选","移走另一张","前张离开"]
	var answer := twin or mode == "目标离开"
	var lost := mode in ["取走所选","目标离开"]
	s.hand[p] = [c(id)]
	s.deck[p] = deck.duplicate()
	unit(s,q,"P2-24")
	if battle: unit(s,p,"M1-65",0,DEF)
	if id in SPELL: assert(s.boards[q].place_magic(c("M4-69"),0))
	if id in GRAVE or id == "G2-198":
		s.graveyard[q] = [c("M1-04"),c("M1-15")]
		if twin: s.graveyard[q].insert(1,c("M1-04"))
		if id == "G2-198": s.add_stone(q,c("M1-41"))
	if answer:
		var response := "M1-101" if id in GRAVE or id == "G2-198" else ("G2-249" if id in SPELL else "M1-112")
		s.hand[q] = [c(response)]
	d.advance()
	var ready := not battle or (pick(d,"attack","P2-24","神眷骑士") and wait_for_window(d,p,"second"))
	var fired := ready and hidden(d,p,deck,[]) and declare_search(d,id,2 if mode == "前张离开" else 1)
	var answered := fired and (not answer or interrupt_search(d,q,id,2 if mode == "移走另一张" else 1))
	var settled := finish_search(d,p,deck,chosen,mode == "逆序回底",pos+1)
	var seen := displayed(d,q,p)
	var search_ok: bool = settled and s.deck[p] == expected and s.hand[p] == chosen and seen == names(chosen) and displayed(d,-1,p) == seen
	var after := full and not lost
	var resolved := true
	if id in SOUL:
		resolved = (c("P2-24") in s.removed[q]) == after and (c("P2-24") in s.hand[q]) == lost
	elif id in SPELL:
		resolved = (c("M4-69") in s.removed[q]) == after and (c("M4-69") in s.graveyard[q]) == lost
	elif battle:
		if id == "G2-197":
			resolved = (c("P2-24") == s.deck[q].back()) == after and s.boards[q].forbidden_unit_names.has("蟹将") == after
		else: resolved = (c("P2-24") in s.hand[q]) == (after or lost)
		if lost: resolved = resolved and c("P2-24") in s.hand[q]
	elif id in GRAVE:
		resolved = (c("M1-04") in s.removed[q]) == after and (c("M1-15") in s.removed[q]) == full
	else:
		resolved = (c("M1-04") in s.stones[q]) == after and (c("M1-41") in s.graveyard[q]) == after
	if id in GRAVE or id == "G2-198":
		var left := 1+int(twin)-int(answer)-int(after)
		resolved = resolved and names(s.graveyard[q]).count("M1-04") == left and (locate(s,q,"M1-04") != null) == answer
	var ok := answered and search_ok and resolved and c(id) in s.graveyard[p]
	check(p,id+" "+mode,ok,[ready,fired,answered,settled,search_ok,resolved,seen,names(s.deck[p]),names(s.hand[p]),names(s.removed[q]),names(s.graveyard[q])])
	d.dispose()

## 「展示」须在选择或移区之前可见。后续送墓的牌变成公开牌，不能据此倒推展示过。
func public_window(d: Duel,p: int,shown: Array) -> bool:
	for viewer: int in [1-p,-1]:
		if displayed(d,viewer,p) != names(shown): return false
	return true

## 在操作者看到展示菜单的同一步，检查两份完整公开视图，不把事后送墓误计为展示。
func public_faces(d: Duel,p: int,shown: Array) -> Array:
	var counts := []
	for viewer: int in [1-p,-1]:
		var view := JSON.stringify(d.view(viewer))
		var count := 0
		for card: CardData in shown:
			if card.card_name in view or card.id in view: count += 1
		counts.append(count)
	return counts

func owner_window(d: Duel,p: int,shown: Array) -> bool:
	if d.actor != p: return false
	var titles := PackedStringArray()
	for card: CardData in shown: titles.append(card.card_name)
	return has_word(offer_labels(d,"","choose"),"展示 · "+"、".join(titles)+" · 继续")

func wait_for_reveal(d: Duel) -> bool:
	for step in 15:
		if has_word(offer_labels(d,"","choose"),"展示 · "): return true
		if not pick(d,"pass"): break
	return false

func elder(p: int,id: String,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var q := 1-p
	var source := unit(s,p,id)
	var target := unit(s,q,"P2-24")
	var top := [c("M4-69"),c("M1-03")]
	var pos := 0
	match mode:
		"第二张魔法":
			top.reverse()
			pos = 1
		"两张魔法":
			top[1] = c("M2-96")
			pos = 1
		"同印魔法":
			top[1] = top[0]
			pos = 1
		"无魔法":
			top[0] = c("M1-08")
			pos = -1
		"仅余魔法": top.pop_back()
		"仅余战魂":
			top.pop_front()
			pos = -1
		"展示规则": top[1] = c("M1-19")
	var short := top.size() < 2
	var tail := [] if short else [c("P2-05"),c("P2-76")]
	s.deck[p] = top+tail
	var hand := []
	var bottom := top.duplicate()
	if pos >= 0: hand.append(bottom.pop_at(pos))
	if mode in ["目标回手","来源回手"]: s.hand[q] = [c("M1-112")]
	d.advance()
	var fired := hidden(d,p,top,[]) and pick(d,"skill",id,"蟹将")
	if mode in ["目标回手","来源回手"]:
		fired = fired and d.actor == q and pick(d,"play","M1-112",source.card_data.card_name if mode == "来源回手" else "蟹将")
	var opened := fired and wait_for_reveal(d) and owner_window(d,p,top)
	var faces := public_faces(d,p,top)
	var visible := opened and public_window(d,p,top) and faces == [top.size(),top.size()]
	var menu := []
	var settled := finish_steps(d,["[%d]"%(pos+1)] if pos >= 0 else [],menu)
	if mode == "来源回手": hand.push_front(c(id))
	var damage := 3 if pos >= 0 and not short and mode != "目标回手" else 0
	var logic: bool = opened and settled and s.hand[p] == hand and s.deck[p] == tail+bottom and target.current_dp == 6-damage
	logic = logic and (target.card_data in s.hand[q]) == (mode == "目标回手") and s.deck[q].size() == (9 if mode == "展示规则" else 10)
	logic = logic and offer_labels(d,id,"skill").is_empty()
	check(p,id+" "+mode,logic and visible,["结算",logic,"本人",opened,"双方展示",visible,faces,displayed(d,q,p),names(s.hand[p]),names(s.deck[p]),target.current_dp,s.deck[q].size()])
	d.dispose()

func same_ids(cards: Array,expected: Array) -> bool:
	var a := names(cards)
	var b := names(expected)
	a.sort()
	b.sort()
	return a == b

## 云霄娘娘使用相同的展示入口，作不带「然后」的对照。
func ladies(p: int,id: String,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var two := id in ["M3-37","G2-68"]
	unit(s,p,id)
	s.hand[p] = [c("G2-249")]
	var lady := c("M3-36" if two else "M3-37")
	var shown := [c("M3-38"),lady]
	if mode == "首张娘娘": shown = [lady]
	if mode == "多张妖精": shown.insert(0,c("M3-57"))
	if mode == "展示规则": shown.insert(0,c("M1-19"))
	var tail := [c("M1-03"),c("P2-05"),c("P2-76"),c("M1-08")]
	var original := shown+tail
	s.deck[p] = original.duplicate()
	d.advance()
	var fired := pick(d,"play","G2-249",c(id).card_name)
	var decline := mode == "放弃"
	var accepted := fired and pick(d,"choose","","不发动" if decline else "依次展示")
	var opened := accepted and (decline or owner_window(d,p,shown))
	var faces := public_faces(d,p,shown)
	var count := 0 if decline else shown.size()
	var visible := opened and faces == [count,count] and public_window(d,p,[] if decline else shown) and hidden(d,p,tail,[])
	var settled := drain(d)
	var grave := [c(id),c("G2-249")]
	var pool := original.duplicate()
	var wanted := []
	if not decline:
		for card: CardData in shown:
			if "妖精" in card.subtypes and wanted.size() < (2 if two else 1):
				wanted.append(card)
				pool.erase(card)
	var logic := settled and opened and s.deck[1-p].size() == (9 if mode == "展示规则" else 10)
	if two:
		grave.append_array(wanted)
		logic = logic and same_ids(s.hand[p]+s.deck[p],pool) and s.hand[p].size() == (2 if wanted.size() == 2 else 0)
	else: logic = logic and same_ids(s.deck[p],pool) and s.hand[p] == wanted
	logic = logic and same_ids(s.graveyard[p],grave)
	if decline: logic = logic and s.deck[p] == original
	check(p,id+" "+mode,logic and visible,["结算",logic,"选择",opened,"双方展示",visible,faces,displayed(d,1-p,p),names(s.hand[p]),names(s.graveyard[p]),s.deck[1-p].size()])
	d.dispose()

## 832.1。已同意检视时选一至两张。检视不足五张时，不能舍弃或重排。
func assassin(p: int,id: String,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	unit(s,p,id)
	s.hand[p] = [c("G2-249")]
	var top := [c("M1-03"),c("M1-08"),c("M1-19"),c("P2-05"),c("P2-76")]
	if mode == "同印后张": top[3] = top[0]
	if mode == "仅余四张": top.pop_back()
	var tail := [] if mode == "仅余四张" else [c("M1-17")]
	s.deck[p] = top+tail
	d.advance()
	var ok := pick(d,"play","G2-249",c(id).card_name)
	var decline := mode == "放弃"
	var discard := [c(id),c("G2-249")]
	ok = ok and pick(d,"choose","","不发动" if decline else "检视我方卡组顶")
	if not decline:
		ok = ok and hidden(d,p,top+tail,[]) and pick(d,"choose","","继续")
	if not decline and top.size() == 5:
		var index := 3 if mode == "同印后张" else 0
		ok = ok and not has_word(offer_labels(d,"","choose"),"结束选择") and pick(d,"choose","","[%d]"%(index+1))
		discard.append(top.pop_at(index))
		if mode == "舍两张":
			ok = ok and pick(d,"choose","","[1]")
			discard.append(top.pop_front())
		else: ok = ok and pick(d,"choose","","结束选择")
		top.reverse()
	for step in 12:
		if finished(d): break
		var options := offer_labels(d,"","choose")
		if has_word(options,"放回卡组顶"):
			ok = ok and hidden(d,p,top+tail,discard)
			if not pick(d,"choose","",options.back()): break
		elif not proceed(d,[]): break
	ok = ok and finished(d) and public_window(d,p,[]) and s.deck[p] == top+tail and same_ids(s.graveyard[p],discard) and s.deck[1-p].size() == 10
	check(p,id+" "+mode,ok,[names(s.deck[p]),names(s.graveyard[p]),displayed(d,1-p,p),d.prompt])
	d.dispose()

func reveal_top(p: int,id: String,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var child_entry := id in ["M2-47","G2-115"]
	var shown := [c("M1-03"),c("M1-08"),c("M1-17"),c("M1-05"),c("M1-15")]
	if child_entry:
		shown.append(c("P2-05"))
		s.hand[p] = [c(id)]
	else:
		assert(s.boards[p].place_magic(c(id),0))
		unit(s,p,"M2-38")
		s.hand[p] = [c("G2-249")]
	var decline := mode == "放弃"
	var wanted := []
	if mode != "无符合":
		wanted.append(c("M1-65" if child_entry else "M1-112"))
		shown[1] = wanted[0]
		if child_entry:
			wanted.append(c("M2-48"))
			shown[4] = wanted[1]
	if mode == "展示规则": shown[2] = c("M1-19")
	if decline: wanted.clear()
	var top := shown+[c("P2-76")]
	s.deck[p] = top.duplicate()
	d.advance()
	var fired := pick(d,"play",id,"攻击区 1") if child_entry else pick(d,"play","G2-249","爱丽丝之种")
	var accepted := fired and pick(d,"choose","","不发动" if decline else "展示")
	var opened := accepted and (decline or owner_window(d,p,shown))
	var faces := public_faces(d,p,shown)
	var count := 0 if decline else shown.size()
	var visible := opened and faces == [count,count] and public_window(d,p,[] if decline else shown) and hidden(d,p,[c("P2-76")],[])
	var settled := drain(d,["展示并加入","加入手牌"])
	var logic := settled and opened and same_ids(s.deck[p]+s.hand[p],top) and same_ids(s.hand[p],wanted)
	logic = logic and s.deck[1-p].size() == (9 if mode == "展示规则" else 10)
	if decline: logic = logic and s.deck[p] == top
	check(p,id+" "+mode,logic and visible,["结算",logic,"选择",opened,"双方展示",visible,faces,displayed(d,1-p,p),names(s.hand[p]),d.prompt])
	d.dispose()

func child(p: int,id: String,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	unit(s,p,id)
	s.hand[p] = [c("M1-04" if mode == "异特征" else "M1-65")]
	if mode == "满场": pack_board(s,p)
	if mode == "最后一格被占":
		for i in 3: unit(s,p,"M1-04",i,DEF)
		unit(s,p,"M1-04",1)
		s.hand[p].append(c("P1-41"))
	if mode == "来源回手": s.hand[1-p] = [c("M1-112")]
	d.advance()
	var fired := pick(d,"skill",id,"放置手牌神眷")
	var ok := fired == (mode not in ["异特征","满场"])
	if mode == "最后一格被占": ok = ok and d.actor == p and pick(d,"play","P1-41","攻击区 3")
	if mode == "来源回手": ok = ok and d.actor == 1-p and pick(d,"play","M1-112","圣童")
	var settled := drain(d,["神眷骑士"])
	var active := mode in ["放置","来源回手"]
	ok = ok and settled and (locate(s,p,id) == null) == active and (locate(s,p,"M1-65") != null) == active
	ok = ok and names(s.hand[p]) == ([id] if active else ["M1-04" if mode == "异特征" else "M1-65"])
	check(p,id+" "+mode,ok,[fired,settled,names(s.hand[p]),names(s.boards[p].face_up_units())])
	d.dispose()

func knight(p: int,id: String,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	s.hand[p] = [c(id)]
	if mode == "额外": s.extra_deck[p] = [c("SP-154"),c("M2-93")]
	elif mode != "无神键": s.hand[p].append(c("M2-93"))
	s.deck[p] = [c("P2-05"),c("P2-76"),c("M1-08")]
	d.advance()
	var fired := pick(d,"play",id,"攻击区 1")
	var menu := []
	var settled := finish_steps(d,IGNORE if mode == "放弃" else ["神键"],menu)
	var active := mode in ["手牌","额外"]
	var host := locate(s,p,id)
	var ok := fired and settled and host != null and host.attached_enchantments.size() == int(active)
	if active:
		ok = ok and host.attached_enchantments[0].card.id == "M2-93" and names(s.hand[p]) == ["P2-05","P2-76"] and names(s.deck[p]) == ["M1-08"]
	else:
		ok = ok and s.deck[p].size() == 3 and names(s.hand[p]) == (["M2-93"] if mode == "放弃" else [])
	if mode == "额外": ok = ok and names(s.extra_deck[p]) == ["SP-154"]
	check(p,id+" "+mode,ok,[fired,settled,names(s.hand[p]),names(s.deck[p]),menu.slice(0,2)])
	d.dispose()

## 和罪害裁决同时机的三种起动。维多利亚的殖民选项与战斗伤害分开统计。
func combat_skill(p: int,id: String,own: bool,vehicle: bool,stage: String) -> void:
	var active := p if own else 1-p
	var d := duel(active)
	var s := d.s
	var attacker := unit(s,active,"M1-23" if vehicle else "P2-24")
	var defender := unit(s,1-active,"M1-65",0,DEF)
	if id == "SP-119": assert(s.boards[p].place_magic(c(id),0))
	else: unit(s,p,id,1,ATK)
	if id == "M12-29": s.graveyard[p] = [c("M1-127")]
	d.advance()
	var ready := pick(d,"attack",attacker.card_data.id,"神眷骑士") and wait_for_window(d,p,stage)
	var labels := []
	for label: String in offer_labels(d,id,"skill"):
		if "火焰伤害" in label: labels.append(label)
	var can_attack := stage == "second" and (id == "SP-95" or (not vehicle and (id == "M12-29" or not own)))
	var can_defend := stage == "second" and id != "SP-119"
	var ok := ready and has_word(labels,attacker.card_data.card_name) == can_attack and has_word(labels,defender.card_data.card_name) == can_defend
	var fired := ready and not labels.is_empty() and pick(d,"skill",id,labels[0])
	var settled := drain(d,IGNORE)
	ok = ok and settled and fired == (can_attack or can_defend)
	if id == "M12-29": ok = ok and (c("M1-127") in s.removed[p]) == fired
	var tag := str({"first":"时机一","before":"战斗前","second":"时机二"}[stage])+("我攻" if own else "敌攻")+("载具" if vehicle else "战魂")
	check(p,id+" "+tag,ok,[ready,labels,fired,settled,names(s.removed[p])])
	d.dispose()

## 2026-12-31 裁定。未展示到「娘娘」时不能舍弃妖精或抽牌。公开展示另在 ladies 检查。
func lady_stop(p: int,id: String,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	unit(s,p,id)
	s.hand[p] = [c("G2-249")]
	var cards := [c("M3-38"),c("M1-03"),c("M3-57"),c("P2-76"),c("M1-65")]
	var hit := mode == "末张娘娘"
	if mode == "无妖精": cards[0] = c("M1-04")
	if mode in ["无妖精","一张妖精"] or hit: cards[2] = c("M1-08")
	if mode == "三张妖精": cards[3] = c("M3-38")
	if hit: cards[4] = c("M3-36")
	s.deck[p] = cards.duplicate()
	d.advance()
	var fired := pick(d,"play","G2-249",c(id).card_name)
	var opened := fired and pick(d,"choose","","依次展示")
	var menu := []
	var settled := finish_steps(d,["舍弃"],menu)
	var offered := has_word(menu,"舍弃 · ")
	var grave := [c(id),c("G2-249")]
	var pool := cards.duplicate()
	if hit:
		grave.append_array([c("M3-38"),c("M3-36")])
		pool.erase(c("M3-38"))
		pool.erase(c("M3-36"))
	var ok := opened and settled and offered == hit and same_ids(s.graveyard[p],grave)
	ok = ok and s.hand[p].size() == (2 if hit else 0) and same_ids(s.hand[p]+s.deck[p],pool)
	check(p,id+" "+("命中" if hit else "未命中")+mode,ok,["发动",opened,"结算",settled,"可舍弃",offered,"手牌",names(s.hand[p]),"墓地",names(s.graveyard[p]),"牌库",names(s.deck[p])])
	d.dispose()
