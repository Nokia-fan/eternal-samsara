extends RefCounted

const Units := preload("res://core/M1Units.gd")
const Activation := preload("res://core/PrintRunes.gd").Activation
const Search := preload("res://core/EarlySearch.gd")
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const MAIDS := ["SA-36","FH-116","PN-04"]
const BOGEYS := ["M7-34","M7-34v1"]
const IDS := MAIDS + BOGEYS + ["M4-05","FH-114","QX-54"]

static func options(s: GameState,u: UnitInstance) -> Dictionary:
	if not Units.active(s,u) or not s.has_priority(u.owner_id): return {}
	var p := u.owner_id
	var c := u.card_data
	if c.id in MAIDS:
		if not _maid_ready(s,u,c,p): return {}
		var key := "maid:%d" % u.get_instance_id()
		if s.used.has(key): return {}
		var action := Activation.new(s,p,c,key,_maid_ready.bind(s,u,c,p),Search.discard_choice.bind(s,1-p,true),u)
		action.pay_cost = Units.leave.bind(s,u,s.graveyard[p],u,true,false,p,false,false)
		return {"破坏自身 · 检视对方手牌并选一张舍弃":action.command()}
	var options := {}
	for q: int in ([1-p] if c.id in BOGEYS + ["M4-05"] else [1-p,p]):
		for target: UnitInstance in Units.all_units(s.boards[q],true):
			if _ready(s,u,c,p,target,false):
				var label := ("造成%d点火焰伤害" % (4 if c.id == "M4-05" else 3)) if c.id in ["M4-05","FH-114"] else "移出战魂"
				options[label+" · "+Units.label(p,target)] = _command(s,u,c,p,target,false)
			if c.id == "FH-114" and _ready(s,u,c,p,target,true):
				options["破坏交战中的战魂 · "+Units.label(p,target)] = _command(s,u,c,p,target,true)
	return options

static func _maid_ready(s: GameState,u: UnitInstance,c: CardData,p: int) -> bool:
	return u.owner_id == p and u.card_data == c and Units.active(s,u) and s.active_player_id == p \
		and not s.hand[1-p].is_empty() and (c.id != "SA-36" or s.mana_count(p,Enums.Element.DARK) >= 2)

static func _target(s: GameState,p: int,c: CardData,u: UnitInstance,battle: bool) -> bool:
	if u.card_data.card_type != SPIRIT or u.face_down or u not in Units.all_units(s.boards[u.owner_id]): return false
	if not Units.targetable(s,p,c,u,c.id in BOGEYS + ["QX-54"]): return false
	match c.id:
		"M4-05": return u.owner_id != p
		"FH-114": return u.card_data.total_cost <= 5 and (not battle or u in [s.battle_attacker,s.battle_defender])
		"QX-54": return u.card_data.total_cost <= 5
	return u.owner_id != p and (u.flies() or (not u.effects_suppressed_this_turn and
		(u.card_data.has_flash or u.learned(&"has_flash") or u.card_data.has_defense or u.learned(&"has_defense") or u.temporary_defense)))

static func _key(u: UnitInstance,battle: bool) -> String:
	return "self_then:%d:%d" % [u.get_instance_id(),int(battle)]

static func _ready(s: GameState,u: UnitInstance,c: CardData,p: int,target: UnitInstance,battle: bool) -> bool:
	if u.owner_id != p or u.card_data != c or not Units.active(s,u) or s.used.has(_key(u,battle)): return false
	if c.id == "FH-114":
		if s.mana_count(p,Enums.Element.FIRE) < 1 or s.mana_count(p,Enums.Element.LIGHT) < (2 if battle else 1): return false
		if battle and (not s.battle_attacker or not s.boards[p].has_card_name_containing("宙斯",true)): return false
	return _target(s,p,c,target.current_target(),battle)

static func _command(s: GameState,u: UnitInstance,c: CardData,p: int,target: UnitInstance,battle: bool) -> Callable:
	var ready := _ready.bind(s,u,c,p,target,battle)
	var action := _destroy.bind(s,u,c,p,target,battle)
	return Activation.new(s,p,c,_key(u,battle),ready,action,u).command()

static func _destroy(s: GameState,u: UnitInstance,c: CardData,p: int,target: UnitInstance,battle: bool) -> void:
	# 303.5–6。自身不是指定对象，唯一指定对象失效时整段不结算。
	if not _target(s,p,c,target.current_target(),battle): return
	# 826。即使对方先将原战魂送到相同墓地，也不能算本效果完成了破坏。
	if u.card_data != c or u.face_down or u not in Units.all_units(s.boards[u.owner_id]): return
	Units.leave(s,u,s.graveyard[u.owner_id],u,true,false,p,false,true,_follow.bind(s,p,c,u,target,battle))

static func _follow(s: GameState,p: int,c: CardData,source: UnitInstance,target: UnitInstance,battle: bool) -> void:
	var u := target.current_target()
	if s.is_game_over or not _target(s,p,c,u,battle): return
	if battle:
		Units.leave(s,u,s.graveyard[u.owner_id],source,true,false,p)
	elif c.id in ["FH-114","M4-05"]:
		var amount := 4 if c.id == "M4-05" else 3
		var hit := DamageResolver.hit(s,u,amount,source,false,true,c.id == "M4-05",{},true,false,{},p)
		if DamageResolver.apply_hit(s,u,hit,source,false,p):
			Units.leave(s,u,s.graveyard[u.owner_id],source,true,false,p)
	else:
		Units.leave(s,u,s.removed[u.owner_id],source,false,false,p)
