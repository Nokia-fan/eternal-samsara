extends RefCounted

## 400.2、405.2、802.5。写「场上一张卡牌」时，还能选择石、阵型、乘员、武装和结界。
## 所有选择保存物理位置的序号或实例，响应中离开后再出现的同名卡不继承原目标。
const A := preload("res://core/M23Actions.gd")
const Magic := preload("res://core/FieldMagic.gd")
const Formations := preload("res://core/Formations.gd")
const DEF := Enums.ZoneType.DEFENSE_ZONE

static func options(s: GameState,p: int,c: CardData,sides: Array,title: String,action: Callable,
		area: String = "field",limit: int = -1,moving: bool = true) -> Dictionary:
	var result := {}
	for entry: Dictionary in entries(s,p,c,sides,area):
		if _target(s,p,c,entry,area,limit,moving):
			result[title+" · "+entry.label] = _selected.bind(s,p,c,entry,area,limit,moving,action)
	return result

## 只登记实物身份。指定牌上的指示物时保留牌作为位置，不把宿主另列为效果对象。
static func entries(s: GameState,p: int,c: CardData,sides: Array,area: String = "field",
		targetable: bool = true) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for q: int in sides:
		var b := s.boards[q]
		var side := "我方" if p == q else "对方"
		var found: Array[Dictionary] = []
		for u: UnitInstance in A.Members.all_units(b):
			var label := A.place_label(p,u,s)
			found.append({"kind":"unit","unit":u,"card":u.card_data,"label":label})
			for i in u.attached_arms.size():
				var item := u.attached_arms[i]
				found.append({"kind":"arm","unit":u,"arm":item,"card":item.card,
					"label":label+" · 武装%d · %s"%[i+1,item.card.card_name]})
		for item: Dictionary in Magic.entries(s,q,targetable,c,q != p):
			found.append({"kind":"magic","item":item,"unit":item.get("host"),"card":item.card,"label":Magic.target_label(p,q,item)})
		if area == "field":
			if b.formation_slot:
				found.append({"kind":"formation","serial":b.formation_generation,"card":b.formation_slot,
					"label":side+"阵型 · "+b.formation_slot.card_name})
			for i in s.stones[q].size():
				found.append({"kind":"stone","serial":s.stone_id(q,i),"card":s.stones[q][i],
					"label":side+"法力石%d"%(i+1)})
		for entry: Dictionary in found:
			entry.side = q
			result.append(entry)
	return result

## 209.3.b。山奴的保护本回合有效。按卡牌实例、代次或石序号定位，同格新牌不继承。
static func anchor(entry: Dictionary,s: GameState) -> void:
	var side: int = entry.side
	match entry.kind:
		"unit": entry.unit.current_target().temporary_enemy_move_protection = true
		"arm": entry.arm.enemy_move_block_turn = s.current_turn
		"magic":
			if entry.item.zone == "enchant": entry.item.attachment.enemy_move_block_turn = s.current_turn
			else: s.used[Magic.move_key(side,entry.item)] = true
		"formation": s.used["protect_formation:%d:%d"%[side,entry.serial]] = true
		"stone": s.used["protect_stone:%d"%entry.serial] = true

static func formation_can_move(s: GameState,p: int,side: int) -> bool:
	return p == side or not s.used.has("protect_formation:%d:%d"%[side,s.boards[side].formation_generation])

static func stone_can_move(s: GameState,p: int,side: int,serial: int) -> bool:
	return p == side or not s.used.has("protect_stone:%d"%serial)

static func _target(s: GameState,p: int,c: CardData,entry: Dictionary,area: String,limit: int,moving: bool,
		to_deck: bool = true) -> bool:
	var q: int = entry.side
	var host: UnitInstance = entry.get("unit")
	if host: host = host.current_target()
	if area != "field" and (not host or host.owner_id != q): return false
	if area == "defense" and host.current_zone != DEF: return false
	var value: int = host.field_total_cost() if entry.kind == "unit" else entry.card.total_cost
	if limit >= 0 and value > limit: return false
	match entry.kind:
		"unit":
			if host.owner_id != q or not A.affects(s,p,c,host,-1,s.current_effect_kind in ["rule","trigger"]): return false
			if moving and to_deck and preload("res://core/G2Zones.gd").blocks_return(s,host,s.deck[q]): return false
			return not moving or not s.blocks_effect_move(host,p,c)
		"arm":
			if moving and p != q and entry.arm.get("enemy_move_block_turn",-1) == s.current_turn: return false
			if not A.face_up(s,host) or host.owner_id != q: return false
			if preload("res://core/G2Silo.gd").attachment_protected(s,entry.arm): return false
			for item: Dictionary in host.attached_arms:
				if is_same(item,entry.arm): return true
		"magic": return A.magic_valid(s,p,c,q,entry.item) and (not moving or Magic.can_move(s,q,entry.item,p))
		"formation":
			if moving and not formation_can_move(s,p,q): return false
			if preload("res://core/G2Silo.gd").formation_protected(s,q): return false
			return s.boards[q].formation_slot == entry.card and s.boards[q].formation_generation == entry.serial
		"stone": return s.can_target_stone(q,entry.serial,p) and (not moving or stone_can_move(s,p,q,entry.serial))
	return false

static func _selected(s: GameState,p: int,c: CardData,entry: Dictionary,area: String,
		limit: int,moving: bool,action: Callable) -> Variant:
	if s.is_game_over or not _target(s,p,c,entry,area,limit,moving): return {}
	return action.call(entry)

static func bottom(s: GameState,p: int,c: CardData,sides: Array,area: String = "field",limit: int = -1) -> Dictionary:
	return options(s,p,c,sides,"移回卡组底",_bottom.bind(s,p,c),area,limit)

static func _bottom(entry: Dictionary,s: GameState,p: int,c: CardData) -> void:
	var q: int = entry.side
	match entry.kind:
		"unit": A.return_bottom(entry.unit.current_target(),s,p,c)
		"arm": remove_arm(s,entry.unit.current_target(),entry.arm,s.deck[q])
		"magic":
			if Magic._detach(s,q,entry.item):
				if entry.card.is_extra_deck or preload("res://core/GalaxyExtra.gd").was_in_extra(s,q,entry.card):
					s.removed[q].append(entry.card)
					s.queue_banish_trigger(q,entry.card,"magic")
				else:
					s.deck[q].append(entry.card)
		"formation": Formations.move_by_effect(s,q,p)
		"stone":
			s.move_stone_out(q,s.stone_index(q,entry.serial),"deck")
	s.refresh_print_effects()

static func remove_arm(s: GameState,host: UnitInstance,arm: Dictionary,destination: Array) -> bool:
	if not A.face_up(s,host): return false
	for i in host.attached_arms.size():
		if not is_same(host.attached_arms[i],arm): continue
		host.attached_arms.remove_at(i)
		host.current_ap -= int(arm.get("ap",0))
		host.current_dp -= int(arm.get("dp",0))
		host.max_dp -= int(arm.get("dp",0))
		var owner: int = arm.get("owner_id",host.owner_id)
		for pair: Array in [s.hand,s.graveyard,s.removed,s.deck]:
			if is_same(destination,pair[host.owner_id]): destination = pair[owner]
		destination.append(arm.card)
		s.refresh_print_effects()
		if host.is_destroyed(): A.destroy(host,s)
		return true
	return false
