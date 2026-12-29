extends RefCounted

## 云麒麟的三个自动条件独立判断。护盾触发看实际防止量和伤害类别，不看预估值。
const Costs := preload("res://core/M23Effects.gd")
const Units := preload("res://core/M1Units.gd")
const Targets := preload("res://core/G2Targets.gd")
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const WIND := Enums.Element.WIND
const FIRE := Enums.Element.FIRE
const EARTH := Enums.Element.EARTH

static func _angel(c: CardData) -> bool:
	return c.card_type == SPIRIT and ("虚华" in c.subtypes or "空暝" in c.subtypes)

static func bonus(s: GameState, u: UnitInstance) -> Vector2i:
	var amount := 3 if preload("res://core/G2Zodiac.gd").blessed(s,u) else 0
	var p := u.owner_id
	u.g2_advance = false
	u.g2_flying = false
	if u.has_skill("G2-48"):
		if Costs.meets(s,p,{FIRE:1}):
			amount += 2
			u.g2_advance = true
		if Costs.meets(s,p,{EARTH:1}):
			amount += 2
			u.enchanted_regeneration += 3
		if Costs.meets(s,p,{WIND:1}):
			amount += 2
			u.g2_flying = true
	if _angel(u.card_data):
		for ally: UnitInstance in Units.all_units(s.boards[p]):
			if ally.has_skill("G2-74") and u.allows_effect(p,ally.card_data):
				u.g2_advance = true
				u.g2_flying = true
				break
	return Vector2i(amount,amount)

static func prevented(s: GameState, u: UnitInstance, combat: bool) -> void:
	var card := u.card_data
	if not card or card.id not in ["G2-71","G2-72","G2-73"]: return
	if not combat and card.id != "G2-72": return
	if preload("res://core/FantasyEvents.gd").triggers_blocked(s,u): return
	if not Costs.meets(s,u.owner_id,{WIND:2 if card.id == "G2-73" else 1}): return
	s.queue_card_event(u.owner_id,card,_choices,{"unit":u})

static func _choices(s: GameState, event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	var out := {}
	var u: UnitInstance = event.unit
	match event.card.id:
		"G2-71":
			for target: UnitInstance in Targets.units(s,p,event.card,1-p):
				out["醍醐天使 · 本回合不能攻击 · "+Targets.label(s,p,target)] = _halt.bind(s,p,event.card,target)
		"G2-72":
			if Targets.present(s,u) and u.allows_effect(p,event.card):
				out["神怡天使 · 移回手牌"] = _return.bind(s,u)
				out["不发动 · 神怡天使"] = Targets.no
		"G2-73":
			if not s.deck[p].is_empty():
				out["雷迪克 · 检视卡组，最多放置两张五攻战魂"] = _place.bind(s,p,2)
				out["不发动 · 雷迪克"] = Targets.no
	return out

static func _halt(s: GameState, p: int, card: CardData, target: UnitInstance) -> void:
	if target in Targets.units(s,p,card,1-p): target.apply_effect_flag(&"no_attack_this_turn",p)

static func _return(s: GameState, u: UnitInstance) -> void:
	if Targets.present(s,u) and u.allows_effect(u.owner_id,u.card_data):
		Units.leave(s,u,s.hand[u.owner_id])

static func _place(s: GameState, p: int, left: int) -> Dictionary:
	var out := {}
	if left > 0:
		for c: CardData in s.deck[p]:
			if not _angel(c) or c.attack_power != 5: continue
			out.merge(PrintDuel.placement_options(s,p,c,s.deck[p],false,_place.bind(s,p,left-1)))
	if out.is_empty():
		s.deck[p].shuffle()
	elif left < 2:
		out["完成 · 不再放置，洗牌"] = _shuffle.bind(s,p)
	return out

static func _shuffle(s: GameState, p: int) -> void:
	s.deck[p].shuffle()
