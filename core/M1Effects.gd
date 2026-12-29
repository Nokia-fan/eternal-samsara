extends RefCounted

## M1 的场外事件。只记录触发时点保留的信息，实际选择交给公开的离场队列。
const Units := preload("res://core/M1Units.gd")

static func on_grave(s: GameState, p: int, c: CardData, zone: String, _destroyed: bool, _source: UnitInstance = null) -> void:
	if zone == "magic":
		preload("res://core/M1Earth.gd").magic(s,p,c)
		preload("res://core/M1Enchants.gd").grave(s,p,c)
	if zone == "field" and Units.key(c) == "M1-150" and not s.deck[p].is_empty():
		s.queue_card_event(p,c,_knight)

static func _knight(s: GameState, event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	if s.deck[p].is_empty(): return {}
	return {
		"奇怪的神眷骑士 · 检视卡组寻找菲尼斯":_find_knight.bind(s,p),
		"不发动 · 保持卡组顺序":skip
	}

static func skip() -> void:
	pass

static func _find_knight(s: GameState, p: int) -> Dictionary:
	if s.deck_immune_to_effect(p): return {}
	var choices := {}
	for c: CardData in s.deck[p]:
		if c.card_name != "菲尼斯": continue
		choices["展示菲尼斯 · %s · 加入手牌后洗牌" % c.id] = _take_knight.bind(s,p,c)
	if choices.is_empty(): s.deck[p].shuffle()
	return choices

static func _take_knight(s: GameState, p: int, c: CardData) -> void:
	if s.deck_immune_to_effect(p) or c not in s.deck[p] or c.card_name != "菲尼斯": return
	s.deck[p].erase(c)
	s.hand[p].append(c)
	s.deck[p].shuffle()

static func on_end(s: GameState, p: int) -> void:
	preload("res://core/M1Enchants.gd").on_end(s,p)
	var key := "M1-79:end:%d" % p
	for c: CardData in s.used.get(key,[]):
		if c in s.removed[p] and s.boards[p].allows_unit(c):
			s.queue_card_event(p,c,_return_fire)
	s.used.erase(key)

static func _return_fire(s: GameState, event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	return PrintDuel.placement_options(s,p,event.card,s.removed[p])
