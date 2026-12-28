extends RefCounted
## 303.2、826.4。选定公开对象才提交起动，移除指示物是效果的一部分。
## 槽位世代用于区分本回合重新进场的同名魔法。
const R := preload("res://core/M23Effects.gd")
const A := preload("res://core/M23Actions.gd")
const Act := preload("res://core/ActivatedEffect.gd")
const Marks := preload("res://core/FieldCounters.gd")
const IDS := ["M2-72","M2-79","M2-87","M2-91","M2-92","M2-102","M2-112","M2-113",
		"M3-75","M3-77","M3-82","M3-85","M3-91","M3-98","M3-109"]

static func handles(c: CardData) -> bool:
	return R.sid(c) in IDS

static func abilities(s: GameState,p: int,slot: int,c: CardData) -> Dictionary:
	var board := s.boards[p]
	if slot not in range(board.magic_slots.size()) or board.magic_slots[slot] != c or not s.has_priority(p): return {}
	var serial := board.magic_generation[slot]
	var present := func() -> bool:
		return board.magic_slots[slot] == c and board.magic_generation[slot] == serial and preload("res://core/EarlyRules.gd").magic_active(s,c)
	var key := "%s:%d:%d:%d"%[c.id,p,slot,serial]
	var options := {}
	match R.sid(c):
		"M2-102":
			var armor := A.units(s,p,c,[p],"再生 · 防御力上升",_regen)
			options = Act.wrap(s,p,key+":regen",armor,1,present)
			var advance := A.units(s,p,c,[p],"本回合得到进击",_advance)
			options.merge(Act.wrap(s,p,key+":advance",advance,1,present))
			return options
		"M3-75": options = _kung_fu(s,p,c)
		"M3-77":
			var entry := Marks.magic(s,p,slot)
			var has_counter := func() -> bool: return present.call() and not Marks.list(s,entry).is_empty()
			var index := 0
			for mark: Dictionary in Marks.list(s,entry):
				index += 1
				for u: UnitInstance in A.Members.all_units(board):
					if _blue(s,p,c,u):
						var label := "移除%s指示物 [%d] · +1/+1 · "%[mark.name,index]+A.place_label(p,u,s)
						options[label] = _fire.bind(s,p,c,entry,mark,u)
			return Act.wrap(s,p,key,options,5,has_counter)
		"M3-82": options = passengers(s,p,c)
		"M3-85": return preload("res://core/M23Protection.gd").atlantis(s,p,slot,c)
		"M3-91": options = move_options(s,p,c,[p])
		"M3-98":
			var machine := func(u: UnitInstance) -> bool: return "机械" in u.card_data.subtypes
			options = A.units(s,p,c,[p],"本回合得到先攻、进击",_snow,machine)
	return Act.wrap(s,p,key,options,1,present)

static func _regen(u: UnitInstance) -> void:
	var value := preload("res://core/EarlyCombat.gd").regeneration(u)
	if value > 0: A.boost(u,0,value)

static func _advance(u: UnitInstance) -> void:
	if not u.effects_suppressed_this_turn: u.temporary_attack_from_defense = true

static func _snow(u: UnitInstance) -> void:
	if not u.effects_suppressed_this_turn:
		u.temporary_first_strike = true
		_advance(u)

## 811.1–2。结算时同时读取原有修正，已受伤害不参与防御力修正。
static func _kung_fu(s: GameState,p: int,c: CardData) -> Dictionary:
	var options := {}
	var fighters: Array[UnitInstance] = []
	for u: UnitInstance in A.Members.all_units(s.boards[p]):
		if A.affects(s,p,c,u) and "武侠" in u.card_data.subtypes:
			for v: UnitInstance in fighters:
				var label := "互得战斗修正 · %s 和 %s"%[A.place_label(p,v,s),A.place_label(p,u,s)]
				options[label] = _learn.bind(s,p,c,v,u)
			fighters.append(u)
	return options

static func _learn(s: GameState,p: int,c: CardData,left: UnitInstance,right: UnitInstance) -> void:
	var first := left.current_target()
	var second := right.current_target()
	for u: UnitInstance in [first,second]:
		if u.owner_id != p or not A.affects(s,p,c,u) or "武侠" not in u.card_data.subtypes: return
	var first_delta := Vector2i(first.current_ap-first.card_data.attack_power,first.max_dp-first.card_data.defense_power)
	var second_delta := Vector2i(second.current_ap-second.card_data.attack_power,second.max_dp-second.card_data.defense_power)
	A.boost(first,second_delta.x,second_delta.y)
	A.boost(second,first_delta.x,first_delta.y)
	for u: UnitInstance in [first,second]:
		if A.face_up(s,u) and u.is_destroyed(): A.destroy(u,s)

static func _blue(s: GameState,p: int,c: CardData,u: UnitInstance) -> bool:
	return u.owner_id == p and "苍炎" in u.card_data.subtypes and A.affects(s,p,c,u)

static func _fire(s: GameState,p: int,c: CardData,entry: Dictionary,mark: Dictionary,unit: UnitInstance) -> void:
	if not Marks.remove(s,p,c,entry,mark): return
	var u := unit.current_target()
	if _blue(s,p,c,u): A.boost(u,1,1)

## 918.1、919。灵石在法力区亦有效。结界状态由乘员实例标识，解放后带走它本身的修正。
static func passengers(s: GameState,p: int,c: CardData) -> Dictionary:
	var options := {}
	for host: UnitInstance in s.boards[p].face_up_units():
		if host.card_data.card_type != A.VEHICLE: continue
		for i in host.mounted_spirits.size():
			var rider := A.Groups.passenger(host,i)
			if A.affects(s,p,c,rider):
				var label := "%s · 乘员%d %s 本回合 +3/+3"%[A.place_label(p,host,s),i+1,rider.card_data.card_name]
				options[label] = _boost_rider.bind(s,p,c,rider)
	return options

static func _boost_rider(s: GameState,p: int,c: CardData,original: UnitInstance) -> void:
	var rider := original.current_target()
	if rider.owner_id != p or not A.affects(s,p,c,rider): return
	for host: UnitInstance in s.boards[p].face_up_units():
		if host.card_data.card_type != A.VEHICLE: continue
		for i in host.mounted_spirits.size():
			if A.Groups.passenger(host,i) == rider:
				A.boost(rider,3,3)
				return

static func move_options(s: GameState,p: int,c: CardData,sides: Array,after: Callable = Callable()) -> Dictionary:
	var options := {}
	for q: int in sides:
		for u: UnitInstance in s.boards[q].face_up_units():
			if not A.affects(s,p,c,u) or not A.movable(s,p,c,u): continue
			var zone := Enums.ZoneType.DEFENSE_ZONE if u.current_zone == A.ATK else Enums.ZoneType.ATTACK_ZONE
			for i in 3:
				if s.boards[q].is_slot_empty(zone,i):
					var label := "%s · 移动至%s%d"%[A.place_label(p,u,s),"攻" if zone == A.ATK else "防",i+1]
					options[label] = _move.bind(s,p,c,u,zone,i,q,after)
	return options

static func _move(s: GameState,p: int,c: CardData,original: UnitInstance,zone: Enums.ZoneType,i: int,q: int,after: Callable) -> void:
	var u := original.current_target()
	if u.owner_id == q and A.affects(s,p,c,u) and A.movable(s,p,c,u):
		if s.move_unit(u,zone,i) and after.is_valid(): after.call()
