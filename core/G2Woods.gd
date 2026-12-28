extends RefCounted

const Units := preload("res://core/M1Units.gd")
const Targets := preload("res://core/G2Targets.gd")
const Fantasy := preload("res://core/FantasyEvents.gd")
const SPIRIT := Enums.CardType.BATTLE_SPIRIT

## 924.3。额外构筑卡要求回底会改为移出，不能用已经移出的副本重复满足回底。
static func _wood(c: CardData) -> bool:
	return c and c.card_type == SPIRIT and "木灵" in c.subtypes and not c.is_extra_deck

static func leave(s: GameState, u: UnitInstance, destination: String, destroyed: bool, controller: int) -> void:
	var p := u.owner_id
	if not u.has_skill("G2-93") or controller != 1-p or destination != "grave" or not destroyed: return
	if Fantasy.triggers_blocked(s,u) or GameState.Packs.M23.grave_muted(s): return
	if not s.removed[p].any(_wood): return
	var owner := u.true_owner()
	var index := s.graveyard[owner].rfind(u.card_data)
	if index < 0 or not s.can_move_grave(owner,u.card_data,"field",p): return
	# 追踪刚刚送墓的副本。同名旧卡或第二次进墓不能替代该次离场。
	var ticket := u.card_data.duplicate() as CardData
	s.graveyard[owner][index] = ticket
	s.queue_card_event(p,ticket,_reform,{"grave_owner":owner})

static func _reform(s: GameState, event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	var source: Array = s.graveyard[event.grave_owner]
	var places := PrintDuel.placement_options(s,p,event.card,source)
	if places.is_empty(): return {}
	var out := {}
	for i in s.removed[p].size():
		var c: CardData = s.removed[p][i]
		if _wood(c):
			out["桉杏 · 移出区%d · %s回底" % [i+1,c.card_name]] = _choose_slot.bind(s,event,i,c)
	if not out.is_empty(): out["不发动 · 桉杏留墓"] = Targets.no
	return out

static func _choose_slot(s: GameState, event: Dictionary, index: int, material: CardData) -> Dictionary:
	var p: int = event.owner_id
	if index >= s.removed[p].size() or s.removed[p][index] != material: return {}
	var source: Array = s.graveyard[event.grave_owner]
	var places := PrintDuel.placement_options(s,p,event.card,source)
	var out := {}
	for title: String in places:
		out[title] = _return.bind(s,event,index,material,title)
	return out

static func _return(s: GameState, event: Dictionary, index: int, material: CardData, title: String) -> Dictionary:
	var p: int = event.owner_id
	var seats := _choose_slot(s,event,index,material)
	if not seats.has(title): return {}
	s.deck[p].append(s.removed[p].pop_at(index))
	var source: Array = s.graveyard[event.grave_owner]
	return PrintDuel.resolve(PrintDuel.placement_options(s,p,event.card,source)[title])

static func abilities(s: GameState, u: UnitInstance) -> Dictionary:
	if not u.has_skill("G2-94"): return {}
	var p := u.owner_id
	if Targets.units(s,p,u.card_data,p).is_empty(): return {}
	var out := {}
	var seen := {}
	for i in s.removed[p].size():
		var c: CardData = s.removed[p][i]
		if not _wood(c): continue
		seen[c] = int(seen.get(c,0))+1
		var mark := {"card":c,"copy":seen[c]}
		out["轻木 · 移出区%d · %s回底" % [i+1,c.card_name]] = EffectChain.preselect(_defense.bind(s,p,u.card_data,mark))
	return Units.activation(s,u,"轻木",out,2)

static func _defense(s: GameState, p: int, c: CardData, mark: Dictionary) -> Dictionary:
	var out := {}
	if s.removed[p].count(mark.card) < mark.copy: return {}
	for t: UnitInstance in Targets.units(s,p,c,p):
		out[Targets.label(s,p,t)+" · +0/+10，攻防不能互换"] = _protect.bind(s,p,c,mark,t)
	return out

## 303.5.b、826.2。第二个对象先离场，前段仍可回底。回底落空则不处理后段。
static func _protect(s: GameState, p: int, c: CardData, mark: Dictionary, target: UnitInstance) -> void:
	if s.removed[p].count(mark.card) < mark.copy: return
	s.removed[p].erase(mark.card)
	s.deck[p].append(mark.card)
	var t := target.current_target()
	if not Targets.present(s,t) or t.owner_id != p or t.card_data.card_type != SPIRIT: return
	if not Units.targetable(s,p,c,t): return
	t.temporary_stat_exchange_blocked = true
	PrintDuel._m1_apply_temp_stats(s,t,0,10,c)
