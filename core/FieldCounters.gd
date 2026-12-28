extends RefCounted

## 206.1.d、804.5/7、828。每一枚指示物都隶属于一件场上实物，查询返回副本。
## 指定指示物本身不同时指定宿主。代替卡牌指示物也是卡牌，需要复核其免疫。
const A := preload("res://core/M23Actions.gd")
const Field := preload("res://core/M23Field.gd")

static func store_stone(s: GameState,p: int,serial: int,counters: Array) -> void:
	if s.stone_index(p,serial) < 0: return
	if counters.is_empty(): s.stone_marks.erase(serial)
	else: s.stone_marks[serial] = counters.duplicate(true)

static func take_stone(s: GameState,p: int,serial: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if s.stone_index(p,serial) >= 0 and s.stone_marks.has(serial):
		out.assign(s.stone_marks[serial])
		s.stone_marks.erase(serial)
	return out

static func magic(s: GameState,p: int,slot: int) -> Dictionary:
	var b := s.boards[p]
	var c: CardData = b.magic_slots[slot]
	var item := {"zone":"magic","index":slot,"generation":b.magic_generation[slot],"card":c}
	return {"kind":"magic","side":p,"item":item,"card":c}

static func _native(c: CardData) -> String:
	if c.id == "S3-04": return "灵能"
	if A.Rules.sid(c) == "M3-77": return "霜火"
	return ""

static func present(s: GameState,e: Dictionary) -> bool:
	var b := s.boards[e.side]
	match e.kind:
		"stone": return s.stone_index(e.side,e.serial) >= 0
		"formation": return b.formation_slot == e.card and b.formation_generation == e.serial
		"magic":
			if e.item.zone == "magic":
				return b.magic_slots[e.item.index] == e.card and b.magic_generation[e.item.index] == e.item.generation
			var host: UnitInstance = e.item.host.current_target()
			if not A.face_up(s,host): return false
			for attached: Dictionary in host.attached_enchantments:
				if is_same(attached,e.item.attachment): return attached.owner_id == e.side
		"unit","arm":
			var host: UnitInstance = e.unit.current_target()
			if host.owner_id != e.side or not A.face_up(s,host): return false
			if e.kind == "unit": return true
			for item: Dictionary in host.attached_arms:
				if is_same(item,e.arm): return true
	return false

static func list(s: GameState,e: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not present(s,e): return out
	var b := s.boards[e.side]
	match e.kind:
		"unit":
			var u: UnitInstance = e.unit.current_target()
			if u.card_data.id.begins_with("TOKEN-"):
				out.append({"name":u.card_data.card_name,"token":true,"serial":0,"ap":0,"dp":0})
				return out
			return u.counter_list()
		"arm": out.assign(e.arm.get("marks",[]))
		"formation": out.assign(b.formation_marks)
		"stone": out.assign(s.stone_marks.get(e.serial,[]))
		"magic":
			if e.item.zone == "enchant":
				out.assign(e.item.attachment.get("marks",[]))
			else:
				out.assign(b.magic_marks.get(e.item.index,[]))
				# 旧练习局可直接恢复原生指示物总数，不为读取而改盘。
				var native := _native(e.card)
				if not native.is_empty():
					var delta: int = b.magic_counters.get(e.item.index,0)
					for mark: Dictionary in out:
						if mark.name == native: delta -= 1
					for i in delta:
						out.append({"name":native,"serial":i+1,"ap":0,"dp":0})
	return out.duplicate(true)

static func _write(s: GameState,e: Dictionary,marks: Array[Dictionary]) -> void:
	var b := s.boards[e.side]
	match e.kind:
		"arm": e.arm.marks = marks
		"formation": b.formation_marks = marks
		"stone": store_stone(s,e.side,e.serial,marks)
		"magic":
			if e.item.zone == "enchant":
				e.item.attachment.marks = marks
			else:
				b.magic_marks[e.item.index] = marks
				var native := _native(e.card)
				if native.is_empty(): return
				var n := 0
				for mark: Dictionary in marks:
					if mark.name == native: n += 1
				if n == 0: b.magic_counters.erase(e.item.index)
				else: b.magic_counters[e.item.index] = n

static func add(s: GameState,e: Dictionary,title: String) -> bool:
	if title.is_empty() or not present(s,e): return false
	if e.kind == "unit":
		var u: UnitInstance = e.unit.current_target()
		if not u.accepts_counters(): return false
		u.add_named_counter(title)
	else:
		var marks := list(s,e)
		marks.append({"name":title,"serial":s.next_field_mark,"ap":0,"dp":0})
		s.next_field_mark -= 1
		_write(s,e,marks)
	return true

## 兼容早期魔法的同名计数。消耗一枚后重新响应放置的不能继承旧的序号。
static func spend_magic(s: GameState,p: int,slot: int,title: String,amount: int) -> bool:
	var e := magic(s,p,slot)
	var marks := list(s,e)
	for i in range(marks.size()-1,-1,-1):
		if amount <= 0: break
		if marks[i].name == title:
			marks.remove_at(i)
			amount -= 1
	if amount > 0: return false
	_write(s,e,marks)
	return true

static func options(s: GameState,p: int,c: CardData,sides: Array,title: String,action: Callable,
		only_name: String = "") -> Dictionary:
	var out := {}
	for entry: Dictionary in Field.entries(s,p,c,sides,"field",false):
		var number := 0
		for mark: Dictionary in list(s,entry):
			number += 1
			if not only_name.is_empty() and mark.name != only_name: continue
			if mark.get("token",false) and not A.affects(s,p,c,entry.unit,-1): continue
			var label := "%s · %s · %s指示物 [%d]"%[title,entry.label,mark.name,number]
			out[label] = action.bind(entry,mark)
	return out

static func _same(a: Dictionary,b: Dictionary) -> bool:
	return a.serial == b.serial and a.name == b.name and a.get("origin") == b.get("origin")

## 206.1.d、804.5。指定一枚之后，战魂可转为石或武装卡。只有仍在场上的
## 那一枚跟随移动。卡牌指示物及旧局的原生计数没有跨宿主序号，仍按原实体。
static func locate(s: GameState,p: int,c: CardData,entry: Dictionary,mark: Dictionary) -> Dictionary:
	for current: Dictionary in list(s,entry):
		if _same(current,mark): return entry
	if not mark.has("origin") and mark.serial >= 0: return {}
	for other: Dictionary in Field.entries(s,p,c,[0,1],"field",false):
		for current: Dictionary in list(s,other):
			if _same(current,mark): return other
	return {}

static func remove(s: GameState,p: int,c: CardData,entry: Dictionary,mark: Dictionary) -> bool:
	if s.is_game_over: return false
	entry = locate(s,p,c,entry,mark)
	if entry.is_empty(): return false
	var marks := list(s,entry)
	for i in marks.size():
		if not _same(marks[i],mark): continue
		if entry.kind == "unit":
			var u: UnitInstance = entry.unit.current_target()
			if mark.get("token",false):
				if not A.affects(s,p,c,u,-1): return false
				return A.Members.leave(s,u,s.removed[entry.side],null,false,false,p)
			if not u.remove_counter(mark.serial): return false
			if u.is_destroyed(): A.Members.leave(s,u,s.graveyard[entry.side],null,true,false,p)
			s.refresh_print_effects()
		else:
			marks.remove_at(i)
			_write(s,entry,marks)
		return true
	return false
