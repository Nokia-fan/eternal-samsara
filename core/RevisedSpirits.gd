extends RefCounted

const Units := preload("res://core/M1Units.gd")
const Actions := preload("res://core/M23Actions.gd")
const Look := preload("res://core/M23Look.gd")
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const ENTRY := ["MR-53","SP-55"]

static func entry(s: GameState,u: UnitInstance,played: bool) -> Dictionary:
	if not Units.active(s,u): return {}
	var p := u.owner_id
	match u.card_data.id:
		"MR-53":
			if not played or s.deck[p].is_empty(): return {}
			var eligible := func(c: CardData) -> bool: return c.has_element(Enums.Element.DARK)
			# 303.4、825。仅在同意发动后向己方展示可舍弃的卡。
			return Look.optional("检视卡组 · 舍弃一张暗属性牌后洗牌",s,p,-1,eligible,1,1,"shuffle","discard")
		"SP-55":
			return _weekdays(s,p,2)
	return {}

static func _weekdays(s: GameState,p: int,remaining: int) -> Dictionary:
	var out := {}
	for i in s.graveyard[p].size():
		var card: CardData = s.graveyard[p][i]
		if not _weekday(s,p,card): continue
		out["墓地%d · %s 移回手牌" % [i+1,card.card_name]] = _recover_weekday.bind(s,p,i,card,remaining)
	if not out.is_empty():
		var stop := "不发动 · 金弗莉" if remaining == 2 else "结束选择 · 已选 1 张"
		out[stop] = Actions.skip
	return Actions.once(out)

static func _weekday(s: GameState,p: int,card: CardData) -> bool:
	return card.card_type == SPIRIT and "星期" in card.card_name and not card.has_element(Enums.Element.EARTH) \
		and s.can_move_grave(p,card,"hand",p)

static func _recover_weekday(s: GameState,p: int,index: int,card: CardData,remaining: int) -> Dictionary:
	if index >= s.graveyard[p].size() or s.graveyard[p][index] != card or not _weekday(s,p,card): return {}
	s.graveyard[p].remove_at(index)
	preload("res://core/ExtraMagicEvents.gd").departed(s,p,card)
	preload("res://core/GalaxyExtra.gd").recover(s,p,card)
	return _weekdays(s,p,remaining-1) if remaining > 1 else {}

static func departed(s: GameState,u: UnitInstance,controller: int,battle: bool,muted: bool) -> void:
	if u.card_data.id != "MR-53" or muted or (controller == u.owner_id and not battle): return
	if preload("res://core/FantasyEvents.gd").triggers_blocked(s,u): return
	s.queue_card_event(u.owner_id,u.card_data,_leave_choices)

static func _leave_choices(s: GameState,event: Dictionary) -> Dictionary:
	var out := {}
	var p: int = event.owner_id
	for enemy: UnitInstance in Units.all_units(s.boards[1-p]):
		if _human_target(s,p,event.card,enemy):
			out["放置 +0/-4 · "+Units.label(p,enemy)] = _weaken.bind(s,p,event.card,enemy)
	return Actions.optional(out,"于吉")

static func _human_target(s: GameState,p: int,card: CardData,target: UnitInstance) -> bool:
	return target.owner_id == 1-p and target.card_data.card_type == SPIRIT and "人类" in target.card_data.subtypes \
		and target.accepts_counters() and preload("res://core/EarlyRules.gd").target(s,p,card,target)

static func _weaken(s: GameState,p: int,card: CardData,old: UnitInstance) -> void:
	var target := old.current_target()
	if not _human_target(s,p,card,target): return
	target.adjust_counters(0,-4)
	if target.is_destroyed(): Units.leave(s,target,s.graveyard[target.owner_id],null,false,false,p)
	s.refresh_print_effects()

## 906 防守改选攻击对象，战斗仍正常结算。其他双方卡牌效果适用免疫。
static func king_immune(u: UnitInstance) -> bool:
	if not u.card_data or u.card_data.id != "M10-35" or u.face_down or u.effects_suppressed_this_turn: return false
	var s := u.duel_state()
	if not s or not s.print_mode: return false
	var board := s.boards[u.owner_id]
	for base: UnitInstance in board.attack_slots + board.defense_slots:
		if not base or base.face_down: continue
		for other: UnitInstance in Units.instances(base):
			if other != u and other.card_data.card_type == SPIRIT and "童话" in other.card_data.subtypes: return true
	return false
