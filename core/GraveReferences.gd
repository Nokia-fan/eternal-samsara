extends RefCounted

## 303.5、600.3。连续两次进入墓地的牌是两个区域对象。
## 只有已入链的公开选择需要临时身份。共用的卡牌定义始终不被改写。
class GraveChoice extends RefCounted:
	var owner: int
	var index: int
	var card: CardData
	var reference: CardData

	func present(s: GameState) -> bool:
		return s.matches_grave_entry({"owner":owner,"index":index,"card":card})

	func declare(s: GameState) -> void:
		if not s.effect_chain.is_open or s.effect_chain.items.is_empty(): return
		var references: Dictionary = s.grave_references
		if references.has(card):
			reference = card
			return
		# 卡表定义由同印号共用。参照离场回石的做法，只为本次被指定的实体建立独立引用。
		reference = card.duplicate() as CardData
		references[reference] = {"card":card,"chain_index":s.effect_chain.items.back().chain_index}
		s.graveyard[owner][index] = reference

static func printed_card(s: GameState,c: CardData) -> CardData:
	if s.grave_references.is_empty(): return c
	return _printed_card(s.grave_references,c)

static func _printed_card(references: Dictionary,c: CardData) -> CardData:
	return references[c].card if references.has(c) else c

## 旧命令可按原定义和原下标指向已登记的牌。已失效的独立引用不能匹配另一个副本。
static func grave_move_index(s: GameState,pile: Array,card: CardData,index: int) -> int:
	var references: Dictionary = s.grave_references
	if references.is_empty() or references.has(card):
		if index < 0: return pile.find(card)
		return index if index < pile.size() and pile[index] == card else -1
	if index >= 0:
		return index if index < pile.size() and _printed_card(references,pile[index]) == card else -1
	for i in pile.size():
		if _printed_card(references,pile[i]) == card: return i
	return -1

## 后宣言的响应也可能指定了这个引用。即使铠魔被无效，仍须等后宣言的命令先结算，
## 再还原定义，让更早、仍保留原定义的命令能识别还在墓地的原牌。
static func release_finished(s: GameState,all: bool = false) -> void:
	if s.grave_references.is_empty(): return
	var references: Dictionary = s.grave_references
	var newest := -1 if all or s.effect_chain.items.is_empty() else int(s.effect_chain.items.back().chain_index)
	for reference: CardData in references.keys():
		var tracked: Dictionary = references[reference]
		if tracked.get("delayed",false) or newest >= int(tracked.chain_index): continue
		_restore_card(s,reference,tracked.card)
		references.erase(reference)

static func _restore_card(s: GameState,reference: CardData,original: CardData) -> void:
	for area: Array in [s.graveyard,s.removed,s.hand,s.deck,s.extra_deck,s.stones,s.destiny_sea]:
		for pile: Array in area:
			var index := pile.find(reference)
			if index >= 0: pile[index] = original

## 回合末待机只保留这次送进墓地的副本。离墓后再送墓由既有入口还原印次。
static func track_until_end(s: GameState,owner: int,index: int,card: CardData) -> CardData:
	var reference := card.duplicate() as CardData
	s.graveyard[owner][index] = reference
	s.grave_references[reference] = {"card":card,"delayed":true}
	for event: Dictionary in s.pending_leave_triggers:
		var entry: Dictionary = event.get("grave_entry",{})
		if entry.get("owner") == owner and entry.get("index") == index and entry.get("card") == card:
			entry.card = reference
	return reference

static func release_delayed(s: GameState,reference: CardData) -> void:
	var tracked: Dictionary = s.grave_references.get(reference,{})
	if not tracked.get("delayed",false): return
	_restore_card(s,reference,tracked.card)
	s.grave_references.erase(reference)
