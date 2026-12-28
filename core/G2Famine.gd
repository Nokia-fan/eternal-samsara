extends RefCounted

## G2-134。进法力区的牌已失去合计费用，触发检查原印刷费用和实际来源。
const Costs := preload("res://core/M23Effects.gd")
const Fantasy := preload("res://core/FantasyEvents.gd")
const Targets := preload("res://core/G2Targets.gd")
const LIGHT := Enums.Element.LIGHT

static func stone(s: GameState, side: int, c: CardData, origin: String) -> void:
	if origin not in ["grave","graveyard","deck"] or c.total_cost < 4: return
	var p := 1-side
	if not Costs.meets(s,p,{LIGHT:2}): return
	for u: UnitInstance in Targets.Units.all_units(s.boards[p]):
		if u.has_skill("G2-134") and not Fantasy.triggers_blocked(s,u):
			s.queue_card_event(p,u.card_data,_destroy,{"source":u})

static func _destroy(s: GameState, event: Dictionary) -> Dictionary:
	return Targets.destroy_field(s,event.owner_id,event.source,[1-event.owner_id,event.owner_id],"饥荒 · 破坏")

static func leave(s: GameState, u: UnitInstance, effect_owner: int, combat: bool) -> void:
	var p := u.owner_id
	if not u.has_skill("G2-134") or (not combat and effect_owner == p): return
	if s.hand[1-p].size() <= 4 or not Costs.meets(s,p,{LIGHT:2}) or Fantasy.triggers_blocked(s,u): return
	# 选择手牌的是对方，效果仍属于饥荒的控制者。
	s.queue_card_event(1-p,u.card_data,_discard,{"effect_controller":p})

static func _discard(s: GameState, event: Dictionary) -> Dictionary:
	return Fantasy._famine(s,event.owner_id)
