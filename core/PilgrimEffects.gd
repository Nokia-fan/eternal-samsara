extends RefCounted

const A := preload("res://core/M23Actions.gd")
const Act := preload("res://core/ActivatedEffect.gd")
const Magic := preload("res://core/FieldMagic.gd")
const Enchants := preload("res://core/M23Enchants.gd")
const GraveChoice := preload("res://core/GraveReferences.gd").GraveChoice
const WATER := Enums.Element.WATER
const EARTH := Enums.Element.EARTH
const PEARL := "P3-X28"
const PIG := "P3-X14"
const ELEPHANT := "P3-X15"
const BROW := "P3-X27"
const GATE := "P3-X34"

static func pearl(s: GameState,p: int,c: CardData) -> Dictionary:
	if not PrintDuel.Spells.legal(s,p,c): return {}
	return {"放置水属性西游战魂 · 抽一张":_cast_pearl.bind(s,p,c)}

static func _cast_pearl(s: GameState,p: int,c: CardData) -> Dictionary:
	if not PrintDuel.Spells.legal(s,p,c): return {}
	s.consume_play_source(p,c)
	var out := {}
	for i in s.hand[p].size():
		var unit: CardData = s.hand[p][i]
		if A.spirit(unit,"西游") and unit.has_element(WATER):
			var placements := PrintDuel.placement_options(s,p,unit,s.hand[p],false,s.draw_batch.bind(p,1),i)
			for label: String in placements:
				out["手牌%d · %s" % [i+1,label]] = placements[label]
	return PrintDuel.Spells.Draw._finish(s,p,c,out)

static func elephant(s: GameState,u: UnitInstance,played: bool) -> Dictionary:
	var p := u.owner_id
	if not played or not s.mana_count(p,EARTH): return {}
	var c := u.card_data
	var out := A.units(s,p,c,[1-p],"破坏",_elephant_destroy.bind(s,p,u),Callable(),Enums.CardType.BATTLE_SPIRIT,true)
	return A.optional(out)

static func _elephant_destroy(target: UnitInstance,s: GameState,p: int,u: UnitInstance) -> void:
	var amount := maxi(0,target.current_dp)
	var after := DamageResolver.from_unit_to_player.bind(s,1-p,amount,u)
	A.Members.leave(s,target,s.graveyard[target.true_owner()],u,true,false,p,false,true,after)

static func unit_options(s: GameState,u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	var c := u.card_data
	var out := {}
	if c.id == PIG:
		if not s.mana_count(p,EARTH): return {}
		for owner: int in [p,1-p]:
			out.merge(_banish_options(s,p,owner,Magic.is_spell,_pig_reward.bind(s,p,u)))
	else:
		for target: UnitInstance in A.Members.all_units(s.boards[1-p]):
			if not A.affects(s,p,c,target) or _brow_choices(s,p,c,target).is_empty(): continue
			out["结界 · "+A.place_label(p,target,s)] = _brow_choices.bind(s,p,c,target)
	return Act.wrap(s,p,"pilgrim:%d" % u.get_instance_id(),out,1,A.active.bind(s,u),Callable(),u)

static func gate(s: GameState,p: int,slot: int,c: CardData) -> Dictionary:
	var serial := s.boards[p].magic_generation[slot]
	var ready := func() -> bool: return s.boards[p].magic_slots[slot] == c and s.boards[p].magic_generation[slot] == serial
	var options := _banish_options(s,p,p,_heaven,_gate_reward.bind(s,p,c))
	return Act.wrap(s,p,"pilgrim_gate:%d:%d:%d" % [p,slot,serial],options,1,ready)

static func _heaven(card: CardData) -> bool:
	return "神" in card.subtypes or "天庭" in card.subtypes

static func _banish_options(s: GameState,p: int,owner: int,filter: Callable,after: Callable) -> Dictionary:
	var out := {}
	if not s.can_exile_grave(owner,p): return out
	for i in s.graveyard[owner].size():
		var card: CardData = s.graveyard[owner][i]
		if not filter.call(card) or not s.can_move_grave(owner,card,"",p): continue
		var target := GraveChoice.new()
		target.owner = owner
		target.index = i
		target.card = card
		var command := Act.Declaration.new()
		command.validate = target.present.bind(s)
		command.prepare = target.declare.bind(s)
		command.action = _banish.bind(s,target,after)
		var side := "我方" if p == owner else "对方"
		out["移出%s墓地%d · %s" % [side,i+1,card.card_name]] = command.perform.bind(command)
	return out

static func _banish(s: GameState,target: GraveChoice,after: Callable) -> Dictionary:
	var card: CardData = target.reference if target.reference else target.card
	var i := s.graveyard[target.owner].find(card) if target.reference else (target.index if target.present(s) else -1)
	if i < 0 or not s.move_card_to_removed(target.owner,card,"graveyard",i): return {}
	return PrintDuel.resolve(after)

static func _pig_reward(s: GameState,p: int,original: UnitInstance) -> void:
	var u := original.current_target()
	if u.owner_id == p and A.face_up(s,u) and u.accepts_counters(): u.adjust_counters(4,4)
	s.draw_card(p)

static func _gate_reward(s: GameState,p: int,c: CardData) -> Dictionary:
	s.draw_card(p)
	if s.is_game_over: return {}
	var out := {}
	for owner: int in [1-p,p]:
		for item: Dictionary in Magic.entries(s,owner,true,c,owner != p):
			if owner == p and (item.zone != "enchant" or item.host.owner_id != p): continue
			if A.magic_valid(s,p,c,owner,item):
				out["破坏 · "+Magic.target_label(p,owner,item)] = Magic.destroy_target.bind(s,owner,item,p,c,true)
	return A.optional(out)

static func _brow_choices(s: GameState,p: int,c: CardData,original: UnitInstance) -> Dictionary:
	var target := original.current_target()
	var out := {}
	if target.owner_id == p or not A.affects(s,p,c,target): return out
	for pool: Array in [s.hand[p],s.graveyard[p]]:
		for i in pool.size():
			var enchant: CardData = pool[i]
			if not _brow_material(s,p,enchant,target,pool): continue
			var zone := "手牌" if is_same(pool,s.hand[p]) else "墓地"
			out["结界 · %s%d · %s" % [zone,i+1,enchant.card_name]] = _brow_attach.bind(s,p,c,target,pool,enchant,i)
	return A.once(out)

static func _brow_material(s: GameState,p: int,enchant: CardData,target: UnitInstance,pool: Array) -> bool:
	if not Magic.is_spell(enchant) or "结界" not in enchant.subtypes or enchant.total_cost > 4: return false
	if not s.mana_zone[p].any(enchant.has_element): return false
	if is_same(pool,s.graveyard[p]) and not s.can_move_grave(p,enchant,"field",p): return false
	if enchant.id == "P2-87": return Enchants.available(s,p,enchant) and target.allows_enchant(p,enchant)
	return Enchants.fits(s,p,enchant,target)

static func _brow_attach(s: GameState,p: int,c: CardData,original: UnitInstance,pool: Array,enchant: CardData,i: int) -> void:
	var target := original.current_target()
	if i >= pool.size() or pool[i] != enchant or target.owner_id == p or not A.affects(s,p,c,target): return
	if not _brow_material(s,p,enchant,target,pool): return
	pool.remove_at(i)
	Enchants.attach(s,p,enchant,target)
	s.draw_card(p)
