extends "res://tools/audit_then.gd"

## 「然后」补测。双方使用相同实卡局面。不以菜单存在作为前段或后段成功的证据。
func run() -> void:
	CardDatabase.initialize()
	seed(826)
	for p in 2:
		aim(p)
		machines(p)
		self_destroy(p)
		rune_return(p)
		grave_buff(p)
		entry_reveal(p,"M6-03")
		entry_reveal(p,"GT-04")
		entry_destroy(p)
	print("THEN MORE ",checked," 差异 ",failed)
	quit(2 if checked != 104 else (1 if failed else 0))

func has_unit(s: GameState,p: int,id: String,zone: int = -1) -> bool:
	for u: UnitInstance in s.boards[p].face_up_units():
		if u.card_data == c(id) and (zone < 0 or u.current_zone == zone): return true
	return false

func choose(opts: Dictionary,words: Array) -> String:
	for word: String in words:
		var label := find_label(opts,word)
		if not label.is_empty(): return label
	for label: String in opts:
		if not "不发动" in label and not "放弃" in label: return label
	return ""

func declare(s: GameState,u: UnitInstance,words: Array = []) -> bool:
	var opts := PrintDuel.activation_options(s,u)
	for i in 8:
		var label := choose(opts,words)
		if label.is_empty(): return false
		var action: Callable = opts[label]
		if not EffectChain.awaiting_targets(action): return start(s,u,{label:action})
		opts = EffectChain.additional_choices(action)
	assert(false,"选取对象未结束")
	return false

func finish_choices(opts: Dictionary,words: Array) -> void:
	for i in 12:
		if opts.is_empty(): return
		var label := choose(opts,words)
		if label.is_empty(): label = opts.keys()[0]
		opts = PrintDuel.resolve(opts[label])
	assert(opts.is_empty())

func finish_chain(s: GameState,words: Array = []) -> void:
	if not s.effect_chain.is_open: return
	if s.effect_chain.consecutive_passes == 0: assert(not s.pass_response_priority(s.response_player))
	assert(s.pass_response_priority(s.response_player))
	while not s.effect_chain.items.is_empty():
		var link := s.pop_chain_effect()
		finish_choices(PrintDuel.resolve(link.effect),words)
		s.complete_chain_card()
	s.finish_chain_resolution()

func aim(p: int) -> void:
	var q := 1-p
	for mode: String in ["命中","草船","女神改伤","女神放弃","护盾二","护盾三"]:
		var s := state(p)
		var hero := unit(s,p,"G2-96")
		var goddess := mode.begins_with("女神")
		var target_id: String = {"护盾二":"M1-76","护盾三":"M8-32"}.get(mode,"M11-48" if goddess else "M1-11")
		var target := unit(s,q,target_id)
		if goddess: s.destiny_sea[q] = [c("M14-39")]
		if mode == "草船":
			unit(s,q,"P3-S14",0,DEF)
			s.hand[q] = [c("P3-S37")]
		s.player_hp[q] = 20
		var fired := declare(s,hero,[target.card_data.card_name])
		var replied := mode != "草船" or (fired and respond(s,q,"P3-S37","双重准星"))
		finish_chain(s)
		var key := "g2_aim:%d" % p
		var before := s.used.has(key) or hero.temporary_activation_immunity or target.temporary_activation_immunity
		var selected := true
		if goddess:
			var opts := PrintDuel.leave_trigger_options(s)
			var label := find_label(opts,"神圣" if mode == "女神改伤" else "不发动")
			selected = not label.is_empty()
			if selected: finish_choices({label:opts[label]},[])
		var hit := mode in ["命中","女神放弃"]
		var hp: int = {"草船":26,"女神改伤":17}.get(mode,20)
		var ok: bool = fired and replied and selected and (not goddess or not before) and s.player_hp[q] == hp
		ok = ok and target.current_dp == (2 if hit else (4 if mode == "护盾二" else 5)) and s.used.has(key) == hit and hero.temporary_activation_immunity == hit and target.temporary_activation_immunity == hit
		check(p,"G2-96 "+mode+" 伤害结算后才给免疫",ok,[fired,replied,selected,s.player_hp[q],target.current_dp,before,hero.temporary_activation_immunity,target.temporary_activation_immunity,s.used.has(key)])

func machines(p: int) -> void:
	var q := 1-p
	var next := {"KS-50":"KS-51","KS-51":"KS-52","KS-52":"KS-50"}
	for id: String in next:
		var other := state(q)
		var u := unit(other,p,id)
		other.hand[p] = [c(next[id])]
		assert(other.begin_priority_window(p))
		var opts := PrintDuel.activation_options(other,u)
		check(p,id+" 对方回合不可起动",opts.is_empty(),opts.keys())
		other.pass_response_priority(p)
		other.pass_response_priority(q)
		assert(not other.effect_chain.is_open)
		for mode: String in ["命中","防止","草船","异名","双份"]:
			var s := state(p)
			var hero := unit(s,p,id)
			var card: String = "M1-04" if mode == "异名" else next[id]
			s.hand[p] = [c(card)]
			if mode == "双份": s.hand[p].append(c(card))
			s.player_hp[q] = 20
			if mode == "防止": unit(s,p,"M10-02",0,DEF)
			if mode == "草船":
				unit(s,q,"P3-S14")
				s.hand[q] = [c("P3-S37")]
			var fired := declare(s,hero)
			var replied := mode != "草船" or (fired and respond(s,q,"P3-S37",hero.card_data.card_name))
			finish_chain(s,["第2张",c(card).card_name,"攻击区"] if mode == "双份" else [c(card).card_name,"攻击区"])
			var in_hand := c(card) in s.hand[p]
			var on_board := has_unit(s,p,card)
			var ok: bool = in_hand and not on_board
			if mode != "异名":
				var hit := mode in ["命中","双份"]
				ok = fired and replied and s.player_hp[p] == (28 if hit else 30) and s.player_hp[q] == (26 if mode == "草船" else 20)
				ok = ok and (has_unit(s,p,card,ATK) and s.hand[p].count(c(card)) == int(mode == "双份") if hit else in_hand and not on_board)
			check(p,id+" "+mode+" 自伤后仅指定机兵进攻击区",ok,[fired,replied,s.player_hp[p],s.player_hp[q],in_hand,on_board,has_unit(s,p,card,ATK)])

func self_destroy(p: int) -> void:
	var q := 1-p
	var pair := {"DF-19":"DF-72","DF-72":"DF-19","M5-15":"M2-119"}
	for id: String in pair:
		for mode: String in ["正常","G2-249","M1-112","不合格","双份"]:
			var s := state(p)
			var hero := unit(s,p,id)
			var card: String = "M1-04" if mode == "不合格" else pair[id]
			var source: Array = s.hand[p] if id == "M5-15" else s.graveyard[p]
			source.append(c(card))
			if mode == "双份": source.append(c(card))
			var counter := mode in ["G2-249","M1-112"]
			if counter: s.hand[q] = [c(mode)]
			var fired := declare(s,hero)
			var stayed := hero in s.boards[p].face_up_units()
			var answered := counter and fired and respond(s,q,mode,c(id).card_name)
			var placement := [c(id).card_name,c(card).card_name] if id == "M5-15" else [c(card).card_name,"防守区"]
			if mode == "双份" and id != "M5-15": placement.push_front("第2张")
			finish_chain(s,placement)
			var gone := c(id) in (s.hand[p] if mode == "M1-112" else s.graveyard[p])
			var summoned := has_unit(s,p,card)
			var ok: bool = c(card) in source and not summoned
			if mode in ["正常","双份"]:
				ok = fired and stayed and gone and source.count(c(card)) == int(mode == "双份") and has_unit(s,p,card,-1 if id == "M5-15" else DEF)
			elif counter:
				ok = ok and fired and stayed and answered and gone
			if id != "M5-15": ok = ok and not has_unit(s,p,id,DEF)
			check(p,id+" "+mode+" 效果自毁后只拉合法战魂",ok,[fired,stayed,answered,gone,c(card) in source,summoned,has_unit(s,p,id,DEF),c(card) in s.graveyard[p]])

func rune_return(p: int) -> void:
	var q := 1-p
	for mode: String in ["有符文","无符文","对手先回手"]:
		var s := state(p)
		var hero := unit(s,p,"M5-06")
		if mode != "无符文": unit(s,p,"M4-03",1)
		var target := unit(s,q,"M1-11")
		if mode == "对手先回手": s.hand[q] = [c("M1-112")]
		var words := ["红蝴蝶姬","炎狱督军"]
		var fired := declare(s,hero,words)
		var answered := mode != "对手先回手" or (fired and respond(s,q,"M1-112","红蝴蝶姬"))
		finish_chain(s,words)
		var returned := c("M4-03") in s.hand[p] and not has_unit(s,p,"M4-03")
		var present := target in s.boards[q].face_up_units()
		var ok: bool = present and answered and target.current_dp == (3 if mode == "有符文" else 5)
		if mode != "无符文": ok = ok and fired and returned
		check(p,"M5-06 "+mode+" 回手己方符文后伤害",ok,[fired,answered,returned,present,target.current_dp,c("M1-11") in s.hand[q]])

func grave_buff(p: int) -> void:
	for mode: String in ["战魂","魔法","战魂提前移出"]:
		var s := state(p)
		var hero := unit(s,p,"M4-67")
		var card := c("M1-98" if mode == "魔法" else "M1-65")
		s.graveyard[p] = [card]
		var fired := declare(s,hero)
		var stayed := s.graveyard[p].any(func(entry: CardData) -> bool: return entry.id == card.id)
		if mode == "战魂提前移出" and stayed:
			assert(s.move_card_to_removed(p,card,"graveyard",0))
		finish_chain(s,[card.card_name])
		var removed: bool = card in s.removed[p]
		var ok: bool = hero.current_ap == 3 and hero.current_dp == 5
		if mode == "战魂": ok = fired and stayed and removed and hero.current_ap == 5 and hero.current_dp == 7
		if mode == "魔法": ok = ok and not removed
		if mode == "战魂提前移出": ok = ok and fired and stayed and removed
		check(p,"M4-67 "+mode+" 成功移出己方墓地战魂才加攻防",ok,[fired,stayed,removed,hero.current_ap,hero.current_dp])

func entry_reveal(p: int,id: String) -> void:
	for valid in [true,false]:
		var s := state(p)
		var actor := unit(s,p,id)
		var target := unit(s,1-p,"M1-11")
		var card := c("M1-01" if valid else "M1-04")
		s.hand[p] = [card]
		var shown: Array = []
		s.card_revealed.connect(func(side: int,data: CardData) -> void: shown.append([side,data.id,target.current_dp]))
		var opts := PrintDuel.entry_options(s,actor)
		finish_choices(opts,[card.card_name,"炎狱督军"])
		var ok: bool = target.current_dp == (2 if valid else 5) and actor.current_dp == 3 and card in s.hand[p]
		ok = ok and (shown == [[p,card.id,5]] if valid else shown.is_empty())
		check(p,id+" "+("有武侠" if valid else "无武侠")+" 展示后造成三点伤害",ok,[opts.keys(),shown,target.current_dp,actor.current_dp])

func entry_destroy(p: int) -> void:
	for mode: String in ["可破坏","免疫","无魔法"]:
		var s := state(p)
		var actor := unit(s,p,"M4-03")
		var magic := c("M1-106" if mode == "免疫" else "M1-104")
		if mode != "无魔法": assert(s.boards[1-p].place_magic(magic,0))
		var opts := PrintDuel.entry_options(s,actor)
		finish_choices(opts,[magic.card_name])
		var destroyed: bool = magic in s.graveyard[1-p] and magic not in s.boards[1-p].magic_slots
		var ok: bool = destroyed == (mode == "可破坏") and s.hand[p].size() == (1 if mode == "可破坏" else 0)
		if mode == "免疫": ok = ok and magic in s.boards[1-p].magic_slots
		check(p,"M4-03 "+mode+" 成功破坏对方魔法后抽一",ok,[opts.keys(),destroyed,s.hand[p].size()])
