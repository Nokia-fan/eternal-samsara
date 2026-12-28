extends RefCounted

## 209.5、303.2、601.3–4。选择期间不移牌，战区已满时也可选将由本效果腾出的格。
## 须同时进入战区的多张战魂先全部落位，再从真实牌区逐张登记进场事件。
const Units := preload("res://core/M1Units.gd")
const Targets := preload("res://core/G2Targets.gd")
const Costs := preload("res://core/M23Effects.gd")
const Command := preload("res://core/StoneRules.gd").Command
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const EARTH := Enums.Element.EARTH
const DARK := Enums.Element.DARK
const NEUTRAL := Enums.Element.NEUTRAL
const COST := {"G2-93":{EARTH:2,NEUTRAL:2},"G2-94":{EARTH:2,NEUTRAL:1},"G2-151":{DARK:2,NEUTRAL:2}}
const PAIR := {"G2-93":["云松护卫","白杨护卫"],"G2-94":["翠竹乐师","铁梅巨鹿"]}
const ZONE := {"hand":"手牌","graveyard":"墓地","removed":"移出区","extra":"额外"}

static func extra(s: GameState, p: int, c: CardData) -> Dictionary:
	return s.with_effect_scope("rule",p,_extra.bind(s,p,c),false,c)

static func _extra(s: GameState, p: int, c: CardData) -> Dictionary:
	var ctx := {"p":p,"card":c,"turn":s.current_turn}
	if not ready(s,ctx): return {}
	if c.id == "G2-40": return preload("res://core/G2Zodiac.gd").owl(s,ctx,[])
	if c.id in PAIR: return _pair(s,ctx,[])
	if c.id == "G2-151": return _grey(s,ctx,[])
	return {}

static func ready(s: GameState, ctx: Dictionary) -> bool:
	var p: int = ctx.p
	var c: CardData = ctx.card
	if s.current_turn != ctx.turn or not s.has_priority(p) or c not in s.extra_deck[p]: return false
	if not s.can_enter_from(p,c,"extra") or not s.boards[p].allows_unit(c): return false
	if c.id == "G2-40":
		var less := s.player_hp[p] <= 15 or Targets.expensive(s,1-p,6)
		return Costs.meets(s,p,{Enums.Element.WATER:2,NEUTRAL:0 if less else 3})
	return c.id in COST and Costs.meets(s,p,COST[c.id])

static func step(s: GameState, ctx: Dictionary, build: Callable, final: bool = false) -> Callable:
	var action := s.with_effect_scope.bind("rule",ctx.p,build,false,ctx.card)
	if final: return Command.new(action).as_callable()
	return Command.new(Callable(),action).as_callable()

static func zone(s: GameState, p: int, location: String) -> Array:
	match location:
		"graveyard": return s.graveyard[p]
		"hand": return s.hand[p]
		"removed": return s.removed[p]
		"extra": return s.extra_deck[p]
	return []

## 同编号进区后共用 CardData，选材时保存所在区域和索引。战区则保存具体战魂实例。
static func entries(s: GameState, ctx: Dictionary, locations: Array, filter: Callable, bottom: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var p: int = ctx.p
	for origin: String in locations:
		if origin == "field":
			for u: UnitInstance in Units.all_units(s.boards[p]):
				if not filter.call(u.card_data) or not Units.targetable(s,p,ctx.card,u,true): continue
				if bottom and preload("res://core/G2Zones.gd").blocks_return(s,u,s.deck[p]): continue
				out.append({"origin":origin,"unit":u,"card":u.card_data,"label":Targets.label(s,p,u)})
			continue
		var pool := zone(s,p,origin)
		for i in pool.size():
			var c: CardData = pool[i]
			if not filter.call(c) or (bottom and c.is_extra_deck): continue
			if origin == "graveyard":
				if not bottom and not s.can_exile_grave(p,p): continue
				if not s.can_move_grave(p,c,"deck" if bottom else "removed",p): continue
			out.append({"origin":origin,"card":c,"index":i,"label":"%s%d · %s" % [ZONE[origin],i+1,c.card_name]})
	return out

static func seats(s: GameState, p: int, take: Array = []) -> Array:
	var vacancies := []
	var freeing := []
	for record: Dictionary in take:
		if record.origin == "field": freeing.append(record.unit)
	for line: Enums.ZoneType in [DEF,ATK]:
		var row := s.boards[p].defense_slots if line == DEF else s.boards[p].attack_slots
		for slot in row.size():
			if row[slot] == null or row[slot] in freeing:
				vacancies.append({"line":line,"slot":slot})
	return vacancies

static func _named(c: CardData, name: String) -> bool:
	return c.card_type == SPIRIT and c.card_name == name

static func _pair(s: GameState, ctx: Dictionary, selected: Array) -> Dictionary:
	if not ready(s,ctx): return {}
	var names: Array = PAIR[ctx.card.id]
	var locations := ["hand","field","graveyard"]
	var out := {}
	var next: Array = []
	if selected.is_empty(): next = entries(s,ctx,locations,_named.bind(names[1]),false)
	for item: Dictionary in entries(s,ctx,locations,_named.bind(names[selected.size()]),false):
		var paid := selected+[item]
		var legal := not seats(s,ctx.p,paid).is_empty()
		var title := "移出"+str(item.label)
		if selected.is_empty():
			if next.is_empty(): continue
			if not legal:
				for second: Dictionary in next:
					if not seats(s,ctx.p,paid+[second]).is_empty():
						legal = true
						break
			if not legal: continue
			out["额外放置 · %s · %s" % [ctx.card.card_name,title]] = step(s,ctx,_pair.bind(s,ctx,paid))
		elif legal:
			var plan := {"take":paid,"enter":[{"origin":"extra","card":ctx.card}],"bottom":false}
			out[title] = step(s,ctx,positions.bind(s,ctx,plan,[]))
	return out

static func _grey(s: GameState, ctx: Dictionary, selected: Array) -> Dictionary:
	if not ready(s,ctx): return {}
	var p: int = ctx.p
	var capacity := seats(s,p).size()-1
	if capacity < 2 or selected.size() > capacity: return {}
	var names := []
	var out := {}
	for item: Dictionary in selected: names.append(item.card.card_name)
	if selected.size() >= 2:
		var plan := {"take":[],"enter":[{"origin":"extra","card":ctx.card}]+selected,"bottom":false}
		out["完成 · 庞克与%d张灰瞳一同放置" % selected.size()] = step(s,ctx,positions.bind(s,ctx,plan,[]))
	if selected.size() >= capacity: return out
	var seen := {}
	for i in s.graveyard[p].size():
		var c: CardData = s.graveyard[p][i]
		if c.card_type != SPIRIT or c.total_cost > 4 or "灰瞳" not in c.subtypes or c.card_name in names: continue
		if not s.can_move_grave(p,c,"field",p) or not s.boards[p].allows_unit(c): continue
		seen[c.card_name] = true
		var mark := {"origin":"graveyard","index":i,"card":c}
		var prefix := "额外放置 · 庞克 · " if selected.is_empty() else ""
		var label := "%s选择灰瞳%d · 墓地%d · %s" % [prefix,selected.size()+1,i+1,c.card_name]
		out[label] = step(s,ctx,_grey.bind(s,ctx,selected+[mark]))
	if seen.size()+selected.size() < 2: return {}
	return out

static func _eligible(s: GameState, ctx: Dictionary, plan: Dictionary) -> bool:
	if not ready(s,ctx): return false
	var p: int = ctx.p
	for item: Dictionary in plan.take:
		var c: CardData = item.card
		var origin: String = item.origin
		if origin == "field":
			if not Targets.present(s,item.unit) or item.unit.owner_id != p or item.unit.card_data != c: return false
			if not Units.targetable(s,p,ctx.card,item.unit,true): return false
			if plan.bottom and preload("res://core/G2Zones.gd").blocks_return(s,item.unit,s.deck[p]): return false
		else:
			var pool := zone(s,p,origin)
			if item.index >= pool.size() or pool[item.index] != c: return false
			if origin == "graveyard":
				if not plan.bottom and not s.can_exile_grave(p,p): return false
				if not s.can_move_grave(p,c,"deck" if plan.bottom else "removed",p): return false
	for item: Dictionary in plan.enter:
		var c: CardData = item.card
		if not s.boards[p].allows_unit(c): return false
		if item.origin == "extra":
			if c not in s.extra_deck[p] or not s.can_enter_from(p,c,"extra"): return false
		else:
			if item.index >= s.graveyard[p].size() or s.graveyard[p][item.index] != c: return false
			if not s.can_move_grave(p,c,"field",p): return false
	return true

static func positions(s: GameState, ctx: Dictionary, plan: Dictionary, placed: Array) -> Dictionary:
	if not _eligible(s,ctx,plan): return {}
	var gaps := seats(s,ctx.p,plan.take)
	if gaps.size() < plan.enter.size(): return {}
	for spot: Dictionary in placed:
		if spot not in gaps: return {}
	var out := {}
	var c: CardData = plan.enter[placed.size()].card
	for spot: Dictionary in gaps:
		if spot in placed: continue
		var name := PrintDuel.placement_label(c,spot.line,spot.slot,false)
		var chosen := placed+[spot]
		if chosen.size() == plan.enter.size():
			out[name] = step(s,ctx,_commit.bind(s,ctx,plan,chosen),true)
		else:
			out[name] = step(s,ctx,positions.bind(s,ctx,plan,chosen))
	return out

static func _commit(s: GameState, ctx: Dictionary, plan: Dictionary, placed: Array) -> Dictionary:
	if not _eligible(s,ctx,plan): return {}
	var p: int = ctx.p
	var available := seats(s,p,plan.take)
	for spot: Dictionary in placed:
		if spot not in available: return {}
		available.erase(spot)
	var moved := []
	for item: Dictionary in plan.take:
		var dest := s.deck[p] if plan.bottom else s.removed[p]
		if item.origin == "field":
			if not Units.leave(s,item.unit,dest,null,false,false,p): return {}
			continue
		var index: int = item.index
		for other: Dictionary in moved:
			if other.origin == item.origin and other.index < item.index: index -= 1
		if plan.bottom:
			dest.append(zone(s,p,item.origin).pop_at(index))
		elif not s.move_card_to_removed(p,item.card,item.origin,index): return {}
		moved.append(item)
	var arrivals := []
	for i in placed.size():
		var item: Dictionary = plan.enter[i]
		var spot: Dictionary = placed[i]
		var u := UnitInstance.new(item.card,p,spot.slot,spot.line)
		u.entered_turn = s.current_turn
		if not s.boards[p].place_unit(u,spot.line,spot.slot): return {}
		zone(s,p,item.origin).erase(item.card)
		arrivals.append(u)
	s.refresh_print_effects()
	for i in arrivals.size():
		var muted: bool = plan.enter[i].origin == "graveyard" and GameState.Packs.M23.grave_muted(s)
		PrintDuel.queue_placement_entry(s,arrivals[i],muted)
	s.rule_action_resolved(p)
	if plan.has("after"): return PrintDuel.resolve(plan.after)
	return {}
