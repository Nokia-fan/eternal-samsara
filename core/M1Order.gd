extends RefCounted

## 200.4.f、303.2–5、304.3、813、826。手牌反制、战斗对象、指示物与全体修正。
const Units := preload("res://core/M1Units.gd")
const Magic := preload("res://core/FieldMagic.gd")
const Marks := preload("res://core/FieldCounters.gd")
const Look := preload("res://core/M23Look.gd")
const StoneEntry := preload("res://core/PrintStoneEntry.gd")
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const IDS := ["M1-129","M1-130","M1-134","M1-136","M1-138"]

static func choices(s: GameState,p: int,c: CardData,preferred: UnitInstance = null) -> Dictionary:
	match Units.key(c):
		"M1-129","M1-130": return _counter(s,p,c)
		"M1-134": return _combat(s,p,c,preferred)
		"M1-136": return {"对方场上所有战魂本回合得 −X/−X · 当前狼人 %d 张" % wolves(s,p).size():
			PrintDuel.M1Spells.cast.bind(s,p,c,_howl.bind(s,p,c))}
		"M1-138": return _blood(s,p,c)
	return {}

## 不把场上起动、埋伏或法力石当成「使用中」的战魂或魔法。
static func _eligible(p: int,c: CardData,link: Dictionary) -> bool:
	if link.source_zone != "hand" or link.face_down: return false
	var other: CardData = link.card
	if Units.key(c) == "M1-129":
		return other.card_type == SPIRIT and int(link.get("total_cost",other.total_cost)) <= 4
	return Magic.is_spell(other) and (p == link.controller or not other.is_sanctuary)

static func _counter(s: GameState,p: int,c: CardData) -> Dictionary:
	var out := {}
	if not s.effect_chain or s.deck[p].is_empty() or StoneEntry.deck_immune_to_magic_and_stones(s,p): return out
	for i in range(s.effect_chain.items.size()-1,-1,-1):
		var link: Dictionary = s.effect_chain.items[i]
		if not _eligible(p,c,link): continue
		var title := "检视卡顶六张 · 破坏连锁%d %s%s" % [i+1,"己方" if link.controller == p else "对方",link.card.card_name]
		out[title] = PrintDuel.M1Spells.cast.bind(s,p,c,_inspect.bind(s,p,c,link))
	return out

static func _angel(c: CardData) -> bool:
	return "虚华" in c.subtypes

static func _inspect(s: GameState,p: int,c: CardData,link: Dictionary) -> Dictionary:
	if StoneEntry.deck_immune_to_magic_and_stones(s,p): return {}
	return Look.begin(s,p,6,_angel,1,1,"bottom","show",false,_destroy_link.bind(s,p,c,link))

static func _destroy_link(s: GameState,p: int,c: CardData,link: Dictionary) -> void:
	if _eligible(p,c,link): s.cancel_hand_link(link,"grave")

## 813.1。只有自由时机二正在攻击或被攻击的战魂。对玩家发起攻击时仍可指定攻击者。
static func _combatant(s: GameState,p: int,c: CardData,u: UnitInstance) -> bool:
	if not u or u.face_down or u.card_data.card_type != SPIRIT: return false
	if s.current_phase != Enums.Phase.COMBAT_SUB or not s.has_valid_combat_target(): return false
	return u in [s.battle_attacker,s.battle_defender] and Units.targetable(s,p,c,u)

static func _combat(s: GameState,p: int,c: CardData,preferred: UnitInstance) -> Dictionary:
	var out := {}
	for u: UnitInstance in [s.battle_attacker,s.battle_defender]:
		if (preferred and preferred != u) or not _combatant(s,p,c,u): continue
		var title := "%s · 3点物理伤害，不能防止" % Units.label(p,u)
		out[title] = PrintDuel.M1Spells.cast.bind(s,p,c,_slice.bind(s,p,c,u))
	return out

static func _slice(s: GameState,p: int,c: CardData,target: UnitInstance) -> void:
	var u := target.current_target()
	if _combatant(s,p,c,u): PrintDuel.M1Spells.Quick.strike(s,p,c,u,3,true)

static func wolves(s: GameState,p: int) -> Array[UnitInstance]:
	var out: Array[UnitInstance] = []
	for u: UnitInstance in Units.all_units(s.boards[p]):
		if u.card_data.card_type == SPIRIT and "狼人" in u.card_data.subtypes: out.append(u)
	return out

## 303.3.b。响应中新进场和离场的狼人都会影响 X，法力区只有法力石。
static func _howl(s: GameState,p: int,c: CardData) -> void:
	var n := wolves(s,p).size()
	if n == 0: return
	var affected: Array[UnitInstance] = []
	for target: UnitInstance in Units.all_units(s.boards[1-p]):
		if target.card_data.card_type == SPIRIT and Units.targetable(s,p,c,target): affected.append(target)
	for target: UnitInstance in affected:
		PrintDuel._m1_apply_temp_stats(s,target,-n,-n)

## 826.3–4。血红指示物与魔法都是公开对象，入链时不能预扣指示物。
static func _blood(s: GameState,p: int,c: CardData) -> Dictionary:
	var out := {}
	if _victims({},{},s,p,c).is_empty(): return out
	var first := Marks.options(s,p,c,[p,1-p],"移除",_victims.bind(s,p,c),"血红")
	for title: String in first:
		out[title] = EffectChain.preselect(first[title])
	return out

static func _victims(entry: Dictionary,mark: Dictionary,s: GameState,p: int,c: CardData) -> Dictionary:
	var out := {}
	if not PrintDuel.Spells.legal(s,p,c): return out
	if not entry.is_empty() and Marks.locate(s,p,c,entry,mark).is_empty(): return out
	for side: int in [1-p,p]:
		for item: Dictionary in Magic.entries(s,side,true,c,side != p):
			if not Magic.can_move(s,side,item,p): continue
			var title := "移除%s的血红指示物，移出%s，抽一张" % [entry.get("label",""),Magic.target_label(p,side,item,"己方")]
			out[title] = PrintDuel.M1Spells.cast.bind(s,p,c,_embrace.bind(s,p,c,entry,mark,side,item))
	return out

static func _embrace(s: GameState,p: int,c: CardData,entry: Dictionary,mark: Dictionary,side: int,item: Dictionary) -> void:
	if not Marks.remove(s,p,c,entry,mark): return
	if Magic.present(s,side,item,c,side != p) and Magic.can_move(s,side,item,p):
		Magic.banish(s,side,item)
	if not s.is_game_over: s.draw_card(p)
