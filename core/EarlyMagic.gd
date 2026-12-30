extends RefCounted
## 405.2。结界的起动属于魔法本身。同一基础卡上的同名魔法各自计算次数。
const R := preload("res://core/EarlyRules.gd")
const Magic := preload("res://core/FieldMagic.gd")
const Search := preload("res://core/EarlySearch.gd")
const Activated := preload("res://core/ActivatedEffect.gd")
const SLOT_ACTIVATIONS := ["DF-83","FH-108","MR-98"]

static func slot(s: GameState,p: int,idx: int,c: CardData) -> Dictionary:
	for item: Dictionary in Magic.entries(s,p,false):
		if item.zone == "magic" and item.index == idx and item.card == c:
			var out := {}
			var options := _choices(s,p,item)
			for title: String in options: out["魔法区 #%d · %s" % [idx+1,title]] = options[title]
			return out
	return {}

static func attached(s: GameState,p: int,host: UnitInstance = null,c: CardData = null) -> Dictionary:
	var out := {}
	if host and host.attached_enchantments.is_empty() and host.mounted_spirits.is_empty(): return out
	for item: Dictionary in Magic.entries(s,p,false):
		if item.zone != "enchant" or item.card.id not in (["G1-79","DF-83"] + preload("res://core/JourneyRelics.gd").ATTACHED): continue
		if host and item.host != host and preload("res://core/EarlyAuras.gd").base_of(s,item.host) != host: continue
		if c and c != item.card: continue
		var options := _choices(s,p,item)
		for title: String in options:
			var activation := (options[title] as Callable).get_object() as Activated
			activation.magic_source = item.card
			activation.magic_entry = item
			out[item.label+" · "+title] = options[title]
	return out

static func _choices(s: GameState,p: int,item: Dictionary) -> Dictionary:
	var c: CardData = item.card
	if not R.magic_active(s,c) or preload("res://core/JourneyCharacters.gd").item_muted(s,p,item): return {}
	if c.id in preload("res://core/JourneyRelics.gd").ATTACHED: return preload("res://core/JourneyRelics.gd").attached(s,p,c,item)
	var options := {}
	match c.id:
		"G1-18","G1-80","S2-05":
			var action := "抽二张牌" if c.id == "G1-18" else "抽一张牌"
			if c.id == "G1-80": action = "英灵和圆桌骑士本回合不能成为对方魔法的对象"
			options["破坏%s · %s" % [c.card_name,action]] = _sacrifice.bind(s,p,item)
		"G1-79":
			for u: UnitInstance in R.field_units(s,p,c,[1-p,p]):
				options["2点物理伤害 · "+R.label(p,u)] = _scratch.bind(s,p,item,u)
		"DF-83":
			for u: UnitInstance in R.field_units(s,p,c,[p],true):
				if u.has_element(Enums.Element.WATER):
					options["移出护封壁 · 移回卡组顶 · "+R.label(p,u)] = _ice_wall.bind(s,p,item,u)
		"FH-108":
			var target := _terror_target(s,p,c)
			if target: options["破坏恐惧 · 移回手牌 · "+R.label(p,target)] = _terror.bind(s,p,item,s.pending_combat,target)
		"S3-04":
			if _counters(s,p) >= 3:
				options["移除三个灵能指示物 · 检视顶七张选座天使"] = _search.bind(s,p)
		"MR-98":
			if s.hand[p].size() >= 2:
				options["招妖幡 · 舍弃两张手牌，然后检视卡组放置妖精"] = _discard_fairies.bind(s,p)
	return R.activated(s,p,c,null,item,options)

## L095。舍弃在起动效果内结算，先后选择两张实体手牌。检视不向对手公开未选卡。
static func _discard_fairies(s: GameState,p: int) -> Dictionary:
	const Actions := preload("res://core/M23Actions.gd")
	if s.hand[p].size() < 2: return {}
	var second := Actions.discard.bind(s,p,Callable(),_fairies.bind(s,p,2))
	return Actions.discard(s,p,Callable(),second)

static func _fairies(s: GameState,p: int,left: int) -> Dictionary:
	if preload("res://core/PrintStoneEntry.gd").deck_immune_to_magic_and_stones(s,p): return {}
	var out := {}
	if left > 0:
		for i in s.deck[p].size():
			var c: CardData = s.deck[p][i]
			if c.card_type != R.SPIRIT or "妖精" not in c.subtypes or c.total_cost > s.stones[p].size(): continue
			var slots := PrintDuel.placement_options(s,p,c,s.deck[p],false,_fairies.bind(s,p,left-1),i)
			if not slots.is_empty():
				out["检视 · 第%d张妖精 · %s [%d]" % [3-left,c.card_name,i+1]] = _pick_fairy.bind(slots)
	if out.is_empty(): s.deck[p].shuffle()
	return preload("res://core/M23Actions.gd").once(out)

static func _pick_fairy(slots: Dictionary) -> Dictionary:
	return preload("res://core/M23Actions.gd").once(slots)

static func _ice_wall(s: GameState,p: int,item: Dictionary,old: UnitInstance) -> void:
	var target := old.current_target()
	if target.owner_id != p or not target.has_element(Enums.Element.WATER) or not R.target(s,p,item.card,target,true): return
	if Magic.banish(s,p,item): R.move(s,p,item.card,target,s.deck[target.true_owner()],true)

static func _terror_target(s: GameState,p: int,c: CardData) -> UnitInstance:
	if not s.has_valid_combat_target(): return null
	var target: UnitInstance = s.pending_combat.attacker if s.active_player_id != p else s.pending_combat.defender
	if not target or target.owner_id == p or not R.target(s,p,c,target,true): return null
	return target

static func _terror(s: GameState,p: int,item: Dictionary,combat: Dictionary,old: UnitInstance) -> void:
	var target := old.current_target()
	if not is_same(s.pending_combat,combat) or _terror_target(s,p,item.card) != target: return
	var bounce := _terror_bounce.bind(s,p,item.card,combat,target)
	Magic.destroy(s,p,item,true,p,true,bounce)

static func _terror_bounce(s: GameState,p: int,c: CardData,combat: Dictionary,old: UnitInstance) -> void:
	var target := old.current_target()
	if is_same(s.pending_combat,combat) and _terror_target(s,p,c) == target:
		R.move(s,p,c,target,s.hand[target.true_owner()])

static func _counters(s: GameState,p: int) -> int:
	var count := 0
	var board := s.boards[p]
	for idx: int in board.magic_counters:
		if board.magic_slots[idx] and board.magic_slots[idx].id == "S3-04": count += board.magic_counters[idx]
	return count

static func _search(s: GameState,p: int) -> Dictionary:
	if _counters(s,p) < 3: return {}
	var left := 3
	var board := s.boards[p]
	for idx: int in board.magic_counters.keys():
		if not board.magic_slots[idx] or board.magic_slots[idx].id != "S3-04": continue
		var amount := mini(left,board.magic_counters[idx])
		preload("res://core/FieldCounters.gd").spend_magic(s,p,idx,"灵能",amount)
		left -= amount
		if left == 0: break
	return Search.offer(s,p,"座天使",7,1)

static func _scratch(s: GameState,p: int,item: Dictionary,old: UnitInstance) -> void:
	var u := old.current_target()
	if not R.target(s,p,item.card,u): return
	var hit := DamageResolver.hit(s,u,2,null,false,true,false,{},true,false,item)
	if DamageResolver.apply_hit(s,u,hit): R.Members.leave(s,u,s.graveyard[u.owner_id],null,true,false,p)

static func _sacrifice(s: GameState,p: int,item: Dictionary) -> void:
	if not Magic.destroy(s,p,item,true): return
	if item.card.id != "G1-80":
		R.draw(s,p,2 if item.card.id == "G1-18" else 1)
		return
	for u: UnitInstance in preload("res://core/M1Units.gd").all_units(s.boards[p]):
		if _hero(u.card_data) and u.allows_effect(p,item.card): u.untargetable_magic = true
		for arm: Dictionary in u.attached_arms:
			if _hero(arm.card): arm["untargetable_magic"] = true

static func _hero(c: CardData) -> bool:
	return "英灵" in c.subtypes or "圆桌骑士" in c.subtypes
