extends RefCounted

## 七角七眼羔羊与七封印。破坏者以本次起动的实际来源为准，不按同名魔法落墓猜测。
const Targets := preload("res://core/G2Targets.gd")
const Units := preload("res://core/M1Units.gd")
const Costs := preload("res://core/M23Effects.gd")
const Magic := preload("res://core/FieldMagic.gd")
const Early := preload("res://core/EarlyRules.gd")
const Command := preload("res://core/StoneRules.gd").Command
const LIGHT := Enums.Element.LIGHT
const NEUTRAL := Enums.Element.NEUTRAL
const DEF := Enums.ZoneType.DEFENSE_ZONE
const RIDERS := {"G2-225":"天启四骑士—瘟疫","G2-226":"天启四骑士—战争",
	"G2-227":"天启四骑士—饥荒","G2-228":"天启四骑士—死亡"}
const NEED := {"G2-227":{LIGHT:2},"G2-230":{LIGHT:2,NEUTRAL:3},"G2-231":{LIGHT:3,NEUTRAL:4}}

static func _can_lamb(s: GameState, p: int, c: CardData) -> bool:
	return c and c.id == "G2-232" and c in s.extra_deck[p] and s.has_priority(p) and s.mana_count(p) >= 3 \
			and s.can_enter_from(p,c,"extra") and s.boards[p].sanctuary_available() and not s.boards[p].sea_replaces_magic

static func extra(s: GameState, p: int, c: CardData) -> Dictionary:
	if not _can_lamb(s,p,c): return {}
	var out := {}
	for slot in s.boards[p].magic_destinations():
		var title := "规则 · 七角七眼羔羊 · 放置进魔法区%d" % (slot+1)
		out[title] = Command.new(_place.bind(s,p,c,slot,s.current_turn)).as_callable()
	return out

static func _place(s: GameState, p: int, c: CardData, slot: int, turn: int) -> void:
	if s.current_turn != turn or not _can_lamb(s,p,c) or not s.boards[p].place_magic(c,slot): return
	s.extra_deck[p].erase(c)
	s.rule_action_resolved(p)
	s.refresh_print_effects()

static func collect(s: GameState, p: int, events: Array[Dictionary]) -> void:
	var board := s.boards[p]
	for slot in board.magic_slots.size():
		var card: CardData = board.magic_slots[slot]
		if not card or card.id != "G2-232" or not Early.magic_active(s,card): continue
		var event := {"owner_id":p,"card":card,"origin":"魔法区%d" % (slot+1),
			"slot":slot,"generation":board.magic_generation[slot]}
		if not start(s,event).is_empty(): events.append(event)

static func start(s: GameState, event: Dictionary, left: int = 2) -> Dictionary:
	var p: int = event.owner_id
	var board := s.boards[p]
	if left <= 0 or not Early.magic_active(s,event.card) or board.magic_slots[event.slot] != event.card \
			or board.magic_generation[event.slot] != event.generation or board.sea_replaces_magic: return {}
	var slot := board.next_magic_slot()
	if slot < 0: return {}
	var out := {}
	for c: CardData in s.extra_deck[p]:
		if not Magic.is_spell(c) or "启示录" not in c.card_name or not s.can_enter_from(p,c,"extra"): continue
		if c.is_unique_on_field and Magic.has_named(s,p,c.card_name): continue
		if c.is_sanctuary and not board.sanctuary_available(): continue
		var title := "羔羊 · 魔法区%d · %s" % [slot+1,c.card_name]
		out[title] = _open.bind(s,event,left,c,slot)
	if left < 2 and not out.is_empty(): out["完成 · 不再放置启示录"] = s.complete_start_effect.bind(event)
	return out

static func _open(s: GameState, event: Dictionary, left: int, c: CardData, slot: int) -> Dictionary:
	var p: int = event.owner_id
	if s.pending_turn_start.is_empty() or not is_same(s.pending_turn_start[0],event) or s.turn_start_order_player() >= 0: return {}
	if c not in s.extra_deck[p] or not s.can_enter_from(p,c,"extra") or start(s,event,left).is_empty(): return {}
	if not s.boards[p].place_magic(c,slot): return {}
	s.extra_deck[p].erase(c)
	s.refresh_print_effects()
	var next := start(s,event,left-1)
	if next.is_empty(): s.complete_start_effect(event)
	return next

static func activate(s: GameState, p: int, slot: int, c: CardData) -> Dictionary:
	var board := s.boards[p]
	if not s.has_priority(p) or slot < 0 or slot >= board.magic_slots.size() or board.magic_slots[slot] != c: return {}
	var out := {}
	for item: Dictionary in Magic.entries(s,p,true,c,false):
		if item.zone != "magic": continue
		out["羔羊 · 破坏"+str(item.label)] = _break_seal.bind(s,p,c,item)
	var source := {"zone":"magic","index":slot,"card":c,"generation":board.magic_generation[slot]}
	return Early.activated(s,p,c,null,source,out,"羔羊",2)

static func _break_seal(s: GameState, p: int, lamb: CardData, item: Dictionary) -> void:
	var c: CardData = item.card
	var enabled := Early.magic_active(s,c)
	if not Magic.destroy_target(s,p,item,p,lamb,true) or not enabled: return
	if c.id not in RIDERS and c.id not in ["G2-229","G2-230","G2-231"]: return
	if c.id in NEED and not Costs.meets(s,p,NEED[c.id]): return
	s.queue_card_event(p,c,_choices)

static func _choices(s: GameState, event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	var c: CardData = event.card
	if c.id in RIDERS:
		var out := {}
		for rider: CardData in s.graveyard[p]:
			if rider.card_name != RIDERS[c.id] or rider.card_type != Targets.SPIRIT: continue
			if c.id != "G2-228":
				var after := _seal.bind(s,p) if c.id == "G2-227" else Callable()
				out.merge(PrintDuel.placement_options(s,p,rider,s.graveyard[p],false,after))
			else:
				# 303.2、826.3。先选破坏对象和复活位置，成功放置后才破坏。
				for enemy: UnitInstance in Targets.units(s,1-p,c,1-p):
					var kill := _death.bind(s,p,c,enemy)
					var slots := PrintDuel.placement_options(s,p,rider,s.graveyard[p],false,kill)
					for label: String in slots:
						out[label+" · 破坏"+Targets.label(s,p,enemy)] = slots[label]
			if not out.is_empty(): break
		if not out.is_empty(): out["不发动 · "+c.card_name] = Targets.no
		return out
	match c.id:
		"G2-229": return {"殉道者之呼声 · 防止天启战魂伤害":_martyr.bind(s,p,c)}
		"G2-230": return {"天地异变 · 破坏敌方所有非光战魂":_quake.bind(s,p,c)}
		"G2-231": return {"天使号角 · 治疗30并选择战魂":_horn.bind(s,p,c)}
	return {}

static func _seal(s: GameState, p: int) -> void:
	s.used["g2_seal_iii_%d" % (1-p)] = true

static func _death(s: GameState, p: int, c: CardData, enemy: UnitInstance) -> void:
	# 视为对方卡牌效果。选择及破坏归属都使用对方控制者。
	var target := enemy.current_target()
	if target.owner_id != 1-p: return
	var act := func() -> Dictionary:
		Targets.destroy(s,1-p,c,target)
		return {}
	s.with_effect_scope("trigger",1-p,act)

static func _martyr(s: GameState, p: int, c: CardData) -> void:
	for u: UnitInstance in Targets.units(s,p,c,p):
		# 209.4.c、824.2。触发所得的持续防止在本回合有效。
		if "天启" in u.card_data.card_name: u.temporary_prevent_all_damage = true

static func _quake(s: GameState, p: int, c: CardData) -> void:
	for u: UnitInstance in Targets.units(s,p,c,1-p):
		if not u.has_element(LIGHT): Targets.destroy(s,p,c,u)

static func _horn(s: GameState, p: int, c: CardData) -> Dictionary:
	if not s.player_immune_to(p,p): s.heal_by_magic(p,30)
	return _transfer(s,p,c)

static func _transfer(s: GameState, p: int, c: CardData, selected: bool = false) -> Dictionary:
	var out := {}
	for t: UnitInstance in Targets.units(s,p,c,1-p):
		var places := preload("res://core/M23Entry.gd")._control_slots(s,p,c,t,true)
		for label: String in places:
			out[Targets.label(s,p,t)+" · "+label] = _take.bind(s,p,c,places[label])
	if selected and not out.is_empty(): out["完成 · 不再移动战魂"] = Targets.no
	return preload("res://core/M23Actions.gd").once(out)

static func _take(s: GameState, p: int, c: CardData, action: Callable) -> Dictionary:
	PrintDuel.resolve(action)
	return _transfer(s,p,c,true)

static func grave_active(s: GameState, p: int, id: String) -> bool:
	if not s.print_mode or not Costs.meets(s,p,{LIGHT:2}) or Costs.grave_muted(s): return false
	for c: CardData in s.graveyard[p]:
		if c.id == id: return true
	return false

static func protects_loss(s: GameState, p: int) -> bool:
	if not grave_active(s,p,"G2-226"): return false
	for u: UnitInstance in Units.all_units(s.boards[p]):
		if u.current_zone == DEF and u.card_data.card_name == RIDERS["G2-226"]: return true
	return false
