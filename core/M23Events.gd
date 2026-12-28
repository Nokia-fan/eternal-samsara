extends RefCounted
## 战区移动、手牌待机、场上观察者，以及离场和移出本身的效果。
## 仅在事件发生时登记，查询目标不消耗使用次数或操作牌堆。
const Rules := preload("res://core/M23Effects.gd")
const A := preload("res://core/M23Actions.gd")
const Look := preload("res://core/M23Look.gd")
const Costs := preload("res://core/HandCost.gd")
const Magic := preload("res://core/FieldMagic.gd")
const WATER := Enums.Element.WATER
const LIGHT := Enums.Element.LIGHT
const DARK := Enums.Element.DARK
const NEUTRAL := Enums.Element.NEUTRAL
const DEF := Enums.ZoneType.DEFENSE_ZONE

## 601.8。手牌中的奇伦和碧丝蒂均观察战魂进入战区，放置不占通常使用次数。
static func enter(s: GameState,u: UnitInstance,_played: bool) -> void:
	if not s.print_mode or s.is_game_over or not u or u.face_down or not A.spirit(u.card_data): return
	var p := u.owner_id
	for held: CardData in s.hand[p]:
		match Rules.sid(held):
			"M3-20":
				if "英灵" not in u.card_data.subtypes or not Rules.meets(s,p,{WATER:2,NEUTRAL:2}): continue
			"M3-21":
				if "人鱼" not in u.card_data.subtypes: continue
			_: continue
		if s.boards[p].allows_unit(held):
			s.queue_card_event(p,held,_in_hand,{"effect_kind":"rule"})

static func _in_hand(s: GameState,e: Dictionary) -> Dictionary:
	return A.optional(PrintDuel.placement_options(s,e.owner_id,e.card,s.hand[e.owner_id]))

static func used(s: GameState,p: int,c: CardData) -> void:
	if not s.print_mode or s.is_game_over or not c or "梦" not in c.card_name: return
	for u: UnitInstance in A.Members.all_units(s.boards[p]):
		if "M2-117" in Rules.abilities_of(u) and A.triggers(s,u) and not s.player_immune_to(1-p,p):
			s.queue_card_event(p,u.card_data,_nightmare,{"unit":u})

static func _nightmare(s: GameState,e: Dictionary) -> Dictionary:
	var p: int = e.owner_id
	if s.player_immune_to(1-p,p): return {}
	return A.optional({"梦的卡牌使用并结算 · 对方玩家1点黑暗伤害":A.hit.bind(s,1-p,1,e.unit)})

static func move(s: GameState,u: UnitInstance) -> void:
	if not s.print_mode or s.is_game_over: return
	for member: UnitInstance in A.Members.instances(u):
		if not A.triggers(s,member): continue
		for id: String in Rules.abilities_of(member):
			if id in ["M2-27","M3-46","M3-117"]:
				s.queue_card_event(member.owner_id,member.card_data,_moved,{"unit":member,"skill":id})

static func _moved(s: GameState,e: Dictionary) -> Dictionary:
	var p: int = e.owner_id
	match e.skill:
		"M2-27":
			return A.optional(A.place_from(s,p,[s.hand[p]],A.spirit.bind("天行者"),A.draw.bind(s,p)))
		"M3-46":
			var strike := func(target: int) -> void: A.hit(s,target,1,e.unit,false,true)
			return A.optional(A.players(s,p,"不可防止的1点物理伤害",strike))
		"M3-117": return A.optional({"治疗我方玩家2点伤害":A.heal.bind(s,p,2)})
	return {}

static func stone(s: GameState,_p: int,_c: CardData) -> void:
	if not s.print_mode or s.is_game_over: return
	for p: int in [s.active_player_id,1-s.active_player_id]:
		for u: UnitInstance in A.Members.all_units(s.boards[p]):
			if not A.triggers(s,u): continue
			for id: String in Rules.abilities_of(u):
				if id in ["M3-09","M3-10","M3-11"]:
					s.queue_card_event(p,u.card_data,_stone_arrived,{"unit":u,"skill":id})
		if Costs.muted(s): continue
		for item: Dictionary in Magic.entries(s,p,false):
			if Rules.sid(item.card) == "M3-77" and item.zone == "magic":
				s.queue_card_event(p,item.card,_stone_arrived,{"item":item})

static func _stone_arrived(s: GameState,e: Dictionary) -> Dictionary:
	var p: int = e.owner_id
	match e.get("skill",Rules.sid(e.card)):
		"M3-09":
			var beast := func(c: CardData) -> bool: return c.card_name == "苍炎奴兽"
			return A.optional(A.revive(s,p,beast,A.draw.bind(s,p)))
		"M3-10":
			var u: UnitInstance = e.unit.current_target()
			if A.affects(s,p,e.card,u,A.SPIRIT,true): return {"本回合得到+0/+3":A.boost.bind(u,0,3)}
		"M3-11": return A.optional(A.damage_choices(s,p,e.card,e.unit,2,"火焰伤害2",false,true))
		"M3-77":
			if Magic.present(s,p,e.item):
				return A.optional({"放置一个霜火指示物":_mark.bind(s,p,e.item)})
	return {}

static func _mark(s: GameState,p: int,item: Dictionary) -> void:
	if not Magic.present(s,p,item): return
	var marks := preload("res://core/FieldCounters.gd")
	marks.add(s,marks.magic(s,p,item.index),"霜火")

static func leave(s: GameState,u: UnitInstance,destination: String,destroyed: bool,
		controller: int,combat_destroyed: bool) -> void:
	if not s.print_mode or s.is_game_over or not u or u.face_down: return
	var p := u.owner_id
	var c := u.card_data
	if destination == "stone": return
	if destroyed and A.spirit(c) and not Costs.muted(s):
		for watch: CardData in s.boards[1-p].magic_slots:
			if Rules.sid(watch) == "M2-113": s.queue_card_event(1-p,watch,_halls)
		if combat_destroyed and destination == "grave" and "亡灵" in c.subtypes:
			for watch: CardData in s.boards[p].magic_slots:
				if Rules.sid(watch) == "M3-109": s.queue_card_event(p,watch,_death)
	if destroyed and c.id.begins_with("TOKEN-") and "战斗叽" in c.card_name:
		for observer: UnitInstance in A.Members.all_units(s.boards[p]):
			if "M3-35" in Rules.abilities_of(observer) and A.triggers(s,observer):
				s.queue_card_event(p,observer.card_data,_chick,{"unit":observer})
	if preload("res://core/FantasyEvents.gd").triggers_blocked(s,u) or (destination == "grave" and Rules.grave_muted(s)): return
	if destination == "grave" and not combat_destroyed and (controller >= 0 or s.effect_chain.is_resolving):
		preload("res://core/M23Grave.gd").from_unit(s,u)
	for id: String in Rules.abilities_of(u):
		match id:
			"M2-06","M2-07","M2-08","M2-09","M2-10","M2-117","M3-113": pass
			"M2-118":
				if combat_destroyed or (controller < 0 and not s.effect_chain.is_resolving): continue
			"M3-59":
				if destination != "hand": continue
			"M3-60":
				if not destroyed: continue
			"M3-63":
				for name: String in ["飞断","苍雷"]: s.queue_card_event(p,c,_left,{"name":name,"unit":u,"skill":id})
				continue
			_: continue
		s.queue_card_event(p,c,_left,{"unit":u,"skill":id})

static func _halls(s: GameState,e: Dictionary) -> Dictionary:
	var p: int = e.owner_id
	var fits := func(target: UnitInstance) -> bool: return "战士" in target.card_data.subtypes
	return A.optional(A.units(s,p,e.card,[p],"战士放置+2/+2指示物",A.counter.bind(2,2),fits,A.SPIRIT,true))

static func _death(s: GameState,e: Dictionary) -> Dictionary:
	var p: int = e.owner_id
	if s.player_immune_to(1-p,p): return {}
	return {"亡灵被战斗破坏 · 对方玩家2点黑暗伤害":A.hit.bind(s,1-p,2)}

static func _chick(s: GameState,e: Dictionary) -> Dictionary:
	var hit := func(player: int) -> void: A.hit(s,player,4,e.unit)
	return A.optional(A.players(s,e.owner_id,"战斗叽破坏 · 火焰伤害4",hit))

static func _left(s: GameState,e: Dictionary) -> Dictionary:
	var p: int = e.owner_id
	var c: CardData = e.card
	match e.get("skill",Rules.sid(c)):
		"M2-06":
			var slave := func(t: CardData) -> bool: return t.card_name == "紫炎奴兽"
			var after := func() -> void:
				if not s.hand[1-p].is_empty() and not s.player_immune_to(1-p,p):
					s.queue_card_event(1-p,c,_discard)
			return A.optional(A.revive(s,p,slave,after))
		"M2-07":
			if s.deck[p].size() < 5:
				# 826.1 没有检视足五张，不能执行「然后」后的舍弃或重排。
				return Look.optional("检视我方卡组顶余牌",s,p,5,Callable(),0,0,"keep")
			return Look.optional("检视我方卡组顶五张 · 最多舍弃二张",s,p,5,Callable(),1,2,"top","discard")
		"M2-08":
			return A.optional({"对方场上所有战魂各受2点火焰伤害":area_damage.bind(s,p,c,[1-p],2,e.unit)})
		"M2-09":
			var strike := func(target: int) -> void: A.hit(s,target,3,e.unit)
			return A.optional(A.players(s,p,"火焰伤害3",strike))
		"M2-10":
			return A.optional({"场上所有战魂各受6点火焰伤害":area_damage.bind(s,p,c,[1-p,p],6,e.unit)})
		"M2-117": return preload("res://core/M23Entry.gd").dream(s,p)
		"M2-118": return {"因卡牌效果离场 · 我方抽一张牌":A.draw.bind(s,p)}
		"M3-59": return A.optional(A.revive(s,p,A.spirit.bind("瓦尔基莉")))
		"M3-60":
			return A.optional(preload("res://core/M23Field.gd").bottom(s,p,c,[1-p],"defense"))
		"M3-63":
			var named := func(t: CardData) -> bool: return t.card_name == e.name
			return A.optional(A.place_from(s,p,[s.hand[p],s.graveyard[p]],named))
		"M3-113": return {"离场 · 对方玩家抽一张牌":A.draw.bind(s,1-p)}
	return {}

static func returned(s: GameState,p: int,c: CardData) -> void:
	if Rules.sid(c) == "M3-59": s.queue_card_event(p,c,_left)

static func _discard(s: GameState,e: Dictionary) -> Dictionary:
	return A.discard(s,e.owner_id)

static func area_damage(s: GameState,p: int,c: CardData,sides: Array,amount: int,
		source: UnitInstance = null,natural: bool = false) -> void:
	var targets: Array[UnitInstance] = []
	for side: int in sides:
		for u: UnitInstance in A.Members.all_units(s.boards[side]):
			if A.affects(s,p,c,u,A.SPIRIT,source != null): targets.append(u)
	for u: UnitInstance in targets:
		if A.face_up(s,u): A.hit(s,u,amount,source,natural)

static func banish(s: GameState,p: int,c: CardData,zone: String) -> void:
	if not s.print_mode or s.is_game_over or not c: return
	if zone in ["grave","graveyard"] and Rules.grave_muted(s): return
	if zone == "stone": return
	var cost := {}
	match Rules.sid(c):
		"M2-60","M2-61","M3-65": cost[DARK] = 1
		"M2-62": cost[DARK] = 1 if c.id == "G2-160" else 2
		"M3-73": cost = {DARK:1,NEUTRAL:1}
		"M2-100": cost[LIGHT] = 2
		_: return
	if Rules.meets(s,p,cost): s.queue_card_event(p,c,_banished,{"effect_kind":"rule"})

static func _banished(s: GameState,e: Dictionary) -> Dictionary:
	var p: int = e.owner_id
	var c: CardData = e.card
	match Rules.sid(c):
		"M2-60","M2-100":
			if c in s.removed[p]: return A.optional({"从移出游戏区移回手牌":_return.bind(s,p,c)})
		"M2-61":
			var strike := func(target: int) -> void: A.hit(s,target,2)
			return A.optional(A.players(s,p,"黑暗伤害2",strike))
		"M2-62":
			var back := func(t: CardData,_i: int) -> void: _return(s,p,t)
			return A.optional(A.pick(s,s.removed[p],"移出区回手",back,A.spell.bind("混乱")))
		"M3-65": return A.optional(A.decks(s,p,2))
		"M3-73":
			var hit := func(t: UnitInstance) -> void: A.hit(s,t,3)
			var after := func() -> Dictionary: return A.once(A.units(s,p,c,[1-p],"黑暗伤害3",hit,Callable(),-1))
			return A.optional(PrintDuel.placement_options(s,p,c,s.removed[p],false,after))
	return {}

static func _return(s: GameState,p: int,c: CardData) -> void:
	if c not in s.removed[p]: return
	s.removed[p].erase(c)
	s.hand[p].append(c)
