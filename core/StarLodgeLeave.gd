extends RefCounted

const IDS := ["SS-03","SS-06","SS-22"]
const WIND := Enums.Element.WIND
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const Early := preload("res://core/EarlyRules.gd")
const Magic := preload("res://core/FieldMagic.gd")

static func destination(s: GameState,u: UnitInstance,pile: Array,by_card: bool) -> Array:
	var p := u.owner_id
	if u.card_data.id == "SS-03" and by_card and is_same(pile,s.deck[p]) and s.mana_count(p) >= 4 and s.mana_count(p,WIND) >= 1:
		return s.hand[p]
	return pile

static func enqueue(s: GameState,u: UnitInstance,pile: Array,by_card: bool) -> void:
	var c := u.card_data
	var p := u.owner_id
	match c.id:
		"SS-03":
			if by_card and s.boards[p].face_up_units().any(func(other: UnitInstance) -> bool: return _star(other.card_data)):
				s.queue_card_event(p,c,_bounce)
		"SS-06":
			if s.mana_count(p,WIND) >= 2: s.queue_card_event(p,c,_look_options)
			if is_same(pile,s.deck[u.true_owner()]) and s.mana_count(p,WIND) >= 2 and s.mana_count(p) >= 3:
				s.queue_card_event(p,c,_draw,{"effect_kind":"rule"})
		"SS-22":
			var key := "ss22:%d" % p
			if by_card and not s.used.has(key):
				s.used[key] = true
				s.queue_card_event(p,c,_return_guard,{"pile":pile})

static func _star(c: CardData) -> bool:
	return c.card_type == Enums.CardType.BATTLE_SPIRIT and ("星宿" in c.subtypes or "四象" in c.subtypes)

static func _bounce(s: GameState,event: Dictionary) -> Dictionary:
	var options := {}
	var p: int = event.owner_id
	var c: CardData = event.card
	for u: UnitInstance in Early.Members.all_units(s.boards[1-p]):
		if Early.target(s,p,c,u,true):
			options["亢宿 · "+Early.label(p,u)] = Early.move.bind(s,p,c,u,s.hand[1-p])
	for item: Dictionary in Magic.entries(s,1-p,true,c,true):
		if Magic.can_move(s,1-p,item,p):
			options["亢宿 · "+item.label] = Magic.return_to_hand.bind(s,1-p,item,p,c)
	return options

static func _draw(s: GameState,event: Dictionary) -> Dictionary:
	return {"心宿 · 抽一张":s.draw_card.bind(event.owner_id)}

static func _look_options(s: GameState,event: Dictionary) -> Dictionary:
	return {"心宿 · 检视卡组顶四张":_look.bind(s,event.owner_id)}

static func _look(s: GameState,p: int) -> Dictionary:
	var options := {}
	var pile := s.deck[p]
	var viewed := PackedStringArray()
	for index in mini(4,pile.size()): viewed.append((pile[index] as CardData).card_name)
	var detail := "牌库顶 · "+"、".join(viewed)
	for index in viewed.size():
		var c: CardData = pile[index]
		if not _star(c): continue
		var cost := c.duplicate() as CardData
		var colored := 0
		for n: int in c.element_cost.values(): colored += n
		cost.total_cost = maxi(colored,c.total_cost-1)
		if not s.meets_mana(p,cost): continue
		for slot in 3:
			if not s.boards[p].is_slot_empty(ATK,slot) or not s.boards[p].allows_unit(c) or not s.can_enter_from(p,c,"deck"): continue
			var label := "%s · 顶牌%d" % [PrintDuel.placement_label(c,ATK,slot),index+1]
			options[EffectChain.private_detail(label,detail)] = _place_and_shuffle.bind(s,p,c,slot,index)
	options[EffectChain.private_detail("不放置 · 洗牌",detail)] = _shuffle.bind(pile)
	return options

static func _shuffle(pile: Array) -> void:
	pile.shuffle()

static func _place_and_shuffle(s: GameState,p: int,c: CardData,slot: int,index: int) -> void:
	var pile := s.deck[p]
	PrintDuel._place_by_effect(s,p,c,pile,ATK,slot,false,Callable(),-1,index)
	pile.shuffle()

static func _return_guard(s: GameState,event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	var c: CardData = event.card
	var pile: Array = event.pile
	var options := {}
	if c not in pile or not s.boards[p].allows_unit(c): return options
	if is_same(pile,s.stones[p]): return options
	for slot in 3:
		if s.boards[p].is_slot_empty(DEF,slot):
			options[PrintDuel.placement_label(c,DEF,slot)] = PrintDuel._place_by_effect.bind(s,p,c,pile,DEF,slot,false,Callable())
	if not options.is_empty(): options["不放置 · 保留毕宿"] = _pass
	return options

static func _pass() -> void:
	pass
