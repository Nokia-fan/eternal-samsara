extends RefCounted

## 200.4.e、303.2、818.1、826、832。指定数量的公开牌逐张选择，全部选毕才入链。
## 这里的 X 表示目标数量，均没有印作法力费用。入链费用仍是卡面数值。
const A := preload("res://core/M23Actions.gd")
const S := preload("res://core/M23Spells.gd")
const Field := preload("res://core/M23Field.gd")
const IDS := ["M2-74","M2-88","M2-96","M3-78","M3-101","M3-107"]

static func choices(s: GameState,p: int,c: CardData) -> Dictionary:
	var id := A.Rules.sid(c)
	if id == "M2-74":
		return {"移出双方墓地中的所有卡牌":S._cast.bind(s,p,c,_all.bind(s,p))}
	if id == "M3-101":
		var both := _graves(s,p,[p,1-p],id)
		return pick(both,2,_chaos.bind(s,p,c))
	if id == "M2-88" and not s.stones[p].is_empty(): return {}
	var cards := _graves(s,p,[p],id)
	var zero: Callable
	var maximum := cards.size()
	var minimum := 0
	var group := cards
	var finish := _selected.bind(s,p,c)
	match id:
		"M2-88":
			minimum = 1
			maximum = mini(3,maximum)
		"M2-96":
			if _rays(s,p,c,[]).is_empty(): return {}
			for item: Dictionary in A.Magic.entries(s,p,true,c,false):
				if not A.spell(item.card,"神键") or not A.magic_valid(s,p,c,p,item): continue
				cards.append({"kind":"magic","item":item,"card":item.card,"label":"我方场上 · "+item.label})
			maximum = cards.size()
			zero = EffectChain.preselect(_rays.bind(s,p,c,[]))
		"M3-78":
			group = _stones(s,p)
			maximum = mini(maximum,group.size())
			finish = _second.bind(s,p,c,cards)
			zero = S._cast.bind(s,p,c,_quiet)
		"M3-107": zero = S._cast.bind(s,p,c,_quiet)
	var out := {}
	for n in range(maximum,minimum-1,-1):
		var label := "X=%d · "%n
		match id:
			"M2-88": label = "放置%d张战魂到法力区"%n
			"M2-96": label += "收回神键，再造成神圣伤害"
			"M3-78": label += "法力石回手，燧族放进法力区"
			"M3-107": label += "移出我方墓地，治疗玩家"
		out[label] = zero if n == 0 else EffectChain.preselect(pick.bind(group,n,finish))
	return out

static func _quiet() -> void:
	pass

## 每次仅建立下一层菜单。牌有同名副本，不能按卡名去重或预先展开所有排列。
static func pick(pool: Array,n: int,finish: Callable,chosen: Array = []) -> Dictionary:
	if n <= 0 or n > pool.size() or chosen.size() >= n: return {}
	var options := {}
	for entry: Dictionary in pool:
		if entry in chosen: continue
		var next := chosen+[entry]
		var label := "%s · 第%d/%d张"%[entry.label,next.size(),n]
		if next.size() == n: options[label] = finish.call(next)
		else: options[label] = EffectChain.preselect(pick.bind(pool,n,finish,next))
	return options

static func _allowed(s: GameState,p: int,q: int,c: CardData,id: String) -> bool:
	match id:
		"M2-88": return A.spirit(c) and s.can_move_grave(q,c,"stone",p)
		"M3-78": return A.spirit(c,"燧族") and s.can_move_grave(q,c,"stone",p)
		"M2-96": return A.spell(c,"神键") and s.can_move_grave(q,c,"hand",p)
	return s.can_exile_grave(q,p) and s.can_move_grave(q,c,"removed",p)

static func _graves(s: GameState,p: int,sides: Array,id: String) -> Array[Dictionary]:
	var options: Array[Dictionary] = []
	for q: int in sides:
		var cards := s.graveyard[q]
		for i in cards.size():
			var c: CardData = cards[i]
			if _allowed(s,p,q,c,id):
				var label := "%s墓地%d · %s"%["我方" if q == p else "对方",i+1,c.card_name]
				options.append({"kind":"grave","side":q,"index":i,"copies":cards.count(c),"card":c,"label":label})
	return options

static func _stones(s: GameState,p: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in s.stones[p].size():
		var serial := s.stone_id(p,i)
		if s.can_target_stone(p,serial,p):
			out.append({"kind":"stone","serial":serial,"label":"法力石%d · %s"%[i+1,s.stones[p][i].card_name]})
	return out

static func _selected(chosen: Array,s: GameState,p: int,c: CardData) -> Callable:
	if A.Rules.sid(c) == "M2-96": return EffectChain.preselect(_rays.bind(s,p,c,chosen))
	return S._cast.bind(s,p,c,_move.bind(s,p,A.Rules.sid(c),chosen))

static func _second(stones: Array,s: GameState,p: int,c: CardData,cards: Array) -> Callable:
	return EffectChain.preselect(pick.bind(cards,stones.size(),_swap.bind(s,p,c,stones)))

static func _swap(chosen: Array,s: GameState,p: int,c: CardData,stones: Array) -> Callable:
	return S._cast.bind(s,p,c,_swap_stones.bind(s,p,stones,chosen))

static func _swap_stones(s: GameState,p: int,stones: Array,chosen: Array) -> void:
	var returned := 0
	for entry: Dictionary in stones:
		if not s.can_target_stone(p,entry.serial,p) or not Field.stone_can_move(s,p,p,entry.serial): continue
		var i := s.stone_index(p,entry.serial)
		var owner := s.stone_owner(p,i)
		var n := s.hand[owner].size()
		if s.move_stone_out(p,i,"hand") and s.hand[owner].size() > n: returned += 1
	if returned == chosen.size(): _move(s,p,"M3-78",chosen)

static func _chaos(chosen: Array,s: GameState,p: int,c: CardData) -> Callable:
	var after := _move.bind(s,p,"M3-101",chosen)
	return S._cast.bind(s,p,c,preload("res://core/M23Inspect.gd").chaos.bind(s,p,after))

static func _rays(s: GameState,p: int,c: CardData,chosen: Array) -> Dictionary:
	var options := {}
	var hit := func(target: UnitInstance) -> void: A.hit(s,target,chosen.size(),null,false,false,true)
	var rays := A.units(s,p,c,[1-p,p],"神圣伤害%d"%chosen.size(),hit)
	for label: String in rays:
		options[label] = _move.bind(s,p,"M2-96",chosen,rays[label],c)
	return S.cast_options(s,p,c,options)

static func _all(s: GameState,p: int) -> void:
	# 303.3.b。「所有」仅在结算时读取墓地，此时烈焰镇魂曲仍是使用中的卡牌。
	_move(s,p,"M2-74",_graves(s,p,[s.active_player_id,1-s.active_player_id],"M2-74"))

## 墓地中的选择最初带有物理下标。结算时移走前面的牌后必须重新折算。
static func _index(cards: Array,entry: Dictionary,taken: Array) -> int:
	var index: int = entry.index
	for prior: Dictionary in taken:
		if prior.side == entry.side and prior.index < entry.index: index -= 1
	if index >= 0 and index < cards.size() and cards[index] == entry.card: return index
	if entry.copies == 1 and cards.count(entry.card) == 1: return cards.find(entry.card)
	return -1

## 303.5.b、826.2。逐个结算仍可作用的对象，第一段不完整时不执行后续治疗或伤害。
static func _move(s: GameState,p: int,id: String,chosen: Array,after: Callable = Callable(),source: CardData = null) -> void:
	var taken := []
	var count := 0
	for entry: Dictionary in chosen:
		if s.is_game_over: return
		if entry.kind == "magic":
			if A.Magic.return_to_hand(s,p,entry.item,p,source): count += 1
			continue
		var q: int = entry.side
		var c: CardData = entry.card
		if not _allowed(s,p,q,c,id): continue
		var i := _index(s.graveyard[q],entry,taken)
		if i < 0: continue
		match id:
			"M2-88","M3-78":
				s.graveyard[q].remove_at(i)
				s.add_stone(p,c,false,false,"grave",q)
			"M2-96":
				s.graveyard[q].remove_at(i)
				preload("res://core/GalaxyExtra.gd").recover(s,q,c)
			_:
				if not s.move_card_to_removed(q,c,"graveyard",i): continue
		taken.append(entry)
		count += 1
	if count != chosen.size() or s.is_game_over: return
	if id == "M3-107": s.heal_by_magic(p,count)
	elif after.is_valid(): after.call()
