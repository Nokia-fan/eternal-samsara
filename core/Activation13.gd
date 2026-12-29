extends RefCounted

const Units := preload("res://core/M1Units.gd")
const Magic := preload("res://core/FieldMagic.gd")
const Boost := preload("res://core/M23Actions.gd")
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const IDS := ["M6-01","M6-07","M6-08","M6-09","M9-42","M12-46","P1-63","S9-74","S11-B01"]
const PETRIFY := "石化"

static func options(s: GameState, host: UnitInstance) -> Dictionary:
	var options := {}
	for u: UnitInstance in Units.instances(host):
		if not _active(s,u): continue
		var p := u.owner_id
		var key := "%s:activation:%d" % [u.card_data.id,u.get_instance_id()]
		var choices := _choices(s,u)
		if u != host:
			var rider_choices := {}
			for title: String in choices:
				rider_choices["乘员%d · %s · %s" % [Units.instances(host).find(u),u.card_data.card_name,title]] = choices[title]
			choices = rider_choices
		options.merge(preload("res://core/ActivatedEffect.gd").wrap(s,p,key,choices,
			2 if u.card_data.id == "M6-09" else 1,_active.bind(s,u),Callable(),u))
	return options

static func _active(s: GameState,u: UnitInstance) -> bool:
	return u.card_data.id in IDS and Units.active(s,u) and not preload("res://core/FantasyDamage.gd").non_keyword_suppressed(s,u)

static func _choices(s: GameState,u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	match u.card_data.id:
		"M6-01": return {"帕布 · 本回合我方受到的伤害减 2":_ward_player.bind(s,p)}
		"M6-07","M6-08","S11-B01": return _target_choices(s,u)
		"M6-09": return {"大灰狼 · 破坏自身及全场战魂":_wolf.bind(s,p,u,u.card_data)}
		"M9-42":
			var choices := {"莱娜 · 放置石化指示物":_petrify.bind(s,u,0)}
			if petrify_serial(u) > 0:
				choices["莱娜 · 移除石化指示物"] = _petrify.bind(s,u,-1)
			return choices
		"M12-46": return {"空神座 · 按手牌数量变更攻击力":_osiris.bind(s,p,u)}
		"P1-63": return {"吕布 · 每张敌方战魂使组群得到 +3/+3":_lu_boost.bind(s,p,u)}
		"S9-74":
			if not u.temporary_stat_exchange_blocked:
				return {"布鲁图斯 · 互换攻击力和防御力":_swap.bind(s,u)}
	return {}

static func _present(s: GameState,u: UnitInstance) -> bool:
	return u in Units.all_units(s.boards[u.owner_id])

static func _ward_player(s: GameState,p: int) -> void:
	var key := "M6-01:damage:%d" % p
	s.used[key] = int(s.used.get(key,0)) + 2

static func _target_choices(s: GameState,u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	var source := u.card_data
	var choices := {}
	for side: int in [1-p,p]:
		for other: UnitInstance in Units.all_units(s.boards[side]):
			if source.id == "S11-B01":
				if side != p:
					choices["疾速重击 · 读取防御力 · "+Units.label(p,other)] = _silo.bind(s,u,other)
				continue
			if other.card_data.card_type != SPIRIT or not Units.targetable(s,p,source,other): continue
			var title := "禁止移动及攻击" if source.id == "M6-07" else "免疫战魂效果"
			choices["大灰狼 · "+title+" · "+Units.label(p,other)] = _wolf_target.bind(s,p,source,other)
		if source.id == "M6-08":
			for item: Dictionary in Magic.entries(s,side,true,source,side != p):
				choices["大灰狼 · 免疫战魂效果 · "+Magic.target_label(p,side,item)] = _ward_magic.bind(s,p,source,side,item)
	return choices

static func _wolf_target(s: GameState,p: int,source: CardData,target: UnitInstance) -> void:
	var u := target.current_target()
	if not _present(s,u) or u.card_data.card_type != SPIRIT or not Units.targetable(s,p,source,u): return
	if source.id == "M6-07":
		u.temporary_move_prohibition = true
		u.no_attack_this_turn = true
	else:
		u.temporary_spirit_immunity = true
	s.refresh_print_effects()

static func _ward_magic(s: GameState,p: int,source: CardData,side: int,item: Dictionary) -> void:
	if not Magic.present(s,side,item,source,side != p): return
	if item.zone == "magic":
		s.used[magic_ward_key(s.boards[side],item.generation)] = true
	else:
		item.attachment.m6_spirit_ward_turn = s.current_turn
	s.refresh_print_effects()

static func magic_ward_key(board: BoardState,generation: int) -> String:
	return "M6-08:magic:%d:%d" % [board.get_instance_id(),generation]

static func _petrify(s: GameState,source: UnitInstance,remove: int) -> void:
	var u := source.current_target()
	if not _present(s,u) or not u.allows_effect(source.owner_id,source.card_data): return
	if remove < 0:
		var serial := petrify_serial(u)
		if serial > 0 and u.remove_counter(serial) and u.is_destroyed():
			Units.leave(s,u,s.graveyard[u.owner_id],source,true)
	else:
		u.add_named_counter(PETRIFY)
	s.refresh_print_effects()

static func petrify_serial(u: UnitInstance) -> int:
	for item: Dictionary in u._counters:
		if item.name == PETRIFY: return item.serial
	return 0

static func _osiris(s: GameState,p: int,source: UnitInstance) -> void:
	var u := source.current_target()
	if not _present(s,u) or not u.allows_effect(p,source.card_data): return
	Boost.boost(u,s.hand[p].size()*1000-u.current_ap,0)
	u.temporary_no_player_damage = true
	u.temporary_full_card_immunity = true
	s.refresh_print_effects()

static func _swap(s: GameState,source: UnitInstance) -> void:
	var u := source.current_target()
	if not _present(s,u) or u.temporary_stat_exchange_blocked or not u.allows_effect(source.owner_id,source.card_data): return
	var ap := u.current_ap
	var dp := u.current_dp
	Boost.boost(u,dp-ap,ap-dp)
	s.refresh_print_effects()

static func _silo(s: GameState,source: UnitInstance,target: UnitInstance) -> void:
	var u := source.current_target()
	var other := target.current_target()
	if not _present(s,u) or not _present(s,other) or other.owner_id == source.owner_id: return
	if not u.allows_effect(source.owner_id,source.card_data): return
	Boost.boost(u,maxi(0,other.current_dp),0)
	s.refresh_print_effects()

static func blocks_entry(board: BoardState,c: CardData) -> bool:
	if c.card_type != SPIRIT or c.id == "P1-64": return false
	for u: UnitInstance in Units.all_units(board):
		if u.has_skill("P1-63"): return true
	return false

static func lu_entry(s: GameState,u: UnitInstance) -> Dictionary:
	if not _active(s,u): return {}
	return {"吕布 · 破坏我方战区其他卡牌":_lu_sweep.bind(s,u)}

static func _lu_sweep(s: GameState,u: UnitInstance) -> void:
	var p := u.owner_id
	var members := Units.all_units(s.boards[p])
	members.reverse()
	for ally: UnitInstance in members:
		for arm: Dictionary in ally.attached_arms.duplicate():
			if preload("res://core/EarlyTargets.gd").separate(ally,arm):
				preload("res://core/PrintArms.gd").leave(s,ally,arm.card,u,arm.get("owner_id",ally.true_owner()),true)
		if ally != u.current_target() and Units.targetable(s,p,u.card_data,ally):
			Units.leave(s,ally,s.graveyard[p],u,true,false,p)
	s.refresh_print_effects()

static func _lu_boost(s: GameState,p: int,source: UnitInstance) -> void:
	var amount := 0
	for enemy: UnitInstance in Units.all_units(s.boards[1-p]):
		if enemy.card_data.card_type == SPIRIT: amount += 3
	if amount <= 0: return
	for ally: UnitInstance in preload("res://core/DiyLuBu.gd")._group(s,source.current_target()):
		if ally.owner_id == p and Units.targetable(s,p,source.card_data,ally):
			Boost.boost(ally,amount,amount)
	s.refresh_print_effects()

static func _wolf(s: GameState,p: int,source: UnitInstance,card: CardData) -> void:
	var members := Units.all_units(s.boards[p]) + Units.all_units(s.boards[1-p])
	var current := source.current_target()
	var total := {"amount":0,"pending":1}
	var destroyed := _wolf_destroyed.bind(weakref(s),p,source,total)
	var saved := _wolf_saved.bind(weakref(s),p,source,total)
	for u: UnitInstance in members:
		if u.card_data.card_type != SPIRIT: continue
		if u != current and not Units.targetable(s,p,card,u): continue
		var d := preload("res://core/PrintDestruction.gd")
		if not d.pending(s,u).is_empty(): continue
		total.pending += 1
		if Units.leave(s,u,s.graveyard[u.owner_id],source,true,false,p,false,true,destroyed): continue
		var pending := d.pending(s,u)
		if pending.is_empty(): saved.call()
		else: pending.after_save = saved
	s.refresh_print_effects()
	saved.call()

static func _wolf_destroyed(ref: WeakRef,p: int,source: UnitInstance,total: Dictionary) -> void:
	total.amount += 3
	_wolf_saved(ref,p,source,total)

static func _wolf_saved(ref: WeakRef,p: int,source: UnitInstance,total: Dictionary) -> void:
	total.pending -= 1
	var s := ref.get_ref() as GameState
	if total.pending == 0 and s and total.amount > 0:
		s.with_effect_scope("activation",p,_wolf_damage.bind(s,p,source,total.amount),false,source.card_data,source)

static func _wolf_damage(s: GameState,p: int,source: UnitInstance,amount: int) -> Dictionary:
	preload("res://core/EarlyCombat.gd").special(s,source,1-p,amount)
	return {}
