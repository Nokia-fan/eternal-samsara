extends RefCounted

const Duel := preload("res://core/PrintDuel.gd")
const Rule := preload("res://core/StoneRules.gd")

static func can_shift_from_removed(c: CardData) -> bool:
	return c != null and c.id in ["M9-32","M9-33","SP-54"]

static func removed_choices(s: GameState, p: int, c: CardData) -> Dictionary:
	return choices(s,p,c,"removed")

## 913.3。回合玩家沿用昼夜变幻共用的次数，另一位玩家单独计次。
static func _available(s: GameState, p: int, c: CardData, source: String) -> bool:
	if not c or not s.has_priority(p): return false
	if not _unlimited(c) and s.shift_used(p): return false
	if c.card_type not in [Enums.CardType.BATTLE_SPIRIT,Enums.CardType.VEHICLE]: return false
	if s.boards[p].forbids_unit(c): return false
	if c.is_round_unique and s.used.has("ru_%d_%s" % [p,c.card_name]): return false
	match source:
		"removed": return can_shift_from_removed(c) and c in s.removed[p]
		"hand": return c in s.hand[p]
	return false

## 601.5、601.7。交换时忽略将离开原位的战魂，其余在场限制仍生效。
static func _legal_pair(s: GameState, p: int, c: CardData, old: UnitInstance, marker: String) -> bool:
	var board := s.boards[p]
	if old not in board.face_up_units() or old.card_data.card_type != c.card_type: return false
	if s.blocks_effect_move(old,p) or old.card_data.card_name == c.card_name or marker not in old.card_data.card_name: return false
	if c.is_unique_on_field and board.has_unit_named(c.card_name): return false
	for other: UnitInstance in board.face_up_units():
		if other == old: continue
		if not c.unique_group.is_empty() and c.unique_group in other.card_data.card_name: return false
		if c.is_sanctuary and other.card_data.is_sanctuary: return false
	if c.is_sanctuary:
		for magic: CardData in board.magic_slots:
			if magic and magic.is_sanctuary: return false
	return true

static func choices(s: GameState, p: int, c: CardData, source: String = "hand") -> Dictionary:
	if not c or not s.has_priority(p): return {}
	if source == "hand" and c.card_type == Enums.CardType.CONTINUOUS_SPELL:
		if Duel.M23Spells.Enchants.blade(c): return Duel.M23Spells.Enchants.shift_options(s,p,c)
		return _magic_options(s,p,c)
	if not _available(s,p,c,source): return {}
	var options := {}
	for entry: Dictionary in entries(s,p,c):
		if not _cost_text_met(entry.cost,s.available_mana(p),s,p): continue
		for u: UnitInstance in s.boards[p].face_up_units(true):
			if not _legal_pair(s,p,c,u,entry.marker): continue
			var zone := "攻击" if u.current_zone == Enums.ZoneType.ATTACK_ZONE else "防守"
			var label := "变幻 · %s区 %d · %s → %s" % [zone,u.slot_index+1,u.card_data.card_name,c.card_name]
			if options.has(label): continue
			var action := _shift.bind(s,p,c,u,entry,source,s.current_turn)
			# 913.1。变幻立即结算，不入连锁，不转移优先权。
			options[label] = Rule.Command.new(action).as_callable()
	return options

static func _unlimited(c: CardData) -> bool:
	return c.id == "S6-04" or "此卡的变幻效果不受" in c.effect_text

# 仅补上已由原图确认的漏字。缺少费用的其他卡不能用通常费用代替。
static func entries(s: GameState,p: int,c: CardData) -> Array[Dictionary]:
	var printed := c.effect_text
	if c.id == "M8-29": printed = "风1变幻「诸葛静」"
	if c.id == "M14-29": printed = "风2无2变幻『艾伦』"
	if _unlimited(c): printed = printed.replace("变化『","变幻『")
	var options := _shift_entries(printed)
	if c.card_type == Enums.CardType.BATTLE_SPIRIT and "黄道卫士" in c.card_name:
		for magic: CardData in s.boards[p].magic_slots:
			if not magic: continue
			if magic.id == "GT-125": options.append({"cost":"水2无2","marker":"黄道卫士"})
			if magic.id == "DF-80" and p == s.active_player_id: options.append({"cost":"水3无2","marker":"黄道卫士"})
	return options

static func _marker(text: String) -> String:
	var entries := _shift_entries(text)
	return str(entries[0].marker) if not entries.is_empty() else ""

static func _shift_entries(text: String) -> Array[Dictionary]:
	var header := text.get_slice("\n", 0)
	# 卡文里的授予对象另行检查，不能把授予的能力当成来源自己的变幻。
	for word: String in ["得到","获得","以下效果","触发","起动","自动","规则"]:
		header = header.get_slice(word,0)
	var result: Array[Dictionary] = []
	var regex := RegEx.new()
	regex.compile("((?:\\[[火水风地光暗无]\\d+\\]|[火水风地光暗无]\\d+|\\d+[火水风地光暗无])+)变[幻化][「『【]([^」』】]+)[」』】]")
	for m: RegExMatch in regex.search_all(header):
		result.append({"cost": m.get_string(1), "marker": m.get_string(2)})
	return result

static func _shift_threshold(c: CardData, mana: Array) -> bool:
	var entries := _shift_entries(c.effect_text)
	for entry: Dictionary in entries:
		if _cost_text_met(str(entry.cost), mana):
			return true
	return false

static func _cost_text_met(prefix: String, mana: Array, state: GameState = null, p: int = -1) -> bool:
	var required := {"火":0,"水":0,"风":0,"地":0,"光":0,"暗":0,"无":0}
	var regex := RegEx.new()
	regex.compile("([火水风地光暗无])([0-9]+)|([0-9]+)([火水风地光暗无])")
	for match: RegExMatch in regex.search_all(prefix):
		if match.get_string(1).is_empty():
			required[match.get_string(4)] += int(match.get_string(3))
		else:
			required[match.get_string(1)] += int(match.get_string(2))
	var enum_map := {"火":Enums.Element.FIRE,"水":Enums.Element.WATER,"风":Enums.Element.WIND,"地":Enums.Element.EARTH,"光":Enums.Element.LIGHT,"暗":Enums.Element.DARK,"无":Enums.Element.NEUTRAL}
	var total := 0
	for key: String in required: total += required[key]
	if total == 0 or mana.size()-mana.count(-1) < total: return false
	if state and p in [0,1]:
		var cost := {}
		for key: String in required:
			if required[key] > 0: cost[enum_map[key]] = required[key]
		return GameState.Packs.M23.meets(state,p,cost)
	for key: String in required:
		if key == "无": continue
		if mana.count(enum_map[key]) < required[key]: return false
	return true

# 804.6 预留仍可结界的魔法位。失去条件的卡仍由 leave_field 清理并触发送墓。
static func _keep_enchantments(board: BoardState,owner: int,old: UnitInstance,next: UnitInstance) -> Array[int]:
	var kept: Array[int] = []
	for slot: int in board.shield_targets.keys():
		if board.shield_targets[slot] != old: continue
		var card: CardData = board.magic_slots[slot]
		if not card or not next.allows_enchant(owner,card): continue
		if card.id in ["KS-96","QX-83","QX-86"]:
			if not CardEffectRuntime.enchant_host_matches(card,next): continue
		elif card.id == "MR-65":
			if "炎空" not in next.card_data.card_name: continue
		elif card.card_name == "传承之心":
			if "遗迹兽" not in next.card_data.subtypes: continue
		elif card.id in ["M2-93","M2-94","G2-213","G2-211"]:
			if "神眷" not in next.card_data.subtypes: continue
		else:
			var traits := CardEffectRuntime._parse_enchant_traits(card.effect_text)
			if traits.is_empty() or not traits.any(func(tr: String) -> bool: return tr in next.card_data.subtypes): continue
		kept.append(slot)
		board.shield_targets.erase(slot)
	return kept

static func _shift(s: GameState, p: int, c: CardData, old: UnitInstance, entry: Dictionary, source: String, turn: int) -> Dictionary:
	if s.current_turn != turn or not _available(s,p,c,source): return {}
	if entry not in entries(s,p,c) or not _cost_text_met(entry.cost,s.available_mana(p),s,p) or not _legal_pair(s,p,c,old,entry.marker): return {}
	return replace_unit(s,p,c,old,source,true)

## 601.5、804。流沙蝎王等卡牌效果共用替换流程，只有变幻本身占用变幻次数。
static func replace_unit(s: GameState,p: int,c: CardData,old: UnitInstance,source: String,shifted: bool) -> Dictionary:
	var carrier: UnitInstance
	var rider_slot := -1
	if old not in s.boards[p].face_up_units():
		for host: UnitInstance in s.boards[p].face_up_units():
			for i in host.mounted_spirits.size():
				if Duel.Groups.passenger(host,i) == old:
					carrier = host
					rider_slot = i
					break
		if not carrier or not Duel.Groups.matches(carrier,c,true): return {}
	var zone := old.current_zone
	var slot := old.slot_index
	var replacement := UnitInstance.new(c,p,slot,zone)
	replacement.duel_ref = old.duel_ref
	var kept: Array[Array] = []
	for side in 2: kept.append(_keep_enchantments(s.boards[side],side,old,replacement))
	# 804.1。旧形态进入新形态所在区域，不能按同名牌是否在手决定来源。
	var origin: Array = s.removed[p] if source == "removed" else s.hand[p]
	# 804.6 先分离结界，替换后逐张检定，不发出随基础卡回手的事件。
	var runes := old.attached_enchantments
	old.attached_enchantments = []

	# 武装的修正已经包含在原战斗力差值内，继承记录时不再加一次。
	var arms := old.attached_arms
	old.attached_arms = []
	var passengers := Duel.Groups.take_for_shift(old)
	var redirects := s.damage_transfers.duplicate()
	if carrier:
		Duel.Groups._move_detached(s,old,origin,false,false,null,p)
	else:
		s.leave_field(old,origin,null,false,false,p)
	# 离场被改为移出时 leave_field 返回 false，但原位已腾空，替换须继续。
	if old in s.boards[p].attack_slots + s.boards[p].defense_slots:
		Duel.Groups.restore_shift(old,passengers)
		for side in 2:
			for i: int in kept[side]: s.boards[side].shield_targets[i] = old
		old.attached_arms = arms
		old.attached_enchantments.append_array(runes)
		return {}
	replacement.entered_turn = old.entered_turn
	replacement.last_move_turn = old.last_move_turn
	replacement.attacks_performed_this_turn = old.attacks_performed_this_turn
	replacement.has_attacked_this_turn = old.has_attacked_this_turn
	replacement.has_defended_this_turn = old.has_defended_this_turn
	replacement.defenses_this_turn = old.defenses_this_turn
	replacement.temporary_max_attacks_per_turn = old.temporary_max_attacks_per_turn
	replacement.inherit_battle_values(old)
	replacement.is_frozen = old.is_frozen
	replacement.temporary_first_strike = old.temporary_first_strike
	replacement.temporary_ap_bonus = old.temporary_ap_bonus
	replacement.temporary_dp_bonus = old.temporary_dp_bonus
	replacement.temporary_piercing = old.granted_piercing()
	replacement.temporary_defense = old.temporary_defense
	replacement.temporary_attack_from_defense = old.temporary_attack_from_defense
	replacement.temporary_enemy_move_protection = old.temporary_enemy_move_protection
	replacement.cannot_be_moved_by_card_effect_this_turn = old.cannot_be_moved_by_card_effect_this_turn
	replacement.temporary_magic_resist = old.temporary_magic_resist
	replacement.temporary_unpreventable = old.temporary_unpreventable
	replacement.temporary_spirit_magic_immunity = old.temporary_spirit_magic_immunity
	replacement.temporary_move_prohibition = old.temporary_move_prohibition
	replacement.temporary_spirit_immunity = old.temporary_spirit_immunity
	replacement.temporary_full_card_immunity = old.temporary_full_card_immunity
	replacement.temporary_no_player_damage = old.temporary_no_player_damage
	replacement.temporary_untransferable = old.temporary_untransferable
	replacement.temporary_activation_immunity = old.temporary_activation_immunity
	replacement.temporary_enemy_activation_rule_immunity = old.temporary_enemy_activation_rule_immunity
	replacement.temporary_keyword_loss = old.temporary_keyword_loss
	replacement.temporary_lost_piercing = old.temporary_lost_piercing
	replacement.temporary_stat_exchange_blocked = old.temporary_stat_exchange_blocked
	replacement.temporary_stat_value = old.temporary_stat_value
	replacement.temporary_stat_defense = old.temporary_stat_defense
	replacement.temporary_opponent_immunity = old.temporary_opponent_immunity
	replacement.temporary_own_immunity = old.temporary_own_immunity
	replacement.temporary_immunity_cost = old.temporary_immunity_cost
	replacement.untargetable_magic = old.untargetable_magic
	replacement.prevent_all_damage = old.prevent_all_damage
	replacement.no_attack_this_turn = old.no_attack_this_turn
	replacement.effect_flag_sources = old.effect_flag_sources.duplicate(true)
	replacement.effect_stat_sources = old.effect_stat_sources.duplicate(true)
	replacement.has_stealth = old.has_stealth
	if s.exile_on_leave.has(old): s.exile_on_leave[replacement] = true
	replacement.carried_damage = old.carried_damage
	replacement.redirect_next_to_owner = old.redirect_next_to_owner
	replacement.temporary_flying = old.temporary_flying
	replacement.copied_kings.assign(old.copied_kings)
	replacement.acquired_effects.assign(old.acquired_effects)
	if carrier:
		carrier.mounted_spirits[rider_slot] = c
		carrier.mounted_units[rider_slot] = replacement
		Duel.Groups._sync_position(carrier,replacement)
	elif not s.boards[p].place_unit(replacement,zone,slot):
		Duel.Groups.restore_shift(old,passengers)
		Duel.Groups.leave(s,old,s.graveyard[p],false,true,false)
		# 旧形态已经离场。若战位也失效，新卡留在来源，附属卡按离场处理。
		for side in 2:
			for i: int in kept[side]:
				s.boards[side].shield_targets[i] = old
				s.send_magic_to_grave(side,s.boards[side].remove_magic(i))
		for attachment: Dictionary in runes: s.send_magic_to_grave(attachment.owner_id,attachment.card)
		for arm: Dictionary in arms: preload("res://core/PrintArms.gd").leave(s,old,arm.card,null,arm.get("owner_id",-1))
		return {}
	origin.erase(c)
	if shifted and c.is_round_unique: s.used["ru_%d_%s" % [p,c.card_name]] = true
	old.replaced_by = replacement
	Duel.SoulArms.inherit_boarding_rewrite(s,old,replacement)
	for target: Variant in redirects:
		var receiver: UnitInstance = redirects[target]
		if is_same(target,old) or receiver == old:
			s.damage_transfers[replacement if is_same(target,old) else target] = replacement if receiver == old else receiver
	replacement.attached_arms = arms
	Duel.Groups.complete_shift(s,old,replacement,passengers)
	for side in 2:
		for i: int in kept[side]: s.boards[side].shield_targets[i] = replacement
	replacement.temporary_enemy_spirit_immunity = old.temporary_enemy_spirit_immunity
	replacement.temporary_enemy_magic_immunity = old.temporary_enemy_magic_immunity
	replacement.temporary_no_enemy_magic_target = old.temporary_no_enemy_magic_target
	replacement.temporary_prevent_all_damage = old.temporary_prevent_all_damage
	preload("res://core/PackEvents.gd").inherit_enchants(s,replacement,runes)
	for template: String in ["banish_at_end_%d","destroy_at_end_%d","return_at_end_%d"]:
		var key := template % old.get_instance_id()
		if s.used.has(key):
			s.used[template % replacement.get_instance_id()] = s.used[key]
			s.used.erase(key)

	# 804.2。战斗自由时机中的替换沿用原攻击者和防守者的身份。
	for role: String in ["attacker","defender","redirect"]:
		if s.pending_combat.get(role) == old: s.pending_combat[role] = replacement
	if not shifted:
		Duel.queue_placement_entry(s,replacement)
		if replacement.is_destroyed(): Duel.M1Units.leave(s,replacement,s.graveyard[p],null,true)
		return {}
	if _unlimited(c): s.rule_action_resolved(p)
	else: s.record_shift(p)
	if replacement.is_destroyed():
		s.leave_field(replacement,s.graveyard[p])
		return {}
	if c.id in ["M1-91","G2-142"]:
		s.draw_card(p)
	if c.id == "S1-01" and not replacement.effects_suppressed_this_turn: replacement.adjust_counters(1,1)
	GameState.Packs.enter(s,replacement,false)
	Duel.Exchange.on_entry(s,replacement)
	return Duel.entry_options(s,replacement,false)

# 913.2 按同类卡和名称选择魔法区目标，允许跨版。选择后再核对原卡和入场序号。
static func _magic_options(s: GameState,p: int,c: CardData) -> Dictionary:
	var opts := {}
	if c not in s.hand[p] or s.shift_used(p): return opts
	var board := s.boards[p]
	for entry: Dictionary in _shift_entries(c.effect_text):
		for slot in board.magic_slots.size():
			var old: CardData = board.magic_slots[slot]
			if not _magic_pair(s,p,c,old,slot,entry): continue
			var label := "变幻 · %s → %s · 魔法区%d" % [old.card_name,c.card_name,slot+1]
			var action := _swap_magic.bind(s,p,c,old,slot,board.magic_generation[slot],entry,s.current_turn)
			opts[label] = Rule.Command.new(action).as_callable()
	return opts

static func _magic_pair(s: GameState,p: int,c: CardData,old: CardData,slot: int,entry: Dictionary) -> bool:
	var board := s.boards[p]
	if not old or old.card_type != c.card_type or board.sea_replaces_magic or c.card_name in board.forbidden_names: return false
	if entry.marker not in old.card_name or c.card_name.replace("·","—") == old.card_name.replace("·","—"): return false
	if not _cost_text_met(entry.cost,s.available_mana(p),s,p): return false
	for i in board.magic_slots.size():
		var other: CardData = board.magic_slots[i]
		if slot == i or not other: continue
		if (c.is_sanctuary and other.is_sanctuary) or (c.is_unique_on_field and c.card_name == other.card_name): return false
	if c.is_sanctuary:
		for u: UnitInstance in board.face_up_units():
			if u.card_data.is_sanctuary: return false
	if entry.marker == "古尔达雷":
		var host: UnitInstance = board.shield_targets.get(slot)
		return host != null and host in board.face_up_units() and "逆行者" in host.card_data.subtypes and host.allows_enchant(p,c)
	return true

static func _swap_magic(s: GameState,p: int,c: CardData,old: CardData,slot: int,serial: int,entry: Dictionary,turn: int) -> Dictionary:
	var board := s.boards[p]
	if s.current_turn != turn or not s.has_priority(p) or s.shift_used(p) or c not in s.hand[p]: return {}
	if not board.matches_magic(slot,old,serial) or not _magic_pair(s,p,c,old,slot,entry): return {}
	var host: UnitInstance = board.shield_targets.get(slot)
	# 魔剑保留结界对象，撤掉旧修正，再按新形态门槛应用一次。
	if host and not board.enchant_bonuses.has(slot): board.shield_stat_applied[slot] = false
	board.remove_magic(slot)
	if not board.place_magic(c,slot):
		board.place_magic(old,slot)
		return {}
	if host and entry.marker == "古尔达雷":
		board.shield_targets[slot] = host
		var needed := 2 if c.id == "M4-95" else 3
		var bonus := 3 if c.id == "M4-95" else (10 if c.id == "M3-116" else 5)
		var active := s.available_mana(p).count(Enums.Element.DARK) >= needed and host.can_receive_stat_modifiers()
		board.shield_stat_applied[slot] = active
		board.enchant_bonuses[slot] = Vector2i(bonus,bonus)
		if active:
			host.current_ap += bonus
			host.current_dp += bonus
			host.max_dp += bonus
	s.hand[p].erase(c)
	if old.is_extra_deck: s.removed[p].append(old)
	else: s.hand[p].append(old)
	s.record_shift(p)
	return {}
