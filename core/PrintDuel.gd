class_name PrintDuel
extends RefCounted

const Formation := preload("res://core/PrintFormation.gd")
const GraveRules := preload("res://core/PrintGraveRules.gd")
const Arms := preload("res://core/PrintArms.gd")
const TurnUnits := preload("res://core/PrintTurnUnits.gd")
const Stones = preload("res://core/PrintStones.gd")
const StoneEntry = preload("res://core/PrintStoneEntry.gd")
const Ambush = preload("res://core/PrintAmbush.gd")
const Runes := preload("res://core/PrintRunes.gd")
const Angels := preload("res://core/PrintAngels.gd")
const ExtraRules := preload("res://core/PrintExtraRules.gd")
const Spells = preload("res://core/PrintSpells.gd")
const S12 = preload("res://core/PrintS12.gd")
const G1G2 = preload("res://core/PrintG1G2.gd")
const EffectRuntime = preload("res://core/CardEffectRuntime.gd")
const DoubleDestiny := preload("res://core/DoubleDestiny.gd")
const FantasyReader = preload("res://core/FantasyReader.gd")
const FantasyActions = preload("res://core/FantasyActions.gd")
const FantasyBattle = preload("res://core/FantasyBattleActions.gd")
const FantasyEntry = preload("res://core/FantasyEntry.gd")
const FantasyEvents = preload("res://core/FantasyEvents.gd")
const FantasyArchive = preload("res://core/FantasyArchive.gd")
const FantasyDamage = preload("res://core/FantasyDamage.gd")
const Damage = preload("res://core/DamageResolver.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const FIRE := "M1-98"
const SPELLS := [FIRE,"M1-99","M1-105","M1-112","M1-113","M1-118"]
const PILOTS := ["M1-80","M1-81","M1-82","M1-149"]

static func start(s: GameState, ids: Array) -> String:
	s.print_mode = true
	var presets := DeckManager.get_preset_decks()
	var rival := "M1 · 赤炎" if str(ids[0]).begins_with("M8") else "M8 · 星武装机"
	for id: String in presets[rival].extra:
		s.extra_deck[1].append(CardDatabase.get_card(id))
	for p in 2:
		activate_destiny_sea(s,p)
		for id: String in (ids if p == 0 else presets[rival].main):
			s.deck[p].append(CardDatabase.get_card(id))
		s.deck[p].shuffle()
	s.current_phase = Enums.Phase.DRAW
	s.deal_opening_hands()
	return rival

static func support(c: CardData) -> String:
	var basic := _card_support(c)
	if "灵石" not in c.effect_text and c.id not in Stones.Legacy.IDS: return basic
	var parts := PackedStringArray()
	if basic != "仅构筑与充能": parts.append(basic)
	if Stones.has_activation(c): parts.append("法力区起动灵石")
	if Stones.Rules.supported(c): parts.append("法力区规则效果 · 立即结算")
	if not StoneEntry.entry_line(c,true).is_empty(): parts.append("灵石进场时处理")
	return " · ".join(parts) if not parts.is_empty() else basic

static func _card_support(c: CardData) -> String:
	var cid := CardDatabase.canonical_id(c)
	if c.id in Spells.Draw.IDS: return Spells.Draw.LABELS[c.id]
	if c.id in Runes.SUPPORT: return Runes.SUPPORT[c.id]
	if c.id in Angels.IDS: return Angels.requirement(c)
	if FantasyReader.handles(c): return "F·R 唯一 · 不受卡牌效果影响 · 玩家代受伤害 · 起动放置幻典战灵"
	if FantasyActions.handles(c): return FantasyActions.support(c)
	if c.id in FantasyEvents.SUPPORT: return FantasyEvents.SUPPORT[c.id]
	if FantasyBattle.handles(c): return FantasyBattle.support(c)
	if FantasyEntry.handles(c): return FantasyEntry.support(c)
	if DoubleDestiny.handles(c): return DoubleDestiny.support(c)
	if c.id == "P3-S19": return "关羽进场或诸葛亮翻开时，满足风2无2可从额外卡组放置"
	if c.id == "P3-S14": return "埋伏 · 翻开时满足风2无2可从额外卡组放置同属性机械"
	if c.id == "P3-S15": return "埋伏 · 翻开可从手牌或墓地结界对方战魂，然后抽二张牌"
	if c.id == "SP-133": return "我方三国战魂翻开时，可先移出此卡并抽五张牌"
	if c.id == "M14-70": return "额外卡组或魔法区 · 双方三费及以下战魂翻开不触发额外魔法 · 地2放置后可在对方攻击时翻开西游"
	if c.id == "M11-80": return "额外构筑 · 开局将魔法区变成命运之海，受到对方卡牌伤害后可随机翻开一张战魂，再选择战区和空位"
	if c.id == "M11-49": return "进场可检视并盖放3张不同名的二重命运"
	if c.id == "M11-81": return "展示并盖放1至2张二重命运，每张抽2"
	if FantasyArchive.handles(c): return FantasyArchive.support(c)
	if FantasyDamage.handles(c): return FantasyDamage.support(c)
	if c.id in G1G2.COUNTER_SPELLS: return "瞬间 · 指定连锁中尚未结算的一张魔法"
	if c.id in G1G2.RAINBOW: return "持续 · 保护我方使用中的魔法"
	if StoneEntry.is_device(c): return "持续魔法 · 使用进场可检视卡组顶"
	if cid == "M1-10": return "燧族载具（1） · 组群专属效果待核"
	if cid in Spells.MENU or G1G2.has_spell_menu(c): return "点击施放魔法选择目标"
	if cid in SPELLS: return "点选战魂" + ("或玩家" if cid == FIRE else "")
	if c.is_extra_deck: return "仅额外构筑"
	if c.card_type > 1 or c.defense_power <= 0: return "仅构筑与充能"
	var parts := PackedStringArray(["基础战斗"])
	if not c.reprint_of.is_empty(): parts.append("复刻自 " + c.reprint_of)
	if G1G2.is_g1g2(c):
		for tag: String in G1G2.support_tags(c):
			if tag not in parts: parts.append(tag)
	if c.id in ["M1-34","M1-35","M1-36","M1-37"]: parts.append("离场触发")
	if c.id == "M1-38": parts.append("起动 · 沙怒战魂移至战区并补充法力")
	if c.id == "M1-47": parts.append("起动 · 最多三次将木灵法力石回手")
	if c.id == "M1-48": parts.append("起动 · 展示武侠战魂后本回合最多攻击三次")
	if c.id == "M1-44": parts.append("木灵魔法离场 · 可转入法力区")
	if c.id == "M1-45": parts.append("免疫特殊伤害 · 起动 +2/-2")
	if c.id == "M1-46": parts.append("瞬间 · 防守 · 起动 -2/+2")
	if c.id == "M1-49": parts.append("进场展示 +0/+2 · 被展示时授予防守")
	if c.id == "M1-56": parts.append("起动两次 · 回收琉璃并获得 +1/+1")
	if c.army_limit > 0: parts.append("军团%d" % c.army_limit)
	if c.is_devout: parts.append("虔诚 · 攻防不变")
	if c.shield_value > 0: parts.append("护盾%d" % c.shield_value)
	if c.regeneration_value > 0: parts.append("再生%d" % c.regeneration_value)
	if c.magic_resist > 0: parts.append("魔抗%d" % c.magic_resist)
	if c.is_deck_unique: parts.append("卡组唯一")
	if c.is_round_unique: parts.append("回合唯一")
	if c.is_sanctuary: parts.append("圣域")
	if c.has_ambush: parts.append("埋伏")
	if c.id in ["M1-67","M1-68","M1-69","M1-74"]: parts.append("防止伤害触发")
	if c.id in ["M1-70","M1-73"]: parts.append("全体护盾光环")
	if c.id == "M1-71": parts.append("进场回收秩序魔法 · 伤害不能被防止")
	if c.id == "M1-72": parts.append("两项起动 · 墓地神圣伤害 / 检索灵光戒卫")
	if c.id in ["M1-59","M1-60","M1-61","M1-62"]: parts.append("战区移动触发")
	if c.id in ["M1-63","M1-64","M1-71"]: parts.append("进场触发")
	if c.id in ["M1-50","M1-51","M1-52","M1-53","M1-54","M1-55"]: parts.append("对方回合开始回手")
	if c.id in ["M2-66","G2-136"]: parts.append("起动 · 一同移出")
	if c.id == "G2-42": parts.append("进场治疗")
	if c.has_piercing: parts.append("突袭")
	if c.id == "M1-57": parts.append("起动回手")
	if c.id == "M1-12": parts.append("进场 · 弃牌后伤害")
	if c.id == "M1-13": parts.append("起动 · 移出魔法并造成伤害")
	if c.id == "M1-15": parts.append("己方回合起动 · 移出魔法并回手")
	if "变幻「" in c.effect_text.get_slice("\n",0): parts.append("变幻")
	if c.has_flash: parts.append("闪现")
	if c.is_instant: parts.append("瞬间")
	if c.first_strike: parts.append("先攻")
	if c.has_advance: parts.append("进击")
	if c.has_defense: parts.append("防守拦截")
	if c.is_unique_on_field: parts.append("场上唯一")
	if c.id in ["M1-09","M1-75"]: parts.append("击破战魂移出游戏")
	if c.id == "M1-77": parts.append("授予先攻")
	if c.id == "M1-01": parts.append("起动攻击力提升")
	if c.id == "M1-79": parts.append("起动伤害")
	if c.id in PILOTS: parts.append("圣骸换装")
	if c.id == "M8-32": parts.append("起动抽牌")
	if c.id == "M1-24": parts.append("起动回收载具")
	if c.boarding_capacity > 0:
		parts.append("%s载具(%d)" % [("「%s」" % c.boarding_trait) if not c.boarding_trait.is_empty() else "", c.boarding_capacity])
	if c.has_soul_arm:
		parts.append("灵魂武装(+%d/+%d)" % [c.arm_ap_bonus, c.arm_dp_bonus])
	if c.id == "M1-17": parts.append("起动 · 展示武侠后造成冰霜伤害")
	if c.id == "M1-21": parts.append("起动 · 回手")
	if c.id == "M1-25": parts.append("起动 · 移动敌方单位战区")
	if c.id == "M1-26": parts.append("起动 · 破坏己方战魂并造成物理伤害")
	if c.id == "M1-29": parts.append("战斗 · 压制对手效果")
	if c.id in ["M1-08","M1-11","M1-16","M1-18","M1-19","M1-30","M1-52","M1-53","M1-54","M1-55","M11-01","M2-52","G2-117","M1-05","M1-06","M1-07","M1-14","M1-22","M1-83","M8-08"]: parts.append("进场触发")
	if c.id == "M1-11": parts.append("四张赤炎战魂在墓地时可从手牌特召")
	if c.id in ["M8-69","M8-72"]: parts.append("昼夜变幻 · 卡组检索")
	if c.id == "M8-07": parts.append("昼夜起动技")
	if cid.begins_with("M8-"):
		var m8_sum := EffectRuntime.rule_summary(c)
		if not m8_sum.is_empty():
			for part: String in m8_sum.split(" · ", false):
				if part not in parts: parts.append(part)
	return " · ".join(parts)

static func deploy(s: GameState, p: int, c: CardData, z: Enums.ZoneType, i: int, interactive: bool = false, logs: Array[String] = [], face_down: bool = false) -> bool:
	var special_m1_11 := ActionValidator.is_m1_11_special_deploy(s,p,c)
	if c.card_type not in [Enums.CardType.BATTLE_SPIRIT,Enums.CardType.VEHICLE]: return false
	if ActionValidator.can_play_card(s,p,c,z,i,face_down) != Enums.ActionResult.SUCCESS: return false
	var u := UnitInstance.new(c,p,i,z)
	u.entered_turn = s.current_turn
	u.face_down = face_down
	if not s.boards[p].place_unit(u,z,i): return false
	if c.id == "SP-95": s.refresh_colonies()
	s.consume_play_source(p,c)
	if c.is_round_unique:
		s.used["ru_%d_%s" % [p, c.card_name]] = true
	if special_m1_11: s.rule_action_resolved(p)
	if c.card_type == Enums.CardType.BATTLE_SPIRIT:
		if not c.has_flash and not special_m1_11:
			if p == s.active_player_id: s.has_summoned_spirit_this_turn = true
			else: s.used["spirit%d" % p] = true
	elif c.card_type == Enums.CardType.VEHICLE:
		if not c.has_flash:
			s.used["vehicle_%d" % p] = true
	if face_down: return true
	FantasyEvents.on_entry(s,u)
	ExtraRules.on_entry(s,u)
	if c.id in G1G2.DRAW_AT_END:
		s.schedule_end_draw(p)
		logs.append("↳ %s · 回合结束时抽一张牌" % c.card_name)
	if c.id == "M1-22":
		resolve(s.draw_card.bind(p))
		logs.append("↳ 进场触发 " + c.card_name + " · 抽1张牌")
	if not interactive:
		var options := entry_options(s,u)
		if not options.is_empty() and not str(options.keys()[0]).begins_with("己方"):
			var chosen_label := str(options.keys()[0])
			logs.append("↳ 进场触发 %s · %s" % [c.card_name, EffectChain.public_label(chosen_label)])
			var follow := resolve(options.values()[0])
			if c.id == "M1-08" and not follow.is_empty():
				logs.append("↳ 后续结算 %s · %s" % [c.card_name, EffectChain.public_label(str(follow.keys()[0]))])
				resolve(follow.values()[0])
			elif c.id == "M1-12":
				for label: String in follow:
					if label.begins_with("对手"):
						logs.append("↳ 后续结算 %s · %s" % [c.card_name, label])
						resolve(follow[label])
						break
			elif not StoneEntry.entry_line(c,true).is_empty() or c.id in ["M1-02","M1-16","M1-18","M1-19","M1-30","M1-49","M1-63","M1-71","M9-09","M14-54"]:
				while not follow.is_empty():
					logs.append("↳ 后续结算 %s · %s" % [c.card_name, EffectChain.public_label(str(follow.keys()[0]))])
					follow = resolve(follow.values()[0])
		# 单机 AI 的通常部署不经过界面连锁，进场效果结束后再处理使用成功事件。
		if not s.effect_chain.is_resolving and not special_m1_11 and not s.is_game_over:
			var triggers := resolution_trigger_options(s,p,c)
			if not triggers.is_empty(): resolve(triggers.values()[0])
	return true

static func resolve(effect: Callable) -> Dictionary:
	var stack: Array[Callable] = [effect]
	while not stack.is_empty():
		var next: Variant = stack.pop_back().call()
		if next is Dictionary: return next
		if next is Callable: stack.push_back(next)
	return {}

static func placement_label(c: CardData, zone: Enums.ZoneType, slot: int, hidden: bool = false) -> String:
	return "%s%s · %s区%d" % ["盖放" if hidden else "放置",c.card_name,"防守" if zone == DEF else "攻击",slot+1]

## 效果放置不占手牌部署次数。先完成当前效果，再处理明确的进场触发。
static func placement_options(s: GameState, p: int, c: CardData, source: Array, hidden: bool = false, after: Callable = Callable(), source_index: int = -1) -> Dictionary:
	var out := {}
	if not c or c not in source or c.defense_power <= 0: return out
	if hidden:
		if not c.has_ambush or c.card_type != Enums.CardType.BATTLE_SPIRIT: return out
	elif not s.boards[p].allows_unit(c): return out
	for zone: Enums.ZoneType in [DEF,ATK]:
		for slot in 3:
			if not s.boards[p].is_slot_empty(zone,slot): continue
			var label := placement_label(c,zone,slot,hidden)
			out[label] = _place_by_effect.bind(s,p,c,source,zone,slot,hidden,after,source_index)
	return out

static func _place_by_effect(s: GameState, p: int, c: CardData, source: Array, zone: Enums.ZoneType, slot: int, hidden: bool, after: Callable, source_index: int = -1) -> Dictionary:
	# 展示区和命运之海可能含有相同卡号的多张副本，保留所选下标。
	var sea := is_same(source,s.destiny_sea[p])
	if source_index >= 0:
		if not is_same(source,s.deck[p]) and not (sea and s.destiny_sea_active[p]): return {}
		if source_index >= source.size() or source[source_index] != c: return {}
	var b := s.boards[p]
	if s.is_game_over or c not in source or not b.is_slot_empty(zone,slot) or (not hidden and not b.allows_unit(c)): return {}
	var u := UnitInstance.new(c,p,slot,zone)
	if is_same(source,s.hand[1-p]): u.original_owner_id = 1-p
	u.entered_turn = s.current_turn
	u.face_down = hidden
	if not b.place_unit(u,zone,slot): return {}
	if c.id == "SP-95": s.refresh_colonies()
	if source_index >= 0:
		source.remove_at(source_index)
		if sea: s.used["sea_entry:%d" % u.get_instance_id()] = true
	else:
		source.erase(c)
	if not hidden: queue_placement_entry(s,u)
	return resolve(after) if after.is_valid() else {}

static func queue_placement_entry(s: GameState,u: UnitInstance) -> void:
	FantasyEvents.on_entry(s,u)
	ExtraRules.on_entry(s,u)
	var c := u.card_data
	if "此卡进场时" in c.effect_text or "此卡进入战区时" in c.effect_text or "此卡进入战区，" in c.effect_text or c.id == "M12-03" or DoubleDestiny.handles(c):
		s.pending_leave_triggers.append({"kind":"unit_enter","owner_id":u.owner_id,"card":c,"unit":u})

static func player_choices(s: GameState,p: int,c: CardData,u: UnitInstance) -> Dictionary:
	var cid := CardDatabase.canonical_id(c)
	if cid == "S12-C01": return S12.hand_choices(s,p,c)
	# 使用菜单只产生会入链的施放选项。昼夜变幻与其他变幻走独立入口。
	if c.id in Spells.TimedMagic.PLACED or cid in Spells.MENU or c.id in G1G2.RAINBOW or StoneEntry.is_device(c): return Spells.choices(s,p,c,false,u)
	if cid == "M11-81": return _m11_81_choices(s,p,c)
	if not Spells.legal(s,p,c): return {}
	if (cid == FIRE and not u) or (cid == "M1-118" and u and u.owner_id != p and u.allows_effect(p,c) and u.card_data.card_type == Enums.CardType.BATTLE_SPIRIT):
		return {"对手 · 3 点火焰伤害":cast.bind(s,p,c,u,1-p),"自己 · 3 点火焰伤害":cast.bind(s,p,c,u,p)}
	if G1G2.is_g1g2(c):
		return G1G2.spell_choices(s,p,c)
	if c.is_enchant:
		return EffectRuntime.enchant_choices(s,p,c)
	if cid.begins_with("M8-") and cid not in ["M8-69","M8-72"]:
		return EffectRuntime.spell_choices(s,p,c)
	return {}

static func has_menu(c: CardData) -> bool:
	var cid := CardDatabase.canonical_id(c)
	if c.id in Spells.TimedMagic.PLACED or StoneEntry.is_device(c) or c.id in G1G2.RAINBOW: return true
	if cid in Spells.MENU or cid == FIRE or cid == "M11-81" or G1G2.has_spell_menu(c) or EffectRuntime.has_enchant_rule(c):
		return true
	return cid.begins_with("M8-") and EffectRuntime.has_spell_rule(c)

# QX-37 同一玩家的所有副本、手牌与墓地共用三次。每次放置后才登记。
static func _camel_ready(s: GameState,p: int) -> bool:
	if s.active_player_id != p or not s.has_priority(p) or int(s.used.get("camel_%d" % p,0)) >= 3: return false
	var count := 0
	for ally: UnitInstance in s.boards[p].face_up_units():
		if "合成驼" in ally.card_data.card_name: count += 1
	for magic: CardData in s.boards[p].magic_slots:
		if magic and "合成驼" in magic.card_name: count += 1
	return count >= 3

static func _camel_place(s: GameState,p: int,turn: int,place: Callable) -> Dictionary:
	if s.current_turn != turn or not _camel_ready(s,p): return {}
	return resolve(place)

static func _camel_used(s: GameState,p: int) -> void:
	var key := "camel_%d" % p
	s.used[key] = int(s.used.get(key,0))+1
	s.rule_action_resolved(p)

## 起动来源菜单；hand 只给替代部署/起动，不含普通魔法施放。
static func zone_activation_options(s:GameState,p:int,c:CardData,zone:String,index:int = -1) -> Dictionary:
	if c == null or p < 0 or p > 1: return {}
	if zone == "formation": return Formation.actions(s,p,c)
	if zone in ["extra","extra_deck"] and c.card_type == Enums.CardType.FORMATION: return Formation.play(s,p,c)
	if c.id == "GG-02" and zone == "graveyard": return GraveRules.erika(s,p,c,null)
	if c.id in GraveRules.IDS: return GraveRules.choices(s,p,c,zone)
	if c.id == "QX-37" and zone in ["hand","graveyard"]:
		if not _camel_ready(s,p): return {}
		var pile := s.hand[p] if zone == "hand" else s.graveyard[p]
		var choices := placement_options(s,p,c,pile,false,_camel_used.bind(s,p))
		for title: String in choices:
			var place := _camel_place.bind(s,p,s.current_turn,choices[title])
			choices[title] = preload("res://core/StoneRules.gd").Command.new(place).as_callable()
		return choices
	match zone:
		"mana":
			if index >= 0:
				if index >= s.stones[p].size() or s.stones[p][index] != c: return {}
				return stone_options(s,p,index)
			var result := {}
			for i in s.stones[p].size():
				if s.stones[p][i] != c: continue
				var stone_choices := stone_options(s,p,i)
				for label: String in stone_choices:
					result["法力石 %d · %s" % [i+1,label]] = stone_choices[label]
			return result
		"hand":
			if c.id in ["P1-104","IH01-01"]: return _cao_choices(s,p,c)
			if c.id == "M12-32" and s.has_priority(p) and not s.destiny_sea[p].is_empty(): return placement_options(s,p,c,s.hand[p])
			if DoubleDestiny.handles(c): return DoubleDestiny.hand_options(s,p,c)
			if c.id == "S12-C01": return S12.hand_choices(s,p,c)
			if c.id == "M13-04": return FantasyEvents.poet_options(s,p,c)
			if c.id == "M12-28": return FantasyArchive.zone_options(s,p,c,zone)
			var h_out := EffectRuntime.hand_discard_options(s,p,c) if c.art_source == "archive" else {}
			if c.has_soul_arm and not c.dedicated_target_name.is_empty():
				h_out.merge(_soul_arm_hand_options(s,p,c))
			return h_out
		"extra","extra_deck":
			if c.id in Angels.IDS: return Angels.choices(s,p,c)
			if c.id == "M14-70": return ExtraRules.burrow_options(s,p,c)
			if c.id == "M11-80" and c in s.extra_deck[p] and not s.destiny_sea_active[p] and s.has_priority(p):
				if s.boards[p].formation_slot or s.boards[p].magic_count() > 0: return {}
				return {"生命之泉 · 启用命运之海":activate_destiny_sea.bind(s,p)}
			if c.id in ["SP-97","M11-52"]: return FantasyArchive.zone_options(s,p,c,zone)
			if c.id == "SP-77": return FantasyBattle.extra_options(s,p,c)
			return FantasyActions.extra_options(s,p,c)
		"graveyard": return S12.graveyard_choices(s,p,c)
		"removed":
			var options := S12.removed_choices(s,p,c)
			options.merge(preload("res://core/PrintShift.gd").removed_choices(s,p,c))
			return options
		"field":
			var out := {}
			for u:UnitInstance in s.boards[p].face_up_units(true):
				if u.card_data.id != c.id: continue
				var choices := activation_options(s,u)
				for label:String in choices: out["%s%d · %s" % ["攻" if u.current_zone==ATK else "防",u.slot_index+1,label]] = choices[label]
			for m_slot in s.boards[p].magic_slots.size():
				var magic: CardData = s.boards[p].magic_slots[m_slot]
				if magic and magic.id == c.id:
					out.merge(EffectRuntime.magic_activation_options(s,p,m_slot,magic))
			return out
	return {}


static func _stone(s: GameState,p: int,c: CardData) -> void:
	if c not in s.deck[p]: return
	s.deck[p].erase(c)
	s.add_stone(p,c)
	s.deck[p].shuffle()

static func _hit(s: GameState,u: UnitInstance,damage: int,drain_triggers: bool = true,source: UnitInstance = null) -> Dictionary:
	if not u or u.face_down or u.immune_to_card_effects(): return {}
	if Damage.deal(s,u,damage,source):
		s.leave_field(u,s.graveyard[u.owner_id],source,false,true)
	return Damage.choices(s,0) if drain_triggers else {}

static func damage_trigger_options(s: GameState,human_player_id: int = 0) -> Dictionary:
	return Damage.choices(s,human_player_id)

static func attack_trigger_options(s:GameState,u:UnitInstance) -> Dictionary:
	if u and u.card_data.id == "S12-C09": return S12.attack_trigger_options(s,u)
	return {}

## 一个连锁项的所有选择处理完才调用。单纯进场、起动、跳过均无使用成功事件。
static func complete_link_options(s: GameState) -> Dictionary:
	var played := s.complete_chain_card()
	if not played or s.is_game_over: return {}
	return resolution_trigger_options(s,s.effect_chain.current_controller,played)

static func resolution_trigger_options(s:GameState,p:int,c:CardData) -> Dictionary:
	if s.is_game_over or c == null or p < 0 or p > 1 or "梦" not in c.card_name: return {}
	var out := {}
	if s.mana_zone[p].count(Enums.Element.DARK) >= 2 and s.mana_zone[p].size() >= 3:
		for grave_card:CardData in s.graveyard[p]:
			if grave_card.id != "M1-96" or s.boards[p].has_unit_named(grave_card.card_name): continue
			for zone:Enums.ZoneType in [ATK,DEF]:
				for slot in 3:
					if s.boards[p].is_slot_empty(zone,slot):
						out["规则触发 · 暗2无1 · 复活恶梦骑士—恐惧至%s区 %d" % ["攻击" if zone==ATK else "防守",slot+1]] = _m1_96_reanimate.bind(s,p,grave_card,zone,slot)
	return out

static func _m1_96_reanimate(s:GameState,p:int,c:CardData,zone:Enums.ZoneType,slot:int) -> void:
	if s.is_game_over or s.mana_zone[p].count(Enums.Element.DARK) < 2 or s.mana_zone[p].size() < 3: return
	if c not in s.graveyard[p] or s.boards[p].has_unit_named(c.card_name) or not s.boards[p].is_slot_empty(zone,slot): return
	s.graveyard[p].erase(c)
	s.boards[p].place_unit(UnitInstance.new(c,p,slot,zone),zone,slot)

## 选择时消费确切的事件。重复点击或上一步留下的旧回调不能再领一次触发。
static func _consume_event(s: GameState, event: Dictionary, action: Callable) -> Dictionary:
	if s.pending_leave_triggers.is_empty() or not is_same(event,s.pending_leave_triggers[0]) or s.is_game_over: return {}
	s.pending_leave_triggers.pop_front()
	return resolve(action)

static func _event_options(s: GameState, event: Dictionary, choices: Dictionary) -> Dictionary:
	var result := {}
	for label: String in choices:
		result[label] = _consume_event.bind(s,event,choices[label])
	return result

static func leave_trigger_options(s: GameState) -> Dictionary:
	if s.is_game_over or s.pending_leave_triggers.is_empty(): return {}
	var trigger: Dictionary = s.pending_leave_triggers[0]
	var p: int = trigger.owner_id
	var card: CardData = trigger.card
	if trigger.get("kind") == "prevent_destruction":
		return _event_options(s,trigger,preload("res://core/PrintDestruction.gd").choices(s,trigger))
	if trigger.get("kind") in ["axe_end","axe_hand"]:
		return _event_options(s,trigger,preload("res://core/PrintArms.gd").choices(s,trigger))
	if trigger.get("kind") == "magic_broken":
		return _event_options(s,trigger,Runes.broken_choices(s,p,card))
	if trigger.get("kind") == "stone_enter":
		return _event_options(s,trigger,StoneEntry.choices(s,p,card,trigger.played,true))
	if trigger.get("kind") in ["sea","sea_place"]:
		return _event_options(s,trigger,DoubleDestiny.sea_options(s,trigger))
	if trigger.get("kind") == "fantasy_hit":
		return _event_options(s,trigger,preload("res://core/FantasyHits.gd").choices(s,trigger))
	if trigger.get("kind") == "fantasy":
		return _event_options(s,trigger,FantasyEvents.choices(s,trigger))
	if trigger.get("kind") == "stone_hit":
		return _event_options(s,trigger,Stones.hit_choices(s,trigger))
	if trigger.get("kind") == "unit_enter":
		return _event_options(s,trigger,entry_options(s,trigger.unit,false))
	if trigger.get("kind") == "burrow_attack":
		return _event_options(s,trigger,ExtraRules.burrow_attack_options(s,trigger))
	if trigger.get("kind") == "extra_rule":
		return _event_options(s,trigger,ExtraRules.choices(s,trigger))
	if trigger.get("kind") == "flip":
		return _event_options(s,trigger,Ambush.flip_options(s,trigger))
	if str(trigger.get("kind","unit")) == "banish":
		return _banish_trigger_options(s,trigger)
	if str(trigger.get("kind","unit")) == "zone":
		return _zone_trigger_options(s,trigger)
	if str(trigger.get("kind","unit")) == "discard":
		return _m1_84_discard_options(s,trigger)
	if str(trigger.get("kind","unit")) == "magic":
		return {
			"不发动 · 木灵魔法留在墓地 · %s" % card.card_name:_skip_leave_trigger.bind(s,card),
			"离场触发 · 将木灵魔法 %s 放置进法力区" % card.card_name:_m1_44_magic.bind(s,card,p)
		}
	if str(trigger.get("kind","unit")) == "magic_leave":
		var ml_opts := {"不发动 · %s" % card.card_name:_skip_leave_trigger.bind(s,card)}
		ml_opts.merge(EffectRuntime.leave_options(s, card, p))
		return ml_opts
	if card.id in ["M1-36", "G1-24"]:
		return {"离场触发 · 抽一张牌":_m1_36_leave.bind(s,card,p)}
	if card.id == "G1-06":
		var moling_opts := {"不发动 · %s" % card.card_name:_skip_leave_trigger.bind(s,card)}
		for cand: CardData in s.deck[p]:
			if cand.card_type == Enums.CardType.BATTLE_SPIRIT and cand.card_name.contains("柏骥"):
				moling_opts["检索『柏骥』 · " + cand.card_name] = func() -> void:
					if not s.pending_leave_triggers.is_empty() and s.pending_leave_triggers[0].card == card:
						s.pending_leave_triggers.pop_front()
					if s.deck[p].has(cand):
						s.deck[p].erase(cand)
						s.hand[p].append(cand)
						s.deck[p].shuffle()
		return moling_opts
	if card.art_source == "archive" and EffectRuntime.has_trigger(card, "ON_LEAVE"):
		var dsl_leave := {"不发动 · %s" % card.card_name:_skip_leave_trigger.bind(s,card)}
		dsl_leave.merge(EffectRuntime.leave_options(s, card, p))
		return dsl_leave
	var options := {"不发动 · %s" % card.card_name:_skip_leave_trigger.bind(s,card)}
	if card.id in ["M1-34","M1-35"]:
		for i in mini(s.stones[p].size(),s.mana_zone[p].size()):
			var stone: CardData = s.stones[p][i]
			var label := "离场触发 · %s法力石%d · %s，再放置卡组顶牌" % ["回收" if card.id == "M1-34" else "破坏",i+1,stone.card_name]
			options[label] = _consume_event.bind(s,trigger,_exchange_stone.bind(s,p,s.stone_id(p,i),card.id == "M1-34"))
	elif card.id == "M1-37":
		if s.mana_zone[p].size() >= s.mana_zone[1-p].size(): return {}
		var found := false
		for i in mini(6,s.deck[p].size()):
			var candidate: CardData = s.deck[p][i]
			if "沙怒" not in candidate.subtypes: continue
			found = true
			options["离场触发 · 检视并放置沙怒卡 · %s" % candidate.card_name] = _m1_37_leave.bind(s,card,p,candidate)
		if not found:
			options["发动 · 检视后没有沙怒卡，洗牌"] = _m1_37_shuffle.bind(s,card,p)
	return options

static func _banish_trigger_options(s:GameState,trigger:Dictionary) -> Dictionary:
	var p:int = trigger.owner_id
	var card:CardData = trigger.card
	if card.id == "M9-64":
		if s.mana_zone[p].count(Enums.Element.DARK) < 2 or card not in s.removed[p]: return {}
		return {
			"不发动 · 时空魔界穿梭叭留在移出区":_skip_banish_trigger.bind(s,trigger),
			"触发 · 暗2 · 时空魔界穿梭叭移回手牌":_return_banished.bind(s,trigger)
		}
	if card.id in ["S12-C03","S12-C04","S12-C05","S12-C06"] and str(trigger.get("from_zone","")) == "hand":
		if s.mana_zone[p].count(Enums.Element.DARK) < 2: return {}
		var amount := 2 if card.id == "S12-C03" else 1
		return {"规则触发 · %s从手牌移出 · 抽%d张牌" % [card.card_name,amount]:_draw_banish_trigger.bind(s,trigger,amount)}
	return {}

static func _skip_banish_trigger(s:GameState,trigger:Dictionary) -> void:
	if not s.pending_leave_triggers.is_empty() and s.pending_leave_triggers[0] == trigger:
		s.pending_leave_triggers.pop_front()

static func _return_banished(s:GameState,trigger:Dictionary) -> void:
	if s.pending_leave_triggers.is_empty() or s.pending_leave_triggers[0] != trigger: return
	var p:int = trigger.owner_id
	var card:CardData = trigger.card
	if card in s.removed[p] and s.mana_zone[p].count(Enums.Element.DARK) >= 2:
		s.removed[p].erase(card)
		s.hand[p].append(card)
	s.pending_leave_triggers.pop_front()

static func _draw_banish_trigger(s:GameState,trigger:Dictionary,amount:int) -> void:
	if s.pending_leave_triggers.is_empty() or s.pending_leave_triggers[0] != trigger: return
	s.pending_leave_triggers.pop_front()
	for i in amount:
		if not s.draw_card(trigger.owner_id): break

static func _zone_trigger_options(s: GameState,trigger: Dictionary) -> Dictionary:
	var p: int = trigger.owner_id
	var card: CardData = trigger.card
	var unit: UnitInstance = trigger.unit
	var options := {}
	if card.id == "M1-59":
		options["触发 · 迷途悍将本回合 +0/+3"] = _m1_59_zone.bind(s,trigger)
		return options
	options["不发动 · %s 战区移动触发" % card.card_name] = _skip_zone_trigger.bind(s,trigger)
	if card.id == "M1-60":
		var top: Array = s.deck[p].slice(0,3)
		var found := false
		for candidate: CardData in top:
			if "流云" in candidate.subtypes:
				found = true
				options["检视顶三并加入手牌 · %s" % candidate.card_name] = _m1_60_choose.bind(s,trigger,candidate,top)
		if not found:
			options["检视顶三后洗牌 · 没有流云卡"] = _m1_60_shuffle.bind(s,trigger)
	elif card.id == "M1-61":
		for owner: int in [1-p,p]:
			for target: UnitInstance in s.boards[owner].face_up_units():
				if target.card_data.card_type != Enums.CardType.BATTLE_SPIRIT: continue
				if owner != p and target.immune_to_opponent_battle_spirit_effects(): continue
				var zone := "攻" if target.current_zone == ATK else "防"
				options["物理伤害 3 · %s%s%d · %s" % ["己方" if owner == p else "敌方",zone,target.slot_index+1,target.card_data.card_name]] = _m1_61_damage.bind(s,trigger,target)
	elif card.id == "M1-62":
		for target: UnitInstance in s.boards[1-p].face_up_units():
			if target.card_data.card_type != Enums.CardType.BATTLE_SPIRIT or target.immune_to_opponent_battle_spirit_effects(): continue
			var zone := "攻" if target.current_zone == ATK else "防"
			options["移回敌方手牌 · %s%d · %s" % [zone,target.slot_index+1,target.card_data.card_name]] = _m1_62_return_enemy.bind(s,trigger,target)
	return options

static func _skip_zone_trigger(s: GameState,trigger: Dictionary) -> void:
	if not s.pending_leave_triggers.is_empty() and s.pending_leave_triggers[0] == trigger:
		s.pending_leave_triggers.pop_front()

static func _m1_59_zone(s: GameState,trigger: Dictionary) -> void:
	if s.pending_leave_triggers.is_empty() or s.pending_leave_triggers[0] != trigger: return
	var unit: UnitInstance = trigger.unit
	if unit and unit in s.boards[unit.owner_id].face_up_units(true) and not unit.effects_suppressed_this_turn and unit.can_receive_stat_modifiers():
		unit.current_dp += 3
		unit.max_dp += 3
		unit.temporary_dp_bonus += 3
	s.pending_leave_triggers.pop_front()

static func _m1_60_shuffle(s: GameState,trigger: Dictionary) -> void:
	if s.pending_leave_triggers.is_empty() or s.pending_leave_triggers[0] != trigger: return
	var p: int = trigger.owner_id
	s.deck[p].shuffle()
	s.pending_leave_triggers.pop_front()

static func _m1_60_choose(s: GameState,trigger: Dictionary,chosen: CardData,top: Array) -> Dictionary:
	if s.pending_leave_triggers.is_empty() or s.pending_leave_triggers[0] != trigger: return {}
	var p: int = trigger.owner_id
	if chosen not in s.deck[p].slice(0,3) or "流云" not in chosen.subtypes: return {}
	for card: CardData in top:
		if card in s.deck[p]: s.deck[p].erase(card)
	s.hand[p].append(chosen)
	var remaining: Array = top.duplicate()
	remaining.erase(chosen)
	return _m1_60_order_options(s,trigger,remaining)

static func _m1_60_order_options(s: GameState,trigger: Dictionary,remaining: Array) -> Dictionary:
	if remaining.is_empty():
		if not s.pending_leave_triggers.is_empty() and s.pending_leave_triggers[0] == trigger: s.pending_leave_triggers.pop_front()
		return {}
	var options := {}
	for card: CardData in remaining:
		options["放回卡组顶 · %s" % card.card_name] = _m1_60_place.bind(s,trigger,remaining,card,true)
		options["放回卡组底 · %s" % card.card_name] = _m1_60_place.bind(s,trigger,remaining,card,false)
	return options

static func _m1_60_place(s: GameState,trigger: Dictionary,remaining: Array,card: CardData,to_top: bool) -> Dictionary:
	if s.pending_leave_triggers.is_empty() or s.pending_leave_triggers[0] != trigger or card not in remaining: return {}
	var p: int = trigger.owner_id
	if to_top: s.deck[p].push_front(card)
	else: s.deck[p].push_back(card)
	var next: Array = remaining.duplicate()
	next.erase(card)
	return _m1_60_order_options(s,trigger,next)

static func _m1_61_damage(s: GameState,trigger: Dictionary,target: UnitInstance) -> Dictionary:
	if s.pending_leave_triggers.is_empty() or s.pending_leave_triggers[0] != trigger: return {}
	s.pending_leave_triggers.pop_front()
	if not target or target not in s.boards[target.owner_id].face_up_units(true) or (target.owner_id != trigger.owner_id and target.immune_to_opponent_battle_spirit_effects()): return {}
	return _hit(s,target,3)

static func _m1_62_return_enemy(s: GameState,trigger: Dictionary,target: UnitInstance) -> Dictionary:
	if s.pending_leave_triggers.is_empty() or s.pending_leave_triggers[0] != trigger: return {}
	var p: int = trigger.owner_id
	s.pending_leave_triggers.pop_front()
	if not target or target.owner_id == p or target not in s.boards[target.owner_id].face_up_units(true): return {}
	s.leave_field(target,s.hand[target.owner_id])
	return _m1_62_own_options(s,p)

static func _m1_62_own_options(s: GameState,p: int) -> Dictionary:
	var options := {}
	for target: UnitInstance in s.boards[p].face_up_units():
		if target.card_data.card_type != Enums.CardType.BATTLE_SPIRIT: continue
		var zone := "攻" if target.current_zone == ATK else "防"
		options["移回己方手牌 · %s%d · %s" % [zone,target.slot_index+1,target.card_data.card_name]] = s.leave_field.bind(target,s.hand[p])
	return options

static func _skip_leave_trigger(s: GameState,card: CardData) -> void:
	if not s.pending_leave_triggers.is_empty() and s.pending_leave_triggers[0].card == card:
		s.pending_leave_triggers.pop_front()

static func _m1_84_discard_options(s:GameState,trigger:Dictionary) -> Dictionary:
	var card:CardData = trigger.card
	var p:int = trigger.owner_id
	if card.id != "M1-84" or card not in s.graveyard[p] or s.mana_zone[p].count(Enums.Element.LIGHT) < 1 or s.mana_zone[p].size() < 2: return {}
	var out := {}
	for zone:Enums.ZoneType in [ATK,DEF]:
		for slot in 3:
			if s.boards[p].is_slot_empty(zone,slot):
				out["舍弃触发 · 光1无1 · 将 %s 放置进%s区 %d" % [card.card_name,"攻击" if zone==ATK else "防守",slot+1]] = _m1_84_reanimate.bind(s,card,p,zone,slot)
	return out

static func _m1_84_reanimate(s:GameState,card:CardData,p:int,zone:Enums.ZoneType,slot:int) -> void:
	if s.pending_leave_triggers.is_empty() or s.pending_leave_triggers[0].card != card or card not in s.graveyard[p] or not s.boards[p].is_slot_empty(zone,slot): return
	s.graveyard[p].erase(card)
	s.boards[p].place_unit(UnitInstance.new(card,p,slot,zone),zone,slot)
	s.pending_leave_triggers.pop_front()

static func _m1_36_leave(s: GameState,card: CardData,p: int) -> void:
	if s.pending_leave_triggers.is_empty() or s.pending_leave_triggers[0].card != card: return
	s.pending_leave_triggers.pop_front()
	s.draw_card(p)

static func _m1_44_magic(s: GameState,card: CardData,p: int) -> void:
	if s.pending_leave_triggers.is_empty() or s.pending_leave_triggers[0].card != card: return
	if card not in s.graveyard[p] or card.card_type not in [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL] or "木灵" not in card.subtypes:
		s.pending_leave_triggers.pop_front()
		return
	s.graveyard[p].erase(card)
	s.add_stone(p,card)
	s.pending_leave_triggers.pop_front()

static func _put_top_into_mana(s: GameState,p: int) -> void:
	if s.deck[p].is_empty(): return
	var card: CardData = s.deck[p].pop_front()
	s.add_stone(p,card)

static func _exchange_stone(s: GameState, p: int, serial: int, recover: bool) -> void:
	var stone := s.take_stone(p,s.stone_index(p,serial))
	if not stone: return
	var destination := s.hand[p] if recover else s.graveyard[p]
	destination.append(stone)
	_put_top_into_mana(s,p)

static func _m1_37_leave(s: GameState,card: CardData,p: int,candidate: CardData) -> void:
	if s.pending_leave_triggers.is_empty() or s.pending_leave_triggers[0].card != card: return
	var index := s.deck[p].find(candidate)
	if index < 0 or index >= 6 or "沙怒" not in candidate.subtypes: return
	s.deck[p].erase(candidate)
	s.add_stone(p,candidate)
	s.deck[p].shuffle()
	s.pending_leave_triggers.pop_front()

static func _m1_37_shuffle(s: GameState,card: CardData,p: int) -> void:
	if s.pending_leave_triggers.is_empty() or s.pending_leave_triggers[0].card != card: return
	s.deck[p].shuffle()
	s.pending_leave_triggers.pop_front()

static func resolve_ai_leave_triggers(s: GameState,human_player_id: int = 0) -> void:
	while not s.pending_leave_triggers.is_empty() and not s.is_game_over:
		var owner: int = s.pending_leave_triggers[0].owner_id
		if owner == human_player_id: return
		resolve_ai_leave_trigger(s)

## 场景每次只代办队首事件，再按下一个事件的控制者和种类决定是否询问玩家。
static func resolve_ai_leave_trigger(s: GameState) -> void:
	if s.is_game_over or s.pending_leave_triggers.is_empty(): return
	var owner: int = s.pending_leave_triggers[0].owner_id
	var options := leave_trigger_options(s)
	if options.is_empty():
		s.pending_leave_triggers.pop_front()
		return
	var selected := ""
	var kind := str(s.pending_leave_triggers[0].get("kind","unit"))
	if kind == "extra_rule" and s.pending_leave_triggers[0].card.id == "SP-133" and s.deck[owner].size() < 5:
		s.pending_leave_triggers.pop_front()
		return
	var nested_zone_sequence := kind in ["prevent_destruction","flip","stone_enter","unit_enter","fantasy","fantasy_hit"] or (kind == "zone" and str(s.pending_leave_triggers[0].card.id) in ["M1-60","M1-62"])
	for label: String in options:
		if not label.begins_with("不发动") and not label.begins_with("发动 · 检视后"):
			selected = label
			break
	if selected.is_empty():
		selected = str(options.keys()[0])
	var follow := resolve(options[selected])
	if nested_zone_sequence:
		while not follow.is_empty() and not s.is_game_over:
			follow = resolve(follow.values()[0])

static func damage_options(s: GameState,p: int,amount: int,players: bool,units: bool,own: bool,attack_only: bool = false,skip_prevented: bool = true) -> Dictionary:
	var result := {}
	if players:
		if not s.player_immune_to(1-p,p): result["对手 · %d 点伤害" % amount] = s.apply_damage_to_player.bind(1-p,amount,false,p)
		result["自己 · %d 点伤害" % amount] = s.apply_damage_to_player.bind(p,amount,false,p)
	if units:
		for owner: int in [1-p,p]:
			if owner == p and not own: continue
			var board := s.boards[owner]
			for u: UnitInstance in board.face_up_units():
				if not u.allows_effect(p): continue
				if attack_only and u.current_zone != Enums.ZoneType.ATTACK_ZONE: continue
				if u.card_data.card_type != Enums.CardType.BATTLE_SPIRIT: continue
				if owner != p and u.immune_to_opponent_battle_spirit_effects(): continue
				if skip_prevented and board.prevents_special_damage(u): continue
				var title := "%s%s%d · %s" % ["己方" if owner == p else "敌方","攻" if u.current_zone == Enums.ZoneType.ATTACK_ZONE else "防",u.slot_index+1,u.card_data.card_name]
				result[title] = _hit.bind(s,u,amount)
	return result

static func _discard_fire(s: GameState,p: int,c: CardData) -> void:
	s.discard_card(p,c,"deck")
	s.deck[p].shuffle()

static func _m1_12_discard(s: GameState,p: int,c: CardData) -> Dictionary:
	if not s.hand[p].has(c): return {}
	s.discard_card(p,c)
	return damage_options(s,p,4,true,false,false)

static func _m1_13_exile(s: GameState,u: UnitInstance,spell_owner: int,spell: CardData) -> Dictionary:
	if not u or s.used.has(u) or u not in s.boards[u.owner_id].face_up_units(true): return {}
	if spell not in s.graveyard[spell_owner]: return {}
	s.used[u] = true
	s.graveyard[spell_owner].erase(spell)
	s.removed[spell_owner].append(spell)
	return damage_options(s,u.owner_id,3,false,true,true)

static func _m1_15_targets(s: GameState,p: int) -> Dictionary:
	var options := {}
	for owner: int in [1-p,p]:
		var board := s.boards[owner]
		for target: UnitInstance in board.face_up_units():
			if target.card_data.card_type != Enums.CardType.BATTLE_SPIRIT: continue
			if s.blocks_effect_move(target,p) or not target.allows_effect(p,CardDatabase.get_card("M1-15")): continue
			if owner != p and target.immune_to_opponent_battle_spirit_effects(): continue
			var zone := "攻" if target.current_zone == ATK else "防"
			options["移回手牌 · %s%s%d · %s" % ["敌方" if owner != p else "己方",zone,target.slot_index+1,target.card_data.card_name]] = _m1_15_return.bind(s,p,target)
	return options

static func _m1_15_return(s: GameState,p: int,target: UnitInstance) -> void:
	if not target or s.blocks_effect_move(target,p) or target not in s.boards[target.owner_id].face_up_units(true): return
	s.leave_field(target,s.hand[target.owner_id])

static func _m1_15_exile(s: GameState,u: UnitInstance,spell: CardData) -> Dictionary:
	if not u or u.owner_id != s.active_player_id or not s.can_resolve_effect_for(u.owner_id) or s.used.has(u): return {}
	if u not in s.boards[u.owner_id].face_up_units(true): return {}
	if spell not in s.graveyard[u.owner_id]: return {}
	s.used[u] = true
	s.graveyard[u.owner_id].erase(spell)
	s.removed[u.owner_id].append(spell)
	return _m1_15_targets(s,u.owner_id)

static func _revive_burn(s: GameState,p: int,c: CardData,zone: Enums.ZoneType,slot: int) -> Dictionary:
	if not s.graveyard[p].has(c) or not s.boards[p].is_slot_empty(zone,slot): return {}
	if not s.boards[p].place_unit(UnitInstance.new(c,p,slot,zone),zone,slot): return {}
	s.graveyard[p].erase(c)
	return damage_options(s,p,2,false,true,true)

static func _recover_vehicle(s: GameState,p: int,c: CardData) -> void:
	if c.card_type != Enums.CardType.VEHICLE or c.defense_power > 3 or not s.graveyard[p].has(c): return
	s.graveyard[p].erase(c)
	s.hand[p].append(c)

static func _shown_card_rules(s: GameState,p: int,shown: CardData) -> Dictionary:
	if not shown or s.is_game_over: return {}
	match shown.id:
		"M1-02": return _m1_02_reveal_options(s,p)
		"M1-16": return _m1_16_reveal_options(s,p)
		"M1-18": return _m1_18_reveal_options(s,p)
		"M1-49": return _m1_49_reveal_options(s,p)
		"M1-63": return _m1_63_reveal_options(s,p)
		"M1-19":
			if not s.deck[1-p].is_empty() and not FantasyEvents.protects_player_and_deck(s,1-p,shown):
				s.graveyard[1-p].append(s.deck[1-p].pop_front())
	return {}

static func _m1_16_entry(s: GameState,p: int,shown: CardData) -> Dictionary:
	if not s.hand[p].has(shown) or shown.card_type != Enums.CardType.BATTLE_SPIRIT or "武侠" not in shown.subtypes: return {}
	s.draw_card(p)
	return _shown_card_rules(s,p,shown)

static func _m1_16_reveal_options(s: GameState,p: int) -> Dictionary:
	if s.deck[p].is_empty(): return {}
	var top: CardData = s.deck[p][0]
	return {
		"展示卡组顶牌 · %s · 放回顶端" % top.card_name: _m1_16_reorder.bind(s,p,top,false),
		"展示卡组顶牌 · %s · 放回底端" % top.card_name: _m1_16_reorder.bind(s,p,top,true)
	}

static func _m1_16_reorder(s: GameState,p: int,card: CardData,to_bottom: bool) -> void:
	if s.deck[p].is_empty() or s.deck[p][0] != card: return
	s.deck[p].pop_front()
	if to_bottom: s.deck[p].push_back(card)
	else: s.deck[p].push_front(card)

static func _m1_17_activate(s: GameState,u: UnitInstance,shown: CardData,target: int) -> Dictionary:
	if not u or not s.can_resolve_effect_for(u.owner_id) or u not in s.boards[u.owner_id].face_up_units(true) or s.used.has(u): return {}
	if not s.hand[u.owner_id].has(shown) or shown.card_type != Enums.CardType.BATTLE_SPIRIT or "武侠" not in shown.subtypes: return {}
	s.used[u] = true
	s.apply_damage_to_player(target,3,false,u.owner_id)
	return _shown_card_rules(s,u.owner_id,shown)

static func _m1_18_entry(s: GameState,p: int,shown: CardData) -> Dictionary:
	if not s.hand[p].has(shown) or shown.card_type != Enums.CardType.BATTLE_SPIRIT or "武侠" not in shown.subtypes: return {}
	var options := {}
	for owner: int in [1-p,p]:
		for target: UnitInstance in s.boards[owner].face_up_units():
			if target.card_data.card_type != Enums.CardType.BATTLE_SPIRIT: continue
			if owner != p and target.immune_to_opponent_battle_spirit_effects(): continue
			var zone := "攻" if target.current_zone == ATK else "防"
			options["本回合失去效果和战斗修正 · %s%s%d · %s" % ["敌方" if owner != p else "己方",zone,target.slot_index+1,target.card_data.card_name]] = _m1_18_suppress.bind(s,p,target,shown)
	return options

static func _m1_18_suppress(s: GameState,p: int,target: UnitInstance,shown: CardData) -> Dictionary:
	if not target or target not in s.boards[target.owner_id].face_up_units(true): return {}
	if target.owner_id != p and target.immune_to_opponent_battle_spirit_effects(): return {}
	target.suppress_effects_this_turn()
	s.refresh_colonies()
	if target.is_destroyed(): s.leave_field(target,s.graveyard[target.owner_id],null,false,true)
	return _shown_card_rules(s,p,shown)

static func _m1_18_reveal_options(s: GameState,p: int) -> Dictionary:
	var options := {}
	for target: UnitInstance in s.boards[p].face_up_units():
		if target.card_data.card_type != Enums.CardType.BATTLE_SPIRIT or "武侠" not in target.card_data.subtypes: continue
		options["保护移动 · %s · 本回合不能被卡牌效果移区" % target.card_data.card_name] = _m1_18_protect.bind(s,p,target)
	return options

static func _m1_18_protect(s: GameState,p: int,target: UnitInstance) -> void:
	if target and target.owner_id == p and target in s.boards[p].face_up_units(true):
		target.cannot_be_moved_by_card_effect_this_turn = true

static func _m1_49_reveal_options(s: GameState,p: int) -> Dictionary:
	var options := {}
	for target: UnitInstance in s.boards[p].face_up_units():
		if target.card_data.card_type != Enums.CardType.BATTLE_SPIRIT or "武侠" not in target.card_data.subtypes: continue
		var zone := "攻" if target.current_zone == ATK else "防"
		options["M1-49 被展示 · 授予防守 · %s%d · %s" % [zone,target.slot_index+1,target.card_data.card_name]] = _m1_49_grant_defense.bind(s,p,target)
	return options

static func _m1_49_grant_defense(s: GameState,p: int,target: UnitInstance) -> void:
	if target and target.owner_id == p and target in s.boards[p].face_up_units(true) and target.card_data.card_type == Enums.CardType.BATTLE_SPIRIT and "武侠" in target.card_data.subtypes:
		target.temporary_defense = true

static func _m1_63_reveal_options(s: GameState,p: int) -> Dictionary:
	var options := {}
	for target: UnitInstance in s.boards[p].face_up_units():
		if target.card_data.card_type != Enums.CardType.BATTLE_SPIRIT or "武侠" not in target.card_data.subtypes: continue
		var zone := "攻" if target.current_zone == ATK else "防"
		options["M1-63 被展示 · 防守区也能攻击 · %s%d · %s" % [zone,target.slot_index+1,target.card_data.card_name]] = _m1_63_grant_advance.bind(s,p,target)
	return options

static func _m1_63_grant_advance(s: GameState,p: int,target: UnitInstance) -> void:
	if target and target.owner_id == p and target in s.boards[p].face_up_units(true) and target.card_data.card_type == Enums.CardType.BATTLE_SPIRIT and "武侠" in target.card_data.subtypes:
		target.temporary_attack_from_defense = true

static func _m1_19_entry(s: GameState,p: int,shown: CardData,target: int) -> Dictionary:
	if not s.hand[p].has(shown) or shown.card_type != Enums.CardType.BATTLE_SPIRIT or "武侠" not in shown.subtypes: return {}
	if target != p and FantasyEvents.protects_player_and_deck(s,target,CardDatabase.get_card("M1-19")): return {}
	s.apply_damage_to_player(target,2,false,p)
	return _shown_card_rules(s,p,shown)

static func _m1_49_entry(s: GameState,u: UnitInstance,shown: CardData) -> Dictionary:
	if not u or u.card_data.id != "M1-49" or u.effects_suppressed_this_turn or u not in s.boards[u.owner_id].face_up_units(true): return {}
	if not s.hand[u.owner_id].has(shown) or shown.card_type != Enums.CardType.BATTLE_SPIRIT or "武侠" not in shown.subtypes: return {}
	u.current_dp += 2
	u.max_dp += 2
	u.temporary_dp_bonus += 2
	return _shown_card_rules(s,u.owner_id,shown)

static func _m1_63_entry(s: GameState,p: int,shown: CardData) -> Dictionary:
	if not s.hand[p].has(shown) or shown.card_type != Enums.CardType.BATTLE_SPIRIT or "武侠" not in shown.subtypes: return {}
	return _sequence(_shown_card_rules(s,p,shown),_m1_63_target_options(s,p))

static func _m1_63_target_options(s: GameState,p: int) -> Dictionary:
	var options := {}
	for owner: int in [1-p,p]:
		for target: UnitInstance in s.boards[owner].face_up_units():
			if target.card_data.card_type != Enums.CardType.BATTLE_SPIRIT: continue
			if owner != p and target.immune_to_opponent_battle_spirit_effects(): continue
			var zone := "攻" if target.current_zone == ATK else "防"
			options["移回手牌 · %s%s%d · %s" % ["敌方" if owner != p else "己方",zone,target.slot_index+1,target.card_data.card_name]] = _m1_63_return.bind(s,target)
	return options

static func _m1_63_return(s: GameState,target: UnitInstance) -> void:
	if target and target in s.boards[target.owner_id].face_up_units(true):
		s.leave_field(target,s.hand[target.owner_id])

static func _m1_64_recover(s: GameState,p: int,recovered: CardData) -> void:
	if recovered in s.graveyard[p]:
		s.graveyard[p].erase(recovered)
		s.hand[p].append(recovered)

static func _m1_71_recover(s: GameState,p: int,spell: CardData) -> void:
	if spell in s.graveyard[p] and spell.card_type in [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL] and "秩序" in spell.subtypes:
		s.graveyard[p].erase(spell)
		s.hand[p].append(spell)

static func _m1_30_entry_options(s: GameState,p: int) -> Dictionary:
	var options := {}
	for found: CardData in s.deck[p].slice(0,4):
		if "海底人" in found.subtypes:
			options["展示并加入手牌 · %s" % found.card_name] = _m1_30_search.bind(s,p,found)
	return options

static func _m1_30_search(s: GameState,p: int,found: CardData) -> Dictionary:
	if found not in s.deck[p].slice(0,4) or "海底人" not in found.subtypes: return {}
	s.deck[p].erase(found)
	s.hand[p].append(found)
	s.deck[p].shuffle()
	return _shown_card_rules(s,p,found)

static func _m1_25_key(u: UnitInstance) -> String:
	return "M1-25:%d" % u.get_instance_id()

static func _m1_21_key(u: UnitInstance) -> String:
	return "M1-21:return:%d" % u.get_instance_id()

static func _m1_21_return(s: GameState,u: UnitInstance) -> void:
	if not u or not s.can_resolve_effect_for(u.owner_id) or u not in s.boards[u.owner_id].face_up_units(true): return
	var key := _m1_21_key(u)
	if s.used.has(key): return
	s.used[key] = true
	s.leave_field(u,s.hand[u.owner_id])

static func _m1_26_key(u: UnitInstance) -> String:
	return "M1-26:damage:%d" % u.get_instance_id()

static func _m1_26_damage(s: GameState,u: UnitInstance,sacrifice: UnitInstance,target: UnitInstance) -> Dictionary:
	if not u or not s.can_resolve_effect_for(u.owner_id) or s.used.has(_m1_26_key(u)): return {}
	if not sacrifice or sacrifice.owner_id != u.owner_id or sacrifice.card_data.card_type != Enums.CardType.BATTLE_SPIRIT: return {}
	if sacrifice not in s.boards[u.owner_id].face_up_units(true): return {}
	if not target or target == sacrifice or target not in s.boards[target.owner_id].face_up_units(true): return {}
	if target.owner_id != u.owner_id and target.immune_to_opponent_battle_spirit_effects(): return {}
	s.used[_m1_26_key(u)] = true
	s.leave_field(sacrifice,s.graveyard[u.owner_id])
	return _hit(s,target,2)

static func _m1_26_options(s: GameState,u: UnitInstance) -> Dictionary:
	var options := {}
	if s.used.has(_m1_26_key(u)): return options
	for sacrifice: UnitInstance in s.boards[u.owner_id].face_up_units():
		if sacrifice.card_data.card_type != Enums.CardType.BATTLE_SPIRIT: continue
		for owner: int in [1-u.owner_id,u.owner_id]:
			for target: UnitInstance in s.boards[owner].face_up_units():
				if target == sacrifice or (owner != u.owner_id and target.immune_to_opponent_battle_spirit_effects()): continue
				var side := "敌方" if owner != u.owner_id else "己方"
				var target_zone := "攻" if target.current_zone == ATK else "防"
				var sacrifice_zone := "攻" if sacrifice.current_zone == ATK else "防"
				var label := "破坏己方%s%d · %s，然后对%s%s%d · %s造成 2 点物理伤害" % [sacrifice_zone,sacrifice.slot_index+1,sacrifice.card_data.card_name,side,target_zone,target.slot_index+1,target.card_data.card_name]
				options[label] = _m1_26_damage.bind(s,u,sacrifice,target)
	return options

static func _m1_38_key(u: UnitInstance) -> String:
	return "M1-38:%d" % u.get_instance_id()

static func _m1_38_options(s: GameState,u: UnitInstance) -> Dictionary:
	var options := {}
	var p := u.owner_id
	for i in s.stones[p].size():
		if i >= s.mana_zone[p].size(): break
		var spirit: CardData = s.stones[p][i]
		if spirit.card_type != Enums.CardType.BATTLE_SPIRIT or "沙怒" not in spirit.subtypes or not s.boards[p].allows_unit(spirit): continue
		for zone: Enums.ZoneType in [ATK,DEF]:
			for slot in 3:
				if not s.boards[p].is_slot_empty(zone,slot): continue
				var zone_name := "攻击" if zone == ATK else "防守"
				options["移入%s区 %d · 法力石%d %s · 再放置卡组顶牌" % [zone_name,slot+1,i+1,spirit.card_name]] = _m1_38_activate.bind(s,u,s.stone_id(p,i),spirit,zone,slot)
	return options

static func _m1_38_activate(s: GameState,u: UnitInstance,serial: int,spirit: CardData,zone: Enums.ZoneType,slot: int) -> void:
	if not u or u.owner_id != s.active_player_id or not s.can_resolve_effect_for(u.owner_id) or s.used.has(_m1_38_key(u)): return
	if u not in s.boards[u.owner_id].face_up_units(true): return
	var index := s.stone_index(u.owner_id,serial)
	if index < 0 or s.stones[u.owner_id][index] != spirit or index >= s.mana_zone[u.owner_id].size(): return
	if "沙怒" not in spirit.subtypes or spirit.card_type != Enums.CardType.BATTLE_SPIRIT or not s.boards[u.owner_id].is_slot_empty(zone,slot): return
	var p := u.owner_id
	if not s.boards[p].allows_unit(spirit) or not s.boards[p].place_unit(UnitInstance.new(spirit,p,slot,zone),zone,slot): return
	s.take_stone(p,index)
	s.used[_m1_38_key(u)] = true
	_put_top_into_mana(s,p)

static func _m1_47_count_key(u: UnitInstance) -> String:
	return "M1-47:count:%d" % u.get_instance_id()

static func _m1_47_options(s: GameState,u: UnitInstance) -> Dictionary:
	var options := {}
	if int(s.used.get(_m1_47_count_key(u),0)) >= 3: return options
	var p := u.owner_id
	for i in s.stones[p].size():
		if i >= s.mana_zone[p].size(): break
		var card: CardData = s.stones[p][i]
		if "木灵" not in card.subtypes: continue
		options["起动 · 将木灵法力石%d %s 移回手牌" % [i+1,card.card_name]] = _m1_47_return.bind(s,u,s.stone_id(p,i),card)
	return options

static func _m1_47_return(s: GameState,u: UnitInstance,serial: int,card: CardData) -> void:
	if not u or not s.can_resolve_effect_for(u.owner_id) or u not in s.boards[u.owner_id].face_up_units(true): return
	var index := s.stone_index(u.owner_id,serial)
	if index < 0 or s.stones[u.owner_id][index] != card or index >= s.mana_zone[u.owner_id].size(): return
	var key := _m1_47_count_key(u)
	if int(s.used.get(key,0)) >= 3: return
	s.take_stone(u.owner_id,index)
	s.hand[u.owner_id].append(card)
	s.used[key] = int(s.used.get(key,0))+1

static func _m1_48_options(s: GameState,u: UnitInstance) -> Dictionary:
	var options := {}
	if not u or u.attacks_performed_this_turn >= 3: return options
	for shown: CardData in s.hand[u.owner_id]:
		if shown.card_type == Enums.CardType.BATTLE_SPIRIT and "武侠" in shown.subtypes:
			options["展示 %s · 此卡本回合最多攻击三次" % shown.card_name] = _m1_48_activate.bind(s,u,shown)
	return options

static func _m1_48_activate(s: GameState,u: UnitInstance,shown: CardData) -> Dictionary:
	if not u or u.owner_id != s.active_player_id or not s.can_resolve_effect_for(u.owner_id) or s.used.has(u): return {}
	if u not in s.boards[u.owner_id].face_up_units(true): return {}
	if not s.hand[u.owner_id].has(shown) or shown.card_type != Enums.CardType.BATTLE_SPIRIT or "武侠" not in shown.subtypes: return {}
	u.temporary_max_attacks_per_turn = 3
	u.has_attacked_this_turn = u.attacks_performed_this_turn >= 3
	s.used[u] = true
	return _shown_card_rules(s,u.owner_id,shown)

static func _m1_stat_options(s: GameState,u: UnitInstance) -> Dictionary:
	var options := {}
	if not u or u.effects_suppressed_this_turn or u not in s.boards[u.owner_id].face_up_units(true): return options
	var ap_delta := 2 if u.card_data.id == "M1-45" else -2
	var dp_delta := -2 if u.card_data.id == "M1-45" else 2
	for target: UnitInstance in s.boards[u.owner_id].face_up_units():
		if target.card_data.card_type != Enums.CardType.BATTLE_SPIRIT or not target.can_receive_stat_modifiers(): continue
		if not target.allows_effect(u.owner_id,u.card_data): continue
		var zone := "攻" if target.current_zone == ATK else "防"
		options["本回合 %+d/%+d · %s%d · %s" % [ap_delta,dp_delta,zone,target.slot_index+1,target.card_data.card_name]] = _use.bind(s,u,_m1_apply_temp_stats.bind(s,target,ap_delta,dp_delta,u.card_data))
	return options

static func _m1_apply_temp_stats(s: GameState,target: UnitInstance,ap_delta: int,dp_delta: int,source: CardData = null) -> void:
	if not target or not target.can_receive_stat_modifiers() or target not in s.boards[target.owner_id].face_up_units(true): return
	if source and not target.allows_effect(target.owner_id,source): return
	target.current_ap += ap_delta
	target.temporary_ap_bonus += ap_delta
	target.current_dp += dp_delta
	target.max_dp += dp_delta
	target.temporary_dp_bonus += dp_delta
	if target.is_destroyed(): s.leave_field(target,s.graveyard[target.owner_id],null,false,true)

static func _m1_56_count_key(u: UnitInstance) -> String:
	return "M1-56:count:%d" % u.get_instance_id()

static func _m1_56_options(s: GameState,u: UnitInstance) -> Dictionary:
	var options := {}
	if not u or not s.has_priority(u.owner_id) or u not in s.boards[u.owner_id].face_up_units(true) or int(s.used.get(_m1_56_count_key(u),0)) >= 2: return options
	var p := u.owner_id
	var board := s.boards[p]
	for target: UnitInstance in board.face_up_units():
		if "琉璃" not in target.card_data.subtypes: continue
		options["回收琉璃战场卡 · %s%d · %s" % ["攻" if target.current_zone == ATK else "防",target.slot_index+1,target.card_data.card_name]] = _m1_56_return.bind(s,u,target,"unit",-1)
	for slot in board.magic_slots.size():
		var magic: CardData = board.magic_slots[slot]
		if magic and "琉璃" in magic.subtypes:
			options["回收琉璃魔法 · %d · %s" % [slot+1,magic.card_name]] = _m1_56_return.bind(s,u,magic,"magic",slot)
	var formation: CardData = board.formation_slot
	if formation and "琉璃" in formation.subtypes:
		options["回收琉璃阵型 · %s" % formation.card_name] = _m1_56_return.bind(s,u,formation,"formation",-1)
	return options

static func _m1_56_return(s: GameState,u: UnitInstance,target: Variant,kind: String,slot: int) -> void:
	if not u or not s.can_resolve_effect_for(u.owner_id): return
	var key := _m1_56_count_key(u)
	if int(s.used.get(key,0)) >= 2 or u not in s.boards[u.owner_id].face_up_units(true): return
	var p := u.owner_id
	var board := s.boards[p]
	var recovered: CardData
	if kind == "unit":
		if not target is UnitInstance or target not in board.face_up_units(true) or "琉璃" not in target.card_data.subtypes: return
		recovered = target.card_data
		s.leave_field(target,s.hand[p])
	elif kind == "magic":
		if slot < 0 or slot >= board.magic_slots.size(): return
		recovered = board.magic_slots[slot]
		if not recovered or "琉璃" not in recovered.subtypes: return
		var host: UnitInstance = board.shield_targets.get(slot)
		board.remove_magic(slot)
		s.hand[p].append(recovered)
		if host and host.is_destroyed(): s.leave_field(host,s.graveyard[p],null,false,true)
	elif kind == "formation":
		recovered = board.formation_slot
		if not recovered or "琉璃" not in recovered.subtypes: return
		board.formation_slot = null
		s.hand[p].append(recovered)
	else:
		return
	s.used[key] = int(s.used.get(key,0))+1
	if u in board.face_up_units(true) and not u.effects_suppressed_this_turn and u.can_receive_stat_modifiers():
		u.current_ap += 1
		u.temporary_ap_bonus += 1
		u.current_dp += 1
		u.max_dp += 1
		u.temporary_dp_bonus += 1

static func _m1_72_grave_key(u: UnitInstance) -> String:
	return "M1-72:grave:%d" % u.get_instance_id()

static func _m1_72_search_key(u: UnitInstance) -> String:
	return "M1-72:search:%d" % u.get_instance_id()

static func _m1_72_options(s: GameState,u: UnitInstance) -> Dictionary:
	var options := {}
	if not u or u not in s.boards[u.owner_id].face_up_units(true): return options
	var p := u.owner_id
	var targets := s.boards[1-p].face_up_units()
	if not s.used.has(_m1_72_grave_key(u)) and not s.graveyard[p].is_empty():
		var valid_target := false
		for target: UnitInstance in targets:
			if target.card_data.card_type == Enums.CardType.BATTLE_SPIRIT and not target.immune_to_opponent_battle_spirit_effects() and not s.boards[target.owner_id].prevents_special_damage(target): valid_target = true
		if valid_target:
			for count in range(1,s.graveyard[p].size()+1):
				options["起动 · 返底 %d 张墓地卡并造成 %d 点神圣伤害" % [count,count]] = _m1_72_begin_grave.bind(s,u,count)
	if not s.used.has(_m1_72_search_key(u)):
		var found := false
		for card: CardData in s.deck[p]:
			if card.id == "M1-66": found = true
		if found:
			for zone: Enums.ZoneType in [ATK,DEF]:
				for slot in 3:
					if s.boards[p].is_slot_empty(zone,slot):
						options["起动 · 检索灵光戒卫并放置进%s区%d" % ["攻击" if zone == ATK else "防守",slot+1]] = _m1_72_search.bind(s,u,zone,slot)
	return options

static func _m1_72_begin_grave(s: GameState,u: UnitInstance,count: int) -> Dictionary:
	if not u or not s.can_resolve_effect_for(u.owner_id) or s.used.has(_m1_72_grave_key(u)) or count <= 0 or count > s.graveyard[u.owner_id].size(): return {}
	s.used[_m1_72_grave_key(u)] = true
	return _m1_72_pick_grave(s,u,count,[])

static func _m1_72_pick_grave(s: GameState,u: UnitInstance,count: int,picked: Array) -> Dictionary:
	var p := u.owner_id
	if picked.size() >= count:
		for card: CardData in picked:
			if card not in s.graveyard[p]: return {}
		for card: CardData in picked:
			s.graveyard[p].erase(card)
			s.deck[p].push_back(card)
		var options := {}
		for target: UnitInstance in s.boards[1-p].face_up_units():
			if target.card_data.card_type != Enums.CardType.BATTLE_SPIRIT or target.immune_to_opponent_battle_spirit_effects() or s.boards[1-p].prevents_special_damage(target): continue
			var zone := "攻" if target.current_zone == ATK else "防"
			options["神圣伤害 %d · 敌方%s%d · %s" % [count,zone,target.slot_index+1,target.card_data.card_name]] = _m1_72_damage.bind(s,u,target,count)
		return options
	var options := {}
	for card: CardData in s.graveyard[p]:
		if card in picked: continue
		var next: Array = picked.duplicate()
		next.append(card)
		options["返底第 %d 张 · %s" % [next.size(),card.card_name]] = _m1_72_pick_grave.bind(s,u,count,next)
	return options

static func _m1_72_damage(s: GameState,u: UnitInstance,target: UnitInstance,count: int) -> Dictionary:
	if not target or target.owner_id == u.owner_id or target not in s.boards[target.owner_id].face_up_units(true): return {}
	if target.immune_to_opponent_battle_spirit_effects() or s.boards[target.owner_id].prevents_special_damage(target): return {}
	return _hit(s,target,count,true,u)

static func _m1_72_search(s: GameState,u: UnitInstance,zone: Enums.ZoneType,slot: int) -> void:
	if not u or not s.can_resolve_effect_for(u.owner_id) or s.used.has(_m1_72_search_key(u)): return
	var p := u.owner_id
	var board := s.boards[p]
	if not board.is_slot_empty(zone,slot): return
	var found: CardData = null
	for card: CardData in s.deck[p]:
		if card.id == "M1-66":
			found = card
			break
	if not found or not board.place_unit(UnitInstance.new(found,p,slot,zone),zone,slot): return
	s.deck[p].erase(found)
	s.used[_m1_72_search_key(u)] = true
	s.deck[p].shuffle()

static func _m1_25_options(s: GameState,u: UnitInstance) -> Dictionary:
	var options := {}
	var foe := 1-u.owner_id
	for target: UnitInstance in s.boards[foe].face_up_units():
		if target.immune_to_opponent_battle_spirit_effects(): continue
		if s.blocks_effect_move(target,u.owner_id) or not target.allows_effect(u.owner_id,u.card_data): continue
		var destination := DEF if target.current_zone == ATK else ATK
		for slot in 3:
			if s.boards[foe].is_slot_empty(destination,slot):
				options["移动对方 %s · %s%d → %s%d" % [target.card_data.card_name,"攻" if target.current_zone == ATK else "防",target.slot_index+1,"攻" if destination == ATK else "防",slot+1]] = _m1_25_move.bind(s,u,target,destination,slot)
	return options

static func _m1_25_move(s: GameState,u: UnitInstance,target: UnitInstance,destination: Enums.ZoneType,slot: int) -> void:
	if not u or not target or not s.can_resolve_effect_for(u.owner_id) or target.owner_id == u.owner_id: return
	if target.immune_to_opponent_battle_spirit_effects(): return
	if s.blocks_effect_move(target,u.owner_id) or not target.allows_effect(u.owner_id,u.card_data) or target not in s.boards[target.owner_id].face_up_units(true): return
	if destination == target.current_zone or not s.boards[target.owner_id].is_slot_empty(destination,slot): return
	var key := _m1_25_key(u)
	if s.used.has(key): return
	s.used[key] = true
	s.move_unit(target,destination,slot)

static func _return_dragon_target(s: GameState,p: int,source: CardData,target: UnitInstance) -> void:
	var current := target.current_target()
	if s.active_player_id != p or current.blocks_effect_move() or not TurnUnits.spirit(s,p,current,source): return
	s.leave_field(current,s.deck[current.owner_id],null,true)

static func entry_options(s: GameState,u: UnitInstance,played: bool = true) -> Dictionary:
	if not u or u.face_down: return {}
	if FantasyEvents.triggers_blocked(s,u): return {}
	if u.card_data.id == "ST3-13":
		var side := u.owner_id
		if side != s.active_player_id: return {}
		var targets := {}
		for owner: int in [1-side,side]:
			for candidate: UnitInstance in s.boards[owner].face_up_units(true):
				if candidate.blocks_effect_move() or not TurnUnits.spirit(s,side,candidate,u.card_data): continue
				var label := "移回卡组顶 · %s%s" % ["我方" if owner == side else "对方",TurnUnits.name_at(candidate)]
				targets[label] = _return_dragon_target.bind(s,side,u.card_data,candidate)
		if not targets.is_empty(): targets["不发动"] = func() -> void: pass
		return targets
	if u.card_data.id in ["M5-29","GT-22"]:
		var choices := {}
		for target: UnitInstance in s.boards[u.owner_id].face_up_units(true):
			if target.card_data.card_type != Enums.CardType.BATTLE_SPIRIT or not target.allows_effect(u.owner_id,u.card_data): continue
			var label := "二次攻击 · %s%d · %s" % ["攻" if target.current_zone == ATK else "防",target.slot_index+1,target.card_data.card_name]
			choices[label] = _more_attacks.bind(s,target,false)
		return choices
	if DoubleDestiny.handles(u.card_data): return DoubleDestiny.entry_options(s,u)
	if u.card_data.id in ["M11-22","M11-23","M12-03"]: return _sea_entry(s,u)
	if FantasyEntry.handles(u.card_data): return FantasyEntry.entry_options(s,u)
	if u.card_data.id == "M9-09": return FantasyActions.entry_options(s,u)
	# 仅在使用进场时由 deploy 登记，放置进场或重新查看选项不会多抽。
	if u.card_data.id in G1G2.DRAW_AT_END: return {}
	if not StoneEntry.entry_line(u.card_data,true).is_empty():
		return StoneEntry.choices(s,u.owner_id,u.card_data,played)
	if u.card_data.id == "M9-64" or "迪亚比露" in u.card_data.card_name: return S12.entry_options(s,u)
	var cid := CardDatabase.canonical_id(u.card_data)
	var p := u.owner_id
	match cid:
		"G2-42":
			var healing := {}
			for side: int in [p,1-p]:
				var who := "己方" if side == p else "对方"
				healing[who+"玩家 · 治疗 3"] = _heal.bind(s,side,null)
				for ally: UnitInstance in s.boards[side].face_up_units():
					if ally.card_data.card_type != Enums.CardType.BATTLE_SPIRIT: continue
					healing["%s%s%d · %s" % [who,"攻" if ally.current_zone==Enums.ZoneType.ATTACK_ZONE else "防",ally.slot_index+1,ally.card_data.card_name]] = _heal.bind(s,side,ally)
			return healing
		"M1-52":
			var options := {}
			for card: CardData in s.deck[p].slice(0,4):
				if "琉璃" in card.subtypes:
					options["展示并加入手牌 · "+card.card_name] = _top_glass.bind(s,p,card)
			if options.is_empty(): s.deck[p].shuffle()
			return options
		"M1-53","M1-54","M1-55":
			return _glass_options(s,p,u.card_data.id)
		"M1-30":
			return _m1_30_entry_options(s,p)
		"M11-01":
			var options := {}
			if s.mana_zone[p].count(Enums.Element.FIRE) < 2: return options
			for target: UnitInstance in s.boards[1-p].get_guard_units(false):
				if target.card_data.card_type not in [Enums.CardType.BATTLE_SPIRIT,Enums.CardType.VEHICLE]: continue
				if not target.allows_effect(p,u.card_data): continue
				options["敌方防守 %d · %s · 火焰 5" % [target.slot_index+1,target.card_data.card_name]] = _hit.bind(s,target,5)
			return options
		"M2-52","G2-117":
			var options := {}
			for spell: CardData in s.graveyard[p]:
				if "神键" in spell.subtypes and spell.card_type in [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL]:
					options["回手并抽一张 · "+spell.card_name+" "+spell.id] = _recover_key.bind(s,p,spell)
			return options
		"M1-05":
			var options := {}
			for c: CardData in s.deck[p]:
				if c.primary_element == Enums.Element.FIRE:
					options["舍弃 · " + c.card_name] = _discard_fire.bind(s,p,c)
			return options
		"M1-08":
			var options := {}
			for servant: CardData in s.graveyard[p]:
				if servant.card_name != "赤炎奴兽" or servant.card_type != Enums.CardType.BATTLE_SPIRIT: continue
				if servant.is_unique_on_field and s.boards[p].has_unit_named(servant.card_name): continue
				for zone: Enums.ZoneType in [ATK,DEF]:
					for slot in 3:
						if s.boards[p].is_slot_empty(zone,slot):
							options["复活 %s · %s区 %d" % [servant.card_name,"攻击" if zone==ATK else "防守",slot+1]] = _revive_burn.bind(s,p,servant,zone,slot)
			return options
		"M1-02":
			var options := {}
			for shown: CardData in s.hand[p]:
				if shown.card_type == Enums.CardType.BATTLE_SPIRIT and "武侠" in shown.subtypes:
					options["展示 %s · 对方所有战魂各受 2 点火焰伤害" % shown.card_name] = _m1_02_burn.bind(s,p,shown)
			return options
		"M1-12":
			var options := {}
			for discarded: CardData in s.hand[p]:
				options["弃置 %s · 然后对一位玩家造成 4 点火焰伤害" % discarded.card_name] = _m1_12_discard.bind(s,p,discarded)
			return options
		"M1-16":
			var options := {}
			for shown: CardData in s.hand[p]:
				if shown.card_type == Enums.CardType.BATTLE_SPIRIT and "武侠" in shown.subtypes:
					options["展示 %s 并抽一张" % shown.card_name] = _m1_16_entry.bind(s,p,shown)
			return options
		"M1-18":
			var options := {}
			for shown: CardData in s.hand[p]:
				if shown.card_type == Enums.CardType.BATTLE_SPIRIT and "武侠" in shown.subtypes:
					options["展示 %s · 选择战魂本回合失去效果和战斗修正" % shown.card_name] = _m1_18_entry.bind(s,p,shown)
			return options
		"M1-19":
			var options := {}
			for shown: CardData in s.hand[p]:
				if shown.card_type == Enums.CardType.BATTLE_SPIRIT and "武侠" in shown.subtypes:
					if not FantasyEvents.protects_player_and_deck(s,1-p,u.card_data):
						options["展示 %s · 对手受 2 点冰霜伤害" % shown.card_name] = _m1_19_entry.bind(s,p,shown,1-p)
					options["展示 %s · 自己受 2 点冰霜伤害" % shown.card_name] = _m1_19_entry.bind(s,p,shown,p)
			return options
		"M1-49":
			var options := {}
			for shown: CardData in s.hand[p]:
				if shown.card_type == Enums.CardType.BATTLE_SPIRIT and "武侠" in shown.subtypes:
					options["展示 %s · 河马剑士本回合 +0/+2" % shown.card_name] = _m1_49_entry.bind(s,u,shown)
			return options
		"M1-63":
			var options := {}
			for shown: CardData in s.hand[p]:
				if shown.card_type == Enums.CardType.BATTLE_SPIRIT and "武侠" in shown.subtypes:
					options["展示 %s · 将一张场上战魂移回手牌" % shown.card_name] = _m1_63_entry.bind(s,p,shown)
			return options
		"M1-64":
			var options := {}
			for recovered: CardData in s.graveyard[p]:
				options["回手 · " + recovered.card_name] = _m1_64_recover.bind(s,p,recovered)
			return options
		"M1-71":
			var options := {}
			for spell: CardData in s.graveyard[p]:
				if spell.card_type in [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL] and "秩序" in spell.subtypes:
					options["秩序魔法回手 · " + spell.card_name] = _m1_71_recover.bind(s,p,spell)
			return options
		"M1-07","M1-14": return damage_options(s,p,3 if cid == "M1-07" else 1,true,false,false)
		"M1-06": return damage_options(s,p,3,false,true,true)
		"M1-11": return damage_options(s,p,5,false,true,true)
		"M1-83":
			var options := {}
			if s.mana_zone[p].size() < s.mana_zone[1-p].size():
				for c: CardData in s.deck[p]:
					if "圣骸" in c.subtypes and c.card_type == Enums.CardType.BATTLE_SPIRIT:
						options["放入法力区 · " + c.card_name] = _stone.bind(s,p,c)
			return options
		"M8-08":
			return _cook_options(s,u)
		"M11-49":
			return _m11_49_entry_options(s,u)
	if G1G2.is_g1g2(u.card_data):
		return G1G2.entry_options(s,u)
	if cid.begins_with("M8-") and cid != "M8-08":
		return EffectRuntime.entry_options(s,u)
	return {}

static func _m1_02_burn(s: GameState,p: int,shown: CardData) -> Dictionary:
	if not s.hand[p].has(shown) or shown.card_type != Enums.CardType.BATTLE_SPIRIT or "武侠" not in shown.subtypes: return {}
	for target: UnitInstance in s.boards[1-p].face_up_units():
		if target.card_data.card_type == Enums.CardType.BATTLE_SPIRIT and not target.immune_to_opponent_battle_spirit_effects(): _hit(s,target,2,false)
	if s.is_game_over: return {}
	var next_effect := _shown_card_rules(s,p,shown)
	return _sequence(Damage.choices(s,0),next_effect)

static func _sequence(first: Dictionary,after: Dictionary) -> Dictionary:
	if first.is_empty(): return after
	var chained := {}
	for label: String in first:
		chained[label] = _continue_after.bind(first[label],after)
	return chained

static func _continue_after(action: Callable,after: Dictionary) -> Dictionary:
	var follow := resolve(action)
	return _sequence(follow,after)

static func _m1_02_reveal_options(s: GameState,p: int) -> Dictionary:
	var options := {}
	for target: UnitInstance in s.boards[p].face_up_units(true):
		if target.card_data.card_type != Enums.CardType.BATTLE_SPIRIT or "武侠" not in target.card_data.subtypes: continue
		options["展示 M1-02 · 授予突袭 · %s" % target.card_data.card_name] = _grant_piercing.bind(s,p,target)
	return options

static func _grant_piercing(s: GameState,p: int,target: UnitInstance) -> void:
	if target and target in s.boards[p].face_up_units(true): target.temporary_piercing = true

static func _cook_options(s: GameState,u: UnitInstance) -> Dictionary:
	var options := {}
	if not u or u.card_data.id != "M8-08": return options
	var p := u.owner_id
	var required := 3 if s.mana_zone[p].size() < s.mana_zone[1-p].size() else 4
	if s.mana_zone[p].size() < required: return options
	var board := s.boards[p]
	for shown: CardData in s.hand[p]:
		if shown.card_type != Enums.CardType.BATTLE_SPIRIT or shown.attack_power > 4 or "昼夜行者" not in shown.subtypes: continue
		if shown.is_unique_on_field and board.has_unit_named(shown.card_name): continue
		if not shown.unique_group.is_empty() and board.has_card_name_containing(shown.unique_group): continue
		for zone: Enums.ZoneType in [DEF, ATK]:
			var zlabel := "防守区" if zone == DEF else "攻击区"
			for slot in 3:
				if board.is_slot_empty(zone,slot):
					options["放置进%s %d · %s，然后抽三张" % [zlabel,slot+1,shown.card_name]] = _cook_place.bind(s,u,shown,zone,slot)
	options["不放置战魂 · 抽三张牌"] = _cook_draw.bind(s,u)
	return options

static func _cook_place(s: GameState,u: UnitInstance,shown: CardData,zone: Enums.ZoneType,slot: int) -> void:
	var p := u.owner_id
	if u not in s.boards[p].face_up_units(true) or not s.hand[p].has(shown): return
	if not s.boards[p].is_slot_empty(zone,slot): return
	if not s.boards[p].place_unit(UnitInstance.new(shown,p,slot,zone),zone,slot): return
	s.hand[p].erase(shown)
	for i in 3:
		if not s.draw_card(p): break

static func _cook_draw(s: GameState,u: UnitInstance) -> void:
	if not u or u not in s.boards[u.owner_id].face_up_units(true): return
	for i in 3:
		if not s.draw_card(u.owner_id): break

static func activation_options(s: GameState,u: UnitInstance) -> Dictionary:
	var options := {}
	if not u or not s.has_priority(u.owner_id): return options
	if u.face_down or u.card_data.id in ["P3-S28","M13-14"]: return Ambush.actions(s,u)
	if u.effects_suppressed_this_turn or FantasyDamage.non_keyword_suppressed(s,u): return options
	options = _printed_activations(s,u)
	options.merge(TurnUnits.granted(s,u))
	return options

static func _printed_activations(s: GameState,u: UnitInstance) -> Dictionary:
	var options := {}
	var p := u.owner_id
	# 白皮书 919.3 / 842：载具挂载与解放战魂
	if u.card_data.card_type == Enums.CardType.VEHICLE and u.card_data.boarding_capacity > 0 and s.active_player_id == p and s.current_phase == Enums.Phase.ACTION:
		var m_key := "mount_%d" % u.get_instance_id()
		var boarding_allowed := u.card_data.id != "SP-95" or (s.mana_zone[p].size() >= 4 and s.mana_zone[p].has(Enums.Element.WATER))
		if boarding_allowed and not s.used.has(m_key) and u.mounted_spirits.size() < u.card_data.boarding_capacity:
			for ally: UnitInstance in s.boards[p].face_up_units(true):
				if ally == u or ally.card_data.card_type != Enums.CardType.BATTLE_SPIRIT: continue
				if not _can_board(u,ally): continue
				options["搭载战魂 · %s (%d/%d)" % [ally.card_data.card_name, u.mounted_spirits.size() + 1, u.card_data.boarding_capacity]] = _mount_spirit.bind(s, u, ally, m_key)
		for idx in u.mounted_spirits.size():
			var rider: CardData = u.mounted_spirits[idx]
			for z: Enums.ZoneType in [ATK, DEF]:
				for sl in 3:
					if s.boards[p].is_slot_empty(z, sl):
						options["解放乘员 · %s → %s区%d" % [rider.card_name, "攻" if z == ATK else "防", sl + 1]] = _unmount_spirit.bind(s, u, idx, z, sl)
						break
	# 白皮书 830.2：灵魂武装（每回合共享 1 次：结界变武装 / 解放）
	if s.active_player_id == p and s.current_phase == Enums.Phase.ACTION and s.effect_chain.items.is_empty() and not s.used.has("soul_arm_%d" % p):
		if u.card_data.has_soul_arm and u.card_data.card_type == Enums.CardType.BATTLE_SPIRIT and u.attached_arms.is_empty():
			for host: UnitInstance in s.boards[p].face_up_units(true):
				if host == u or host.card_data.card_type != Enums.CardType.BATTLE_SPIRIT or host.attached_arms.size() >= 2: continue
				options["灵魂武装结界 → %s (+%d/+%d)" % [host.card_data.card_name, u.card_data.arm_ap_bonus, u.card_data.arm_dp_bonus]] = _equip_soul_arm_field.bind(s, u, host)
		for a_idx in u.attached_arms.size():
			var arm_c: CardData = u.attached_arms[a_idx].get("card")
			if arm_c == null: continue
			for z: Enums.ZoneType in [ATK, DEF]:
				for sl in 3:
					if s.boards[p].is_slot_empty(z, sl):
						options["解放武装 · %s → %s区%d" % [arm_c.card_name, "攻" if z == ATK else "防", sl + 1]] = _liberate_soul_arm.bind(s, u, a_idx, z, sl)
						break
	if u.card_data.id == "GG-02":
		options.merge(GraveRules.erika(s,p,u.card_data,u))
		return options
	if u.card_data.id in TurnUnits.IDS or u.card_data.id in TurnUnits.GRAVE_ENCHANTS:
		options.merge(TurnUnits.options(s,u))
		return options
	if u.card_data.id == "P1-41":
		if int(s.used.get("zhao:%d" % u.get_instance_id(),0)) >= 7: return options
		for c: CardData in s.graveyard[p]:
			if c.card_type == Enums.CardType.BATTLE_SPIRIT and "三国" in c.subtypes:
				options["墓地 · %s回卡组底，赵云多攻击一次" % c.card_name] = _zhao.bind(s,u,c)
		return options
	if u.card_data.id == "M2-54":
		options.merge(Runes.cruel_choices(s,u))
		return options
	if FantasyReader.handles(u.card_data):
		options.merge(FantasyReader.activation_options(s,u))
		return options
	if FantasyActions.handles(u.card_data):
		options.merge(FantasyActions.activation_options(s,u))
		return options
	if FantasyBattle.handles(u.card_data):
		options.merge(FantasyBattle.activation_options(s,u))
		return options
	if FantasyArchive.handles(u.card_data):
		options.merge(FantasyArchive.activation_options(s,u))
		return options
	if FantasyDamage.handles(u.card_data):
		options.merge(FantasyDamage.activation_options(s,u))
		return options
	var cid := CardDatabase.canonical_id(u.card_data)
	if cid.begins_with("S12-"):
		var s12_opts := S12.activation_options(s,u)
		s12_opts.merge(options)
		return s12_opts
	# “我方回合”包含我方抽牌前的自由时机。
	if cid in ["M1-15","M1-24","M1-38","M1-48"] and p != s.active_player_id: return options
	if cid == "M8-07":
		return _m8_day_night_abilities(s,u)
	if cid == "M1-25":
		return {} if s.used.has(_m1_25_key(u)) else _m1_25_options(s,u)
	if cid == "M1-21":
		if not s.used.has(_m1_21_key(u)):
			options["起动 · 将希露德·达克尔移回手牌"] = _m1_21_return.bind(s,u)
		return options
	if cid == "M1-26":
		return _m1_26_options(s,u)
	if cid == "M1-38":
		return {} if s.used.has(_m1_38_key(u)) else _m1_38_options(s,u)
	if cid == "M1-47":
		return _m1_47_options(s,u)
	if cid == "M1-48":
		return {} if s.used.has(u) else _m1_48_options(s,u)
	if cid == "M1-56":
		return _m1_56_options(s,u)
	if u.card_data.id == "M1-72":
		return _m1_72_options(s,u)
	if u.card_data.id in ["M1-45","M1-46"]:
		return {} if s.used.has(u) else _m1_stat_options(s,u)
	if s.used.has(u): return options
	if u.card_data.id == "M8-32":
		options["天机起动 · 抽一张牌"] = activate.bind(s,u)
		return options
	if u.card_data.id == "M1-01":
		return _m1_01_options(s,u)
	if u.card_data.id == "M1-13":
		var targets := damage_options(s,u.owner_id,3,false,true,true)
		if targets.is_empty(): return options
		for spell_owner: int in [u.owner_id,1-u.owner_id]:
			for spell: CardData in s.graveyard[spell_owner]:
				if spell.card_type not in [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL]: continue
				var owner_title := "己方" if spell_owner == u.owner_id else "对方"
				options["移出%s墓地魔法 · %s · 选择战魂" % [owner_title,spell.card_name]] = _m1_13_exile.bind(s,u,spell_owner,spell)
		return options
	if u.card_data.id == "M1-15":
		if _m1_15_targets(s,u.owner_id).is_empty(): return options
		for spell: CardData in s.graveyard[u.owner_id]:
			if spell.card_type not in [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL]: continue
			options["移出己方墓地魔法 · %s · 选择战魂回手" % spell.card_name] = _m1_15_exile.bind(s,u,spell)
		return options
	if u.card_data.id == "M1-17":
		for shown: CardData in s.hand[u.owner_id]:
			if shown.card_type != Enums.CardType.BATTLE_SPIRIT or "武侠" not in shown.subtypes: continue
			options["展示 %s · 对手受到 3 点冰霜伤害" % shown.card_name] = _m1_17_activate.bind(s,u,shown,1-u.owner_id)
			options["展示 %s · 自己受到 3 点冰霜伤害" % shown.card_name] = _m1_17_activate.bind(s,u,shown,u.owner_id)
		return options
	if u.card_data.id in ["M2-66","G2-136"] and Enums.Element.WATER in s.mana_zone[u.owner_id]:
		var foe := s.boards[1-u.owner_id]
		for target: UnitInstance in foe.face_up_units():
			if target.card_data.card_type != Enums.CardType.BATTLE_SPIRIT or target.card_data.total_cost > 5: continue
			if target.immune_to_opponent_battle_spirit_effects(): continue
			var zone := "攻" if target.current_zone == Enums.ZoneType.ATTACK_ZONE else "防"
			options["一同移出 · %s%d · %s" % [zone,target.slot_index+1,target.card_data.card_name]] = _banish_pair.bind(s,u,target)
	if u.card_data.id == "M1-57":
		options["龙蜓 · 移回手牌"] = _use.bind(s,u,s.leave_field.bind(u,s.hand[u.owner_id]))
	if u.card_data.id == "M1-24" and not s.mana_zone[u.owner_id].is_empty():
		for vehicle: CardData in s.graveyard[u.owner_id]:
			if vehicle.card_type == Enums.CardType.VEHICLE and vehicle.defense_power <= 3:
				options["回收载具 · " + vehicle.card_name] = _use.bind(s,u,_recover_vehicle.bind(s,u.owner_id,vehicle))
	if cid == "M1-77":
		for owner: int in [u.owner_id,1-u.owner_id]:
			var board := s.boards[owner]
			for target: UnitInstance in board.face_up_units():
				if target.card_data.card_type != Enums.CardType.BATTLE_SPIRIT: continue
				if owner != u.owner_id and target.immune_to_opponent_battle_spirit_effects(): continue
				var name := "%s%s%d · %s" % ["己方" if owner == u.owner_id else "敌方","攻" if target.current_zone == Enums.ZoneType.ATTACK_ZONE else "防",target.slot_index+1,target.card_data.card_name]
				options[name] = _use.bind(s,u,target.set.bind("temporary_first_strike",true))
	if cid == "M1-79":
		var targets := damage_options(s,u.owner_id,2,true,true,false)
		for label: String in targets:
			options[label] = _use.bind(s,u,targets[label])
	if cid in PILOTS:
		for relic: CardData in s.stones[u.owner_id]:
			if "圣骸" in relic.subtypes and relic.defense_power > 0 and not s.boards[u.owner_id].has_unit_named(relic.card_name):
				options["换装 · " + relic.card_name] = activate.bind(s,u,relic)
	if options.is_empty() and G1G2.is_g1g2(u.card_data):
		return G1G2.activation_options(s,u)
	if options.is_empty() and cid.begins_with("M8-") and cid not in ["M8-07","M8-32"]:
		return EffectRuntime.activation_options(s,u)
	return options

static func _m1_01_options(s: GameState,u: UnitInstance) -> Dictionary:
	var options := {}
	var p := u.owner_id
	var enemies: Array = s.boards[1-p].face_up_units()
	enemies = enemies.filter(func(target: UnitInstance) -> bool: return target.card_data.card_type == Enums.CardType.BATTLE_SPIRIT)
	enemies.sort_custom(func(a: UnitInstance,b: UnitInstance) -> bool: return a.current_ap > b.current_ap)
	for shown: CardData in s.hand[p]:
		if shown.card_type != Enums.CardType.BATTLE_SPIRIT or "武侠" not in shown.subtypes: continue
		for target: UnitInstance in enemies:
			var amount := target.current_ap
			options["展示 %s · 参考对方 %s 当前攻击力 %d · 雄狮盟主获得 +%d/+0" % [shown.card_name,target.card_data.card_name,amount,amount]] = _m1_01_activate.bind(s,u,shown,amount)
	return options

static func _m1_01_activate(s: GameState,u: UnitInstance,shown: CardData,amount: int) -> Dictionary:
	var p := u.owner_id
	if u not in s.boards[p].face_up_units(true) or s.used.has(u) or not s.hand[p].has(shown): return {}
	s.used[u] = true
	u.current_ap += amount
	u.temporary_ap_bonus += amount
	return _shown_card_rules(s,p,shown)

static func _m8_ability_key(u: UnitInstance,number: int) -> String:
	return "M8-07:%d:%d" % [u.get_instance_id(),number]

static func _m8_use_ability(s: GameState,u: UnitInstance,number: int,action: Callable) -> void:
	var key := _m8_ability_key(u,number)
	if s.used.has(key) or u not in s.boards[u.owner_id].face_up_units(true): return
	s.used[key] = true
	action.call()

static func _m8_day_night_abilities(s: GameState,u: UnitInstance) -> Dictionary:
	var options := {}
	if not u or not s.has_priority(u.owner_id) or u not in s.boards[u.owner_id].face_up_units(true): return options
	var p := u.owner_id
	var board := s.boards[p]
	var has_day := false
	var has_night := false
	for magic: CardData in board.magic_slots:
		if not magic: continue
		has_day = has_day or magic.id == "M8-69"
		has_night = has_night or magic.id == "M8-72"
	if has_day and not s.used.has(_m8_ability_key(u,1)):
		options["昼 · 对手玩家受到 5 点火焰伤害"] = _m8_use_ability.bind(s,u,1,s.apply_damage_to_player.bind(1-p,5,false,p))
		options["昼 · 己方玩家受到 5 点火焰伤害"] = _m8_use_ability.bind(s,u,1,s.apply_damage_to_player.bind(p,5,false,p))
	if has_night and not s.used.has(_m8_ability_key(u,2)):
		for owner: int in [1-p,p]:
			var targets: Array = board.face_up_units() if owner == p else s.boards[owner].face_up_units()
			if owner != p:
				targets.sort_custom(func(a: UnitInstance,b: UnitInstance) -> bool: return (a.current_dp <= 2) and (b.current_dp > 2))
			for target: UnitInstance in targets:
				if target.card_data.card_type != Enums.CardType.BATTLE_SPIRIT or (owner != p and target.immune_to_opponent_battle_spirit_effects()) or s.boards[owner].prevents_special_damage(target): continue
				var zone := "攻" if target.current_zone == ATK else "防"
				options["夜 · %s%s%d · %s受到 2 点冰霜伤害并禁攻" % ["敌方" if owner != p else "己方",zone,target.slot_index+1,target.card_data.card_name]] = _m8_use_ability.bind(s,u,2,_freeze_hit.bind(s,target))
	return options

static func _freeze_hit(s: GameState,target: UnitInstance) -> void:
	if not target or target not in s.boards[target.owner_id].face_up_units(true): return
	target.is_frozen = true
	_hit(s,target,2)

static func _use(s: GameState,u: UnitInstance,action: Callable) -> void:
	s.used[u] = true
	action.call()

static func activate(s: GameState, u: UnitInstance, choice: CardData = null) -> String:
	if not u or not s.can_resolve_effect_for(u.owner_id) or s.used.has(u) or u.effects_suppressed_this_turn: return "请选择本回合尚未起动的己方单位"
	var p := u.owner_id
	if not u in s.boards[p].face_up_units(true): return "单位已离场"
	var c := u.card_data
	if c.id == "M8-32":
		s.used[u] = true
		s.draw_card(p)
		return "天机起动 · 抽一张牌"
	if c.id in PILOTS:
		for i in s.stones[p].size():
			var relic: CardData = s.stones[p][i]
			if choice and relic != choice: continue
			if not "圣骸" in relic.subtypes or relic.defense_power <= 0: continue
			if relic.is_unique_on_field and s.boards[p].has_unit_named(relic.card_name): continue
			s.take_stone(p,i)
			s.leave_field(u,s.stones[p])
			var replacement := UnitInstance.new(relic,p,u.slot_index,u.current_zone)
			s.boards[p].place_unit(replacement,u.current_zone,u.slot_index)
			return c.card_name + "进入法力区，换装为" + relic.card_name
		return "请先把可登场的圣骸充入法力区"
	return "此单位暂无可用起动效果"

static func cast(s: GameState, p: int, c: CardData, u: UnitInstance = null, victim: int = -1) -> bool:
	if c.id not in SPELLS or not Spells.legal(s,p,c): return false
	if victim == -1: victim = 1-p
	if victim not in [0,1]: return false
	if not u and c.id != FIRE: return false
	if u and not u in s.boards[u.owner_id].face_up_units(true): return false
	if u and (u.card_data.card_type != Enums.CardType.BATTLE_SPIRIT or (c.id == "M1-118" and u.owner_id == p)): return false
	if u and not u.allows_effect(p,c): return false
	if u and c.id in ["M1-112","M1-113","M1-118"] and s.blocks_effect_move(u,p): return false
	if u and u.owner_id != p and s.boards[u.owner_id].immune_to_opponent_magic_effects(u,c): return false
	s.consume_play_source(p,c)
	s.graveyard[p].append(c)
	if c.is_round_unique:
		s.used["ru_%d_%s" % [p, c.card_name]] = true
	if not u:
		s.apply_damage_to_player(victim,3,false,p)
		return true
	var owner := u.owner_id
	if c.id in [FIRE,"M1-99","M1-105"]:
		if c.id == "M1-105": s.exile_on_leave[u] = true
		_hit(s,u,5 if c.id == "M1-99" else 3)
	elif c.id == "M1-113": s.leave_field(u,s.deck[owner],null,true)
	else: s.leave_field(u,s.hand[owner])
	if c.id == "M1-118": s.apply_damage_to_player(victim,3,false,p)
	return true

static func prepare(s: GameState,p: int,logs: Array[String],level: int = 1) -> void:
	if s.is_game_over or p != s.active_player_id or s.normal_actions_blocked():
		return
	for hidden: UnitInstance in s.boards[p].get_guard_units() + s.boards[p].get_attack_units():
		if Ambush.can_flip(s,hidden):
			Ambush.flip(s,hidden)
			logs.append("翻开埋伏 · " + hidden.card_data.card_name)
			resolve_ai_leave_triggers(s,1-p)
	var danger := 0
	for foe: UnitInstance in s.boards[1-p].get_attack_units(false):
		danger += foe.current_ap
	var cards := s.hand[p].duplicate()
	cards.sort_custom(func(a: CardData,b: CardData) -> bool: return a.total_cost > b.total_cost)
	var chargeable: Array[CardData] = []
	for c: CardData in cards:
		if not ActionValidator.is_m1_11_special_deploy(s,p,c): chargeable.append(c)
	if s.mana_zone[p].size() < 8 and (not chargeable.is_empty() or s.can_use_extra_stone(p)):
		if s.can_use_extra_stone(p):
			var available := s.get_extra_mana_stones(p)
			var choice: CardData = available[0]
			var best_score := -1
			for stone: CardData in available:
				var score := 0
				for held: CardData in chargeable:
					score += maxi(0,int(held.element_cost.get(stone.primary_element,0))-s.mana_zone[p].count(stone.primary_element))
				if score > best_score:
					best_score = score
					choice = stone
			if s.place_extra_mana_stone(p,choice):
				logs.append("额外卡组放置 · " + choice.card_name)
		elif s.allow_free_mana:
			# 双通道自由法力规则：AI 优先直接挑选最缺属性法力，保留手牌资源
			var weights := {}
			for c: CardData in chargeable:
				for elem_key in c.element_cost:
					weights[elem_key] = int(weights.get(elem_key, 0)) + int(c.element_cost[elem_key])
			var best_el: Enums.Element = chargeable[0].primary_element
			var best_w := -1
			for ek in weights:
				var need := int(weights[ek]) - s.mana_zone[p].count(ek)
				if need > best_w:
					best_w = need
					best_el = ek as Enums.Element
			if s.place_mana(p, best_el):
				var el_names := ["火","水","风","地","光","暗","无"]
				logs.append("自由法力 +1 · 【%s】（保留手牌）" % el_names[clampi(int(best_el), 0, 6)])
		else:
			for c: CardData in chargeable:
				if s.mana_zone[p].count(c.primary_element) < 2:
					s.place_card_as_mana(p,c)
					break
			if not s.has_placed_mana_this_turn and (chargeable.size() > 1 or chargeable[0].total_cost > s.mana_zone[p].size()):
				s.place_card_as_mana(p,chargeable[0])
	resolve_ai_leave_triggers(s,1-p)
	for card:CardData in cards:
		if card.id != "S12-C01" or card not in s.hand[p]: continue
		var transform := zone_activation_options(s,p,card,"hand")
		if transform.is_empty(): continue
		var selected := str(transform.keys()[0])
		for label:String in transform:
			if "攻击区" in label:
				selected = label
				break
		resolve(transform[selected])
		logs.append("变幻 · "+card.card_name+" · "+selected)
		resolve_ai_leave_triggers(s,1-p)
	for c: CardData in cards:
		if not s.hand[p].has(c) or s.is_game_over: continue
		if c.id in Spells.MENU or StoneEntry.is_device(c):
			var choices := Spells.choices(s,p,c)
			if choices.is_empty(): continue
			var key: String = choices.keys()[0]
			if key.begins_with("己方"): continue
			logs.append("施放 " + c.card_name + " · " + key)
			while not choices.is_empty(): choices = resolve(choices.values()[0])
			continue
		if c.id in SPELLS:
			var targets := s.boards[1-p].face_up_units()
			if level == 2:
				targets = targets.filter(func(t:UnitInstance) -> bool: return t.card_data.card_type == Enums.CardType.BATTLE_SPIRIT)
				targets.sort_custom(func(a:UnitInstance,b:UnitInstance) -> bool:
					var damage := 5 if c.id == "M1-99" else 3
					if c.id in [FIRE,"M1-99","M1-105"] and (a.current_dp<=damage) != (b.current_dp<=damage):
						return a.current_dp<=damage
					return a.current_ap>b.current_ap
				)
				if c.id == FIRE and s.player_hp[1-p] <= 3:
					targets.clear()
			if cast(s,p,c,null if targets.is_empty() else targets[0]): logs.append("施放 " + c.card_name)
			continue
		if c.has_ambush and not ActionValidator.check_mana_threshold(c,s.mana_zone[p]):
			for index in 6:
				var area := DEF if index < 3 else ATK
				if deploy(s,p,c,area,index%3,false,logs,true):
					logs.append("埋伏盖放 → %s区%d" % ["防守" if area == DEF else "攻击",index%3+1])
					break
			continue
		for i in 6:
			var guard := level == 2 and not s.boards[p].has_guard_units() and danger >= s.player_hp[p] and c.attack_power < s.player_hp[1-p]
			var z := Enums.ZoneType.ATTACK_ZONE if (i < 3) != guard else Enums.ZoneType.DEFENSE_ZONE
			var entry_logs: Array[String] = []
			if deploy(s,p,c,z,i%3,false,entry_logs):
				var ztag := "攻击区" if z == Enums.ZoneType.ATTACK_ZONE else "防守区"
				var ftag := "（闪现 · 不占每回合1战魂限制）" if c.has_flash else ""
				logs.append("部署 %s → %s%d%s" % [c.card_name, ztag, (i%3)+1, ftag])
				for el: String in entry_logs:
					logs.append(el)
				break
	for u: UnitInstance in s.boards[p].face_up_units(true):
		if s.is_game_over: break
		if u and u.card_data.id.begins_with("S12-"):
			_prepare_s12_unit(s,u,logs,level)
		elif u and u.card_data.id == "M1-01":
			var boosts := activation_options(s,u)
			if not boosts.is_empty():
				var label: String = boosts.keys()[0]
				var follow := resolve(boosts[label])
				while not follow.is_empty(): follow = resolve(follow.values()[0])
				logs.append("起动 雄狮盟主 · " + label)
		elif u and u.card_data.id == "M1-17":
			var abilities := activation_options(s,u)
			for label: String in abilities:
				if label.contains("对手受到"):
					var follow := resolve(abilities[label])
					while not follow.is_empty(): follow = resolve(follow.values()[0])
					logs.append("起动 海龟老仙 · " + label)
					break
		elif u and u.card_data.id == "M1-25" and level > 0:
			var moves := activation_options(s,u)
			if not moves.is_empty():
				var label: String = moves.keys()[0]
				resolve(moves[label])
				logs.append("起动 战争海怪—克拉肯 · " + label)
		elif u and u.card_data.id == "M1-26" and level > 0:
			var sacrifices := activation_options(s,u)
			var source_zone := "攻" if u.current_zone == ATK else "防"
			var avoid_self := "破坏己方%s%d · %s" % [source_zone,u.slot_index+1,u.card_data.card_name]
			for label: String in sacrifices:
				if label.contains("然后对敌方") and not label.begins_with(avoid_self):
					resolve(sacrifices[label])
					logs.append("起动 黑旗舰长—贝鲁夫 · " + label)
					break
		elif u and u.card_data.id == "M1-38" and level > 0:
			var options := activation_options(s,u)
			if not options.is_empty():
				var label: String = options.keys()[0]
				resolve(options[label])
				logs.append("起动 巨颚 · " + label)
		elif u and u.card_data.id == "M1-47" and level > 0 and s.hand[p].size() < 3:
			var options := activation_options(s,u)
			if not options.is_empty():
				var label: String = options.keys()[0]
				resolve(options[label])
				logs.append("起动 藤蔓主母 · " + label)
		elif u and u.card_data.id == "M1-48" and level > 0:
			var options := activation_options(s,u)
			if not options.is_empty():
				var label: String = options.keys()[0]
				var follow := resolve(options[label])
				while not follow.is_empty(): follow = resolve(follow.values()[0])
				logs.append("起动 耗鼠战鬼 · " + label)
		elif u and u.card_data.id == "M1-56" and level > 0:
			var options := activation_options(s,u)
			while not options.is_empty():
				var label := str(options.keys()[0])
				for candidate: String in options:
					if not candidate.contains(u.card_data.card_name):
						label = candidate
						break
				resolve(options[label])
				logs.append("起动 " + u.card_data.card_name + " · " + label)
				options = activation_options(s,u)
		elif u and u.card_data.id == "M1-72" and level > 0:
			for attempt in 2:
				var options := activation_options(s,u)
				if options.is_empty(): break
				var selected := str(options.keys()[0])
				for label: String in options:
					if label.contains("检索灵光戒卫"):
						selected = label
						break
					if label.contains("返底"):
						selected = label
				var follow := resolve(options[selected])
				while not follow.is_empty(): follow = resolve(follow.values()[0])
				logs.append("起动 天堂信标—雷米尔 · " + selected)
		elif u and u.card_data.id in ["M1-45","M1-46"] and level > 0:
			var options := activation_options(s,u)
			for label: String in options:
				var parts := label.split(" · ")
				if parts.size() < 2: continue
				var marker := str(parts[1])
				var target_zone := DEF if marker.begins_with("防") else ATK
				var slot := int(marker.substr(1,1))-1
				var target: UnitInstance = s.boards[p].defense_slots[slot] if target_zone == DEF else s.boards[p].attack_slots[slot]
				if target == null or (u.card_data.id == "M1-45" and target.current_dp <= 2): continue
				resolve(options[label])
				logs.append("起动 " + u.card_data.card_name + " · " + label)
				break
		elif u and u.card_data.id in ["M1-13","M1-15"] and level > 0:
			var enemy_targets := damage_options(s,p,3,false,true,false) if u.card_data.id == "M1-13" else _m1_15_targets(s,p)
			var can_choose_enemy := false
			for target_label: String in enemy_targets:
				if target_label.contains("敌方"):
					can_choose_enemy = true
					break
			var abilities := activation_options(s,u)
			if can_choose_enemy and not abilities.is_empty():
				var next_choices := resolve(abilities.values()[0])
				for target_label: String in next_choices:
					if target_label.contains("敌方"):
						resolve(next_choices[target_label])
						logs.append("起动 " + u.card_data.card_name + " · " + target_label)
						break
		elif u and level > 0 and u.card_data.id in ["M2-66","G2-136"]:
			var removals := activation_options(s,u)
			if not removals.is_empty() and s.boards[1-p].has_guard_units():
				resolve(removals.values()[0])
				logs.append("起动 "+u.card_data.card_name+" · "+str(removals.keys()[0]))
		if u and u.card_data.id == "M8-07":
			var abilities := activation_options(s,u)
			for label: String in abilities.keys():
				if label.begins_with("昼 · 对手"):
					resolve(abilities[label])
					logs.append("起动 冰塞·器诛 · " + label)
					break
			abilities = activation_options(s,u)
			for label: String in abilities.keys():
				if label.begins_with("夜 · 敌方"):
					resolve(abilities[label])
					logs.append("起动 冰塞·器诛 · " + label)
					break
		elif u and (u.card_data.id in PILOTS or u.card_data.id == "M8-32"): logs.append(activate(s,u))

static func _prepare_s12_unit(s:GameState,u:UnitInstance,logs:Array[String],level:int) -> void:
	var attempts := 2 if u.card_data.id == "S12-C01" else 1
	for attempt in attempts:
		if u not in s.boards[u.owner_id].face_up_units(true): return
		var choices := activation_options(s,u)
		if choices.is_empty(): return
		var selected := str(choices.keys()[0])
		for label:String in choices:
			if label.begins_with("获得被移出效果"):
				selected = label
				break
			if "对方" in label or "敌方" in label or label.contains("检视顶"):
				selected = label
				break
		var follow := resolve(choices[selected])
		logs.append("起动 "+u.card_data.card_name+" · "+selected)
		for step in 20:
			if follow.is_empty(): break
			var follow_label := str(follow.keys()[0])
			for label:String in follow:
				if "对方" in label or "敌方" in label or label.contains("展示并加入手牌"):
					follow_label = label
					break
			follow = resolve(follow[follow_label])
			logs.append("  · "+EffectChain.public_label(follow_label))
		resolve_ai_leave_triggers(s,1-u.owner_id)
		if s.is_game_over: return

static func stone_options(s: GameState, p: int, i: int) -> Dictionary:
	return Stones.actions(s,p,i)

static func _recover_key(s: GameState,p: int,spell: CardData) -> Dictionary:
	if spell not in s.graveyard[p]: return {}
	s.graveyard[p].erase(spell)
	s.hand[p].append(spell)
	s.draw_card(p)
	return {}

static func _top_glass(s: GameState,p: int,card: CardData) -> void:
	if card in s.deck[p].slice(0,4):
		s.deck[p].erase(card)
		s.hand[p].append(card)
	s.deck[p].shuffle()

static func _glass_options(s: GameState,p: int,id: String) -> Dictionary:
	var foe := 1-p
	var board := s.boards[foe]
	var options := {}
	if id == "M1-53":
		for i in board.magic_slots.size():
			var spell: CardData = board.magic_effect_target(i)
			if spell:
				options["回手 · 魔法 %d · %s" % [i+1,spell.card_name]] = _return_magic.bind(s,foe,i)
		return options
	for target: UnitInstance in board.face_up_units(true):
		if target.card_data.card_type != Enums.CardType.BATTLE_SPIRIT or target.immune_to_opponent_battle_spirit_effects(): continue
		var front := target.current_zone == Enums.ZoneType.ATTACK_ZONE
		var label := "%s%d · %s" % ["攻" if front else "防",target.slot_index+1,target.card_data.card_name]
		if id == "M1-55":
			options["回手 · "+label] = s.leave_field.bind(target,s.hand[foe])
		else:
			var zone := Enums.ZoneType.DEFENSE_ZONE if front else Enums.ZoneType.ATTACK_ZONE
			for i in 3:
				if board.is_slot_empty(zone,i):
					options[label+" → "+("防" if front else "攻")+str(i+1)] = _move_glass.bind(s,foe,target,zone,i)
	return options

static func _move_glass(s: GameState,owner: int,u: UnitInstance,zone: Enums.ZoneType,i: int) -> void:
	var board := s.boards[owner]
	if s.blocks_effect_move(u,1-owner): return
	if not board.is_slot_empty(zone,i) or u not in board.face_up_units(): return
	s.move_unit(u,zone,i)

static func _return_magic(s: GameState,owner: int,i: int) -> void:
	var board := s.boards[owner]
	var host: UnitInstance = board.shield_targets.get(i)
	if not board.magic_effect_target(i): return
	var spell := board.remove_magic(i)
	if spell: s.hand[owner].append(spell)
	if host and host.is_destroyed(): s.leave_field(host,s.graveyard[owner],null,false,true)

static func _heal(s: GameState,p: int,u: UnitInstance) -> void:
	if u:
		u.current_dp = mini(u.max_dp,u.current_dp+3)
	else:
		s.player_hp[p] = mini(30,s.player_hp[p]+3)

static func _banish_pair(s: GameState,u: UnitInstance,target: UnitInstance) -> void:
	if s.used.has(u) or not s.can_resolve_effect_for(u.owner_id) or Enums.Element.WATER not in s.mana_zone[u.owner_id]: return
	if target not in s.boards[target.owner_id].face_up_units(true): return
	if s.leave_field(u,s.removed[u.owner_id]):
		s.used[u] = true
		s.leave_field(target,s.removed[target.owner_id])

# --- 白皮书 919 / 842：载具与搭载 ---
static func _can_board(vehicle: UnitInstance,ally: UnitInstance) -> bool:
	var required_trait := vehicle.card_data.boarding_trait
	if vehicle.card_data.id == "MR-18": required_trait = "神"
	if vehicle.card_data.id == "FH-22": required_trait = "海盗"
	return ally.card_data.card_type == Enums.CardType.BATTLE_SPIRIT and (required_trait.is_empty() or required_trait in ally.card_data.subtypes)

static func _mount_spirit(s: GameState, vehicle: UnitInstance, ally: UnitInstance, m_key: String) -> void:
	var p := vehicle.owner_id
	if vehicle not in s.boards[p].face_up_units(true): return
	if ally not in s.boards[p].face_up_units(true) or not _can_board(vehicle,ally): return
	if vehicle.mounted_spirits.size() >= vehicle.card_data.boarding_capacity or s.used.has(m_key): return
	s.boards[p].remove_unit(ally.current_zone, ally.slot_index)
	vehicle.mounted_spirits.append(ally.card_data)
	s.used[m_key] = true

static func _unmount_spirit(s: GameState, vehicle: UnitInstance, idx: int, zone: Enums.ZoneType, slot: int) -> void:
	var p := vehicle.owner_id
	if idx < 0 or idx >= vehicle.mounted_spirits.size() or not s.boards[p].is_slot_empty(zone, slot): return
	var rider: CardData = vehicle.mounted_spirits[idx]
	var passenger := UnitInstance.new(rider,p,slot,zone)
	if s.boards[p].place_unit(passenger,zone,slot):
		var bonus := int(vehicle.rider_bonuses.get(idx,0))
		if bonus > 0: _m1_apply_temp_stats(s,passenger,bonus,bonus)
		vehicle.rider_bonuses.erase(idx)
		for i in range(idx+1,vehicle.mounted_spirits.size()):
			if vehicle.rider_bonuses.has(i):
				vehicle.rider_bonuses[i-1] = vehicle.rider_bonuses[i]
				vehicle.rider_bonuses.erase(i)
		vehicle.mounted_spirits.remove_at(idx)

# --- 白皮书 830：灵魂武装（结界 / 解放 / 手牌专用直装） ---
static func attach_arm(host: UnitInstance, c: CardData) -> void:
	var ap_b := c.arm_ap_bonus if host.can_receive_stat_modifiers() else 0
	var dp_b := c.arm_dp_bonus if host.can_receive_stat_modifiers() else 0
	host.current_ap += ap_b
	host.current_dp += dp_b
	host.max_dp += dp_b
	host.attached_arms.append({"card": c, "ap": ap_b, "dp": dp_b})

static func _equip_soul_arm_field(s: GameState, arm_unit: UnitInstance, host: UnitInstance) -> void:
	var p := arm_unit.owner_id
	if s.used.has("soul_arm_%d" % p) or host.attached_arms.size() >= 2: return
	if arm_unit not in s.boards[p].face_up_units(true): return
	if host not in s.boards[p].face_up_units(true): return
	var c := arm_unit.card_data
	s.clear_attached_enchantments(arm_unit)
	s.boards[p].remove_unit(arm_unit.current_zone, arm_unit.slot_index)
	attach_arm(host,c)
	s.used["soul_arm_%d" % p] = true

static func _liberate_soul_arm(s: GameState, host: UnitInstance, a_idx: int, zone: Enums.ZoneType, slot: int) -> void:
	var p := host.owner_id
	if s.used.has("soul_arm_%d" % p) or a_idx < 0 or a_idx >= host.attached_arms.size(): return
	if not s.boards[p].is_slot_empty(zone, slot): return
	var info: Dictionary = host.attached_arms[a_idx]
	var arm_c: CardData = info.get("card")
	if arm_c and s.boards[p].place_unit(UnitInstance.new(arm_c, p, slot, zone), zone, slot):
		host.current_ap -= int(info.get("ap", 0))
		host.current_dp -= int(info.get("dp", 0))
		host.max_dp -= int(info.get("dp", 0))
		host.attached_arms.remove_at(a_idx)
		s.used["soul_arm_%d" % p] = true

static func _soul_arm_hand_options(s: GameState, p: int, c: CardData) -> Dictionary:
	var opts := {}
	if s.active_player_id != p or s.current_phase != Enums.Phase.ACTION: return opts
	if s.used.has("soul_arm_%d" % p) or not s.hand[p].has(c) or not s.effect_chain.items.is_empty(): return opts
	if not s.boards[p].allows_unit(c): return opts
	if not ActionValidator.check_mana_threshold(c, s.mana_zone[p]): return opts
	for host: UnitInstance in s.boards[p].face_up_units(true):
		if not Arms.can_equip(s,p,host,c) or not Arms.dedicated(host,c): continue
		opts["专用武装结界 → %s (+%d/+%d)" % [host.card_data.card_name, c.arm_ap_bonus, c.arm_dp_bonus]] = _equip_soul_arm_hand.bind(s, p, c, host)
	return opts

static func _equip_soul_arm_hand(s: GameState, p: int, c: CardData, host: UnitInstance) -> void:
	if s.used.has("soul_arm_%d" % p) or not s.hand[p].has(c) or host.attached_arms.size() >= 2: return
	if not Arms.can_equip(s,p,host,c) or not Arms.dedicated(host,c): return
	if not ActionValidator.check_mana_threshold(c, s.mana_zone[p]): return
	s.hand[p].erase(c)
	attach_arm(host,c)
	s.used["soul_arm_%d" % p] = true

# --- 白皮书 840：命运之海（M11-80 / M11-49 / M11-81） ---
static func activate_destiny_sea(s: GameState, p: int) -> bool:
	var fountain: CardData = null
	for c: CardData in s.extra_deck[p]:
		if c and c.id == "M11-80":
			fountain = c
			break
	if fountain == null or s.destiny_sea_active[p]: return false
	# 规则效果在额外卡组生效，生命之泉本身不占据魔法位。
	var b := s.boards[p]
	if b.formation_slot or b.magic_count() > 0: return false
	b.sea_replaces_magic = true
	s.destiny_sea_active[p] = true
	return true

static func _sea_entry(s: GameState,u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	if u not in s.boards[p].face_up_units(): return {}
	if u.card_data.id == "M12-03":
		if s.mana_zone[p].count(Enums.Element.WATER) < 2: return {}
		var choices := FantasyEntry._magic_choices(s,p,false,true)
		if not choices.is_empty(): choices["不发动"] = func() -> void: pass
		return choices
	if s.mana_zone[p].count(Enums.Element.WIND) < 2: return {}
	if u.card_data.id == "M11-22":
		var count := s.destiny_sea[p].size()
		for other: UnitInstance in s.boards[p].face_up_units():
			if other.card_data.card_type == Enums.CardType.BATTLE_SPIRIT: count += 1
		return {"放置%d个+2/+2指示物" % count:_sky_tokens.bind(u,count)}
	var choices := {"抽1张":s.draw_card.bind(p),"不发动":func() -> void: pass}
	if s.used.has("sea_entry:%d" % u.get_instance_id()):
		for n in range(1,mini(2,s.hand[1-p].size())+1):
			choices["抽1张并随机将对方%d张手牌放回卡组底" % n] = _pegasus.bind(s,p,n)
	return choices

static func _sky_tokens(u: UnitInstance,n: int) -> void:
	if not u.can_receive_stat_modifiers(): return
	u.current_ap += n*2
	u.max_dp += n*2
	u.current_dp += n*2

static func _pegasus(s: GameState,p: int,n: int) -> void:
	if not s.draw_card(p): return
	for i in mini(n,s.hand[1-p].size()):
		s.deck[1-p].append(s.hand[1-p].pop_at(randi_range(0,s.hand[1-p].size()-1)))

static func _m11_49_entry_options(s: GameState,u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	if not s.destiny_sea_active[p]: return {}
	var names := {}
	for c: CardData in s.deck[p]:
		if "二重命运" in c.subtypes: names[c.card_name] = true
	if names.size() < 3: return {}
	return {"检视卡组 · 盖放3张不同名二重命运":_sea_pick.bind(s,p,[]),"不发动":func() -> void: pass}

static func _sea_pick(s: GameState,p: int,picked: Array) -> Dictionary:
	if not s.destiny_sea_active[p]: return {}
	var options := {}
	var names := {}
	for c: CardData in picked:
		if c not in s.deck[p]: return {}
		names[c.card_name] = true
	if picked.size() == 3:
		for c: CardData in picked:
			s.deck[p].erase(c)
			s.destiny_sea[p].append(c)
		s.deck[p].shuffle()
		return {}
	for c: CardData in s.deck[p]:
		if "二重命运" in c.subtypes and not names.has(c.card_name):
			options["第%d张 · %s" % [picked.size()+1,c.card_name]] = _sea_pick.bind(s,p,picked+[c])
	return options

static func _m11_81_choices(s: GameState,p: int,c: CardData) -> Dictionary:
	if not s.destiny_sea_active[p] or not Spells.legal(s,p,c): return {}
	var options := {}
	var earlier: Array[CardData] = []
	for h: CardData in s.hand[p]:
		if h == c or "二重命运" not in h.subtypes: continue
		options["盖放%s · 抽2张" % h.card_name] = _m11_81_exec.bind(s,p,c,[h])
		for first: CardData in earlier:
			options["盖放%s、%s · 抽4张" % [first.card_name,h.card_name]] = _m11_81_exec.bind(s,p,c,[first,h])
		earlier.append(h)
	return options

static func _m11_81_exec(s: GameState,p: int,c: CardData,cards: Array) -> Dictionary:
	if not s.has_play_source(p,c) or not s.destiny_sea_active[p]: return {}
	s.consume_play_source(p,c)
	s.graveyard[p].append(c)
	var placed := 0
	for target: CardData in cards:
		if target not in s.hand[p]: continue
		s.hand[p].erase(target)
		s.destiny_sea[p].append(target)
		placed += 1
	for i in placed*2:
		if not s.draw_card(p): break
	return {}

static func _zhao(s: GameState,u: UnitInstance,c: CardData) -> void:
	var p := u.owner_id
	var key := "zhao:%d" % u.get_instance_id()
	if u not in s.boards[p].face_up_units() or c not in s.graveyard[p] or int(s.used.get(key,0)) >= 7: return
	s.used[key] = int(s.used.get(key,0)) + 1
	s.graveyard[p].erase(c)
	if c.is_extra_deck:
		s.removed[p].append(c)
		s.queue_banish_trigger(p,c,"graveyard")
	else: s.deck[p].append(c)
	_more_attacks(s,u,true)

static func _more_attacks(s: GameState,u: UnitInstance,additional: bool) -> void:
	if u not in s.boards[u.owner_id].face_up_units(): return
	var n := u.get_max_attacks_per_turn()
	u.temporary_max_attacks_per_turn = n+1 if additional else maxi(n,2)
	u.has_attacked_this_turn = u.attacks_performed_this_turn >= u.get_max_attacks_per_turn()

static func _cao_choices(s: GameState,p: int,c: CardData) -> Dictionary:
	var out := {}
	if not s.has_priority(p) or c not in s.hand[p] or s.mana_zone[p].count(Enums.Element.DARK) < 2: return out
	for shown: CardData in s.hand[p]:
		if shown == c or shown.variable_cost or shown.total_cost < 7 or "三国" not in shown.subtypes: continue
		for victim: int in [1-p,p]:
			if s.player_immune_to(victim,p): continue
			var title := "舍弃曹性 · 展示%s · %s受到3点物理伤害" % [shown.card_name,"对方" if victim != p else "自己"]
			out[title] = _cao.bind(s,p,c,shown,victim)
	return out

static func _cao(s: GameState,p: int,c: CardData,shown: CardData,victim: int) -> void:
	if shown not in s.hand[p] or not s.has_priority(p) or s.mana_zone[p].count(Enums.Element.DARK) < 2: return
	if not s.discard_card(p,c): return
	var hp := s.player_hp[victim]
	s.apply_damage_to_player(victim,3,false,p)
	if s.player_hp[victim] < hp:
		s.used["silence%d" % victim] = true
		s.used["cao:%d" % victim] = true
