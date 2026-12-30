extends "res://tools/audit_priority_rules.gd"

## 使用联机裁判实际提供的操作。旁观方与对手只读各自的公开投影。
const Duel := preload("res://tools/wheel/engine/Match.gd")
const COUNTERS := ["M1-129","G2-217","M1-130","G2-216"]

const MARTIAL := {
	"M1-02":"全体伤害","M1-16":"抽牌","M1-19":"玩家伤害","M1-49":"加防","M1-63":"回手",
	"M6-02":"加攻防","GT-03":"加攻防","M6-34":"加攻","GT-36":"加攻",
	"M6-35":"魔法回底","GT-37":"魔法回底","M6-52":"移动","GT-71":"移动",
	"M6-53":"找秘笈","GT-60":"找秘笈"
}

const ACTIVATIONS := ["M1-01","M1-17","M1-48","M1-106","M3-15","M8-100"]

func run() -> void:
	CardDatabase.initialize()
	seed(82603)
	for p in 2:
		for id: String in COUNTERS:
			for mode: String in ["第六张","第七张","不足六"]:
				counter(p,id,mode)
		for id: String in MARTIAL:
			for mode: String in ["有武侠","无武侠","放弃"]:
				martial(p,id,mode)
		for id: String in ACTIVATIONS:
			for mode: String in ["展示","无候选","先用掉"]:
				activation(p,id,mode)
		for id: String in ["M6-78","GT-117","M6-87","GT-126"]:
			for mode: String in ["正常","不足","对照"]:
				manual(p,id,mode)
		for material: String in ["M1-65","M1-01"]:
			hippo(p,material)
	print("THEN VISIBILITY ",checked," 差异 ",failed)
	quit(2 if checked != 178 else (1 if failed else 0))

func duel(active: int) -> Duel:
	var d := Duel.new()
	d.s = state(active)
	d.s.manual_damage_queue = true
	return d

func pick(d: Duel,kind: String,id: String = "",word: String = "") -> bool:
	var offered: Array = d.view(d.actor).actions
	for i in offered.size():
		var a: Dictionary = offered[i]
		if a.kind != kind or (not id.is_empty() and a.get("id","") != id): continue
		if not word.is_empty() and word not in a.text: continue
		return d.play(d.actor,d.step,i).is_empty()
	return false

func proceed(d: Duel,words: Array) -> bool:
	if pick(d,"pass"): return true
	for word: String in words:
		if pick(d,"choose","",word): return true
	for a: Dictionary in d.actions:
		if a.kind == "choose" and "不发动" not in a.text and "放弃" not in a.text:
			return pick(d,"choose","",a.text)
	return pick(d,"choose")

func finished(d: Duel) -> bool:
	return not d.s.effect_chain.is_open and d.s.pending_leave_triggers.is_empty() and d.prompt == "行动阶段"

func displayed(d: Duel,viewer: int,p: int) -> Array:
	var out := []
	for row: Dictionary in d.view(viewer).history:
		if row.seat == p and row.text.begins_with("展示 "): out.append(row.text.get_slice("（",1).trim_suffix("）"))
	return out

func hidden(d: Duel,p: int,cards: Array,allowed: Array) -> bool:
	for viewer: int in [1-p,-1]:
		var content := JSON.stringify(d.view(viewer))
		for card: CardData in cards:
			if card not in allowed and (card.id in content or card.card_name in content): return false
	return true

func counter(p: int,id: String,mode: String) -> void:
	var q := 1-p
	var d := duel(q)
	var s := d.s
	var spirit := id in ["M1-129","G2-217"]
	var first := "M1-04" if spirit else "M1-98"
	s.hand[q] = [c(first)]
	s.hand[p] = [c(id)]
	var deck := [c("M1-65"),c("M1-03"),c("M1-19"),c("M1-44"),c("M1-15"),c("M1-69"),c("M1-71")]
	if mode == "第七张": deck[5] = c("M1-08")
	if mode == "不足六": deck = deck.slice(0,4)+[c("M1-69")]
	s.deck[p] = deck.duplicate()
	d.advance()
	var ok := pick(d,"play",first,"攻击区 1" if spirit else "对手")
	ok = ok and d.actor == p and hidden(d,p,deck,[]) and pick(d,"play",id,c(first).card_name)
	var take := mode != "第七张"
	var wanted := [c("M1-69")] if take else []
	var seen := true
	for step in 18:
		seen = seen and hidden(d,p,deck,wanted if c("M1-69") in s.hand[p] else [])
		if not ok or finished(d): break
		ok = proceed(d,["继续","展示并加入手牌"])
	var rest := deck.slice(0,mini(6,deck.size()))
	if take: rest.erase(c("M1-69"))
	var expected := (deck.slice(6) if deck.size() > 6 else [])+rest
	var cancelled: bool = c(first) in s.graveyard[q] if spirit else s.player_hp[p] == 30
	var normal: bool = not s.boards[q].get_attack_units().is_empty() if spirit else s.player_hp[p] == 27
	var shown := ["M1-69"] if take else []
	ok = ok and finished(d) and seen and s.hand[p] == wanted and s.deck[p] == expected and c(id) in s.graveyard[p]
	ok = ok and cancelled == (mode == "第六张") and normal == (mode != "第六张")
	ok = ok and displayed(d,q,p) == shown and displayed(d,-1,p) == shown
	check(p,id+" "+mode+" 检视、展示、回底和反制",ok,[d.prompt,seen,s.hand[p].size(),s.deck[p] == expected,displayed(d,q,p),cancelled,normal])
	d.dispose()

func locate(s: GameState,p: int,id: String) -> UnitInstance:
	for u: UnitInstance in s.boards[p].face_up_units():
		if u.card_data == c(id): return u
	return null

func martial(p: int,id: String,mode: String) -> void:
	var q := 1-p
	var d := duel(p)
	var s := d.s
	var kind: String = MARTIAL[id]
	var target := unit(s,q,"M1-11")
	if kind == "魔法回底": assert(s.boards[q].place_magic(c("M1-104"),0))
	s.hand[p] = [c(id),c("M1-65")]
	if mode != "无武侠": s.hand[p].append(c("M1-01"))
	s.deck[p] = [c("M1-08"),c("M1-106"),c("M1-15")]
	var before := s.hand[p].slice(1)
	d.advance()
	var ok := pick(d,"play",id,"攻击区 1")
	var prompt := []
	var decline := false
	var private_ok := true
	var face := [false,false]
	for i in 18:
		private_ok = private_ok and hidden(d,p,[c("M1-65"),c("M1-08"),c("M1-15")],[])
		for viewer: int in [q,-1]:
			if c("M1-01").card_name in JSON.stringify(d.view(viewer)): face[0 if viewer == q else 1] = true
		if not ok or finished(d): break
		if not d.actions.is_empty() and d.actions.front().kind == "choose":
			prompt.append(d.actions.front().text)
			if mode == "放弃" and not decline:
				decline = pick(d,"choose","","不发动") or pick(d,"choose","","放弃")
				if decline: continue
		ok = proceed(d,["雄狮盟主","炎狱督军","对手","星夜宁静","甲骨真经","防守区"])
	var hero := locate(s,p,id)
	var active := mode == "有武侠"
	var expected: Array = ["M1-01"] if active else []
	var hand := before.duplicate()
	if active and kind == "找秘笈":
		expected.append("M1-106")
		hand.append(c("M1-106"))
	if active and kind == "抽牌": hand.append(c("M1-08"))
	var visible := displayed(d,q,p) == expected and displayed(d,-1,p) == expected and face == [active,active]
	var effect: bool = hero != null and s.hand[p] == hand
	if hero:
		match kind:
			"全体伤害": effect = effect and target.current_dp == (3 if active else 5)
			"玩家伤害": effect = effect and s.player_hp[q] == (28 if active else 30) and s.player_hp[p] == 30
			"抽牌","找秘笈": effect = effect and s.deck[p].size() == (2 if active else 3)
			"加防","加攻","加攻防":
				effect = effect and hero.current_dp == (5 if active and kind != "加攻" else 3)
				effect = effect and hero.current_ap == (5 if active and kind != "加防" else 3)
			"回手": effect = effect and (c("M1-11") in s.hand[q]) == active and (locate(s,q,"M1-11") == null) == active
			"魔法回底":
				effect = effect and (s.deck[q].back() == c("M1-104")) == active and (c("M1-104") in s.boards[q].magic_slots) != active
			"移动":
				effect = effect and (target.current_zone == DEF or hero.current_zone == DEF) == active
	ok = ok and finished(d) and (mode != "放弃" or decline) and visible and private_ok and effect
	var seen := [displayed(d,q,p),face,effect,decline,private_ok]
	if kind == "魔法回底": seen.append([s.deck[p].back().id,s.deck[q].back().id,hero != null])
	if kind == "移动": seen.append([target.current_zone == DEF,hero != null and hero.current_zone == DEF])
	if kind == "找秘笈": seen.append(c("M1-106") in s.hand[p])
	check(p,id+" "+mode+" "+kind,ok,seen+[prompt])
	d.dispose()

func activation(p: int,id: String,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var q := 1-p
	var target := unit(s,q,"M1-11")
	var hero: UnitInstance
	if id in ["M1-106","M8-100"]:
		assert(s.boards[p].place_magic(c(id),0))
	else:
		hero = unit(s,p,id)
	var material := "M4-42" if id == "M8-100" else "M1-49"
	s.hand[p] = [c("M1-65")]
	if mode != "无候选": s.hand[p].append(c(material))
	s.deck[p] = [c("M1-08"),c("M1-15")]
	d.advance()
	var keyword: String = {"M1-17":"对手","M3-15":"炎狱督军"}.get(id,"展示")
	var fired := pick(d,"skill",id,keyword)
	var spent := false
	var face := [false,false]
	var ok := fired == (mode != "无候选")
	var private_ok := true
	for i in 16:
		private_ok = private_ok and hidden(d,p,[c("M1-65"),c("M1-08"),c("M1-15")],[])
		# 最后一次选择可同时完成结算，先采集终局公开历史。
		for viewer: int in [q,-1]:
			if c(material).card_name in JSON.stringify(d.view(viewer)): face[0 if viewer == q else 1] = true
		if not ok or finished(d): break
		if mode == "先用掉" and not spent and d.actor == p and pick(d,"play",material,"攻击区 2"):
			spent = true
			continue
		ok = proceed(d,[c(material).card_name])
	var active := mode == "展示"
	var expected := [material] if active else []
	var visible := displayed(d,q,p) == expected and displayed(d,-1,p) == expected
	var effect := false
	match id:
		"M1-01": effect = hero.current_ap == (8 if active else 3)
		"M1-17": effect = s.player_hp[q] == (27 if active else 30)
		"M1-48": effect = hero.get_max_attacks_per_turn() == (3 if active else 1)
		"M3-15": effect = target.no_attack_this_turn == active
		"M1-106":
			s.apply_damage_to_player(p,4,false,q)
			effect = s.player_hp[p] == (29 if active else 26)
		"M8-100":
			var deck := [c("M1-15"),c(material)] if active else [c("M1-08"),c("M1-15")]
			effect = s.deck[p] == deck and (c("M1-08") in s.hand[p]) == active
	ok = ok and finished(d) and visible and private_ok and effect and spent == (mode == "先用掉")
	if active: ok = ok and face == [true,true]
	if mode == "先用掉": ok = ok and locate(s,p,material) != null
	check(p,id+" 起动 "+mode,ok,[fired,spent,displayed(d,q,p),face,effect,private_ok,d.prompt])
	d.dispose()

## FH-55 与 M1-49 同名，要求舍弃手牌再找「河马」。分别给普通战魂和武侠作手牌。
func hippo(p: int,material: String) -> void:
	var d := duel(p)
	var s := d.s
	s.hand[p] = [c("FH-55"),c(material)]
	s.deck[p] = [c("M1-08"),c("QX-85"),c("M1-15")]
	d.advance()
	var ok := pick(d,"play","FH-55","攻击区 1")
	var prompt := []
	for i in 14:
		if not ok or finished(d): break
		if not d.actions.is_empty() and d.actions.front().kind == "choose": prompt.append(d.actions.front().text)
		ok = proceed(d,["河马十字斩",c(material).card_name,"舍弃"])
	var hero := locate(s,p,"FH-55")
	ok = ok and finished(d) and hero != null and hero.current_dp == 4 and s.hand[p] == [c("QX-85")] and c(material) in s.graveyard[p]
	ok = ok and displayed(d,1-p,p) == ["QX-85"] and displayed(d,-1,p) == ["QX-85"]
	check(p,"FH-55 舍弃 "+material+" 检索河马十字斩",ok,[c(material) in s.graveyard[p],c("QX-85") in s.hand[p],hero.current_dp if hero else -1,prompt])
	d.dispose()

## 熊猫十八掌对照非武侠目标，菊花宝典对照对方回合。伤害用不消耗护盾的预览核实。
func manual(p: int,id: String,mode: String) -> void:
	var palm := id in ["M6-78","GT-117"]
	var away := not palm and mode == "对照"
	var d := duel(1-p if away else p)
	var s := d.s
	assert(s.boards[p].place_magic(c(id),0))
	var hero := unit(s,p,"M1-65" if palm and mode == "对照" else "M1-49")
	var guard := unit(s,1-p,"M1-76",0,DEF)
	if palm:
		if mode != "不足": s.hand[p] = [c("M1-04")]
	else:
		s.hand[p] = [c("M1-01"),c("M1-65" if mode == "不足" else "M1-48")]
	s.deck[p] = [c("M1-08"),c("M1-15")]
	var before := s.hand[p].duplicate()
	if away: assert(s.begin_priority_window(p))
	d.advance()
	var fired := d.actor == p and pick(d,"skill",id)
	var ok := true
	for i in 15:
		if not fired or finished(d): break
		ok = proceed(d,["炎马斥候","雄狮盟主","耗鼠战鬼","河马剑士"])
		if not ok: break
	var active := mode == "正常"
	var shown := displayed(d,1-p,p)
	var expected := (["M1-04"] if palm else ["M1-01","M1-48"]) if active else []
	shown.sort()
	ok = ok and shown == expected and displayed(d,-1,p) == displayed(d,1-p,p)
	if active: ok = ok and fired
	if away: ok = ok and not fired
	if fired: ok = ok and finished(d)
	var hit := DamageResolver.hit(s,guard,3,hero,true)
	if palm:
		var bonus := 1 if active else 0
		ok = ok and hero.current_ap == hero.card_data.attack_power+bonus and hero.current_dp == hero.card_data.defense_power+bonus
		ok = ok and hit.amount == (3 if active else 1) and s.hand[p] == before
	else:
		ok = ok and s.hand[p] == (before+[c("M1-08")] if active else before)
	check(p,id+" 秘笈 "+mode,ok,[fired,shown,hero.current_ap,hero.current_dp,hit.amount,c("M1-08") in s.hand[p]])
	d.dispose()
