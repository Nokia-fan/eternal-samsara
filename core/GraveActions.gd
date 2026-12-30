extends RefCounted

## 209.3、303、304。墓地中的起动式效果也必须让双方响应。保留来源副本，
## 不把后续选择交给当前回合玩家，也不把具体手牌写进公开连锁。
const ZHAN := "M14-27"
const SEA := "M12-02"
const QUEEN := "M14-52"
const JEYA := "M8-39"
const ICE := "M12-14"
const PRINCE := "P2-50"
const Magic := preload("res://core/FieldMagic.gd")
const Units := preload("res://core/M1Units.gd")
const Actions := preload("res://core/M23Actions.gd")
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const Activation := preload("res://core/ActivatedEffect.gd")

var s: GameState
var p: int
var card: CardData
var zone: String
var pile: Array
var ordinal: int
var usage: String

static func handles(c: CardData,origin: String) -> bool:
	if c and c.id == ZHAN: return origin in ["graveyard","removed"]
	return c != null and origin == "graveyard" and c.id in [SEA,QUEEN,ICE,JEYA,PRINCE]

static func options(state: GameState,owner: int,c: CardData,origin: String,index: int) -> Dictionary:
	if not state.has_priority(owner): return {}
	var cards := state.graveyard[owner] if origin == "graveyard" else state.removed[owner]
	var out := {}
	var copies := cards.count(c)
	var n := 0
	for i in cards.size():
		if cards[i] != c: continue
		n += 1
		if index >= 0 and i != index: continue
		var ctx := new()
		ctx.s = state
		ctx.p = owner
		ctx.card = c
		ctx.zone = origin
		ctx.pile = cards
		ctx.ordinal = n
		ctx.usage = "pile_skill:%d:%s:%s:%d" % [owner,c.id,origin,n]
		if (c.id != PRINCE and state.used.has(ctx.usage)) or not ctx._ready(): continue
		var actions: Dictionary = ctx._choices()
		for label: String in actions:
			var prefix := "第%d张 · " % (i+1) if copies > 1 and index < 0 else ""
			out[prefix+label] = actions[label]
	return out

## 其他牌移出后同一张牌的绝对下标会变。按同印号出现顺序重新定位。
func _index() -> int:
	var n := 0
	for i in pile.size():
		if pile[i] == card:
			n += 1
			if n == ordinal: return i
	return -1

func _ready() -> bool:
	if _index() < 0 or not s.has_priority(p): return false
	if zone == "graveyard" and GameState.Packs.M23.grave_muted(s): return false
	match card.id:
		ZHAN: return zone == "removed" or s.can_move_grave(p,card,"deck",p)
		JEYA: return _exilable()
		PRINCE:
			return s.mana_count(p) >= 3 and s.mana_count(p,Enums.Element.LIGHT) >= 2 and _exilable() \
				and not _prince_places().is_empty()
		ICE: return not s.boards[p].has_card_name_containing("夜月共鸣") and not PrintDuel.placement_options(s,p,card,pile).is_empty()
		QUEEN: return not PrintDuel.placement_options(s,p,card,pile).is_empty()
		SEA:
			return not s.has_meta(_sea_key()) and s.mana_count(p) >= 5 and s.mana_count(p,Enums.Element.WATER) >= 2 \
				and PrintDuel.placement_options(s,p,card,pile).size() >= 2
	return false

func _bind(actions: Dictionary,valid: Callable,pay: Callable = Callable()) -> Dictionary:
	var wrapped := Activation.wrap(s,p,usage,actions,1,valid,pay)
	for action: Callable in wrapped.values():
		var act := action.get_object() as Activation
		act.pile_context = self
	return wrapped

func _choices() -> Dictionary:
	match card.id:
		ZHAN: return _zhan_options()
		SEA: return _sea_options()
		QUEEN: return _queen_options()
		ICE: return _ice_options()
		JEYA: return _bind({"从墓地移出婕亚":_exile},_ready)
		PRINCE:
			var action := preload("res://core/EarlyRules.gd").instant(_prince.bind(self))
			return {"移出哪吒三太子 · 放置威灵显赫大将军":action}
	return {}

func _sea_key() -> String:
	return "sea_commander_used_%d" % p

func _aqua(c: CardData,source: Array) -> bool:
	if c.card_type != SPIRIT or "水族" not in c.subtypes or c.card_name == card.card_name: return false
	return not PrintDuel.placement_options(s,p,c,source).is_empty()

func _sea_ready(target: CardData) -> bool:
	if not _ready(): return false
	if target: return _aqua(target,pile)
	for c: CardData in s.hand[p]:
		if _aqua(c,s.hand[p]): return true
	return false

func _sea_options() -> Dictionary:
	var out := {}
	if _sea_ready(null):
		out.merge(_bind({"复活海渊 · 从手牌放置水族":_raise_sea.bind(null)},_sea_ready.bind(null),_reserve_sea))
	var seen := {}
	for c: CardData in pile:
		if seen.has(c) or not _aqua(c,pile): continue
		seen[c] = true
		var label := "复活海渊 · 墓地水族 · %s（%s）" % [c.card_name,c.id]
		out.merge(_bind({label:_raise_sea.bind(c)},_sea_ready.bind(c),_reserve_sea))
	return out

func _reserve_sea() -> void:
	s.set_meta(_sea_key(),true)

func _raise_sea(target: CardData) -> Dictionary:
	var pos := _index()
	if pos < 0 or (target and not _aqua(target,pile)): return {}
	return PrintDuel.placement_options(s,p,card,pile,false,_second.bind(target,self),pos)

func _second(target: CardData,_keep: RefCounted) -> Dictionary:
	if target: return PrintDuel.placement_options(s,p,target,pile)
	var out := {}
	for i in s.hand[p].size():
		var c: CardData = s.hand[p][i]
		if not _aqua(c,s.hand[p]): continue
		var spots := PrintDuel.placement_options(s,p,c,s.hand[p],false,Callable(),i)
		for label: String in spots: out["手牌%d · %s" % [i+1,label]] = spots[label]
	return out

## 302.4、303.2、826.1。先选择要移出的魔法和零至两个破坏对象。
## 无箭头，结算时才移出。先后两次同名魔法进场由代次区分。
func _queen_options() -> Dictionary:
	var out := {}
	for entry: Dictionary in Magic.entries(s,p,false):
		if entry.card.magic_resist != 6: continue
		_add_spell(out,entry,"场上 · "+str(entry.label))
	for i in pile.size():
		var spell: CardData = pile[i]
		if Magic.is_spell(spell) and spell.magic_resist == 6:
			_add_spell(out,{"zone":"graveyard","card":spell,"index":i},"墓地%d · %s" % [i+1,spell.card_name])
	return out

func _add_spell(out: Dictionary,entry: Dictionary,label: String) -> void:
	var next := EffectChain.preselect(_pick_destruction.bind(entry,[]))
	out.merge(_bind({"移出"+label:next},_queen_ready.bind(entry)))

func _spell_present(entry: Dictionary) -> bool:
	if entry.zone == "graveyard":
		return entry.index < pile.size() and pile[entry.index] == entry.card and s.can_exile_grave(p,p) and s.can_move_grave(p,entry.card,"removed",p)
	return Magic.present(s,p,entry)

func _queen_ready(entry: Dictionary) -> bool:
	return _ready() and _spell_present(entry)

func _enemy(u: UnitInstance) -> bool:
	return u.owner_id == 1-p and Actions.face_up(s,u) and u.allows_effect(p,card,false,"activation")

func _pick_destruction(entry: Dictionary,selected: Array) -> Dictionary:
	var out := {}
	out["只复活 · 不破坏" if selected.is_empty() else "确认 · 只破坏一张"] = _revive.bind(entry,selected)
	for u: UnitInstance in Units.all_units(s.boards[1-p],true):
		if u in selected or not _enemy(u): continue
		var title := "破坏第%d张 · %s" % [selected.size()+1,Actions.place_label(p,u,s)]
		if selected.is_empty():
			out[title] = EffectChain.preselect(_pick_destruction.bind(entry,[u]))
		else:
			out[title] = _revive.bind(entry,selected+[u])
	return out

func _revive(entry: Dictionary,selected: Array) -> Dictionary:
	if not _spell_present(entry): return {}
	if entry.zone == "graveyard":
		if not s.move_card_to_removed(p,entry.card,"graveyard",entry.index): return {}
	elif not Magic.banish(s,p,entry): return {}
	var pos := _index()
	if pos < 0: return {}
	return PrintDuel.placement_options(s,p,card,pile,false,_destroy_selected.bind(selected,self),pos)

func _destroy_selected(selected: Array,_keep: RefCounted) -> void:
	for original: UnitInstance in selected:
		var u := original.current_target()
		if not s.is_game_over and _enemy(u):
			Units.leave(s,u,s.graveyard[1-p],null,true,false,p)

## 两张同印号可分别作为来源和材料。移出前后保留来源在墓地中的实际位置。
func _ice_options() -> Dictionary:
	var out := {}
	for origin: String in ["graveyard","extra"]:
		var src := pile if origin == "graveyard" else s.extra_deck[p]
		for i in src.size():
			var material: CardData = src[i]
			if not _ice_material(origin,material,i): continue
			var title := "移出%s%d · %s" % ["墓地" if origin == "graveyard" else "额外卡组",i+1,material.card_name]
			out.merge(_bind({title:_ice_raise.bind(origin,material,i)},_ice_ready.bind(origin,material,i)))
	return out

func _ice_material(origin: String,material: CardData,i: int) -> bool:
	if material.card_type != SPIRIT or "孤冰之拳" not in material.card_name: return false
	if origin == "extra": return i < s.extra_deck[p].size() and s.extra_deck[p][i] == material
	return i != _index() and i < pile.size() and pile[i] == material and s.can_exile_grave(p,p) and s.can_move_grave(p,material,"removed",p)

func _ice_ready(origin: String,material: CardData,i: int) -> bool:
	return _ready() and _ice_material(origin,material,i)

func _ice_raise(origin: String,material: CardData,i: int) -> Dictionary:
	if not _ice_material(origin,material,i): return {}
	var pos := _index()
	if not s.move_card_to_removed(p,material,origin,i): return {}
	if origin == "graveyard" and i < pos: pos -= 1
	if pos < 0 or s.boards[p].has_card_name_containing("夜月共鸣"): return {}
	return PrintDuel.placement_options(s,p,card,pile,false,Callable(),pos)

func _exilable() -> bool:
	return s.can_exile_grave(p,p) and s.can_move_grave(p,card,"removed",p)

func _exile() -> void:
	var pos := _index()
	if pos >= 0 and _exilable(): s.move_card_to_removed(p,card,"graveyard",pos)

func _prince(_keep: RefCounted) -> Dictionary:
	if not _ready() or not s.move_card_to_removed(p,card,"graveyard",_index()): return {}
	return _prince_places()

func _prince_places() -> Dictionary:
	var out := {}
	for origin: String in ["手牌","墓地"]:
		var source := s.hand[p] if origin == "手牌" else s.graveyard[p]
		for i in source.size():
			var target: CardData = source[i]
			if target.id != "P2-51": continue
			var spots := PrintDuel.placement_options(s,p,target,source,false,_prince_protect.bind(self),i)
			for label: String in spots: out["%s%d · %s" % [origin,i+1,label]] = spots[label]
	return out

func _prince_protect(_keep: RefCounted) -> void:
	for unit: UnitInstance in Units.all_units(s.boards[p]):
		if unit.card_data.card_type == SPIRIT and unit.field_total_cost() <= 4 and unit.allows_effect(p,card,false,"rule"):
			unit.temporary_enemy_activation_rule_immunity = true

static func jeya_field(s: GameState,u: UnitInstance) -> Dictionary:
	if s.blocks_effect_move(u,u.owner_id,u.card_data): return {}
	return Units.activation(s,u,"jeya",{"从战区移出婕亚":_field_exile.bind(s,u)})

static func _field_exile(s: GameState,original: UnitInstance) -> void:
	var u := original.current_target()
	if Actions.face_up(s,u) and not s.blocks_effect_move(u,u.owner_id,original.card_data):
		Units.leave(s,u,s.removed[u.owner_id])

func _zhan_options() -> Dictionary:
	var out := {}
	for board: BoardState in s.boards:
		for u: UnitInstance in board.face_up_units():
			if u.true_owner() != p or u.card_data.card_type != SPIRIT: continue
			for z: Enums.ZoneType in [Enums.ZoneType.ATTACK_ZONE,Enums.ZoneType.DEFENSE_ZONE]:
				for i in 3:
					if not _zhan_target(u,z,i): continue
					var label := "绽六 · %s → %s区%d" % [Units.label(p,u),"攻击" if z == Enums.ZoneType.ATTACK_ZONE else "防守",i+1]
					out.merge(_bind({label:_zhan_move.bind(u,z,i)},_zhan_valid.bind(u,z,i)))
	return out

func _zhan_valid(u: UnitInstance,z: Enums.ZoneType,i: int) -> bool:
	return _ready() and _zhan_target(u,z,i)

func _zhan_target(u: UnitInstance,z: Enums.ZoneType,i: int) -> bool:
	if not u or u.true_owner() != p or u.card_data.card_type != SPIRIT: return false
	if u not in s.boards[u.owner_id].face_up_units() or not Units.targetable(s,p,card,u,true): return false
	if not s.boards[p].is_slot_empty(z,i): return false
	return u.current_zone != z if u.owner_id == p else s.boards[p].allows_unit(u.card_data)

func _zhan_move(u: UnitInstance,z: Enums.ZoneType,i: int) -> Dictionary:
	var pos := _index()
	if pos < 0 or (zone == "graveyard" and not s.can_move_grave(p,card,"deck",p)): return {}
	# 该副本进入卡组即离开原区域。其后同印号副本及已入链命令一起前移。
	var prefix := "pile_skill:%d:%s:%s:" % [p,card.id,zone]
	for n in range(ordinal,pile.count(card)+1):
		s.used.erase(prefix+str(n))
		if s.used.has(prefix+str(n+1)): s.used[prefix+str(n)] = s.used[prefix+str(n+1)]
	for item: Dictionary in s.effect_chain.items:
		var queued := (item.effect as Callable).get_object() as Activation
		if not queued or not queued.pile_context: continue
		var ctx: Variant = queued.pile_context
		if ctx.p == p and ctx.card == card and ctx.zone == zone and ctx.ordinal > ordinal:
			ctx.ordinal -= 1
	pile.remove_at(pos)
	s.deck[p].append(card)
	u = u.current_target()
	if not _zhan_target(u,z,i): return {}
	if u.owner_id == p:
		if not s.move_unit(u,z,i): return {}
	else:
		var old_zone := u.current_zone
		s.boards[u.owner_id].remove_unit(old_zone,u.slot_index)
		u.owner_id = p
		s.boards[p].place_unit(u,z,i)
		s.zone_moved(u,old_zone)
	preload("res://core/ZhanCleanse.gd").clear(s,p,u)
	return {}
