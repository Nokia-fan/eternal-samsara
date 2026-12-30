extends RefCounted

const A := preload("res://core/M23Actions.gd")
const Act := preload("res://core/ActivatedEffect.gd")
const R := preload("res://core/EarlyRules.gd")
const Magic := preload("res://core/FieldMagic.gd")
const Enchants := preload("res://core/M23Enchants.gd")
const Damage := preload("res://core/DamageResolver.gd")
const GraveChoice := preload("res://core/GraveReferences.gd").GraveChoice
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const WATER := Enums.Element.WATER
const DRAGONS := ["P2-19","P2-20","P2-21"]
const FIELD := ["P2-05","P2-13","P2-25","P2-51"]

static func entry(s: GameState,u: UnitInstance) -> Dictionary:
	return A.optional(A.discard(s,u.owner_id,Magic.is_spell,s.draw_batch.bind(u.owner_id,2)))

static func hand(s: GameState,p: int,c: CardData) -> Dictionary:
	if not s.has_priority(p) or c not in s.hand[p]: return {}
	if c.id == "P2-06": return _recover_options(s,p,c)
	if not R.count(s,p,WATER,2,5): return {}
	var army: Array = s.graveyard[p].filter(_army)
	if army.size() < 4 or army.any(func(card: CardData) -> bool: return not s.can_move_grave(p,card,"deck",p)): return {}
	var options := PrintDuel.placement_options(s,p,c,s.hand[p])
	for title: String in options:
		options[title] = preload("res://core/StoneRules.gd").Command.new(Callable(),_dragon.bind(s,p,c,army,options[title])).as_callable()
	return options

static func _army(c: CardData) -> bool:
	return c.card_type == SPIRIT and c.army_limit > 0

static func _dragon(s: GameState,p: int,c: CardData,army: Array,place: Callable) -> Dictionary:
	if c not in s.hand[p] or not R.count(s,p,WATER,2,5) or s.graveyard[p].filter(_army) != army: return {}
	if army.any(func(card: CardData) -> bool: return not s.can_move_grave(p,card,"deck",p)): return {}
	var moved := 0
	for card: CardData in army:
		if _from_grave(s,p,card): moved += 1
	if moved != army.size(): return {}
	return PrintDuel.resolve(place)

static func _sage(c: CardData) -> bool:
	return "大圣" in c.card_name

static func _recover_options(s: GameState,p: int,source: CardData) -> Dictionary:
	var out := {}
	for i in s.graveyard[p].size():
		var card: CardData = s.graveyard[p][i]
		if _sage(card) and s.can_move_grave(p,card,"hand",p):
			out["舍弃自身 · 墓地%d · %s回手" % [i+1,card.card_name]] = R.instant(_recover.bind(s,p,source,card,-1))
	for i in s.stones[p].size():
		var card: CardData = s.stones[p][i]
		if not _sage(card) or not _stone_ready(s,p,i): continue
		out["舍弃自身 · 法力区%d · %s回手" % [i+1,card.card_name]] = R.instant(_recover.bind(s,p,source,card,s.stone_id(p,i)))
	return out

static func _stone_ready(s: GameState,p: int,index: int) -> bool:
	var serial := s.stone_id(p,index)
	return s.can_target_stone(p,serial,p) and preload("res://core/M23Field.gd").stone_can_move(s,p,p,serial)

static func _recover(s: GameState,p: int,source: CardData,card: CardData,serial: int) -> void:
	if source not in s.hand[p]: return
	if serial >= 0:
		var i := s.stone_index(p,serial)
		if i < 0 or s.stones[p][i] != card or not _stone_ready(s,p,i): return
		if s.discard_card(p,source): s.move_stone_out(p,i,"hand")
	elif card in s.graveyard[p] and s.can_move_grave(p,card,"hand",p) and s.discard_card(p,source):
		A.recover(s,p,card)

static func activation(s: GameState,u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	var c := u.card_data
	var out := {}
	var uses := 1
	match c.id:
		"P2-05":
			if s.hand[p].any(_sage_spirit):
				out["展示大圣 · 此卡 +0/+6"] = _sage_choices.bind(s,u)
		"P2-13":
			uses = 2
			if s.mana_count(p,WATER) < 2: return {}
			for item: Dictionary in Magic.entries(s,p,true,c):
				if not A.magic_valid(s,p,c,p,item): continue
				for target: UnitInstance in R.Members.all_units(s.boards[1-p]):
					if not A.affects(s,p,c,target): continue
					out["破坏%s · 对%s造成火焰伤害" % [Magic.target_label(p,p,item),A.place_label(p,target,s)]] = _fox.bind(s,p,c,u,item,target)
		"P2-25":
			out = _hydra_choices(s,u,-1)
		"P2-51":
			uses = 6
			if s.mana_count(p) < 3: return {}
			if not _nezha_choices(s,p,c,u).is_empty():
				out["将专用魔法结界于此卡 · 抽一张"] = _nezha_choices.bind(s,p,c,u)
	return Act.wrap(s,p,"journey:%d" % u.get_instance_id(),out,uses,A.active.bind(s,u),Callable(),u)

static func _sage_choices(s: GameState,u: UnitInstance) -> Dictionary:
	return A.once(A.pick(s,s.hand[u.owner_id],"展示",_show_sage.bind(s,u),_sage_spirit))

static func _sage_spirit(card: CardData) -> bool:
	return card.card_type == SPIRIT and _sage(card)

static func _show_sage(card: CardData,_index: int,s: GameState,u: UnitInstance) -> void:
	s.card_revealed.emit(u.owner_id,card)
	A.revealed(s,u.owner_id,card)
	if A.active(s,u): A.boost(u,0,6)

static func _from_grave(s: GameState,p: int,card: CardData) -> bool:
	if card not in s.graveyard[p] or not s.can_move_grave(p,card,"deck",p): return false
	card = s.take_grave_entry({"owner":p,"index":s.graveyard[p].find(card),"card":card})
	if card.is_extra_deck:
		s.removed[p].append(card)
		s.queue_banish_trigger(p,card,"graveyard")
		return false
	s.deck[p].append(card)
	return true

static func _hydra_choices(s: GameState,u: UnitInstance,first: int) -> Dictionary:
	var p := u.owner_id
	var out := {}
	var pool: Array[int] = []
	for i in s.graveyard[p].size():
		var card: CardData = s.graveyard[p][i]
		if i != first and A.spirit(card,"水族") and s.can_move_grave(p,card,"deck",p): pool.append(i)
	if pool.size() < (1 if first >= 0 else 2): return {}
	for i: int in pool:
		var card: CardData = s.graveyard[p][i]
		var action := _hydra_declare(s,u,[first,i]) if first >= 0 else EffectChain.preselect(_hydra_choices.bind(s,u,i))
		out["墓地水族置底%d · %s" % [i+1,card.card_name]] = action
	return out

static func _hydra_declare(s: GameState,u: UnitInstance,indices: Array) -> Callable:
	var p := u.owner_id
	var targets: Array[GraveChoice] = []
	for index: int in indices:
		var target := GraveChoice.new()
		target.owner = p
		target.index = index
		target.card = s.graveyard[p][index]
		targets.append(target)
	var declaration := Act.Declaration.new()
	declaration.validate = func() -> bool:
		return targets.all(func(target: GraveChoice) -> bool: return target.present(s) and s.can_move_grave(p,target.card,"deck",p))
	declaration.prepare = func() -> void:
		for target: GraveChoice in targets: target.declare(s)
	declaration.action = _hydra_finish.bind(s,p,u,targets)
	return declaration.perform.bind(declaration)

static func _hydra_finish(s: GameState,p: int,u: UnitInstance,targets: Array[GraveChoice]) -> void:
	var placed := 0
	for target: GraveChoice in targets:
		var card := target.reference if target.reference else target.card
		if _from_grave(s,p,card): placed += 1
	u = u.current_target()
	if placed == 2 and A.face_up(s,u) and u.owner_id == p: u.temporary_opponent_immunity = true
	s.refresh_print_effects()

static func _nezha_choices(s: GameState,p: int,c: CardData,u: UnitInstance) -> Dictionary:
	var out := {}
	for zone: Array in [s.hand[p],s.graveyard[p]]:
		for i in zone.size():
			var card: CardData = zone[i]
			if not _nezha_card(s,p,c,u,zone,card): continue
			var label := "手牌" if is_same(zone,s.hand[p]) else "墓地"
			out["结界 · %s%d · %s" % [label,i+1,card.card_name]] = _nezha.bind(s,p,c,u,zone,card,i)
	return A.once(out)

static func _nezha_card(s: GameState,p: int,c: CardData,u: UnitInstance,zone: Array,card: CardData) -> bool:
	return Magic.is_spell(card) and card.subtypes.any(func(tag: String) -> bool: return "哪吒" in tag and "专用" in tag) \
		and u.owner_id == p and A.active(s,u) and u.allows_enchant(p,card) and Enchants.available(s,p,card) and "西游" in u.card_data.subtypes \
		and (not is_same(zone,s.graveyard[p]) or s.can_move_grave(p,card,"field",p))

static func _nezha(s: GameState,p: int,c: CardData,u: UnitInstance,zone: Array,card: CardData,i: int) -> void:
	if i >= zone.size() or zone[i] != card or not _nezha_card(s,p,c,u,zone,card): return
	zone.remove_at(i)
	Enchants.attach(s,p,card,u)
	s.draw_card(p)

static func _fox(s: GameState,p: int,c: CardData,u: UnitInstance,item: Dictionary,target: UnitInstance) -> void:
	target = target.current_target()
	if target.owner_id == p or not A.affects(s,p,c,target): return
	Magic.destroy_target(s,p,item,p,c,true,_fox_hit.bind(s,p,c,u,target))

static func _fox_hit(s: GameState,p: int,c: CardData,u: UnitInstance,target: UnitInstance) -> void:
	target = target.current_target()
	if target.owner_id == p or not A.affects(s,p,c,target): return
	var hit := Damage.hit(s,target,2,u,false,true)
	Damage.apply_hit(s,target,hit,u,false,p,_fox_result.bind(s,p,u,target,hit))

static func _fox_result(destroyed: bool,s: GameState,p: int,u: UnitInstance,target: UnitInstance,hit: Damage.Hit) -> void:
	if hit.target == target and hit.applied > 0: s.exile_on_leave[target] = true
	if destroyed: R.Members.leave(s,target,s.graveyard[target.owner_id],u,true,false,p)
