extends RefCounted

## 303.2–5 / 804.5。单位在提交前和结算时各核一次，变幻跟随替换后的基础卡。
## 所有菜单只收集命令，不在预览时改盘、扣费或翻开卡组。
const Rules := preload("res://core/M23Effects.gd")
const Magic := preload("res://core/FieldMagic.gd")
const Damage := preload("res://core/DamageResolver.gd")
const Fantasy := preload("res://core/FantasyDamage.gd")
const Members := preload("res://core/M1Units.gd")
const Groups := preload("res://core/VehicleGroups.gd")
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const VEHICLE := Enums.CardType.VEHICLE
const ATK := Enums.ZoneType.ATTACK_ZONE

static func spirit(c: CardData, subtype: String = "") -> bool:
	return c and c.card_type == SPIRIT and (subtype.is_empty() or subtype in c.subtypes)

## 被展示的是单张实物。检视不登记。多张同号按每次展示分别执行。
static func revealed(s: GameState,p: int,c: CardData) -> void:
	if Members.key(c) in ["M1-02","M1-16","M1-18","M1-19","M1-49","M1-63"]:
		s.queue_card_event(p,c,_shown,{"effect_kind":"rule"})

static func _shown(s: GameState,event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	var c: CardData = event.card
	if Members.key(c) == "M1-19":
		# 不能在菜单查询时直接舍弃。
		if s.deck[1-p].is_empty(): return {}
		return {c.card_name+" · 舍弃对方卡组顶一张":PrintDuel._shown_card_rules.bind(s,p,c)}
	return PrintDuel._shown_card_rules(s,p,c)

static func spell(c: CardData, subtype: String = "") -> bool:
	return Magic.is_spell(c) and (subtype.is_empty() or subtype in c.subtypes)

static func face_up(s: GameState,u: UnitInstance) -> bool:
	return u and not u.face_down and u in Members.all_units(s.boards[u.owner_id])

static func active(s: GameState,u: UnitInstance) -> bool:
	return face_up(s,u) and not Fantasy.non_keyword_suppressed(s,u)

static func triggers(s: GameState,u: UnitInstance) -> bool:
	return face_up(s,u) and not preload("res://core/FantasyEvents.gd").triggers_blocked(s,u)

static func place_label(p: int,u: UnitInstance,s: GameState = null) -> String:
	var at := "%s%s%d" % ["我方" if u.owner_id == p else "对方","攻" if u.current_zone == ATK else "防",u.slot_index+1]
	if s and u not in s.boards[u.owner_id].face_up_units():
		for host: UnitInstance in s.boards[u.owner_id].face_up_units():
			for i in host.mounted_spirits.size():
				if Groups.passenger(host,i) == u: return at+" 乘员%d · %s" % [i+1,u.card_data.card_name]
	return at+" · "+u.card_data.card_name

static func affects(s: GameState,p: int,c: CardData,u: UnitInstance,kind: int = SPIRIT,trigger: bool = false) -> bool:
	if not face_up(s,u) or not u.allows_effect(p,c): return false
	if kind >= 0 and u.card_data.card_type != kind: return false
	if p != u.owner_id:
		if spirit(c) and u.immune_to_opponent_battle_spirit_effects(): return false
		if Magic.is_spell(c) and s.boards[u.owner_id].immune_to_opponent_magic_effects(u,c): return false
		if trigger:
			for entry: Dictionary in u.attached_enchantments:
				if Rules.sid(entry.card) == "M3-81": return false
	return true

static func units(s: GameState,p: int,c: CardData,sides: Array,label: String,action: Callable,
		filter: Callable = Callable(),kind: int = SPIRIT,trigger: bool = false) -> Dictionary:
	var choices := {}
	for side: int in sides:
		for u: UnitInstance in Members.all_units(s.boards[side]):
			if not affects(s,p,c,u,kind,trigger) or (filter.is_valid() and not filter.call(u)): continue
			choices[label+" · "+place_label(p,u,s)] = _unit.bind(s,p,c,u,sides,action,filter,kind,trigger)
	return choices

static func _unit(s: GameState,p: int,c: CardData,original: UnitInstance,sides: Array,
		action: Callable,filter: Callable,kind: int,trigger: bool) -> Variant:
	var u := original.current_target()
	if s.is_game_over or u.owner_id not in sides or not affects(s,p,c,u,kind,trigger): return {}
	if filter.is_valid() and not filter.call(u): return {}
	return action.call(u)

static func players(s: GameState,p: int,label: String,action: Callable,friendly: bool = false) -> Dictionary:
	var choices := {}
	for side: int in ([p,1-p] if friendly else [1-p,p]):
		if not s.player_immune_to(side,p):
			choices[label+" · "+("我方玩家" if side == p else "对方玩家")] = _player.bind(s,p,side,action)
	return choices

static func _player(s: GameState,p: int,side: int,action: Callable) -> Variant:
	if s.is_game_over or s.player_immune_to(side,p): return {}
	return action.call(side)

static func magic_valid(s: GameState,p: int,c: CardData,side: int,item: Dictionary) -> bool:
	if not Magic.present(s,side,item,c,p != side): return false
	if spirit(c) and Rules.sid(item.card) == "M2-91" and not preload("res://core/HandCost.gd").muted(s): return false
	return true

static func magics(s: GameState,p: int,c: CardData,sides: Array,label: String,action: Callable,
		filter: Callable = Callable(),moving: bool = false) -> Dictionary:
	var choices := {}
	for side: int in sides:
		for item: Dictionary in Magic.entries(s,side,true,c,p != side):
			if moving and not Magic.can_move(s,side,item,p): continue
			if not magic_valid(s,p,c,side,item) or (filter.is_valid() and not filter.call(item)): continue
			var location := Magic.target_label(p,side,item)
			choices[label+" · "+location] = _magic.bind(s,p,c,side,item,action,filter,moving)
	return choices

static func _magic(s: GameState,p: int,c: CardData,side: int,item: Dictionary,action: Callable,filter: Callable,moving: bool) -> Variant:
	if moving and not Magic.can_move(s,side,item,p): return {}
	if s.is_game_over or not magic_valid(s,p,c,side,item): return {}
	if filter.is_valid() and not filter.call(item): return {}
	return action.call(side,item)

## 209.4.e。可选的「是否发动」与后续的必选处理分离。
static func optional(choices: Dictionary,reason: String = "此次触发",decline: Callable = Callable()) -> Dictionary:
	if not choices.is_empty(): choices["不发动 · "+reason] = decline if decline.is_valid() else skip
	return choices

static func skip() -> void:
	pass

## 同一层菜单只能确认一次。选择后的原按钮或其他未选按钮不会重复支付或摸牌。
static func once(choices: Dictionary) -> Dictionary:
	var done := {}
	var result := {}
	for label: String in choices:
		result[label] = _once.bind(done,choices[label])
	return result

static func _once(done: Dictionary,action: Callable) -> Variant:
	if not done.is_empty(): return {}
	done.chosen = true
	return action.call()

static func draw(s: GameState,p: int,n: int = 1) -> void:
	s.draw_batch(p,n)

static func heal(s: GameState,p: int,n: int) -> void:
	if n > 0 and not s.is_game_over: s.player_hp[p] = mini(30,s.player_hp[p]+n)

static func heal_unit(u: UnitInstance,amount: int) -> void:
	if amount > 0 and not u.is_destroyed(): u.current_dp = mini(u.max_dp,u.current_dp+amount)

static func hit(s: GameState,target: Variant,amount: int,source: UnitInstance = null,
		natural: bool = false,unpreventable: bool = false,divine: bool = false) -> void:
	if s.is_game_over or amount <= 0: return
	var result := Damage.hit(s,target,amount,source,false,true,unpreventable,{},true,divine)
	if Damage.apply_hit(s,target,result,source,natural) and target is UnitInstance:
		Members.leave(s,target,s.graveyard[target.owner_id],source,true)

static func damage_choices(s: GameState,p: int,c: CardData,source: UnitInstance,amount: int,label: String,
		natural: bool = false,trigger: bool = false,divine: bool = false) -> Dictionary:
	var action := func(target: Variant) -> void: hit(s,target,amount,source,natural,false,divine)
	var choices := players(s,p,label,action)
	choices.merge(units(s,p,c,[1-p,p],label,action,Callable(),SPIRIT,trigger))
	return choices

static func shift_stats(u: UnitInstance,ap: int,dp: int) -> void:
	u.current_ap += ap
	u.max_dp += dp
	u.current_dp += dp

static func boost(u: UnitInstance,ap: int,dp: int) -> bool:
	if not u.can_receive_stat_modifiers(): return false
	shift_stats(u,ap,dp)
	u.temporary_ap_bonus += ap
	u.temporary_dp_bonus += dp
	return true

static func destroy(u: UnitInstance,s: GameState) -> bool:
	return Members.leave(s,u,s.graveyard[u.owner_id],null,true)

static func movable(s: GameState,p: int,c: CardData,u: UnitInstance) -> bool:
	if s.blocks_effect_move(u,p,c): return false
	return not (Magic.is_spell(c) and u.card_data.immune_to_magic_move and not u.effects_suppressed_this_turn)

static func bounce(u: UnitInstance,s: GameState,p: int,c: CardData = null) -> bool:
	if not movable(s,p,c,u): return false
	var cards := s.hand[u.true_owner()]
	var before := cards.count(u.card_data)
	return Members.leave(s,u,s.hand[u.owner_id]) and cards.count(u.card_data) > before

static func return_bottom(u: UnitInstance,s: GameState,p: int,c: CardData) -> bool:
	if not movable(s,p,c,u): return false
	return Members.leave(s,u,s.deck[u.owner_id])

static func place_from(s: GameState,p: int,sources: Array,filter: Callable,after: Callable = Callable()) -> Dictionary:
	var choices := {}
	for pile: Array in sources:
		var zone := "手牌" if is_same(pile,s.hand[p]) else "墓地" if is_same(pile,s.graveyard[p]) else "移出区"
		for card: CardData in pile:
			if not filter.call(card): continue
			var menu := PrintDuel.placement_options(s,p,card,pile,false,after)
			for label: String in menu: choices[zone+" · "+label] = menu[label]
	return choices

static func counter(u: UnitInstance,ap: int,dp: int) -> void:
	u.adjust_counters(ap,dp)

static func bounce_magic(side: int,item: Dictionary,s: GameState) -> bool:
	if not Magic._detach(s,side,item): return false
	s.hand[side].append(item.card)
	return true

static func top(s: GameState,p: int,n: int,banish: bool = false,after: Callable = Callable()) -> Dictionary:
	for i in n:
		if s.is_game_over or s.deck[p].is_empty(): return {}
		var c: CardData = s.deck[p][0]
		if banish:
			if not s.move_card_to_removed(p,c,"deck",0): return {}
		elif not s.discard_card(p,c,"deck"): return {}
	return PrintDuel.resolve(after) if after.is_valid() else {}

static func decks(s: GameState,p: int,n: int,banish: bool = false) -> Dictionary:
	var choices := {}
	for side: int in [1-p,p]:
		if not s.deck[side].is_empty() and not s.deck_immune_to_effect(side):
			choices["%s%s卡组顶 %d 张" % ["移出" if banish else "舍弃","我方" if side == p else "对方",n]] = top.bind(s,side,n,banish)
	return choices

static func pick(s: GameState,cards: Array,label: String,action: Callable,
		filter: Callable = Callable(),hidden: bool = false) -> Dictionary:
	var choices := {}
	for i in cards.size():
		var c: CardData = cards[i]
		if not movable_card(s,cards,c): continue
		if filter.is_valid() and not filter.call(c): continue
		var prompt := ("检视 · " if hidden else "")+label+" · "+c.card_name+" [%d]" % (i+1)
		choices[prompt] = _picked.bind(s,cards,c,i,action,filter)
	return choices

static func _picked(s: GameState,cards: Array,c: CardData,i: int,action: Callable,filter: Callable) -> Variant:
	if s.is_game_over or i >= cards.size() or cards[i] != c or (filter.is_valid() and not filter.call(c)): return {}
	if not movable_card(s,cards,c): return {}
	return action.call(c,i)

static func movable_card(s: GameState,cards: Array,c: CardData) -> bool:
	for p in 2:
		if is_same(s.graveyard[p],cards): return s.can_move_grave(p,c)
	return true

static func discard(s: GameState,p: int,filter: Callable = Callable(),after: Callable = Callable()) -> Dictionary:
	var action := func(c: CardData,_i: int) -> Dictionary:
		if not s.discard_card(p,c) or not after.is_valid(): return {}
		return PrintDuel.resolve(after)
	return once(pick(s,s.hand[p],"舍弃手牌",action,filter))

static func recover(s: GameState,p: int,c: CardData,count: int = 0) -> void:
	if c not in s.graveyard[p] or not s.can_move_grave(p,c,"hand",p): return
	s.graveyard[p].erase(c)
	preload("res://core/GalaxyExtra.gd").recover(s,p,c)
	if Rules.sid(c) == "M3-59" and not Rules.grave_muted(s):
		preload("res://core/M23Events.gd").returned(s,p,c)
	draw(s,p,count)
	s.refresh_print_effects()

static func revive(s: GameState,p: int,filter: Callable,after: Callable = Callable()) -> Dictionary:
	var choices := {}
	for c: CardData in s.graveyard[p]:
		if not filter.call(c): continue
		choices.merge(PrintDuel.placement_options(s,p,c,s.graveyard[p],false,after))
	return choices

static func grave_banish(s: GameState,p: int,sides: Array,filter: Callable = Callable()) -> Dictionary:
	var choices := {}
	for side: int in sides:
		if not s.can_exile_grave(side,p): continue
		var movable := func(c: CardData) -> bool:
			return s.can_move_grave(side,c,"removed",p) and (not filter.is_valid() or filter.call(c))
		var action := func(c: CardData,i: int) -> void:
			if s.can_exile_grave(side,p) and movable.call(c): s.move_card_to_removed(side,c,"graveyard",i)
		choices.merge(pick(s,s.graveyard[side],"移出"+("我方" if side == p else "对方")+"墓地",action,movable))
	return choices
