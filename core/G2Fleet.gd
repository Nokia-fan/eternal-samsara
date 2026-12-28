extends RefCounted

## G2-50、53、55–57。船的效果与通常搭载分离，实际乘员仍由 VehicleGroups 保管。
const Groups := preload("res://core/VehicleGroups.gd")
const Units := preload("res://core/M1Units.gd")
const Costs := preload("res://core/M23Effects.gd")
const Targets := preload("res://core/G2Targets.gd")
const VEHICLE := Enums.CardType.VEHICLE
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const WATER := Enums.Element.WATER
const ARKS := ["G2-50","M1-148"]

static func abilities(s: GameState, u: UnitInstance) -> Dictionary:
	if u.card_data.id not in ARKS: return {}
	return Units.activation(s,u,"ark",{"无限冒险号 · 移出此卡，回合结束时返回":_voyage.bind(s,u)})

## 305.6。延期放置跟随这一张实体，不可换成移出游戏区里另一张同号船。
static func _voyage(s: GameState, u: UnitInstance) -> void:
	u = u.current_target()
	if not Targets.present(s,u): return
	var p := u.owner_id
	var owner := u.true_owner()
	if not s.leave_field(u,s.removed[p]): return
	var index := s.removed[owner].rfind(u.card_data)
	if index < 0: return
	var ticket := u.card_data.duplicate() as CardData
	s.removed[owner][index] = ticket
	if not s.used.has("g2_voyages"): s.used["g2_voyages"] = []
	s.used["g2_voyages"].append({"p":p,"owner":owner,"ticket":ticket})

static func end_turn(s: GameState) -> void:
	for voyage: Dictionary in s.used.get("g2_voyages",[]):
		if voyage.ticket in s.removed[voyage.owner]:
			s.queue_card_event(voyage.p,voyage.ticket,_land,voyage)
	s.used.erase("g2_voyages")

static func _land(s: GameState, event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	var before := s.boards[p].face_up_units()
	return PrintDuel.placement_options(s,p,event.card,s.removed[event.owner],false,_landed.bind(s,event,before))

static func _landed(s: GameState, event: Dictionary, before: Array) -> Dictionary:
	for host: UnitInstance in s.boards[event.owner_id].face_up_units():
		if host not in before and host.card_data == event.card:
			host.original_owner_id = event.owner if event.owner != event.owner_id else -1
			return _passengers(s,host)
	return {}

static func _passengers(s: GameState, host: UnitInstance) -> Dictionary:
	var out := {}
	var p := host.owner_id
	for q: int in [p,1-p]:
		for index in s.removed[q].size():
			var c: CardData = s.removed[q][index]
			if not Groups.can_attach(s,host,c): continue
			var title := "无限冒险号 · 结界%s移出区%d · %s" % ["己方" if p == q else "对方",index+1,c.card_name]
			out[title] = _board.bind(s,host,q,c,index)
	if not out.is_empty() and not host.mounted_spirits.is_empty(): out["完成 · 不再结界战魂"] = Targets.no
	return out

static func _board(s: GameState, host: UnitInstance, q: int, c: CardData, index: int) -> Dictionary:
	if index >= s.removed[q].size() or s.removed[q][index] != c: return {}
	if not Groups.attach(s,host,c,null,q): return {}
	s.removed[q].remove_at(index)
	PrintDuel.queue_placement_entry(s,Groups.passenger(host,host.mounted_spirits.size()-1))
	return _passengers(s,host)

## 53 的费用看原星舰卡，费用减免不扩大入选范围。可放置和可结界缺一不可。
static func on_entry(s: GameState, u: UnitInstance) -> void:
	if u.face_down or not u.card_data or u.field_total_cost() < 5: return
	var p := 1-u.owner_id
	if not Costs.meets(s,p,{WATER:2}): return
	for sailor: CardData in s.hand[p]:
		if sailor.id == "G2-53" and s.boards[p].allows_unit(sailor):
			if not _starships(s,p,sailor).is_empty():
				s.queue_card_event(p,sailor,_kid,{"effect_kind":"rule"})
			return

static func _starships(s: GameState, p: int, sailor: CardData) -> Dictionary:
	var out := {}
	if sailor not in s.hand[p] or not s.boards[p].allows_unit(sailor): return out
	if not Costs.meets(s,p,{WATER:2}): return out
	var before := s.boards[p].face_up_units()
	for c: CardData in s.hand[p]:
		if c.card_type != VEHICLE or c.total_cost > 6 or "星舰" not in c.subtypes: continue
		if not Groups.matches(UnitInstance.new(c,p),sailor): continue
		var after := _kid_aboard.bind(s,p,c,sailor,before)
		out.merge(PrintDuel.placement_options(s,p,c,s.hand[p],false,after))
	return out

static func _kid(s: GameState, event: Dictionary) -> Dictionary:
	var out := _starships(s,event.owner_id,event.card)
	if not out.is_empty(): out["不发动 · 钢铁暴风"] = Targets.no
	return out

static func _kid_aboard(s: GameState, p: int, ship: CardData, sailor: CardData, before: Array) -> void:
	if sailor not in s.hand[p]: return
	for host: UnitInstance in s.boards[p].face_up_units():
		if host in before or host.card_data != ship: continue
		if not Groups.attach(s,host,sailor): return
		s.hand[p].erase(sailor)
		PrintDuel.queue_placement_entry(s,Groups.passenger(host,host.mounted_spirits.size()-1))
		s.draw_batch(p,2)
		return

## 55 的自动保护按本次选择时所在战区与组群复核。免疫涵盖双方卡牌。
static func water_only(u: UnitInstance) -> bool:
	if u.current_zone != Enums.ZoneType.ATTACK_ZONE: return false
	if u.has_skill("G2-55"): return true
	var s := u.duel_state()
	if not s or u.slot_index < 0 or u.slot_index > 2: return false
	var host: UnitInstance = s.boards[u.owner_id].attack_slots[u.slot_index]
	return host != null and host.has_skill("G2-55") and u in host.mounted_units.values()

static func attached(s: GameState, host: UnitInstance) -> void:
	if host.has_skill("G2-56"): s.queue_card_event(host.owner_id,host.card_data,_fire,{"host":host})

static func _fire(s: GameState, event: Dictionary) -> Dictionary:
	var out := {}
	var p: int = event.owner_id
	for u: UnitInstance in Targets.units(s,p,event.card,1-p,-1):
		if s.boards[u.owner_id].prevents_special_damage(u): continue
		out["永动探索号 · 5点物理伤害 · "+Targets.label(s,p,u)] = _shoot.bind(s,event,u)
	if not out.is_empty(): out["不发动 · 永动探索号"] = Targets.no
	return out

static func _shoot(s: GameState, event: Dictionary, u: UnitInstance) -> void:
	if not Targets.present(s,u) or not Units.targetable(s,event.owner_id,event.card,u): return
	if s.boards[u.owner_id].prevents_special_damage(u): return
	var result := DamageResolver.hit(s,u,5,event.host,false,true)
	if DamageResolver.apply_hit(s,u,result,event.host):
		Units.leave(s,u,s.graveyard[u.owner_id],event.host,true)
	if result.amount <= 0 or not result.target is UnitInstance: return
	var receiver: UnitInstance = result.target
	if not Targets.present(s,receiver) or not Units.targetable(s,event.owner_id,event.card,receiver): return
	receiver.lose_traits_for_turn()
	for board: BoardState in s.boards:
		for host: UnitInstance in board.face_up_units():
			for i: int in host.mounted_units:
				if host.mounted_units[i] == receiver: host.mounted_spirits[i] = receiver.card_data
	Groups.refresh(s)

## 57 只增加机械载具的护盾，自身符合条件。乘员不需与目标船属于同一个组群。
static func shield(board: BoardState, u: UnitInstance) -> int:
	var amount := 0
	if "机械" not in u.card_data.subtypes: return 0
	for host: UnitInstance in board.face_up_units():
		if host.has_skill("G2-57") and u.allows_effect(host.owner_id,host.card_data): amount += 3
	return amount

static func protects_player(s: GameState, p: int) -> bool:
	for host: UnitInstance in s.boards[p].face_up_units():
		if host.has_skill("G2-57") and not host.mounted_spirits.is_empty(): return true
	return false
