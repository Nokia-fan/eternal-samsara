extends RefCounted

## 303.2、303.4、818、826。明确费用及公开区域目标后才入链。放置触发另排队。
const Units := preload("res://core/M1Units.gd")
const Groups := preload("res://core/VehicleGroups.gd")
const Inspect := preload("res://core/M23Look.gd")
const StoneEntry := preload("res://core/PrintStoneEntry.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const IDS := ["M1-101","M1-107","M1-108"]

static func choices(s: GameState,p: int,c: CardData,preferred: UnitInstance = null) -> Dictionary:
	match Units.key(c):
		"M1-101": return _kindle(s,p,c,preferred)
		"M1-107": return _mist(s,p,c,preferred)
		"M1-108":
			if s.deck[p].is_empty() or StoneEntry.deck_immune_to_magic_and_stones(s,p): return {}
			return {"检视卡组顶五张 · 展示黑潮卡加入手牌后洗牌":PrintDuel.M1Spells.cast.bind(s,p,c,_tide.bind(s,p))}
	return {}

static func _targets(s: GameState,p: int,c: CardData,preferred: UnitInstance) -> Array[UnitInstance]:
	var candidates: Array[UnitInstance] = []
	for side: int in [1-p,p]:
		for u: UnitInstance in Units.all_units(s.boards[side]):
			if preferred and preferred != u: continue
			if u.card_data.card_type == SPIRIT and Units.targetable(s,p,c,u): candidates.append(u)
	return candidates

## 墓地燧族须恰为 X 费。战区也允许燧族载具，不能以墓地魔法占据战位。
static func _kindle(s: GameState,p: int,c: CardData,preferred: UnitInstance) -> Dictionary:
	var out := {}
	if _targets(s,p,c,preferred).is_empty(): return out
	for i in s.graveyard[p].size():
		var dead: CardData = s.graveyard[p][i]
		if "燧族" not in dead.subtypes or not s.boards[p].allows_unit(dead): continue
		if not s.can_move_grave(p,dead,"field",p) or not s.can_pay_hand(p,c,dead.total_cost): continue
		for z: Enums.ZoneType in [ATK,DEF]:
			for slot in 3:
				if not s.boards[p].is_slot_empty(z,slot): continue
				var title := "X=%d · 墓地%d %s → %s区%d" % [dead.total_cost,i+1,dead.card_name,"攻击" if z==ATK else "防守",slot+1]
				out[title] = EffectChain.preselect(_hits.bind(s,p,c,dead,i,z,slot,title,preferred))
	return out

static func _hits(s: GameState,p: int,c: CardData,dead: CardData,index: int,z: Enums.ZoneType,slot: int,title: String,preferred: UnitInstance) -> Dictionary:
	var out := {}
	var x := dead.total_cost
	if not PrintDuel.Spells.legal(s,p,c) or not s.can_pay_hand(p,c,x): return out
	if Units.index_of(s.graveyard[p],dead,index) < 0 or not s.can_move_grave(p,dead,"field",p): return out
	if not s.boards[p].allows_unit(dead) or not s.boards[p].is_slot_empty(z,slot): return out
	for u: UnitInstance in _targets(s,p,c,preferred):
		var label := "%s · %s受%d点火焰伤害" % [title,Units.label(p,u),x]
		var effect := _revive.bind(s,p,c,dead,index,z,slot,u,x)
		out[label] = EffectChain.with_x(x,cast_x.bind(s,p,c,x,effect))
	return out

static func cast_x(s: GameState,p: int,c: CardData,x: int,effect: Callable) -> Dictionary:
	if not s.effect_chain.is_resolving and not s.can_pay_hand(p,c,x): return {}
	return PrintDuel.M1Spells.cast(s,p,c,effect)

static func _revive(s: GameState,p: int,c: CardData,dead: CardData,index: int,z: Enums.ZoneType,slot: int,u: UnitInstance,x: int) -> Dictionary:
	var i := Units.index_of(s.graveyard[p],dead,index)
	if i < 0 or dead.total_cost != x or "燧族" not in dead.subtypes: return {}
	return PrintDuel._place_by_effect(s,p,dead,s.graveyard[p],z,slot,false,_hit.bind(s,p,c,u,x),-1,i)

static func _hit(s: GameState,p: int,c: CardData,u: UnitInstance,x: int) -> void:
	var target := u.current_target()
	if target and target.card_data.card_type == SPIRIT:
		PrintDuel.M1Spells.Quick.strike(s,p,c,target,x)

static func _can_mount(s: GameState,p: int,c: CardData,dead: CardData,host: UnitInstance) -> bool:
	if not host or host.owner_id != p or "鲨齿" not in dead.subtypes or dead.card_type != SPIRIT: return false
	return s.can_move_grave(p,dead,"field",p) and Units.targetable(s,p,c,host) and Groups.can_attach(s,host,dead)

## 结界的实物是战魂。鬼雾本身在结算后送墓，不占持续魔法位。
static func _mist(s: GameState,p: int,c: CardData,preferred: UnitInstance) -> Dictionary:
	var out := {}
	for i in s.graveyard[p].size():
		var dead: CardData = s.graveyard[p][i]
		for host: UnitInstance in s.boards[p].face_up_units():
			if preferred and preferred != host: continue
			if not _can_mount(s,p,c,dead,host): continue
			var label := "墓地%d %s结界于%s，然后抽一张" % [i+1,dead.card_name,Units.label(p,host)]
			out[label] = PrintDuel.M1Spells.cast.bind(s,p,c,_mount.bind(s,p,c,dead,i,host))
	return out

static func _mount(s: GameState,p: int,c: CardData,dead: CardData,index: int,host: UnitInstance) -> void:
	var i := Units.index_of(s.graveyard[p],dead,index)
	var vehicle := host.current_target()
	if i < 0 or not _can_mount(s,p,c,dead,vehicle): return
	if not Groups.attach(s,vehicle,dead): return
	s.graveyard[p].remove_at(i)
	var rider := Groups.passenger(vehicle,vehicle.mounted_spirits.size()-1)
	PrintDuel.queue_placement_entry(s,rider,GameState.Packs.M23.grave_muted(s))
	s.draw_card(p)

static func _black_tide(c: CardData) -> bool:
	return "黑潮" in c.subtypes

static func _tide(s: GameState,p: int) -> Dictionary:
	if StoneEntry.deck_immune_to_magic_and_stones(s,p): return {}
	return Inspect.begin(s,p,5,_black_tide,1,5,"shuffle","show")
