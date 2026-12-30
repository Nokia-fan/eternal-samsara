extends RefCounted

## 209.3、303.2、303.4、826。各项起动独立计次。未知的顶牌先保密，指定的战魂在入链前选定。
const A := preload("res://core/M23Actions.gd")
const U := preload("res://core/M23Units.gd")
const Look := preload("res://core/M23Look.gd")
const DARK := Enums.Element.DARK

static func abilities(s: GameState,u: UnitInstance,key: String) -> Dictionary:
	var p := u.owner_id
	var c := u.card_data
	match key:
		"M2-03":
			if not u.accepts_counters(): return {}
			return U.activate(s,u,"bomb",{"轰巴 · 放置+1/-1，防止本回合伤害":_bomb.bind(s,u)},2)
		"M2-04":
			if s.deck[p].is_empty() or s.deck_immune_to_activation(p): return {}
			return U.activate(s,u,"odd",_deck_strike(s,u,true))
		"M2-12":
			if s.deck[p].is_empty() or s.deck_immune_to_activation(p): return {}
			return U.activate(s,u,"elder",_deck_strike(s,u,false))
		"M2-15":
			var hit := func(t: UnitInstance) -> void: A.hit(s,t,3,u)
			return U.activate(s,u,"cannon",A.units(s,p,c,[1-p,p],"火焰伤害3",hit,Callable(),-1))
		"M2-23": return U.activate(s,u,"fort",A.damage_choices(s,p,c,u,1,"火焰伤害1"),3)
		"M3-01":
			var mech := func(t: UnitInstance) -> bool: return "机械" in t.card_data.subtypes
			var dark := func(t: UnitInstance) -> bool: return t.has_element(DARK)
			var rise := func(t: UnitInstance) -> void:
				var bonus := func() -> void:
					var current := u.current_target()
					if A.face_up(s,current) and current.owner_id == p: A.boost(current,3,3)
				A.Members.leave(s,t,s.graveyard[t.owner_id],u,true,false,p,false,true,bonus)
			var choices := U.activate(s,u,"mech",A.units(s,p,c,[p],"破坏机械 · 得到+3/+3",rise,mech))
			choices.merge(U.activate(s,u,"dark",A.units(s,p,c,[p],"破坏暗属性 · 得到+3/+3",rise,dark)))
			return choices
		"M3-02":
			var choices := U.activate(s,u,"red",A.damage_choices(s,p,c,u,3,"火焰伤害3"))
			if s.can_exile_grave(p,p):
				var fireball := func(card: CardData) -> bool: return card.card_name == "火球术" and s.can_move_grave(p,card,"removed",p)
				var remove := func(card: CardData,index: int) -> void:
					if s.move_card_to_removed(p,card,"graveyard",index): sweep(s,u,4,false)
				var grave := A.pick(s,s.graveyard[p],"移出火球术 · 对方全体战魂火焰伤害4",remove,fireball)
				choices.merge(U.activate(s,u,"red_area",grave))
			return choices
		"M3-50":
			var hit := func(t: UnitInstance) -> void: A.hit(s,t,2,u,true)
			return U.activate(s,u,"cherry",A.units(s,p,c,[1-p],"自然伤害2",hit,Callable(),-1))
		"M3-114":
			if p != s.active_player_id: return {}
			return U.activate(s,u,"laser",{"全体对方战魂和载具 · 神圣伤害3":sweep.bind(s,u,3,true,true)})
	return {}

static func _bomb(s: GameState,u: UnitInstance) -> void:
	var target := u.current_target()
	if not A.face_up(s,target) or not target.accepts_counters(): return
	target.adjust_counters(1,-1)
	if target.is_destroyed(): A.destroy(target,s)
	else: target.temporary_prevent_all_damage = true

static func _deck_strike(s: GameState,u: UnitInstance,odd: bool) -> Dictionary:
	var p := u.owner_id
	var choices := {}
	var title := "舍弃顶牌 · 奇数时火焰伤害13" if odd else "展示顶二张 · 冰霜伤害3"
	for side: int in [1-p,p]:
		for target: UnitInstance in A.Members.all_units(s.boards[side]):
			if not A.affects(s,p,u.card_data,target): continue
			choices[title+" · "+A.place_label(p,target,s)] = _uncover.bind(s,u,target,odd)
	return choices

static func _uncover(s: GameState,u: UnitInstance,target: UnitInstance,odd: bool) -> Dictionary:
	var p := u.owner_id
	if s.deck[p].is_empty() or s.deck_immune_to_activation(p): return {}
	var hit := func() -> void:
		var t := target.current_target()
		if A.affects(s,p,u.card_data,t): A.hit(s,t,13 if odd else 3,u)
	if not odd: return Look.begin(s,p,2,A.spell,1,1,"bottom","hand",true,hit)
	var top: CardData = s.deck[p][0]
	if s.discard_card(p,top,"deck",0):
		# 818.2。其他效果参照费用时 X 为零，保留固定部分。
		if top.total_cost % 2: hit.call()
		elif not s.player_immune_to(p,p): A.hit(s,p,3,u)
	return {}

## 全体对象在结算时取样。先登记同一批实伤，再处理击破离场，防止先清理载具漏算乘员。
static func sweep(s: GameState,u: UnitInstance,n: int,vehicles: bool,divine: bool = false,controller: int = -1) -> void:
	var p := controller if controller >= 0 else u.owner_id
	var killed: Array[UnitInstance] = []
	for target: UnitInstance in A.Members.all_units(s.boards[1-p]):
		if not A.affects(s,p,u.card_data,target,-1 if vehicles else A.SPIRIT): continue
		var result := DamageResolver.hit(s,target,n,u,false,true,false,{},true,divine,{},p)
		if DamageResolver.apply_hit(s,target,result,u,false,p): killed.append(target)
	for target: UnitInstance in killed:
		A.Members.leave(s,target,s.graveyard[target.owner_id],u,true,false,p)
