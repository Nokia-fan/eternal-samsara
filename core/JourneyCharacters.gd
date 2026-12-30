extends RefCounted

const A := preload("res://core/M23Actions.gd")
const R := preload("res://core/EarlyRules.gd")
const Act := preload("res://core/ActivatedEffect.gd")
const Magic := preload("res://core/FieldMagic.gd")
const E := Enums.Element
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const GraveChoice := preload("res://core/GraveReferences.gd").GraveChoice

static func unit_options(s: GameState,u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	var c := u.card_data
	var out := _wind_choices(s,p,c) if c.id == "P2-39" else _ape_choices(s,p,c)
	return Act.wrap(s,p,"journey_relic:%d" % u.get_instance_id(),out,1,A.active.bind(s,u),Callable(),u)

static func shield(s: GameState,p: int,c: CardData) -> Dictionary:
	if not _shield_ready(s,p,c): return {}
	return {"舍弃自身 · 防止我方本回合的战斗伤害": R.instant(_shield.bind(s,p,c))}

static func _shield_ready(s: GameState,p: int,c: CardData) -> bool:
	return s.has_priority(p) and c in s.hand[p] and GameState.Packs.M23.meets(s,p,{E.WATER:2,E.LIGHT:2})

static func _shield(s: GameState,p: int,c: CardData) -> void:
	if not _shield_ready(s,p,c) or not s.discard_card(p,c): return
	s.used["P2-54:combat:%d" % p] = true
	s.rule_action_resolved(p)

static func entered(s: GameState,owner: int,c: CardData) -> void:
	if not c or c.total_cost < 5: return
	var p := 1-owner
	var wolf := CardDatabase.get_card("P2-65")
	if _wolf_ready(s,p,wolf): s.queue_card_event(p,wolf,_wolf_options)

static func _wolf_ready(s: GameState,p: int,c: CardData) -> bool:
	return c in s.hand[p] and not s.hand[1-p].is_empty() and GameState.Packs.M23.meets(s,p,{E.LIGHT:2,E.DARK:1})

static func _wolf_options(s: GameState,event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	var c: CardData = event.card
	if not _wolf_ready(s,p,c): return {}
	return A.optional({"舍弃九空 · 随机舍弃对方最多两张手牌":_wolf.bind(s,p,c)})

static func _wolf(s: GameState,p: int,c: CardData) -> void:
	if not _wolf_ready(s,p,c) or not s.discard_card(p,c) or s.player_immune_to(1-p,p): return
	var q := 1-p
	for i in mini(2,s.hand[q].size()):
		var index := randi_range(0,s.hand[q].size()-1)
		s.discard_card(q,s.hand[q][index],"hand",index)

static func _ape_choices(s: GameState,p: int,c: CardData) -> Dictionary:
	var out := {}
	for link: Dictionary in s.effect_chain.items:
		if link.controller != 1-p or not CardEffectRuntime._counterable(s,p,c,link): continue
		out["无效起动 · 连锁%d · %s" % [link.chain_index,link.card.card_name]] = _ape.bind(s,p,c,link)
	return out

static func _ape(s: GameState,p: int,c: CardData,link: Dictionary) -> void:
	for i in s.effect_chain.items.size():
		if not is_same(link,s.effect_chain.items[i]): continue
		if link.controller != 1-p or not CardEffectRuntime._counterable(s,p,c,link): return
		var u := CardEffectRuntime._counter_source(s,link)
		s.effect_chain.items.remove_at(i)
		if A.face_up(s,u): A.Members.leave(s,u,s.removed[u.true_owner()],null,false,false,p)
		return

static func _wind_choices(s: GameState,p: int,c: CardData) -> Dictionary:
	if not R.count(s,p,E.EARTH,2,4): return {}
	var out := {}
	for i in s.graveyard[p].size():
		var card: CardData = s.graveyard[p][i]
		if card.card_type != SPIRIT or not s.can_move_grave(p,card,"deck",p): continue
		var target := GraveChoice.new()
		target.owner = p
		target.index = i
		target.card = card
		var action := Act.Declaration.new()
		action.validate = target.present.bind(s)
		action.prepare = target.declare.bind(s)
		action.action = _wind_grave.bind(s,p,c,target)
		out["置底 · 墓地%d · %s" % [i+1,card.card_name]] = action.perform.bind(action)
	for u: UnitInstance in A.Members.all_units(s.boards[p]):
		if _can_bottom(s,p,c,u):
			out["置底 · "+A.place_label(p,u,s)] = _wind_field.bind(s,p,c,u)
	return out

static func _can_bottom(s: GameState,p: int,c: CardData,u: UnitInstance) -> bool:
	return u.owner_id == p and A.affects(s,p,c,u) and not s.blocks_effect_move(u,p,c) \
		and not preload("res://core/G2Zones.gd").blocks_return(s,u,s.deck[u.true_owner()])

static func _wind_grave(s: GameState,p: int,c: CardData,target: GraveChoice) -> Dictionary:
	var card: CardData = target.reference if target.reference else target.card
	var i := s.graveyard[p].find(card) if target.reference else (target.index if target.present(s) else -1)
	if i < 0 or not s.can_move_grave(p,card,"deck",p): return {}
	if card.is_extra_deck:
		s.move_card_to_removed(p,card,"graveyard",i)
		return {}
	s.graveyard[p].remove_at(i)
	s.deck[p].append(preload("res://core/GraveReferences.gd").printed_card(s,card))
	s.refresh_print_effects()
	return _wind_decks(s,p,c)

static func _wind_field(s: GameState,p: int,c: CardData,original: UnitInstance) -> Dictionary:
	var u := original.current_target()
	if not _can_bottom(s,p,c,u): return {}
	var deck := s.deck[u.true_owner()]
	var before: int = deck.size()
	if not A.Members.leave(s,u,deck,null,false,false,p) or deck.size() == before: return {}
	return _wind_decks(s,p,c)

static func _wind_decks(s: GameState,p: int,c: CardData) -> Dictionary:
	var out := {}
	for q: int in [p,1-p]:
		if s.deck[q].is_empty() or s.deck_immune_to_effect(q): continue
		out["舍弃%s卡组顶两张" % ("我方" if q == p else "对方")] = _wind_mill.bind(s,p,c,q)
	return A.once(out)

static func _wind_mill(s: GameState,p: int,c: CardData,q: int) -> Dictionary:
	if s.deck_immune_to_effect(q): return {}
	var spirit := false
	for i in mini(2,s.deck[q].size()):
		var card: CardData = s.deck[q][0]
		if s.discard_card(q,card,"deck",0) and card.card_type == SPIRIT: spirit = true
	if not spirit: return {}
	var allowed := func(u: UnitInstance) -> bool: return u.field_total_cost() <= 5
	var suppress := func(u: UnitInstance) -> void: u.effects_suppressed_this_turn = true
	var out := A.units(s,p,c,[1-p,p],"本回合失去效果",suppress,allowed)
	var magic_allowed := func(item: Dictionary) -> bool: return item.card.total_cost <= 5
	out.merge(A.magics(s,p,c,[1-p,p],"本回合失去效果",_mute_magic.bind(s),magic_allowed))
	return A.once(out)

static func _mute_magic(owner: int,item: Dictionary,s: GameState) -> void:
	s.used["P2-39:muted:%s" % item.card.id] = true
	if item.zone == "magic":
		s.used[_slot_key(owner,item.generation)] = true
	else:
		item.attachment["journey_mute_turn"] = s.current_turn
	s.refresh_print_effects()

static func _slot_key(owner: int,generation: int) -> String:
	return "P2-39:magic:%d:%d" % [owner,generation]

static func slot_muted(s: GameState,owner: int,slot: int) -> bool:
	return slot >= 0 and slot < s.boards[owner].magic_generation.size() \
		and s.used.has(_slot_key(owner,s.boards[owner].magic_generation[slot]))

static func item_muted(s: GameState,owner: int,item: Dictionary) -> bool:
	if item.is_empty(): return false
	if item.zone == "magic": return slot_muted(s,owner,item.index)
	return item.attachment.get("journey_mute_turn",-1) == s.current_turn

static func all_copies_muted(s: GameState,c: CardData) -> bool:
	if not s.used.has("P2-39:muted:%s" % c.id): return false
	var found := false
	for owner in 2:
		for item: Dictionary in Magic.entries(s,owner,false):
			if item.card != c: continue
			if not item_muted(s,owner,item): return false
			found = true
	return found
