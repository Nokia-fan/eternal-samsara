extends "res://tools/audit_then_journey.gd"

## 神键回手、墓地结界和法力区移动。每次用联机裁判的实际菜单完成选择。
const Field := preload("res://core/FieldMagic.gd")
const Galaxy := preload("res://core/GalaxyExtra.gd")
const Groups := preload("res://core/VehicleGroups.gd")
const KEY_PRINTS := ["M2-93","M2-94","M2-95","M3-95","G2-211","G2-212","G2-213","G2-214"]
const SKIP := ["不发动","放弃"]

func run() -> void:
	CardDatabase.initialize()
	seed(82613)
	for p in 2:
		for id: String in ["M2-96","G2-215"]:
			for key: String in KEY_PRINTS:
				for mode: String in ["主卡场上","主卡墓地","额外场上","额外墓地"]:
					overload(p,id,key,mode)
			for mode: String in ["主卡两区","额外两区","主卡宿主回手","额外宿主回手","主卡目标回手","额外目标回手"]:
				overload(p,id,"M2-93",mode)

		for key: String in KEY_PRINTS:
			for extra: bool in [false,true]:
				for destroy: bool in [false,true]: key_host(p,key,extra,destroy)
		for id: String in ["M1-107","G2-177","M3-78","M3-107"]:
			for mode: String in ["正常","同印第二张"]:
				grave_target(p,id,mode,"")
			for spell: String in ["G1-53","GT-156"]:
				for mode: String in ["唯一副本","取走所选","取走另一张","前张被取走"]:
					grave_target(p,id,mode,spell)

		for id: String in ["M1-80","M1-81","M1-82","M1-149","M2-45","G2-97","G2-99","G2-100","G2-101","G2-109"]:
			for mode: String in ["原位","防守区","满场原位","非圣骸","场上唯一","来源回手","取走所选","取走另一张"]:
				pilot(p,id,mode)
		for id: String in ["M1-38","G2-83"]:
			for mode: String in ["战魂","载具","异特征","满场","占位","空卡组","取走所选","取走另一张"]:
				jaw(p,id,mode)
		for id: String in ["M1-41","G2-86","M1-42","G2-85"]:
			for mode: String in ["发动","差一张","满场","防守目标","占位","目标回手","先破石","取消"]:
				sand(p,id,mode)
		for id: String in ["M1-127","G2-202"]:
			for mode: String in ["战魂","载具","缺地","无候选","先破石","破坏另一石"]:
				renew(p,id,mode)

		for id: String in ["M3-78","M3-107"]:
			var modes := ["两张","逆序","同印两张","取走第一张","取走第二张","取消选择","费用不足"]
			if id == "M3-78": modes += ["额外在前","额外在后","先破第一石","先破第二石","破坏未选石"]
			for mode: String in modes: multi_target(p,id,mode)
	print("THEN ZONES ",checked," 差异 ",failed)
	quit(2 if checked != 614 else (1 if failed else 0))

func same_cards(pool: Array,ids: Array) -> bool:
	var actual := names(pool)
	var expected := ids.duplicate()
	actual.sort()
	expected.sort()
	return actual == expected

func in_chain(d: Duel,p: int) -> bool:
	return d.actor == p and d.s.effect_chain.is_open and d.s.effect_chain.items.size() == 1

func cast_keys(d: Duel,id: String,picks: Array) -> bool:
	if not pick(d,"play",id,"X=%d ·"%picks.size()): return false
	for word: String in picks:
		if not pick(d,"play",id,word): return false
	return pick(d,"play",id,"蟹将")

## SP-154 下全套神键来自额外卡组，按正常使用路径记录来源。墓地样本先结界，再用 Moon Moves 破坏神键。
func overload(p: int,id: String,key: String,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var q := 1-p
	var extra := mode.begins_with("额外")
	var pair := "两区" in mode
	var grave := "墓地" in mode or pair
	var lost := "宿主" in mode
	var bounce := "目标" in mode
	unit(s,p,"M1-65")
	if pair: unit(s,p,"M1-65",1)
	var victim := unit(s,q,"P2-24")
	s.hand[p] = [c(id)]
	if grave: s.hand[p].append(c("G2-249"))
	if extra: s.extra_deck[p] = [c("SP-154")]
	if lost or bounce: s.hand[q] = [c("M1-112")]
	var keys := [key]
	if pair: keys.append("M2-95")
	for code: String in keys:
		if extra: s.extra_deck[p].append(c(code))
		else: s.hand[p].append(c(code))
	d.advance()
	var prepared := true
	for i in keys.size():
		prepared = prepared and pick(d,"skill" if extra else "play",keys[i],"我方攻%d"%(i+1)) and drain(d,SKIP)
		prepared = prepared and Galaxy.was_in_extra(s,p,c(keys[i])) == extra and Field.entries(s,p,false).size() == 1
		if i == 0 and grave:
			prepared = prepared and pick(d,"play","G2-249",c(key).card_name) and drain(d,SKIP) and c(key) in s.graveyard[p]
	prepared = prepared and victim.current_dp == 6
	var choices := ["我方墓地"] if grave else ["我方场上"]
	if pair: choices.append("我方场上")
	var fired := prepared and cast_keys(d,id,choices)
	var answered := fired
	if lost or bounce:
		answered = fired and in_chain(d,q) and pick(d,"play","M1-112","神眷骑士" if lost else "蟹将")
	var settled := drain(d,SKIP)
	var hand := ["M1-65"] if lost else []
	if grave and key in ["M2-94","G2-211"]: hand.append("M1-04")
	if not extra: hand.append_array(keys)
	var discard := [id]
	if grave: discard.append("G2-249")
	var damage := 0 if extra or bounce or lost else keys.size()
	var ok := prepared and answered and settled and victim.current_dp == 6-damage and (victim.card_data in s.hand[q]) == bounce
	ok = ok and same_cards(s.hand[p],hand) and same_cards(s.graveyard[p],discard) and same_cards(s.removed[p],keys if extra else [])
	ok = ok and Field.entries(s,p,false).is_empty() and names(s.extra_deck[p]) == (["SP-154"] if extra else [])
	check(p,id+" "+key+mode,ok,[prepared,fired,answered,settled,names(s.hand[p]),names(s.graveyard[p]),names(s.removed[p]),victim.current_dp])
	d.dispose()

## 独立验证 802.4 和 924.3，不使用神键超载。破坏与回手走不同的区域。
func key_host(p: int,key: String,extra: bool,destroy: bool) -> void:
	var d := duel(p)
	var s := d.s
	var host := unit(s,p,"M1-65")
	var spell := "G2-249" if destroy else "M1-112"
	s.hand[p] = [c(spell)]
	if extra: s.extra_deck[p] = [c("SP-154"),c(key)]
	else: s.hand[p].append(c(key))
	d.advance()
	var attached := pick(d,"skill" if extra else "play",key,"神眷骑士") and drain(d,SKIP)
	attached = attached and Field.entries(s,p,false).size() == 1 and Galaxy.was_in_extra(s,p,c(key)) == extra
	var fired := attached and pick(d,"play",spell,"神眷骑士")
	var settled := drain(d,SKIP)
	var hand := [] if destroy else ["M1-65"]
	if not destroy and not extra: hand.append(key)
	if destroy and key in ["M2-94","G2-211"]: hand.append("M1-04")
	var discard := [spell,"M1-65",key] if destroy else [spell]
	var ok := attached and fired and settled and host not in s.boards[p].face_up_units() and Field.entries(s,p,false).is_empty()
	ok = ok and same_cards(s.hand[p],hand) and same_cards(s.graveyard[p],discard) and names(s.removed[p]) == ([key] if extra and not destroy else [])
	var mode := ("额外" if extra else "主卡")+("基础卡破坏" if destroy else "基础卡回手")
	check(p,key+" "+mode,ok,[attached,fired,settled,names(s.hand[p]),names(s.graveyard[p]),names(s.removed[p])])
	d.dispose()

func choose_grave(d: Duel,id: String,index: int) -> bool:
	var label := "墓地%d "%index
	if id in ["M1-107","G2-177"]: return pick(d,"play",id,label)
	if not pick(d,"play",id,"X=1 ·"): return false
	if id == "M3-78" and not pick(d,"play",id,"法力石1 ·"): return false
	return pick(d,"play",id,label)

## 取走目标、取走同印的其他牌、物理下标改变但目标仍在，这三类结果必须分开。
func grave_target(p: int,id: String,mode: String,spell: String) -> void:
	var d := duel(p)
	var s := d.s
	var mist := id in ["M1-107","G2-177"]
	var rose := id == "M3-78"
	var absorb := id == "M3-107"
	var card := "M1-27" if mist else "M1-04"
	var host: UnitInstance
	if mist: host = unit(s,p,"M1-23")
	var twin := mode not in ["正常","唯一副本"]
	var valid := mode not in ["唯一副本","取走所选"]
	var response := not spell.is_empty()
	var fillers := ["M1-65","M1-03","M1-08","M1-15"].slice(0,4 if spell == "G1-53" else 3)
	var stones := ["M1-05","M1-03","M1-23","M1-27","M1-65","M1-79","MS-DARK","MS-DARK","MS-DARK"]
	mana(s,p,stones)
	s.player_hp[p] = 16
	s.graveyard[p] = [c(card)]
	if twin: s.graveyard[p].append(c(card))
	s.hand[p] = [c(id)]
	if response:
		s.hand[p].append(c(spell))
		for code: String in fillers: s.graveyard[p].append(c(code))
	s.deck[p] = [c("P2-05"),c("P2-76")]
	d.advance()
	var fired := choose_grave(d,id,2 if mode in ["同印第二张","前张被取走"] else 1)
	var answered := fired
	if response:
		answered = fired and in_chain(d,p)
		if twin:
			answered = answered and pick(d,"play",spell,"墓地%d · "%(2 if mode == "取走另一张" else 1))
			for i in fillers.size(): answered = answered and pick(d,"play",spell,"墓地%d · "%(3+i))
		else: answered = answered and pick(d,"play",spell,"选定%d张"%(fillers.size()+1))
	var settled := drain(d,["第1张"])
	var hand := []
	var deck := ["P2-05","P2-76"]
	var discard := [id]
	if response:
		deck.append(card)
		deck.append_array(fillers)
		discard.append(spell)
	if twin and (not valid or not response): discard.append(card)
	if rose:
		hand.append(stones.pop_front())
		if valid: stones.append(card)
	if mist and valid: hand.append(deck.pop_front())
	var hp := 16+7*int(response)+int(valid and absorb)
	var ok := fired and answered and settled and names(s.deck[p]) == deck and same_cards(s.graveyard[p],discard)
	ok = ok and names(s.hand[p]) == hand and names(s.stones[p]) == stones and s.player_hp[p] == hp
	ok = ok and names(s.removed[p]) == ([card] if valid and absorb else [])
	var seats := 0
	if mist:
		seats = host.mounted_spirits.size()
		ok = ok and seats == int(valid)
		if seats: ok = ok and Groups.passenger(host,0).card_data.id == card
	check(p,id+" "+spell+mode,ok,[fired,answered,settled,names(s.graveyard[p]),names(s.hand[p]),names(s.removed[p]),s.player_hp[p],s.stones[p].size(),seats])
	d.dispose()

func pilot(p: int,id: String,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var origin := unit(s,p,id)
	var twin := mode.begins_with("取走")
	var stones := ["M1-79","MS-LIGHT","MS-WIND"]
	if twin: stones.insert(1,"M1-79")
	if mode == "非圣骸": stones[0] = "M1-65"
	mana(s,p,stones)
	var serial := s.stone_id(p,0)
	s.deck[p] = [c("P2-05"),c("P2-76"),c("M1-04")]
	if mode == "满场原位": pack_board(s,p)
	if mode == "场上唯一": unit(s,p,"M1-79",1)
	if mode == "来源回手": s.hand[1-p] = [c("M1-112")]
	if twin: s.hand[p] = [c("M1-132")]
	d.advance()
	var legal := mode not in ["非圣骸","场上唯一"]
	var point := "防守区2" if mode == "防守区" else "攻击区1"
	var fired := pick(d,"skill",id,"法力石1 业火 → "+point if legal else "换装")
	var answered := fired == legal
	if mode == "来源回手": answered = fired and in_chain(d,1-p) and pick(d,"play","M1-112",origin.card_data.card_name)
	if twin:
		var index := 0 if mode == "取走所选" else 1
		answered = fired and in_chain(d,p) and pick(d,"play","M1-132","法力石%d"%[index+1])
		stones.remove_at(index)
		stones.append("P2-05")
	var settled := drain(d,["独角紫火鬼王"])
	var moved := legal and mode not in ["来源回手","取走所选"]
	var ok := answered and settled
	if moved:
		stones.remove_at(0)
		stones.append(id)
		var host := locate(s,p,"M1-79")
		ok = ok and host != null and host.current_zone == (DEF if mode == "防守区" else ATK)
		ok = ok and host.slot_index == int(mode == "防守区")
	elif mode != "场上唯一": ok = ok and locate(s,p,"M1-79") == null
	ok = ok and (locate(s,p,id) != null) == (not moved and mode != "来源回手")
	ok = ok and names(s.stones[p]) == stones and (s.stone_index(p,serial) < 0) == (moved or mode == "取走所选")
	if twin:
		ok = ok and same_cards(s.hand[p],["M1-79","P2-76"]) and names(s.deck[p]) == ["M1-04"]
	if mode == "来源回手": ok = ok and names(s.hand[p]) == [id]
	check(p,id+" "+mode,ok,[fired,answered,settled,names(s.stones[p]),names(s.hand[p]),names(s.boards[p].face_up_units())])
	d.dispose()

func jaw(p: int,id: String,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	unit(s,p,id)
	var mat := "M1-42" if mode == "载具" else "M1-41"
	if mode == "异特征": mat = "M1-04"
	var stones := [mat,"MS-WIND","MS-WIND","MS-EARTH"]
	var twin := mode.begins_with("取走")
	if twin:
		stones.insert(1,mat)
		s.hand[p] = [c("M3-87")]
	mana(s,p,stones)
	var deck := ["P2-05","P2-76","M1-04"]
	if mode == "空卡组": deck.clear()
	s.deck[p] = []
	for code: String in deck: s.deck[p].append(c(code))
	if mode == "占位": s.hand[p] = [c("P1-41")]
	if mode == "满场": pack_board(s,p)
	d.advance()
	# M1 仅可移战魂，G2 可移载具。
	var legal := mode not in ["满场","异特征"] and (mode != "载具" or id == "G2-83")
	var fired := pick(d,"skill",id,"攻击区 2 · 法力石1" if legal else "移入")
	var answered := fired == legal
	if mode == "占位": answered = fired and in_chain(d,p) and pick(d,"play","P1-41","攻击区 2")
	if twin:
		var index := 0 if mode == "取走所选" else 1
		answered = fired and in_chain(d,p) and pick(d,"play","M3-87","法力石%d"%(index+1))
		stones.remove_at(index)
		stones.append(deck.pop_front())
	var settled := drain(d)
	var moved := legal and mode not in ["取走所选","占位"]
	if moved:
		stones.remove_at(0)
		if not deck.is_empty(): stones.append(deck.pop_front())
	var ok := answered and settled and (locate(s,p,mat) != null) == moved and names(s.deck[p]) == deck and names(s.stones[p]) == stones
	if twin: ok = ok and names(s.hand[p]) == [mat]
	if mode == "占位": ok = ok and locate(s,p,"P1-41") != null and locate(s,p,"P1-41").slot_index == 1
	check(p,id+" "+mode,ok,[fired,answered,settled,names(s.stones[p]),names(s.deck[p]),names(s.boards[p].face_up_units())])
	d.dispose()

func break_first(d: Duel,p: int,index: int) -> bool:
	return in_chain(d,p) and pick(d,"play","M2-89","破坏法力石%d"%index) and pick(d,"play","M2-89","蹬天 · 攻击区3")

func sand(p: int,id: String,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var big := id in ["M1-42","G2-85"]
	var victim := unit(s,1-p,"P2-24",0,DEF if mode == "防守目标" else ATK)
	mana(s,p,[id,"MS-EARTH","MS-WIND","MS-WIND"])
	var threshold := (3 if big else 2)-int(mode == "差一张")
	for i in threshold: s.graveyard[p].append(c("M1-41"))
	if mode == "满场": pack_board(s,p)
	if mode == "占位": s.hand[p] = [c("P1-41")]
	if mode == "目标回手": s.hand[1-p] = [c("M1-112")]
	if mode == "先破石":
		s.hand[p] = [c("M2-89")]
		s.graveyard[p].append(c("M2-40"))
	d.advance()
	var legal := mode not in ["满场","差一张"]
	var fired := pick(d,"skill",id,"攻击区  1" if legal else "")
	var ok := fired == legal
	var skip := big and mode == "防守目标"
	if fired:
		if mode == "取消": ok = ok and pick(d,"cancel")
		elif skip: ok = ok and not pick(d,"skill",id,"蟹将") and pick(d,"skill",id,"不造成伤害")
		else: ok = ok and pick(d,"skill",id,"蟹将")
	if mode == "占位": ok = ok and in_chain(d,p) and pick(d,"play","P1-41","攻击区 1")
	if mode == "目标回手": ok = ok and in_chain(d,1-p) and pick(d,"play","M1-112","蟹将")
	if mode == "先破石": ok = ok and break_first(d,p,1)
	var settled := drain(d,SKIP)
	# 唯一指定对象已离场时，按 303.5.b、303.6.a 整个效果失败。
	var moved := mode in ["发动","防守目标"]
	ok = ok and settled and (locate(s,p,id) != null) == moved and (c(id) in s.stones[p]) == (not moved and mode != "先破石")
	if mode == "占位": ok = ok and locate(s,p,"P1-41") != null and locate(s,p,"P1-41").slot_index == 0
	if mode == "先破石": ok = ok and locate(s,p,"M2-40") != null and c(id) in s.graveyard[p]
	if mode == "目标回手": ok = ok and victim.card_data in s.hand[1-p]
	elif moved and big and not skip: ok = ok and victim.card_data in s.graveyard[1-p]
	else: ok = ok and victim.current_dp == (3 if moved and not skip else 6)
	check(p,id+" "+mode,ok,[fired,settled,names(s.stones[p]),names(s.boards[p].face_up_units()),victim.current_dp,names(s.hand[1-p])])
	d.dispose()

func renew(p: int,id: String,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var pick_id := "M1-23" if mode == "载具" else "M1-04"
	var stones := [id,"MS-EARTH","MS-WIND"]
	if mode == "缺地": stones[1] = "MS-WIND"
	if mode == "破坏另一石": stones.insert(1,id)
	mana(s,p,stones)
	var deck := ["M1-112"] if mode == "无候选" else ["M1-112","M1-04","M1-23"]
	s.deck[p] = []
	for code: String in deck: s.deck[p].append(c(code))
	var response := mode in ["先破石","破坏另一石"]
	if response:
		s.hand[p] = [c("M2-89")]
		s.graveyard[p] = [c("M2-40")]
	d.advance()
	var fired := pick(d,"skill",id,"破坏此石")
	var ok := fired == (mode != "缺地")
	if response: ok = ok and break_first(d,p,1 if mode == "先破石" else 2)
	var menu := []
	var settled := finish_steps(d,[pick_id],menu)
	if mode != "缺地": stones.pop_front()
	if mode == "破坏另一石": stones.pop_front()
	var searched := mode in ["战魂","载具","破坏另一石"]
	if searched:
		deck.erase(pick_id)
		stones.append(pick_id)
	if response: ok = ok and locate(s,p,"M2-40") != null
	ok = ok and settled and same_cards(s.deck[p],deck) and names(s.stones[p]) == stones
	ok = ok and names(s.graveyard[p]).count(id) == (0 if mode == "缺地" else (2 if mode == "破坏另一石" else 1))
	check(p,id+" "+mode,ok,[fired,settled,names(s.stones[p]),names(s.deck[p]),names(s.graveyard[p]),menu.slice(0,2)])
	d.dispose()

## X=2。分别中断回手的石和后段要移入法力区的战魂。
func multi_target(p: int,id: String,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var rose := id == "M3-78"
	var extra := mode.begins_with("额外")
	var broken: int = {"先破第一石":1,"先破第二石":2,"破坏未选石":3}.get(mode,0)
	var stolen: int = {"取走第一张":1,"取走第二张":2}.get(mode,0)
	var stones := ["M1-05","M1-06","M4-42","M1-23","M1-27","MS-FIRE","MS-DARK","MS-DARK","MS-DARK"]
	if mode == "费用不足": stones = ["MS-WIND","MS-WIND","MS-WIND","MS-WIND"]
	mana(s,p,stones)
	var mats := ["M1-03","M1-03" if mode == "同印两张" else "M1-04"]
	s.graveyard[p] = [c(mats[0]),c(mats[1])]
	s.hand[p] = [c(id)]
	s.player_hp[p] = 16
	var target := unit(s,1-p,"P2-24")
	if extra: s.extra_deck[p] = [c("MS-WATER")]
	if broken:
		s.graveyard[p].append(c("M2-40"))
		s.hand[p].append(c("M2-89"))
	if stolen: s.hand[p].append(c("M1-101"))
	d.advance()
	var ok := true
	if extra:
		ok = pick(d,"charge","MS-WATER") and drain(d) and s.extra_deck[p].is_empty()
		stones.append("MS-WATER")
	var fired := pick(d,"play",id,"X=2 ·")
	var order := [2,1] if mode == "逆序" else [1,2]
	var positions := order.duplicate()
	if mode == "额外在前": positions[0] = stones.size()
	if mode == "额外在后": positions[1] = stones.size()
	var stopped := mode in ["取消选择","费用不足"]
	if mode == "费用不足": ok = ok and not fired
	elif mode == "取消选择":
		ok = ok and fired and pick(d,"play",id,"法力石1 ·" if rose else "墓地1 ·") and pick(d,"cancel")
	else:
		ok = ok and fired
		if rose:
			for n: int in positions: ok = ok and pick(d,"play",id,"法力石%d ·"%n)
		for n: int in order: ok = ok and pick(d,"play",id,"墓地%d ·"%n)
	if broken: ok = ok and break_first(d,p,broken)
	if stolen:
		ok = ok and in_chain(d,p) and pick(d,"play","M1-101","墓地%d "%stolen) and pick(d,"play","M1-101","蟹将")
	var settled := drain(d,SKIP)
	var discard := mats.duplicate() if stopped else [id]
	var hand := [id] if stopped else []
	var removed := []
	var hp := 16
	if not stopped:
		var pending := []
		for n: int in order:
			if n != stolen: pending.append(mats[n-1])
		if stolen:
			discard.append("M1-101")
			ok = ok and locate(s,p,mats[stolen-1]) != null and target.current_dp == 6-c(mats[stolen-1]).total_cost
		if rose:
			var original := stones.duplicate()
			if broken:
				discard.append_array(["M2-89",original[broken-1]])
				stones.erase(original[broken-1])
				ok = ok and locate(s,p,"M2-40") != null
			for pos: int in positions:
				if pos == broken: continue
				var code: String = original[pos-1]
				stones.erase(code)
				if code == "MS-WATER": removed.append(code)
				else: hand.append(code)
			if hand.size() == 2: stones.append_array(pending)
			else: discard.append_array(pending)
		else:
			removed.append_array(pending)
			if pending.size() == 2: hp += 2
	ok = ok and settled and names(s.stones[p]) == stones and same_cards(s.graveyard[p],discard)
	ok = ok and same_cards(s.hand[p],hand) and same_cards(s.removed[p],removed) and s.player_hp[p] == hp
	check(p,id+" "+mode,ok,[fired,settled,names(s.stones[p]),names(s.hand[p]),names(s.graveyard[p]),names(s.removed[p]),s.player_hp[p]])
	d.dispose()
