extends RefCounted

## 209.5、303.2、802.8。先指定位置和墓地中独立的实体，确定选择后才移动。
const Units := preload("res://core/M1Units.gd")
const Targets := preload("res://core/G2Targets.gd")
const Enchants := preload("res://core/M23Enchants.gd")
const Early := preload("res://core/EarlyRules.gd")
const Command := preload("res://core/StoneRules.gd").Command
const Look := preload("res://core/M23Look.gd")
const Magic := preload("res://core/FieldMagic.gd")
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const WATER := Enums.Element.WATER
const FIRE := Enums.Element.FIRE

static func extra(s: GameState, p: int, c: CardData) -> Dictionary:
	return s.with_effect_scope("rule",p,_extra.bind(s,p,c),false,c)

static func _ready(s: GameState, p: int, c: CardData, turn: int) -> bool:
	if not s.has_priority(p) or s.current_turn != turn or c not in s.extra_deck[p]: return false
	if not s.can_enter_from(p,c,"extra") or not Enchants.available(s,p,c): return false
	if c.id == "G2-172" and s.mana_count(p) < 4: return false
	return s.can_exile_grave(p,p)

static func _extra(s: GameState, p: int, c: CardData) -> Dictionary:
	if not _ready(s,p,c,s.current_turn): return {}
	var recipe: Array = [WATER,FIRE] if c.id == "G2-172" else [-1,-1,-1]
	var ctx := {"p":p,"card":c,"recipe":recipe,"turn":s.current_turn}
	if not _enough(s,ctx,[]): return {}
	var out := {}
	var name := "额外放置 · "+c.card_name
	if c.id == "G2-172":
		for u: UnitInstance in Units.all_units(s.boards[p]):
			if not Enchants.fits(s,p,c,u): continue
			var target := ctx.duplicate()
			target["unit"] = u
			out[name+" · 结界于"+Targets.label(s,p,u)] = _step(s,target,[])
	else:
		for slot in s.boards[p].magic_destinations():
			var target := ctx.duplicate()
			target["slot"] = slot
			out[name+" · 魔法区%d" % (slot+1)] = _step(s,target,[])
	return out

static func _material(s: GameState, p: int, c: CardData, color: int) -> bool:
	if not Magic.is_spell(c) or not s.can_move_grave(p,c,"removed",p): return false
	if color < 0: return "玄术" in c.subtypes
	return "玄兵" in c.subtypes and c.has_element(color)

static func _enough(s: GameState, ctx: Dictionary, picked: Array) -> bool:
	var recipe: Array = ctx.recipe
	if picked.size() >= recipe.size(): return true
	var grave := s.graveyard[ctx.p]
	var count := 0
	for i in grave.size():
		if i in picked or not _material(s,ctx.p,grave[i],recipe[picked.size()]): continue
		if ctx.card.id == "G2-172":
			if _enough(s,ctx,picked+[i]): return true
		else:
			count += 1
			if count >= recipe.size()-picked.size(): return true
	return false

static func _step(s: GameState, ctx: Dictionary, picked: Array) -> Callable:
	var action := s.with_effect_scope.bind("rule",ctx.p,_choose.bind(s,ctx,picked),false,ctx.card)
	if picked.size() < ctx.recipe.size(): return Command.new(Callable(),action).as_callable()
	return Command.new(action).as_callable()

static func _choose(s: GameState, ctx: Dictionary, picked: Array) -> Dictionary:
	var p: int = ctx.p
	var c: CardData = ctx.card
	if not _ready(s,p,c,ctx.turn): return {}
	if c.id == "G2-172":
		if not Enchants.fits(s,p,c,ctx.unit): return {}
	elif s.boards[p].sea_replaces_magic: return {}
	var grave := s.graveyard[p]
	if ctx.has("grave") and ctx.grave != grave: return {}
	var recipe: Array = ctx.recipe
	if picked.size() < recipe.size():
		var out := {}
		var color: int = recipe[picked.size()]
		var part := ("水属性玄兵" if color == WATER else "火属性玄兵") if color >= 0 else "玄术%d/3" % (picked.size()+1)
		for i in grave.size():
			if i in picked or not _material(s,p,grave[i],color): continue
			if not _enough(s,ctx,picked+[i]): continue
			var next := ctx.duplicate()
			if not next.has("grave"): next.grave = grave.duplicate()
			out["移出%s · 墓地%d · %s" % [part,i+1,grave[i].card_name]] = _step(s,next,picked+[i])
		return out
	for i in picked.size():
		if not _material(s,p,grave[picked[i]],recipe[i]): return {}
	# 同一编号的两张实体可以分别被选。按选择顺序移出，绝不重复计入同一张。
	var moved := []
	for index: int in picked:
		var at := index
		for earlier: int in moved:
			if earlier < index: at -= 1
		if not s.move_card_to_removed(p,grave[at],"graveyard",at): return {}
		moved.append(index)
	if c.id == "G2-172":
		s.extra_deck[p].erase(c)
		Enchants.attach(s,p,c,ctx.unit)
	else:
		if not s.boards[p].place_magic(c,s.boards[p].placement_slot(ctx.slot)): return {}
		s.extra_deck[p].erase(c)
		s.refresh_print_effects()
	s.rule_action_resolved(p)
	return {}

## 209.4.b、304.3、802.4、816.2。使用中被破坏和随基础卡移回手牌均不触发。
static func broken(s: GameState, p: int, c: CardData, zone: String) -> void:
	if zone != "magic" or c.id != "G2-182" or not Early.magic_active(s,c): return
	s.queue_card_event(p,c,_pulse)

static func _zodiac(c: CardData) -> bool:
	return c.card_type == SPIRIT and "黄道卫士" in c.card_name

static func _pulse(s: GameState, event: Dictionary) -> Dictionary:
	return Look.begin(s,event.owner_id,12,_zodiac,1,2)

static func activate(s: GameState, p: int, slot: int, c: CardData) -> Dictionary:
	var board := s.boards[p]
	if not c or c.id != "G2-186" or slot < 0 or slot >= board.magic_slots.size(): return {}
	if board.magic_slots[slot] != c or not s.has_priority(p) or not Early.magic_active(s,c): return {}
	var item := {"zone":"magic","index":slot,"card":c,"generation":board.magic_generation[slot]}
	var out := {}
	for t: UnitInstance in Targets.units(s,p,c,1-p):
		var title := "天霜龙啸 · 3点冰霜伤害 · "+Targets.label(s,p,t)
		out[title] = _frost.bind(s,p,c,item,t)
	return Early.activated(s,p,c,null,item,out,"天霜龙啸")

## 209.3.b、815.2。失去突袭只持续至本回合结束，作用于真正承受伤害的战魂。
static func _frost(s: GameState, p: int, c: CardData, item: Dictionary, t: UnitInstance) -> void:
	t = t.current_target()
	if not Targets.present(s,t) or t.owner_id == p or t.card_data.card_type != SPIRIT: return
	if not Units.targetable(s,p,c,t) or s.boards[t.owner_id].prevents_special_damage(t): return
	var hit := DamageResolver.hit(s,t,3,null,false,true,false,{},true,false,item)
	if DamageResolver.apply_hit(s,t,hit): Units.leave(s,t,s.graveyard[t.owner_id],null,true,false,p)
	if hit.amount <= 0 or not hit.target is UnitInstance: return
	var receiver: UnitInstance = hit.target
	if receiver.card_data.card_type == SPIRIT and Targets.present(s,receiver) and receiver.can_lose_effects() \
			and Units.targetable(s,p,c,receiver):
		receiver.temporary_lost_piercing = true
