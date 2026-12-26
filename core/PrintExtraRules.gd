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
	if spirit.card_type != SPIRIT or "三国" not in spirit.subtypes: return
	if spirit.total_cost > 3 or not _blocks_extra_magic(s):
		_queue(s,p,"SP-133")
	if spirit.id == "P3-S13": _guan_suo(s,p)

## 关索是额外战魂，不能套用潜穴吞食对额外魔法的限制。
static func on_entry(s: GameState, u: UnitInstance) -> void:
	if not u.face_down and u.card_data.id == "P1-39": _guan_suo(s,u.owner_id)

static func _guan_suo(s: GameState, p: int) -> void:
	if s.mana_zone[p].size() >= 4 and s.mana_zone[p].count(Enums.Element.WIND) >= 2:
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
	return s.mana_zone[p].count(Enums.Element.EARTH) >= 2 and not s.boards[p].has_magic_named(c.card_name)

static func burrow_options(s: GameState, p: int, c: CardData) -> Dictionary:
	var opts := {}
	if not _can_place_burrow(s,p,c): return opts
	for slot in s.boards[p].magic_slots.size():
		if s.boards[p].is_slot_empty(Enums.ZoneType.MAGIC_ZONE,slot):
			var command := Rules.Command.new(_place_burrow.bind(s,p,c,slot))
			opts["规则 · 放置潜穴吞食到魔法区%d" % (slot+1)] = command.as_callable()
	return opts

static func _place_burrow(s: GameState, p: int, c: CardData, slot: int) -> void:
	if not _can_place_burrow(s,p,c) or not s.boards[p].place_magic(c,slot): return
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
