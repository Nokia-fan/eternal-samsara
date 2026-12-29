extends "res://tools/audit_priority_rules.gd"

## 只统计能观察到的实卡入口。同一条效果两边都没有选项时，不能推断其可用。
const Runtime := preload("res://core/CardEffectRuntime.gd")
const Denial := preload("res://core/M23Denial.gd")
var direction := RegEx.new()

func run() -> void:
	CardDatabase.initialize()
	seed(1907)
	assert(direction.compile("只[能可]在?(我方|对方)(?:的)?回合(?:中|内)?(使用|起动|启动|发动|触发)?") == OK)
	for verb: String in ["起动","使用","启动","发动","触发"]:
		for own: bool in [true,false]:
			var line := "此效果只能在%s回合中%s。" % ["我方" if own else "对方",verb]
			assert(Runtime.allows_turn_text(line,own) and not Runtime.allows_turn_text(line,not own))
	assert(Runtime.allows_turn_text("此效果一回合只能使用一次。",false))
	# 除实际操作外，保留四张牌的卡文时机检查。
	for id: String in ["M4-68","ST3-08","FH-81","SX-02"]:
		for p in 2:
			assert(Runtime.permits_timing(state(p),p,c(id),"ACTIVATE",0),id)
			assert(not Runtime.permits_timing(state(1-p),p,c(id),"ACTIVATE",0),id)
	# 石矶娘娘的第二条起动不受第一条的限制。
	for side in 2:
		var active := state(1-side)
		assert(active.begin_priority_window(side))
		active.hand[side] = [c("M1-98")]
		var actor := unit(active,side,"KS-42")
		var menu := PrintDuel.activation_options(active,actor)
		assert(not menu.is_empty() and "卡组检索" not in str(menu.keys()))
	var totals := {}
	# L023 删去了旧转录的“只能在我方回合使用”。单独验两方回合的使用及放置进场。
	var yuji := c("MR-53")
	assert(not direction.search(yuji.effect_text))
	for side in 2:
		for active in 2:
			var test := state(active)
			test.deck[side] = [c("M1-90")]
			var hero := unit(test,side,"MR-53")
			assert(not PrintDuel.entry_options(test,hero,true).is_empty())
			assert(PrintDuel.entry_options(test,hero,false).is_empty())
	print("通过 MR-53 触发 调整后两方回合均检查使用进场 太平仙道—于吉")
	totals["通过"] = 1
	var seen := {}
	for printed: CardData in CardDatabase.get_all_playable_cards():
		if seen.has(printed.id): continue
		seen[printed.id] = true
		var card := c(printed.id)
		var index := -1
		var activations := []
		for line: String in card.effect_text.split("\n"):
			if line.begins_with("起动") or line.begins_with("瞬间 起动") or line.begins_with("启动") or "（起动" in line or "(起动" in line: activations.append(line)
		for line: String in card.effect_text.split("\n"):
			if line in activations: index += 1
			var match_text := direction.search(line)
			if not match_text: continue
			var own := match_text.get_string(1) == "我方"
			var kind := "其他"
			if "此卡只能在" in line: kind = "施放"
			elif line in activations: kind = "起动"
			elif line.begins_with("规则"): kind = "规则"
			elif line.begins_with("触发"): kind = "触发"
			assert(Runtime.allows_turn_text(line,own) and not Runtime.allows_turn_text(line,not own))
			var result := "通过"
			var example := ""
			for p in 2:
				var allowed := probe(card,p,own,kind,index,activations.size())
				var denied := probe(card,p,not own,kind,index,activations.size())
				if not denied.is_empty():
					result = "越界"
					example = str(denied.keys()).left(40)
				elif allowed.is_empty() and result != "越界": result = "待测"
			print("%s %s %s %s %s %s" % [result,card.id,kind,match_text.get_string(),card.card_name,example])
			totals[result] = int(totals.get(result,0))+1
	print("回合检查 ",totals)
	quit(1 if totals.has("越界") or int(totals.get("通过",0)) < 170 else 0)

func probe(card: CardData,p: int,own: bool,kind: String,index: int,count: int) -> Dictionary:
	var s := state(p if own else 1-p)
	var q := 1-p
	s.hand[p] = [card,c("M1-04"),c("M1-98"),c("M1-08"),c("P1-02")]
	s.hand[q] = [c("M1-04")]
	s.graveyard[p] = [c("M1-98"),c("M1-04"),c("M1-45"),c("M1-15")]
	s.deck[p].append(c("M12-08"))
	s.graveyard[p].append(c("M1-23"))
	s.graveyard[q].append(c("M1-04"))
	s.add_stone(p,c("M1-34"))
	s.add_stone(p,c("MS-DARK"))
	s.add_stone(p,c("MS-DARK"))
	s.add_stone(p,c("MS-LIGHT"))
	s.player_hp[p] = 5
	unit(s,p,"M1-04",1).take_damage(1)
	unit(s,q,"M1-08",1).take_damage(1)
	if not own: assert(s.begin_priority_window(p))
	if kind == "施放":
		if card.card_type not in [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL]: return {}
		return play(s,p,card.id)
	if kind == "规则":
		if card.id in ["AS-53","GT-104"]: s.graveyard[p].append_array([c("AS-59"),c("M1-13")])
		if card.id == "QX-37":
			for slot in 3: unit(s,p,card.id,slot,DEF)
		var rules := PrintDuel.zone_activation_options(s,p,card,"hand")
		s.hand[p].erase(card)
		s.graveyard[p].append(card)
		rules.merge(PrintDuel.zone_activation_options(s,p,card,"graveyard"))
		return rules
	if card.id == "FH-105":
		s.hand[p].erase(card)
		s.add_stone(p,card)
		return PrintDuel.stone_options(s,p,s.stones[p].size()-1)
	if card.id in preload("res://core/PrintTimedMagic.gd").HATCH: unit(s,p,"AS-09",2)
	if card.id == "M12-78": s.hand[p].append(c("DF-71"))
	if card.id == "MR-80":
		s.curse_counters[p] = 2
		s.graveyard[p].append(c("MR-31"))
	if card.card_type == Enums.CardType.FORMATION:
		var field := state(p if own else q)
		formation_setup(field,p,card)
		field.boards[p].deploy_formation(card)
		if not own: assert(field.begin_priority_window(p))
		return PrintDuel.zone_activation_options(field,p,card,"formation")
	if card.card_type in [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL]:
		if kind != "起动" or not s.boards[p].add_magic(card): return {}
		return isolate(Runtime.magic_activation_options(s,p,0,card),card,index,count)
	if card.defense_power <= 0: return {}
	if card.id == "DF-22": unit(s,p,"M1-22",2)
	if card.id in PrintDuel.TurnUnits.GRAVE_ENCHANTS:
		s.graveyard[p].append(c(PrintDuel.TurnUnits.GRAVE_ENCHANTS[card.id]))
	if card.id == "FH-62": s.graveyard[p].append(c("FH-61"))
	if card.id == "ST2-17": s.hand[p].append(c("AS-04"))
	if card.id == "FH-22": s.hand[p].append(c("M1-27"))
	if card.id == "ST2-14":
		s.hand[p].append(c("QX-69"))
		assert(queue(s,p,"QX-69",play(s,p,"QX-69")))
		assert(not s.pass_response_priority(q))
	var u := unit(s,p,card.id)
	if card.id == "SX-02": u.horn_counters = 1
	if card.id == "MR-18":
		u.mounted_spirits.append(c("FH-112"))
		var enemy: UnitInstance = s.boards[q].attack_slots[1]
		s.current_phase = Enums.Phase.COMBAT_SUB
		if own: assert(s.begin_priority_window(p))
		s.pending_combat = {"attacker":u if own else enemy,"defender":enemy if own else u,"kind":ATTACK,"slot":1 if own else 0}
	if kind == "触发":
		if card.id in ["FH-51","KS-36"]:
			var foe: UnitInstance = s.boards[q].attack_slots[1]
			var attack := u if own else foe
			var pre := CombatResolver.preview_attack(s,attack,ATTACK,1 if own else 0)
			if not pre.success: return {}
			var works: bool = pre.counter_damage_to_attacker == 0 if card.id == "FH-51" else pre.counter_damage_to_attacker == 5
			return {"交战触发":true} if works else {}
		if "进场时" in card.effect_text: return PrintDuel.entry_options(s,u)
		return {}
	if kind != "起动": return {}
	var opts := PrintDuel.activation_options(s,u)
	# 庞统探测时，原来的「计」卡仍在连锁上。采样完释放该链保存的回调。
	if card.id == "ST2-14": s.finish_chain_resolution()
	for title: String in opts.keys():
		if title.begins_with("搭载") or title.begins_with("解放") or title.begins_with("结界武装"): opts.erase(title)
	return isolate(opts,card,index,count)

func isolate(opts: Dictionary,card: CardData,index: int,count: int) -> Dictionary:
	if card.id in ["DF-10","GT-11","DF-22"]:
		var prefix := "人鱼 · " if card.id == "DF-22" else "棋魂 · "
		var given := {}
		for name: String in opts:
			if name.begins_with(prefix): given[name] = opts[name]
		return given
	if card.id == "AS-107":
		var limited := {}
		for name: String in opts:
			if "不能使用魔法" in name: limited[name] = opts[name]
		return limited
	if count <= 1: return opts
	var selected := {}
	var rules := Runtime.rules_for_trigger(card,"ACTIVATE")
	for label: String in opts:
		var command: Callable = opts[label]
		# 反制系统把魔法来源记在外层，起动编号仍由内层命令提供。
		if command.get_object() is Denial.SlotCommand:
			command = command.get_object().command
		var args: Array = command.get_bound_arguments()
		if args.is_empty() or not args.back() is String: continue
		var idx := int(str(args.back()).get_slice("_",str(args.back()).count("_")))
		if idx >= rules.size(): continue
		if (idx if rules.size() == count else 1 if card.id == "MR-97" else 0) == index: selected[label] = opts[label]
	return selected
