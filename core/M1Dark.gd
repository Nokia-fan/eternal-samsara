extends RefCounted

## 狼人、吸血鬼。战斗伤害、击破和玩家实际受伤是三个不同时点。
const Units := preload("res://core/M1Units.gd")
const Magic := preload("res://core/FieldMagic.gd")
const Forms := preload("res://core/Formations.gd")
const Look := preload("res://core/M1Inspection.gd")
const Cost := preload("res://core/HandCost.gd")
const Damage := preload("res://core/DamageResolver.gd")
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const MAG := Enums.ZoneType.MAGIC_ZONE

static func entry(s: GameState, u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	match Units.key(u.card_data):
		"M1-85": return _shatter(s,p,u.card_data)
		"M1-86": return _recover(s,p)
		"M1-93": return _players(s,u)
		"M1-94": return _markers(s,u)
		"M1-95":
			if not s.deck[p].is_empty():
				return {"检视牌顶四张 · 寻找吸血鬼战魂":Look.one.bind(s,p,4,"吸血鬼",Look.Rest.TOP,true)}
	return {}

static func _shatter(s: GameState, p: int, c: CardData) -> Dictionary:
	var choices := {}
	for side: int in [1-p,p]:
		var label := "破坏对方" if side != p else "破坏我方"
		for item: Dictionary in Magic.entries(s,side,true,c,side!=p):
			choices["破坏"+Magic.target_label(p,side,item)] = Magic.destroy_target.bind(s,side,item,p,c)
		var b := s.boards[side]
		if b.formation_slot and Forms.allows_destruction(s,side,p):
			var text := label+"阵型 · "+b.formation_slot.card_name
			choices[text] = _break_formation.bind(s,p,side,b.formation_slot,b.formation_generation)
	return choices

static func _break_formation(s: GameState, p: int, side: int, c: CardData, generation: int) -> void:
	var b := s.boards[side]
	if b.formation_slot == c and b.formation_generation == generation: Forms.move_by_effect(s,side,p,true)

static func _can_recover(s: GameState, p: int, c: CardData) -> bool:
	return c.card_name=="狼血沸腾" and Magic.is_spell(c) and not Magic.has_named(s,p,c.card_name) and s.can_move_grave(p,c,"field",p)

static func _recover(s: GameState, p: int) -> Dictionary:
	var options := {}
	for i in s.graveyard[p].size():
		var c: CardData = s.graveyard[p][i]
		if not _can_recover(s,p,c): continue
		for slot in s.boards[p].magic_destinations():
			if s.boards[p].is_slot_empty(MAG,slot):
				options["狼血沸腾 · 墓地%d → 魔法区%d" % [i+1,slot+1]] = _wolf.bind(s,p,c,i,slot)
	return options

static func _wolf(s: GameState, p: int, c: CardData, i: int, slot: int) -> void:
	i = Units.index_of(s.graveyard[p],c,i)
	if i < 0 or not _can_recover(s,p,c): return
	if not s.boards[p].place_magic(c,slot): return
	s.graveyard[p].remove_at(i)
	s.refresh_print_effects()

static func _players(s: GameState, u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	var options := {}
	for side: int in [1-p,p]:
		if not s.player_immune_to(side,p) and Damage.player_target(s,side,u):
			options[("对方" if side!=p else "己方")+"玩家 · 造成X点黑暗伤害"] = _dark.bind(s,u,side)
	return options

static func _dark(s: GameState, u: UnitInstance, side: int) -> void:
	if s.player_immune_to(side,u.owner_id): return
	var count := 0
	for ally: UnitInstance in Units.all_units(s.boards[u.owner_id]):
		if ally.card_data.card_type == SPIRIT: count += 1
	if count: Damage.from_unit_to_player(s,side,count,u)

static func _markers(s: GameState, u: UnitInstance) -> Dictionary:
	var options := {}
	var p := u.owner_id
	for side: int in [1-p,p]:
		for target: UnitInstance in Units.all_units(s.boards[side]):
			if target.card_data.card_type != SPIRIT or not target.accepts_counters(): continue
			if Units.targetable(s,p,u.card_data,target):
				options["放置血红指示物 · "+Units.label(p,target)] = _mark.bind(s,p,u.card_data,target)
	return options

static func _mark(s: GameState, p: int, c: CardData, target: UnitInstance) -> void:
	target = target.current_target()
	if target not in Units.all_units(s.boards[target.owner_id]) or target.card_data.card_type != SPIRIT: return
	if Units.targetable(s,p,c,target): target.add_named_counter("血红")

## 503.8、903.3。突袭将同一次战斗伤害分给战魂和玩家，狼王只触发一次。
static func dealt(s: GameState, u: UnitInstance, spent: Dictionary) -> void:
	if not u.has_skill("M1-86"): return
	var mark := "M1-86:%d" % u.get_instance_id()
	if spent.has(mark): return
	spent[mark] = true
	s.queue_card_event(u.owner_id,u.card_data,_rage,{"source":u})

static func _rage(s: GameState, event: Dictionary) -> Dictionary:
	return {"不灭狂怒 · 对对方所有战魂各造成3点物理伤害":_sweep.bind(s,event.owner_id,event.source)}

static func _sweep(s: GameState, p: int, u: UnitInstance) -> void:
	for target: UnitInstance in Units.all_units(s.boards[1-p]):
		if target.card_data.card_type == SPIRIT and Units.targetable(s,p,u.card_data,target):
			PrintDuel._hit(s,target,3,false,u)

## 破坏战魂包括卡牌效果破坏。效果造成的退场与回手不能混同。
static func destroyed(s: GameState, victim: UnitInstance, source: UnitInstance) -> void:
	if not source or source == victim or victim.face_down or victim.card_data.card_type != SPIRIT: return
	var p := source.owner_id
	if Units.key(source.card_data)=="M1-89" and not source.effects_suppressed_this_turn and not source.is_destroyed():
		s.queue_card_event(p,source.card_data,_bone,{"source":source})
	for member: UnitInstance in Units.instances(source):
		if not member.effects_suppressed_this_turn and Units.key(member.card_data)=="M1-88":
			s.queue_card_event(member.owner_id,member.card_data,_silver,{"source":member})
	if "蛮牙" in source.card_data.subtypes and not Cost.muted(s):
		for spell: CardData in s.boards[p].magic_slots:
			if spell and Units.key(spell)=="M1-135":
				s.queue_card_event(p,spell,_boil,{"draw":true})

static func _bone(s: GameState, event: Dictionary) -> Dictionary:
	var u: UnitInstance = event.source.current_target()
	if u not in Units.all_units(s.boards[event.owner_id]) or not u.accepts_counters(): return {}
	return {"集骨屠夫 · 放置两枚+1/+1指示物":u.adjust_counters.bind(1,1,2)}

static func _silver(s: GameState, event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	var options := {}
	for side: int in [1-p,p]:
		for target: UnitInstance in Units.all_units(s.boards[side]):
			if target.card_data.card_type == SPIRIT and Units.targetable(s,p,event.card,target):
				options["2点物理伤害 · "+Units.label(p,target)] = PrintDuel._hit.bind(s,target,2,false,event.source)
	if not options.is_empty(): options["不发动 · 聆夜银光"] = preload("res://core/M1Effects.gd").skip
	return options

static func drain(s: GameState, source: UnitInstance, amount: int) -> void:
	if not source or not s.print_mode or amount<=0 or source.effects_suppressed_this_turn: return
	if Units.key(source.card_data) not in ["M1-92","M1-93"] and not source.has_skill("M1-92") and not source.has_skill("M1-93"): return
	if preload("res://core/FantasyEvents.gd").triggers_blocked(s,source): return
	# 834.2 相同的治疗效果只能取得一份。颅的分版治疗由 M23Combat 登记。
	if "M2-67" in preload("res://core/M23Effects.gd").abilities_of(source): return
	s.queue_card_event(source.owner_id,source.card_data,_feed,{"amount":amount})

static func _feed(s: GameState, event: Dictionary) -> Dictionary:
	return {"%s · 治疗%d点伤害"%[event.card.card_name,event.amount]:_heal.bind(s,event.owner_id,event.amount)}

static func _heal(s: GameState, p: int, amount: int) -> void:
	if not s.is_game_over: s.player_hp[p] = mini(30,s.player_hp[p]+amount)

static func hurt(s: GameState, p: int) -> void:
	if not s.print_mode or Cost.muted(s): return
	for spell: CardData in s.boards[p].magic_slots:
		if spell and Units.key(spell)=="M1-135":
			s.queue_card_event(p,spell,_boil,{"draw":false})

static func _boil(s: GameState, event: Dictionary) -> Dictionary:
	if event.draw: return {"狼血沸腾 · 蛮牙破坏战魂，抽一张牌":s.draw_card.bind(event.owner_id)}
	return {"狼血沸腾 · 治疗2点伤害":s.heal_by_magic.bind(event.owner_id,2)}
