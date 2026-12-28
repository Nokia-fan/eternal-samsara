extends RefCounted

const Rules := preload("res://core/StoneRules.gd")
const Damage := preload("res://core/FantasyDamage.gd")
const COLORS := {"M13-20":Enums.Element.WATER,"M13-27":Enums.Element.WIND,
	"M13-51":Enums.Element.DARK,"M14-39":Enums.Element.EARTH}

static func handles(c: CardData) -> bool:
	return c != null and c.id in COLORS

static func support(c: CardData) -> String:
	return "规则 · 展示并盖放二重命运，将自身放置进战区。进入战区触发抽2张" if handles(c) else ""

## M11-80。发动后才随机翻开，固定这一张的下标，重新打开选位菜单不会重抽。
static func sea_options(s: GameState, event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	if not s.destiny_sea_active[p] or s.destiny_sea[p].is_empty(): return {}
	if event.kind == "sea":
		return {"是 · 随机翻开一张战魂":_reveal.bind(s,p),"否 · 保留盖放":func() -> void: pass}
	var index: int = event.index
	if index >= s.destiny_sea[p].size() or s.destiny_sea[p][index] != event.card: return {}
	return PrintDuel.placement_options(s,p,event.card,s.destiny_sea[p],false,Callable(),index)

static func _reveal(s: GameState, p: int) -> void:
	if not s.destiny_sea_active[p]: return
	var candidates: Array[int] = []
	for i in s.destiny_sea[p].size():
		var c: CardData = s.destiny_sea[p][i]
		if c.card_type == Enums.CardType.BATTLE_SPIRIT: candidates.append(i)
	if candidates.is_empty(): return
	# 840.3 先随机再检查能否进场。无合法位置时牌仍盖在原位，不重抽、不触发。
	var index: int = candidates.pick_random()
	s.pending_leave_triggers.push_front({"kind":"sea_place","owner_id":p,"card":s.destiny_sea[p][index],"index":index})

static func hand_options(s: GameState, p: int, c: CardData) -> Dictionary:
	return _pick(s,p,c,[])

static func _legal(s: GameState, p: int, c: CardData, selected: Array) -> bool:
	if not handles(c) or not s.has_priority(p) or not s.destiny_sea_active[p]: return false
	if s.mana_count(p) < 3 or s.available_mana(p).count(COLORS[c.id]) < 2: return false
	if PrintDuel.placement_options(s,p,c,s.hand[p]).is_empty(): return false
	for card: CardData in selected:
		if s.hand[p].count(card) < selected.count(card)+int(card == c): return false
	return true

## 833.1。任意张从一张开始。为自身保留一张，其他同名副本仍可展示。
static func _pick(s: GameState, p: int, c: CardData, selected: Array) -> Dictionary:
	if not _legal(s,p,c,selected): return {}
	var options := {}
	if not selected.is_empty():
		var names := PackedStringArray()
		for card: CardData in selected: names.append(card.card_name)
		options["展示并盖放%s · 放置%s" % ["、".join(names),c.card_name]] = Rules.Command.new(_place.bind(s,p,c,selected)).as_callable()
	for card: CardData in s.hand[p]:
		if "二重命运" not in card.subtypes or s.hand[p].count(card) <= selected.count(card)+int(card == c): continue
		var label := "规则 · 选择%s（%s）盖入命运之海" % [card.card_name,card.id]
		options[label] = Rules.Command.new(_pick.bind(s,p,c,selected+[card])).as_callable()
	return options

static func _place(s: GameState, p: int, c: CardData, selected: Array) -> Dictionary:
	if not _legal(s,p,c,selected): return {}
	for card: CardData in selected:
		s.hand[p].erase(card)
		s.destiny_sea[p].append(card)
	return PrintDuel.placement_options(s,p,c,s.hand[p])

static func entry_options(s: GameState, u: UnitInstance) -> Dictionary:
	if not u or not handles(u.card_data) or s.is_game_over or u.effects_suppressed_this_turn: return {}
	var p := u.owner_id
	var c := u.card_data
	if u not in s.boards[p].face_up_units(): return {}
	if c.id != "M14-39" and s.available_mana(p).count(COLORS[c.id]) < 2: return {}
	if c.id != "M13-27": return {"进入战区 · 抽2张":_draw.bind(s,p,c,null)}
	var options := {"抽2张 · 防止我方玩家的下一次伤害":_draw.bind(s,p,c,null)}
	for target: UnitInstance in s.boards[p].face_up_units():
		if target.card_data.card_type != Enums.CardType.BATTLE_SPIRIT or not target.allows_effect(p,c): continue
		var side := "攻击" if target.current_zone == Enums.ZoneType.ATTACK_ZONE else "防守"
		var label := "抽2张 · 防止%s区%d %s的下一次伤害" % [side,target.slot_index+1,target.card_data.card_name]
		options[label] = _draw.bind(s,p,c,target)
	return options

static func _draw(s: GameState, p: int, c: CardData, target: UnitInstance) -> Dictionary:
	for i in 2:
		if not s.draw_card(p): return {}
	match c.id:
		"M13-20":
			return {"治疗我方玩家8点":preload("res://core/FantasyActions.gd")._heal.bind(s,p,8),"不治疗":func() -> void: pass}
		"M13-27":
			if not target: s.used["M13-27:next:%d" % p] = true
			elif target in s.boards[p].face_up_units() and target.allows_effect(p,c): Damage.protect_next(s,target)
		"M13-51":
			s.used["M13-51:grave:%d" % p] = true
	return {}
