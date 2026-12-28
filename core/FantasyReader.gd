extends RefCounted

## 各版 F·R 共用同一组唯一、卡牌免疫、代受伤害和起动式效果。
static func handles(c: CardData) -> bool:
	return c != null and c.card_type == Enums.CardType.BATTLE_SPIRIT and c.unique_group == "F·R"

static func _can_start(s: GameState, u: UnitInstance) -> bool:
	if not u or not u.is_fantasy_reader(): return false
	var p := u.owner_id
	if not s.has_priority(p) or s.mana_count(p) < 3: return false
	if not preload("res://core/M1Units.gd").active(s,u) or s.effect_chain.has_pending(u.card_data,"",p,"field",u): return false
	return not _candidates(s,p).is_empty()

static func activation_options(s: GameState, u: UnitInstance) -> Dictionary:
	if not _can_start(s,u): return {}
	# 303.4.b 连锁只公开起动本身。结算时由控制者在手牌中选择，再选择战位。
	var choices := {"起动 · 放置一张手牌中的幻典战灵":_choose_card.bind(s,u.owner_id)}
	return EffectChain.ActivatedModel.wrap(s,u.owner_id,"reader:%d" % u.get_instance_id(),choices,1,_can_start.bind(s,u),Callable(),u)

static func _candidates(s: GameState, p: int) -> Array[CardData]:
	var cards: Array[CardData] = []
	var board := s.boards[p]
	if not board.defense_slots.has(null) and not board.attack_slots.has(null): return cards
	for card: CardData in s.hand[p]:
		if card.card_type not in [Enums.CardType.BATTLE_SPIRIT,Enums.CardType.VEHICLE]: continue
		if "幻典战灵" in card.subtypes and board.allows_unit(card) and card not in cards:
			cards.append(card)
	return cards

static func _choose_card(s: GameState, p: int) -> Dictionary:
	# 304.1.f 门槛与次数在宣言时检查。响应后没有合法放置，已起动的次数也不退还。
	if not s.can_resolve_effect_for(p): return {}
	var choices := {}
	for card: CardData in _candidates(s,p):
		choices["放置 · %s（%s）" % [card.card_name,card.id]] = PrintDuel.placement_options.bind(s,p,card,s.hand[p])
	return preload("res://core/M23Actions.gd").once(choices)
