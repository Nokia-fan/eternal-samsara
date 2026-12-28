extends RefCounted

const BLADE := "SP-154"
const LIMIT := 3
const Magic := preload("res://core/FieldMagic.gd")

static func is_key(card: CardData) -> bool:
	return Magic.is_spell(card) and "神键" in card.subtypes

static func active(s: GameState,p: int) -> bool:
	if not s.print_mode or p not in [0,1]: return false
	# 209.5。此规则明确作用于额外卡组。被移出游戏后停止生效。
	for pile: Array in [s.extra_deck[p],s.graveyard[p]]:
		for card: CardData in pile:
			if card.id == BLADE: return true
	for unit: UnitInstance in s.boards[p].face_up_units():
		if unit.card_data.id == BLADE and not PrintDuel.FantasyDamage.non_keyword_suppressed(s,unit): return true
	return false

static func is_available(s: GameState,p: int,card: CardData) -> bool:
	return is_key(card) and active(s,p) and card in s.extra_deck[p]

static func can_enter(s: GameState,p: int,card: CardData) -> bool:
	return not is_key(card) or not active(s,p) or int(s.used.get(_count_key(p),0)) < LIMIT

static func entered(s: GameState,p: int,card: CardData) -> void:
	if s.print_mode and is_key(card):
		var key := _count_key(p)
		s.used[key] = int(s.used.get(key,0))+1

static func can_use(s: GameState,p: int,card: CardData) -> bool:
	return is_available(s,p,card) and s.can_enter_from(p,card,"extra_deck") \
		and can_enter(s,p,card) and s.permits_card(p,card) and s.can_pay_hand(p,card)

static func choices(s: GameState,p: int,card: CardData) -> Dictionary:
	if not can_use(s,p,card): return {}
	return PrintDuel.player_choices(s,p,card,null)

static func record_origin(s: GameState,p: int,card: CardData) -> void:
	# 银河空刃的构筑规则使本编号的所有合法副本都来自同一侧的额外卡组。
	s.galaxy_extra_origins[p][card.id] = true

static func was_in_extra(s: GameState,p: int,card: CardData) -> bool:
	return s.galaxy_extra_origins[p].has(card.id)

static func recover(s: GameState,p: int,card: CardData) -> void:
	if was_in_extra(s,p,card):
		s.removed[p].append(card)
		s.queue_banish_trigger(p,card,"graveyard")
	else:
		s.hand[p].append(card)

static func _count_key(p: int) -> String:
	return "galaxy_key_entries:%d" % p
