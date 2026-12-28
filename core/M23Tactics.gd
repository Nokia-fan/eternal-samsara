extends RefCounted

## 209、303、601。普通起动按来源实例计次，手牌规则不创建连锁。
const A := preload("res://core/M23Actions.gd")
const Units := preload("res://core/M23Units.gd")
const Rule := preload("res://core/StoneRules.gd")
const R := preload("res://core/M23Effects.gd")
const DEF := Enums.ZoneType.DEFENSE_ZONE
const ATK := Enums.ZoneType.ATTACK_ZONE
const WIND := Enums.Element.WIND
const EARTH := Enums.Element.EARTH

static func abilities(s: GameState,u: UnitInstance,key: String) -> Dictionary:
	var p := u.owner_id
	var c := u.card_data
	match key:
		"M3-24","M3-29":
			var boarding := preload("res://core/M23Boarding.gd").choices(s,u,key == "M3-24")
			return Units.activate(s,u,"boarding",boarding)
		"M2-33":
			var crimson := func(card: CardData) -> bool:
				return "嫣红" in card.subtypes and not PrintDuel.placement_options(s,p,card,s.removed[p]).is_empty()
			var options := {}
			for i in s.removed[p].size():
				var card: CardData = s.removed[p][i]
				if not crimson.call(card): continue
				for z: Enums.ZoneType in [DEF,ATK]:
					for slot in 3:
						if s.boards[p].is_slot_empty(z,slot):
							options["移出区%d · "%(i+1)+PrintDuel.placement_label(card,z,slot)] = _crimson.bind(s,p,card,z,slot,s.removed[p].count(card),s.removed[p].slice(0,i+1).count(card))
			return Units.activate(s,u,"crimson",options,2)
		"M2-47":
			if _godly(s,p,u).is_empty(): return {}
			return Units.activate(s,u,"godly",{"放置手牌神眷 · 此卡回手":_godly.bind(s,p,u)})
		"M3-45":
			var legal := func(t: UnitInstance) -> bool: return A.movable(s,p,c,t)
			return Units.activate(s,u,"beetle",A.units(s,p,c,[1-p],"对方战魂回手",A.bounce.bind(s,p,c),legal))
		"M2-45": return preload("res://core/M1Relics.gd").pilot(s,u)
		"M2-54": return PrintDuel.Runes.cruel_choices(s,u)
		"M2-66":
			if not R.meets(s,p,{Enums.Element.WATER:1}) or not A.movable(s,p,c,u): return {}
			var legal := func(t: UnitInstance) -> bool: return t.field_total_cost() <= 5 and A.movable(s,p,c,t)
			var options := {}
			for other: UnitInstance in A.Members.all_units(s.boards[1-p]):
				if not A.affects(s,p,c,other) or not legal.call(other): continue
				options["一同移出 · "+A.place_label(p,other,s)] = _twins.bind(s,p,u,other)
			return Units.activate(s,u,"twins",options)
		"M2-120":
			var field := preload("res://core/M23Field.gd")
			var out := field.options(s,p,c,[p],"本回合不受对方效果移动",field.anchor.bind(s),"field",-1,false)
			return Units.activate(s,u,"anchor",out)
		"M2-122":
			if not A.movable(s,p,c,u) or preload("res://core/G2Zones.gd").blocks_return(s,u,s.hand[p]): return {}
			return Units.activate(s,u,"silver",{"卢梭尔 · 移回手牌":_return_self.bind(s,p,u)})
		"M2-14":
			if _ship(s,p).is_empty(): return {}
			return Units.activate(s,u,"kid",{"从手牌放置突击奋进号":_ship.bind(s,p)})
		"M2-16":
			var grant := func(t: UnitInstance) -> void:
				if not t.effects_suppressed_this_turn: t.temporary_attack_from_defense = true
			return Units.activate(s,u,"song",A.units(s,p,c,[p],"本回合得到进击",grant,Callable(),A.VEHICLE))
		"M2-18":
			# 卡面起动与通用的搭载战魂是两项不同的效果，各自在宣言时检查容量与特征。
			var ok := func(t: UnitInstance) -> bool: return A.Groups.can_attach(s,u.current_target(),t.card_data,t)
			var mount := func(t: UnitInstance) -> void: A.Groups.attach(s,u.current_target(),t.card_data,t)
			return Units.activate(s,u,"whale",A.units(s,p,c,[p],"座头鲸 · 结界战魂",mount,ok))
		"M2-26":
			if s.deck[p].is_empty() or s.deck_immune_to_activation(p): return {}
			return Units.activate(s,u,"rabbit",{"展示顶四张 · 统计四费武侠":_rabbit.bind(s,p,u)})
		"M2-28":
			var earth := func(t: UnitInstance) -> bool: return t.has_element(EARTH)
			var strengthen := func(t: UnitInstance) -> void:
				var source := u.current_target()
				if not A.face_up(s,source): return
				var x := A.Fantasy.combat_stats(s,t).x - t.card_data.attack_power
				A.boost(source,x,x)
				if source.is_destroyed(): A.Members.leave(s,source,s.graveyard[p],u,true)
			var protect := func(t: UnitInstance) -> void:
				t.temporary_enemy_move_protection = true
				var source := u.current_target()
				if A.face_up(s,source): source.temporary_enemy_move_protection = true
			var choices := Units.activate(s,u,"gale",A.units(s,p,c,[p],"按地属性战魂攻击力修正得到+X/+X",strengthen,earth))
			choices.merge(Units.activate(s,u,"anchor",A.units(s,p,c,[p],"本回合两者不受对方效果移动",protect,earth)))
			return choices
	return preload("res://core/M3Tactics.gd").abilities(s,u,key)

static func _crimson(s: GameState,p: int,card: CardData,z: Enums.ZoneType,slot: int,count: int,copy: int) -> Dictionary:
	var index := A.Members.declared_index(s.removed[p],card,count,copy)
	if index < 0: return {}
	return PrintDuel._place_by_effect(s,p,card,s.removed[p],z,slot,false,Callable(),-1,index)

static func _ship(s: GameState,p: int) -> Dictionary:
	return A.place_from(s,p,[s.hand[p]],func(c: CardData) -> bool: return c.card_name == "时空先锋—突击奋进号")

static func _rabbit(s: GameState,p: int,u: UnitInstance) -> Dictionary:
	if s.deck_immune_to_activation(p) or s.deck[p].is_empty(): return {}
	var top := s.deck[p].slice(0,4)
	var titles := PackedStringArray()
	var count := 0
	for card: CardData in top:
		titles.append(card.card_name)
		if card.total_cost == 4 and A.spirit(card,"武侠"): count += 1
	var done := func() -> void:
		if s.deck[p].slice(0,4) != top: return
		var source := u.current_target()
		if A.face_up(s,source): A.boost(source,2*count,2*count)
		s.deck[p].shuffle()
		for card: CardData in top: A.revealed(s,p,card)
	return A.once({"展示 · "+"、".join(titles)+" · 四费武侠%d张，洗牌"%count:done})

## M2-25、G2-62 实卡写「哈帕」，M2-83、G2-193 剑名均印「哈柏」。仅此处按同一专名处理。
static func hero(s: GameState,p: int,c: CardData) -> Dictionary:
	if not _can_summon(s,p,c): return {}
	var options := {}
	for i in s.graveyard[p].size():
		var sword: CardData = s.graveyard[p][i]
		if R.sid(sword) != "M2-83" or not s.can_move_grave(p,sword,"hand",p): continue
		for zone: Enums.ZoneType in [DEF,ATK]:
			for slot in 3:
				if not s.boards[p].is_slot_empty(zone,slot): continue
				var label := "手牌规则 · 取回%s [墓地%d] · %s"%[sword.card_name,i+1,PrintDuel.placement_label(c,zone,slot)]
				options[label] = Rule.Command.new(_summon.bind(s,p,c,sword,i,zone,slot)).as_callable()
	return options

static func _can_summon(s: GameState,p: int,c: CardData) -> bool:
	if not s.has_priority(p) or not R.meets(s,p,{WIND:2,Enums.Element.NEUTRAL:2}): return false
	return not PrintDuel.placement_options(s,p,c,s.hand[p]).is_empty()

static func _summon(s: GameState,p: int,c: CardData,sword: CardData,index: int,zone: Enums.ZoneType,slot: int) -> Dictionary:
	if not _can_summon(s,p,c) or not s.boards[p].is_slot_empty(zone,slot): return {}
	if index >= s.graveyard[p].size() or s.graveyard[p][index] != sword or not s.can_move_grave(p,sword,"hand",p): return {}
	s.graveyard[p].remove_at(index)
	s.hand[p].append(sword)
	return PrintDuel._place_by_effect(s,p,c,s.hand[p],zone,slot,false,Callable())

static func _twins(s: GameState,p: int,u: UnitInstance,other: UnitInstance) -> void:
	var source := u.current_target()
	var c := u.card_data
	if not A.face_up(s,source) or not A.movable(s,p,c,source): return
	# 303.5.b、303.6.a、826.4。本体不是指定对象，移出本体也不是费用。
	# 唯一公开对象若在响应中丢失，整段效果不能结算。
	var t := other.current_target()
	if not _enemy_spirit(s,p,c,t): return
	if not A.Members.leave(s,source,s.removed[source.owner_id],null,false,false,p): return
	if not _enemy_spirit(s,p,c,t): return
	A.Members.leave(s,t,s.removed[t.owner_id],null,false,false,p)

static func _enemy_spirit(s: GameState,p: int,c: CardData,t: UnitInstance) -> bool:
	return t.owner_id == 1-p and A.affects(s,p,c,t) and t.field_total_cost() <= 5 and A.movable(s,p,c,t)

static func _return_self(s: GameState,p: int,u: UnitInstance) -> void:
	var t := u.current_target()
	if A.face_up(s,t): A.bounce(t,s,p,u.card_data)

static func _godly(s: GameState,p: int,u: UnitInstance) -> Dictionary:
	return A.place_from(s,p,[s.hand[p]],A.spirit.bind("神眷"),_return_self.bind(s,p,u))
