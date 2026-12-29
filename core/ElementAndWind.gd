extends RefCounted

const Units := preload("res://core/M1Units.gd")
const Magic := preload("res://core/FieldMagic.gd")
const Zones := preload("res://core/G2Zones.gd")
const Rule := preload("res://core/StoneRules.gd").Command
const Activation := preload("res://core/ActivatedEffect.gd")
const CANNON := "M9-23"
const WINDMILL := "SF-10"
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const WIND := Enums.Element.WIND
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE

static func extra_options(s: GameState,p: int,c: CardData) -> Dictionary:
	if not _extra_ready(s,p,c,s.current_turn): return {}
	var wind := _materials(s,p,true)
	if wind.size() < 2 or _materials(s,p,false).is_empty(): return {}
	return _material_options(s,p,c,s.current_turn,[])

static func _extra_ready(s: GameState,p: int,c: CardData,turn: int) -> bool:
	return s.current_turn == turn and s.has_priority(p) and c in s.extra_deck[p] and s.boards[p].allows_unit(c) \
		and s.can_enter_from(p,c,"extra") and s.can_exile_grave(p,p) \
		and (null in s.boards[p].attack_slots or null in s.boards[p].defense_slots)

static func _element_magic(c: CardData,wind: bool) -> bool:
	return Magic.is_spell(c) and "元素" in c.subtypes and c.has_element(WIND) == wind

static func _materials(s: GameState,p: int,wind: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in s.graveyard[p].size():
		var c: CardData = s.graveyard[p][i]
		if _element_magic(c,wind) and s.can_move_grave(p,c,"removed",p): out.append(_grave_card(s,p,i))
	return out

static func _material_options(s: GameState,p: int,c: CardData,turn: int,selected: Array[Dictionary]) -> Dictionary:
	if not _extra_ready(s,p,c,turn): return {}
	var out := {}
	for item: Dictionary in _materials(s,p,selected.size() < 2):
		if selected.any(func(other: Dictionary) -> bool: return other.card == item.card and other.copy == item.copy): continue
		var next: Array[Dictionary] = selected.duplicate()
		next.append(item)
		var builder := _material_options.bind(s,p,c,turn,next) if next.size() < 3 else _placement_options.bind(s,p,c,turn,next)
		out["选择第%d张素材 · %s" % [next.size(),_grave_label(item,p)]] = Rule.new(Callable(),builder).as_callable()
	return out

static func _placement_options(s: GameState,p: int,c: CardData,turn: int,selected: Array[Dictionary]) -> Dictionary:
	var out := {}
	if not _extra_ready(s,p,c,turn): return out
	for item: Dictionary in selected:
		if _grave_index(s,item) < 0: return out
	for zone: Enums.ZoneType in [DEF,ATK]:
		for slot in 3:
			if not s.boards[p].is_slot_empty(zone,slot): continue
			var place := _place_cannon.bind(s,p,c,turn,selected,zone,slot)
			out[PrintDuel.placement_label(c,zone,slot)] = Rule.new(place).as_callable()
	return out

static func _place_cannon(s: GameState,p: int,c: CardData,turn: int,selected: Array[Dictionary],zone: Enums.ZoneType,slot: int) -> void:
	if not _extra_ready(s,p,c,turn) or not s.boards[p].is_slot_empty(zone,slot): return
	var indexes: Array[int] = []
	for item: Dictionary in selected:
		var index := _grave_index(s,item)
		if index < 0 or index in indexes or not s.can_move_grave(p,item.card,"removed",p): return
		indexes.append(index)
	indexes.sort()
	indexes.reverse()
	for index: int in indexes:
		if not s.move_card_to_removed(p,s.graveyard[p][index],"graveyard",index): return
	PrintDuel._place_by_effect(s,p,c,s.extra_deck[p],zone,slot,false,s.rule_action_resolved.bind(p))

static func field_options(s: GameState,u: UnitInstance) -> Dictionary:
	if not Units.active(s,u) or not s.has_priority(u.owner_id): return {}
	return _cannon_options(s,u) if u.card_data.id == CANNON else _windmill_options(s,u)

static func _cannon_options(s: GameState,u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	var c := u.card_data
	var out := {}
	for target: UnitInstance in Units.all_units(s.boards[1-p],true):
		if _can_return(s,p,c,target):
			out["回卡组底 · "+Units.label(p,target)] = _cannon_return.bind(s,p,c,target)
	return Units.activation(s,u,"cannon",out)

static func _can_return(s: GameState,p: int,c: CardData,u: UnitInstance) -> bool:
	if u.owner_id == p or u.card_data.card_type != SPIRIT or u not in Units.all_units(s.boards[u.owner_id]): return false
	if not Units.targetable(s,p,c,u,true) or Zones.blocks_return(s,u,s.deck[u.true_owner()]): return false
	if u.effects_suppressed_this_turn or u.get_meta("m23_suppressed_keywords",false): return false
	return u.strikes_first() or u.card_data.is_instant or u.learned(&"is_instant") or PrintDuel.FantasyDamage.has_piercing(s,u)

static func _cannon_return(s: GameState,p: int,c: CardData,original: UnitInstance) -> Dictionary:
	var u := original.current_target()
	if not _can_return(s,p,c,u): return {}
	var owner := u.true_owner()
	var deck := s.deck[owner]
	var before: int = deck.count(u.card_data)
	if not Units.leave(s,u,deck,null,false,false,p) or deck.count(u.card_data) <= before: return {}
	var token := CardData.new("TOKEN-PHASE-FUSION","相位融合体指示物",SPIRIT,WIND,0,6,6)
	token.subtypes.assign(["元素"])
	return PrintDuel.placement_options(s,p,token,[token])

static func _windmill_options(s: GameState,u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	var c := u.card_data
	var key := "windmill:%d" % u.get_instance_id()
	if s.used.has(key) or _grave_candidates(s,p).size() < 2: return {}
	var out := {}
	for target: UnitInstance in Units.all_units(s.boards[p],true):
		if Units.targetable(s,p,c,target):
			out["破坏 · "+Units.label(p,target)] = _windmill_step(s,u,{"unit":target})
	for side: int in [p,1-p]:
		for host: UnitInstance in Units.all_units(s.boards[side],true):
			for i in host.attached_arms.size():
				var arm: Dictionary = host.attached_arms[i]
				if int(arm.get("owner_id",host.true_owner())) == p:
					out["破坏武装 · %s · 第%d件 · %s" % [Units.label(p,host),i+1,arm.card.card_name]] = _windmill_step(s,u,{"host":host,"arm":arm})
	for item: Dictionary in Magic.entries(s,p,true,c):
		out["破坏 · "+Magic.target_label(p,p,item)] = _windmill_step(s,u,{"magic":item})
	var b := s.boards[p]
	if b.formation_slot and PrintDuel.Formations.allows_destruction(s,p,p):
		out["破坏己方阵型 · "+b.formation_slot.card_name] = _windmill_step(s,u,{"formation":b.formation_generation,"card":b.formation_slot})
	for i in s.stones[p].size():
		var serial := s.stone_id(p,i)
		if s.can_target_stone(p,serial,p):
			out["破坏己方法力石%d" % (i+1)] = _windmill_step(s,u,{"stone":serial})
	return out

static func _windmill_step(s: GameState,u: UnitInstance,target: Dictionary) -> Callable:
	var selected: Array[Dictionary] = []
	return EffectChain.preselect(_windmill_graves.bind(s,u,target,selected))

static func _windmill_graves(s: GameState,u: UnitInstance,target: Dictionary,selected: Array[Dictionary]) -> Dictionary:
	var p := u.owner_id
	var c := u.card_data
	var out := {}
	for item: Dictionary in _grave_candidates(s,p):
		if selected.any(func(other: Dictionary) -> bool: return other.owner == item.owner and other.card == item.card and other.copy == item.copy): continue
		var next: Array[Dictionary] = selected.duplicate()
		next.append(item)
		var label := "回卡组底第%d张 · %s" % [next.size(),_grave_label(item,p)]
		if next.size() == 1:
			out[label] = EffectChain.preselect(_windmill_graves.bind(s,u,target,next))
		else:
			var ready := _windmill_ready.bind(s,u,c,p,target,next)
			var effect := _windmill_destroy.bind(s,p,c,u,target,next)
			out.merge(Activation.wrap(s,p,"windmill:%d" % u.get_instance_id(),{label:effect},1,ready,Callable(),u))
	return out

static func _windmill_ready(s: GameState,u: UnitInstance,c: CardData,p: int,target: Dictionary,pair: Array[Dictionary]) -> bool:
	if u.owner_id != p or u.card_data != c or not Units.active(s,u) or not _field_present(s,p,c,target): return false
	for item: Dictionary in pair:
		if _grave_index(s,item) < 0 or not s.can_move_grave(item.owner,item.card,"deck",p): return false
	return true

static func _field_present(s: GameState,p: int,c: CardData,target: Dictionary) -> bool:
	if target.has("unit"):
		var u: UnitInstance = target.unit.current_target()
		return u.owner_id == p and u in Units.all_units(s.boards[p]) and Units.targetable(s,p,c,u)
	if target.has("arm"):
		var host: UnitInstance = target.host.current_target()
		return int(target.arm.get("owner_id",host.true_owner())) == p and host in Units.all_units(s.boards[host.owner_id]) \
			and host.attached_arms.any(func(item: Dictionary) -> bool: return is_same(item,target.arm))
	if target.has("magic"): return Magic.present(s,p,target.magic,c)
	if target.has("formation"):
		var b := s.boards[p]
		return b.formation_slot == target.card and b.formation_generation == target.formation and PrintDuel.Formations.allows_destruction(s,p,p)
	return s.can_target_stone(p,target.stone,p)

static func _windmill_destroy(s: GameState,p: int,c: CardData,source: UnitInstance,target: Dictionary,pair: Array[Dictionary]) -> void:
	if not _field_present(s,p,c,target): return
	var after := _return_grave_pair.bind(s,p,pair)
	if target.has("unit"):
		var u: UnitInstance = target.unit.current_target()
		Units.leave(s,u,s.graveyard[p],source,true,false,p,false,true,after)
	elif target.has("magic"):
		Magic.destroy(s,p,target.magic,true,p,true,after)
	elif target.has("arm"):
		var host: UnitInstance = target.host.current_target()
		if not preload("res://core/EarlyTargets.gd").separate(host,target.arm): return
		preload("res://core/PrintArms.gd").leave(s,host,target.arm.card,source,p,true)
		s.refresh_print_effects()
		if host.is_destroyed(): Units.leave(s,host,s.graveyard[host.owner_id],null,true,false,p)
		after.call()
	elif target.has("formation"):
		if PrintDuel.Formations.move_by_effect(s,p,p,true): after.call()
	elif s.move_stone_out(p,s.stone_index(p,target.stone),"grave"):
		after.call()

static func _grave_candidates(s: GameState,p: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for q: int in [p,1-p]:
		for i in s.graveyard[q].size():
			var c: CardData = s.graveyard[q][i]
			if s.can_move_grave(q,c,"deck",p): out.append(_grave_card(s,q,i))
	return out

static func _grave_card(s: GameState,owner: int,index: int) -> Dictionary:
	var pile := s.graveyard[owner]
	var c: CardData = pile[index]
	return {"owner":owner,"index":index,"card":c,"count":pile.count(c),"copy":pile.slice(0,index+1).count(c),"before":pile.duplicate()}

static func _grave_label(item: Dictionary,p: int) -> String:
	return "%s墓地%d · %s" % ["己方" if p == item.owner else "对方",item.index+1,item.card.card_name]

static func _grave_index(s: GameState,item: Dictionary) -> int:
	var pile := s.graveyard[item.owner]
	# 前段破坏可以在墓地末尾追加同印副本，前面已选的实体位置仍有效。
	if pile.size() >= item.before.size() and pile.slice(0,item.before.size()) == item.before: return item.index
	return Units.declared_index(pile,item.card,item.count,item.copy)

static func _return_grave_pair(s: GameState,p: int,pair: Array[Dictionary]) -> void:
	var moves: Array[Dictionary] = []
	for item: Dictionary in pair:
		var index := _grave_index(s,item)
		if index >= 0 and s.can_move_grave(item.owner,item.card,"deck",p):
			moves.append({"owner":item.owner,"index":index,"card":item.card})
	# 先记下仍在墓地的两个实际位置，再按选择顺序往底部放置。
	for i in moves.size():
		var move := moves[i]
		s.graveyard[move.owner].remove_at(move.index)
		for j in range(i+1,moves.size()):
			if moves[j].owner == move.owner and moves[j].index > move.index: moves[j].index -= 1
		if move.card.is_extra_deck:
			s.removed[move.owner].append(move.card)
			s.queue_banish_trigger(move.owner,move.card,"graveyard")
		else:
			s.deck[move.owner].append(move.card)
		preload("res://core/ExtraMagicEvents.gd").departed(s,move.owner,move.card)
	s.refresh_print_effects()
