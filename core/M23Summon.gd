extends RefCounted
## 303.2–5、826。涉及公开区域的多目标魔法在入链前列出所有目标。
## 选择牌和位置后再提交使用，结算时重新验证敌方目标、来源区与可放置性。
const R := preload("res://core/M23Effects.gd")
const A := preload("res://core/M23Actions.gd")
const S := preload("res://core/M23Spells.gd")
const IDS := ["M2-73","M2-82","M2-105","M2-109","M2-111","M3-88","M3-106"]

static func choices(s: GameState,p: int,c: CardData) -> Dictionary:
	match R.sid(c):
		"M2-73": return _single(s,p,c,s.graveyard[p],"紫炎")
		"M2-82": return _vortex(s,p,c)
		"M2-105": return _single(s,p,c,s.removed[p],"幽冥")
		"M2-109": return _single(s,p,c,s.graveyard[1-p],"")
		"M2-111":
			# 601.6–7 先核实至少一种可放置场面。303.4.b 到结算时才让玩家从手牌选。
			if not _wind(s,p).is_empty():
				return {"从手牌放置战士或豪杰，然后抽一张牌":S._cast.bind(s,p,c,_wind.bind(s,p))}
		"M3-88": return _promise(s,p,c)
		"M3-106": return _curse(s,p,c)
	return {}

static func _single(s: GameState,p: int,c: CardData,pile: Array,tag: String) -> Dictionary:
	var options := {}
	for target: CardData in pile:
		if A.spirit(target,tag): options.merge(PrintDuel.placement_options(s,p,target,pile))
	return S.cast_options(s,p,c,options)

static func _wind(s: GameState,p: int) -> Dictionary:
	var fighter := func(card: CardData) -> bool:
		return A.spirit(card) and card.defense_power <= 4 and ("战士" in card.subtypes or "豪杰" in card.subtypes)
	return A.place_from(s,p,[s.hand[p]],fighter,A.draw.bind(s,p))

static func _vortex(s: GameState,p: int,c: CardData) -> Dictionary:
	var options := {}
	for ship: CardData in s.graveyard[p]:
		if ship.card_type != A.VEHICLE or "黑潮" not in ship.subtypes: continue
		if PrintDuel.placement_options(s,p,ship,s.graveyard[p]).is_empty(): continue
		if _crew(s,p,c,ship).is_empty(): continue
		options["从墓地放置 · "+ship.card_name] = EffectChain.preselect(_crew.bind(s,p,c,ship))
	return options

static func _crew(s: GameState,p: int,c: CardData,ship: CardData) -> Dictionary:
	var options := {}
	var host := UnitInstance.new(ship,p,0,A.ATK)
	for passenger: CardData in s.graveyard[p]:
		if not A.spirit(passenger,"黑潮") or not A.Groups.matches(host,passenger): continue
		if not s.can_move_grave(p,passenger,"field",p) or not s.boards[p].allows_unit(passenger): continue
		options["结界 · "+passenger.card_name] = EffectChain.preselect(_seats.bind(s,p,c,ship,passenger))
	return options

static func _seats(s: GameState,p: int,c: CardData,ship: CardData,passenger: CardData) -> Dictionary:
	var options := {}
	for zone: Enums.ZoneType in [Enums.ZoneType.DEFENSE_ZONE,Enums.ZoneType.ATTACK_ZONE]:
		for slot in 3:
			if not s.boards[p].is_slot_empty(zone,slot): continue
			var label := PrintDuel.placement_label(ship,zone,slot)
			var board := _board.bind(s,p,ship,passenger,zone,slot)
			options[label] = PrintDuel._place_by_effect.bind(s,p,ship,s.graveyard[p],zone,slot,false,board)
	return S.cast_options(s,p,c,options)

static func _board(s: GameState,p: int,ship: CardData,rider: CardData,zone: Enums.ZoneType,i: int) -> void:
	var b := s.boards[p]
	var host: UnitInstance = b.attack_slots[i] if zone == A.ATK else b.defense_slots[i]
	if not host or host.card_data != ship or rider not in s.graveyard[p]: return
	if s.can_move_grave(p,rider,"field",p) and A.Groups.attach(s,host,rider):
		s.graveyard[p].erase(rider)
		PrintDuel.queue_placement_entry(s,A.Groups.passenger(host,host.mounted_spirits.size()-1),R.grave_muted(s))

## 207.2。具『A』专用的一方和含 A 名称的一方都可作为先选对象。
static func _paired(left: CardData,right: CardData) -> bool:
	return (not left.dedicated_target_name.is_empty() and left.dedicated_target_name in right.card_name) or (
			not right.dedicated_target_name.is_empty() and right.dedicated_target_name in left.card_name)

static func _promise(s: GameState,p: int,c: CardData) -> Dictionary:
	var options := {}
	if not s.can_exile_grave(p,p): return {}
	for first: CardData in s.graveyard[p]:
		if not A.spirit(first) or not s.can_move_grave(p,first,"removed",p): continue
		if _partners(s,p,c,first).is_empty(): continue
		options["移出我方墓地 · "+first.card_name] = EffectChain.preselect(_partners.bind(s,p,c,first))
	return options

static func _partners(s: GameState,p: int,c: CardData,first: CardData) -> Dictionary:
	var options := {}
	for second: CardData in s.graveyard[p]:
		if not A.spirit(second) or not _paired(first,second): continue
		if first == second and s.graveyard[p].count(first) < 2: continue
		var seats := PrintDuel.placement_options(s,p,second,s.graveyard[p])
		for label: String in seats:
			options[label] = _remove_then_place.bind(s,p,first,seats[label])
	return S.cast_options(s,p,c,options)

static func _remove_then_place(s: GameState,p: int,first: CardData,place: Callable) -> Dictionary:
	if not s.can_exile_grave(p,p) or not s.can_move_grave(p,first,"removed",p): return {}
	if not s.move_card_to_removed(p,first,"graveyard"): return {}
	return PrintDuel.resolve(place)

## 合计费用含属性费用。黑灵咒只看战骸战魂本来的无属性费用。
static func neutral(c: CardData) -> int:
	var fixed := c.total_cost
	for amount: int in c.element_cost.values(): fixed -= amount
	return maxi(0,fixed)

static func _curse(s: GameState,p: int,c: CardData) -> Dictionary:
	var options := {}
	var available := false
	for dead: CardData in s.graveyard[p]:
		if A.spirit(dead,"战骸") and s.can_pay_hand(p,c,neutral(dead)) and not PrintDuel.placement_options(s,p,dead,s.graveyard[p]).is_empty():
			available = true
			break
	if not available: return {}
	for u: UnitInstance in A.Members.all_units(s.boards[1-p]):
		if A.affects(s,p,c,u): options["破坏 · "+A.place_label(p,u,s)] = EffectChain.preselect(_bones.bind(s,p,c,u))
	return options

static func _bones(s: GameState,p: int,c: CardData,victim: UnitInstance) -> Dictionary:
	var options := {}
	for dead: CardData in s.graveyard[p]:
		if not A.spirit(dead,"战骸"): continue
		var x := neutral(dead)
		if not s.can_pay_hand(p,c,x): continue
		var seats := PrintDuel.placement_options(s,p,dead,s.graveyard[p])
		for label: String in seats:
			var action := S._cast.bind(s,p,c,_destroy_then_place.bind(s,p,c,victim,seats[label]))
			options["X=%d · "%x+label] = EffectChain.with_x(x,action)
	return options

static func _destroy_then_place(s: GameState,p: int,c: CardData,victim: UnitInstance,place: Callable) -> Dictionary:
	var u := victim.current_target()
	if u.owner_id != 1-p or not A.affects(s,p,c,u) or not A.destroy(u,s): return {}
	return PrintDuel.resolve(place)
