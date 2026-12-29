extends RefCounted

## 原牌从哪个区域送墓、是否被破坏、是否被失效，和场上其他牌观察到什么分别处理。
## 404.2、602.3。灵石在法力区不保留魔法或战魂种类，只有带「灵石」的效果仍能生效。
const A := preload("res://core/M23Actions.gd")
const Rules := preload("res://core/M23Effects.gd")
const Magic := preload("res://core/FieldMagic.gd")
const Look := preload("res://core/M23Look.gd")
const Field := preload("res://core/M23Field.gd")
const Costs := preload("res://core/HandCost.gd")
const WATER := Enums.Element.WATER
const LIGHT := Enums.Element.LIGHT
const FIRE := Enums.Element.FIRE
const WIND := Enums.Element.WIND
const STONE_IDS := ["M2-39","M2-40","M2-41"]

static func entered(s: GameState,p: int,c: CardData,zone: String,destroyed: bool,
		source: UnitInstance,enabled: bool) -> void:
	if not s.print_mode or s.is_game_over or not c: return
	if zone != "stone":
		if A.spell(c): _spell_observers(s,p,c)
		elif A.spirit(c): _spirit_observers(s,p,c,zone)
	if not enabled or Rules.grave_muted(s): return
	var id := Rules.sid(c)
	if zone == "stone":
		if id in STONE_IDS and destroyed: s.queue_card_event(p,c,_stone,{"from_stone":true})
		return
	var from_field := zone in ["field","magic"]
	match id:
		"M2-22":
			if not Rules.meets(s,p,{WATER:1}): return
		"M2-79":
			if zone not in ["hand","deck"] or not Rules.meets(s,p,{FIRE:1,WATER:1}): return
		"M2-87":
			var controller := source.owner_id if source else s.current_effect_controller
			if controller != 1-p or not Rules.meets(s,p,{WIND:1}): return
		"M2-93","M2-94","M2-95","M3-22","M3-36","M3-37","M3-76","M3-95","M3-100":
			if not from_field: return
		"M2-100":
			if zone not in ["hand","deck"] or not Rules.meets(s,p,{LIGHT:2}): return
		"M3-04","M3-05","M3-06","M3-49": pass
		_: return
	var rule := id in ["M2-22","M2-79","M2-87","M2-100","M3-04","M3-05","M3-06","M3-49"]
	s.queue_card_event(p,c,_self,{"effect_kind":"rule" if rule else "trigger"})

static func _spell_observers(s: GameState,p: int,c: CardData) -> void:
	for side: int in [s.active_player_id,1-s.active_player_id]:
		for u: UnitInstance in A.Members.all_units(s.boards[side]):
			if not A.triggers(s,u): continue
			for key: String in Rules.abilities_of(u):
				match key:
					"M2-56": pass
					"M2-67":
						if p != side: continue
					"M2-69":
						if p != side or "摇滚" not in c.subtypes: continue
					"M3-18":
						if p != side or ("玄兵" not in c.subtypes and "玄术" not in c.subtypes): continue
					"KS-19","M3-33":
						if p != side or "计" not in c.subtypes: continue
					_: continue
				s.queue_card_event(side,u.card_data,_witness,{"unit":u,"skill":key})
	if "飘雨" in c.subtypes and not Costs.muted(s):
		for m: CardData in s.boards[p].magic_slots:
			if Rules.sid(m) == "M3-91": s.queue_card_event(p,m,_witness)

static func _spirit_observers(s: GameState,p: int,c: CardData,zone: String) -> void:
	if Costs.muted(s): return
	for m: CardData in s.boards[p].magic_slots:
		match Rules.sid(m):
			"M2-72":
				if "紫炎" not in c.subtypes: continue
			"M2-92":
				if zone != "field" or "木灵" not in c.subtypes: continue
			"M2-112":
				if zone != "field" or "英灵" not in c.subtypes: continue
			_: continue
		s.queue_card_event(p,m,_witness)

static func _witness(s: GameState,e: Dictionary) -> Dictionary:
	var p: int = e.owner_id
	var c: CardData = e.card
	match e.get("skill",Rules.sid(c)):
		"M2-56":
			return A.optional(A.damage_choices(s,p,c,e.unit,2,"魔法送墓 · 神圣伤害2",false,true,true))
		"KS-19","M2-67":
			if not s.deck[1-p].is_empty() and not s.deck_immune_to_effect(1-p):
				return A.optional({"舍弃对方卡组顶二张牌":A.top.bind(s,1-p,2)})
		"M2-69":
			return Look.optional("检视我方卡组顶六张 · 摇滚魔法",s,p,6,A.spell.bind("摇滚"))
		"M2-72":
			return A.optional(A.damage_choices(s,p,c,null,1,"紫炎送墓 · 火焰伤害1",false,true))
		"M2-92":
			return Look.optional("展示我方卡组顶五张 · 魔法",s,p,5,A.spell,1,1,"shuffle","hand",true)
		"M2-112":
			return A.optional(A.place_from(s,p,[s.hand[p]],A.spirit.bind("瓦尔基莉"),A.draw.bind(s,p)))
		"M3-18": return A.optional({"玄兵或玄术送墓 · 我方抽一张牌":A.draw.bind(s,p)})
		"M3-33":
			if not s.deck[1-p].is_empty() and not s.deck_immune_to_effect(1-p):
				return A.optional({"移出对方卡组顶五张牌":A.top.bind(s,1-p,5,true)})
		"M3-91":
			var back := func(t: CardData,_i: int) -> void: A.recover(s,p,t)
			return A.optional(A.pick(s,s.graveyard[p],"飘雨战魂移回手牌",back,A.spirit.bind("飘雨")))
	return {}

## 918.1 标注灵石的触发，在战区仍有效。战斗破坏不属于「因卡牌效果」。
static func from_unit(s: GameState,u: UnitInstance) -> void:
	if Rules.sid(u.card_data) in STONE_IDS:
		s.queue_card_event(u.owner_id,u.card_data,_stone,{"owner":u.true_owner()})

static func _stone(s: GameState,e: Dictionary) -> Dictionary:
	var p: int = e.owner_id
	var c: CardData = e.card
	match Rules.sid(c):
		"M2-39":
			var hit := func(player: int) -> void: A.hit(s,player,2,null,true)
			return A.optional(A.players(s,p,"自然伤害2",hit))
		"M2-40","M2-41":
			var owner: int = e.get("owner",p)
			return A.optional(PrintDuel.placement_options(s,p,c,s.graveyard[owner],false,_after_stone.bind(s,p,c)))
	return {}

static func _after_stone(s: GameState,p: int,c: CardData) -> Dictionary:
	if Rules.sid(c) == "M2-41":
		return A.once(A.optional(A.Members.movement(s,p,c)))
	var hit := func(t: UnitInstance) -> void: A.hit(s,t,2,null,true)
	return A.once(A.optional(A.units(s,p,c,[1-p],"自然伤害2",hit,Callable(),A.SPIRIT,true)))

static func _self(s: GameState,e: Dictionary) -> Dictionary:
	var p: int = e.owner_id
	var c: CardData = e.card
	match Rules.sid(c):
		"M2-22":
			var starfish := func(t: CardData) -> bool: return t.card_name == "海星炮台"
			return Look.optional("检视我方卡组 · 海星炮台",s,p,-1,starfish)
		"M2-79": return A.optional(_return_magic(s,p,c))
		"M2-87": return A.optional(Field.bottom(s,p,c,[1-p,p]))
		"M2-93": return {"治疗我方玩家3点伤害":s.heal_by_magic.bind(p,3)}
		"M2-94": return {"我方抽一张牌":A.draw.bind(s,p)}
		"M2-95","M3-05":
			var amount := 2 if Rules.sid(c) == "M2-95" else 3
			var hit := func(t: UnitInstance) -> void: A.hit(s,t,amount,null,false,false,amount == 2)
			var title := "神圣伤害2" if amount == 2 else "火焰伤害3"
			return A.optional(A.units(s,p,c,[1-p,p],title,hit,Callable(),A.SPIRIT,true))
		"M2-100","M3-22","M3-76":
			if c in s.graveyard[p] and s.can_move_grave(p,c,"hand",p):
				return A.optional({"移回手牌 · "+c.card_name:A.recover.bind(s,p,c)})
		"M3-04":
			var destroy := func(q: int,item: Dictionary) -> void: Magic.destroy_target(s,q,item,p,c)
			return A.optional(A.magics(s,p,c,[1-p],"破坏对方魔法",destroy))
		"M3-06":
			if c in s.graveyard[p] and s.can_exile_grave(p,p) and s.can_move_grave(p,c,"removed",p):
				return A.optional({"移出自身 · 检视顶六张中的妖精战魂":_fox.bind(s,p,c)})
		"M3-36","M3-37":
			return A.optional({"依次展示至首张「娘娘」":_ladies.bind(s,p,Rules.sid(c)=="M3-37")})
		"M3-49":
			return A.optional(A.place_from(s,p,[s.hand[p]],A.spirit.bind("征服军团"),_swap_stone.bind(s,p)))
		"M3-95": return A.optional(Field.bottom(s,p,c,[1-p],"battle",4))
		"M3-100":
			return A.optional(A.place_from(s,p,[s.graveyard[p],s.hand[p]],A.spirit.bind("影"),A.draw.bind(s,p)))
	return {}

static func _return_magic(s: GameState,p: int,c: CardData) -> Dictionary:
	var choices := {}
	var b := s.boards[p]
	if c not in s.graveyard[p] or not s.can_move_grave(p,c,"field",p): return choices
	if c.is_unique_on_field and Magic.has_named(s,p,c.card_name): return choices
	for i in b.magic_destinations():
		if b.is_slot_empty(Enums.ZoneType.MAGIC_ZONE,i):
			choices["放置进魔法区%d"%[i+1]] = _place.bind(s,p,c,i)
	return choices

static func _place(s: GameState,p: int,c: CardData,i: int) -> void:
	if not _return_magic(s,p,c).is_empty() and s.boards[p].place_magic(c,i):
		s.graveyard[p].erase(c)
		s.refresh_print_effects()

static func _fox(s: GameState,p: int,c: CardData) -> Dictionary:
	if not s.move_card_to_removed(p,c,"graveyard"): return {}
	return Look.begin(s,p,6,A.spirit.bind("妖精"))

static func _ladies(s: GameState,p: int,two: bool) -> Dictionary:
	var count := 0
	for c: CardData in s.deck[p]:
		count += 1
		if "娘娘" in c.card_name: break
	var fairy := func(t: CardData) -> bool: return "妖精" in t.subtypes
	if two: return Look.begin(s,p,count,fairy,2,2,"shuffle","discard",true,A.draw.bind(s,p,2))
	return Look.begin(s,p,count,fairy,1,1,"shuffle","hand",true)

static func _swap_stone(s: GameState,p: int) -> Dictionary:
	var choices := {}
	if s.deck[p].is_empty(): return choices
	for i in s.stones[p].size():
		var serial := s.stone_id(p,i)
		if s.can_target_stone(p,serial,p):
			choices["法力石%d与我方卡组顶替换"%(i+1)] = _swap.bind(s,p,serial)
	return A.once(choices)

static func _swap(s: GameState,p: int,serial: int) -> void:
	# 804.4、804.8。保留法力区实例，不可提前透露未知卡顶或将同名牌互换。
	if not s.deck[p].is_empty(): s.replace_stone(p,serial,s.deck[p][0],"deck",0,p)
