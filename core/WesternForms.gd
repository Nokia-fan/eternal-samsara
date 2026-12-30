extends RefCounted

const A := preload("res://core/M23Actions.gd")
const R := preload("res://core/EarlyRules.gd")
const Act := preload("res://core/ActivatedEffect.gd")
const Runtime := preload("res://core/CardEffectRuntime.gd")
const ROC := "P3-X10"
const EAR := "P3-X11"
const JADE := "P3-X19"
const FIREFLY := "P3-X02"
const JADE_LINK := &"western_jade_link"

static func options(s: GameState,u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	match u.card_data.id:
		ROC:
			if s.mana_count(p,Enums.Element.WIND) < 2 or not A.movable(s,p,u.card_data,u): return {}
			return Act.wrap(s,p,"roc:%d" % u.get_instance_id(),{"移出游戏，再放置金翅大鹏雕":_roc.bind(s,p,u)},1,A.active.bind(s,u),Callable(),u)
		EAR:
			return _ear_options(s,p,u)
		JADE:
			var model := jade_model(u)
			if model: return Runtime.activation_options(s,u,model,true)
	return {}

static func _roc(s: GameState,p: int,original: UnitInstance) -> Dictionary:
	var u := original.current_target()
	if u.owner_id != p or not A.face_up(s,u) or not A.movable(s,p,u.card_data,u): return {}
	var pile := s.removed[u.true_owner()]
	var before := pile.size()
	var prior := s.quiet_departure
	s.quiet_departure = u
	var departed := A.Members.leave(s,u,s.removed[p],null,false,false,p)
	s.quiet_departure = prior
	if not departed or pile.size() != before+1 or pile.back() != u.card_data: return {}
	var c := u.card_data
	var out := {}
	for zone: Enums.ZoneType in [Enums.ZoneType.ATTACK_ZONE,Enums.ZoneType.DEFENSE_ZONE]:
		for slot in 3:
			if not s.boards[p].is_slot_empty(zone,slot): continue
			out[PrintDuel.placement_label(c,zone,slot)] = _roc_return.bind(s,p,c,pile,before,zone,slot)
	return out

static func _roc_return(s: GameState,p: int,c: CardData,pile: Array,index: int,zone: Enums.ZoneType,slot: int) -> void:
	var after := func() -> void:
		var slots := s.boards[p].attack_slots if zone == Enums.ZoneType.ATTACK_ZONE else s.boards[p].defense_slots
		slots[slot].temporary_no_player_damage = true
	PrintDuel._place_by_effect(s,p,c,pile,zone,slot,false,after,-1,index,true)

static func _ear_options(s: GameState,p: int,u: UnitInstance) -> Dictionary:
	var key := "western_ear:%d" % u.get_instance_id()
	if s.used.has(key): return {}
	var out := {}
	for source: Dictionary in [{"name":"手牌","pile":s.hand[p]},{"name":"墓地","pile":s.graveyard[p]},{"name":"额外卡组","pile":s.extra_deck[p]}]:
		for index in source.pile.size():
			var c: CardData = source.pile[index]
			if not "悟空" in c.card_name: continue
			var label := "展示%s第%d张 · %s" % [source.name,index+1,c.card_name]
			out[label] = R.instant(_ear_gain.bind(s,p,u,key,c,source.pile,index,null))
	for model: UnitInstance in A.Members.all_units(s.boards[p]):
		if not "悟空" in model.card_data.card_name: continue
		out["展示战区 · "+A.place_label(p,model,s)] = R.instant(_ear_gain.bind(s,p,u,key,model.card_data,[],0,model))
	return out

static func _ear_gain(s: GameState,p: int,u: UnitInstance,key: String,c: CardData,pile: Array,index: int,model: UnitInstance) -> void:
	if s.used.has(key) or not s.has_priority(p) or not A.active(s,u) or u.owner_id != p: return
	if model:
		if not A.active(s,model) or model.owner_id != p or model.card_data != c: return
	elif index >= pile.size() or pile[index] != c: return
	s.used[key] = true
	s.card_revealed.emit(p,c)
	A.revealed(s,p,c)
	preload("res://core/M23Copy.gd")._gain(s,u,[c])

static func jade_choices(s: GameState,u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	var out := {}
	for target: UnitInstance in A.Members.all_units(s.boards[1-p]):
		if A.affects(s,p,u.card_data,target,A.SPIRIT,true) and A.movable(s,p,u.card_data,target):
			out["移出 · "+A.place_label(p,target,s)] = _jade_absorb.bind(s,p,u,target)
	return out

static func _jade_absorb(s: GameState,p: int,u: UnitInstance,target: UnitInstance) -> void:
	target = target.current_target()
	if not A.active(s,u) or target.owner_id != 1-p or not A.affects(s,p,u.card_data,target,A.SPIRIT,true): return
	if not A.movable(s,p,u.card_data,target): return
	var holder := target.true_owner()
	var pile := s.removed[holder]
	var before := pile.size()
	var c := target.card_data
	if not A.Members.leave(s,target,s.removed[target.owner_id],null,false,false,p) or pile.size() <= before or pile.back() != c: return
	var reference := c.duplicate() as CardData
	pile[-1] = reference
	u.set_meta(JADE_LINK,{"print":c,"ref":reference,"owner":holder})
	s.refresh_print_effects()

static func jade_model(u: UnitInstance) -> CardData:
	var link: Dictionary = u.get_meta(JADE_LINK,{})
	if link.is_empty(): return null
	var s := u.duel_state()
	return link.print if s and link.ref in s.removed[link.owner] else null

static func on_banish(s: GameState,c: CardData) -> void:
	for board: BoardState in s.boards:
		for u: UnitInstance in A.Members.all_units(board):
			var link: Dictionary = u.get_meta(JADE_LINK,{})
			if not link.is_empty() and link.ref == c: u.remove_meta(JADE_LINK)

static func on_leave(s: GameState,u: UnitInstance,landing: Array,by_card: bool,top: bool) -> void:
	var p := u.owner_id
	var c := u.card_data
	if c.id == JADE:
		var link: Dictionary = u.get_meta(JADE_LINK,{})
		if not link.is_empty() and link.ref in s.removed[link.owner]:
			s.queue_card_event(p,c,_jade_return,link)
	elif c.id == FIREFLY and by_card:
		var holder := u.true_owner()
		for origin: String in ["hand","graveyard","deck"]:
			var source: Array = s.get(origin)[holder]
			if not is_same(source,landing): continue
			var index := source.find(c) if top else source.rfind(c)
			if index >= 0:
				s.queue_card_event(p,c,_firefly_options,{"origin":origin,"holder":holder,"index":index,"effect_kind":"rule"})

static func _jade_return(s: GameState,event: Dictionary) -> Dictionary:
	if event.ref not in s.removed[event.owner] or event.print.is_extra_deck: return {}
	return {"归还 · "+event.print.card_name:_jade_restore.bind(s,event)}

static func _jade_restore(s: GameState,event: Dictionary) -> void:
	if event.ref not in s.removed[event.owner]: return
	s.removed[event.owner].erase(event.ref)
	s.hand[event.owner].append(event.print)

static func _firefly_options(s: GameState,event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	var out := {}
	for u: UnitInstance in A.Members.all_units(s.boards[1-p]):
		if u.allows_effect(u.owner_id,event.card,false,"rule"):
			out["移出灵飞萤 · "+A.place_label(p,u,s)+"失去特殊能力与战斗修正"] = _firefly.bind(s,event,u)
	return A.optional(out)

static func _firefly(s: GameState,event: Dictionary,original: UnitInstance) -> void:
	var target := original.current_target()
	if not A.face_up(s,target) or target.owner_id == event.owner_id or not target.allows_effect(target.owner_id,event.card,false,"rule"): return
	if not s.move_card_to_removed(event.holder,event.card,event.origin,event.index): return
	var suppress := func() -> Dictionary:
		target.temporary_keyword_loss = true
		target.suppress_stats_this_turn()
		return {}
	s.with_effect_scope("rule",target.owner_id,suppress,false,event.card)
