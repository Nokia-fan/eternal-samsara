extends RefCounted

const Rules := preload("res://core/EarlyRules.gd")
const Look := preload("res://core/M23Look.gd")
const Units := preload("res://core/M1Units.gd")
const BELT := "S12-B05"
const MINE := "FH-60"
const PIPA := "DF-16"

static func declared(s: GameState,attacker: UnitInstance,defender: UnitInstance) -> bool:
	var p := 1-attacker.owner_id
	var before := s.pending_leave_triggers.size()
	if attacker.card_data.card_type in [Enums.CardType.BATTLE_SPIRIT,Enums.CardType.VEHICLE]:
		var slot := _belt_slot(s,p)
		if slot >= 0:
			var key := _belt_key(p)
			# 次数从触发时记录，复制品或选择不发动均不重复触发。
			s.used[key] = true
			s.queue_card_event(p,s.stones[p][slot],_belt_choices,{"from_stone":true})
	if defender and defender.card_data.id == MINE and not preload("res://core/FantasyEvents.gd").triggers_blocked(s,defender):
		s.queue_card_event(defender.owner_id,defender.card_data,_mine_choices,{"unit":defender,"attacker":attacker,"in_battle":true})
	return s.pending_leave_triggers.size() != before

static func _belt_key(p: int) -> String:
	return "ares_belt_attack:%d" % p

static func _belt_slot(s: GameState,p: int) -> int:
	if s.used.has(_belt_key(p)) or s.deck[p].is_empty() or s.mana_count(p,Enums.Element.EARTH) < 2: return -1
	for i in s.stones[p].size():
		if s.stones[p][i].id == BELT: return i
	return -1

static func _belt_choices(s: GameState,event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	return Rules.optional({"灵石 · 展示卡组顶四张牌":_show_belt.bind(s,p)})

static func _show_belt(s: GameState,p: int) -> Dictionary:
	var amazon := func(c: CardData) -> bool: return c.card_type == Rules.SPIRIT and "亚马逊" in c.subtypes
	return Look.begin(s,p,4,amazon,1,4,"bottom","banish",true,Callable(),_belt_bonus_choices.bind(s,p))

static func _belt_bonus_choices(count: int,s: GameState,p: int) -> Dictionary:
	if count == 0: return {}
	var amount := count * 5
	return Rules.optional({"我方所有战魂本回合 +%d/+%d" % [amount,amount]:_buff_spirits.bind(s,p,amount)})

static func _buff_spirits(s: GameState,p: int,amount: int) -> void:
	for unit: UnitInstance in Units.all_units(s.boards[p]):
		if unit.card_data.card_type == Rules.SPIRIT:
			Rules.buff(s,unit,amount,amount)

static func _mine_choices(s: GameState,event: Dictionary) -> Dictionary:
	var mine: UnitInstance = event.unit
	var p: int = event.owner_id
	if not _can_exile_unit(s,mine): return {}
	var targets: Array[UnitInstance] = [event.attacker]
	for side: int in [1-p,p]:
		for unit: UnitInstance in Units.all_units(s.boards[side]):
			if unit not in targets: targets.append(unit)
	var options := {}
	for target: UnitInstance in targets:
		if _fire_target(s,p,mine.card_data,target):
			options["触发 · 移出魔导地雷 · 2 点火焰伤害 · "+Units.label(p,target)] = _mine_hit.bind(s,mine,target)
	if options.is_empty(): options["触发 · 移出魔导地雷"] = _mine_hit.bind(s,mine,null)
	return options

static func _can_exile_unit(s: GameState,u: UnitInstance) -> bool:
	return Rules.active(s,u) and not s.blocks_effect_move(u,u.owner_id)

static func _mine_hit(s: GameState,mine: UnitInstance,target: UnitInstance) -> void:
	if not _can_exile_unit(s,mine): return
	Units.leave(s,mine,s.removed[mine.owner_id])
	if mine not in Units.all_units(s.boards[mine.owner_id]) and _fire_target(s,mine.owner_id,mine.card_data,target):
		PrintDuel._hit(s,target,2,false,mine,mine.owner_id)

static func protects_group(unit: UnitInstance,p: int,source: CardData,from_stone: bool) -> bool:
	if not source or from_stone or p == unit.owner_id or source.card_type != Rules.SPIRIT or "人类" not in source.subtypes: return false
	var s := unit.duel_state()
	if not s or not s.print_mode: return false
	for host: UnitInstance in s.boards[unit.owner_id].face_up_units():
		var members := Units.instances(host)
		if unit not in members: continue
		for member: UnitInstance in members:
			if member.card_data.id == PIPA and not member.effects_suppressed_this_turn: return true
			for arm: Dictionary in member.attached_arms:
				if arm.card.id == PIPA: return true
		return false
	return false

static func pipa_hand(s: GameState,p: int,c: CardData) -> Dictionary:
	return _pipa_choices(s,p,c,null,{}) if c in s.hand[p] else {}

static func pipa_field(s: GameState,host: UnitInstance) -> Dictionary:
	var options := {}
	for member: UnitInstance in Units.instances(host):
		if member.card_data.id == PIPA and not member.effects_suppressed_this_turn and _can_exile_unit(s,member):
			options.merge(_pipa_choices(s,member.owner_id,member.card_data,member,{}))
		for arm: Dictionary in member.attached_arms:
			if arm.card.id == PIPA:
				options.merge(_pipa_choices(s,member.owner_id,arm.card,member,arm))
	return options

static func _pipa_choices(s: GameState,p: int,c: CardData,source: UnitInstance,arm: Dictionary) -> Dictionary:
	var out := {}
	if not _pipa_timing(s,p): return out
	for u: UnitInstance in [s.battle_attacker,s.battle_defender]:
		if not _fire_target(s,p,c,u): continue
		var label := "规则 · 火2 · 移出王凝 · 3 点火焰伤害 · "+Units.label(p,u)
		out[label] = Rules.instant(_pipa_hit.bind(s,p,c,source,arm,u))
	return out

static func _pipa_timing(s: GameState,p: int) -> bool:
	return s.has_priority(p) and s.has_attacking_unit() and s.mana_count(p,Enums.Element.FIRE) >= 2

static func _fire_target(s: GameState,p: int,c: CardData,u: UnitInstance) -> bool:
	return Rules.target(s,p,c,u) and not s.boards[u.owner_id].prevents_special_damage(u)

static func _pipa_hit(s: GameState,p: int,c: CardData,source: UnitInstance,arm: Dictionary,u: UnitInstance) -> void:
	if not _pipa_timing(s,p) or u not in [s.battle_attacker,s.battle_defender] or not _fire_target(s,p,c,u): return
	if not source:
		if not s.move_card_to_removed(p,c,"hand"): return
	elif not arm.is_empty():
		if not preload("res://core/M23Field.gd").remove_arm(s,source,arm,s.removed[p]): return
		s.queue_banish_trigger(arm.get("owner_id",p),c,"field")
	else:
		if not _can_exile_unit(s,source) or source.effects_suppressed_this_turn: return
		Units.leave(s,source,s.removed[p])
		if source in Units.all_units(s.boards[p]): return
	s.rule_action_resolved(p)
	var damage := PrintDuel._hit.bind(s,u,3,false,source,p)
	s.with_effect_scope("rule",p,damage,false,c,source)
