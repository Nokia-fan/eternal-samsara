extends RefCounted

const Magic := preload("res://core/FieldMagic.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const Damage = preload("res://core/DamageResolver.gd")
const CardDatabase = preload("res://data/cards/CardDatabase.gd")

## C01's printed rule effect is offered from hand and graveyard. Each menu entry
## includes the exile cost and the destination slot, so a player cannot pay and
## then cancel before choosing where C01 enters.
static func hand_choices(s:GameState,p:int,c:CardData) -> Dictionary:
	if c.id != "S12-C01" or c not in s.hand[p] or not s.has_priority(p) or not _threshold(s,p,2,1): return {}
	return _transform_options(s,p,c,"hand")

static func graveyard_choices(s:GameState,p:int,c:CardData) -> Dictionary:
	if c.id != "S12-C01" or c not in s.graveyard[p] or not s.has_priority(p) or not _threshold(s,p,2,1): return {}
	return _transform_options(s,p,c,"graveyard")

static func _transform_options(s:GameState,p:int,c:CardData,origin:String) -> Dictionary:
	if c.is_unique_on_field and s.boards[p].has_unit_named(c.card_name): return {}
	var out := {}
	for cost:CardData in s.hand[p]:
		if cost.card_type != Enums.CardType.BATTLE_SPIRIT or "迪亚比露" not in cost.card_name: continue
		for zone:Enums.ZoneType in [ATK,DEF]:
			for slot in 3:
				if not s.boards[p].is_slot_empty(zone,slot): continue
				var zone_text := "攻%d" % (slot+1) if zone == ATK else "防%d" % (slot+1)
				out["暗2无1 · 移出「%s」· %s→%s" % [cost.card_name,"手牌" if origin == "hand" else "墓地",zone_text]] = _transform.bind(s,p,c,cost,origin,zone,slot)
	return out

static func _transform(s:GameState,p:int,c:CardData,cost:CardData,origin:String,zone:Enums.ZoneType,slot:int) -> Dictionary:
	var source:Array = s.hand[p] if origin == "hand" else s.graveyard[p]
	if c not in source or cost not in s.hand[p] or not s.can_resolve_effect_for(p): return {}
	if not _threshold(s,p,2,1) or not s.boards[p].is_slot_empty(zone,slot): return {}
	if c.is_unique_on_field and s.boards[p].has_unit_named(c.card_name): return {}
	var source_index := source.find(c)
	source.erase(c)
	var unit := UnitInstance.new(c,p,slot,zone)
	if not s.boards[p].place_unit(unit,zone,slot):
		source.insert(source_index,c)
		return {}
	if not s.move_card_to_removed(p,cost,"hand"):
		s.boards[p].remove_unit(zone,slot)
		source.insert(source_index,c)
		return {}
	s.rule_action_resolved(p)
	return {}

static func removed_choices(_s:GameState,_p:int,_c:CardData) -> Dictionary:
	return {}

static func activation_options(s:GameState,u:UnitInstance) -> Dictionary:
	if not u or not s.has_priority(u.owner_id) or u.effects_suppressed_this_turn: return {}
	if u not in s.boards[u.owner_id].face_up_units(true): return {}
	match u.card_data.id:
		"S12-C01": return _copy_effect_options(s,u)
		"S12-C02": return _search_options(s,u,"S12-C02")
		"S12-C04": return _damage_player_options(s,u,"S12-C04")
		"S12-C05": return _destroy_magic_options(s,u,"S12-C05")
		"S12-C06": return _aoe_options(s,u,"S12-C06")
		"S12-C07": return _targeted_exile_options(s,u,"S12-C07",5,false)
		"S12-C08":
			if not _threshold(s,u.owner_id,2,4): return {}
			return _targeted_exile_options(s,u,"S12-C08",0,true)
	return {}

static func status_text(s:GameState,u:UnitInstance) -> String:
	if not u or not u.card_data.id.begins_with("S12-"): return ""
	var lines:PackedStringArray = []
	if u.card_data.id == "S12-C01":
		if u.s12_copied_effects.is_empty():
			lines.append("已获得效果：无")
		else:
			var names:PackedStringArray = []
			for id:String in u.s12_copied_effects:
				var source:CardData = CardDatabase.get_card(id)
				if source: names.append(source.card_name)
			lines.append("已获得效果："+"、".join(names))
		lines.append("复制效果可用：%d" % _available_copy_count(s,u))
	else:
		lines.append("本回合起动：已用" if s.used.has(_ability_key(u,u.card_data.id)) else "本回合起动：可用")
	return " · ".join(lines)

static func _available_copy_count(s:GameState,u:UnitInstance) -> int:
	var count := 0
	for card:CardData in s.removed[u.owner_id]:
		if _copyable(card) and card.id not in u.s12_copied_effects: count += 1
	return count

static func _copy_effect_options(s:GameState,u:UnitInstance) -> Dictionary:
	var out := {}
	if not _used(s,u,"copy"):
		for card:CardData in s.removed[u.owner_id]:
			if _copyable(card) and card.id not in u.s12_copied_effects:
				out["获得被移出效果 · "+card.card_name] = _copy_effect.bind(s,u,card.id)
	for id:String in u.s12_copied_effects:
		var choices := _copied_activation_options(s,u,id)
		for label:String in choices: out[label] = choices[label]
	return out

static func _copy_effect(s:GameState,u:UnitInstance,id:String) -> Dictionary:
	if not u or s.used.has(_ability_key(u,"copy")) or id in u.s12_copied_effects: return {}
	var found := false
	for card:CardData in s.removed[u.owner_id]:
		if card.id == id and _copyable(card): found = true
	if not found: return {}
	u.s12_copied_effects.append(id)
	s.used[_ability_key(u,"copy")] = true
	return {}

static func _copyable(card:CardData) -> bool:
	return card != null and card.card_type == Enums.CardType.BATTLE_SPIRIT and "迪亚比露" in card.card_name and card.id in ["S12-C02","S12-C03","S12-C04","S12-C05","S12-C06","S12-C07","S12-C08"]

static func _copied_activation_options(s:GameState,u:UnitInstance,id:String) -> Dictionary:
	return _ability_options(s,u,id,"copy:"+id)

static func _ability_options(s:GameState,u:UnitInstance,id:String,key_id:String) -> Dictionary:
	match id:
		"S12-C02": return _search_options(s,u,key_id)
		"S12-C04": return _damage_player_options(s,u,key_id)
		"S12-C05": return _destroy_magic_options(s,u,key_id)
		"S12-C06": return _aoe_options(s,u,key_id)
		"S12-C07": return _targeted_exile_options(s,u,key_id,5,false)
		"S12-C08":
			if not _threshold(s,u.owner_id,2,4): return {}
			return _targeted_exile_options(s,u,key_id,0,true)
	return {}

static func _search_options(s:GameState,u:UnitInstance,key_id:String) -> Dictionary:
	if _used(s,u,key_id): return {}
	var out := {}
	for cost:CardData in s.hand[u.owner_id]:
		var amount := cost.total_cost
		var matched := false
		for candidate:CardData in s.deck[u.owner_id].slice(0,amount):
			if _diabiel(candidate):
				matched = true
				out["移出「%s」· 检视顶%d张并检索" % [cost.card_name,amount]] = _search.bind(s,u,cost,amount,key_id)
		# Search remains a valid choice even when the current top cards contain
		# no hit; the card is still exiled and the deck is shuffled on resolution.
		if not matched:
			out["移出「%s」· 检视顶%d张（可能无命中）" % [cost.card_name,amount]] = _search.bind(s,u,cost,amount,key_id)
	return out

static func _search(s:GameState,u:UnitInstance,cost:CardData,amount:int,key_id:String) -> Dictionary:
	var p := u.owner_id
	if not u or _used(s,u,key_id) or cost not in s.hand[p]: return {}
	if not s.move_card_to_removed(p,cost,"hand"): return {}
	_mark(s,u,key_id)
	var out := {}
	for candidate:CardData in s.deck[p].slice(0,amount):
		if _diabiel(candidate): out["展示并加入手牌 · "+candidate.card_name] = _take_search.bind(s,p,candidate)
	if out.is_empty(): s.deck[p].shuffle()
	return out

static func _take_search(s:GameState,p:int,c:CardData) -> void:
	if c in s.deck[p]:
		s.deck[p].erase(c)
		s.hand[p].append(c)
	s.deck[p].shuffle()

static func _damage_player_options(s:GameState,u:UnitInstance,key_id:String) -> Dictionary:
	if _used(s,u,key_id): return {}
	return {"起动 · 对方受到2点暗伤":_use.bind(s,u,key_id,s.apply_damage_to_player.bind(1-u.owner_id,2,false,u.owner_id))}

static func _destroy_magic_options(s:GameState,u:UnitInstance,key_id:String) -> Dictionary:
	if _used(s,u,key_id): return {}
	var out := {}
	for cost:CardData in s.hand[u.owner_id]:
		if cost.card_type != Enums.CardType.BATTLE_SPIRIT or "恶魔" not in cost.subtypes: continue
		var owner := 1-u.owner_id
		for item: Dictionary in Magic.entries(s,owner,true,u.card_data,true):
			out["移出恶魔「%s」· 破坏对方魔法 · %s" % [cost.card_name,item.label]] = _exile_destroy_magic.bind(s,u,key_id,cost,owner,item)
	return out

static func _exile_destroy_magic(s:GameState,u:UnitInstance,key_id:String,cost:CardData,owner:int,item:Dictionary) -> Dictionary:
	if not u or _used(s,u,key_id) or cost not in s.hand[u.owner_id] or not Magic.present(s,owner,item,u.card_data,true): return {}
	if not s.move_card_to_removed(u.owner_id,cost,"hand"): return {}
	_mark(s,u,key_id)
	Magic.destroy(s,owner,item,true)
	return {}

static func _aoe_options(s:GameState,u:UnitInstance,key_id:String) -> Dictionary:
	if _used(s,u,key_id): return {}
	var targets := _field_targets(s,u.owner_id,true,false,false,false,u,true,true)
	if targets.is_empty(): return {}
	return {"起动 · 对自身以外所有战魂各造成3点暗伤（%d个目标）" % targets.size():_resolve_aoe.bind(s,u,key_id,targets)}

static func _resolve_aoe(s:GameState,u:UnitInstance,key_id:String,targets:Array[Dictionary]) -> Dictionary:
	if not u or _used(s,u,key_id): return {}
	_mark(s,u,key_id)
	var destroyed:Array[UnitInstance] = []
	for target_data:Dictionary in targets:
		var target:UnitInstance = target_data.unit
		if not _unit_is_on_field(s,target): continue
		if target.owner_id != u.owner_id and target.immune_to_opponent_battle_spirit_effects(): continue
		if s.boards[target.owner_id].prevents_special_damage(target): continue
		if Damage.deal(s,target,3,u): destroyed.append(target)
	for target:UnitInstance in destroyed:
		if _unit_is_on_field(s,target): s.leave_field(target,s.graveyard[target.owner_id],null,false,true)
	return Damage.choices(s,0)

static func _targeted_exile_options(s:GameState,u:UnitInstance,key_id:String,damage:int,destroy:bool) -> Dictionary:
	if _used(s,u,key_id): return {}
	var out := {}
	for cost:CardData in s.hand[u.owner_id]:
		if cost.card_type != Enums.CardType.BATTLE_SPIRIT or "恶魔" not in cost.subtypes: continue
		var targets := _field_targets(s,u.owner_id,destroy,destroy,destroy,destroy,u,false,false)
		if not destroy:
			targets = _field_targets(s,u.owner_id,true,false,false,false,u,true,false)
		for target_data:Dictionary in targets:
			if destroy and target_data.kind == "formation" and not preload("res://core/Formations.gd").allows_destruction(s,target_data.owner,u.owner_id): continue
			var target_card:CardData = target_data.card
			var action := "破坏" if destroy else "暗伤%d" % damage
			out["移出恶魔「%s」· %s · %s" % [cost.card_name,action,_target_label(target_data,u.owner_id)]] = _exile_target.bind(s,u,key_id,cost,target_data,damage,destroy)
	return out

static func _exile_target(s:GameState,u:UnitInstance,key_id:String,cost:CardData,target_data:Dictionary,damage:int,destroy:bool) -> Dictionary:
	if not u or _used(s,u,key_id) or cost not in s.hand[u.owner_id] or not _target_is_on_field(s,target_data): return {}
	var target_card:CardData = target_data.card
	if str(target_data.kind) == "unit" and int(target_data.owner) != u.owner_id:
		var target_unit:UnitInstance = target_data.unit
		if target_unit.immune_to_opponent_battle_spirit_effects(): return {}
	if not s.move_card_to_removed(u.owner_id,cost,"hand"): return {}
	_mark(s,u,key_id)
	if destroy:
		_remove_field_card(s,target_data,false)
		return {}
	return _hit(s,target_data.unit,damage,u)

static func attack_trigger_options(s:GameState,u:UnitInstance) -> Dictionary:
	if not u or u.card_data.id != "S12-C09" or not s.has_priority(u.owner_id): return {}
	if u.effects_suppressed_this_turn or _used(s,u,"attack_banish"): return {}
	if not _threshold(s,u.owner_id,3,4): return {}
	var targets := _field_targets(s,u.owner_id,true,true,true,true,u)
	if targets.size() < 3: return {}
	return _banish_options(s,u,[])

static func _banish_options(s:GameState,u:UnitInstance,chosen:Array[Dictionary]) -> Dictionary:
	var out := {}
	for target_data:Dictionary in _field_targets(s,u.owner_id,true,true,true,true,u):
		if _target_was_chosen(chosen,target_data): continue
		out["触发 · 选择移出目标 %d/3 · %s" % [chosen.size()+1,_target_label(target_data,u.owner_id)]] = _banish_target.bind(s,u,chosen.duplicate(),target_data)
	return out

static func _target_was_chosen(chosen:Array[Dictionary],target_data:Dictionary) -> bool:
	for previous:Dictionary in chosen:
		if str(previous.kind) != str(target_data.kind) or int(previous.owner) != int(target_data.owner) or int(previous.slot) != int(target_data.slot): continue
		if previous.get("zone") != target_data.get("zone"): continue
		if target_data.kind == "magic" and target_data.item.zone == "enchant" and not is_same(previous.item.attachment,target_data.item.attachment): continue
		return true
	return false

static func _banish_target(s:GameState,u:UnitInstance,chosen:Array[Dictionary],target_data:Dictionary) -> Dictionary:
	if not u or _used(s,u,"attack_banish") or not _target_is_on_field(s,target_data): return {}
	if _target_was_chosen(chosen,target_data): return {}
	if str(target_data.kind) == "unit" and int(target_data.owner) != u.owner_id:
		var unit:UnitInstance = target_data.unit
		if unit.immune_to_opponent_battle_spirit_effects(): return {}
	chosen.append(target_data)
	if chosen.size() < 3:
		return _banish_options(s,u,chosen)
	_mark(s,u,"attack_banish")
	# All three objects are selected before any move resolves, matching the
	# activation-time target rule. Queued banish triggers are handled afterward.
	for selected:Dictionary in chosen:
		if not _target_is_on_field(s,selected): continue
		if str(selected.kind) == "unit" and int(selected.owner) != u.owner_id:
			var selected_unit:UnitInstance = selected.unit
			if selected_unit.immune_to_opponent_battle_spirit_effects(): continue
		_remove_field_card(s,selected,true)
	return {}

static func entry_options(s:GameState,u:UnitInstance) -> Dictionary:
	if not u or "迪亚比露" not in u.card_data.card_name: return {}
	return _m9_64_options(s,u.owner_id,false)

static func _m9_64_options(s:GameState,p:int,include_decline:bool) -> Dictionary:
	if s.available_mana(p).count(Enums.Element.DARK) < 2: return {}
	for card:CardData in s.graveyard[p]:
		if card.id == "M9-64":
			var out := {"规则 · 暗2 · %s从墓地回手" % card.card_name:_recover.bind(s,p,card)}
			if include_decline:
				out["不发动 · 其余%s留在墓地" % card.card_name] = func() -> void: pass
			return out
	return {}

static func _recover(s:GameState,p:int,c:CardData) -> Dictionary:
	if c in s.graveyard[p] and s.available_mana(p).count(Enums.Element.DARK) >= 2:
		s.graveyard[p].erase(c)
		s.hand[p].append(c)
	return _m9_64_options(s,p,true)

static func _field_targets(s:GameState,source_owner:int,include_units:bool,include_magic:bool,include_formation:bool,include_stones:bool,source:UnitInstance,spirits_only:bool=false,exclude_source:bool=false) -> Array[Dictionary]:
	var out:Array[Dictionary] = []
	for owner in 2:
		var board := s.boards[owner]
		if include_units:
			for zone:Enums.ZoneType in [ATK,DEF]:
				var slots:Array = board.attack_slots if zone == ATK else board.defense_slots
				for slot in slots.size():
					var unit:UnitInstance = slots[slot]
					if not unit or unit.face_down or (spirits_only and unit.card_data.card_type != Enums.CardType.BATTLE_SPIRIT): continue
					if exclude_source and unit == source: continue
					if owner != source_owner and unit.immune_to_opponent_battle_spirit_effects(): continue
					out.append({"kind":"unit","owner":owner,"zone":zone,"slot":slot,"unit":unit,"card":unit.card_data})
		if include_magic:
			for item: Dictionary in Magic.entries(s,owner,true,source.card_data if source else null,source_owner != owner):
				out.append({"kind":"magic","owner":owner,"slot":item.get("index",-1),"item":item,"card":item.card,"source":source.card_data if source else null,"opposing":source_owner != owner})
		if include_formation and board.formation_slot:
			out.append({"kind":"formation","owner":owner,"slot":0,"card":board.formation_slot,
				"serial":board.formation_generation,"controller":source_owner})
		if include_stones:
			for slot in s.stones[owner].size():
				var card:CardData = s.stones[owner][slot]
				var serial := s.stone_id(owner,slot)
				if slot < s.mana_zone[owner].size() and s.can_target_stone(owner,serial,source_owner):
					out.append({"kind":"stone","owner":owner,"slot":slot,"card":card,"serial":serial,"controller":source_owner})
	return out

static func _target_label(target:Dictionary,source_owner:int) -> String:
	var owner_text := "己方" if int(target.owner) == source_owner else "对方"
	var card:CardData = target.card
	match str(target.kind):
		"unit":
			var zone_text := "攻" if target.zone == ATK else "防"
			return "%s%s%d · %s" % [owner_text,zone_text,int(target.slot)+1,card.card_name]
		"magic": return "%s魔法 · %s" % [owner_text,target.item.label]
		"formation": return "%s阵型 · %s" % [owner_text,card.card_name]
		"stone": return "%s法力石%d · %s" % [owner_text,int(target.slot)+1,card.card_name]
	return "%s · %s" % [owner_text,card.card_name]

static func _target_is_on_field(s:GameState,target:Dictionary) -> bool:
	var owner:int = int(target.owner)
	var board := s.boards[owner]
	match str(target.kind):
		"unit": return _unit_is_on_field(s,target.unit)
		"magic": return Magic.present(s,owner,target.item,target.get("source"),target.get("opposing",false))
		"formation": return board.formation_slot == target.card and board.formation_generation == target.serial
		"stone":
			if not s.can_target_stone(owner,target.serial,target.controller): return false
			var slot := s.stone_index(owner,target.serial)
			return slot >= 0 and slot < s.stones[owner].size() and s.stones[owner][slot] == target.card and slot < s.mana_zone[owner].size()
	return false

static func _unit_is_on_field(s:GameState,unit:UnitInstance) -> bool:
	return unit != null and unit in s.boards[unit.owner_id].face_up_units(true)

static func _remove_field_card(s:GameState,target:Dictionary,banish:bool) -> bool:
	if not _target_is_on_field(s,target): return false
	var owner:int = int(target.owner)
	var board := s.boards[owner]
	var destination:Array = s.removed[owner] if banish else s.graveyard[owner]
	match str(target.kind):
		"unit": return s.leave_field(target.unit,destination,null,false,not banish)
		"magic": return Magic.banish(s,owner,target.item) if banish else Magic.destroy(s,owner,target.item,true)
		"formation":
			return preload("res://core/Formations.gd").move_by_effect(s,owner,target.controller,not banish)
		"stone":
			var slot := s.stone_index(owner,target.serial)
			return s.move_stone_out(owner,slot,"removed" if banish else "grave") != null

	return false

static func _hit(s:GameState,target:UnitInstance,amount:int,source:UnitInstance) -> Dictionary:
	if not _unit_is_on_field(s,target): return {}
	if target.owner_id != source.owner_id and target.immune_to_opponent_battle_spirit_effects(): return {}
	if s.boards[target.owner_id].prevents_special_damage(target): return {}
	if Damage.deal(s,target,amount,source): s.leave_field(target,s.graveyard[target.owner_id],null,false,true)
	return Damage.choices(s,0)

static func _pending_ability(s:GameState,u:UnitInstance,id:String) -> bool:
	if not s.effect_chain or s.effect_chain.items.is_empty(): return false
	var base := id.trim_prefix("copy:")
	for item: Dictionary in s.effect_chain.items:
		if item.controller != u.owner_id or item.source_zone != "field": continue
		if item.source_unit and item.source_unit != u: continue
		if not item.source_unit and item.card != u.card_data: continue
		var label := str(item.get("label",""))
		match base:
			"copy":
				if "获得被移出效果" in label: return true
			"S12-C02":
				if "移出「" in label and "检视顶" in label: return true
			"S12-C04":
				if "对方受到2点暗伤" in label: return true
			"S12-C05":
				if "破坏对方魔法" in label: return true
			"S12-C06":
				if "自身以外所有战魂" in label: return true
			"S12-C07":
				if "暗伤5" in label: return true
			"S12-C08":
				if "移出恶魔「" in label and "破坏 ·" in label: return true
	return false

static func _used(s:GameState,u:UnitInstance,id:String) -> bool:
	return s.used.has(_ability_key(u,id)) or _pending_ability(s,u,id)

static func _ability_key(u:UnitInstance,id:String) -> String:
	return "s12:%s:%s" % [u.get_instance_id(),id]

static func _mark(s:GameState,u:UnitInstance,id:String) -> void:
	s.used[_ability_key(u,id)] = true

static func _use(s:GameState,u:UnitInstance,id:String,effect:Callable) -> Dictionary:
	if not u or _used(s,u,id): return {}
	_mark(s,u,id)
	var result:Variant = effect.call()
	return result if result is Dictionary else {}

static func _threshold(s:GameState,p:int,dark:int,generic:int) -> bool:
	return s.available_mana(p).count(Enums.Element.DARK) >= dark and s.mana_count(p) >= dark+generic

static func _diabiel(card:CardData) -> bool:
	return card.card_type == Enums.CardType.BATTLE_SPIRIT and ("迪亚比露" in card.card_name or "迪亚波罗" in card.card_name)
