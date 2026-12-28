extends RefCounted

## 琉璃、流云，以及白鹤仙子与艾莉嘉的进场效果。
const Units := preload("res://core/M1Units.gd")
const Actions := preload("res://core/M1Actions.gd")
const Look := preload("res://core/M1Inspection.gd")
const Magic := preload("res://core/FieldMagic.gd")
const Forms := preload("res://core/Formations.gd")
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const WIND := Enums.Element.WIND

static func entry(s: GameState, u: UnitInstance) -> Dictionary:
	var c := u.card_data
	var p := u.owner_id
	var choices := {}
	match Units.key(c):
		"M1-52": return Look.one(s,p,4,"琉璃",Look.Rest.SHUFFLE)
		"M1-53":
			for item: Dictionary in Magic.entries(s,1-p,true,c,true):
				if not Magic.can_move(s,1-p,item,p): continue
				choices["回手 · "+Magic.target_label(p,1-p,item)] = Magic.return_to_hand.bind(s,1-p,item,p,c)
		"M1-54": return Units.movement(s,p,c,1-p)
		"M1-55":
			for target: UnitInstance in _targets(s,p,c,1-p):
				choices["回手 · "+Units.label(p,target)] = bounce.bind(s,p,c,target,1-p)
		"M1-63":
			if not Actions.can_show(s,p): return {}
			for q: int in [1-p,p]:
				for target: UnitInstance in _targets(s,p,c,q):
					var label := "展示武侠 · "+Units.label(p,target)+"移回手牌"
					choices[label] = Actions.show.bind(s,p,bounce.bind(s,p,c,target,q))
		"M1-64":
			for i in s.graveyard[p].size():
				var recovered: CardData = s.graveyard[p][i]
				if s.can_move_grave(p,recovered):
					choices["回手 · %s · 墓地%d" % [recovered.card_name,i+1]] = Units.grave_to_hand.bind(s,p,recovered,i)
	return choices

static func _targets(s: GameState, actor: int, c: CardData, side: int) -> Array[UnitInstance]:
	var valid: Array[UnitInstance] = []
	for u: UnitInstance in Units.all_units(s.boards[side]):
		if u.card_data.card_type == SPIRIT and Units.targetable(s,actor,c,u,true): valid.append(u)
	return valid

## 804.5、802.7。替换后的实例继承选择，回手可以指定乘员本身。
static func bounce(s: GameState, p: int, c: CardData, u: UnitInstance, side: int) -> bool:
	var target := u.current_target()
	if target not in _targets(s,p,c,side): return false
	return Units.leave(s,target,s.hand[side])

static func can_return(s: GameState, u: UnitInstance) -> bool:
	if not u or u not in Units.all_units(s.boards[u.owner_id]): return false
	return Units.targetable(s,u.owner_id,u.card_data,u,true)

static func self_return(s: GameState, u: UnitInstance) -> void:
	u = u.current_target()
	if can_return(s,u): Units.leave(s,u,s.hand[u.owner_id])

static func activation(s: GameState, u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	var choices := {}
	match Units.key(u.card_data):
		"M1-56":
			for target: UnitInstance in Units.all_units(s.boards[p]):
				if "琉璃" not in target.card_data.subtypes or not Units.targetable(s,p,u.card_data,target,true): continue
				var title := "回收琉璃战场卡 · "+Units.label(p,target)
				if choices.has(title): title += " · 乘员%d" % choices.size()
				choices[title] = _locust_unit.bind(s,u,target)
			for item: Dictionary in Magic.entries(s,p,true,u.card_data):
				if "琉璃" in item.card.subtypes:
					choices["回收琉璃魔法 · "+item.label] = _locust_magic.bind(s,u,item)
			var formation := s.boards[p].formation_slot
			if formation and "琉璃" in formation.subtypes:
				choices["琉璃阵型改为移出 · "+formation.card_name] = _locust_formation.bind(s,p,formation,s.boards[p].formation_generation)
			return Units.activation(s,u,"locust",choices,2)
		"M1-57":
			if can_return(s,u): choices["龙蜓 · 移回手牌"] = self_return.bind(s,u)
			return Units.activation(s,u,"return",choices)
		"M1-58":
			for model: UnitInstance in Units.all_units(s.boards[p]):
				if model.card_data.card_type != SPIRIT or not model.has_element(WIND): continue
				if not Units.targetable(s,p,u.card_data,model): continue
				var label := "参考%s · 防御力修正%+d" % [Units.label(p,model),_correction(model)]
				choices[label] = _elder.bind(s,u,model)
			return Units.activation(s,u,"wind",choices)
	return choices

static func _locust_unit(s: GameState, u: UnitInstance, unit: UnitInstance) -> void:
	var target := unit.current_target()
	var p := u.owner_id
	if target not in Units.all_units(s.boards[p]) or "琉璃" not in target.card_data.subtypes: return
	if not Units.targetable(s,p,u.card_data,target,true): return
	if Units.leave(s,target,s.hand[p]): _boost(s,u,1,1)

static func _locust_magic(s: GameState, u: UnitInstance, item: Dictionary) -> void:
	if "琉璃" not in item.card.subtypes: return
	if Magic.return_to_hand(s,u.owner_id,item,u.owner_id,u.card_data): _boost(s,u,1,1)

static func _locust_formation(s: GameState, p: int, card: CardData, serial: int) -> void:
	var board := s.boards[p]
	if board.formation_slot != card or board.formation_generation != serial: return
	# 206.5.f、826.1。阵型改为移出，没有移回手牌。
	Forms.move_by_effect(s,p,p)

static func _boost(s: GameState, u: UnitInstance, attack: int, defense: int) -> void:
	var target := u.current_target()
	if target not in Units.all_units(s.boards[u.owner_id]): return
	PrintDuel._m1_apply_temp_stats(s,target,attack,defense,u.card_data)

## 811.1–2。参考当前防御修正，受伤不改变防御力上限；得到修正的是羽翔。
static func _correction(model: UnitInstance) -> int:
	return model.max_dp-model.card_data.defense_power

static func _elder(s: GameState, u: UnitInstance, model: UnitInstance) -> void:
	var target := model.current_target()
	if target not in Units.all_units(s.boards[u.owner_id]) or target.card_data.card_type != SPIRIT: return
	if not target.has_element(WIND) or not Units.targetable(s,u.owner_id,u.card_data,target): return
	var correction := _correction(target)
	_boost(s,u,correction,correction)

## 603.1、802.6。乘员不能被单独指定移动战区，但会随基础卡换区。
static func on_move(s: GameState, host: UnitInstance) -> void:
	if not s.print_mode: return
	for unit: UnitInstance in Units.instances(host):
		if Units.key(unit.card_data) not in ["M1-59","M1-60","M1-61","M1-62"]: continue
		if preload("res://core/FantasyEvents.gd").triggers_blocked(s,unit): continue
		s.queue_card_event(unit.owner_id,unit.card_data,zone,{"unit":unit})

static func zone(s: GameState, event: Dictionary) -> Dictionary:
	var u: UnitInstance = event.unit
	var c: CardData = event.card
	var p: int = event.owner_id
	var choices := {}
	match Units.key(c):
		"M1-59": return {"触发 · 迷途悍将本回合 +0/+3":_boost.bind(s,u,0,3)}
		"M1-60":
			if not s.deck[p].is_empty():
				choices["检视顶三寻找流云并重排余牌"] = Look.one.bind(s,p,3,"流云",Look.Rest.TOP_OR_BOTTOM)
		"M1-61":
			for side: int in [1-p,p]:
				for target: UnitInstance in Units.all_units(s.boards[side]):
					if target.card_data.card_type != SPIRIT or not Units.targetable(s,p,c,target): continue
					choices["物理伤害 3 · "+Units.label(p,target)] = PrintDuel._hit.bind(s,target,3,true,u)
		"M1-62":
			if not _targets(s,p,c,p).is_empty():
				for enemy: UnitInstance in _targets(s,p,c,1-p):
					choices["移回敌方手牌 · "+Units.label(p,enemy)] = _own.bind(s,p,c,enemy)
	if not choices.is_empty(): choices["不发动 · "+c.card_name] = preload("res://core/M1Effects.gd").skip
	return choices

static func _own(s: GameState, p: int, c: CardData, foe: UnitInstance) -> Dictionary:
	var choices := {}
	for ally: UnitInstance in _targets(s,p,c,p):
		choices["移回己方手牌 · "+Units.label(p,ally)] = _return_pair.bind(s,p,c,foe,ally)
	return choices

static func _return_pair(s: GameState, p: int, c: CardData, foe: UnitInstance, ally: UnitInstance) -> void:
	if bounce(s,p,c,foe,1-p): bounce(s,p,c,ally,p)
