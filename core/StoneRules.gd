extends RefCounted

## 209.5.d、700.1、918.1。仅处理玩家主动选择的灵石规则式效果。
## 使用者需要优先权，操作完成后不交换优先权，也不压入或清空已有连锁。
const MAPS := [
	"M8-66","M8-75","M8-81","M8-87","M9-65","M9-74","M9-78","M9-89",
	"M10-69","M10-83","M10-95","M11-66","M11-71","M12-83","M13-70","M14-66"
]
const SPIRIT := Enums.CardType.BATTLE_SPIRIT

class Command:
	extends RefCounted
	var effect: Callable
	var extend_targets := Callable()
	var completed := false

	func _init(action: Callable, more: Callable = Callable()) -> void:
		effect = action
		extend_targets = more

	func as_callable() -> Callable:
		return execute.bind(self)

	func execute(_command: RefCounted) -> Dictionary:
		if completed: return {}
		if extend_targets.is_valid(): return extend_targets.call()
		completed = true
		return PrintDuel.resolve(effect)

static func supported(c: CardData) -> bool:
	return c.id in MAPS or c.id in ["G2-100","M9-11"]

static func hint(s: GameState, p: int, c: CardData) -> String:
	if c.id in MAPS:
		return "需要对应法力、两张实体法力石、可放置的%s及空战位。" % c.card_name.get_slice("·",1)
	if c.id == "M9-11":
		return "需要 1 点水法力和一张可展示的星武装机战魂手牌。同一效果每回合两次，已用 %d 次。" % int(s.used.get(_key(p,c),0))
	if c.id == "G2-100":
		return "同一效果本回合已使用。" if s.used.has(_key(p,c)) else "需要己方场上有可回手的超极飞❤断。"
	return ""

static func _key(p: int, c: CardData) -> String:
	return "stone_rule_%d_%s" % [p,c.id]

static func _ready_for(s: GameState, p: int, serial: int, c: CardData, turn: int) -> bool:
	if not s.print_mode or not s.has_priority(p) or s.current_turn != turn: return false
	var index := s.stone_index(p,serial)
	if index < 0 or index >= s.mana_zone[p].size() or s.stones[p][index] != c: return false
	var m := s.available_mana(p)
	if c.id in MAPS:
		if s.stones[p].size() < 2 or s.mana_count(p) < 4: return false
		return c.primary_element == Enums.Element.NEUTRAL or m.count(c.primary_element) >= 2
	if c.id == "M9-11": return Enums.Element.WATER in m and int(s.used.get(_key(p,c),0)) < 2
	return c.id == "G2-100" and not s.used.has(_key(p,c))

static func choices(s: GameState, p: int, serial: int, c: CardData) -> Dictionary:
	var turn := s.current_turn
	if not _ready_for(s,p,serial,c,turn): return {}
	if c.id in MAPS: return _stone_choices(s,p,serial,c,turn)
	var out := {}
	if c.id == "M9-11":
		for cost: CardData in s.hand_for_stone(p):
			if cost.card_type != SPIRIT or "星武装机" not in cost.subtypes: continue
			var label := "展示 %s 回卡组底，抽一张牌" % cost.card_name
			out[label] = Command.new(_draw.bind(s,p,serial,c,turn,cost)).as_callable()
	elif c.id == "G2-100":
		return sword(s,p,c,null,serial)
	return out

static func _draw(s: GameState, p: int, serial: int, c: CardData, turn: int, cost: CardData) -> void:
	if not _ready_for(s,p,serial,c,turn) or cost not in s.hand_for_stone(p): return
	s.rule_action_resolved(p)
	s.used[_key(p,c)] = int(s.used.get(_key(p,c),0)) + 1
	s.hand[p].erase(cost)
	s.deck[p].append(cost)
	s.draw_card(p)

## 209.5、918.1。丝丝美未要求本身位于法力区。三个公开来源共用同一回合次数。
static func sword(s: GameState, p: int, c: CardData, unit: UnitInstance = null, serial: int = -1) -> Dictionary:
	if not _sword_ready(s,p,c,unit,serial,s.current_turn): return {}
	return s.with_effect_scope("rule",p,_sword_choices.bind(s,p,c,unit,serial),false,c)

static func _sword_ready(s: GameState, p: int, c: CardData, unit: UnitInstance, serial: int, turn: int) -> bool:
	if not s.print_mode or not s.has_priority(p) or turn != s.current_turn or c.id != "G2-100" or s.used.has(_key(p,c)): return false
	if serial >= 0: return _ready_for(s,p,serial,c,turn)
	if unit: return unit.card_data == c and unit.owner_id == p and preload("res://core/M1Units.gd").active(s,unit)
	return c in s.graveyard[p] and not GameState.Packs.M23.grave_muted(s)

static func _sword_choices(s: GameState, p: int, c: CardData, unit: UnitInstance, serial: int) -> Dictionary:
	var out := {}
	const Units := preload("res://core/M1Units.gd")
	for target: UnitInstance in Units.all_units(s.boards[p]):
		if not _can_return(s,p,c,target,serial >= 0): continue
		var action := _return.bind(s,p,serial,c,s.current_turn,unit,target)
		out[Units.label(p,target)+" · 移回手牌"] = Command.new(s.with_effect_scope.bind("rule",p,action,false,c)).as_callable()
	return out

static func _can_return(s: GameState, p: int, c: CardData, u: UnitInstance, stone: bool) -> bool:
	# G2-100 印作「超级飞❤断」，目标实卡 G2-106 题作「超极飞❤断」。
	return u.owner_id == p and u.card_data.id == "G2-106" and u.allows_effect(p,c,stone,"rule") \
		and not s.blocks_effect_move(u,p,c) and u in preload("res://core/M1Units.gd").all_units(s.boards[p])

static func _return(s: GameState, p: int, serial: int, c: CardData, turn: int, unit: UnitInstance, u: UnitInstance) -> Dictionary:
	if not _sword_ready(s,p,c,unit,serial,turn) or not _can_return(s,p,c,u,serial >= 0): return {}
	s.rule_action_resolved(p)
	s.used[_key(p,c)] = 1
	preload("res://core/M1Units.gd").leave(s,u,s.hand[p],null,false,false,p)
	return {}

## 601.6–7。先检验有可放置的同名战魂。非公开的牌库内容不写入选石菜单。
static func _placements(s: GameState, p: int, c: CardData) -> Dictionary:
	if s.deck_immune_to_effect(p,c): return {}
	var name := c.card_name.get_slice("·",1)
	var result := {}
	var seen := {}
	for target: CardData in s.deck[p]:
		if target.card_name != name or target.card_type != SPIRIT or seen.has(target.id): continue
		seen[target.id] = true
		var places := PrintDuel.placement_options(s,p,target,s.deck[p],false,s.deck[p].shuffle)
		for label: String in places:
			result[label+" · "+target.id] = places[label]
	return result

static func _stone_choices(s: GameState, p: int, serial: int, c: CardData, turn: int, first: int = -1) -> Dictionary:
	if not _ready_for(s,p,serial,c,turn) or _placements(s,p,c).is_empty(): return {}
	if first >= 0 and s.stone_index(p,first) < 0: return {}
	var out := {}
	for i in s.stones[p].size():
		var id := s.stone_id(p,i)
		if id == first: continue
		var stone: CardData = s.stones[p][i]
		var label := "第%s张 · 法力石%d %s" % ["一" if first < 0 else "二",i+1,stone.card_name]
		if first < 0:
			out[label] = Command.new(Callable(),_stone_choices.bind(s,p,serial,c,turn,id)).as_callable()
		else:
			out[label] = Command.new(_place.bind(s,p,serial,c,turn,first,id)).as_callable()
	return out

static func _place(s: GameState, p: int, serial: int, c: CardData, turn: int, first: int, second: int) -> Dictionary:
	if not _ready_for(s,p,serial,c,turn) or first == second: return {}
	if not s.can_target_stone(p,first,p) or not s.can_target_stone(p,second,p): return {}
	var places := _placements(s,p,c)
	if places.is_empty(): return {}
	s.rule_action_resolved(p)
	PrintDuel.Stones._destroy(s,p,first)
	PrintDuel.Stones._destroy(s,p,second)
	return places
