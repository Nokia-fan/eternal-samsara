extends RefCounted

## 209.3、303.2–6。指定单个公开对象后才入链，手牌和卡组的具体卡牌在结算时选。
const A := preload("res://core/M23Actions.gd")
const U := preload("res://core/M23Units.gd")
const R := preload("res://core/M23Effects.gd")
const Look := preload("res://core/M23Look.gd")
const WIND := Enums.Element.WIND

static func abilities(s: GameState,u: UnitInstance,key: String) -> Dictionary:
	var p := u.owner_id
	var c := u.card_data
	match key:
		"M3-06":
			if s.active_player_id != p or not s.can_exile_grave(p,p): return {}
			var options := {}
			for i in s.graveyard[p].size():
				var target: CardData = s.graveyard[p][i]
				if not s.can_move_grave(p,target,"removed",p): continue
				for ally: UnitInstance in A.Members.all_units(s.boards[p]):
					if not A.affects(s,p,c,ally) or not ally.accepts_counters(): continue
					var title := "移出墓地%d %s · 给%s放置+1/+0"%[i+1,target.card_name,A.place_label(p,ally,s)]
					options[title] = _fox.bind(s,p,c,target,s.graveyard[p].count(target),s.graveyard[p].slice(0,i+1).count(target),ally)
			return U.activate(s,u,"fox",options)
		"M3-15":
			if not s.hand[p].any(A.spirit.bind("武侠")): return {}
			# 303.4.b、303.5.b。手牌整体也是对象。先指定公开单位，失去它仍可展示。
			var choices := {}
			for side: int in [1-p,p]:
				for t: UnitInstance in A.Members.all_units(s.boards[side]):
					if not A.affects(s,p,c,t,-1): continue
					var label := "展示武侠 · 本回合不能攻击 · "+A.place_label(p,t,s)
					choices[label] = _reveal.bind(t,s,p,c)
			return U.activate(s,u,"panda_stop",choices)
		"M3-16","M3-44":
			var bug := key == "M3-44"
			if _deploy(s,p,bug).is_empty(): return {}
			var text := "放置一名虫人并抽一张牌" if bug else "放置特定法力费用为一的战魂"
			return U.activate(s,u,key,{text:_deploy.bind(s,p,bug)})
		"M3-23":
			var copy := func(vehicle: UnitInstance) -> void:
				var captain := u.current_target()
				if A.face_up(s,captain): A.boost(captain,maxi(0,A.Fantasy.combat_stats(s,vehicle).x),0)
			return U.activate(s,u,"captain",A.units(s,p,c,[1-p,p],"按载具攻击力加攻",copy,Callable(),A.VEHICLE))
		"M3-33":
			if s.deck_immune_to_activation(p) or s.deck[p].is_empty() or not R.meets(s,p,{WIND:3,Enums.Element.NEUTRAL:4}): return {}
			return U.activate(s,u,"dragon",{"检视卡组 · 选择二张加入手牌":_look.bind(s,p,false)})
		"M3-38":
			if not A.movable(s,p,c,u): return {}
			var fits := func(t: UnitInstance) -> bool:
				return t != u and t.accepts_counters() and ("妖精" in t.card_data.subtypes or "魔法师" in t.card_data.subtypes)
			var back := _return_fox.bind(s,p,u)
			return U.activate(s,u,"shrine",A.units(s,p,c,[p],"葛叶回底 · 放置三个+1/+1",back,fits))
		"M3-48":
			if s.deck_immune_to_activation(p) or s.deck[p].is_empty(): return {}
			return U.activate(s,u,"panda_draw",{"展示卡组顶二张 · 武侠入手":_look.bind(s,p,true)})
		"M3-56":
			if not R.meets(s,p,{WIND:1}): return {}
			var protect := func(t: UnitInstance) -> void: t.temporary_opponent_immunity = true
			return U.activate(s,u,"tortoise",A.units(s,p,c,[p],"本回合免疫对方卡牌效果",protect))
		"M3-61":
			var grant := U.activate(s,u,"soldier",A.units(s,p,c,[p],"得到突袭、防守、进击和魔法抗性三",_grant))
			grant.merge(preload("res://core/M3Exchange.gd").abilities(s,u,key))
			return grant
		"M3-64":
			var gate := preload("res://core/M3Angels.gd")
			return U.activate(s,u,"gate",{"移出我方场上所有卡牌":gate.gate.bind(s,p,c)})
		"M3-66":
			var options := {}
			for q: int in [p,1-p]:
				for i in s.removed[q].size():
					var other: CardData = s.removed[q][i]
					if not A.spirit(other): continue
					var label := "%s移出区%d · 变更为%s的战斗力"%["我方" if q == p else "对方",i+1,other.card_name]
					options[label] = _shadow.bind(s,u,q,other,s.removed[q].count(other),s.removed[q].slice(0,i+1).count(other))
			return U.activate(s,u,"shadow",options)
		"M3-12","M3-13","M3-55": return preload("res://core/M3Exchange.gd").abilities(s,u,key)
	return {}

static func _fox(s: GameState,p: int,c: CardData,target: CardData,count: int,copy: int,ally: UnitInstance) -> void:
	var i := A.Members.declared_index(s.graveyard[p],target,count,copy)
	if i < 0 or not s.can_exile_grave(p,p) or not s.can_move_grave(p,target,"removed",p): return
	if not s.move_card_to_removed(p,target,"graveyard",i): return
	var t := ally.current_target()
	if t.owner_id == p and A.affects(s,p,c,t): t.adjust_counters(1,0)

static func _reveal(t: UnitInstance,s: GameState,p: int,c: CardData) -> Dictionary:
	var options := {}
	for i in s.hand[p].size():
		var card: CardData = s.hand[p][i]
		if A.spirit(card,"武侠"):
			options["展示 · "+card.card_name+" [%d]"%(i+1)] = _stop.bind(s,p,c,t,card)
	return A.once(options)

static func _stop(s: GameState,p: int,c: CardData,t: UnitInstance,card: CardData) -> void:
	if card not in s.hand[p] or not A.spirit(card,"武侠"): return
	s.card_revealed.emit(p,card)
	A.revealed(s,p,card)
	t = t.current_target()
	if A.affects(s,p,c,t,-1): t.apply_effect_flag(&"no_attack_this_turn",p)

static func _one_color(c: CardData) -> bool:
	var total := 0
	for value: int in c.element_cost.values(): total += value
	return A.spirit(c) and total == 1

static func _deploy(s: GameState,p: int,bug: bool) -> Dictionary:
	if bug: return A.place_from(s,p,[s.hand[p]],A.spirit.bind("虫人"),A.draw.bind(s,p))
	return A.place_from(s,p,[s.hand[p]],_one_color)

static func _return_fox(t: UnitInstance,s: GameState,p: int,source: UnitInstance) -> void:
	var fox := source.current_target()
	if not A.face_up(s,fox) or not A.return_bottom(fox,s,p,source.card_data): return
	if A.face_up(s,t): t.adjust_counters(1,1,3)

static func _look(s: GameState,p: int,panda: bool) -> Dictionary:
	if s.deck_immune_to_activation(p): return {}
	if panda: return Look.begin(s,p,2,A.spirit.bind("武侠"),1,2,"bottom","hand",true)
	return Look.begin(s,p,-1,Callable(),2,2,"shuffle","hand")

static func _grant(t: UnitInstance) -> void:
	t.temporary_piercing = true
	t.temporary_defense = true
	t.temporary_attack_from_defense = true
	t.temporary_magic_resist = maxi(3,t.temporary_magic_resist)

static func _shadow(s: GameState,u: UnitInstance,q: int,other: CardData,count: int,copy: int) -> void:
	var t := u.current_target()
	if not A.face_up(s,t) or A.Members.declared_index(s.removed[q],other,count,copy) < 0 or not t.can_receive_stat_modifiers(): return
	t.temporary_stat_value = other.attack_power
	t.temporary_stat_defense = other.defense_power
	s.used["g2_stat_change"] = true
	s.refresh_print_effects()
	if t.is_destroyed(): A.destroy(t,s)
