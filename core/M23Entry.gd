extends RefCounted

## 601.8–9。使用进场与效果放置分别登记。选择框关闭后才触发其间产生的下一事件。
const Rules := preload("res://core/M23Effects.gd")
const A := preload("res://core/M23Actions.gd")
const Look := preload("res://core/M23Look.gd")
const Magic := preload("res://core/FieldMagic.gd")
const Galaxy := preload("res://core/GalaxyExtra.gd")
const Counters := preload("res://core/PrintG1G2.gd")
const DARK := Enums.Element.DARK
const FIRE := Enums.Element.FIRE
const PLAYED := ["M2-36","M2-38","M2-119","M3-113"]
const PLACED := ["M3-71","M3-72"]
const BOTH := [
	"M2-35","M2-48","M3-26","M3-39",
	"M2-01","M2-02","M2-11","M2-43","M2-47","M2-49","M2-50","M2-51","M2-52","M2-53",
	"M2-63","M2-64","M2-68","M2-70","M2-117","M3-07","M3-17","M3-19","M3-32","M3-34","M3-42",
	"M3-43","M3-53","M3-68","M3-69","M3-74","M3-118","M3-119","M3-121"
]

static func handles(c: CardData) -> bool:
	return Rules.sid(c) in PLAYED or placed(c)

static func placed(c: CardData) -> bool:
	var key := Rules.sid(c)
	return key in PLACED or key in BOTH

static func options(s: GameState,u: UnitInstance,played: bool) -> Dictionary:
	if s.is_game_over or not A.active(s,u): return {}
	var key := Rules.sid(u.card_data)
	if key not in BOTH and key not in (PLAYED if played else PLACED): return {}
	return A.once(_choices(s,u,key))

static func _choices(s: GameState,u: UnitInstance,key: String) -> Dictionary:
	var p := u.owner_id
	var c := u.card_data
	match key:
		"M2-35","M2-48","M3-26","M3-39": return preload("res://core/M23Binding.gd").enter(s,u)
		"M3-07":
			var valid := func(t: UnitInstance) -> bool: return not _control_slots(s,p,c,t).is_empty()
			var taken := func(t: UnitInstance) -> Dictionary: return _control_slots(s,p,c,t)
			return A.optional(A.units(s,p,c,[1-p],"移到我方战区",taken,valid,A.SPIRIT,true))
		"M2-01": return _buff(s,u,[p],2,0)
		"M2-02":
			var named := func(card: CardData) -> bool: return card.card_name in ["复燃","炎狱火海"]
			return Look.optional("检视卡组 · 复燃或炎狱火海",s,p,-1,named)
		"M2-11":
			if s.hand[p].is_empty(): return {}
			var recover := func(spell: CardData,_i: int) -> Dictionary:
				return A.discard(s,p,Callable(),A.recover.bind(s,p,spell))
			return A.optional(A.pick(s,s.graveyard[p],"舍弃一张手牌后移回",recover,A.spell.bind("玄术")))
		"M2-36": return A.optional(_buff(s,u,[p,1-p],0,5))
		"M2-38":
			if s.graveyard[p].is_empty(): return {}
			return A.optional({"墓地洗入卡组 · 治疗30并抽七张":_rebirth.bind(s,p)})
		"M2-43":
			var exile := func(side: int,item: Dictionary) -> void: Magic.banish(s,side,item)
			return A.optional(A.magics(s,p,c,[1-p,p],"移出魔法",exile,Callable(),true))
		"M2-47": return Look.optional("展示牌顶六张 · 至多两张神眷战魂",s,p,6,A.spirit.bind("神眷"),1,2,"shuffle","show",true)
		"M2-49": return A.optional(_sacrifice(s,u))
		"M2-50": return A.optional(_messenger(s,u))
		"M2-51": return Look.optional("检视卡组 · 神键魔法",s,p,-1,A.spell.bind("神键"))
		"M2-52":
			var recover := func(spell: CardData,_i: int) -> void: A.recover(s,p,spell,1)
			return A.optional(A.pick(s,s.graveyard[p],"回手并抽一张",recover,A.spell.bind("神键")))
		"M2-53": return A.optional(_twinned_damage(s,u))
		"M2-63":
			if s.deck[p].is_empty(): return {}
			return A.optional({"移出我方卡组顶二张 · 抽一张":A.top.bind(s,p,2,true,A.draw.bind(s,p))})
		"M2-64": return A.optional(A.decks(s,p,3,true))
		"M2-68":
			var movable := func(t: UnitInstance) -> bool: return "吸血鬼" in t.card_data.subtypes and not s.blocks_effect_move(t,p,c)
			var back := func(t: UnitInstance) -> void:
				if A.bounce(t,s,p,c) and A.face_up(s,u): A.boost(u,2,2)
			return A.optional(A.units(s,p,c,[p],"移回手牌 · 此卡+2/+2",back,movable,A.SPIRIT,true))
		"M2-70":
			var grey := func(t: CardData) -> bool: return A.spirit(t,"灰瞳") and t.total_cost <= 4
			return A.optional(A.revive(s,p,grey))
		"M2-117": return dream(s,p)
		"M2-119": return {"治疗我方玩家2并抽一张":_melon.bind(s,p)}
		"M3-17":
			var sorcery := func(t: CardData) -> bool: return A.spell(t,"玄术") or A.spell(t,"玄兵")
			return Look.optional("检视卡组 · 玄术或玄兵魔法",s,p,-1,sorcery)
		"M3-19":
			var small := func(t: CardData) -> bool: return t.total_cost <= 2
			return Look.optional("检视牌顶六张 · 任意张费用不超过2的卡牌",s,p,6,small,1,6)
		"M3-32": return {"本回合防止其他飞马或精灵战魂受到伤害":_protect.bind(s,u)}
		"M3-34":
			var machine := func(t: CardData) -> bool: return "机械" in t.subtypes or "计" in t.subtypes
			return Look.optional("检视牌顶八张 · 机械或计",s,p,8,machine)
		"M3-42": return _buff(s,u,[p],2,2)
		"M3-43": return _buff(s,u,[1-p],-4,0)
		"M3-53": return _buff(s,u,[p],0,10)
		"M3-68":
			if s.hand[1-p].is_empty() or s.player_immune_to(1-p,p): return {}
			return {"由对方选择一张手牌移出游戏":s.queue_card_event.bind(1-p,c,_banish_hand)}
		"M3-69":
			var n := 0
			for card: CardData in s.graveyard[p]:
				if A.spirit(card,"不朽者"): n += 2
			if n == 0: return {}
			return A.optional({"治疗我方玩家 %d 点" % n:A.heal.bind(s,p,n)})
		"M3-71":
			if not Rules.meets(s,p,{DARK:1}): return {}
			return A.optional(A.units(s,p,c,[1-p],"破坏战魂",A.destroy.bind(s),Callable(),A.SPIRIT,true))
		"M3-72":
			if not Rules.meets(s,p,{DARK:2}): return {}
			var bones := func(t: CardData) -> bool: return t.has_element(DARK) and (A.spirit(t,"战骸") or A.spirit(t,"龙"))
			return A.optional(A.revive(s,p,bones))
		"M3-74": return Look.optional("检视卡组 · 舍弃至多三张结界魔法",s,p,-1,A.spell.bind("结界"),1,3,"shuffle","discard")
		"M3-113": return {"抽二张牌 · 舍弃一张手牌":_christmas.bind(s,p)}
		"M3-118": return _buff(s,u,[p],2,2,true)
		"M3-119":
			if not Rules.meets(s,p,{FIRE:1}): return {}
			var movable := func(t: UnitInstance) -> bool: return not s.blocks_effect_move(t,p,c)
			var bounce := A.units(s,p,c,[1-p,p],"战魂回手",A.bounce.bind(s,p,c),movable,A.SPIRIT,true)
			bounce.merge(A.magics(s,p,c,[1-p,p],"魔法回手",A.bounce_magic.bind(s),Callable(),true))
			return A.optional(bounce)
		"M3-121":
			var heal_player := func(side: int) -> void: A.heal(s,side,3)
			var choices := A.players(s,p,"治疗3",heal_player,true)
			choices.merge(A.units(s,p,c,[p,1-p],"治疗3",A.heal_unit.bind(3),Callable(),A.SPIRIT,true))
			return A.optional(choices)
	return {}

## 401.2。交换的是控制权，保留伤害、已攻击状态和结界。802.6 乘员不能单独跨场。
static func _control_slots(s: GameState,p: int,c: CardData,t: UnitInstance,permanent: bool = false) -> Dictionary:
	var choices := {}
	var board := s.boards[p]
	if t not in s.boards[1-p].face_up_units() or s.blocks_effect_move(t,p,c): return choices
	if not board.allows_unit(t.card_data) or not A.affects(s,p,c,t,A.SPIRIT,true): return choices
	for zone: Enums.ZoneType in [Enums.ZoneType.DEFENSE_ZONE,A.ATK]:
		for slot in 3:
			if board.is_slot_empty(zone,slot):
				var label := "移到我方%s区%d"%["攻击" if zone == A.ATK else "防守",slot+1]
				choices[label] = _take_control.bind(s,p,c,t,zone,slot,permanent)
	return A.once(choices)

static func _take_control(s: GameState,p: int,c: CardData,t: UnitInstance,zone: Enums.ZoneType,slot: int,permanent: bool = false) -> void:
	if s.is_game_over or not s.boards[p].is_slot_empty(zone,slot) or _control_slots(s,p,c,t).is_empty(): return
	if s.boards[1-p].remove_unit(t.current_zone,t.slot_index) != t: return
	t.original_owner_id = t.true_owner()
	t.owner_id = p
	s.boards[p].place_unit(t,zone,slot)
	if permanent:
		s.refresh_print_effects()
		return
	var key := "m23_return_%d"%p
	if not s.used.has(key): s.used[key] = []
	s.used[key].append({"target":t,"card":c})
	s.refresh_print_effects()

static func _buff(s: GameState,u: UnitInstance,sides: Array,ap: int,dp: int,ward: bool = false) -> Dictionary:
	var apply := func(t: UnitInstance) -> void:
		A.boost(t,ap,dp)
		if ward: t.temporary_no_enemy_magic_target = true
	var label := "本回合 %+d/%+d" % [ap,dp]
	if ward: label += " · 对方魔法不可指定"
	return A.units(s,u.owner_id,u.card_data,sides,label,apply,Callable(),A.SPIRIT,true)

static func _rebirth(s: GameState,p: int) -> void:
	if s.graveyard[p].is_empty(): return
	var moved := false
	for c: CardData in s.graveyard[p].duplicate():
		if not s.can_move_grave(p,c,"deck"): continue
		s.graveyard[p].erase(c)
		s.deck[p].append(c)
		moved = true
	if moved: s.deck[p].shuffle()
	# 826.2。墓中若有不能返库的雷迪克，仍洗入其他牌，但不能治疗或抽七。
	if not s.graveyard[p].is_empty(): return
	A.heal(s,p,30)
	A.draw(s,p,7)

static func _sacrifice(s: GameState,u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	var select := func(side: int,item: Dictionary) -> Dictionary:
		var strike := func(player: int) -> void:
			if Magic.destroy_target(s,side,item,p,u.card_data): A.hit(s,player,3,u)
		return A.once(A.players(s,p,"造成3点神圣伤害",strike))
	return A.magics(s,p,u.card_data,[p],"破坏我方魔法",select)

static func _messenger(s: GameState,u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	if not s.hand[p].any(Galaxy.is_key) and not s.extra_deck[p].any(func(c: CardData) -> bool: return Galaxy.is_available(s,p,c)): return {}
	var choices := {}
	var version := "removed" if u.card_data.id == "G2-119" else "bottom"
	for link: Dictionary in s.effect_chain.items:
		if link.source_zone != "hand" or link.face_down: continue
		var card: CardData = link.card
		if not A.spirit(card) and not Counters._pending_magic(s,p,link): continue
		if link.get("total_cost",card.total_cost) > 3: continue
		var title := "无效并%s · 连锁%d · %s" % ["移出游戏" if version == "removed" else "移回卡组底",link.chain_index,card.card_name]
		choices[title] = _messenger_cost.bind(s,p,s.cancel_hand_link.bind(link,version))
	return choices

static func _messenger_cost(s: GameState,p: int,after: Callable) -> Dictionary:
	var choices := A.pick(s,s.hand[p],"舍弃手牌",_discard_key.bind(s,p,"hand",after),Galaxy.is_key)
	if Galaxy.active(s,p):
		choices.merge(A.pick(s,s.extra_deck[p],"舍弃额外神键",_discard_key.bind(s,p,"extra_deck",after),Galaxy.is_key))
	return A.once(choices)

static func _discard_key(c: CardData,index: int,s: GameState,p: int,zone: String,after: Callable) -> Dictionary:
	if not s.discard_card(p,c,zone,index): return {}
	return PrintDuel.resolve(after)

static func _twinned_damage(s: GameState,u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	var select := func(t: UnitInstance) -> Dictionary:
		var strike := func(player: int) -> void:
			var n := Magic.entries(s,0,false).size()+Magic.entries(s,1,false).size()
			A.hit(s,player,n,u)
			if not s.is_game_over and A.affects(s,p,u.card_data,t,A.SPIRIT,true): A.hit(s,t,n,u)
		return A.once(A.players(s,p,"同受神圣伤害",strike))
	return A.units(s,p,u.card_data,[1-p,p],"神圣伤害 · 场上魔法数",select,Callable(),A.SPIRIT,true)

static func dream(s: GameState,p: int) -> Dictionary:
	var not_dark := func(c: CardData) -> bool: return not c.has_element(DARK)
	return A.optional(A.grave_banish(s,p,[1-p,p],not_dark))

static func _melon(s: GameState,p: int) -> void:
	A.heal(s,p,2)
	A.draw(s,p)

static func _protect(s: GameState,u: UnitInstance) -> void:
	for ally: UnitInstance in A.Members.all_units(s.boards[u.owner_id]):
		if ally == u or not A.affects(s,u.owner_id,u.card_data,ally,A.SPIRIT,true): continue
		if "飞马" in ally.card_data.subtypes or "精灵" in ally.card_data.subtypes:
			ally.temporary_prevent_all_damage = true

static func _banish_hand(s: GameState,event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	var remove := func(c: CardData,i: int) -> void: s.move_card_to_removed(p,c,"hand",i)
	return A.pick(s,s.hand[p],"移出自己的手牌",remove)

static func _christmas(s: GameState,p: int) -> Dictionary:
	A.draw(s,p,2)
	return A.discard(s,p) if not s.is_game_over else {}
