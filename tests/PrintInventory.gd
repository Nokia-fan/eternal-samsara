extends RefCounted

## 只在一轮操作和伴随的触发全部完成后比较实卡。卡表共用 CardData，按原主和印号计数。
## 同一实体的多个引用只取一处。法力、指示物及临时效果条目不是实卡。
static func capture(s: GameState) -> Array[Dictionary]:
	var inventory: Array[Dictionary] = [{},{}]
	var visited := {}
	for p in 2:
		var board := s.boards[p]
		for zone: Array in [s.deck[p],s.hand[p],s.graveyard[p],s.removed[p],s.extra_deck[p],
				s.destiny_sea[p],board.magic_slots]:
			for c: CardData in zone:
				_add(inventory,p,c)
		for i in s.stones[p].size():
			_add(inventory,s.stone_owner(p,i),s.stones[p][i])
		_add(inventory,p,board.formation_slot)
		# 遍历全部站位，不能过滤盖牌，也不重复算附着关系的目标索引。
		for u: UnitInstance in board.attack_slots+board.defense_slots:
			if not u: continue
			assert(not u.is_destroyed(),"击破未离场 "+u.card_data.id)
			_unit(inventory,visited,u)
	return inventory

static func _add(inventory: Array[Dictionary], owner: int, c: CardData) -> void:
	if not c or c.id.begins_with("TOKEN-"): return
	assert(owner in [0,1],"未知实卡所有者 "+c.id)
	var entries := inventory[owner]
	entries[c.id] = int(entries.get(c.id,0))+1

static func _unit(inventory: Array[Dictionary], visited: Dictionary, u: UnitInstance) -> void:
	# 同一实例不应同时占据两个物理位置，遇到这种错误时不能抵消丢牌。
	assert(not visited.has(u),"重复实体 "+u.card_data.id)
	if visited.has(u): return
	visited[u] = true
	_add(inventory,u.true_owner(),u.card_data)
	for entry: Dictionary in u.attached_arms + u.attached_enchantments:
		_add(inventory,int(entry.get("owner_id",u.true_owner())),entry.card)
	for i in u.mounted_spirits.size():
		var rider: UnitInstance = u.mounted_units.get(i)
		if rider:
			assert(rider.card_data == u.mounted_spirits[i],"乘员与搭载列表不符")
			_unit(inventory,visited,rider)
		else:
			_add(inventory,u.true_owner(),u.mounted_spirits[i])

static func difference(start: Dictionary, now: Dictionary) -> String:
	var keys := start.duplicate()
	keys.merge(now)
	var parts := PackedStringArray()
	for id: String in keys:
		var count := int(now.get(id,0))-int(start.get(id,0))
		if count != 0: parts.append("%s%+d" % [id,count])
	return ", ".join(parts)
