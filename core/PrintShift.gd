extends RefCounted

const Duel := preload("res://core/PrintDuel.gd")
const Rule := preload("res://core/StoneRules.gd")

static func can_shift_from_removed(c: CardData) -> bool:
	return c != null and c.id in ["M9-32","M9-33","SP-54"]

static func removed_choices(s: GameState, p: int, c: CardData) -> Dictionary:
	return choices(s,p,c,"removed")

## 913.3。回合玩家沿用昼夜变幻共用的次数，另一位玩家单独计次。
static func _available(s: GameState, p: int, c: CardData, source: String) -> bool:
	if not c or not s.has_priority(p) or (s.shift_used(p) and not _unlimited(c)): return false
	if c.card_type not in [Enums.CardType.BATTLE_SPIRIT,Enums.CardType.VEHICLE]: return false
	if c.card_name in s.boards[p].forbidden_names: return false
	if c.is_round_unique and s.used.has("ru_%d_%s" % [p,c.card_name]): return false
	match source:
		"removed": return can_shift_from_removed(c) and c in s.removed[p]
		"hand": return c in s.hand[p]
	return false

## 601.5、601.7。交换时忽略将离开原位的战魂，其余在场限制仍生效。
static func _legal_pair(s: GameState, p: int, c: CardData, old: UnitInstance, marker: String) -> bool:
	var board := s.boards[p]
	if old not in board.face_up_units() or old.card_data.card_type != c.card_type: return false
	if old.blocks_effect_move() or old.card_data.card_name == c.card_name or marker not in old.card_data.card_name: return false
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
		return _magic_options(s,p,c)
	if not _available(s,p,c,source): return {}
	var options := {}
	for entry: Dictionary in entries(s,p,c):
		if not _cost_text_met(entry.cost,s.mana_zone[p],s.stones[p]): continue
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
	return "此卡的变幻效果不受" in c.effect_text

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
	regex.compile("((?:\\[[火水风地光暗无]\\d+\\]|[火水风地光暗无]\\d+|\\d+[火水风地光暗无])+)变幻[「『【]([^」』】]+)[」』】]")
	for m: RegExMatch in regex.search_all(header):
		result.append({"cost": m.get_string(1), "marker": m.get_string(2)})
	return result

static func _shift_threshold(c: CardData, mana: Array) -> bool:
	var entries := _shift_entries(c.effect_text)
	for entry: Dictionary in entries:
		if _cost_text_met(str(entry.cost), mana):
			return true
	return false

static func _cost_text_met(prefix: String, mana: Array, stones: Array = []) -> bool:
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
	if total == 0 or mana.size() < total: return false
	for key: String in required:
		if key == "无": continue
		if ActionValidator.mana_count(mana,stones,enum_map[key],int(required.get("水",0))) < required[key]: return false
	return true

# 804.6 预留仍可结界的魔法位。失去条件的卡仍由 leave_field 清理并触发送墓。
static func _keep_enchantments(board: BoardState,old: UnitInstance,next: UnitInstance) -> Array[int]:
	var kept: Array[int] = []
	for slot: int in board.shield_targets.keys():
		if board.shield_targets[slot] != old: continue
		var card: CardData = board.magic_slots[slot]
		if not card or not next.allows_enchant(old.owner_id,card): continue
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
	if entry not in entries(s,p,c) or not _cost_text_met(entry.cost,s.mana_zone[p],s.stones[p]) or not _legal_pair(s,p,c,old,entry.marker): return {}
	var zone := old.current_zone
	var slot := old.slot_index
	# 804.1。旧形态进入新形态所在区域，不能按同名牌是否在手决定来源。
	var origin: Array = s.removed[p] if source == "removed" else s.hand[p]
	# 804.6 先分离按战魂附着的符文，进场后按新身份重检结界条件。
	var runes: Array[Dictionary] = []
	for i in range(old.attached_enchantments.size()-1,-1,-1):
		if old.attached_enchantments[i].card.id in Duel.Runes.ATTACHED:
			runes.push_front(old.attached_enchantments.pop_at(i))
	# 武装的修正已经包含在原战斗力差值内，继承记录时不再加一次。
	var riders := old.mounted_spirits
	var mounted: Dictionary[int,UnitInstance] = {}
	for i in riders.size():
		var rider := old.mounted_unit(i)
		if rider: mounted[i] = rider
	old.mounted_spirits = []
	old.mounted_units = {}
	var arms := old.attached_arms
	old.attached_arms = []
	var replacement := UnitInstance.new(c,p,slot,zone)
	replacement.inherit_shift_effects(old)
	var board := s.boards[p]
	var kept := _keep_enchantments(board,old,replacement)
	# 924.3 改为移出时，leave_field 返回 false 仅表示未到原目的地。
	s.leave_field(old,origin)
	if old in s.boards[p].face_up_units():
		for i: int in kept: board.shield_targets[i] = old
		old.mounted_spirits = riders
		old.mounted_units = mounted
		old.attached_arms = arms
		old.attached_enchantments.append_array(runes)
		return {}
	replacement.entered_turn = old.entered_turn
	replacement.last_move_turn = old.last_move_turn
	replacement.attacks_performed_this_turn = old.attacks_performed_this_turn
	replacement.has_attacked_this_turn = old.has_attacked_this_turn
	replacement.has_defended_this_turn = old.has_defended_this_turn
	replacement.current_ap += old.current_ap-old.card_data.attack_power
	replacement.current_dp += old.current_dp-old.card_data.defense_power
	replacement.max_dp += old.max_dp-old.card_data.defense_power
	if not s.boards[p].place_unit(replacement,zone,slot):
		# 旧形态已经离场。若战位也失效，新卡留在来源，附属卡按离场处理。
		for i: int in kept: s.send_magic_to_grave(p,board.remove_magic(i))
		for i in riders.size(): s.leave_mounted_spirit(p,riders[i],mounted.get(i))
		for attachment: Dictionary in runes: s.send_magic_to_grave(attachment.owner_id,attachment.card)
		for arm: Dictionary in arms: preload("res://core/PrintArms.gd").leave(s,old,arm.card,null)
		return {}
	origin.erase(c)
	if c.is_round_unique: s.used["ru_%d_%s" % [p,c.card_name]] = true
	old.replaced_by = replacement
	Duel.SoulArms.inherit_boarding_rewrite(s,old,replacement)
	replacement.attached_arms = arms
	# 804.6、919.2 乘员是结界，按新载具的特征和容量重检，修正跟随同一张乘员。
	for i in riders.size():
		var rider: CardData = riders[i]
		if replacement.mounted_spirits.size() >= c.boarding_capacity or not c.accepts_rider(rider):
			s.leave_mounted_spirit(p,rider,mounted.get(i))
			continue
		if old.rider_bonuses.has(i):
			replacement.rider_bonuses[replacement.mounted_spirits.size()] = old.rider_bonuses[i]
		replacement.add_mounted_spirit(rider,mounted.get(i))
	for i: int in kept: board.shield_targets[i] = replacement
	for prefix: String in ["banish_at_end_","destroy_at_end_"]:
		var key := prefix+str(old.get_instance_id())
		if s.used.has(key):
			s.used[prefix+str(replacement.get_instance_id())] = s.used[key]
			s.used.erase(key)
	for rune: Dictionary in runes:
		if Duel.Runes.can_attach(s,rune.owner_id,rune.card,replacement):
			replacement.attached_enchantments.append(rune)
		else:
			s.send_magic_to_grave(rune.owner_id,rune.card)
	# 804.2。战斗自由时机中的替换沿用原攻击者和防守者的身份。
	for role: String in ["attacker","defender","redirect"]:
		if s.pending_combat.get(role) == old: s.pending_combat[role] = replacement
	if _unlimited(c): s.rule_action_resolved(p)
	else: s.record_shift(p)
	if replacement.is_destroyed():
		s.leave_field(replacement,s.graveyard[p])
		return {}
	if c.id in ["M1-91","G2-142"]:
		s.draw_card(p)
	Duel.Exchange.on_entry(s,replacement)
	return Duel.entry_options(s,replacement)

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
	if not _cost_text_met(entry.cost,s.mana_zone[p],s.stones[p]): return false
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
		var active := s.mana_zone[p].count(Enums.Element.DARK) >= needed and host.can_receive_stat_modifiers()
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
