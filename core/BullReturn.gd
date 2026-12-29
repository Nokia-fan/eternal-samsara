extends RefCounted

const ID := "M10-42"
const EARTH := Enums.Element.EARTH
const STONE := Enums.ZoneType.MANA_ZONE
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const Steps := preload("res://core/M23Actions.gd")

static func caused_by_resonance(s: GameState,c: CardData,source: UnitInstance = null) -> bool:
	if not s.print_mode or not c or c.id != ID: return false
	var cause := s.current_effect_card
	if not cause and source: cause = source.card_data
	return cause != null and "夜月共鸣" in cause.card_name

## 209.4、801.3。战斗破坏不属于卡牌效果破坏。离场前读取战魂的效果状态。
static func field_snapshot(s: GameState,u: UnitInstance,source: UnitInstance,destroyed: bool,combat: bool) -> bool:
	return not combat and destroyed and caused_by_resonance(s,u.card_data,source) \
		and not preload("res://core/FantasyEvents.gd").triggers_blocked(s,u)

static func sent(s: GameState,p: int,owner: int,c: CardData,zone: Enums.ZoneType) -> void:
	if GameState.Packs.M23.grave_muted(s) or s.mana_count(p,EARTH) < 2: return
	s.queue_card_event(p,c,_choices,{"grave_owner":owner,"previous_zone":zone})

static func _available_slots(s: GameState,p: int,c: CardData,zone: Enums.ZoneType) -> Array[int]:
	var slots: Array[int] = []
	var b := s.boards[p]
	if zone not in [ATK,DEF] or not b.allows_unit(c): return slots
	for slot in 3:
		if b.is_slot_empty(zone,slot): slots.append(slot)
	return slots

static func _can_return(s: GameState,p: int,owner: int,c: CardData,zone: Enums.ZoneType) -> bool:
	if c not in s.graveyard[owner] or GameState.Packs.M23.grave_muted(s): return false
	var dest := "stone" if zone == STONE else "field"
	return s.can_move_grave(owner,c,dest,p) and (zone == STONE or not _available_slots(s,p,c,zone).is_empty())

static func _choices(s: GameState,event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	var owner: int = event.grave_owner
	var zone: Enums.ZoneType = event.previous_zone
	var c: CardData = event.card
	if s.hand[p].is_empty() or s.mana_count(p,EARTH) < 2 or not _can_return(s,p,owner,c,zone): return {}
	var title := "美乐桃 · 舍弃手牌，放回原区域"
	return Steps.optional({title:_discard_choices.bind(s,p,owner,c,zone)},"美乐桃")

static func _discard_choices(s: GameState,p: int,owner: int,c: CardData,zone: Enums.ZoneType) -> Dictionary:
	if not _can_return(s,p,owner,c,zone): return {}
	var pay := _discard.bind(s,p,owner,c,zone)
	return Steps.once(Steps.pick(s,s.hand[p],"舍弃手牌",pay))

static func _discard(hand_card: CardData,index: int,s: GameState,p: int,owner: int,c: CardData,zone: Enums.ZoneType) -> Dictionary:
	if not _can_return(s,p,owner,c,zone) or not s.discard_card(p,hand_card,"hand",index): return {}
	if not _can_return(s,p,owner,c,zone): return {}
	if zone == STONE:
		s.graveyard[owner].erase(c)
		preload("res://core/ExtraMagicEvents.gd").departed(s,owner,c)
		s.add_stone(p,c,false,false,"grave",owner)
		return {}
	var choices := {}
	for slot: int in _available_slots(s,p,c,zone):
		var label := PrintDuel.placement_label(c,zone,slot)
		choices[label] = PrintDuel._place_by_effect.bind(s,p,c,s.graveyard[owner],zone,slot,false,Callable())
	return Steps.once(choices)
