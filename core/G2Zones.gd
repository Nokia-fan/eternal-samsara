extends RefCounted

## 102.2、600、826。检查来源和去向，不能把整类区域封锁误作「不能移出游戏」。
const Units := preload("res://core/M1Units.gd")
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const SPELLS := [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL]

static func can_move_grave(s: GameState, p: int, card: CardData, destination: String = "") -> bool:
	if not card: return false
	if not s.print_mode: return true
	if destination == "deck" and card.id == "G2-73": return false
	if "黄道" in card.card_name: return true
	# 209.5.b–c。来源在墓地仍有规则效果，墓地失效时不适用。
	if not GameState.Packs.M23.grave_muted(s):
		for c: CardData in s.graveyard[p]:
			if c and c.id == "G2-39": return false
	for ally: UnitInstance in Units.all_units(s.boards[p]):
		if ally.has_skill("G2-39"): return false
	return true

static func can_enter_from(s: GameState, p: int, card: CardData, origin: String) -> bool:
	if not card: return false
	if not s.print_mode: return true
	if origin in ["grave","graveyard"]: return can_move_grave(s,p,card)
	if origin in ["deck","extra","extra_deck"] and s.used.has("g2_seal_iii_%d" % p):
		return card.card_type != SPIRIT and card.card_type not in SPELLS
	return true

## 跨方放置时查原墓地的控制者和新战区的控制者。绝不按同一编号出现在某区推断来源。
static func can_place(s: GameState, p: int, card: CardData, source: Array) -> bool:
	for q in 2:
		if is_same(source,s.graveyard[q]): return s.can_move_grave(q,card,"field",p)
		if is_same(source,s.deck[q]): return not s.deck_immune_to_effect(q) and s.can_enter_from(p,card,"deck")
		if is_same(source,s.extra_deck[q]): return s.can_enter_from(p,card,"extra")
	return true

static func blocks_return(s: GameState, u: UnitInstance, destination: Array) -> bool:
	if not s.print_mode or not u or not u.has_skill("G2-73"): return false
	return is_same(destination,s.deck[0]) or is_same(destination,s.deck[1])
