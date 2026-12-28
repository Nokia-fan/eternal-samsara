extends RefCounted

## 暴烈怒涛号、真·海煞号。303.2–5，802.6。公开对象先选齐，手牌结算时再挑。
const A := preload("res://core/M23Actions.gd")
const R := preload("res://core/M23Effects.gd")

static func choices(s: GameState,host: UnitInstance,single: bool) -> Dictionary:
	var p := host.owner_id
	var options := {}
	var pool: Array[Dictionary] = []
	if single:
		if not _hand(s,p,host).is_empty():
			options["从手牌结界一名人类兼机械"] = _hand.bind(s,p,host)
	else:
		for u: UnitInstance in s.boards[p].face_up_units():
			if not _field_legal(s,host,u): continue
			pool.append({"unit":u,"label":A.place_label(p,u,s)})
	var copies := {}
	for i in s.graveyard[p].size():
		var c: CardData = s.graveyard[p][i]
		if not _matches(c,single) or not A.Groups.can_attach(s,host,c) or not s.can_move_grave(p,c,"field",p): continue
		copies[c] = int(copies.get(c,0))+1
		pool.append({"card":c,"copy":copies[c],"label":"墓地%d · %s"%[i+1,c.card_name]})
	options.merge(_select(s,p,host,single,pool,[]))
	return options

static func _matches(c: CardData,single: bool) -> bool:
	if single: return A.spirit(c,"人类") and "机械" in c.subtypes
	return A.spirit(c,"黑潮")

static func _field_legal(s: GameState,host: UnitInstance,u: UnitInstance) -> bool:
	if not u or host.owner_id != u.owner_id or not _matches(u.card_data,false): return false
	return A.affects(s,host.owner_id,host.card_data,u) and A.Groups.can_attach(s,host,u.card_data,u)

static func _hand(s: GameState,p: int,source: UnitInstance) -> Dictionary:
	var host := source.current_target()
	if host.owner_id != p: return {}
	var options := {}
	for i in s.hand[p].size():
		var c: CardData = s.hand[p][i]
		if _matches(c,true) and A.Groups.can_attach(s,host,c):
			options["结界 · 手牌%d %s"%[i+1,c.card_name]] = _attach_hand.bind(s,p,source,i,c)
	return A.once(options)

static func _attach_hand(s: GameState,p: int,source: UnitInstance,i: int,c: CardData) -> void:
	var host := source.current_target()
	if host.owner_id != p or i >= s.hand[p].size() or s.hand[p][i] != c: return
	if A.Groups.attach(s,host,c):
		s.hand[p].remove_at(i)
		PrintDuel.queue_placement_entry(s,A.Groups.passenger(host,host.mounted_spirits.size()-1))

static func _select(s: GameState,p: int,host: UnitInstance,single: bool,pool: Array[Dictionary],picked: Array) -> Dictionary:
	var options := {}
	if not picked.is_empty():
		options["结束选择 · 结界%d张黑潮"%picked.size()] = _resolve.bind(s,p,host,picked)
	for item: Dictionary in pool:
		if item in picked: continue
		var label := "结界 · "+str(item.label)
		var next := picked+[item]
		if single or next.size() == pool.size():
			options[label] = _resolve.bind(s,p,host,next)
		else:
			options[label] = EffectChain.preselect(_select.bind(s,p,host,false,pool,next))
	return options

static func _resolve(s: GameState,p: int,source: UnitInstance,picked: Array) -> void:
	var host := source.current_target()
	if host.owner_id != p or not A.face_up(s,host): return
	# 先确认各同印实体仍在墓地，再逐张扣除，避免先结界的一张使另一张的序号失效。
	var valid := picked.filter(func(item: Dictionary) -> bool:
		return item.has("unit") or s.graveyard[p].count(item.card) >= item.copy)
	for item: Dictionary in valid:
		if item.has("unit"):
			var u: UnitInstance = item.unit.current_target()
			if _field_legal(s,host,u): A.Groups.attach(s,host,u.card_data,u)
		else:
			var c: CardData = item.card
			if c not in s.graveyard[p] or not s.can_move_grave(p,c,"field",p): continue
			if A.Groups.attach(s,host,c):
				s.graveyard[p].erase(c)
				var rider := A.Groups.passenger(host,host.mounted_spirits.size()-1)
				PrintDuel.queue_placement_entry(s,rider,R.grave_muted(s))
