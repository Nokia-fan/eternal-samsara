extends RefCounted
## 102.3、303.2–5、826。公开的两个对象在入链前依次指定。
## 失去第二对象时仍结算第一段，第一段失败则禁止继续执行「然后」。
const R := preload("res://core/M23Effects.gd")
const S := preload("res://core/M23Spells.gd")
const A := preload("res://core/M23Actions.gd")
const Magic := preload("res://core/FieldMagic.gd")
const Field := preload("res://core/M23Field.gd")
const Events := preload("res://core/M23Events.gd")
const Marks := preload("res://core/FieldCounters.gd")
const IDS := ["M2-75","M2-78","M2-86","M2-90","M2-108","M2-121","M3-79","M3-83","M3-86","M3-94","M3-99","M3-110"]

static func choices(s: GameState,p: int,c: CardData) -> Dictionary:
	match R.sid(c):
		"M2-75": return _twister(s,p,c)
		"M2-78","M2-108": return _destroy(s,p,c)
		"M2-86":
			var after := Events.area_damage.bind(s,p,c,[1-p],2)
			return S.cast_options(s,p,c,S.Continuous.move_options(s,p,c,[1-p,p],after))
		"M2-90":
			var wood := func(u: UnitInstance) -> bool: return "木灵" in u.card_data.subtypes
			var targets := A.units(s,p,c,[p],"破坏我方木灵",A.destroy.bind(s),wood)
			var damage := func(q: int) -> void: A.hit(s,q,3,null,true)
			return _two(s,p,c,targets,A.players(s,p,"自然伤害3",damage))
		"M2-121":
			var take := func(e: Dictionary,m: Dictionary) -> bool: return Marks.remove(s,p,c,e,m)
			var five := func(u: UnitInstance) -> void: A.hit(s,u,5)
			var first := Marks.options(s,p,c,[p],"移除",take)
			return _two(s,p,c,first,A.units(s,p,c,[1-p],"火焰伤害5",five))
		"M3-79":
			var tribe := func(u: UnitInstance) -> bool: return "燧族" in u.card_data.subtypes
			return S.one_unit(s,p,c,[p],"破坏燧族，抽三张并治疗5点",_embers.bind(s,p),A.SPIRIT,tribe)
		"M3-83": return _abyss(s,p,c)
		"M3-86": return _feathers(s,p,c)
		"M3-94": return _crystal(s,p,c)
		"M3-99": return _mist(s,p,c)
		"M3-110":
			var limit := func(u: UnitInstance) -> bool: return u.field_total_cost() <= 4
			return S.one_unit(s,p,c,[1-p],"破坏战魂，按攻击力治疗",_river.bind(s,p),A.SPIRIT,limit)
	return {}

## 303.2、303.5、828.8.3。选择模式与公开目标。代替卡牌的指示物不可再承载水晶。
static func _crystal(s: GameState,p: int,c: CardData) -> Dictionary:
	var can_top := func(t: CardData) -> bool: return "水晶" in t.subtypes and s.can_move_grave(p,t,"deck",p)
	var top := func(t: CardData,i: int) -> void:
		s.graveyard[p].remove_at(i)
		s.deck[p].push_front(t)
	var options := A.pick(s,s.graveyard[p],"水晶移回卡组顶",top,can_top)
	for e: Dictionary in Field.entries(s,p,c,[1-p]):
		if e.kind == "unit" and not e.unit.accepts_counters(): continue
		if not Field._target(s,p,c,e,"field",-1,false): continue
		options["放置水晶指示物并抽一张牌 · "+e.label] = _mark.bind(s,p,c,e)
	return S.cast_options(s,p,c,options)

static func _mark(s: GameState,p: int,c: CardData,e: Dictionary) -> void:
	if Field._target(s,p,c,e,"field",-1,false) and Marks.add(s,e,"水晶"): A.draw(s,p)

static func _two(s: GameState,p: int,c: CardData,first: Dictionary,second: Dictionary,
		activated: bool = false) -> Dictionary:
	if second.is_empty(): return {}
	var options := {}
	for label: String in first:
		options[label] = EffectChain.preselect(_final.bind(s,p,c,first[label],second,activated))
	return options

static func _final(s: GameState,p: int,c: CardData,first: Callable,second: Dictionary,
		activated: bool) -> Dictionary:
	var options := {}
	for label: String in second:
		options[label] = _then.bind(first,second[label])
	return options if activated else S.cast_options(s,p,c,options)

static func _then(first: Callable,second: Callable) -> Dictionary:
	var done: Variant = first.call()
	if not done is bool or not done: return {}
	return PrintDuel.resolve(second)

static func _destroy_magic(s: GameState,p: int,c: CardData,sides: Array,activated: bool = false) -> Dictionary:
	var destroy := func(q: int,item: Dictionary) -> bool: return Magic.destroy_target(s,q,item,p,c,activated)
	return A.magics(s,p,c,sides,"破坏魔法",destroy)

static func chiron(s: GameState,u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	var c := u.card_data
	var magics := _destroy_magic(s,p,c,[p],true)
	return _two(s,p,c,magics,A.damage_choices(s,p,c,u,3,"物理伤害3"),true)

static func _destroy(s: GameState,p: int,c: CardData) -> Dictionary:
	var targets := _destroy_magic(s,p,c,[1-p,p])
	if R.sid(c) == "M2-108": targets.merge(A.units(s,p,c,[1-p,p],"破坏战魂",A.destroy.bind(s)))
	return S.cast_options(s,p,c,targets)

static func _twister(s: GameState,p: int,c: CardData) -> Dictionary:
	var fire := func(item: Dictionary) -> bool: return item.card.has_element(Enums.Element.FIRE)
	var magics := A.magics(s,p,c,[p],"火属性魔法移回手牌",A.bounce_magic.bind(s),fire)
	var targets := A.units(s,p,c,[1-p,p],"火焰伤害3，破坏时移出",_scorch.bind(s,p))
	return _two(s,p,c,magics,targets)

static func _scorch(u: UnitInstance,s: GameState,p: int) -> void:
	var hit := A.Damage.hit(s,u,3,null,false,true)
	# 839.2。给实际承受者施加伤害及破坏后的去向，仅战魂改为移出。
	A.Damage.apply_hit(s,hit.target,hit,null,false,p,_scorch_leave.bind(s,p,hit.target))

static func _scorch_leave(destroyed: bool,s: GameState,p: int,target: Variant) -> void:
	if not destroyed or not target is UnitInstance: return
	var actual: UnitInstance = target
	var destination := s.removed[actual.owner_id] if A.spirit(actual.card_data) else s.graveyard[actual.owner_id]
	A.Members.leave(s,actual,destination,null,true,false,p)

static func _embers(u: UnitInstance,s: GameState,p: int) -> void:
	if not A.destroy(u,s): return
	A.draw(s,p,3)
	s.heal_by_magic(p,5)

static func _river(u: UnitInstance,s: GameState,p: int) -> void:
	var ap := u.current_ap
	if A.destroy(u,s): s.heal_by_magic(p,ap)

static func _abyss(s: GameState,p: int,c: CardData) -> Dictionary:
	var movable := func(u: UnitInstance) -> bool: return A.movable(s,p,c,u)
	var banish := func(u: UnitInstance) -> void: A.Members.leave(s,u,s.removed[u.owner_id],null,false,false,p)
	var targets := A.units(s,p,c,[1-p,p],"移出战魂或载具",banish,movable,-1)
	var options := {}
	for label: String in targets:
		options[label] = _discard_abyss.bind(s,p,targets[label])
	return S.cast_options(s,p,c,options)

static func _discard_abyss(s: GameState,p: int,action: Callable) -> Dictionary:
	var black := func(card: CardData) -> bool: return "黑潮" in card.subtypes
	var follow := func() -> void:
		action.call()
		A.draw(s,p)
	return A.discard(s,p,black,follow)

static func _feathers(s: GameState,p: int,c: CardData) -> Dictionary:
	var movable := func(u: UnitInstance) -> bool: return A.movable(s,p,c,u)
	var targets := A.units(s,p,c,[1-p],"抽一张，移回手牌",A.bounce.bind(s,p,c),movable)
	var options := {}
	for label: String in targets:
		options[label] = _plume.bind(s,p,targets[label])
	return S.cast_options(s,p,c,options)

static func _plume(s: GameState,p: int,action: Callable) -> void:
	for u: UnitInstance in A.Members.all_units(s.boards[p]):
		if A.spirit(u.card_data,"羽系"):
			A.draw(s,p)
			if not s.is_game_over: action.call()
			return

## 405.2。黑雾诡计问的是对方战区里的魔法，普通魔法格不属于战区。
static func _mist(s: GameState,p: int,c: CardData) -> Dictionary:
	var targets := {}
	for entry: Dictionary in Magic.entries(s,1-p,true,c,true)+Magic.entries(s,p,true,c,false):
		if entry.zone != "enchant" or entry.host.owner_id != 1-p: continue
		var side: int = entry.attachment.owner_id
		var label := "破坏结界 · %s · %d %s"%[A.place_label(p,entry.host,s),entry.host.attached_enchantments.find(entry.attachment)+1,entry.card.card_name]
		targets[label] = _tear.bind(s,p,c,side,entry)
	for u: UnitInstance in A.Members.all_units(s.boards[1-p]):
		for i in u.attached_arms.size():
			var arm := u.attached_arms[i]
			if preload("res://core/G2Silo.gd").attachment_protected(s,arm): continue
			var label := "破坏武装 · %s · %d %s"%[A.place_label(p,u,s),i+1,arm.card.card_name]
			targets[label] = _break_arm.bind(s,p,c,u,arm)
	var options := {}
	for label: String in targets: options[label] = _costless_discard.bind(s,p,targets[label])
	return S.cast_options(s,p,c,options)

static func _costless_discard(s: GameState,p: int,action: Callable) -> Dictionary:
	# 此句没有「然后」。手牌作为非公开区域，空手时只略过不能执行的舍弃。
	if s.hand[p].is_empty(): return PrintDuel.resolve(action)
	return A.discard(s,p,Callable(),action)

static func _tear(s: GameState,p: int,c: CardData,side: int,item: Dictionary) -> void:
	if item.host.current_target().owner_id == 1-p: Magic.destroy_target(s,side,item,p,c)

static func _break_arm(s: GameState,p: int,_c: CardData,original: UnitInstance,arm: Dictionary) -> void:
	var host := original.current_target()
	if host.owner_id != 1-p or preload("res://core/G2Silo.gd").attachment_protected(s,arm): return
	var owner: int = arm.get("owner_id",host.owner_id)
	if Field.remove_arm(s,host,arm,s.graveyard[host.owner_id]):
		s.record_grave(owner,arm.card,"arm",true)
