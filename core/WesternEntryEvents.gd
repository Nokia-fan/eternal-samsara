extends RefCounted

const A := preload("res://core/M23Actions.gd")
const R := preload("res://core/EarlyRules.gd")
const Field := preload("res://core/M23Field.gd")
const Magic := preload("res://core/FieldMagic.gd")
const NINE := "P3-X03"
const APE := "P3-X20"
const KINGDOM := "P3-X37"

static func after_destroy(s: GameState,u: UnitInstance,source: UnitInstance,controller: int) -> void:
	var p := u.owner_id
	if controller < 0: controller = source.owner_id if source else s.current_effect_controller
	if controller != 1-p or not A.spirit(u.card_data,"妖魔") or s.mana_count(p) < 3 or s.mana_count(p,Enums.Element.FIRE) < 1: return
	var card := CardDatabase.get_card(NINE)
	if card in s.hand[p]:
		s.queue_card_event(p,card,_nine,{"effect_kind":"rule"})

static func _nine(s: GameState,e: Dictionary) -> Dictionary:
	var p: int = e.owner_id
	if s.mana_count(p) < 3 or s.mana_count(p,Enums.Element.FIRE) < 1: return {}
	var places := PrintDuel.placement_options(s,p,e.card,s.hand[p],false,A.draw.bind(s,p))
	return A.optional(places,"九灵元圣")

static func stone_increased(s: GameState,q: int,played: bool,unit: UnitInstance) -> void:
	var source := s.current_effect_card if s.current_effect_card else (unit.card_data if unit else null)
	if played or s.current_effect_controller != q or s.current_effect_from_stone or not A.spirit(source): return
	var p := 1-q
	var card := CardDatabase.get_card(APE)
	if card in s.hand[p]:
		s.queue_card_event(p,card,_ape,{"effect_kind":"rule"})

static func _ape(s: GameState,e: Dictionary) -> Dictionary:
	var p: int = e.owner_id
	return A.optional(PrintDuel.placement_options(s,p,e.card,s.hand[p],false,_ape_targets.bind(s,p,e.card,{},2)),"碧空尽")

static func _ape_targets(s: GameState,p: int,c: CardData,first: Dictionary,left: int) -> Dictionary:
	var choices := {}
	var items: Array[Dictionary] = []
	for item: Dictionary in Field.entries(s,p,c,[1-p]):
		if Field._target(s,p,c,item,"field",-1,false): items.append(item)
	if left == 2 and items.size() < 2: return {}
	for item: Dictionary in items:
		if item.label == first.get("label"): continue
		choices["破坏 · "+item.label] = _ape_targets.bind(s,p,c,item,1) if left == 2 else _ape_destroy.bind(s,p,c,[first,item])
	return A.once(choices)

static func _ape_destroy(s: GameState,p: int,c: CardData,items: Array) -> void:
	var q := 1-p
	for item: Dictionary in items:
		if not Field._target(s,p,c,item,"field",-1,false): continue
		match item.kind:
			"unit": R.Members.leave(s,item.unit.current_target(),s.graveyard[q],null,true,false,p)
			"magic": Magic.destroy_target(s,q,item.item,p,c)
			"arm": Field.remove_arm(s,item.unit.current_target(),item.arm,s.graveyard[q])
			"formation": preload("res://core/Formations.gd").move_by_effect(s,q,p,true)
			"stone": s.move_stone_out(q,s.stone_index(q,item.serial),"grave")

static func card_entered(s: GameState,q: int,entered: CardData,cost: int = -1) -> void:
	if (entered.total_cost if cost < 0 else cost) < 5: return
	var p := 1-q
	for item: Dictionary in Magic.entries(s,p,false):
		if item.card.id == KINGDOM:
			s.queue_card_event(p,item.card,_kingdom,{"item":item})

static func _kingdom(s: GameState,e: Dictionary) -> Dictionary:
	var p: int = e.owner_id
	if not Magic.present(s,p,e.item): return {}
	var choices := {}
	for candidate: CardData in s.hand[p]:
		if not A.spirit(candidate,"妖魔") or candidate.total_cost < 5 or s.mana_count(p,candidate.primary_element) < 1: continue
		choices.merge(PrintDuel.placement_options(s,p,candidate,s.hand[p],false,_kingdom_draw.bind(s,p)))
	return A.optional(choices,"狮驼国")

static func _kingdom_draw(s: GameState,p: int) -> Dictionary:
	return A.optional({"狮驼国 · 抽一张牌":A.draw.bind(s,p)},"不抽牌")
