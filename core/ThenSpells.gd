extends RefCounted

const Damage := preload("res://core/DamageResolver.gd")
const Units := preload("res://core/M1Units.gd")
const Protection := preload("res://core/M23Protection.gd")
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const IDS := ["M4-90","C1-09","S8-42","KS-81"]

static func choices(s: GameState,p: int,c: CardData,preferred: UnitInstance) -> Dictionary:
	if not PrintDuel.Spells.legal(s,p,c): return {}
	var out := {}
	for side: int in [1-p,p]:
		for u: UnitInstance in Units.all_units(s.boards[side],true):
			if preferred and preferred != u: continue
			if not _harm_target(s,p,c,u): continue
			var label := "%s · %d点伤害" % [Units.label(p,u),_amount(c)]
			out[label] = _cast.bind(s,p,c,u,p)
	if c.id == "KS-81" and _cunning(s,p):
		for u: UnitInstance in Units.all_units(s.boards[p],true):
			if (not preferred or preferred == u) and _harm_target(s,p,c,u):
				out["计谋 · 伤害"+Units.label(p,u)] = EffectChain.preselect(_shield_options.bind(s,p,c,u))
		if not preferred and not s.player_immune_to(p,p):
			out["计谋 · 伤害我方玩家"] = EffectChain.preselect(_shield_options.bind(s,p,c,p))
	return out

static func _spirit(s: GameState,p: int,c: CardData,u: UnitInstance) -> bool:
	return u.card_data.card_type == SPIRIT and u in Units.all_units(s.boards[u.owner_id]) and Units.targetable(s,p,c,u)

## 303.5。入链后的战魂仍须符合卡文中的控制方限制。
## 计谋的防止对象另行检查，可作用于任一方战魂。
static func _harm_target(s: GameState,p: int,c: CardData,u: UnitInstance) -> bool:
	match c.id:
		"KS-81":
			if u.owner_id != p: return false
		"M4-90","C1-09":
			if u.owner_id == p: return false
	return _spirit(s,p,c,u)

static func _cunning(s: GameState,p: int) -> bool:
	for u: UnitInstance in Units.all_units(s.boards[p]):
		if u.card_data.card_type == SPIRIT and ("谋士" in u.card_data.subtypes or "策士" in u.card_data.subtypes): return true
	return false

static func _shield_options(s: GameState,p: int,c: CardData,target: Variant) -> Dictionary:
	var out := {"防止我方玩家受到的3点伤害":_cast.bind(s,p,c,target,p)}
	for side: int in [p,1-p]:
		for u: UnitInstance in Units.all_units(s.boards[side],true):
			if _spirit(s,p,c,u): out["防止3点伤害 · "+Units.label(p,u)] = _cast.bind(s,p,c,target,u)
	return out

static func _amount(c: CardData) -> int:
	match c.id:
		"S8-42": return 1
		"C1-09": return 13
	return 3

static func _cast(s: GameState,p: int,c: CardData,target: Variant,shield: Variant) -> Dictionary:
	return PrintDuel.M1Spells.Quick._play(s,p,c,_resolve.bind(s,p,c,target,shield))

static func _resolve(s: GameState,p: int,c: CardData,target: Variant,shield: Variant) -> void:
	var amount := _amount(c)
	if target is UnitInstance:
		damage_unit(s,p,c,target,amount,shield)
	elif not s.player_immune_to(p,p):
		s.apply_damage_to_player(p,amount,false,p,false,false,Damage.observe_player(_player_hit.bind(s,p,c,shield,amount)))

static func _player_hit(hit: Damage.Hit,s: GameState,p: int,c: CardData,shield: Variant,amount: int) -> void:
	if hit and hit.completed(p,amount): _protect(s,p,c,shield)

static func damage_unit(s: GameState,p: int,c: CardData,target: UnitInstance,amount: int,shield: Variant = null) -> void:
	var u := target.current_target()
	if not _harm_target(s,p,c,u): return
	var hit := Damage.hit(s,u,amount,null,false,true)
	Damage.apply_hit(s,u,hit,null,false,p,_unit_hit.bind(s,p,c,u,shield,amount,hit))

static func _unit_hit(destroyed: bool,s: GameState,p: int,c: CardData,u: UnitInstance,shield: Variant,amount: int,hit: Damage.Hit) -> void:
	var completed := hit.completed(u,amount)
	# 801.4–5。达到破坏条件时仍在场，先登记本次完整命中后的离场替代。
	if c.id == "M1-105" and completed: s.exile_on_leave[u] = true
	if destroyed: Units.leave(s,u,s.graveyard[u.owner_id],null,true,false,p)
	if not completed or s.is_game_over: return
	match c.id:
		"M4-90": s.heal_by_magic(p,3)
		"C1-09": s.heal_by_magic(p,5)
		"S8-42":
			if u in Units.all_units(s.boards[u.owner_id]): u.no_attack_this_turn = true
		"KS-81": _protect(s,p,c,shield)

static func _protect(s: GameState,p: int,c: CardData,shield: Variant) -> void:
	if s.is_game_over: return
	if shield is UnitInstance:
		var u: UnitInstance = shield.current_target()
		if _spirit(s,p,c,u): Protection.add(s,"absorb",u,3)
	elif shield == p and not s.player_immune_to(p,p):
		var key := "M1-106:%d" % p
		s.used[key] = int(s.used.get(key,0)) + 3
