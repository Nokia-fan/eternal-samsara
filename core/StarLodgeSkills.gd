extends RefCounted

const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const Mana := preload("res://core/M23Effects.gd")

static func options(s: GameState, source: UnitInstance) -> Dictionary:
	if not source or source.card_data.id not in ["SS-13","SS-22"]: return {}
	var p := source.owner_id
	var card := source.card_data
	var choices := {}
	if card.id == "SS-13":
		if not Mana.meets(s,p,{Enums.Element.FIRE:2,Enums.Element.NEUTRAL:3}): return {}
		for index in s.stones[p].size():
			var incoming: CardData = s.stones[p][index]
			var serial := s.stone_id(p,index)
			if not _can_swap(s,p,source,serial,incoming): continue
			choices["与法力石%d · %s 替换" % [index+1,incoming.card_name]] = _swap.bind(s,p,source,card,serial,incoming)
	else:
		for index in s.graveyard[p].size():
			var reference: CardData = s.graveyard[p][index]
			if reference.card_type != SPIRIT or not _lodge(reference): continue
			choices["墓地%d · %s · 本回合得到战斗修正" % [index+1,reference.card_name]] = _modify.bind(s,p,source,card,index,reference)
	var key := "%s:activate:%d" % [card.id,source.get_instance_id()]
	return EffectChain.ActivatedModel.wrap(s,p,key,choices,1,_can_declare.bind(s,p,source,card),Callable(),source)

static func _source_ready(s: GameState,p: int,source: UnitInstance,card: CardData) -> bool:
	if source.card_data != card or source not in s.boards[p].face_up_units(): return false
	if source.effects_suppressed_this_turn: return false
	return source.owner_id == p

static func _can_declare(s: GameState,p: int,source: UnitInstance,card: CardData) -> bool:
	return _source_ready(s,p,source,card) and (card.id != "SS-13" or Mana.meets(s,p,{Enums.Element.FIRE:2,Enums.Element.NEUTRAL:3}))

static func _lodge(c: CardData) -> bool:
	return "星宿" in c.subtypes or "四象" in c.subtypes

static func _can_swap(s: GameState,p: int,source: UnitInstance,serial: int,incoming: CardData) -> bool:
	if not _lodge(incoming) or incoming.card_name == source.card_data.card_name: return false
	if incoming.card_type not in [SPIRIT,Enums.CardType.VEHICLE] or incoming.defense_power <= 0: return false
	if not s.can_target_stone(p,serial,p) or s.boards[p].forbids_unit(incoming): return false
	if s.blocks_effect_move(source,p,source.card_data): return false
	for other: UnitInstance in s.boards[p].face_up_units():
		if source == other: continue
		if incoming.is_unique_on_field and other.card_data.card_name == incoming.card_name: return false
		if not incoming.unique_group.is_empty() and incoming.unique_group in other.card_data.card_name: return false
	return true

static func _swap(s: GameState,p: int,chosen: UnitInstance,card: CardData,serial: int,incoming: CardData) -> void:
	var source := chosen.current_target()
	var index := s.stone_index(p,serial)
	if index < 0 or s.stones[p][index] != incoming: return
	if not _source_ready(s,p,source,card) or not _can_swap(s,p,source,serial,incoming): return
	if not s.swap_stone_unit(p,serial,source): return
	if source.is_destroyed(): s.leave_field(source,s.graveyard[p])
	s.check_arm_hosts(p)

static func _modify(s: GameState,p: int,chosen: UnitInstance,card: CardData,index: int,reference: CardData) -> void:
	var source := chosen.current_target()
	if not _source_ready(s,p,source,card): return
	if index >= s.graveyard[p].size() or s.graveyard[p][index] != reference: return
	PrintDuel._m1_apply_temp_stats(s,source,reference.attack_power,reference.defense_power)
