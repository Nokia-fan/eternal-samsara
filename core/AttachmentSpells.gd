extends RefCounted
## 特征或正文提到结界，但魔法自身在结算后送墓。
const Frost := ["S8-45","S9-46","S7-58"]
const Return := ["S9-90","P1-94","QX-90"]
const IDS := Frost + Return + ["AS-80","WD-92","MR-74","SP-82"]
const Magic := preload("res://core/FieldMagic.gd")
const A := preload("res://core/M23Actions.gd")
const Groups := preload("res://core/VehicleGroups.gd")

static func choices(s: GameState,p: int,c: CardData,preferred: UnitInstance) -> Dictionary:
	if not PrintDuel.Spells.legal(s,p,c): return {}
	var out := {}
	if c.id == "WD-92":
		out["舍弃卡组顶两张，抽一张"] = _draw.bind(s,p)
	elif c.id == "AS-80":
		for arm: CardData in s.hand[p]:
			if not arm.has_soul_arm or arm.card_type != Enums.CardType.BATTLE_SPIRIT: continue
			for host: UnitInstance in s.boards[p].face_up_units():
				if preferred and host != preferred: continue
				if _can_arm(s,p,arm,host):
					out[arm.card_name+" → "+Magic._position(host)+host.card_data.card_name] = _equip.bind(s,p,arm,host)
	elif c.id == "SP-82":
		for ship: CardData in s.hand[p]:
			if ship.card_type != Enums.CardType.VEHICLE or ship.total_cost > 6 or ship.primary_element != Enums.Element.WATER or "机械" not in ship.subtypes: continue
			if PrintDuel.placement_options(s,p,ship,s.hand[p]).is_empty(): continue
			for rider: CardData in s.hand[p]:
				if not Groups.matches(UnitInstance.new(ship,p,0,A.ATK),rider) or not s.boards[p].allows_unit(rider): continue
				for z: Enums.ZoneType in [A.ATK,Enums.ZoneType.DEFENSE_ZONE]:
					for i in 3:
						if s.boards[p].is_slot_empty(z,i):
							out[PrintDuel.placement_label(ship,z,i)+" · "+rider.card_name] = _jump.bind(s,p,ship,rider,z,i)
	else:
		if c.id in Frost and not preferred: out["对方玩家 · 冰霜伤害2"] = A.hit.bind(s,1-p,2)
		for side: int in [p,1-p]:
			for u: UnitInstance in s.boards[side].face_up_units(true):
				if preferred and preferred != u: continue
				if u.card_data.card_type != Enums.CardType.BATTLE_SPIRIT: continue
				var label := ("我方" if side == p else "对方")+Magic._position(u)+" "+u.card_data.card_name
				if c.id == "MR-74":
					if side != p or "豪杰" not in u.card_data.subtypes: continue
					for pair: Dictionary in _bindings(s,u,p,c):
						out[label+" · 破坏"+pair.item.label+str(pair.side)] = _tigers.bind(s,p,c,u,pair)
				elif s.boards[side].accepts_effect(u,p,c):
					out[label] = _resolve.bind(s,p,c,u)
	return PrintDuel.M23Spells.cast_options(s,p,c,out)

static func _draw(s: GameState,p: int) -> void:
	for i in mini(2,s.deck[p].size()):
		s.graveyard[p].append(s.deck[p].pop_front())
	s.draw_card(p)

static func _jump(s: GameState,p: int,ship: CardData,rider: CardData,z: Enums.ZoneType,i: int) -> Dictionary:
	if rider not in s.hand[p] or not s.boards[p].allows_unit(rider): return {}
	return PrintDuel._place_by_effect(s,p,ship,s.hand[p],z,i,false,_board.bind(s,p,ship,rider,z,i))

static func _board(s: GameState,p: int,ship: CardData,rider: CardData,z: Enums.ZoneType,i: int) -> void:
	var host: UnitInstance = s.boards[p].attack_slots[i] if z == A.ATK else s.boards[p].defense_slots[i]
	if not host or host.card_data != ship or rider not in s.hand[p] or not Groups.attach(s,host,rider): return
	s.hand[p].erase(rider)
	PrintDuel.queue_placement_entry(s,Groups.passenger(host,host.mounted_spirits.size()-1))
	for n in 3: s.draw_card(p)

static func _bindings(s: GameState,u: UnitInstance,p: int,c: CardData) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for side in 2:
		for item: Dictionary in Magic.entries(s,side,true,c,p != side):
			var host: UnitInstance = item.host if item.zone == "enchant" else s.boards[side].shield_targets.get(item.index)
			if host == u: out.append({"side":side,"item":item})
	return out

static func _resolve(s: GameState,p: int,c: CardData,original: UnitInstance) -> void:
	var u := original.current_target()
	if u not in s.boards[u.owner_id].face_up_units(true) or not s.boards[u.owner_id].accepts_effect(u,p,c): return
	if c.id in Frost:
		A.hit(s,u,2)
		return
	for pair: Dictionary in _bindings(s,u,p,c):
		if Magic.can_move(s,pair.side,pair.item,p) and Magic._detach(s,pair.side,pair.item):
			s.deck[pair.side].append(pair.item.card)
	if not u.blocks_effect_move(): A.Members.leave(s,u,s.hand[u.owner_id])

static func _tigers(s: GameState,p: int,c: CardData,u: UnitInstance,pair: Dictionary) -> void:
	if pair not in _bindings(s,u,p,c): return
	if not Magic.destroy_target(s,pair.side,pair.item,p,c): return
	A.boost(u,5,5)
	u.temporary_piercing = true
	u.temporary_defense = true
	u.set_meta("five_tigers_turn",s.current_turn)

static func _can_arm(s: GameState,p: int,arm: CardData,host: UnitInstance) -> bool:
	if s.used.has("soul_arm_%d" % p) or arm not in s.hand[p] or not s.can_pay_hand(p,arm): return false
	if not arm.dedicated_target_name.is_empty() and not PrintDuel.Arms.dedicated(host,arm): return false
	return PrintDuel.Arms.can_equip(s,p,host,arm)

static func _equip(s: GameState,p: int,arm: CardData,original: UnitInstance) -> void:
	var host := original.current_target()
	if not _can_arm(s,p,arm,host): return
	s.hand[p].erase(arm)
	s.used["soul_arm_%d" % p] = true
	PrintDuel.attach_arm(host,arm,p,null,s)
