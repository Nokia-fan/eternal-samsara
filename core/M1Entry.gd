extends RefCounted

## 209.4.e、303.2、303.4、826.3。先决定是否触发。进入后续选择后不能跳过必做动作。
const Units := preload("res://core/M1Units.gd")
const Actions := preload("res://core/M1Actions.gd")
const Look := preload("res://core/M1Inspection.gd")
const Damage := preload("res://core/DamageResolver.gd")
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const OPTIONAL := [
	"M1-02","M1-05","M1-06","M1-07","M1-08","M1-11","M1-12","M1-14","M1-16","M1-18",
	"M1-19","M1-30","M1-49","M1-53","M1-54","M1-55","M1-63","M1-64","M1-71","M1-83",
	"M1-85","M1-86","M1-87","M1-93","M1-94","M1-95"
]

static func optional(c: CardData, choices: Dictionary) -> Dictionary:
	if choices.is_empty() or Units.key(c) not in OPTIONAL: return choices
	for title: String in choices:
		if title.begins_with("不发动"): return choices
	choices["不发动 · "+c.card_name] = preload("res://core/M1Effects.gd").skip
	return choices

static func options(s: GameState, u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	match Units.key(u.card_data):
		"M1-05":
			if s.deck[p].is_empty(): return {}
			return {"检视卡组 · 舍弃一张火属性卡牌后洗牌":_fire.bind(s,p)}
		"M1-08": return _placements(s,u)
		"M1-12","M1-19": return _players(s,u)
		"M1-18": return _penguin(s,u)
		"M1-30":
			if s.deck[p].is_empty(): return {}
			return {"检视牌顶四张 · 寻找海底人":Look.one.bind(s,p,4,"海底人",Look.Rest.SHUFFLE)}
	return {}

static func _fire(s: GameState, p: int) -> Dictionary:
	var choices := {}
	for i in s.deck[p].size():
		var c: CardData = s.deck[p][i]
		if not c.has_element(Enums.Element.FIRE): continue
		choices["舍弃 · %s · %s" % [c.card_name,c.id]] = _discard_fire.bind(s,p,c,i)
	if choices.is_empty(): s.deck[p].shuffle()
	return choices

static func _discard_fire(s: GameState, p: int, c: CardData, i: int) -> void:
	if not c.has_element(Enums.Element.FIRE): return
	if s.discard_card(p,c,"deck",i): s.deck[p].shuffle()

static func _placements(s: GameState, u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	var choices := {}
	if PrintDuel.damage_options(s,p,2,false,true,true,false,false,u).is_empty(): return choices
	for i in s.graveyard[p].size():
		var c: CardData = s.graveyard[p][i]
		if c.card_name != "赤炎奴兽" or c.card_type != SPIRIT or not s.can_move_grave(p,c): continue
		if not s.boards[p].allows_unit(c): continue
		for zone: Enums.ZoneType in [ATK,DEF]:
			for slot in 3:
				if not s.boards[p].is_slot_empty(zone,slot): continue
				var label := "复活 %s · %s区 %d · 墓地%d" % [c.card_name,"攻击" if zone==ATK else "防守",slot+1,i+1]
				choices[label] = _victims.bind(s,u,c,i,zone,slot)
	return choices

static func _victims(s: GameState, u: UnitInstance, c: CardData, index: int, zone: Enums.ZoneType, slot: int) -> Dictionary:
	var choices := {}
	var hits := PrintDuel.damage_options(s,u.owner_id,2,false,true,true,false,false,u)
	for title: String in hits:
		choices[title] = _revive.bind(s,u.owner_id,c,index,zone,slot,hits[title])
	return choices

static func _revive(s: GameState, p: int, c: CardData, index: int, zone: Enums.ZoneType, slot: int, hit: Callable) -> Dictionary:
	# _place_by_effect 只在实际放置成功后才调用后段。刚放入战区的奴兽不在先前的目标中。
	return PrintDuel._place_by_effect(s,p,c,s.graveyard[p],zone,slot,false,hit,-1,index)

static func _players(s: GameState, u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	if s.hand[p].is_empty(): return {}
	var snake := Units.key(u.card_data) == "M1-19"
	if snake and not Actions.can_show(s,p): return {}
	var choices := {}
	for q: int in [1-p,p]:
		if s.player_immune_to(q,p) or not Damage.player_target(s,q,u): continue
		var name := "对手" if q != p else "自己"
		if snake:
			choices[name+" · 展示武侠后造成2点冰霜伤害"] = Actions.show.bind(s,p,_ice.bind(s,u,q))
		else:
			choices[name+" · 弃牌后造成4点火焰伤害"] = _discard_options.bind(s,u,q)
	return choices

static func _ice(s: GameState, u: UnitInstance, q: int) -> void:
	if s.player_immune_to(q,u.owner_id) or not Damage.player_target(s,q,u): return
	Damage.from_unit_to_player(s,q,2,u)

static func _discard_options(s: GameState, u: UnitInstance, q: int) -> Dictionary:
	var choices := {}
	for i in s.hand[u.owner_id].size():
		var c: CardData = s.hand[u.owner_id][i]
		choices["舍弃手牌%d · %s" % [i+1,c.card_name]] = _discard.bind(s,u,q,i,c)
	return choices

static func _discard(s: GameState, u: UnitInstance, q: int, i: int, c: CardData) -> void:
	if not s.discard_card(u.owner_id,c,"hand",i): return
	if s.player_immune_to(q,u.owner_id) or not Damage.player_target(s,q,u): return
	Damage.from_unit_to_player(s,q,4,u)

static func _penguin(s: GameState, u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	var choices := {}
	if not Actions.can_show(s,p): return choices
	for owner: int in [1-p,p]:
		for target: UnitInstance in Units.all_units(s.boards[owner]):
			if target.card_data.card_type != SPIRIT or not Units.targetable(s,p,u.card_data,target): continue
			var label := "本回合失去效果和战斗修正 · "+Units.label(p,target)
			choices[label] = Actions.show.bind(s,p,_suppress.bind(s,u,target))
	return choices

static func _suppress(s: GameState, u: UnitInstance, target: UnitInstance) -> void:
	target = target.current_target()
	if target not in Units.all_units(s.boards[target.owner_id]) or target.card_data.card_type != SPIRIT: return
	if not Units.targetable(s,u.owner_id,u.card_data,target): return
	target.suppress_effects_this_turn(true)
	s.refresh_colonies()
	s.refresh_print_effects()
	if target.is_destroyed(): Units.leave(s,target,s.graveyard[target.owner_id],null,true)
