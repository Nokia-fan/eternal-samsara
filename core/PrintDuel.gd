class_name PrintDuel
extends RefCounted

const DamageWindow := preload("res://core/PrintDamageWindow.gd")
const Formation := preload("res://core/PrintFormation.gd")
const GraveRules := preload("res://core/PrintGraveRules.gd")
const Arms := preload("res://core/PrintArms.gd")
const TurnUnits := preload("res://core/PrintTurnUnits.gd")
const Stones = preload("res://core/PrintStones.gd")
const Exchange := preload("res://core/ThreeKingdomsExchange.gd")
const StoneEntry = preload("res://core/PrintStoneEntry.gd")
const Ambush = preload("res://core/PrintAmbush.gd")
const Runes := preload("res://core/PrintRunes.gd")
const Angels := preload("res://core/PrintAngels.gd")
const ExtraRules := preload("res://core/PrintExtraRules.gd")
const GalaxyExtra := preload("res://core/GalaxyExtra.gd")
const SanctuaryExtra := preload("res://core/SanctuaryExtra.gd")
const ExtraMagic := preload("res://core/ExtraMagic.gd")
const ExtraSpirits := preload("res://core/ExtraSpirits.gd")
const Spells = preload("res://core/PrintSpells.gd")
const S12 = preload("res://core/PrintS12.gd")
const G1G2 = preload("res://core/PrintG1G2.gd")
const EffectRuntime = preload("res://core/CardEffectRuntime.gd")
const SoulArms := preload("res://core/SoulArms.gd")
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
const Formations := preload("res://core/Formations.gd")
const Activation13 := preload("res://core/Activation13.gd")
const EarlyActions := preload("res://core/EarlyActions.gd")
const EarlyMagic := preload("res://core/EarlyMagic.gd")
const M23Entry := preload("res://core/M23Entry.gd")
const M23Hand := preload("res://core/M23Hand.gd")
const M23Units := preload("res://core/M23Units.gd")
const EarlyEntry := preload("res://core/EarlyEntry.gd")
const EarlySpells := preload("res://core/EarlySpells.gd")
const M23Spells := preload("res://core/M23Spells.gd")
const Groups := preload("res://core/VehicleGroups.gd")
const M1Units := preload("res://core/M1Units.gd")
const FIRE := "M1-98"
const M1Spells := preload("res://core/M1Spells.gd")
const SPELLS := [FIRE,"M1-99","M1-105","M1-112","M1-113","G2-192","M1-118"]
const PILOTS := ["M1-80","M1-81","M1-82","M1-149","G2-100","G2-101"]

static func start(s: GameState, ids: Array, rival_deck: Dictionary = {}) -> String:
	s.print_mode = true
	var rival := "M1 · 赤炎" if str(ids[0]).begins_with("M8") else "M8 · 星武装机"
	if rival_deck.is_empty():
		rival_deck = DeckManager.get_preset_decks()[rival]
	else:
		rival = rival_deck.name
	for id: String in rival_deck.extra:
		s.extra_deck[1].append(CardDatabase.get_card(id))
	for p in 2:
		activate_destiny_sea(s,p)
		for id: String in (ids if p == 0 else rival_deck.main):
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
	match c.id:
		"SP-162": return "三国 DIY · 变幻、替换、进场结界与检索"
		"SP-163": return "三国 DIY · 变幻、复制、代破与战伤反击"
		"SP-164": return "三国 DIY · 结界，或无3以手牌规则结界"
		"SP-165": return "三国 DIY · 进场破坏与组群强化"
		"SP-166": return "三国 DIY · 圣域、进场检索、换牌与减费"
	if c.id == Exchange.SUN: return "三国战魂进场 · 水1替换法力石，抽1张 · 灵石同视为风"
	if c.id == Exchange.ZUO: return "光2无2 · 与手牌三国战魂替换，埋伏可盖放 · 本回合不能再进场"
	var cid := CardDatabase.canonical_id(c)
	if EarlyEntry.R.HELP.has(c.id): return EarlyEntry.R.HELP[c.id]
	if c.id in EarlySpells.Auras.ENCHANTS: return "点击施放魔法 · 选择宿主结界"
	if c.id in EarlySpells.PLACED: return "点击施放魔法 · 选择魔法区"
	if EarlySpells.handles(c): return "点击施放魔法查看可用选项"
	if Formations.handles(c) or c.id in Formation.IDS: return "额外卡组 · 满足条件后使用阵型"
	if M23Spells.handles(c): return "点击施放魔法选择目标"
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
	if c.id == SoulArms.VERDANDI: return "命运之海有牌时规则放置 · 可改写载具搭载、灵魂武装结界或解放 · 回合结束可回手"
	if c.id == "M11-49": return "进场可检视并盖放3张不同名的二重命运"
	if c.id == "M11-81": return "展示并盖放1至2张二重命运，每张抽2"
	if FantasyArchive.handles(c): return FantasyArchive.support(c)
	if FantasyDamage.handles(c): return FantasyDamage.support(c)
	if c.id in G1G2.COUNTER_SPELLS: return "瞬间 · 指定连锁中尚未结算的一张魔法"
	if c.id in G1G2.RAINBOW: return "持续 · 保护我方使用中的魔法"
	if StoneEntry.is_device(c): return "持续魔法 · 使用进场可检视卡组顶"
	if M1Units.LABELS.has(cid): return M1Units.LABELS[cid]
	if M1Spells.handles(c) or cid in Spells.MENU or G1G2.has_spell_menu(c): return "点击施放魔法选择目标"
	if cid in SPELLS: return "点选战魂" + ("或玩家" if cid == FIRE else "")
	if Spells.ordinary_continuous(c): return "施放魔法 · 选择魔法区，结算后留场"
	if SanctuaryExtra.handles(c) or c.id in ExtraMagic.IDS: return "从额外卡组选择此卡，按卡文条件发动规则效果"
	if ExtraSpirits.handles(c): return "额外卡组 · 满足卡文条件后选择战位"
	if c.is_extra_deck: return "仅额外构筑"
	if c.card_type > 1 or c.defense_power <= 0: return "仅构筑与充能"
	var parts := PackedStringArray(["基础战斗"])
	if not c.reprint_of.is_empty(): parts.append("复刻自 " + c.reprint_of)
	if G1G2.is_g1g2(c):
		for tag: String in G1G2.support_tags(c):
			if tag not in parts: parts.append(tag)
	if cid in ["M1-34","M1-35","M1-36","M1-37"]: parts.append("离场触发")
	if cid == "M1-38": parts.append("起动 · 沙怒卡牌移至战区并补充法力" if c.id == "G2-83" else "起动 · 沙怒战魂移至战区并补充法力")
	if cid == "M1-47": parts.append("起动 · 最多三次将木灵法力石回手")
	if c.id == "M1-48": parts.append("起动 · 展示武侠战魂后本回合最多攻击三次")
	if cid == "M1-44": parts.append("木灵魔法从场上送墓 · 可转入法力区")
	if cid == "M1-45": parts.append("防止特殊伤害 · 起动 +2/-2")
	if cid == "M1-46": parts.append("瞬间 · 防守 · 起动 -2/+2")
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
	if cid in ["M1-67","M1-68","M1-69"]: parts.append("防止伤害触发")
	if cid in ["M1-70","M1-73"]: parts.append("我方战魂追加护盾")
	if cid == "M1-71": parts.append("进场回收秩序魔法 · 伤害不能被防止")
	if cid == "M1-72": parts.append("两项起动 · 墓地神圣伤害 / 检索灵光戒卫")
	if cid == "M1-74": parts.append("战魂防止伤害时抽二 · 我方战魂免疫对方魔法效果")
	if cid == "M1-58": parts.append("参考己方风战魂的防御力修正，调整自身攻防")
	if cid in ["M1-59","M1-60","M1-61","M1-62"]: parts.append("战区移动触发")
	if cid in ["M1-63","M1-64"]: parts.append("进场触发")
	if c.id in ["M1-50","M1-51","M1-52","M1-53","M1-54","M1-55"]: parts.append("对方回合开始回手")
	if c.id in ["M2-66","G2-136"]: parts.append("起动 · 一同移出")
	if M23Entry.handles(c) and "进场触发" not in parts: parts.append("进场触发")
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
	if c.id == "M1-01": parts.append("起动攻击力提升")
	if cid in PILOTS: parts.append("圣骸换装")
	if c.id == "M8-32": parts.append("起动抽牌")
	if c.id == "M1-24": parts.append("起动回收载具")
	if c.boarding_capacity > 0:
		parts.append("%s载具(%d)" % [("「%s」" % c.boarding_trait) if not c.boarding_trait.is_empty() else "", c.boarding_capacity])
	if c.has_soul_arm:
		parts.append("灵魂武装(%s)" % c.arm_bonus_label())
	if c.id == "M1-17": parts.append("起动 · 展示武侠后造成冰霜伤害")
	if c.id == "M1-25": parts.append("起动 · 移动敌方单位战区")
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
		if not s.free_deployment(c,p) and not special_m1_11:
			if p == s.active_player_id: s.has_summoned_spirit_this_turn = true
			else: s.used["spirit%d" % p] = true
	elif c.card_type == Enums.CardType.VEHICLE:
		if not c.has_flash:
			s.used["vehicle_%d" % p] = true
	if face_down: return true
	FantasyEvents.on_entry(s,u)
	preload("res://core/WesternEntryEvents.gd").card_entered(s,u.owner_id,u.card_data,u.field_total_cost())
	ExtraRules.on_entry(s,u)
	GameState.Packs.enter(s,u,true)
	if not s.effect_chain.is_resolving and not special_m1_11: GameState.Packs.used(s,p,c,s.hand_total(p,c))
	Exchange.on_entry(s,u)
	if c.id in G1G2.DRAW_AT_END:
		s.schedule_end_draw(p)
		logs.append("↳ %s · 回合结束时抽一张牌" % c.card_name)
	if (CardDatabase.canonical_id(c) == "M1-22" or c.id == "S2-02") and not FantasyEvents.triggers_blocked(s,u):
		resolve(s.draw_card.bind(p))
		logs.append("↳ 进场触发 " + c.card_name + " · 抽1张牌")
	if not interactive:
		var options := entry_options(s,u)
		if not options.is_empty() and not str(options.keys()[0]).begins_with("己方"):
			var chosen_label := str(options.keys()[0])
			logs.append("↳ 进场触发 %s · %s" % [c.card_name, EffectChain.public_label(chosen_label)])
			var follow := resolve(options.values()[0])
			if M23Entry.handles(c) or EarlyEntry.R.handles(c) or not StoneEntry.entry_line(c,true).is_empty() or M1Units.key(c) in preload("res://core/M1Entry.gd").OPTIONAL or c.id in RevisedSpirits.ENTRY or CardDatabase.canonical_id(c) in ["M9-09","M14-54"]:
				while not follow.is_empty():
					logs.append("↳ 后续结算 %s · %s" % [c.card_name, EffectChain.public_label(str(follow.keys()[0]))])
					follow = resolve(follow.values()[0])
		# 单机 AI 的通常部署不经过界面连锁，进场效果结束后再处理使用成功事件。
		if not s.effect_chain.is_resolving and not special_m1_11 and not s.is_game_over:
			var triggers := resolution_trigger_options(s,p,c)
			while not triggers.is_empty() and not s.is_game_over:
				triggers = resolve(triggers.values()[0])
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
	if source_index >= 0 and (source_index >= source.size() or source[source_index] != c): return out
	if is_same(source,s.destiny_sea[p]) and not s.destiny_sea_active[p]: return out
	if not preload("res://core/G2Zones.gd").can_place(s,p,c,source): return out
	if hidden:
		if not c.has_ambush or c.card_type != Enums.CardType.BATTLE_SPIRIT: return out
	elif not s.boards[p].allows_unit(c): return out
	for zone: Enums.ZoneType in [DEF,ATK]:
		for slot in 3:
			if not s.boards[p].is_slot_empty(zone,slot): continue
			var label := placement_label(c,zone,slot,hidden)
			out[label] = _place_by_effect.bind(s,p,c,source,zone,slot,hidden,after,-1,source_index)
	return out

static func _place_by_effect(s: GameState, p: int, c: CardData, source: Array, zone: Enums.ZoneType, slot: int, hidden: bool, after: Callable, sea_index: int = -1, source_index: int = -1, silent: bool = false) -> Dictionary:
	# 按所选位置取牌，避免命运之海、展示区及其他牌堆取错同名副本。
	var sea := is_same(source,s.destiny_sea[p])
	if (sea and not s.destiny_sea_active[p]) or (sea_index >= 0 and not sea): return {}
	var index := sea_index if sea_index >= 0 else source_index
	if index >= 0 and (index >= source.size() or source[index] != c): return {}
	var b := s.boards[p]
	if s.is_game_over or c not in source or not b.is_slot_empty(zone,slot) or (not hidden and not b.allows_unit(c)): return {}
	if not preload("res://core/G2Zones.gd").can_place(s,p,c,source): return {}
	var u := UnitInstance.new(GameState.GraveReferences.printed_card(s,c),p,slot,zone)
	# 例如 Alive 可将对方墓地战魂放到我方战区，600.3 的拥有者不会随放置而改变。
	for other: Array in [s.hand[1-p],s.graveyard[1-p],s.deck[1-p],s.removed[1-p],s.extra_deck[1-p]]:
		if is_same(source,other):
			u.original_owner_id = 1-p
			break
	u.entered_turn = s.current_turn
	u.face_down = hidden
	if not b.place_unit(u,zone,slot): return {}
	if c.id == "SP-95": s.refresh_colonies()
	if index >= 0: source.remove_at(index)
	else: source.erase(c)
	for q in 2:
		if is_same(source,s.graveyard[q]):
			preload("res://core/ExtraMagicEvents.gd").departed(s,q,c)
			break
	if sea: s.used["sea_entry:%d" % u.get_instance_id()] = true
	if not hidden and not silent:
		var was_in_grave := is_same(source,s.graveyard[p]) or is_same(source,s.graveyard[1-p])
		queue_placement_entry(s,u,was_in_grave and GameState.Packs.M23.grave_muted(s))
	return resolve(after) if after.is_valid() else {}

static func queue_placement_entry(s: GameState,u: UnitInstance,mute_self: bool = false) -> void:
	FantasyEvents.on_entry(s,u)
	preload("res://core/WesternEntryEvents.gd").card_entered(s,u.owner_id,u.card_data,u.field_total_cost())
	ExtraRules.on_entry(s,u)
	GameState.Packs.enter(s,u,false)
	# 600.4、816.2。安宁树海只压制移动牌自身，不妨碍其他牌看到本次进场。
	var c := u.card_data
	if not u.face_down and not mute_self:
		var triggers := EarlyEntry.on_place(c) if EarlyEntry.R.handles(c) else _placement_triggers(c)
		if triggers: s.pending_leave_triggers.append({"kind":"unit_enter","owner_id":u.owner_id,"card":c,"unit":u})
	Exchange.on_entry(s,u)

static func _placement_triggers(c: CardData) -> bool:
	if c.id in ["SP-162","SP-165"]: return true
	if preload("res://core/HazelSpirit.gd").handles(c): return true
	return M23Entry.placed(c) or c.id == "M12-03" or DoubleDestiny.handles(c) \
		or "此卡进场时" in c.effect_text or "此卡进入战区时" in c.effect_text or "此卡进入战区，" in c.effect_text

static func player_choices(s: GameState,p: int,c: CardData,u: UnitInstance) -> Dictionary:
	if c.id == "P2-97": return preload("res://core/JourneyRelics.gd").bread(s,p,c)
	if c.id == "P3-X28": return preload("res://core/PilgrimEffects.gd").pearl(s,p,c)
	if c.id == ThenGenerals.RIDE: return ThenGenerals.ride_choices(s,p,c)
	if c.id == "P3-S37": return preload("res://core/DamageReplacements.gd").arrow_choices(s,p,c,u)
	if c.id in preload("res://core/ThenSpells.gd").IDS: return preload("res://core/ThenSpells.gd").choices(s,p,c,u)
	if c.id in preload("res://core/AttachmentSpells.gd").IDS: return preload("res://core/AttachmentSpells.gd").choices(s,p,c,u)
	if c.id == "SP-164": return M23Spells.Enchants.choices(s,p,c,u)
	if M1Spells.handles(c): return M1Spells.choices(s,p,c,u)
	if M23Spells.handles(c): return M23Spells.choices(s,p,c,u)
	if EarlySpells.handles(c): return EarlySpells.choices(s,p,c,u)
	var cid := CardDatabase.canonical_id(c)
	if cid == "S12-C01": return S12.hand_choices(s,p,c)
	# 使用菜单只产生会入链的施放选项。昼夜变幻与其他变幻走独立入口。
	if c.id in Spells.MENU or cid in Spells.MENU or c.id in G1G2.RAINBOW or StoneEntry.is_device(c): return Spells.choices(s,p,c,false,u)
	if cid == "M11-81": return _m11_81_choices(s,p,c)
	if Spells.ordinary_continuous(c): return Spells.choices(s,p,c,false,u)
	if not Spells.legal(s,p,c): return {}
	if c.is_enchant:
		return EffectRuntime.enchant_choices(s,p,c,u)
	if G1G2.is_g1g2(c):
		return G1G2.spell_choices(s,p,c)
	if cid.begins_with("M8-") and cid not in ["M8-69","M8-72"]:
		return EffectRuntime.spell_choices(s,p,c)
	return {}

static func has_menu(c: CardData) -> bool:
	if c.id == "P3-X28": return true
	if c.id == ThenGenerals.RIDE: return true
	if c.id == "P3-S37": return true
	if c.id in preload("res://core/ThenSpells.gd").IDS: return true
	if c.id in preload("res://core/AttachmentSpells.gd").IDS: return true
	if Spells.ordinary_continuous(c): return true
	if M1Spells.handles(c): return true
	if M23Spells.handles(c): return true
	if EarlySpells.handles(c): return true
	var cid := CardDatabase.canonical_id(c)
	if StoneEntry.is_device(c) or c.id in G1G2.RAINBOW: return true
	if c.id in Spells.MENU or cid in Spells.MENU or cid == "M11-81" or G1G2.has_spell_menu(c) or EffectRuntime.has_enchant_rule(c):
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
static func extra_magic_source(s: GameState,p: int,c: CardData) -> String:
	if GalaxyExtra.is_available(s,p,c): return "extra_spell"
	if SanctuaryExtra.handles(c) or c.id in ExtraMagic.IDS or c.id in ["M10-74","M14-70","G2-232"]: return "extra"
	return ""

const ThenGenerals := preload("res://core/ThenGenerals.gd")
const WesternDestruction := preload("res://core/WesternDestruction.gd")
const GraveActions := preload("res://core/GraveActions.gd")
const ClosingBattle := preload("res://core/ClosingBattle.gd")
const RevisedSpirits := preload("res://core/RevisedSpirits.gd")
const RevisedContinuous := preload("res://core/RevisedContinuous.gd")
const ArmorMagic := preload("res://core/ArmorMagic.gd")

static func zone_activation_options(s:GameState,p:int,c:CardData,zone:String,index:int = -1) -> Dictionary:
	return s.with_effect_scope("activation",p,_build_zone_activation_options.bind(s,p,c,zone,index),false)

static func _build_zone_activation_options(s:GameState,p:int,c:CardData,zone:String,index:int = -1) -> Dictionary:
	if c == null or p < 0 or p > 1: return {}
	if zone == "graveyard" and GameState.Packs.M23.grave_muted(s): return {}
	if zone == "graveyard" and c.id == "P2-87": return preload("res://core/JourneyRelics.gd").bracelet(s,p,c)
	if c.id == ThenGenerals.GATE or c.id in ThenGenerals.GUARDS: return ThenGenerals.rule_choices(s,p,c,zone,index)
	if GraveActions.handles(c,zone): return GraveActions.options(s,p,c,zone,index)
	if zone == "graveyard" and c.id == Exchange.GUAN: return Exchange.guan_choices(s,p,c)
	if zone == "hand" and c.id == Exchange.LING: return Exchange.ling_choices(s,p,c)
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
			if c.id == "P2-54": return preload("res://core/JourneyCharacters.gd").shield(s,p,c)
			if c.id == "P2-65": return {}
			const Journey := preload("res://core/JourneySequences.gd")
			if c.id == "P2-06" or c.id in Journey.DRAGONS: return Journey.hand(s,p,c)
			if c.id == ClosingBattle.PIPA and s.has_attacking_unit(): return ClosingBattle.pipa_hand(s,p,c)
			if c.id in preload("res://core/HandPlacements.gd").IDS:
				return preload("res://core/HandPlacements.gd").choices(s,p,c)
			if c.id == "SP-164": return preload("res://core/DiyWei.gd").hand(s,p,c)
			if M23Units.R.sid(c) in M23Hand.KEYS: return M23Hand.choices(s,p,c)
			if M23Units.R.sid(c) == "M2-59": return M23Units.Bind.soul_host(s,p,c)
			if c.id in ["G1-22","G1-23","G1-70","ST3-27"]: return EarlyActions.hand(s,p,c)
			if M1Units.key(c) in ["M1-31","M1-32"]: return M1Units.hand(s,p,c)
			if c.id in ["P1-104","IH01-01"]: return _cao_choices(s,p,c)
			if c.id == SoulArms.VERDANDI and s.has_priority(p) and not s.destiny_sea[p].is_empty():
				return placement_options(s,p,c,s.hand[p],false,SoulArms.rewrite_options.bind(s,p))
			if DoubleDestiny.handles(c): return DoubleDestiny.hand_options(s,p,c)
			if c.id == "S12-C01": return S12.hand_choices(s,p,c)
			if c.id == "M13-04": return FantasyEvents.poet_options(s,p,c)
			if c.id == "M12-28": return FantasyArchive.zone_options(s,p,c,zone)
			var h_out := EffectRuntime.hand_discard_options(s,p,c) if c.art_source == "archive" else {}
			if c.has_soul_arm and not c.dedicated_target_name.is_empty():
				h_out.merge(_soul_arm_hand_options(s,p,c))
			return h_out
		"extra","extra_deck":
			if ExtraSpirits.handles(c): return ExtraSpirits.options(s,p,c)
			if GalaxyExtra.can_use(s,p,c): return GalaxyExtra.choices(s,p,c)
			if SanctuaryExtra.handles(c): return SanctuaryExtra.options(s,p,c)
			if c.id in ExtraMagic.IDS: return ExtraMagic.options(s,p,c)
			if c.id in ["G2-40","G2-93","G2-94","G2-151"]: return preload("res://core/G2Extra.gd").extra(s,p,c)
			if c.id in ["G2-172","G2-186"]: return preload("res://core/G2Enchants.gd").extra(s,p,c)
			if c.id == "G2-232": return preload("res://core/G2Seals.gd").extra(s,p,c)
			if c.card_type == Enums.CardType.FORMATION:
				return Formations.choices(s,p,c) if Formations.handles(c) else Formation.play(s,p,c)
			if c.id in Angels.IDS: return Angels.choices(s,p,c)
			if c.id == "M14-70": return ExtraRules.burrow_options(s,p,c)
			if c.id == "M11-80" and c in s.extra_deck[p] and not s.destiny_sea_active[p] and s.has_priority(p):
				if s.boards[p].formation_slot or s.boards[p].magic_count() > 0: return {}
				return {"生命之泉 · 启用命运之海":activate_destiny_sea.bind(s,p)}
			if c.id in ["SP-97","M11-52"]: return FantasyArchive.zone_options(s,p,c,zone)
			if c.id == "SP-77": return FantasyBattle.extra_options(s,p,c)
			return FantasyActions.extra_options(s,p,c)
		"graveyard":
			if c.id == "G2-100": return Stones.Rules.sword(s,p,c)
			return S12.graveyard_choices(s,p,c)
		"removed":
			var options := S12.removed_choices(s,p,c)
			options.merge(preload("res://core/PrintShift.gd").removed_choices(s,p,c))
			return options
		"formation","field":
			if c.card_type == Enums.CardType.FORMATION:
				return Formations.activation_options(s,p,c) if Formations.handles(c) else Formation.actions(s,p,c)
			if zone == "formation": return {}
			var out := EarlyMagic.attached(s,p,null,c) if c.id == "G1-79" else {}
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
	if s.deck_immune_to_effect(p) or s.deck_immune_to_activation(p): return
	if c not in s.deck[p]: return
	s.deck[p].erase(c)
	s.add_stone(p,c,false,false,"deck")
	s.deck[p].shuffle()

static func _hit(s: GameState,u: UnitInstance,damage: int,drain_triggers: bool = true,source: UnitInstance = null,controller: int = -1) -> Dictionary:
	if not u: return {}
	u = u.current_target()
	if u.face_down or u.immune_to_card_effects() or u not in M1Units.all_units(s.boards[u.owner_id]): return {}
	if source and not M1Units.targetable(s,source.owner_id,source.card_data,u): return {}
	if Damage.deal(s,u,damage,source,false,false,controller):
		M1Units.leave(s,u,s.graveyard[u.owner_id],source,true)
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
	return preload("res://core/M1Dream.gd").completed(s,p,c)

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
	var event: Dictionary = s.pending_leave_triggers[0]
	var kind := str(event.get("effect_kind","trigger"))
	var build := _build_leave_options.bind(s)
	if event.get("in_battle",false): build = _battle_choices.bind(s,build)
	var from_stone: bool = event.get("from_stone",false) or event.kind in ["stone_enter","stone_hit"]
	return s.with_effect_scope(kind,event.get("effect_controller",event.owner_id),build,true,event.get("card"),event.get("unit") as UnitInstance,from_stone)

## 选择第二步时上一个事件已出队，仍须按战斗阶段检查目标与免疫。
static func _battle_choices(s: GameState, build: Callable) -> Dictionary:
	var options := s.resolve_battle_step(build)
	var wrapped := {}
	for label: String in options:
		wrapped[label] = _battle_choices.bind(s,resolve.bind(options[label]))
	return wrapped

static func _build_leave_options(s: GameState) -> Dictionary:
	var trigger: Dictionary = s.pending_leave_triggers[0]
	var p: int = trigger.owner_id
	var card: CardData = trigger.card
	if trigger.get("kind") in [DamageWindow.EVENT,DamageWindow.COVER]:
		return _event_options(s,trigger,DamageWindow.choices(s,trigger))
	if trigger.get("kind") == "diy_cao_reflect":
		return _event_options(s,trigger,preload("res://core/DiyCao.gd").reflect_options(s,trigger))
	if trigger.get("kind") == "card_event":
		var build: Callable = trigger.builder
		if not build.is_valid(): return {}
		var choices: Dictionary = build.call(s,trigger)
		return _event_options(s,trigger,choices)
	if trigger.get("kind") == "prevent_destruction":
		return _event_options(s,trigger,preload("res://core/PrintDestruction.gd").choices(s,trigger))
	if trigger.get("kind") in ["axe_end","axe_hand"]:
		return _event_options(s,trigger,Arms.choices(s,trigger))
	if trigger.get("kind") == "magic_broken":
		return _event_options(s,trigger,Runes.broken_choices(s,p,card))
	if trigger.get("kind") == "sun_exchange":
		return _event_options(s,trigger,Exchange.sun_choices(s,trigger))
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
	if str(trigger.get("kind","unit")) == "discard":
		return _m1_84_discard_options(s,trigger)
	if trigger.get("kind") == "lance_return":
		var choices := {"不发动 · 精灵之枪":_return_lance.bind(s,p,card,false)}
		if card in s.graveyard[p] and s.can_move_grave(p,card,"hand",p):
			choices["移回手牌 · 精灵之枪"] = _return_lance.bind(s,p,card,true)
		return _event_options(s,trigger,choices)
	if str(trigger.get("kind","unit")) == "magic_leave":
		var ml_opts := {"不发动 · %s" % card.card_name:_skip_leave_trigger.bind(s,card)}
		ml_opts.merge(EffectRuntime.leave_options(s, card, p))
		return ml_opts
	var leave_id := CardDatabase.canonical_id(card)
	if leave_id == "M1-36" or card.id == "G1-24":
		return _event_options(s,trigger,{"离场触发 · 抽一张牌":s.draw_card.bind(p)})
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
	if card.id == "P2-04":
		var options := preload("res://core/JourneyRelics.gd").monkey(s,p,card)
		if not options.is_empty(): options["不发动 · 此次触发"] = _skip_leave_trigger.bind(s,card)
		return options
	if leave_id not in ["M1-34","M1-35","M1-37"] and card.art_source == "archive" and EffectRuntime.has_trigger(card, "ON_LEAVE"):
		var dsl_leave := {"不发动 · %s" % card.card_name:_skip_leave_trigger.bind(s,card)}
		dsl_leave.merge(EffectRuntime.leave_options(s, card, p))
		return dsl_leave
	var options := {"不发动 · %s" % card.card_name:_skip_leave_trigger.bind(s,card)}
	if leave_id in ["M1-34","M1-35"]:
		options.clear()
		for i in mini(s.stones[p].size(),s.mana_zone[p].size()):
			var stone: CardData = s.stones[p][i]
			var label := "离场触发 · %s法力石%d · %s，再放置卡组顶牌" % ["回收" if leave_id == "M1-34" else "破坏",i+1,stone.card_name]
			options[label] = _exchange_stone.bind(s,p,s.stone_id(p,i),leave_id == "M1-34")
		if options.is_empty(): return {}
		options["不发动 · %s" % card.card_name] = preload("res://core/M1Earth.gd").skip
		return _event_options(s,trigger,options)
	elif leave_id == "M1-37":
		if s.stones[p].size() >= s.stones[1-p].size() or s.deck[p].is_empty(): return {}
		return _event_options(s,trigger,{
			"离场触发 · 检视牌顶六张寻找沙怒卡":preload("res://core/M1Earth.gd").inspect.bind(s,p),
			"不发动 · 保持卡组顺序":preload("res://core/M1Earth.gd").skip
		})
	return options

static func _banish_trigger_options(s:GameState,trigger:Dictionary) -> Dictionary:
	var p:int = trigger.owner_id
	var card:CardData = trigger.card
	var recover_req := {
		"M9-64": [Enums.Element.DARK, 2, "暗2"],
		"S7-58": [Enums.Element.WATER, 2, "水2"],
		"S8-45": [Enums.Element.WATER, 2, "水2"],
		"S9-46": [Enums.Element.WATER, 2, "水2"],
		"S11-C09": [Enums.Element.DARK, 1, "暗1"],
		"S9-121": [Enums.Element.DARK, 1, "暗1"],
		"S7-41": [Enums.Element.FIRE, 2, "火2"]
	}
	if recover_req.has(card.id):
		var req: Array = recover_req[card.id]
		if s.available_mana(p).count(req[0]) < int(req[1]) or card not in s.removed[p]: return {}
		return {
			"不发动 · %s留在移出区" % card.card_name:_skip_banish_trigger.bind(s,trigger),
			"%s · %s · %s移回手牌" % ["规则" if card.id == "M9-64" else "触发",str(req[2]),card.card_name]:_return_banished.bind(s,trigger,int(req[0]),int(req[1]))
		}
	if card.id == "S6-03":
		return {"规则触发 · %s被移出游戏 · 抽1张牌" % card.card_name:_draw_banish_trigger.bind(s,trigger,1)}
	if card.id == "S6-02" and str(trigger.get("from_zone","")) == "hand":
		if s.available_mana(p).count(Enums.Element.DARK) < 1: return {}
		return {"规则触发 · %s从手牌移出 · 抽2张牌" % card.card_name:_draw_banish_trigger.bind(s,trigger,2)}
	if card.id in ["S12-C03","S12-C04","S12-C05","S12-C06"] and str(trigger.get("from_zone","")) == "hand":
		if s.available_mana(p).count(Enums.Element.DARK) < 2: return {}
		var amount := 2 if card.id == "S12-C03" else 1
		return {"规则触发 · %s从手牌移出 · 抽%d张牌" % [card.card_name,amount]:_draw_banish_trigger.bind(s,trigger,amount)}
	return {}

static func _skip_banish_trigger(s:GameState,trigger:Dictionary) -> void:
	if not s.pending_leave_triggers.is_empty() and is_same(s.pending_leave_triggers[0],trigger):
		s.pending_leave_triggers.pop_front()

static func _return_banished(s:GameState,trigger:Dictionary,elem:int = Enums.Element.DARK,need:int = 2) -> void:
	if s.pending_leave_triggers.is_empty() or not is_same(s.pending_leave_triggers[0],trigger): return
	var p:int = trigger.owner_id
	var card:CardData = trigger.card
	if card in s.removed[p] and s.available_mana(p).count(elem) >= need:
		s.removed[p].erase(card)
		s.hand[p].append(card)
	s.pending_leave_triggers.pop_front()

static func _draw_banish_trigger(s:GameState,trigger:Dictionary,amount:int) -> void:
	if s.pending_leave_triggers.is_empty() or not is_same(s.pending_leave_triggers[0],trigger): return
	s.pending_leave_triggers.pop_front()
	s.draw_batch(trigger.owner_id,amount)

static func _return_lance(s: GameState,p: int,card: CardData,take: bool) -> void:
	if not take or card not in s.graveyard[p] or not s.can_move_grave(p,card,"hand",p): return
	s.graveyard[p].erase(card)
	s.hand[p].append(card)
	preload("res://core/ExtraMagicEvents.gd").departed(s,p,card)

static func _skip_leave_trigger(s: GameState,card: CardData) -> void:
	if not s.pending_leave_triggers.is_empty() and s.pending_leave_triggers[0].card == card:
		s.pending_leave_triggers.pop_front()

static func _m1_84_discard_options(s:GameState,trigger:Dictionary) -> Dictionary:
	var card:CardData = trigger.card
	var p:int = trigger.owner_id
	if card.id != "M1-84" or card not in s.graveyard[p] or s.available_mana(p).count(Enums.Element.LIGHT) < 1 or s.mana_count(p) < 2: return {}
	if not s.boards[p].allows_unit(card): return {}
	var out := {}
	for zone:Enums.ZoneType in [ATK,DEF]:
		for slot in 3:
			if s.boards[p].is_slot_empty(zone,slot):
				out["舍弃触发 · 光1无1 · 将 %s 放置进%s区 %d" % [card.card_name,"攻击" if zone==ATK else "防守",slot+1]] = _consume_event.bind(s,trigger,_place_by_effect.bind(s,p,card,s.graveyard[p],zone,slot,false,Callable()))
	return out

static func _put_top_into_mana(s: GameState,p: int) -> void:
	if s.deck_immune_to_effect(p) or s.deck_immune_to_activation(p): return
	if s.deck[p].is_empty(): return
	var card: CardData = s.deck[p].pop_front()
	s.add_stone(p,card,false,false,"deck")

static func _exchange_stone(s: GameState, p: int, serial: int, recover: bool) -> void:
	var index := s.stone_index(p,serial)
	if index < 0: return
	var owner := s.stone_owner(p,index)
	var stone: CardData = s.stones[p][index]
	var before: int = s.hand[owner].count(stone) if recover else 0
	if not s.move_stone_out(p,index,"hand" if recover else "grave"): return
	# 826.1：法力石改为移出游戏时，没有完成回手。
	if recover and s.hand[owner].count(stone) <= before: return
	_put_top_into_mana(s,p)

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
	if kind == "sun_exchange" and s.deck[owner].is_empty():
		s.pending_leave_triggers.pop_front()
		return
	if kind == "extra_rule" and s.pending_leave_triggers[0].card.id == "SP-133" and s.deck[owner].size() < 5:
		s.pending_leave_triggers.pop_front()
		return
	var nested_zone_sequence := kind in ["extra_rule","card_event","prevent_destruction","flip","stone_enter","unit_enter","fantasy","fantasy_hit"]
	if kind == "unit" and M1Units.key(s.pending_leave_triggers[0].card) == "M1-37": nested_zone_sequence = true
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

static func damage_options(s: GameState,p: int,amount: int,players: bool,units: bool,own: bool,attack_only: bool = false,skip_prevented: bool = true,source: UnitInstance = null) -> Dictionary:
	var result := {}
	if players:
		for q: int in [1-p,p]:
			if s.player_immune_to(q,p) or not Damage.player_target(s,q,source): continue
			var label := "%s · %d 点伤害" % ["对手" if q != p else "自己",amount]
			result[label] = Damage.from_unit_to_player.bind(s,q,amount,source) if source else s.apply_damage_to_player.bind(q,amount,false,p)
	if units:
		for owner: int in [1-p,p]:
			if owner == p and not own: continue
			var board := s.boards[owner]
			var n := 0
			for u: UnitInstance in M1Units.all_units(board):
				n += 1
				if source and not M1Units.targetable(s,p,source.card_data,u): continue
				if not source and not u.allows_effect(p): continue
				if attack_only and not board.in_attack_zone(u): continue
				if u.card_data.card_type != Enums.CardType.BATTLE_SPIRIT: continue
				if owner != p and u.immune_to_opponent_battle_spirit_effects(): continue
				if skip_prevented and board.prevents_special_damage(u): continue
				var title := "%s%s%d · %s" % ["己方" if owner == p else "敌方","攻" if u.current_zone == Enums.ZoneType.ATTACK_ZONE else "防",u.slot_index+1,u.card_data.card_name]
				if result.has(title): title += " · %d" % n
				result[title] = _hit.bind(s,u,amount,true,source,p)
	return result

static func _shown_card_rules(s: GameState,p: int,shown: CardData) -> Dictionary:
	if not shown or s.is_game_over: return {}
	match M1Units.key(shown):
		"M1-02","M1-18","M1-49","M1-63": return preload("res://core/M1Actions.gd").reveal(s,p,shown)
		"M1-16": return _m1_16_reveal_options(s,p)
		"M1-19":
			if not s.deck[1-p].is_empty() and not FantasyEvents.protects_player_and_deck(s,1-p,shown) and not s.deck_immune_to_effect(1-p,shown,p):
				var mill := preload("res://core/M23Actions.gd").top.bind(s,1-p,1)
				s.with_effect_scope("rule",p,mill,false,shown)
	return {}

static func _m1_16_entry(s: GameState,p: int,shown: CardData) -> Dictionary:
	if not s.hand[p].has(shown) or shown.card_type != Enums.CardType.BATTLE_SPIRIT or "武侠" not in shown.subtypes: return {}
	s.card_revealed.emit(p,shown)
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

static func _m1_49_entry(s: GameState,u: UnitInstance,shown: CardData) -> Dictionary:
	if not u or M1Units.key(u.card_data) != "M1-49" or not M1Units.active(s,u): return {}
	if not s.hand[u.owner_id].has(shown) or shown.card_type != Enums.CardType.BATTLE_SPIRIT or "武侠" not in shown.subtypes: return {}
	s.card_revealed.emit(u.owner_id,shown)
	_m1_apply_temp_stats(s,u,0,2,u.card_data)
	return _shown_card_rules(s,u.owner_id,shown)

static func _m1_25_key(u: UnitInstance) -> String:
	return "M1-25:%d" % u.get_instance_id()

static func _m1_26_damage(s: GameState,u: UnitInstance,sacrifice: UnitInstance,target: UnitInstance) -> Dictionary:
	if not sacrifice: return {}
	sacrifice = sacrifice.current_target()
	var p := u.owner_id
	if sacrifice.owner_id != p or sacrifice.card_data.card_type != Enums.CardType.BATTLE_SPIRIT: return {}
	if not M1Units.targetable(s,p,u.card_data,sacrifice): return {}
	M1Units.leave(s,sacrifice,s.graveyard[p],u,true,false,p,false,true,_m1_26_follow.bind(s,p,u,target))
	return {}

static func _m1_26_follow(s: GameState,p: int,u: UnitInstance,target: UnitInstance) -> void:
	if not target: return
	target = target.current_target()
	if target not in s.boards[target.owner_id].face_up_units(true) or not M1Units.targetable(s,p,u.card_data,target): return
	_hit(s,target,2,false,u,p)

static func _m1_26_options(s: GameState,u: UnitInstance) -> Dictionary:
	var options := {}
	var n := 0
	for sacrifice: UnitInstance in M1Units.all_units(s.boards[u.owner_id]):
		n += 1
		if sacrifice.card_data.card_type != Enums.CardType.BATTLE_SPIRIT or not M1Units.targetable(s,u.owner_id,u.card_data,sacrifice): continue
		for owner: int in [1-u.owner_id,u.owner_id]:
			for target: UnitInstance in s.boards[owner].face_up_units():
				if target == sacrifice or not M1Units.targetable(s,u.owner_id,u.card_data,target): continue
				var side := "敌方" if owner != u.owner_id else "己方"
				var target_zone := "攻" if target.current_zone == ATK else "防"
				var sacrifice_zone := "攻" if sacrifice.current_zone == ATK else "防"
				var label := "破坏己方%s%d · %s，然后对%s%s%d · %s造成 2 点物理伤害" % [sacrifice_zone,sacrifice.slot_index+1,sacrifice.card_data.card_name,side,target_zone,target.slot_index+1,target.card_data.card_name]
				if options.has(label): label += " · 乘员%d" % n
				options[label] = _m1_26_damage.bind(s,u,sacrifice,target)
	return options

static func _jaw_target(u: UnitInstance, spirit: CardData) -> bool:
	if "沙怒" not in spirit.subtypes: return false
	return spirit.card_type == Enums.CardType.BATTLE_SPIRIT or (u.card_data.id == "G2-83" and spirit.card_type == Enums.CardType.VEHICLE)

static func _m1_38_options(s: GameState,u: UnitInstance) -> Dictionary:
	var options := {}
	var p := u.owner_id
	for i in s.stones[p].size():
		if i >= s.mana_zone[p].size(): break
		var spirit: CardData = s.stones[p][i]
		if not _jaw_target(u,spirit) or not s.boards[p].allows_unit(spirit) or not s.can_target_stone(p,s.stone_id(p,i),p): continue
		for zone: Enums.ZoneType in [ATK,DEF]:
			for slot in 3:
				if not s.boards[p].is_slot_empty(zone,slot): continue
				var zone_name := "攻击" if zone == ATK else "防守"
				options["移入%s区 %d · 法力石%d %s · 再放置卡组顶牌" % [zone_name,slot+1,i+1,spirit.card_name]] = _m1_38_activate.bind(s,u,s.stone_id(p,i),zone,slot)
	return options

static func _m1_38_activate(s: GameState,u: UnitInstance,serial: int,zone: Enums.ZoneType,slot: int) -> void:
	if not u or u.owner_id != s.active_player_id: return
	var index := s.stone_index(u.owner_id,serial)
	if index < 0 or index >= s.mana_zone[u.owner_id].size(): return
	var spirit: CardData = s.stones[u.owner_id][index]
	if not _jaw_target(u,spirit) or not s.boards[u.owner_id].is_slot_empty(zone,slot): return
	var p := u.owner_id
	if s.stone_to_unit(p,serial,zone,slot): _put_top_into_mana(s,p)

static func _m1_apply_temp_stats(s: GameState,target: UnitInstance,ap_delta: int,dp_delta: int,source: CardData = null) -> void:
	if not target or not target.can_receive_stat_modifiers() or target not in M1Units.all_units(s.boards[target.owner_id]): return
	if source and not target.allows_effect(target.owner_id,source): return
	target.current_ap += ap_delta
	target.temporary_ap_bonus += ap_delta
	target.current_dp += dp_delta
	target.max_dp += dp_delta
	target.temporary_dp_bonus += dp_delta
	if target.is_destroyed(): M1Units.leave(s,target,s.graveyard[target.owner_id],null,true)

## 815.2。交换的是当前攻击力和完整防御力，已经受到的伤害照旧保留。
static func exchange_stats_this_turn(s: GameState, p: int, source: CardData, target: UnitInstance) -> bool:
	if not target or target.temporary_stat_exchange_blocked or not target.can_receive_stat_modifiers(): return false
	if target not in M1Units.all_units(s.boards[target.owner_id]) or not M1Units.targetable(s,p,source,target): return false
	var change := target.max_dp-target.current_ap
	_m1_apply_temp_stats(s,target,change,-change)
	return true

static func _m1_25_options(s: GameState,u: UnitInstance) -> Dictionary:
	var options := {}
	var foe := 1-u.owner_id
	for target: UnitInstance in s.boards[foe].face_up_units():
		if not M1Units.targetable(s,u.owner_id,u.card_data,target,true): continue
		var destination := DEF if target.current_zone == ATK else ATK
		for slot in 3:
			if s.boards[foe].is_slot_empty(destination,slot):
				options["移动对方 %s · %s%d → %s%d" % [target.card_data.card_name,"攻" if target.current_zone == ATK else "防",target.slot_index+1,"攻" if destination == ATK else "防",slot+1]] = _m1_25_move.bind(s,u,target,destination,slot)
	return options

static func _m1_25_move(s: GameState,u: UnitInstance,target: UnitInstance,destination: Enums.ZoneType,slot: int) -> void:
	if not u or not target: return
	target = target.current_target()
	if target.owner_id == u.owner_id or target not in s.boards[target.owner_id].face_up_units(): return
	if not M1Units.targetable(s,u.owner_id,u.card_data,target,true): return
	if destination == target.current_zone or not s.boards[target.owner_id].is_slot_empty(destination,slot): return
	s.move_unit(target,destination,slot)

static func _return_dragon_target(s: GameState,p: int,source: CardData,target: UnitInstance) -> void:
	var current := target.current_target()
	if s.active_player_id != p or s.blocks_effect_move(current,p,source) or not TurnUnits.spirit(s,p,current,source): return
	s.leave_field(current,s.deck[current.owner_id],null,true)

static func entry_options(s: GameState,u: UnitInstance,played: bool = true) -> Dictionary:
	if not u or u.face_down: return {}
	var choices := s.with_effect_scope("trigger",u.owner_id,_build_entry_options.bind(s,u,played),true,null,u)
	return preload("res://core/M1Entry.gd").optional(u.card_data,choices)

static func _build_entry_options(s: GameState,u: UnitInstance,played: bool = true) -> Dictionary:
	if not u or u.face_down: return {}
	if FantasyEvents.triggers_blocked(s,u): return {}
	if u.card_data.id == "P3-X15": return preload("res://core/PilgrimEffects.gd").elephant(s,u,played)
	if u.card_data.id in ThenGenerals.ENTRIES: return ThenGenerals.entry(s,u)
	if u.card_data.id == "P2-46": return preload("res://core/JourneySequences.gd").entry(s,u)
	const Martial := preload("res://core/MartialReveal.gd")
	if u.card_data.id == "FH-55" or CardDatabase.canonical_id(u.card_data) in Martial.ENTRY:
		return Martial.entries(s,u,played)
	if u.card_data.id in ["GT-04","M6-03","M4-03"]: return EffectRuntime.entry_options(s,u)
	if u.card_data.id == "SP-71":
		if not EarlyEntry.R.count(s,u.owner_id,Enums.Element.DARK,3,3): return {}
		# 「此卡进入战区」指该实例。另一张同名灵石不额外触发。
		return EarlyEntry.R.optional(preload("res://core/M23Actions.gd").grave_banish(s,u.owner_id,[u.owner_id,1-u.owner_id]))
	if u.card_data.id in RevisedSpirits.ENTRY: return RevisedSpirits.entry(s,u,played)
	if u.card_data.id == "M11-44": return preload("res://core/HeresyKnight.gd").entry(s,u)
	if u.card_data.id == "M14-19": return ExtraRules.dragon_entry(s,u)
	if preload("res://core/HazelSpirit.gd").handles(u.card_data): return preload("res://core/HazelSpirit.gd").options(s,u)
	if u.card_data.id == "SP-162": return preload("res://core/DiyCao.gd").entry_options(s,u)
	if u.card_data.id == "P1-63": return Activation13.lu_entry(s,u)
	if u.card_data.id == "SP-165": return preload("res://core/DiyLuBu.gd").entry_options(s,u)
	if u.card_data.id == "S7-23": return EarlyEntry.Search.recover(s,u.owner_id,"G1-01")
	if M23Entry.handles(u.card_data): return M23Entry.options(s,u,played)
	if EarlyEntry.R.handles(u.card_data): return EarlyEntry.choices(s,u,played)
	if u.card_data.id == "ST3-13":
		var side := u.owner_id
		if side != s.active_player_id: return {}
		var targets := {}
		for owner: int in [1-side,side]:
			for candidate: UnitInstance in s.boards[owner].face_up_units(true):
				if s.blocks_effect_move(candidate,side,u.card_data) or not TurnUnits.spirit(s,side,candidate,u.card_data): continue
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
		"M1-85","M1-86","M1-93","M1-94","M1-95": return preload("res://core/M1Dark.gd").entry(s,u)
		"M1-87": return preload("res://core/M23Binding.gd")._self_choices(s,u,false)
		"M1-52","M1-53","M1-54","M1-55","M1-63","M1-64": return preload("res://core/M1Wind.gd").entry(s,u)
		"M1-05","M1-08","M1-12","M1-18","M1-19","M1-30":
			return preload("res://core/M1Entry.gd").options(s,u)
		"M1-22":
			return {} if played else {"歌姬进场 · 抽一张牌":s.draw_card.bind(p)}
		"M11-01":
			var options := {}
			if s.available_mana(p).count(Enums.Element.FIRE) < 2: return options
			for target: UnitInstance in s.boards[1-p].get_guard_units(false):
				if target.card_data.card_type not in [Enums.CardType.BATTLE_SPIRIT,Enums.CardType.VEHICLE]: continue
				if not target.allows_effect(p,u.card_data): continue
				options["敌方防守 %d · %s · 火焰 5" % [target.slot_index+1,target.card_data.card_name]] = _hit.bind(s,target,5)
			return options
		"M1-02":
			var options := {}
			for shown: CardData in s.hand[p]:
				if shown.card_type == Enums.CardType.BATTLE_SPIRIT and "武侠" in shown.subtypes:
					options["展示 %s · 对方所有战魂各受 2 点火焰伤害" % shown.card_name] = _m1_02_burn.bind(s,p,shown,u)
			return options
		"M1-16":
			var options := {}
			for shown: CardData in s.hand[p]:
				if shown.card_type == Enums.CardType.BATTLE_SPIRIT and "武侠" in shown.subtypes:
					options["展示 %s 并抽一张" % shown.card_name] = _m1_16_entry.bind(s,p,shown)
			return options
		"M1-49":
			var options := {}
			for shown: CardData in s.hand[p]:
				if shown.card_type == Enums.CardType.BATTLE_SPIRIT and "武侠" in shown.subtypes:
					options["展示 %s · 河马剑士本回合 +0/+2" % shown.card_name] = _m1_49_entry.bind(s,u,shown)
			return options
		"M1-71":
			var options := {}
			for i in s.graveyard[p].size():
				var spell: CardData = s.graveyard[p][i]
				if s.can_move_grave(p,spell) and spell.card_type in [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL] and "秩序" in spell.subtypes:
					options["秩序魔法回手 · %s · 墓地%d" % [spell.card_name,i+1]] = M1Units.grave_to_hand.bind(s,p,spell,i)
			return options
		"M1-07","M1-14": return damage_options(s,p,3 if cid == "M1-07" else 1,true,false,false,false,false,u)
		"M1-06": return damage_options(s,p,3,false,true,true,false,false,u)
		"M1-11": return damage_options(s,p,5,false,true,true,false,false,u)
		"M1-83": return preload("res://core/M1Relics.gd").researcher(s,p)
		"M8-08":
			return _cook_options(s,u)
		"M11-49":
			return _m11_49_entry_options(s,u)
	if G1G2.is_g1g2(u.card_data):
		return G1G2.entry_options(s,u)
	if cid.begins_with("M8-") and cid != "M8-08":
		return EffectRuntime.entry_options(s,u)
	return {}

static func _m1_02_burn(s: GameState,p: int,shown: CardData,source: UnitInstance) -> Dictionary:
	if not s.hand[p].has(shown) or shown.card_type != Enums.CardType.BATTLE_SPIRIT or "武侠" not in shown.subtypes: return {}
	s.card_revealed.emit(p,shown)
	for target: UnitInstance in M1Units.all_units(s.boards[1-p]):
		if target.card_data.card_type == Enums.CardType.BATTLE_SPIRIT and M1Units.targetable(s,p,source.card_data,target): _hit(s,target,2,false,source)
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

static func _cook_options(s: GameState,u: UnitInstance) -> Dictionary:
	var options := {}
	if not u or u.card_data.id != "M8-08": return options
	var p := u.owner_id
	var required := 3 if s.mana_count(p) < s.mana_count(1-p) else 4
	if s.mana_count(p) < required: return options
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
	var entrant := UnitInstance.new(shown,p,slot,zone)
	if not s.boards[p].place_unit(entrant,zone,slot): return
	s.hand[p].erase(shown)
	if Exchange.is_spirit(shown): queue_placement_entry(s,entrant)
	s.draw_batch(p,3)

static func _cook_draw(s: GameState,u: UnitInstance) -> void:
	if not u or u not in s.boards[u.owner_id].face_up_units(true): return
	s.draw_batch(u.owner_id,3)

static func activation_options(s: GameState,u: UnitInstance) -> Dictionary:
	if not u: return {}
	return s.with_effect_scope("activation",u.owner_id,_build_activation_options.bind(s,u),false,null,u)

static func _build_activation_options(s: GameState,u: UnitInstance) -> Dictionary:
	var options := {}
	if not u or not s.has_priority(u.owner_id): return options
	if u.face_down: return Ambush.actions(s,u)
	var p := u.owner_id
	options.merge(EarlyMagic.attached(s,p,u))
	options.merge(ClosingBattle.pipa_field(s,u))
	options.merge(ArmorMagic.options(s,u))
	if u.has_skill("M10-52"):
		options.merge(preload("res://core/OfficialDamageRules.gd").field_options(s,u))
	if u.card_data.id == ClosingBattle.MINE or u.effects_suppressed_this_turn or FantasyDamage.non_keyword_suppressed(s,u): return options
	options.merge(preload("res://core/WesternForms.gd").options(s,u))
	if u.card_data.id in ["P3-X14","P3-X27"]:
		options.merge(preload("res://core/PilgrimEffects.gd").unit_options(s,u))
		return options
	if u.card_data.id == WesternDestruction.SLEEPING:
		options.merge(WesternDestruction.sleeping(s,u))
		return options
	if u.card_data.id in ["P2-39","P2-55"]:
		options.merge(preload("res://core/JourneyCharacters.gd").unit_options(s,u))
		return options
	const Journey := preload("res://core/JourneySequences.gd")
	if u.card_data.id in Journey.FIELD:
		options.merge(Journey.activation(s,u))
		return options
	if u.card_data.id == GraveActions.JEYA:
		options.merge(GraveActions.jeya_field(s,u))
		return options
	if u.has_skill("SP-162") or u.has_skill("SP-163"):
		options.merge(preload("res://core/DiyCao.gd").activation_options(s,u))
	if u.has_skill("SP-165"):
		options.merge(preload("res://core/DiyLuBu.gd").activation_options(s,u))
	options.merge(preload("res://core/StarLodgeSkills.gd").options(s,u))
	options.merge(preload("res://core/Sinfi.gd").options(s,u))
	options.merge(Activation13.options(s,u))
	options.merge(RevisedContinuous.academy_options(s,u))
	options.merge(Arms.revised_activations(s,u))
	options.merge(M1Units.abilities(s,u))
	options.merge(M23Units.abilities(s,u))
	options.merge(preload("res://core/G2Effects.gd").abilities(s,u))
	options.merge(TurnUnits.granted(s,u))
	# 白皮书 919.3 / 842：载具挂载与解放战魂
	if u.card_data.card_type == Enums.CardType.VEHICLE and u.card_data.boarding_capacity > 0 and s.active_player_id == p and s.current_phase == Enums.Phase.ACTION and s.effect_chain.items.is_empty():
		options.merge(SoulArms.boarding_options(s,u))
		for idx in (0 if u.card_data.id == "S3-06" else u.mounted_spirits.size()):
			var rider: CardData = u.mounted_spirits[idx]
			for z: Enums.ZoneType in [ATK, DEF]:
				for sl in 3:
					if s.boards[p].is_slot_empty(z, sl):
						var title := "解放乘员 · %s · 乘员%d → %s区%d" % [rider.card_name,idx+1,"攻" if z == ATK else "防",sl+1]
						options[title] = _unmount_spirit.bind(s,u,idx,z,sl,Groups.passenger(u,idx))
	options.merge(SoulArms.field_options(s,u))
	if u.card_data.id == "JX-02":
		options.merge(preload("res://core/JianxiaAdjustments.gd").hero_options(s,u))
		return options
	if u.card_data.id in ["M9-23","SF-10"]:
		options.merge(preload("res://core/ElementAndWind.gd").field_options(s,u))
		return options
	if u.card_data.id in preload("res://core/ThenUnits.gd").IDS:
		options.merge(preload("res://core/ThenUnits.gd").options(s,u))
		return options
	if u.card_data.id == "GT-30":
		options.merge(preload("res://core/Endeavour.gd").options(s,u))
		return options
	if u.card_data.id == ArmorMagic.ID: return options
	if u.card_data.id in ["P3-S28","M13-14"]:
		options.merge(Ambush.actions(s,u))
		return options
	if u.card_data.id == "GG-02":
		options.merge(GraveRules.erika(s,p,u.card_data,u))
		return options
	if u.card_data.id in TurnUnits.IDS or u.card_data.id in TurnUnits.GRAVE_ENCHANTS:
		options.merge(TurnUnits.options(s,u))
		return options
	if u.card_data.id == "P1-41":
		if int(s.used.get("zhao:%d" % u.get_instance_id(),0)) >= 7: return options
		for c: CardData in s.graveyard[p]:
			if c.card_type != Enums.CardType.BATTLE_SPIRIT or "三国" not in c.subtypes or not s.can_move_grave(p,c,"deck",p): continue
			var route := "移出游戏" if c.is_extra_deck else "回卡组底，赵云多攻击一次"
			options["墓地 · %s%s" % [c.card_name,route]] = _zhao.bind(s,u,c)
		return options
	if EarlyEntry.R.handles(u.card_data) or u.card_data.id == "ST3-27":
		options.merge(EarlyActions.unit(s,u))
		if "M1-01" in u.copied_kings: options.merge(M1Units.activation(s,u,"lion",_m1_01_options(s,u)))
		return options
	if u.card_data.id in ["M2-54","G2-127"]:
		options.merge(Runes.cruel_choices(s,u))
		return options
	# 左慈的立即替换与组群内已有的武装解放并存。
	if u.card_data.id == Exchange.ZUO:
		options.merge(Exchange.zuo_choices(s,u))
		return options
	if u.card_data.id == Exchange.GUAN:
		options.merge(Exchange.guan_choices(s,p,u.card_data,u))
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
	if u.card_data.id == "AS-106":
		# L275。AS-106 的印刷稀有度是 ER。S12-C06 有独立的伤害范围。
		var sweep := preload("res://core/M23Strikes.gd").sweep.bind(s,u,3,false,false,p)
		options.merge(M23Units.activate(s,u,"AS-106",{"对方所有战魂各受3点黑暗伤害":sweep}))
		return options
	if cid.begins_with("S12-"):
		var s12_opts := S12.activation_options(s,u)
		s12_opts.merge(options)
		return s12_opts
	# “我方回合”包含我方抽牌前的自由时机。
	if cid in ["M1-15","M1-24","M1-38","M1-48"] and p != s.active_player_id: return options
	if cid in ["M1-01","M1-13","M1-15","M1-17","M1-24","M1-48"]: return options
	if cid == "M8-07":
		return _m8_day_night_abilities(s,u)
	if cid == "M1-25":
		options.merge(M1Units.Act.wrap(s,p,_m1_25_key(u),_m1_25_options(s,u),1,M1Units.active.bind(s,u)))
		return options
	if cid in ["M1-10","M1-21","M1-26","M1-33","M1-38","M1-43","M1-76","M1-77","M1-78","M1-79"] or cid in PILOTS: return options
	if cid in ["M1-45","M1-46","M1-47"]: return options
	if cid in ["M1-56","M1-57","M1-58"]: return options
	if cid == "M1-72": return options
	if s.used.has(u): return options
	if u.card_data.id == "M8-32":
		options["天机起动 · 抽一张牌"] = activate.bind(s,u)
		return options
	if M23Units.R.handles(u.card_data): return options
	if options.is_empty() and G1G2.is_g1g2(u.card_data):
		return G1G2.activation_options(s,u)
	if options.is_empty() and cid.begins_with("M8-") and cid not in ["M8-07","M8-32"]:
		return EffectRuntime.activation_options(s,u)
	return options

static func _m1_01_options(s: GameState,u: UnitInstance) -> Dictionary:
	return preload("res://core/M1Actions.gd").lion(s,u)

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
	if has_day and not s.used.has(_m8_ability_key(u,1)) and not _unit_label_pending(s,u,"昼 · "):
		options["昼 · 对手玩家受到 5 点火焰伤害"] = _m8_use_ability.bind(s,u,1,s.apply_damage_to_player.bind(1-p,5,false,p))
		options["昼 · 己方玩家受到 5 点火焰伤害"] = _m8_use_ability.bind(s,u,1,s.apply_damage_to_player.bind(p,5,false,p))
	if has_night and not s.used.has(_m8_ability_key(u,2)) and not _unit_label_pending(s,u,"夜 · "):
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
	if CardDatabase.canonical_id(c) in PILOTS:
		var actions := preload("res://core/M1Relics.gd").pilot(s,u)
		var slot := "%s区%d" % ["攻击" if u.current_zone == ATK else "防守",u.slot_index+1]
		for title: String in actions:
			if not title.ends_with(slot) or (choice and choice.card_name not in title): continue
			resolve(actions[title])
			return c.card_name+"进入法力区，"+title
		return "请先把可登场的圣骸充入法力区"
	return "此单位暂无可用起动效果"

static func valid_cast_target(s: GameState,p: int,c: CardData,u: UnitInstance) -> bool:
	return M1Spells.Quick.valid(s,p,c,u)

static func cast(s: GameState,p: int,c: CardData,u: UnitInstance = null,victim: int = -1) -> bool:
	return M1Spells.Quick.cast(s,p,c,u,victim)

const Plays := preload("res://core/PrintAIPlay.gd")

static func prepare(s: GameState,p: int,logs: Array[String],level: int = 1,window: Callable = Callable()) -> void:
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
		if not ActionValidator.is_m1_11_special_deploy(s,p,c) and (s.allow_free_mana or c.produced_mana() >= 0):
			chargeable.append(c)
	if s.mana_count(p) < 8 and (not chargeable.is_empty() or s.can_use_extra_stone(p)):
		if s.can_use_extra_stone(p):
			var available := s.get_extra_mana_stones(p)
			var choice: CardData = available[0]
			var best_score := -1
			for stone: CardData in available:
				var score := 0
				for held: CardData in chargeable:
					score += maxi(0,int(held.element_cost.get(stone.produced_mana(),0))-s.available_mana(p).count(stone.produced_mana()))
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
				var need := int(weights[ek]) - s.available_mana(p).count(ek)
				if need > best_w:
					best_w = need
					best_el = ek as Enums.Element
			if s.place_mana(p, best_el):
				var el_names := ["火","水","风","地","光","暗","无"]
				logs.append("自由法力 +1 · 【%s】（保留手牌）" % el_names[clampi(int(best_el), 0, 6)])
		else:
			for c: CardData in chargeable:
				if s.available_mana(p).count(c.produced_mana()) < 2:
					s.place_card_as_mana(p,c)
					break
			if not s.has_placed_mana_this_turn and (chargeable.size() > 1 or s.hand_total(p,chargeable[0]) > s.mana_count(p)):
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
		if Plays.reviewed(c):
			if c.card_type in [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL]:
				await Plays.declare(s,p,c,Plays.spell(s,p,c,level),logs,window)
				continue
			if window.is_valid() and c.card_type in [Enums.CardType.BATTLE_SPIRIT,Enums.CardType.VEHICLE] and not ActionValidator.is_m1_11_special_deploy(s,p,c):
				var defend := level == 2 and not s.boards[p].has_guard_units() and danger >= s.player_hp[p] and c.attack_power < s.player_hp[1-p]
				await Plays.declare(s,p,c,Plays.deployment(s,p,c,defend),logs,window)
				continue
		if M1Spells.handles(c) or M23Spells.handles(c) or c.id in Spells.MENU or StoneEntry.is_device(c):
			var choices := Spells.choices(s,p,c)
			if choices.is_empty(): continue
			var key: String = choices.keys()[0]
			if key.begins_with("己方"): continue
			logs.append("施放 " + c.card_name + " · " + key)
			while not choices.is_empty(): choices = resolve(choices.values()[0])
			continue
		if c.has_ambush and not s.can_pay_hand(p,c):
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
				var ftag := "（闪现 · 不占每回合1战魂限制）" if s.free_deployment(c,p) else ""
				logs.append("部署 %s → %s%d%s" % [c.card_name, ztag, (i%3)+1, ftag])
				for el: String in entry_logs:
					logs.append(el)
				break
	for u: UnitInstance in s.boards[p].face_up_units(true):
		if s.is_game_over: break
		if u and u.card_data.id.begins_with("S12-"):
			_prepare_s12_unit(s,u,logs,level)
		elif u and (Plays.key(u.card_data) in Plays.SKILLS or Plays.key(u.card_data) in PILOTS):
			var key := Plays.key(u.card_data)
			var attempts := 3 if key == "M1-56" else 2 if key == "M1-72" else 1
			for i in attempts:
				if not await Plays.declare(s,p,u.card_data,Plays.skill(s,p,u,level),logs,window,u): break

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
		elif u and u.card_data.id == "M8-32": logs.append(activate(s,u))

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

# --- 白皮书 919 / 842：载具与搭载 ---
static func _unmount_spirit(s: GameState, vehicle: UnitInstance, idx: int, zone: Enums.ZoneType, slot: int, selected: UnitInstance = null) -> void:
	if selected:
		vehicle = vehicle.current_target()
		var position: Variant = vehicle.mounted_units.find_key(selected)
		if position == null or Groups.passenger(vehicle,position) != selected: return
		idx = position
	Groups.release(s,vehicle,idx,zone,slot)

static func attach_arm(host: UnitInstance, c: CardData, owner: int = -1, prior: UnitInstance = null, state: GameState = null) -> void:
	var active := host.can_receive_stat_modifiers() or host.stats_suppressed()
	var ap_b := c.arm_ap_bonus if active else 0
	var dp_b := c.arm_dp_bonus if active else 0
	host.current_ap += ap_b
	host.current_dp += dp_b
	host.max_dp += dp_b
	# 827.2、830.3、828.2、804.5。每份武装保留拥有者、进场回合、指示物和独立标识。
	var game := state if state else host.duel_state()
	var entered := game.current_turn if game else host.entered_turn
	host.attached_arms.append({"card":c,"ap":ap_b,"dp":dp_b,"identity":RefCounted.new(),
		"owner_id":owner if owner >= 0 else host.owner_id,"entered_turn":prior.entered_turn if prior else entered,
		"marks":prior.counter_list() if prior else []})
	if c.id == ArmorMagic.ID and prior:
		host.attached_arms.back()["armor_magic_identity"] = ArmorMagic.identity(prior)
	if game:
		game.refresh_print_effects()
		if host.is_destroyed(): M1Units.leave(game,host,game.graveyard[host.owner_id],null,true)
		game.check_arm_hosts(host.owner_id)

static func _equip_soul_arm_field(s: GameState, arm_unit: UnitInstance, host: UnitInstance) -> void:
	SoulArms._equip(s,arm_unit,host)

static func _soul_arm_hand_options(s: GameState, p: int, c: CardData) -> Dictionary:
	var opts := {}
	if not SoulArms.timing(s,p): return opts
	if s.used.has("soul_arm_%d" % p) or not s.hand[p].has(c): return opts
	if not s.boards[p].allows_unit(c): return opts
	if not s.can_pay_hand(p,c): return opts
	for host: UnitInstance in s.boards[p].face_up_units(true):
		if not Arms.can_equip(s,p,host,c) or not Arms.dedicated(host,c): continue
		var action := _equip_soul_arm_hand.bind(s,p,c,host)
		opts["专用武装结界 → %s (%s)" % [M1Units.label(p,host),c.arm_bonus_label()]] = preload("res://core/StoneRules.gd").Command.new(action).as_callable()
	return opts

static func _equip_soul_arm_hand(s: GameState, p: int, c: CardData, host: UnitInstance) -> void:
	if not SoulArms.timing(s,p): return
	if s.used.has("soul_arm_%d" % p) or not s.hand[p].has(c) or host.attached_arms.size() >= 2: return
	if not Arms.can_equip(s,p,host,c) or not Arms.dedicated(host,c): return
	if not s.can_pay_hand(p,c): return
	s.hand[p].erase(c)
	s.used["soul_arm_%d" % p] = true
	attach_arm(host,c,p,null,s)
	s.rule_action_resolved(p)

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
		if s.available_mana(p).count(Enums.Element.WATER) < 2: return {}
		var choices := FantasyEntry._magic_choices(s,p,false,true)
		if not choices.is_empty(): choices["不发动"] = func() -> void: pass
		return choices
	if s.mana_count(p,Enums.Element.WIND) < 2: return {}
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
	s.draw_batch(p,placed*2)
	return {}

static func _unit_label_pending(s: GameState, u: UnitInstance, keyword: String) -> bool:
	if not s.effect_chain or s.effect_chain.items.is_empty(): return false
	for item: Dictionary in s.effect_chain.items:
		if item.controller != u.owner_id or item.source_zone != "field": continue
		if item.source_unit and item.source_unit != u: continue
		if not item.source_unit and item.card != u.card_data: continue
		if keyword in str(item.get("label","")): return true
	return false

static func _zhao(s: GameState,u: UnitInstance,c: CardData) -> void:
	var p := u.owner_id
	var key := "zhao:%d" % u.get_instance_id()
	if u not in s.boards[p].face_up_units() or c not in s.graveyard[p] or int(s.used.get(key,0)) >= 7 or not s.can_move_grave(p,c,"deck",p): return
	s.used[key] = int(s.used.get(key,0)) + 1
	c = s.take_grave_entry({"owner":p,"index":s.graveyard[p].find(c),"card":c})
	if c.is_extra_deck:
		s.removed[p].append(c)
		s.queue_banish_trigger(p,c,"graveyard")
	else:
		s.deck[p].append(c)
		_more_attacks(s,u,true)

static func _more_attacks(s: GameState,u: UnitInstance,additional: bool) -> void:
	if u not in s.boards[u.owner_id].face_up_units(): return
	var n := u.get_max_attacks_per_turn()
	u.temporary_max_attacks_per_turn = n+1 if additional else maxi(n,2)
	u.has_attacked_this_turn = u.attacks_performed_this_turn >= u.get_max_attacks_per_turn()

static func _cao_choices(s: GameState,p: int,c: CardData) -> Dictionary:
	var out := {}
	if not s.has_priority(p) or c not in s.hand[p] or s.available_mana(p).count(Enums.Element.DARK) < 2: return out
	for shown: CardData in s.hand[p]:
		if shown == c or shown.variable_cost or shown.total_cost < 7 or "三国" not in shown.subtypes: continue
		for victim: int in [1-p,p]:
			if s.player_immune_to(victim,p): continue
			var title := "舍弃曹性 · 展示%s · %s受到3点物理伤害" % [shown.card_name,"对方" if victim != p else "自己"]
			out[title] = _cao.bind(s,p,c,shown,victim)
	return out

static func _cao(s: GameState,p: int,c: CardData,shown: CardData,victim: int) -> void:
	if shown not in s.hand[p] or not s.has_priority(p) or s.available_mana(p).count(Enums.Element.DARK) < 2: return
	if not s.discard_card(p,c): return
	var hp := s.player_hp[victim]
	s.apply_damage_to_player(victim,3,false,p)
	if s.player_hp[victim] < hp:
		s.used["silence%d" % victim] = true
		s.used["cao:%d" % victim] = true
