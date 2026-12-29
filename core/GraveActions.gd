extends RefCounted

## 209.3、303、304。墓地中的起动式效果也必须让双方响应。保留来源副本，
## 不把后续选择交给当前回合玩家，也不把具体手牌写进公开连锁。
const SEA := "M12-02"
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
	return c != null and origin == "graveyard" and c.id == SEA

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
		if state.used.has(ctx.usage) or not ctx._ready(): continue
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
		SEA: return _sea_options()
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
