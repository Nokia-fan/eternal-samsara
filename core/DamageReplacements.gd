extends RefCounted

const Units := preload("res://core/M1Units.gd")
const Magic := preload("res://core/FieldMagic.gd")
const Damage := preload("res://core/DamageResolver.gd")
const StoneAction := preload("res://core/StoneAction.gd")
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const ARROWS := "P3-S37"

# 只看施放时的直接伤害。防止、转移、赋予起动式效果和另行触发的伤害不算。
static var _spell_damage := RegEx.create_from_string("造[成出](?:[0-9XxY一二三四五六七八九十]|合共|总共|等于|等同于|与)[^。，,；]*伤害")

static func _damaging_spell(link: Dictionary,q: int) -> bool:
	if link.controller != q or link.source_zone != "hand" or link.face_down: return false
	var card: CardData = link.card
	if not Magic.is_spell(card): return false
	for line: String in card.effect_text.split("\n",false):
		if "起动" in line or "触发" in line or "自动" in line or "规则" in line: continue
		if _spell_damage.search(line.replace(" ","")): return true
	return false

static func arrow_choices(s: GameState,p: int,c: CardData,preferred: UnitInstance) -> Dictionary:
	if not PrintDuel.Spells.legal(s,p,c): return {}
	var ready := false
	for u: UnitInstance in s.boards[p].get_attack_units() + s.boards[p].get_guard_units():
		if u.face_down or (u.card_data.card_type == SPIRIT and "策士" in u.card_data.subtypes):
			ready = true
			break
	if not ready: return {}
	var q := 1-p
	var out := {}
	for u: UnitInstance in Units.all_units(s.boards[q],true):
		if (not preferred or preferred == u) and Units.targetable(s,p,c,u):
			out[Units.label(p,u)+" · 下一次伤害改为治疗6点"] = _arrow.bind(s,p,c,{"unit":u})
	if preferred: return out
	for link: Dictionary in s.effect_chain.items:
		if not _damaging_spell(link,q): continue
		var label := "对方使用中的魔法 · 连锁 %d · %s · 下一次伤害改为治疗6点" % [link.chain_index,link.card.card_name]
		out[label] = _arrow.bind(s,p,c,{"link":link})
	for item: Dictionary in Magic.entries(s,q,true,c,true):
		out[Magic.target_label(p,q,item)+" · 下一次伤害改为治疗6点"] = _arrow.bind(s,p,c,{"magic":item})
	var board := s.boards[q]
	if board.formation_slot and not s.east_wind_blocks(q,p,c):
		out["对方阵型 · "+board.formation_slot.card_name] = _arrow.bind(s,p,c,{"formation":board.formation_generation,"card":board.formation_slot})
	for i in s.stones[q].size():
		var serial := s.stone_id(q,i)
		if s.can_target_stone(q,serial,p):
			out["对方法力石%d · 下一次伤害改为治疗6点" % (i+1)] = _arrow.bind(s,p,c,{"stone":serial})
	return out

static func _arrow(s: GameState,p: int,c: CardData,target: Dictionary) -> Dictionary:
	return PrintDuel.M1Spells.Quick._play(s,p,c,_mark.bind(s,p,c,target))

static func _mark(s: GameState,p: int,c: CardData,target: Dictionary) -> void:
	var q := 1-p
	var token: Variant
	if target.has("unit"):
		var u: UnitInstance = target.unit.current_target()
		if u.owner_id == q and u in Units.all_units(s.boards[q]) and Units.targetable(s,p,c,u): token = u
	elif target.has("link"):
		for link: Dictionary in s.effect_chain.items:
			if not is_same(link,target.link) or not _damaging_spell(link,q): continue
			# 同印卡共用 CardData，连锁序号可复用。仅标记这一次使用，不持有其回调。
			if not link.has("damage_source"): link.damage_source = RefCounted.new()
			token = link.damage_source
			break
	elif target.has("magic"):
		if Magic.present(s,q,target.magic,c,true): token = _magic_token(q,target.magic)
	elif target.has("formation"):
		if s.boards[q].formation_slot == target.card and s.boards[q].formation_generation == target.formation and not s.east_wind_blocks(q,p,c):
			token = "formation:%d:%d" % [q,target.formation]
	elif s.can_target_stone(q,target.stone,p):
		token = "stone:%d:%d" % [q,target.stone]
	if token == null: return
	var marks: Array = s.used.get(ARROWS,[])
	marks.append({"side":p,"source":token})
	s.used[ARROWS] = marks

static func _magic_token(p: int,item: Dictionary) -> Variant:
	if item.zone == "enchant": return item.attachment
	return "magic:%d:%d:%d" % [p,item.index,item.generation]

static func source_token(s: GameState,p: int,c: CardData,zone: String,unit: UnitInstance,slot: int,action: Callable) -> Variant:
	match zone:
		"field": return unit
		"magic":
			var model := action.get_object() as EffectChain.ActivatedModel
			if model and not model.magic_entry.is_empty(): return _magic_token(p,model.magic_entry)
			var b := s.boards[p]
			if slot < 0 and b.magic_slots.count(c) == 1: slot = b.magic_slots.find(c)
			if slot >= 0 and slot < b.magic_slots.size() and b.magic_slots[slot] == c:
				return "magic:%d:%d:%d" % [p,slot,b.magic_generation[slot]]
		"mana":
			var stone := action.get_object() as StoneAction
			if stone: return "stone:%d:%d" % [p,stone.serial]
		"formation":
			if s.boards[p].formation_slot == c: return "formation:%d:%d" % [p,s.boards[p].formation_generation]
	return null

static func _source(s: GameState,hit: Damage.Hit) -> Variant:
	if hit.source: return hit.source
	if s._scope_unit: return s._scope_unit
	if s.effect_chain.is_resolving and s.current_effect_card == s.effect_chain.current_card:
		return s.effect_chain.current_damage_source
	return null

static func _same_source(first: Variant,second: Variant) -> bool:
	if first is UnitInstance and second is UnitInstance: return first.current_target() == second.current_target()
	return is_same(first,second)

static func replace_with_healing(s: GameState,hit: Damage.Hit,controller: int) -> bool:
	if not s.used.has(ARROWS): return false
	var source: Variant = _source(s,hit)
	if source == null: return false
	var marks: Array = s.used[ARROWS]
	for i in range(marks.size()-1,-1,-1):
		var item: Dictionary = marks[i]
		if controller != 1-item.side or not _same_source(item.source,source): continue
		marks.remove_at(i)
		replace(hit)
		s.heal_by_magic(item.side,6)
		return true
	return false

static func replace(hit: Damage.Hit) -> void:
	hit.decided = true
	hit.replaced = true
	hit.amount = 0
	hit.prevented = 0

static func goddess(s: GameState,p: int,hit: Damage.Hit) -> UnitInstance:
	if s.destiny_sea[p].is_empty(): return null
	for u: UnitInstance in Units.all_units(s.boards[p]):
		if not u.has_skill("M11-48") or not Units.active(s,u) or PrintDuel.FantasyDamage.non_keyword_suppressed(s,u): continue
		if s.used.has(goddess_key(u)): continue
		if hit.target is int or hit.target == u: return u
	return null

static func goddess_key(u: UnitInstance) -> String:
	return "M11-48:damage:%d" % u.get_instance_id()
