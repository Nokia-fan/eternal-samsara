extends RefCounted

const HERO := "JX-02"
const SPELL := "JX-14"
const DARK := Enums.Element.DARK
const Units := preload("res://core/M1Units.gd")
const Actions := preload("res://core/M23Actions.gd")
const Activation := preload("res://core/ActivatedEffect.gd")

static func hero_options(s: GameState,u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	var label := "舍弃一张唐门卡牌，然后抽一张"
	return Activation.wrap(s,p,"jx02:draw:%d" % u.get_instance_id(),{label:_discard_options.bind(s,p)},1,_hero_ready.bind(s,p,u),Callable(),u)

static func _hero_ready(s: GameState,p: int,u: UnitInstance) -> bool:
	return Units.active(s,u) and Actions.active(s,u) and u.owner_id == p and u.card_data.id == HERO and not _discard_options(s,p).is_empty()

static func _discard_options(s: GameState,p: int) -> Dictionary:
	var out := {}
	for i in s.hand[p].size():
		var c: CardData = s.hand[p][i]
		if "唐门" not in c.subtypes: continue
		var label := EffectChain.private_detail("舍弃第%d张手牌" % (i+1),c.card_name)
		out[label] = _discard_and_draw.bind(s,p,c,i)
	return Actions.once(out)

static func _discard_and_draw(s: GameState,p: int,c: CardData,index: int) -> void:
	if "唐门" in c.subtypes and s.discard_card(p,c,"hand",index):
		s.draw_card(p)

static func hero_dealt(s: GameState,source: UnitInstance,spent: Dictionary) -> void:
	if not s.print_mode or not source or source.card_data.id != HERO or source.face_down: return
	var p := source.owner_id
	# 同次战斗中的突袭及分担共享伤害记录。该能力自己的追加伤害不再次排入同一能力。
	var key := _damage_key(source)
	if spent.has(key) or preload("res://core/FantasyEvents.gd").triggers_blocked(s,source): return
	if source not in s.boards[p].attack_slots + s.boards[p].defense_slots and source not in Units.all_units(s.boards[p]): return
	spent[key] = true
	s.queue_card_event(p,source.card_data,_damage_options,{"unit":source})

static func _damage_key(source: UnitInstance) -> String:
	return "jx02:damage:%d" % source.get_instance_id()

static func _damage_options(s: GameState,event: Dictionary) -> Dictionary:
	var hit := _extra_hit.bind(s,event.owner_id,event.unit)
	return Actions.optional(Actions.units(s,event.owner_id,event.card,[1-event.owner_id,event.owner_id],
		"造成2点伤害",hit,Callable(),Enums.CardType.BATTLE_SPIRIT,true))

static func _extra_hit(target: UnitInstance,s: GameState,p: int,source: UnitInstance) -> void:
	var marks := {_damage_key(source):true}
	# 改变控制权不改已登记的触发控制者，来源实体仍用于记录伤害。
	var hit := DamageResolver.hit(s,target,2,source,false,true,false,marks,true,false,{},p)
	if DamageResolver.apply_hit(s,target,hit,source,false,p):
		Units.leave(s,target,s.graveyard[target.owner_id],source,true,false,p)

static func magic_discarded(s: GameState,p: int,c: CardData) -> void:
	if not s.print_mode or c.id != SPELL: return
	var origin := s.current_effect_card
	if not origin or s.current_effect_controller < 0 or "剑侠" not in origin.subtypes: return
	var entry := {"card":c,"owner":p,"index":s.graveyard[p].size()-1}
	s.queue_card_event(p,c,_reveal_options,{"grave_entry":entry,"effect_kind":"rule"})

static func magic_left_grave(s: GameState,p: int,c: CardData) -> void:
	for event: Dictionary in s.pending_leave_triggers:
		var entry: Dictionary = event.get("grave_entry",{})
		if not entry.is_empty() and entry.owner == p and entry.card == c:
			entry.index = -1

static func _move_from_grave(s: GameState,event: Dictionary) -> bool:
	var p: int = event.owner_id
	var grave: Dictionary = event.grave_entry
	var c: CardData = event.card
	if grave.index < 0: return false
	var pile := s.graveyard[p]
	if not s.matches_grave_entry(grave) and pile.count(c) == 1: grave.index = pile.find(c)
	return s.matches_grave_entry(grave) and s.can_move_grave(p,c,"field",p) and s.mana_count(p) >= 3 \
		and s.mana_count(p,DARK) >= 2 and not s.boards[p].sea_replaces_magic

static func _reveal_options(s: GameState,event: Dictionary) -> Dictionary:
	if not _move_from_grave(s,event): return {}
	var p: int = event.owner_id
	var out := {}
	for slot: int in s.boards[p].magic_destinations():
		out["暗2无1 · 放置兰摧玉折 · 魔法区%d" % (slot+1)] = _reveal.bind(s,event,slot)
	return Actions.optional(out)

static func _reveal(s: GameState,event: Dictionary,slot: int) -> void:
	if not _move_from_grave(s,event): return
	var p: int = event.owner_id
	if not s.boards[p].place_magic(event.card,slot): return
	s.take_grave_entry(event.grave_entry)
	preload("res://core/ExtraMagicEvents.gd").departed(s,p,event.card)

static func start_collect(s: GameState,p: int,events: Array[Dictionary]) -> void:
	var b := s.boards[p]
	for slot in b.magic_slots.size():
		var c: CardData = b.magic_slots[slot]
		if c and c.id == SPELL and preload("res://core/EarlyRules.gd").magic_active(s,c):
			events.append({"owner_id":p,"card":c,"slot":slot,"generation":b.magic_generation[slot],"origin":"魔法区%d" % (slot+1)})

static func start_choices(s: GameState,event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	if not s.boards[p].matches_magic(event.slot,event.card,event.generation): return {}
	if not preload("res://core/EarlyRules.gd").magic_active(s,event.card): return {}
	return {"兰摧玉折 · 对方受到2点黑暗伤害":start_damage.bind(s,event)}

static func start_damage(s: GameState,event: Dictionary) -> void:
	if s.is_game_over or s.pending_turn_start.is_empty() or not is_same(s.pending_turn_start[0],event): return
	if event.get("damage_started",false) or s.turn_start_order_player() >= 0 or start_choices(s,event).is_empty(): return
	event.damage_started = true
	var p: int = event.owner_id
	if PrintDuel.M1Spells.Quick.player(s,p,event.card,1-p):
		s.apply_damage_to_player(1-p,2,false,p,false,false,s.complete_start_effect.bind(event))
	else:
		s.complete_start_effect(event)

static func magic_leaving(s: GameState,p: int,c: CardData,actor: int = -1) -> void:
	if not s.print_mode or p not in [0,1] or not c or c.total_cost < 4 or s.quiet_departure or s.current_effect_kind == "combat": return
	if actor < 0:
		if not s.current_effect_card: return
		actor = s.current_effect_controller
	if actor != 1-p or c.card_type not in [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL]: return
	# 602。离场时先收集仍有效的来源，包括正因这个效果离场的兰摧玉折本身。
	for observer: CardData in s.boards[p].magic_slots:
		if observer and observer.id == SPELL and preload("res://core/EarlyRules.gd").magic_active(s,observer):
			s.queue_card_event(p,observer,_discard_all_options)

static func _discard_all_options(s: GameState,event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	if s.hand[1-p].is_empty() or not PrintDuel.M1Spells.Quick.player(s,p,event.card,1-p): return {}
	return {"兰摧玉折 · 对方舍弃所有手牌":_discard_all.bind(s,p,event.card)}

static func _discard_all(s: GameState,p: int,c: CardData) -> void:
	var q := 1-p
	if not PrintDuel.M1Spells.Quick.player(s,p,c,q): return
	for i in range(s.hand[q].size()-1,-1,-1):
		s.discard_card(q,s.hand[q][i],"hand",i)
