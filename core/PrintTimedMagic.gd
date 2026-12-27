extends RefCounted

const Runes := preload("res://core/PrintRunes.gd")
const ORBS := ["S11-C21","S8-112","S9-109","SA-106"]
const PLACED := ORBS + ["KS-99","MR-80"]

static func _ready(s: GameState,p: int,i: int,c: CardData,serial: int) -> bool:
	if not s.boards[p].matches_magic(i,c,serial) or not CardEffectRuntime.permits_timing(s,p,c,"ACTIVATE"): return false
	if c.id in ORBS: return not s.deck[p].is_empty()
	if c.id == "MR-80": return p == s.active_player_id and s.curse_counters[p] >= 2
	return true

static func choices(s: GameState,p: int,i: int,c: CardData) -> Dictionary:
	var b := s.boards[p]
	if not s.has_priority(p) or i < 0 or i >= b.magic_slots.size(): return {}
	var serial := b.magic_generation[i]
	var key := "timed_magic:%d:%d" % [p,serial]
	var ready := _ready.bind(s,p,i,c,serial)
	if s.used.has(key) or not ready.call(): return {}
	var choices := {}
	if c.id in ORBS: choices["检视卡组顶一张"] = _inspect.bind(s,p)
	if c.id == "KS-99": choices["对方本回合不能使用魔法"] = _silence.bind(s,1-p)
	if c.id == "MR-80":
		for target: CardData in s.graveyard[p]:
			if target.card_type == Enums.CardType.BATTLE_SPIRIT and "妖怪道士" in target.card_name:
				choices["移除两个诅咒指示物 · 回手 "+target.card_name] = _recover.bind(s,p,target)
	for label: String in choices:
		choices[label] = Runes.Activation.new(s,p,c,key,ready,choices[label]).command()
	return choices

static func _silence(s: GameState,p: int) -> void:
	s.used["silence%d" % p] = true

static func _inspect(s: GameState,p: int) -> Dictionary:
	if s.deck[p].is_empty(): return {}
	var card: CardData = s.deck[p].front()
	var title := "检视 · %s · " % card.card_name
	return {title+"放回卡组顶":_return_top.bind(s,p,card,false),title+"放到卡组底":_return_top.bind(s,p,card,true)}

static func _return_top(s: GameState,p: int,card: CardData,bottom: bool) -> void:
	if bottom and not s.deck[p].is_empty() and s.deck[p].front() == card:
		s.deck[p].append(s.deck[p].pop_front())

static func _recover(s: GameState,p: int,target: CardData) -> void:
	if p != s.active_player_id or s.curse_counters[p] < 2 or target not in s.graveyard[p]: return
	s.curse_counters[p] -= 2
	s.graveyard[p].erase(target)
	s.hand[p].append(target)
