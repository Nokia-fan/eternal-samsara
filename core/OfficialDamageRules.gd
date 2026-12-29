extends RefCounted

const DECK_GUARD := "M10-52"
const WEI := "KS-08"
const ANPARO := "M8-50"
const Spirit := Enums.CardType.BATTLE_SPIRIT
const Earth := Enums.Element.EARTH
const Units := preload("res://core/M1Units.gd")
const Rules := preload("res://core/EarlyRules.gd")
const Actions := preload("res://core/M23Actions.gd")

## 伤害已实际扣除后才记账。战斗伤害和效果伤害共用地劫的判定。
static func player_hit(s: GameState,source: UnitInstance,combat: bool,spent: Dictionary = {}) -> void:
	if not s.print_mode or not source: return
	preload("res://core/JianxiaAdjustments.gd").hero_dealt(s,source,spent)
	if source.card_data.id == DECK_GUARD or source.has_skill(DECK_GUARD): s.used[_damage_key(source)] = true
	if combat: _queue_wei(s,source,spent)

static func unit_hit(s: GameState,source: UnitInstance,target: UnitInstance,combat: bool,spent: Dictionary) -> void:
	if not s.print_mode or not source: return
	preload("res://core/JianxiaAdjustments.gd").hero_dealt(s,source,spent)
	if not combat: return
	_queue_wei(s,source,spent)
	if target.is_destroyed() or target.card_data.card_type != Spirit or not source.has_skill(ANPARO): return
	if s.mana_count(source.owner_id,Earth) < 2 or _suppressed(s,source): return
	if not Units.targetable(s,source.owner_id,source.card_data,target): return
	s.queue_card_event(source.owner_id,source.card_data,_anparo_choices,{"unit":source,"target":target})

static func _suppressed(s: GameState,u: UnitInstance) -> bool:
	return preload("res://core/FantasyEvents.gd").triggers_blocked(s,u)

static func _queue_wei(s: GameState,source: UnitInstance,spent: Dictionary) -> void:
	var key := "wei_damage:%d" % source.get_instance_id()
	if spent.has(key) or not source.has_skill(WEI) or _suppressed(s,source): return
	var p := source.owner_id
	for hero: UnitInstance in Units.all_units(s.boards[p]):
		if hero.card_data.card_type == Spirit and "豪杰" in hero.card_data.subtypes and hero.field_total_cost() >= 4:
			spent[key] = true
			s.queue_card_event(p,source.card_data,_wei_choices,{"unit":source})
			return

static func _wei_choices(s: GameState,e: Dictionary) -> Dictionary:
	var source: UnitInstance = e.unit
	var target := 1-source.owner_id
	if not DamageResolver.player_target(s,target,source): return {}
	return Actions.optional({"魏兵 · 对方玩家受到 1 点火焰伤害":DamageResolver.from_unit_to_player.bind(s,target,1,source)})

static func _anparo_choices(s: GameState,e: Dictionary) -> Dictionary:
	var target: UnitInstance = e.target.current_target()
	if not Units.active(s,target) or not Units.targetable(s,e.owner_id,e.card,target): return {}
	return Actions.optional({"安帕罗 · 破坏受伤战魂 · "+target.card_data.card_name:_destroy.bind(s,e)})

static func _destroy(s: GameState,e: Dictionary) -> void:
	if _anparo_choices(s,e).is_empty(): return
	var target: UnitInstance = e.target.current_target()
	Units.leave(s,target,s.graveyard[target.owner_id],e.unit,true,false,e.owner_id)

static func _damage_key(unit: UnitInstance) -> String:
	return "dijie_player_damage:%d" % unit.get_instance_id()

static func _deck_key(p: int) -> String:
	return "dijie_deck_protection:%d" % p

static func field_options(s: GameState,u: UnitInstance) -> Dictionary:
	if not _can_return(s,u): return {}
	return {"规则 · 地劫回到卡组底，保护我方卡组":Rules.instant(_return.bind(s,u))}

static func _can_return(s: GameState,u: UnitInstance) -> bool:
	var p := u.owner_id
	return Rules.active(s,u) and s.has_priority(p) and u.has_skill(DECK_GUARD) \
		and not u.effects_suppressed_this_turn and not preload("res://core/FantasyDamage.gd").non_keyword_suppressed(s,u) \
		and not s.used.has(_damage_key(u)) and not s.blocks_effect_move(u,p,u.card_data) \
		and not preload("res://core/G2Zones.gd").blocks_return(s,u,s.deck[p])

static func _return(s: GameState,u: UnitInstance) -> void:
	if not _can_return(s,u): return
	var p := u.owner_id
	if not Units.leave(s,u,s.deck[p],null,false,false,p): return
	if u.card_data not in s.deck[u.true_owner()]: return
	s.used[_deck_key(p)] = true
	s.rule_action_resolved(p)

static func deck_blocked(s: GameState,p: int,origin: CardData = null) -> bool:
	if not s.print_mode or not s.used.has(_deck_key(p)): return false
	if s.current_effect_kind == "trigger": return true
	var source := origin if origin else s.current_effect_card
	if not source: return false
	var original := CardDatabase.get_card(source.id)
	return original and original.card_name == "河图·地劫"
