extends RefCounted
## 303.2–4、806–809、826。手牌和卡组只在效果结算时展开。
## 外层按钮只出现公开的对象。顶牌检视不提前揭示下一张。
const A := preload("res://core/M23Actions.gd")
const S := preload("res://core/M23Spells.gd")
const R := preload("res://core/M23Effects.gd")
const Look := preload("res://core/M23Look.gd")
const IDS := ["M2-101","M2-106","M2-107","M3-89","M3-108"]

static func choices(s: GameState,p: int,c: CardData) -> Dictionary:
	match R.sid(c):
		"M2-101":
			if s.deck[p].is_empty() or s.used.has("g2_seal_iii_%d"%p): return {}
			if not _space(s.boards[p]): return {}
			return {"检视顶十张，放置三费以下狼人":S._cast.bind(s,p,c,_wolves.bind(s,p))}
		"M2-106","M2-107": return _chaos(s,p,c)
		"M3-89":
			var arm := func(card: CardData) -> bool: return A.spirit(card) and card.has_soul_arm
			var action := Look.begin.bind(s,p,5,arm,1,1,"bottom","show")
			return {"检视顶五张，选择灵魂武装":S._cast.bind(s,p,c,action)}
		"M3-108": return {"我方受到4点黑暗伤害，检视卡组":S._cast.bind(s,p,c,_blood.bind(s,p))}
	return {}

static func mermaid(s: GameState,u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	if s.active_player_id == p or s.deck_immune_to_activation(p) or s.deck[p].is_empty(): return {}
	var action := func() -> Dictionary:
		if s.deck_immune_to_activation(p): return {}
		return Look.begin(s,p,2,A.spirit.bind("人鱼"),1,1,"top","show")
	return {"检视顶二张，展示人鱼战魂加入手牌":action}

static func _blood(s: GameState,p: int) -> Dictionary:
	A.hit(s,p,4)
	if s.is_game_over: return {}
	var vampire := func(card: CardData) -> bool: return "吸血鬼" in card.subtypes
	return Look.begin(s,p,-1,vampire)

static func _chaos(s: GameState,p: int,c: CardData) -> Dictionary:
	var targets := {}
	if R.sid(c) == "M2-106":
		var free := func(u: UnitInstance) -> bool: return A.movable(s,p,c,u)
		var banish := func(u: UnitInstance) -> void: A.Members.leave(s,u,s.removed[u.owner_id],null,false,false,p)
		targets = A.units(s,p,c,[1-p,p],"移出战魂",banish,free)
	else:
		for q: int in [1-p,p]:
			var free := func(item: Dictionary) -> bool: return A.Magic.can_move(s,q,item,p)
			var banish := func(side: int,item: Dictionary) -> void: A.Magic.banish(s,side,item)
			targets.merge(A.magics(s,p,c,[q],"移出魔法",banish,free))
	var options := {}
	for label: String in targets:
		options[label] = chaos.bind(s,p,targets[label])
	return S.cast_options(s,p,c,options)

static func chaos(s: GameState,p: int,after: Callable) -> Dictionary:
	return Look.begin(s,p,4,A.spirit.bind("幽冥"),1,1,"bottom","show",false,after)

static func _space(board: BoardState) -> bool:
	return null in board.attack_slots or null in board.defense_slots

## 833.1 任意张从一开始。任何时候只看最初取出的那十张，哪怕中途放置了部分卡。
class Wolves extends RefCounted:
	var state: GameState
	var player: int
	var cards: Array
	var entered := 0

	func display() -> Dictionary:
		cards = state.deck[player].slice(0,10)
		if cards.is_empty(): return {}
		var names := PackedStringArray()
		for card: CardData in cards: names.append(card.card_name)
		return A.once({"检视 · "+"、".join(names)+" · 继续":select.bind(self)})

	func valid() -> bool:
		return not state.is_game_over and cards == state.deck[player].slice(0,cards.size())

	func select(_keep: RefCounted) -> Dictionary:
		if not valid(): return {}
		var options := {}
		for i in cards.size():
			var card: CardData = cards[i]
			if not A.spirit(card,"狼人") or card.total_cost > 3: continue
			var seats := PrintDuel.placement_options(state,player,card,state.deck[player])
			if not seats.is_empty():
				options["检视 · 放置%s [%d]"%[card.card_name,i+1]] = places.bind(i,self)
		if options.is_empty(): return finish(self)
		if entered > 0: options["结束选择，洗牌 · 已放置%d张"%entered] = finish.bind(self)
		return A.once(options)

	func places(i: int,_keep: RefCounted) -> Dictionary:
		if not valid() or i not in range(cards.size()): return {}
		var card: CardData = cards[i]
		var options := {}
		var board := state.boards[player]
		for z: Enums.ZoneType in [Enums.ZoneType.DEFENSE_ZONE,Enums.ZoneType.ATTACK_ZONE]:
			for j in 3:
				if not board.is_slot_empty(z,j): continue
				var action := PrintDuel._place_by_effect.bind(state,player,card,state.deck[player],z,j,false,
						next.bind(i,self),-1,i)
				options[PrintDuel.placement_label(card,z,j)] = action
		return A.once(options)

	func next(i: int,_keep: RefCounted) -> Dictionary:
		cards.remove_at(i)
		entered += 1
		return select(self)

	func finish(_keep: RefCounted) -> Dictionary:
		if valid(): state.deck[player].shuffle()
		return {}

static func _wolves(s: GameState,p: int) -> Dictionary:
	var look := Wolves.new()
	look.state = s
	look.player = p
	return look.display()
