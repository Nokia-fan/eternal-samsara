extends RefCounted

## 按翻开时已公开的身份登记，结算时再检查额外卡组中的来源及可用位置。
const Rules := preload("res://core/StoneRules.gd")
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const DEF := Enums.ZoneType.DEFENSE_ZONE

## M14-70 的封锁是双方共用的规则。地 2 仅是放进魔法区的门槛。
static func _blocks_extra_magic(s: GameState) -> bool:
	for side in 2:
		for c: CardData in s.extra_deck[side]:
			if c.id == "M14-70": return true
		for c: CardData in s.boards[side].magic_slots:
			if c and c.id == "M14-70": return true
	return false

static func on_reveal(s: GameState, u: UnitInstance) -> void:
	var p := u.owner_id
	var spirit := u.card_data
	if spirit.id == "M14-18" and s.active_player_id != p:
		for c: CardData in s.extra_deck[p]:
			if c.id != "M14-19": continue
			var event := {"kind":"extra_rule","owner_id":p,"card":c,"unit":u}
			if not _dragon_costs(s,event).is_empty(): s.pending_leave_triggers.append(event)
			break
	if spirit.card_type != SPIRIT or "三国" not in spirit.subtypes: return
	if spirit.total_cost > 3 or not _blocks_extra_magic(s):
		_queue(s,p,"SP-133")
	if spirit.id == "P3-S13": _guan_suo(s,p)

## 关索是额外战魂，不能套用潜穴吞食对额外魔法的限制。
static func on_entry(s: GameState, u: UnitInstance) -> void:
	preload("res://core/ExtraMagicEvents.gd").entered(s,u)
	if not u.face_down and u.card_data.id == "P1-39": _guan_suo(s,u.owner_id)

static func _guan_suo(s: GameState, p: int) -> void:
	if s.mana_count(p) >= 4 and s.mana_count(p,Enums.Element.WIND) >= 2:
		_queue(s,p,"P3-S19")

static func _queue(s: GameState, p: int, id: String) -> void:
	for c: CardData in s.extra_deck[p]:
		if c.id != id: continue
		s.pending_leave_triggers.append({"kind":"extra_rule","owner_id":p,"card":c})
		return

static func choices(s: GameState, event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	var c: CardData = event.card
	if c not in s.extra_deck[p]: return {}
	if c.id == "M14-19": return _dragon_costs(s,event)
	if c.id == "P3-S19":
		var options := PrintDuel.placement_options(s,p,c,s.extra_deck[p])
		if not options.is_empty(): options["不发动 · 保留关索"] = _pass
		return options
	if c.id != "SP-133": return {}
	return {
		"移出三国演义 · 抽五张牌":_draw_five.bind(s,p,c),
		"不发动 · 保留三国演义":_pass
	}

static func _draw_five(s: GameState, p: int, c: CardData) -> void:
	if not s.move_card_to_removed(p,c,"extra"): return
	for i in 5:
		if not s.draw_card(p): break

static func _can_place_burrow(s: GameState, p: int, c: CardData) -> bool:
	if c.id != "M14-70" or c not in s.extra_deck[p] or not s.has_priority(p): return false
	if s.boards[p].sea_replaces_magic: return false
	return s.mana_zone[p].count(Enums.Element.EARTH) >= 2 and not s.boards[p].has_magic_named(c.card_name)

static func burrow_options(s: GameState, p: int, c: CardData) -> Dictionary:
	if not _can_place_burrow(s,p,c): return {}
	var command := Rules.Command.new(_place_burrow.bind(s,p,c))
	return {"规则 · 放置潜穴吞食到魔法区":command.as_callable()}

static func _place_burrow(s: GameState, p: int, c: CardData) -> void:
	if not _can_place_burrow(s,p,c) or not s.boards[p].add_magic(c): return
	s.extra_deck[p].erase(c)
	s.rule_action_resolved(p)

## 只有魔法区中的潜穴吞食具有攻击触发，不能因重选攻击对象重复询问。
static func queue_burrow_attack(s: GameState, p: int) -> bool:
	var b := s.boards[p]
	for slot in b.magic_slots.size():
		var c: CardData = b.magic_slots[slot]
		if not c or c.id != "M14-70": continue
		var event := {"kind":"burrow_attack","owner_id":p,"card":c,"slot":slot,"generation":b.magic_generation[slot]}
		if burrow_attack_options(s,event).is_empty(): return false
		s.pending_leave_triggers.append(event)
		return true
	return false

static func burrow_attack_options(s: GameState, event: Dictionary) -> Dictionary:
	var opts := {}
	var b := s.boards[event.owner_id]
	if b.magic_slots[event.slot] != event.card or b.magic_generation[event.slot] != event.generation: return opts
	for u: UnitInstance in b.get_guard_units()+b.get_attack_units():
		if u.face_down and "西游" in u.card_data.subtypes:
			var zone := "防守" if u.current_zone == DEF else "攻击"
			opts["翻开西游 · %s区%d" % [zone,u.slot_index+1]] = PrintDuel.Ambush.reveal.bind(s,u)
	if not opts.is_empty(): opts["不发动 · 保留盖放"] = _pass
	return opts

static func _pass() -> void:
	pass

## 沧龙只使用本次翻开的实例。被攻击翻开时，须在战斗后仍可移出。
static func _can_summon(s: GameState,event: Dictionary) -> bool:
	var p: int = event.owner_id
	var u: UnitInstance = event.unit
	return s.active_player_id != p and s.mana_zone[p].size() >= 4 and s.mana_count(p,Enums.Element.WATER) >= 2 \
		and event.card in s.extra_deck[p] and s.can_enter_from(p,event.card,"extra") and s.boards[p].allows_unit(event.card) and s.can_exile_grave(p) \
		and u in s.boards[p].face_up_units() and not u.is_destroyed() and not s.blocks_effect_move(u,p)

static func _dragon_costs(s: GameState,event: Dictionary) -> Dictionary:
	var options := {}
	if not _can_summon(s,event): return options
	for cost: CardData in s.graveyard[event.owner_id]:
		if "超能力" in cost.subtypes and s.can_move_grave(event.owner_id,cost,"removed",event.owner_id):
			options["移出洛克·内斯和墓地的" + cost.card_name] = _dragon_slots.bind(s,event,cost)
	if not options.is_empty(): options["不发动 · 保留洛克·内斯"] = _pass
	return options

static func _dragon_slots(s: GameState,event: Dictionary,cost: CardData) -> Dictionary:
	var options := {}
	if not _can_summon(s,event) or cost not in s.graveyard[event.owner_id]: return options
	var u: UnitInstance = event.unit
	for zone: Enums.ZoneType in [Enums.ZoneType.ATTACK_ZONE,DEF]:
		for slot in 3:
			if s.boards[event.owner_id].is_slot_empty(zone,slot) or (zone == u.current_zone and slot == u.slot_index):
				options["沧龙进入%s区 %d" % ["防守" if zone == DEF else "攻击",slot+1]] = _summon_dragon.bind(s,event,cost,zone,slot)
	options["不发动 · 取消移出"] = _pass
	return options

static func _summon_dragon(s: GameState,event: Dictionary,cost: CardData,zone: Enums.ZoneType,slot: int) -> void:
	var p: int = event.owner_id
	var u: UnitInstance = event.unit
	if s.is_game_over or not _can_summon(s,event) or cost not in s.graveyard[p] or "超能力" not in cost.subtypes: return
	if not s.boards[p].is_slot_empty(zone,slot) and (zone != u.current_zone or slot != u.slot_index): return
	if not s.move_card_to_removed(p,cost,"graveyard"): return
	if not s.leave_field(u,s.removed[p]): return
	PrintDuel._place_by_effect(s,p,event.card,s.extra_deck[p],zone,slot,false,Callable())
	s.draw_card(p)

static func _can_destroy(s: GameState,u: UnitInstance,target: UnitInstance) -> bool:
	var p := u.owner_id
	return u in s.boards[p].face_up_units() and s.mana_count(p,Enums.Element.WATER) >= 2 \
		and target in s.boards[1-p].face_up_units() and target.card_data.card_type in [SPIRIT,Enums.CardType.VEHICLE] \
		and target.allows_effect(p,u.card_data) and not target.immune_to_opponent_battle_spirit_effects()

static func dragon_entry(s: GameState,u: UnitInstance) -> Dictionary:
	var options := {}
	for target: UnitInstance in s.boards[1-u.owner_id].face_up_units(true):
		if _can_destroy(s,u,target):
			options["破坏%s · 治疗 6 点" % PrintDuel.TurnUnits.name_at(target)] = _destroy.bind(s,u,target)
	if not options.is_empty(): options["不发动 · 沧龙进场"] = _pass
	return options

static func _destroy(s: GameState,u: UnitInstance,target: UnitInstance) -> void:
	if not _can_destroy(s,u,target) or PrintDuel.FantasyEvents.triggers_blocked(s,u): return
	s.leave_field(target,s.graveyard[target.owner_id],u,false,true,u.owner_id,false,true,_heal.bind(weakref(s),u.owner_id))

static func _heal(duel: WeakRef,p: int) -> void:
	var s := duel.get_ref() as GameState
	if s and not s.is_game_over: s.player_hp[p] = mini(30,s.player_hp[p]+6)
