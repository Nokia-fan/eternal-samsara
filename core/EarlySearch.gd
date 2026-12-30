extends RefCounted
## 303.4、832。检视只读当前范围，同号牌按在本次快照中的序号选择。
## 每次点击仅展开下一步，避免预先枚举顶十牌的全部子集和排列。
const R := preload("res://core/EarlyRules.gd")

static func matches(c: CardData,condition: String) -> bool:
	if c.card_type != R.SPIRIT: return false
	if condition in ["柏骥","长老","座天使"]: return condition in c.card_name
	return condition in c.subtypes

static func offer(s: GameState,p: int,condition: String,n: int,maximum: int,can_skip: bool = false) -> Dictionary:
	if can_skip:
		return R.optional({"检视卡组 · "+condition:offer.bind(s,p,condition,n,maximum,false)},"保留卡组顺序")
	var pile := s.deck[p]
	var top := pile.slice(0,mini(n,pile.size())) if n > 0 else pile.duplicate()
	if top.is_empty(): return {}
	var snapshot := {"top":top,"condition":condition,"max":maximum,"picked":[],"closed":false}
	return _list(s,p,snapshot)

static func _list(s: GameState,p: int,query: Dictionary) -> Dictionary:
	var out := {}
	var picked: Array = query.picked
	if picked.size() < query.max:
		for i in query.top.size():
			var c: CardData = query.top[i]
			if i in picked or not matches(c,query.condition): continue
			var title := ("检索并展示" if query.condition == "柏骥" else "展示入手")+" · 第%d张 · %s" % [i+1,c.card_name]
			out[title] = _select.bind(s,p,query,i,picked.size())
	if out.is_empty() and not picked.is_empty():
		_commit(s,p,query)
		return {}
	# 832.1、833.1。有合格对象时至少选一张，是否检视在看到牌前决定。
	if out.is_empty() or not picked.is_empty():
		var label := "没有符合的战魂 · 洗牌" if out.is_empty() else "选定%d张 · 洗牌" % picked.size()
		if query.condition == "长老" and not picked.is_empty():
			var confirmed := {label:_commit.bind(s,p,query)}
			confirmed.merge(out)
			return confirmed
		out[label] = _commit.bind(s,p,query)
	return out

static func _select(s: GameState,p: int,query: Dictionary,index: int,step: int) -> Dictionary:
	if query.closed or query.picked.size() != step or index in query.picked: return {}
	query.picked.append(index)
	return _list(s,p,query)

static func _commit(s: GameState,p: int,query: Dictionary) -> void:
	if query.closed: return
	query.closed = true
	var deck := s.deck[p]
	if s.is_game_over or deck.slice(0,query.top.size()) != query.top: return
	for i: int in query.picked: s.hand[p].append(query.top[i])
	var indices: Array = query.picked.duplicate()
	indices.sort()
	indices.reverse()
	for i: int in indices: deck.remove_at(i)
	deck.shuffle()

static func recover(s: GameState,p: int,id: String) -> Dictionary:
	var out := {}
	for index in s.graveyard[p].size():
		var c: CardData = s.graveyard[p][index]
		if not s.can_move_grave(p,c,"hand",p): continue
		match id:
			"G1-01":
				if "玄兵" not in c.subtypes: continue
			"G1-31":
				if c.card_type != R.SPIRIT or c.total_cost > 3: continue
			"G1-67":
				if not R.Magic.is_spell(c) or c.total_cost < 4: continue
			"G1-82":
				if c.card_type != R.SPIRIT or not c.has_element(Enums.Element.WIND) or not c.has_soul_arm: continue
			_: continue
		var extra := id in ["G1-01","G1-82"]
		out["回手 · 墓地%d · %s%s" % [index+1,c.card_name,"，抽1张" if extra else ""]] = _recover.bind(s,p,c,extra)
	return R.optional(out,"不回收")

static func _recover(s: GameState,p: int,c: CardData,extra: bool) -> void:
	if c not in s.graveyard[p] or not s.can_move_grave(p,c,"hand",p) or s.is_game_over: return
	if c.is_extra_deck:
		s.move_card_to_removed(p,c,"graveyard")
		return
	c = s.take_grave_entry({"owner":p,"index":s.graveyard[p].find(c),"card":c})
	s.hand[p].append(c)
	s.refresh_print_effects()
	if extra: R.draw(s,p)

static func discard_choice(s: GameState,p: int,reveal: bool = false) -> Dictionary:
	var out := {}
	for i in s.hand[p].size():
		var c: CardData = s.hand[p][i]
		var label := "%s舍弃 · 手牌%d · %s" % ["检视 · " if reveal else "",i+1,c.card_name]
		out[label] = _discard.bind(s,p,i,c)
	return out

static func _discard(s: GameState,p: int,index: int,c: CardData) -> void:
	if index >= s.hand[p].size() or s.hand[p][index] != c: return
	s.discard_card(p,c,"hand",index)
