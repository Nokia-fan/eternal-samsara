extends RefCounted

const Units := preload("res://core/M1Units.gd")
const Activation := preload("res://core/ActivatedEffect.gd")
const PRINT := "GT-30"
const VEHICLE := Enums.CardType.VEHICLE
const WATER := Enums.Element.WATER

static func options(s: GameState,u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	var label := "从手牌放置水属性载具 · 支付通常法力费用"
	return Activation.wrap(s,p,"endeavour:%d" % u.get_instance_id(),{label:_hand_choices.bind(s,p)},1,_ready.bind(s,p,u),Callable(),u)

static func _ready(s: GameState,p: int,u: UnitInstance) -> bool:
	return Units.active(s,u) and u.owner_id == p and u.card_data.id == PRINT and not _hand_choices(s,p).is_empty()

static func _hand_choices(s: GameState,p: int) -> Dictionary:
	var out := {}
	for i in s.hand[p].size():
		var c: CardData = s.hand[p][i]
		if _positions(s,p,c,i).is_empty(): continue
		var label := EffectChain.private_detail("选择手牌第%d张" % (i+1),c.card_name)
		out[label] = _positions.bind(s,p,c,i)
	return out

static func _positions(s: GameState,p: int,c: CardData,index: int) -> Dictionary:
	if c.card_type != VEHICLE or not c.has_element(WATER) or not s.can_pay_hand(p,c): return {}
	var options := PrintDuel.placement_options(s,p,c,s.hand[p],false,Callable(),index)
	for label: String in options:
		options[label] = _place.bind(s,p,c,options[label])
	return options

static func _place(s: GameState,p: int,c: CardData,action: Callable) -> Dictionary:
	if not s.can_pay_hand(p,c): return {}
	return PrintDuel.resolve(action)
