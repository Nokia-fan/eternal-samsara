extends RefCounted

## 303.4、406、809。检视时仅给操作者看完整名单，需展示的那张才会写入公开日志。
## 同名副本按检视时的位置选择。旧按钮不能为下一张重复操作。
enum Rest { SHUFFLE, TOP_OR_BOTTOM, TOP }

class Order extends RefCounted:
	var state: GameState
	var owner: int
	var pending: Array
	var mode: Rest
	var version := 0

	func options() -> Dictionary:
		var choices := {}
		for i in pending.size():
			var detail := "%d · %s" % [i+1,pending[i].card_name]
			choices[EffectChain.private_detail("放回卡组顶",detail)] = _place.bind(self,version,i,true)
			if mode == Rest.TOP_OR_BOTTOM:
				choices[EffectChain.private_detail("放回卡组底",detail)] = _place.bind(self,version,i,false)
		return choices

	func _place(_keep: RefCounted, expected: int, i: int, top: bool) -> Dictionary:
		if version != expected or i < 0 or i >= pending.size() or state.is_game_over: return {}
		version += 1
		var card: CardData = pending[i]
		pending.remove_at(i)
		if top: state.deck[owner].push_front(card)
		else: state.deck[owner].push_back(card)
		return options()

static func order(s: GameState, p: int, cards: Array, mode: Rest) -> Dictionary:
	if cards.is_empty(): return {}
	var action := Order.new()
	action.state = s
	action.owner = p
	action.pending = cards.duplicate()
	action.mode = mode
	return action.options()

## 从牌顶取一张符合特征的卡牌。即使没有命中，也按原印的洗牌或重排指示结算。
static func one(s: GameState, p: int, count: int, tag: String, rest: Rest, spirit_only: bool = false) -> Dictionary:
	if s.deck_immune_to_effect(p): return {}
	var top := s.deck[p].slice(0,count)
	if top.is_empty(): return {}
	var names := PackedStringArray()
	for i in top.size(): names.append("%d.%s" % [i+1,top[i].card_name])
	var detail := "、".join(names)
	var choices := {}
	var step := {"done":false}
	for i in top.size():
		var c: CardData = top[i]
		if tag not in c.subtypes or (spirit_only and c.card_type != Enums.CardType.BATTLE_SPIRIT): continue
		var title := "展示并加入手牌 · %s" % c.card_name
		choices[EffectChain.private_detail(title,"第%d张 · " % (i+1) + detail)] = _take.bind(s,p,top,i,rest,step)
	if choices.is_empty():
		var action := "检视结束并洗牌" if rest == Rest.SHUFFLE else "检视结束，重排余牌"
		choices[EffectChain.private_detail(action,"没有符合条件的%s卡 · %s" % [tag,detail])] = _take.bind(s,p,top,-1,rest,step)
	return choices

static func _take(s: GameState, p: int, top: Array, index: int, mode: Rest, step: Dictionary) -> Dictionary:
	if s.deck_immune_to_effect(p) or s.is_game_over or step.done or s.deck[p].slice(0,top.size()) != top: return {}
	step.done = true
	if index >= 0:
		s.hand[p].append(top[index])
		s.deck[p].remove_at(index)
	if mode == Rest.SHUFFLE:
		s.deck[p].shuffle()
		return PrintDuel._shown_card_rules(s,p,top[index]) if index >= 0 else {}
	var remaining := top.duplicate()
	if index >= 0: remaining.remove_at(index)
	for i in remaining.size(): s.deck[p].pop_front()
	return order(s,p,remaining,mode)
