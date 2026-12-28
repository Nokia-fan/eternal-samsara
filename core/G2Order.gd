extends RefCounted

## 303.2.b、303.4、826。先公开指定后段的对象，入链后才看卡顶。
const Look := preload("res://core/M23Look.gd")
const Field := preload("res://core/M23Field.gd")
const Units := preload("res://core/M1Units.gd")
const Zones := preload("res://core/G2Zones.gd")
const StoneEntry := preload("res://core/PrintStoneEntry.gd")

static func handles(c: CardData) -> bool:
	return c and c.id in ["G2-197","G2-198"]

static func choices(s: GameState,p: int,c: CardData) -> Dictionary:
	if StoneEntry.deck_immune_to_magic_and_stones(s,p): return {}
	var out := {}
	if c.id == "G2-197":
		var t := _combatant(s,p,c)
		if t:
			var title := "移回卡组底 · "+Units.label(p,t)
			out[title] = _cast.bind(s,p,c,_repel.bind(s,p,c,t))
		return out
	var q := 1-p
	for i in s.stones[q].size():
		var serial := s.stone_id(q,i)
		if _graves(s,p,c,serial).is_empty(): continue
		var title := "替换对方法力石%d · %s" % [i+1,s.stones[q][i].card_name]
		out[title] = EffectChain.preselect(_graves.bind(s,p,c,serial))
	return out

static func _valid(c: CardData) -> bool:
	return "虚华" in c.subtypes or "空暝" in c.subtypes

static func _cast(s: GameState,p: int,c: CardData,after: Callable) -> Dictionary:
	if not PrintDuel.Spells.legal(s,p,c): return {}
	if StoneEntry.deck_immune_to_magic_and_stones(s,p): return {}
	s.consume_play_source(p,c)
	var next := Look.begin(s,p,6,_valid,1,1,"bottom","show",false,after)
	return PrintDuel.Spells.Draw._finish(s,p,c,next)

## 813.1 仅限自由时机二的攻击者或受击者。攻击玩家的战魂也在战斗中。
static func _combatant(s: GameState,p: int,c: CardData) -> UnitInstance:
	if s.current_phase != Enums.Phase.COMBAT_SUB or not s.has_valid_combat_target(): return null
	var t := s.battle_defender if s.battle_attacker.owner_id == p else s.battle_attacker
	if not t or t.owner_id == p or t.card_data.card_type != Enums.CardType.BATTLE_SPIRIT: return null
	if t.face_down or not Units.targetable(s,p,c,t,true) or Zones.blocks_return(s,t,s.deck[t.owner_id]): return null
	return t

static func _repel(s: GameState,p: int,c: CardData,target: UnitInstance) -> void:
	var t := target.current_target()
	if not t or t != _combatant(s,p,c): return
	var name := t.card_data.card_name
	if Units.leave(s,t,s.deck[1-p],null,false,false,p):
		s.boards[1-p].forbidden_unit_names[name] = true

## 918.1 灵石标注跟随效果。不能因魔法提到「具有灵石」就把它本身当作灵石。
static func _marked(c: CardData) -> bool:
	for line: String in c.effect_text.split("\n",false):
		var tag := line.find("灵石")
		if tag >= 0 and line.left(tag).strip_edges() in ["","规则","自动","触发","起动1"]: return true
	return false

static func _stone(s: GameState,p: int,serial: int) -> CardData:
	var q := 1-p
	var i := s.stone_index(q,serial)
	if i < 0 or not s.can_target_stone(q,serial,p) or not Field.stone_can_move(s,p,q,serial): return null
	var original: CardData = s.stones[q][i]
	return original if _marked(original) else null

static func _graves(s: GameState,p: int,c: CardData,serial: int) -> Dictionary:
	var old := _stone(s,p,serial)
	if not old: return {}
	var q := 1-p
	var out := {}
	for i in s.graveyard[q].size():
		var incoming: CardData = s.graveyard[q][i]
		if old.card_name == incoming.card_name or not s.can_move_grave(q,incoming,"stone",p): continue
		var title := "替换对方墓地%d · %s" % [i+1,incoming.card_name]
		out[title] = _cast.bind(s,p,c,_swap.bind(s,p,serial,incoming,i))
	return out

## 804.4–8 保留石的进区编号。替换前仍要有灵石标注，墓地的目标也要存在。
static func _swap(s: GameState,p: int,serial: int,incoming: CardData,index: int) -> void:
	if not _stone(s,p,serial): return
	var q := 1-p
	var grave := s.graveyard[q]
	if index >= grave.size() or grave[index] != incoming: index = grave.find(incoming)
	if index >= 0: s.replace_stone(q,serial,incoming,"grave",index,p)
