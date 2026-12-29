extends RefCounted

## 303.4、806–809、826。每一层选择只在确认发动或上一步结算后才构造。
## 检视不进公开记录。展示按实际卡顶次序列出。选出的同名卡依所在位置移出。
const Actions := preload("res://core/M23Actions.gd")

class LookWindow extends RefCounted:
	var state: GameState
	var player: int
	var cards: Array
	var eligible: Callable
	var rest: String
	var destination: String
	var minimum: int
	var maximum: int
	var enough: bool
	var chosen: int = 0
	var displayed: Array = []
	var revealed_all := false
	var order: Array[int] = []
	var then: Callable
	var after_selection: Callable

	func valid() -> bool:
		return not state.is_game_over and not state.deck_immune_to_effect(player) and cards == state.deck[player].slice(0,cards.size())

	func display(reveal: bool) -> Dictionary:
		if cards.is_empty(): return finish()
		if reveal:
			revealed_all = true
			displayed = cards.duplicate()
		var names := PackedStringArray()
		for c: CardData in cards: names.append(c.card_name)
		var title := ("展示 · " if reveal else "检视 · ")+"、".join(names)+" · 继续"
		return Actions.once({title: select.bind(self)})

	func select(_keep: RefCounted) -> Dictionary:
		if not valid(): return {}
		var choices := {}
		if chosen < maximum:
			for i in cards.size():
				var c: CardData = cards[i]
				if eligible.is_valid() and not eligible.call(c): continue
				var verb: String = {"show":"展示并加入手牌","hand":"检视 · 加入手牌","discard":"舍弃","stone":"检视 · 放入法力区","banish":"移出游戏"}[destination]
				var detail := "%s [%d]" % [c.card_name,i+1]
				var label := EffectChain.private_detail(verb,detail) if destination == "show" else "%s · %s" % [verb,detail]
				choices[label] = take.bind(i,self)
		if choices.is_empty(): return arrange()
		if chosen >= minimum: choices["结束选择 · 已选 %d 张" % chosen] = arrange.bind(self)
		return Actions.once(choices)

	func take(i: int,_keep: RefCounted) -> Dictionary:
		if not valid() or i < 0 or i >= cards.size(): return {}
		var c: CardData = cards[i]
		if eligible.is_valid() and not eligible.call(c): return {}
		var deck := state.deck[player]
		if destination == "banish":
			if not state.move_card_to_removed(player,c,"deck",i): return {}
			cards.remove_at(i)
			chosen += 1
			return select(self)
		deck.remove_at(i)
		cards.remove_at(i)
		if destination == "stone":
			state.add_stone(player,c,false,false,"deck")
		elif destination == "discard":
			# 已确认具体副本。舍弃入口按第一个同对象引用移除，先把本张置于首位。
			deck.push_front(c)
			if not state.discard_card(player,c,"deck"): return {}
		else:
			state.hand[player].append(c)
			if destination == "show" and not revealed_all:
				displayed.append(c)
				state.card_revealed.emit(player,c)
		chosen += 1
		return select(self)

	func arrange(_keep: RefCounted = null) -> Dictionary:
		if not valid(): return {}
		if rest not in ["top","bottom"] or cards.size() < 2: return finish()
		var choices := {}
		for i in cards.size():
			if i in order: continue
			var label := "检视 · 按从上到下顺序放回卡组%s · 第%d张 · %s [%d]" % [
				"顶" if rest == "top" else "底",order.size()+1,cards[i].card_name,i+1]
			choices[label] = order_card.bind(i,self)
		if choices.size() == 1: return PrintDuel.resolve(choices.values()[0])
		return Actions.once(choices) if not choices.is_empty() else finish()

	func order_card(i: int,_keep: RefCounted) -> Dictionary:
		if not valid() or i in order or i < 0 or i >= cards.size(): return {}
		order.append(i)
		return arrange()

	func finish() -> Dictionary:
		if not valid(): return {}
		var deck := state.deck[player]
		match rest:
			"shuffle": deck.shuffle()
			"top","bottom":
				if order.is_empty() and cards.size() == 1: order.append(0)
				if order.size() != cards.size(): return {}
				for i in order.size(): deck.pop_front()
				if rest == "top": order.reverse()
				for i in order:
					if rest == "top": deck.push_front(cards[i])
					else: deck.push_back(cards[i])
			"banish","discard": Actions.top(state,player,cards.size(),rest == "banish")
		for card: CardData in displayed: Actions.revealed(state,player,card)
		displayed.clear()
		if after_selection.is_valid(): return after_selection.call(chosen)
		if then.is_valid() and enough and chosen >= minimum and not state.is_game_over:
			return PrintDuel.resolve(then)
		return {}

## limit=-1 为全卡组。只有明确写「展示」的牌才在公开记录中出现；
## 832–833。「任意张」和「最多」均从一张起选。「可以」在检视前单独询问。
static func begin(s: GameState,p: int,limit: int,filter: Callable,minimum: int = 1,maximum: int = 1,
		rest: String = "shuffle",destination: String = "show",reveal: bool = false,after: Callable = Callable(),after_selection: Callable = Callable()) -> Dictionary:
	if s.is_game_over or s.deck_immune_to_effect(p): return {}
	var w := LookWindow.new()
	w.state = s
	w.player = p
	w.eligible = filter
	w.enough = limit < 0 or s.deck[p].size() >= limit
	w.cards = s.deck[p].slice(0,limit if limit >= 0 else s.deck[p].size())
	w.minimum = minimum
	w.maximum = maximum
	w.rest = rest
	w.destination = destination
	w.then = after
	w.after_selection = after_selection
	return w.display(reveal) if limit >= 0 else w.select(w)

static func optional(label: String,s: GameState,p: int,limit: int,filter: Callable,
		minimum: int = 1,maximum: int = 1,rest: String = "shuffle",destination: String = "show",
		reveal: bool = false,after: Callable = Callable()) -> Dictionary:
	return Actions.optional({label: begin.bind(s,p,limit,filter,minimum,maximum,rest,destination,reveal,after)})
