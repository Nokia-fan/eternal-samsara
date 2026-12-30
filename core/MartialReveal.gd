extends RefCounted
## 303.4、826。先确定公开对象，结算时展示手牌，再处理后段。
const A := preload("res://core/M23Actions.gd")
const Moves := preload("res://core/M1Units.gd")
const Show := preload("res://core/M1Actions.gd")
const Magic := preload("res://core/FieldMagic.gd")
const Look := preload("res://core/M23Look.gd")
const Act := preload("res://core/ActivatedEffect.gd")
const ENTRY := ["M6-02","M6-34","M6-35","M6-52","M6-53"]
const MANUALS := ["M6-78","M6-87"]

static func entries(s: GameState,u: UnitInstance,played: bool) -> Dictionary:
	var p := u.owner_id
	var c := u.card_data
	if c.id == "FH-55":
		if not played or s.hand[p].is_empty(): return {}
		var search := Look.begin.bind(s,p,-1,_hippo,1,1,"shuffle","show")
		return A.optional({"舍弃一张手牌 · 检索河马": A.discard.bind(s,p,Callable(),search)})
	if not Show.can_show(s,p): return {}
	var out := {}
	match CardDatabase.canonical_id(c):
		"M6-02","M6-34":
			var dp := 2 if CardDatabase.canonical_id(c) == "M6-02" else 0
			out["自身 +2/+%d" % dp] = _boost.bind(s,p,c,u,2,dp)
		"M6-35":
			for q: int in [1-p,p]:
				for item: Dictionary in Magic.entries(s,q,true,c,p != q):
					if Magic.can_move(s,q,item,p) and A.magic_valid(s,p,c,q,item):
						out["魔法回卡组底 · "+Magic.target_label(p,q,item)] = _bottom_magic.bind(s,p,c,q,item)
		"M6-52":
			out = Moves.movement(s,p,c)
		"M6-53":
			out["检视卡组并展示一张秘笈魔法"] = Look.begin.bind(s,p,-1,A.spell.bind("秘笈"),1,1,"shuffle","show")
	for label: String in out.keys():
		var action: Callable = out[label]
		out.erase(label)
		out["展示武侠 · "+label] = _show.bind(s,p,Show.is_wuxia,action,1,[])
	return A.optional(out)

static func manuals(s: GameState,p: int,slot: int,c: CardData) -> Dictionary:
	var generation := s.boards[p].magic_generation[slot]
	var ready := func() -> bool: return s.boards[p].magic_slots[slot] == c and s.boards[p].magic_generation[slot] == generation
	var out := {}
	if CardDatabase.canonical_id(c) == "M6-78":
		if s.hand[p].is_empty(): return {}
		for u: UnitInstance in Moves.all_units(s.boards[p]):
			if not _panda_target(s,p,c,u): continue
			var title := "展示手牌 · +1/+1且伤害不可防止 · "+A.place_label(p,u,s)
			out[title] = _show.bind(s,p,_any,_panda_boost.bind(s,p,c,u),1,[])
	else:
		if p != s.active_player_id or s.hand[p].filter(Show.is_wuxia).size() < 2: return {}
		out["展示两张武侠战魂 · 抽一张"] = _show.bind(s,p,Show.is_wuxia,s.draw_batch.bind(p,1),2,[])
	return Act.wrap(s,p,"martial:%d:%d:%d" % [p,slot,generation],out,1,ready)

static func hippo_activation(s: GameState,u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	if not s.hand[p].any(_hippo): return {}
	var action := A.discard.bind(s,p,_hippo,_boost.bind(s,p,u.card_data,u,-2,2))
	return Moves.activation(s,u,"hippo_fh",{"舍弃河马 · 自身 -2/+2":action})

static func _show(s: GameState,p: int,filter: Callable,after: Callable,count: int,picks: Array) -> Dictionary:
	var options := {}
	var available := 0
	for i in s.hand[p].size():
		var c: CardData = s.hand[p][i]
		if not filter.call(c) or picks.any(func(entry: Dictionary) -> bool: return entry.index == i): continue
		available += 1
		var selected := picks + [{"index":i,"card":c}]
		options["展示手牌%d · %s" % [i+1,c.card_name]] = _selected.bind(s,p,filter,after,count,selected)
	if available + picks.size() < count: return {}
	return A.once(options)

static func _selected(s: GameState,p: int,filter: Callable,after: Callable,count: int,picks: Array) -> Dictionary:
	if picks.size() < count: return _show(s,p,filter,after,count,picks)
	for entry: Dictionary in picks:
		var i: int = entry.index
		if i >= s.hand[p].size() or s.hand[p][i] != entry.card or not filter.call(entry.card): return {}
	for entry: Dictionary in picks:
		s.card_revealed.emit(p,entry.card)
		A.revealed(s,p,entry.card)
	return PrintDuel.resolve(after)

static func _any(_card: CardData) -> bool:
	return true

static func _hippo(card: CardData) -> bool:
	return card and "河马" in card.card_name

static func _bottom_magic(s: GameState,p: int,c: CardData,q: int,item: Dictionary) -> void:
	if A.magic_valid(s,p,c,q,item):
		Magic.return_to_hand(s,q,item,p,c,false,true)

static func _boost(s: GameState,p: int,c: CardData,original: UnitInstance,ap: int,dp: int) -> void:
	var u := original.current_target()
	if u.owner_id == p and A.affects(s,p,c,u): A.boost(u,ap,dp)

static func _panda_target(s: GameState,p: int,c: CardData,u: UnitInstance) -> bool:
	return u.owner_id == p and Show.is_wuxia(u.card_data) and A.affects(s,p,c,u)

static func _panda_boost(s: GameState,p: int,c: CardData,original: UnitInstance) -> void:
	var u := original.current_target()
	if not _panda_target(s,p,c,u): return
	A.boost(u,1,1)
	u.temporary_unpreventable = true
