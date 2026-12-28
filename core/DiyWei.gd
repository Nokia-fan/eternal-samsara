extends RefCounted
## 群友王小刚教了一个神的 SP-164。通常使用与无三的手牌规则分开处理。
const ID := "SP-164"
const Units := preload("res://core/M1Units.gd")
const Enchant := preload("res://core/M23Enchants.gd")
const Command := preload("res://core/StoneRules.gd").Command

static func wei_spirit(u: UnitInstance) -> bool:
	if u.card_data.card_type != Enums.CardType.BATTLE_SPIRIT or "三国" not in u.card_data.subtypes: return false
	return u.has_element(Enums.Element.FIRE)

static func fits(p: int,c: CardData,u: UnitInstance,alternate: bool = false) -> bool:
	return u.owner_id == p and u.card_data.card_type == Enums.CardType.BATTLE_SPIRIT \
		and (alternate or wei_spirit(u)) and u.allows_enchant(p,c)

static func _ready_rule(s: GameState,p: int,c: CardData) -> bool:
	return s.has_priority(p) and c in s.hand[p] and s.mana_count(p) >= 3 \
		and s.boards[p].sanctuary_available() and Enchant.available(s,p,c) and s.can_enter_from(p,c,"hand")

static func hand(s: GameState,p: int,c: CardData) -> Dictionary:
	var out := {}
	if not _ready_rule(s,p,c): return out
	for u: UnitInstance in Units.all_units(s.boards[p]):
		if fits(p,c,u,true):
			var label := "手牌规则 · 无3 · 结界于" + preload("res://core/M23Actions.gd").place_label(p,u,s)
			out[label] = Command.new(_attach.bind(s,p,c,u,s.current_turn)).as_callable()
	return out

static func _attach(s: GameState,p: int,c: CardData,u: UnitInstance,turn: int) -> void:
	if s.current_turn != turn or not _ready_rule(s,p,c): return
	if u not in Units.all_units(s.boards[p]) or not fits(p,c,u,true): return
	s.hand[p].erase(c)
	Enchant.attach(s,p,c,u)
	for entry: Dictionary in u.attached_enchantments:
		if entry.card == c: entry.wei_alternate = true
	s.rule_action_resolved(p)

static func active(s: GameState,p: int) -> bool:
	if s.mana_count(p) < 4: return false
	for u: UnitInstance in Units.all_units(s.boards[p]):
		for entry: Dictionary in u.attached_enchantments:
			if entry.card.id == ID and entry.owner_id == p:
				return preload("res://core/M23Effects.gd").meets(s,p,{Enums.Element.FIRE:2,Enums.Element.NEUTRAL:2})
	return false

static func flash(s: GameState,p: int,c: CardData) -> bool:
	return c.card_name in ["虎豹骑","虎卫军"] and active(s,p) and not preload("res://core/HandCost.gd").muted(s)
