extends RefCounted

## 103.2、209.6、409。传送器把抽牌改为选择一张己方公开移出牌。
## 自主抽牌、复数抽牌和「抽牌后选手牌」共用取牌入口。未作出的选择不冒充已抽到的牌。
const Units := preload("res://core/M1Units.gd")
const Rules := preload("res://core/EarlyRules.gd")
const Actions := preload("res://core/M23Actions.gd")
const StoneEntry := preload("res://core/PrintStoneEntry.gd")
const PAGE := 8

static func source(s: GameState,p: int) -> CardData:
	if not s.print_mode or s.is_game_over or s.current_phase==Enums.Phase.OPENING: return null
	for c: CardData in s.boards[p].magic_slots:
		if c and Units.key(c)=="M1-128" and Rules.magic_active(s,c): return c
	return null

static func arrive(s: GameState,p: int,c: CardData) -> void:
	if s.deck[p].is_empty() or StoneEntry.deck_immune_to_magic_and_stones(s,p): return
	s.queue_card_event(p,c,_banish)

static func _banish(s: GameState,e: Dictionary) -> Dictionary:
	var p: int = e.owner_id
	if s.deck[p].is_empty() or StoneEntry.deck_immune_to_magic_and_stones(s,p): return {}
	return {"时空传送器 · 移出全部%d张卡组牌" % s.deck[p].size():_empty.bind(s,p)}

static func _empty(s: GameState,p: int) -> void:
	# 整批转移后，逐张登记各自的移出触发。新发生的事件留给原队列继续结算。
	for c: CardData in s.deck[p].duplicate():
		if s.is_game_over or not s.move_card_to_removed(p,c,"deck",0): break

static func _indices(s: GameState,p: int) -> Array[int]:
	var indices: Array[int] = []
	for i in s.removed[p].size():
		var c: CardData = s.removed[p][i]
		# 924.3。额外卡组牌回手会再次移出，不能作为可加入手牌的普通卡。
		if not c.is_extra_deck: indices.append(i)
	return indices

static func _take(s: GameState,p: int,i: int) -> CardData:
	var c: CardData = s.removed[p].pop_at(i)
	s.hand[p].append(c)
	s.refresh_print_effects()
	return c

## 单张且唯一可取时直接返回实际取得的牌。多选由原控制者作决定。
static func single(s: GameState,p: int,c: CardData) -> CardData:
	var indices := _indices(s,p)
	if indices.size()==1: return _take(s,p,indices[0])
	if indices.size()>1: _queue(s,p,c,1,false)
	return null

static func _queue(s: GameState,p: int,c: CardData,count: int,turn: bool) -> void:
	s.queue_card_event(p,c,_event,{"effect_kind":"automatic","portal_count":count,"turn_draw":turn})

static func batch(s: GameState,p: int,count: int) -> void:
	if count<=0: return
	var c := source(s,p)
	if not c:
		for i in count:
			if not s.draw_card(p): break
		return
	var indices := _indices(s,p)
	if indices.size()==1: _take(s,p,indices[0])
	elif indices.size()>1: _queue(s,p,c,count,false)

## 正常抽牌阶段保留 DRAW，取牌后再决定抽牌后优先权。
static func pending_turn(s: GameState,p: int) -> bool:
	var c := source(s,p)
	if not c: return false
	s.used["turn_draw_replaced"] = true
	if _indices(s,p).size()<=1: return false
	_queue(s,p,c,1,true)
	return true

static func _event(s: GameState,e: Dictionary) -> Dictionary:
	var after := s.finish_draw_step if e.turn_draw else Callable()
	var out := _choices(s,e.owner_id,e.portal_count,after)
	if out.is_empty() and e.turn_draw:
		return {"移出区没有可加入手牌的牌 · 继续":after}
	return out

static func sequence(s: GameState,p: int,count: int,after: Callable = Callable()) -> Dictionary:
	if s.is_game_over or count<=0: return {}
	if source(s,p):
		return _choices(s,p,count,after)
	for i in count:
		if not s.draw_card(p): return {}
	return PrintDuel.resolve(after) if after.is_valid() else {}

## 先按区中顺序分页，再列具体印号。每页最多八张，不必在长清单里逐张滚动。
static func _choices(s: GameState,p: int,left: int,after: Callable,page: int = -1) -> Dictionary:
	if s.is_game_over: return {}
	var out := {}
	var indices := _indices(s,p)
	if page<0 and indices.size()>PAGE:
		for i in range(0,indices.size(),PAGE):
			var end := mini(i+PAGE,indices.size())
			var first: CardData = s.removed[p][indices[i]]
			var last: CardData = s.removed[p][indices[end-1]]
			var header := "移出区%d–%d · %s 至 %s" % [indices[i]+1,indices[end-1]+1,first.card_name,last.card_name]
			out[header] = _choices.bind(s,p,left,after,i)
		return Actions.once(out)
	var start := maxi(0,page)
	for j in range(start,mini(indices.size(),start+PAGE)):
		var i := indices[j]
		var c: CardData = s.removed[p][i]
		var label := "移出区%d · %s（%s）加入手牌 · 还需%d张" % [i+1,c.card_name,c.id,left]
		out[label] = _select.bind(s,p,i,c,left,after)
	if page>=0: out["重选移出区页码"] = _choices.bind(s,p,left,after)
	return Actions.once(out)

static func _select(s: GameState,p: int,i: int,c: CardData,left: int,after: Callable) -> Dictionary:
	if s.is_game_over or i>=s.removed[p].size() or s.removed[p][i]!=c or c.is_extra_deck: return {}
	_take(s,p,i)
	if left>1: return _choices(s,p,left-1,after)
	return PrintDuel.resolve(after) if after.is_valid() else {}
