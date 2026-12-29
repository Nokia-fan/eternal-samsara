extends RefCounted

## 200.4.e、209.3、303、816、834。取得效果时只记录当时的能力来源，
## 后续起动、触发和免疫判定始终使用获得者的实例，不替换它的卡面资料。
const A := preload("res://core/M23Actions.gd")
const R := preload("res://core/M23Effects.gd")
const Units := preload("res://core/M23Units.gd")

static func choices(s: GameState,u: UnitInstance,id: String) -> Dictionary:
	var p := u.owner_id
	var c := u.card_data
	var out := {}
	if id == "M2-71":
		# 私有手牌到结算时才选择。「然后」之前的舍弃不是宣言费用。
		var ask := A.discard.bind(s,p,Callable(),_clean.bind(s,p,c))
		out = Units.activate(s,u,"remove_marks",{"舍弃我方一张手牌 · 移除场上所有战魂上的指示物":ask})
	var options := {}
	if id != "M2-71":
		var side := p if id == "M3-03" else 1-p
		var eligible := func(target: UnitInstance) -> bool:
			if target == u.current_target() or target.effects_suppressed_this_turn: return false
			if id == "M3-03" and "武侠" not in target.card_data.subtypes: return false
			return _new(u.current_target(),target.card_data) or not target.acquired_effects.is_empty()
		options = A.units(s,p,c,[side],"得到战魂效果",_field.bind(s,u),eligible)
	if id != "M3-67" and not R.grave_muted(s):
		var trait_name := "吸血鬼" if id == "M2-71" else "武侠"
		for side: int in ([p,1-p] if id == "M2-71" else [p]):
			var pile := s.graveyard[side]
			for i in pile.size():
				var t: CardData = pile[i]
				# 读取墓地战魂的效果不会移动它，移动及移出限制均不适用。
				if not A.spirit(t,trait_name) or not _new(u,t): continue
				var label := "得到%s墓地%d · %s的效果"%["我方" if p == side else "对方",i+1,t.card_name]
				options[label] = _grave.bind(s,u,side,t,pile.count(t),pile.slice(0,i+1).count(t))
	out.merge(Units.activate(s,u,"copy_"+id,options))
	return out

static func _new(u: UnitInstance,c: CardData) -> bool:
	if R.effect_key(u.card_data) == R.effect_key(c): return false
	for got: CardData in u.acquired_effects:
		if R.effect_key(got) == R.effect_key(c): return false
	return true

static func _grave(s: GameState,source: UnitInstance,side: int,c: CardData,count: int,copy: int) -> void:
	if R.grave_muted(s) or A.Members.declared_index(s.graveyard[side],c,count,copy) < 0: return
	_gain(s,source.current_target(),[c])

static func _field(t: UnitInstance,s: GameState,source: UnitInstance) -> void:
	var cards: Array[CardData] = [t.card_data]
	cards.append_array(t.acquired_effects)
	for id: String in t.copied_kings:
		var c := CardDatabase.get_card(id)
		if c and c not in cards: cards.append(c)
	# 815.2。范本已经失去的能力不随复制转交，只修改本次的定义快照。
	var muted: bool = t.get_meta("m23_suppressed_keywords",false)
	var sunfire := preload("res://core/RevisedContinuous.gd").loses_flight_and_piercing(t)
	if muted or sunfire or t.temporary_lost_piercing:
		for i in cards.size():
			var view := cards[i].duplicate() as CardData
			if muted:
				view.first_strike = false
				view.has_defense = false
			if muted or sunfire: view.has_flying = false
			if sunfire or t.temporary_lost_piercing: view.has_piercing = false
			cards[i] = view
	_gain(s,source.current_target(),cards)

static func _gain(s: GameState,u: UnitInstance,cards: Array[CardData]) -> void:
	if not A.active(s,u): return
	for c: CardData in cards:
		if _new(u,c): u.acquired_effects.append(c)
	s.refresh_print_effects()

## 所有合法战魂和乘员同时失去全部普通和战斗修正指示物。先移除，再处理失去防御后的破坏。
static func _clean(s: GameState,p: int,c: CardData) -> void:
	var touched: Array[UnitInstance] = []
	for board: BoardState in s.boards:
		for t: UnitInstance in A.Members.all_units(board):
			if not A.affects(s,p,c,t): continue
			var marks := t.counter_list()
			if marks.is_empty(): continue
			for mark: Dictionary in marks: t.remove_counter(mark.serial)
			touched.append(t)
	for t: UnitInstance in touched:
		if A.face_up(s,t) and t.is_destroyed(): A.destroy(t,s)
	A.Groups.refresh(s)
