extends RefCounted
## 使用、效果放置和变幻进场分别传入，避免重复触发同名文本。
const R := preload("res://core/EarlyRules.gd")
const Search := preload("res://core/EarlySearch.gd")
const Auras := preload("res://core/EarlyAuras.gd")
const Targets := preload("res://core/EarlyTargets.gd")

static func on_place(c: CardData) -> bool:
	return c.id in ["G1-01","G1-04","G1-11","G1-20","G1-21","G1-40","G1-46","G1-58","G1-67","G1-68","G1-82","S2-06"]

static func choices(s: GameState,u: UnitInstance,played: bool) -> Dictionary:
	var c := u.card_data
	var p := u.owner_id
	if not R.active(s,u) or u.effects_suppressed_this_turn: return {}
	var out := {}
	match c.id:
		"G1-01","G1-31","G1-67","G1-82":
			if not played and c.id == "G1-31": return {}
			return Search.recover(s,p,c.id)
		"G1-04": return Search.offer(s,p,"长老",10,10,true)
		"G1-11":
			out["本回合防止我方玩家受到的所有伤害"] = _protection.bind(s,p)
		"G1-20": return R.optional(Targets.movement(s,p,c),"不换区")
		"G1-21":
			for target: UnitInstance in R.field_units(s,p,c,[1-p,p],true):
				out["回手 · "+R.label(p,target)] = R.move.bind(s,p,c,target,s.hand[target.owner_id])
			R.optional(out,"不回手")
		"G1-40": return Search.offer(s,p,"天启",6,2)
		"G1-46":
			for item: Dictionary in R.Magic.entries(s,p):
				if "神键" not in item.card.subtypes: continue
				for target: UnitInstance in R.field_units(s,p,c,[1-p]):
					out["破坏%s → %s · 4点神圣伤害" % [item.label,R.label(p,target)]] = _blade.bind(s,u,item,target)
			R.optional(out,"不破坏神键")
		"G1-58":
			for scar: CardData in s.graveyard[p]:
				if not s.can_move_grave(p,scar) or scar.card_name != "愤怒的爪痕" or not Auras.can_attach(s,p,scar,u): continue
				out["从墓地结界 · "+scar.card_name] = _scar.bind(s,u,scar)
			R.optional(out,"不结界")
		"G1-68": return R.optional(Targets.units_and_arms(s,p,c,true),"不破坏")
		"S1-02":
			if played: return R.optional(Targets.return_cards(s,p,c,[1-p,p]),"不回手")
		"S2-06": return Targets.magnet(s,u)
	return out

static func _protection(s: GameState,p: int) -> void:
	s.used["prevent_player_dmg%d" % p] = true

static func _blade(s: GameState,u: UnitInstance,item: Dictionary,victim: UnitInstance) -> void:
	if not R.Magic.destroy(s,u.owner_id,item): return
	if R.target(s,u.owner_id,u.card_data,victim): R.damage(s,victim,4,u,true)

static func _scar(s: GameState,u: UnitInstance,c: CardData) -> void:
	var p := u.owner_id
	if c not in s.graveyard[p] or not s.can_move_grave(p,c) or not Auras.can_attach(s,p,c,u): return
	s.graveyard[p].erase(c)
	Auras.attach(s,p,c,u)
