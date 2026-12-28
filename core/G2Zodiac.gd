extends RefCounted

## 猫头鹰的结算自四个牌区中选择三张名称各异的战魂。
## 同名复刻只能选一张，战区腾出的格也可供同时放置使用。
const Extra := preload("res://core/G2Extra.gd")
const Units := preload("res://core/M1Units.gd")
const Targets := preload("res://core/G2Targets.gd")
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const WATER := Enums.Element.WATER
const NEUTRAL := Enums.Element.NEUTRAL

static func knight(c: CardData) -> bool:
	return c and c.card_type == SPIRIT and "黄道卫士" in c.card_name

static func _zodiac(c: CardData) -> bool:
	return c and "黄道" in c.card_name

static func _athena(s: GameState, p: int) -> Array[CardData]:
	var out: Array[CardData] = []
	for c: CardData in s.extra_deck[p]:
		if c.card_type != SPIRIT or "雅典娜" not in c.card_name: continue
		if not s.can_enter_from(p,c,"extra") or not s.boards[p].allows_unit(c) or c in out: continue
		out.append(c)
	return out

static func _possible(s: GameState, p: int, all: Array, picked: Array) -> bool:
	var left := 3-picked.size()
	var free := Extra.seats(s,p,picked).size()
	if left <= 0: return free >= 2
	var names := {}
	var choices := {}
	var release := {}
	for item: Dictionary in picked: names[item.card.card_name] = true
	for item: Dictionary in all:
		if item.card.card_name in names: continue
		choices[item.card.card_name] = true
		if item.origin == "field" and item.unit in s.boards[p].face_up_units():
			release[item.card.card_name] = true
	return choices.size() >= left and free+mini(left,release.size()) >= 2

static func owl(s: GameState, ctx: Dictionary, chosen: Array) -> Dictionary:
	if not Extra.ready(s,ctx): return {}
	var p: int = ctx.p
	var goddesses := _athena(s,p)
	if goddesses.is_empty(): return {}
	var all := Extra.entries(s,ctx,["graveyard","field","hand","removed"],knight,true)
	var names := {}
	for item: Dictionary in chosen:
		if item not in all: return {}
		names[item.card.card_name] = true
	var out := {}
	for item: Dictionary in all:
		if item.card.card_name in names: continue
		var next := chosen+[item]
		if not _possible(s,p,all,next): continue
		var prefix := "额外放置 · 猫头鹰 · " if chosen.is_empty() else ""
		var title := "%s黄道卫士回底%d/3 · %s" % [prefix,next.size(),item.label]
		if next.size() < 3:
			out[title] = Extra.step(s,ctx,owl.bind(s,ctx,next))
		else:
			for goddess: CardData in goddesses:
				var enter := [{"origin":"extra","card":ctx.card},{"origin":"extra","card":goddess}]
				var plan := {"enter":enter,"take":next,"bottom":true,"after":_review.bind(s,p)}
				out[title+" · "+goddess.card_name] = Extra.step(s,ctx,Extra.positions.bind(s,ctx,plan,[]))
	return out

static func _review(s: GameState, p: int) -> Dictionary:
	return preload("res://core/M23Look.gd").begin(s,p,12,_zodiac,1,5)

## 雅典娜本体的免疫与黄道卫士的修正是两个独立条件。
static func immune(u: UnitInstance) -> bool:
	if not u.card_data or not u.has_skill("G2-39"): return false
	var s := u.duel_state()
	if not s or not s.print_mode: return false
	for ally: UnitInstance in Units.all_units(s.boards[u.owner_id]):
		if ally.card_data.card_type == SPIRIT and "英灵" in ally.card_data.subtypes: return true
	return false

static func blessed(s: GameState, u: UnitInstance) -> bool:
	if not knight(u.card_data): return false
	for ally: UnitInstance in Units.all_units(s.boards[u.owner_id]):
		if ally.has_skill("G2-39") and u.allows_effect(u.owner_id,ally.card_data,false,"automatic"): return true
	return false

## 835.1–2。仍选对方战魂，效果归属按对方，雅典娜本身的控制者不变。
static func abilities(s: GameState, u: UnitInstance) -> Dictionary:
	if not u.has_skill("G2-39") or not s.hand[u.owner_id].any(knight): return {}
	var p := u.owner_id
	var out := {}
	for t: UnitInstance in Targets.units(s,1-p,u.card_data,1-p):
		if t.field_total_cost() < 8 or t.max_dp < 8: continue
		var title := "雅典娜 · 舍弃黄道卫士，破坏"+Targets.label(s,p,t)
		out[title] = _discard.bind(s,p,u,t)
	return Units.activation(s,u,"雅典娜",out)

## 303.4、826.4。舍弃是在结算阶段进行的动作，声明时不暴露手牌。
static func _discard(s: GameState, p: int, u: UnitInstance, t: UnitInstance) -> Dictionary:
	var out := {}
	for i in s.hand[p].size():
		var c: CardData = s.hand[p][i]
		if not knight(c): continue
		var effect := _break.bind(s,p,u,t,c,i)
		out["舍弃手牌%d · %s" % [i+1,c.card_name]] = s.with_effect_scope.bind("activation",1-p,effect,false,u.card_data)
	return out

static func _break(s: GameState, p: int, u: UnitInstance, target: UnitInstance, c: CardData, index: int) -> Dictionary:
	if not s.discard_card(p,c,"hand",index): return {}
	var t := target.current_target()
	var q := 1-p
	if not Targets.present(s,t) or t.owner_id != q or t.card_data.card_type != SPIRIT: return {}
	if t.field_total_cost() >= 8 and t.max_dp >= 8 and Units.targetable(s,q,u.card_data,t):
		Units.leave(s,t,s.graveyard[q],u,true,false,q)
	return {}
