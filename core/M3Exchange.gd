extends RefCounted

## 206.1.d、303.4、804。指定的法力石依据原序号追踪。结算前不公布手牌。
const A := preload("res://core/M23Actions.gd")
const U := preload("res://core/M23Units.gd")
const R := preload("res://core/M23Effects.gd")
const Rule := preload("res://core/StoneRules.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE

static func abilities(s: GameState,u: UnitInstance,key: String) -> Dictionary:
	var p := u.owner_id
	if key == "M3-55":
		var fits := func(t: UnitInstance) -> bool:
			return "虫人" in t.card_data.subtypes and A.movable(s,p,u.card_data,t) and not _bugs(t,s,p,u.card_data).is_empty()
		var targets := A.units(s,p,u.card_data,[p],"与手牌虫人替换",_bugs.bind(s,p,u.card_data),fits)
		return U.activate(s,u,"scorpion",targets)
	var options := {}
	for i in s.stones[p].size():
		var serial := s.stone_id(p,i)
		if not s.can_target_stone(p,serial,p): continue
		var stone: CardData = s.stones[p][i]
		var label := "法力石%d %s"%[i+1,stone.card_name]
		if key == "M3-12":
			if not _hand_swap(s,p,serial).is_empty():
				options["替换手牌与"+label] = _hand_swap.bind(s,p,serial)
			continue
		var trait_name := "燧族" if key == "M3-13" else "反抗军"
		if trait_name not in stone.subtypes or not s.boards[p].allows_unit(stone): continue
		for zone: Enums.ZoneType in [ATK,DEF]:
			for slot in 3:
				if not s.boards[p].is_slot_empty(zone,slot): continue
				var destination := "攻击" if zone == ATK else "防守"
				options["%s · %s → %s区%d"%[trait_name,label,destination,slot+1]] = _move.bind(s,p,serial,trait_name,zone,slot)
	return U.activate(s,u,"stones",options)

static func _move(s: GameState,p: int,serial: int,trait_name: String,zone: Enums.ZoneType,slot: int) -> void:
	var i := s.stone_index(p,serial)
	if i < 0 or not s.can_target_stone(p,serial,p) or trait_name not in s.stones[p][i].subtypes: return
	s.stone_to_unit(p,serial,zone,slot)

static func _hand_swap(s: GameState,p: int,serial: int) -> Dictionary:
	var i := s.stone_index(p,serial)
	if i < 0 or not s.can_target_stone(p,serial,p): return {}
	var options := {}
	for j in s.hand[p].size():
		var card: CardData = s.hand[p][j]
		if card.card_name != s.stones[p][i].card_name:
			options["替换 · 手牌%d %s"%[j+1,card.card_name]] = s.replace_stone.bind(p,serial,card,"hand",j,p)
	return A.once(options)

static func hand(s: GameState,p: int,c: CardData) -> Dictionary:
	if not R.meets(s,p,{Enums.Element.WATER:2}) or c not in s.hand[p]: return {}
	var options := {}
	for i in s.stones[p].size():
		var stone: CardData = s.stones[p][i]
		var serial := s.stone_id(p,i)
		if stone.card_type != A.VEHICLE or not s.can_target_stone(p,serial,p): continue
		var label := "手牌规则 · 与法力石%d %s替换"%[i+1,stone.card_name]
		options[label] = Rule.Command.new(_take_ship.bind(s,p,c,serial)).as_callable()
	return options

static func _take_ship(s: GameState,p: int,c: CardData,serial: int) -> Dictionary:
	if not s.has_priority(p) or c not in s.hand[p] or not R.meets(s,p,{Enums.Element.WATER:2}): return {}
	var i := s.stone_index(p,serial)
	if i < 0 or s.stones[p][i].card_type != A.VEHICLE or not s.can_target_stone(p,serial,p): return {}
	if s.replace_stone(p,serial,c,"hand",s.hand[p].find(c),p): s.rule_action_resolved(p)
	return {}

static func _legal(s: GameState,p: int,c: CardData,target: UnitInstance,incoming: CardData) -> bool:
	if target.owner_id != p or not A.affects(s,p,c,target) or not A.movable(s,p,c,target): return false
	if not A.spirit(target.card_data,"虫人") or not A.spirit(incoming,"虫人"): return false
	if incoming.card_name == target.card_data.card_name or not s.boards[p].allows_unit(incoming): return false
	if target in s.boards[p].face_up_units(): return true
	for host: UnitInstance in s.boards[p].face_up_units():
		for i in host.mounted_spirits.size():
			if A.Groups.passenger(host,i) == target: return A.Groups.matches(host,incoming,true)
	return false

static func _bugs(target: UnitInstance,s: GameState,p: int,c: CardData) -> Dictionary:
	var options := {}
	for i in s.hand[p].size():
		var card: CardData = s.hand[p][i]
		if _legal(s,p,c,target,card):
			options["替换 · 手牌%d %s"%[i+1,card.card_name]] = _replace.bind(s,p,c,target,card)
	return A.once(options)

static func _replace(s: GameState,p: int,c: CardData,old: UnitInstance,incoming: CardData) -> Dictionary:
	if incoming not in s.hand[p] or not _legal(s,p,c,old,incoming): return {}
	return preload("res://core/PrintShift.gd").replace_unit(s,p,incoming,old,"hand",false)
