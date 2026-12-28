extends RefCounted

const BAG := "P3-X31"
const CYMBAL := "P3-X32"
const ARMOR := "P3-S42"
const ATTACK_LOCKS := [BAG,"M7-67","P2-88","SA-95","SA-96","S8-113","S9-40","ST-39","ST-51"]
const Early := preload("res://core/EarlyRules.gd")

static func blocks_attack(unit: UnitInstance) -> bool:
	return _active_count(unit,ATTACK_LOCKS) > 0

static func combat_armor(unit: UnitInstance, check_effect: bool = true) -> int:
	return _active_count(unit,[ARMOR],check_effect)

static func _active_count(unit: UnitInstance, ids: Array, check_effect: bool = true) -> int:
	var s := unit.duel_state()
	if not s or not s.print_mode: return 0
	var count := 0
	for caster in 2:
		var board := s.boards[caster]
		for slot: int in board.shield_targets:
			if board.shield_targets[slot] != unit: continue
			var card: CardData = board.magic_slots[slot]
			if card and card.id in ids and (not check_effect or _applies(s,unit,caster,card)):
				count += 1
	for entry: Dictionary in unit.attached_enchantments:
		var card: CardData = entry.card
		if card.id in ids and (not check_effect or _applies(s,unit,entry.owner_id,card)):
			count += 1
	return count

static func _applies(s: GameState,unit: UnitInstance,caster: int,card: CardData) -> bool:
	return Early.magic_active(s,card) and unit.allows_effect(caster,card,false,"automatic")

static func blocks_effect(unit: UnitInstance, caster: int, source: CardData, from_stone: bool) -> bool:
	var s := unit.duel_state()
	if not s or not s.print_mode or caster not in [0,1]: return false
	var board := s.boards[caster]
	for slot: int in board.shield_targets:
		if board.shield_targets[slot] != unit: continue
		var card: CardData = board.magic_slots[slot]
		if card and card.id == CYMBAL and Early.magic_active(s,card) and (from_stone or source != card):
			return true
	return false

static func queue_end(s: GameState,p: int) -> void:
	var board := s.boards[p]
	for slot: int in board.shield_targets:
		var card: CardData = board.magic_slots[slot]
		if not card or card.id != CYMBAL or not Early.magic_active(s,card): continue
		s.queue_card_event(p,card,_end_options,{"slot":slot,"generation":board.magic_generation[slot]})

static func _end_options(s: GameState,event: Dictionary) -> Dictionary:
	var target := _end_target(s,event)
	if not target: return {}
	return {"佛光金铙 · 破坏%s" % target.card_data.card_name:_destroy_host.bind(s,event)}

static func _end_target(s: GameState,event: Dictionary) -> UnitInstance:
	var p: int = event.owner_id
	var card: CardData = event.card
	var board := s.boards[p]
	if not board.matches_magic(event.slot,card,event.generation) or not Early.magic_active(s,card): return null
	var target: UnitInstance = board.shield_targets.get(event.slot)
	if not target or not Early.target(s,p,card,target): return null
	return target

static func _destroy_host(s: GameState,event: Dictionary) -> void:
	var target := _end_target(s,event)
	if target:
		preload("res://core/M1Units.gd").leave(s,target,s.graveyard[target.owner_id],null,true,false,event.owner_id)
