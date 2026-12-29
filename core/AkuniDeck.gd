extends RefCounted

const ID := "M9-08"
const FIRE := Enums.Element.FIRE
const SPIRIT := Enums.CardType.BATTLE_SPIRIT

static func is_spirit_source(s: GameState,c: CardData) -> bool:
	return c and c.card_type == SPIRIT and not s.current_effect_from_stone

static func protected_deck(s: GameState,p: int,actor: int,c: CardData) -> bool:
	return actor == 1-p and s.used.has(_key(p)) and is_spirit_source(s,c)

static func sent(s: GameState,p: int,c: CardData) -> void:
	if c.attack_power % 2 == 0 or not is_spirit_source(s,s.current_effect_card) or s.mana_count(p,FIRE) < 2: return
	var observer := _observer(s,p)
	if observer:
		s.queue_card_event(p,observer,_choices,{"grave_entry":{"card":c,"owner":p,"index":s.graveyard[p].size()-1}})

static func _observer(s: GameState,p: int) -> CardData:
	for c: CardData in s.stones[p]:
		if c.id == ID: return c
	for u: UnitInstance in preload("res://core/M1Units.gd").all_units(s.boards[p]):
		if u.card_data.id == ID and not preload("res://core/FantasyEvents.gd").triggers_blocked(s,u): return u.card_data
	return null

static func _key(p: int) -> String:
	return "akuni_deck_immune:%d" % p

static func _can_return(s: GameState,event: Dictionary) -> bool:
	var p: int = event.owner_id
	var entry: Dictionary = event.grave_entry
	return s.matches_grave_entry(entry) and s.can_move_grave(p,entry.card,"deck",p)

static func _choices(s: GameState,event: Dictionary) -> Dictionary:
	if not _can_return(s,event): return {}
	return {"阿国 · %s 放回卡组底" % event.grave_entry.card.card_name:_return_card.bind(s,event),"不发动 · 阿国":func() -> void: pass}

static func _return_card(s: GameState,event: Dictionary) -> void:
	if not _can_return(s,event): return
	var p: int = event.owner_id
	s.deck[p].append(s.take_grave_entry(event.grave_entry))
	s.used[_key(p)] = true
