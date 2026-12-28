extends RefCounted

const Runes := preload("res://core/PrintRunes.gd")
const ORBS := ["S11-C21","S8-112","S9-109","SA-106"]
const HATCH := ["FH-98","G1-26","GT-134"]
const PLACED := ORBS + HATCH + ["KS-99","MR-80"]

static func _ready(s: GameState,p: int,i: int,c: CardData,serial: int) -> bool:
	if not s.boards[p].matches_magic(i,c,serial) or not CardEffectRuntime.permits_timing(s,p,c,"ACTIVATE"): return false
	if c.id in HATCH: return p == s.active_player_id and not s.deck[p].is_empty()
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
	if c.id in HATCH:
		# 303.2、303.4、826.3。场上目标在起动时指定，卡组内个别卡在结算时选。
		for target: UnitInstance in b.face_up_units():
			for kind: String in ["龙","鸟"]:
				if not _can_return(s,p,c,target,kind): continue
				var label := "宣言%s · 回卡组底 · %s" % [kind,PrintDuel.TurnUnits.name_at(target)]
				choices[label] = Runes.Activation.new(s,p,c,key,
					_hatch_ready.bind(s,p,i,c,serial,target,kind),_hatch.bind(s,p,c,target,kind)).command()
		return choices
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

static func _can_return(s: GameState,p: int,c: CardData,u: UnitInstance,kind: String) -> bool:
	return u in s.boards[p].face_up_units() and u.card_data.card_type == Enums.CardType.BATTLE_SPIRIT \
		and kind in u.card_data.subtypes and not u.blocks_effect_move() and u.allows_effect(p,c)

static func _hatch_ready(s: GameState,p: int,i: int,c: CardData,serial: int,u: UnitInstance,kind: String) -> bool:
	return _ready(s,p,i,c,serial) and _can_return(s,p,c,u,kind)

static func _hatch(s: GameState,p: int,c: CardData,u: UnitInstance,kind: String) -> Dictionary:
	var deck := s.deck[p]
	var names := PackedStringArray()
	for i in mini(5,deck.size()): names.append(deck[i].card_name)
	var shown := "展示 · " + "、".join(names) + " · "
	var out := {}
	for i in names.size():
		var card: CardData = deck[i]
		if card.card_type != Enums.CardType.BATTLE_SPIRIT or kind not in card.subtypes: continue
		var after := _return_hatched.bind(s,p,c,u,kind)
		var slots := PrintDuel.placement_options(s,p,card,deck,false,after,i)
		if not slots.is_empty():
			out[shown+"选第%d张 %s" % [i+1,card.card_name]] = PrintDuel.placement_options.bind(s,p,card,deck,false,after,i)
	if out.is_empty(): out[shown+"无可放置的"+kind] = func() -> void: pass
	return out

static func _return_hatched(s: GameState,p: int,c: CardData,u: UnitInstance,kind: String) -> void:
	var target := u.current_target()
	if _can_return(s,p,c,target,kind): s.leave_field(target,s.deck[p])
