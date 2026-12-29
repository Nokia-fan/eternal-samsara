extends "res://tools/audit_priority_rules.gd"

## 白皮书 601、804、913。手动诊断未修复的实卡差异，返回非零表示仍有异常。
const Shift := preload("res://core/PrintShift.gd")
const FIRE := Enums.Element.FIRE
const ANY := Enums.Element.NEUTRAL
const MAGIC := Enums.CardType.CONTINUOUS_SPELL
const Enchants := preload("res://core/M23Enchants.gd")
const FieldMagic := preload("res://core/FieldMagic.gd")

func run() -> void:
	CardDatabase.initialize()
	seed(913)
	for p in 2:
		basic(p)
		windows(p)
		inheritance(p)
		examples(p)
		exceptions(p)
	await buttons()
	print("实卡检查 %d 项，通过 %d 项，差异 %d 项" % [checked,checked-failed,failed])
	var gaps := catalog()
	quit(1 if failed or gaps or checked < 130 else 0)

func prepare(p: int, previous: String, incoming: String, active: int = -1) -> GameState:
	var s := state(p if active < 0 else active)
	s.hand[p] = [c(incoming)]
	if c(previous).card_type == MAGIC:
		if Enchants.blade(c(previous)):
			var wielder := unit(s,p,"M1-21")
			assert(Enchants.fits(s,p,c(previous),wielder))
			Enchants.attach(s,p,c(previous),wielder)
		else:
			assert(s.boards[p].place_magic(c(previous),0))
	else:
		unit(s,p,previous)
	return s

func enchantment_on(s: GameState,p: int,card: CardData,host: UnitInstance) -> bool:
	for item: Dictionary in FieldMagic.entries(s,p,false):
		if item.card != card: continue
		if item.zone == "enchant" and item.host == host: return true
		if item.zone == "magic" and s.boards[p].shield_targets.get(item.index) == host: return true
	return false

func shifted_card_on_field(s: GameState,p: int,card: CardData) -> bool:
	var board := s.boards[p]
	if Enchants.blade(card):
		return enchantment_on(s,p,card,board.attack_slots[0])
	if card.card_type == MAGIC: return board.magic_slots[0] == card
	return board.attack_slots[0] != null and board.attack_slots[0].card_data == card

# 行动菜单和响应菜单走各自的实际入口。响应必须是手牌的立即规则。
func menu(s: GameState,p: int,card: CardData) -> Dictionary:
	if s.response_player < 0: return Shift.choices(s,p,card)
	for entry: Dictionary in Responses.activated_effect_options(s,p):
		if entry.source == "hand" and entry.card == card and entry.get("immediate",false) and "变幻" in entry.label:
			return entry.options
	return {}

func apply_one(opts: Dictionary) -> Dictionary:
	assert(opts.size() == 1,str(opts.keys()))
	return PrintDuel.resolve(opts.values()[0])

func basic(p: int) -> void:
	var s := prepare(p,"M1-12","M1-13")
	var old: UnitInstance = s.boards[p].attack_slots[0]
	var incoming := c("M1-13")
	s.mana_zone[p] = [FIRE,FIRE,ANY]
	check(p,"少一费",menu(s,p,incoming).is_empty(),s.mana_zone[p])
	s.mana_zone[p] = [FIRE,ANY,ANY,ANY]
	check(p,"少一火",menu(s,p,incoming).is_empty(),s.mana_zone[p])
	s.mana_zone[p] = [FIRE,FIRE,ANY,ANY]
	unit(s,p,"M1-04",1)
	unit(s,p,"M1-08",2)
	old.record_attack()
	old.take_damage(2)
	var opts := menu(s,p,incoming)
	var mana := s.mana_zone[p].duplicate()
	var direct := opts.size() == 1 and EffectChain.is_immediate_rule(opts.values()[0])
	if direct: apply_one(opts)
	var now: UnitInstance = s.boards[p].attack_slots[0]
	check(p,"满攻击区按变幻费用原位替换",now.card_data == incoming and s.hand[p] == [old.card_data] and s.mana_zone[p] == mana,opts.keys())
	check(p,"立即结算并保留优先权",direct and s.has_priority(p) and s.effect_chain.items.is_empty() and not s.spirit_used(p),s.response_player)
	check(p,"伤害与已攻击状态",now != old and now.max_dp-now.current_dp == 2 and now.attacks_performed_this_turn == 1 and not now.can_attack(),now.current_dp)
	check(p,"本回合不能变回",s.shift_used(p) and menu(s,p,old.card_data).is_empty(),s.shift_used(p))
	TurnSteps.end_turn(s)
	if not s.has_priority(p): s.pass_response_priority(1-p)
	check(p,"下一回合抽牌前恢复",not s.shift_used(p) and menu(s,p,old.card_data).size() == 1,s.current_phase)
	for mode: String in ["同名不同版","名称不符","对方战魂","埋伏","不可移动","未获优先权"]:
		var id := "G1-69" if mode == "同名不同版" else "M1-13"
		var host := "PN-04" if mode == "同名不同版" else ("M1-08" if mode == "名称不符" else "M1-12")
		s = state(1-p if mode == "未获优先权" else p)
		s.hand[p] = [c(id)]
		var u := unit(s,1-p if mode == "对方战魂" else p,host)
		if mode == "埋伏": u.face_down = true
		if mode == "不可移动": u.cannot_be_moved_by_card_effect_this_turn = true
		opts = menu(s,p,c(id))
		check(p,mode,opts.is_empty() and not s.shift_used(p),opts.keys())
	s = prepare(p,"M1-75","G2-104")
	unit(s,p,"M1-77",1,DEF)
	opts = menu(s,p,c("G2-104"))
	check(p,"飞断与苍雷两个目标",opts.size() == 2 and "攻击区" in str(opts.keys()) and "防守区" in str(opts.keys()),opts.keys())
	s = prepare(p,"G1-57","M1-91")
	var before := s.deck[p].size()
	apply_one(menu(s,p,c("M1-91")))
	check(p,"潜藏烈爪变幻抽一",s.deck[p].size() == before-1 and s.hand[p] == [c("G1-57"),c("M1-04")],s.hand[p].size())

func windows(p: int) -> void:
	for phase: String in ["回合开始","回合结束","战斗"]:
		var s := prepare(p,"M1-12","M1-13",1-p)
		s.hand[1-p] = [c("M1-13")]
		var attacker := unit(s,1-p,"M1-12")
		match phase:
			"回合开始": s.start_turn()
			"回合结束": s.next_turn()
			"战斗":
				s.current_phase = Enums.Phase.COMBAT_SUB
				s.pending_combat = {"attacker":attacker,"defender":s.boards[p].attack_slots[0]}
				assert(s.begin_priority_window(1-p))
		assert(s.has_priority(1-p))
		s.pass_response_priority(1-p)
		var opts := menu(s,p,c("M1-13"))
		if opts.size() == 1: apply_one(opts)
		var ok := s.has_priority(p) and s.effect_chain.consecutive_passes == 0 and s.shift_used(p) and not s.shift_used(1-p)
		ok = ok and s.boards[p].attack_slots[0].card_data == c("M1-13") and s.hand[p] == [c("M1-12")]
		check(p,phase+"对方回合响应并重置让过",ok,opts.size())
		s.pass_response_priority(p)
		opts = menu(s,1-p,c("M1-13"))
		if opts.size() == 1: apply_one(opts)
		ok = s.shift_used(p) and s.shift_used(1-p) and s.has_priority(1-p)
		if phase == "战斗": ok = ok and s.pending_combat.attacker == s.boards[1-p].attack_slots[0] and s.pending_combat.defender == s.boards[p].attack_slots[0]
		check(p,phase+"双方独立次数及战斗对象",ok,opts.size())

func inheritance(p: int) -> void:
	# 804.4 通过真实展示效果赋予的防守和防守区攻击资格。
	var s := prepare(p,"M3-15","M3-03")
	var target: UnitInstance = s.boards[p].attack_slots[0]
	for reveal: String in ["M1-49","M1-63"]:
		s.hand[p].append(c(reveal))
		apply_one(PrintDuel._shown_card_rules(s,p,c(reveal)))
	assert(target.can_defend() and target.temporary_attack_from_defense)
	apply_one(menu(s,p,c("M3-03")))
	var current: UnitInstance = s.boards[p].attack_slots[0]
	check(p,"熊猫武侠继承防守和防守区攻击",current != target and current.can_defend() and current.temporary_attack_from_defense,[current.can_defend(),current.temporary_attack_from_defense])
	# 古风仙子救援成功后换形态，已登记的结束移出应继续生效。
	s = prepare(p,"M14-29","M3-73")
	target = s.boards[p].attack_slots[0]
	s.hand[p].append(c("P2-03"))
	target.take_damage(20)
	s.leave_field(target,s.graveyard[p],unit(s,1-p,"M1-04"))
	var options := PrintDuel.leave_trigger_options(s)
	var follow := PrintDuel.resolve(options[PrintDuel.placement_label(c("P2-03"),DEF,2)])
	if not follow.is_empty(): PrintDuel.resolve(follow.values()[0])
	assert(target.current_dp == target.max_dp and s.used.has("banish_at_end_%d" % target.get_instance_id()))
	apply_one(menu(s,p,c("M3-73")))
	assert(s.boards[p].attack_slots[0].card_data == c("M3-73"))
	s.next_turn()
	s.pass_response_priority(p)
	s.pass_response_priority(1-p)
	# 梦境刺客被移出后可选择回场。先查移出本身，不替玩家选择后续规则效果。
	check(p,"艾伦变幻后仍在回合结束移出",c("M3-73") in s.removed[p] and c("M14-29") in s.hand[p],s.removed[p].size())
	# 804.6 两版罗尼亚都具备神眷。结界仍合法且只加一次。
	s = prepare(p,"M2-53","M1-93")
	s.hand[p].append(c("M2-93"))
	assert(queue(s,p,"M2-93",play(s,p,"M2-93")))
	settle(s)
	var board := s.boards[p]
	assert(enchantment_on(s,p,c("M2-93"),board.attack_slots[0]))
	apply_one(menu(s,p,c("M1-93")))
	current = board.attack_slots[0]
	var kept := current.card_data == c("M1-93") and enchantment_on(s,p,c("M2-93"),current)
	check(p,"罗尼亚继承神键盾及一次加成",kept and current.max_dp == current.card_data.defense_power+1 and c("M2-93") not in s.graveyard[p],board.magic_count())
	# 804.3 降低防御力后，继承的伤害足以破坏新形态。
	s = prepare(p,"G1-57","M1-91")
	target = s.boards[p].attack_slots[0]
	target.take_damage(2)
	assert(not target.is_destroyed())
	apply_one(menu(s,p,c("M1-91")))
	check(p,"继承致死伤害",s.shift_used(p) and c("M1-91") in s.graveyard[p] and c("G1-57") in s.hand[p],s.graveyard[p].size())

func examples(p: int) -> void:
	# 分别验证同一对手牌和场上牌在己方行动、对方自由时机的实际入口。
	for pair: Array in [
		["M3-73","G1-69"],["M3-73","PN-04"],["M3-73","M5-72"],["M3-73","M14-29"],
		["S12-C02","AS-106"],["M8-30","M8-29"],["M1-29","G2-23"],
		["M3-116","M3-104"],["M7-74","M9-84"],["M7-74","M8-72"],
		["M8-69","M8-72"],["M8-72","M8-69"],["M1-20","M5-29"]]:
		var incoming := c(pair[1])
		var label := "%s → %s" % pair
		for response: bool in [false,true]:
			var s := prepare(p,pair[0],pair[1],1-p if response else p)
			if incoming.id == "M5-29":
				assert(menu(s,p,incoming).is_empty())
				assert(s.boards[p].place_magic(c("GT-125"),0))
				label = "黄道之环赋予变幻"
			if response: assert(s.begin_priority_window(p))
			var opts := menu(s,p,incoming)
			var magic := incoming.card_type == MAGIC
			if magic: s.deck[p].append(c(pair[0]))
			var follow: Dictionary = apply_one(opts) if opts.size() == 1 else {}
			var ok := shifted_card_on_field(s,p,incoming) and s.hand[p] == [c(pair[0])] and s.has_priority(p) and s.shift_used(p)
			check(p,label+(" 对方回合" if response else " 己方行动"),ok,opts.size())
			if ok and incoming.id in ["M8-69","M8-72"]:
				check(p,label+" 变幻不触发使用进场检索",follow.is_empty(),follow.keys())

# 独立于 PrintShift 的卡表抽样。每个首行明示费用的标记选一个同类、异名目标，
# 分别在两侧检查行动入口、交换和优先权。附加效果由专项局面单独验证。
func catalog() -> int:
	var db := {}
	for printed: CardData in CardDatabase.get_all_playable_cards():
		db[printed.id] = c(printed.id)
	var cards := db.values()
	cards.sort_custom(func(a: CardData,b: CardData) -> bool: return a.id < b.id)
	var marker := RegEx.new()
	assert(marker.compile("((?:\\[[火水风地光暗无]\\d+\\]|[火水风地光暗无]\\d+|\\d+[火水风地光暗无])*)变幻[「『【]([^」』】]+)[」』】]") == OK)
	var totals := {}
	var gaps := 0
	var need_cost := PackedStringArray()
	var need_target := PackedStringArray()
	for card: CardData in cards:
		var header := card.effect_text.get_slice("\n",0)
		if not "变幻" in header: continue
		for word: String in ["得到","获得","以下效果","触发","起动","自动","规则"]:
			header = header.get_slice(word,0)
		for match_text: RegExMatch in marker.search_all(header):
			var text := match_text.get_string(2)
			var key := card.id+"·"+text
			var host := counterpart(cards,card,text)
			if not host:
				need_target.append(key)
				continue
			if match_text.get_string(1).is_empty():
				need_cost.append(key)
				continue
			var kind: String = ["战魂","载具","魔法"][2 if card.card_type == MAGIC else card.card_type]
			if not totals.has(kind): totals[kind] = {"检查":0,"有入口":0,"交换成功":0}
			totals[kind]["检查"] += 1
			var missing := PackedInt32Array()
			var incomplete := PackedInt32Array()
			for p in 2:
				var s := prepare(p,host.id,card.id)
				# 用充足的各属性法力排除费用干扰，精确门槛另测。
				for stone: CardData in s.stones[p].duplicate(): s.add_stone(p,stone)
				var from_removed := card.id in ["M9-33","SP-54"]
				if from_removed:
					s.hand[p].clear()
					s.removed[p].append(card)
				var opts := PrintDuel.zone_activation_options(s,p,card,"removed") if from_removed else menu(s,p,card)
				if opts.is_empty():
					missing.append(p)
					continue
				var mana := s.mana_zone[p].duplicate()
				apply_one(opts)
				var placed := shifted_card_on_field(s,p,card)
				var returned := s.removed[p] if from_removed or host.is_extra_deck else s.hand[p]
				var source := s.removed[p] if from_removed else s.hand[p]
				if not placed or host not in returned or card in source or not s.shift_used(p) or not s.has_priority(p) or mana != s.mana_zone[p]:
					incomplete.append(p)
			if missing.is_empty():
				totals[kind]["有入口"] += 1
				if incomplete.is_empty():
					totals[kind]["交换成功"] += 1
				else:
					gaps += 1
					print("交换异常 ",key," ← ",host.id," 座位 ",incomplete)
			else:
				gaps += 1
				print("未获入口 ",kind," ",key," ← ",host.id," 座位 ",missing)
	print("卡表 ",db.size()," 个卡号，按标记统计 ",totals)
	print("待核费用 ",need_cost.size()," ",", ".join(need_cost))
	print("缺少目标 ",need_target.size()," ",", ".join(need_target))
	assert(totals.size() == 3 and totals["战魂"]["检查"] >= 276)
	return gaps

func counterpart(cards: Array,card: CardData,text: String) -> CardData:
	# 固定昼夜和魔剑的不同形态，避免抽到同名异版或仅碰巧带有单字的魔法。
	if card.card_type == MAGIC:
		match text:
			"夜": return c("M8-72")
			"昼": return c("M8-69")
			"古尔达雷": return c("M3-104" if "骨" in card.card_name else "M3-116")
	for candidate: CardData in cards:
		if candidate.card_type != card.card_type or candidate.card_name == card.card_name or text not in candidate.card_name: continue
		if card.card_type != MAGIC:
			var u := UnitInstance.new(candidate)
			if u.is_destroyed() or u.blocks_effect_move(): continue
		return candidate
	return null

func exceptions(p: int) -> void:
	# 924.3 旧形态来自额外构筑，应改为移出游戏。检查两张牌的最终位置。
	for id: String in ["M9-33","SP-54"]:
		var emperor := prepare(p,id,"M9-32")
		var actions := menu(emperor,p,c("M9-32"))
		if actions.size() == 1: apply_one(actions)
		var field: UnitInstance = emperor.boards[p].attack_slots[0]
		var ok_shift: bool = field and field.card_data == c("M9-32") and emperor.removed[p] == [c(id)] and emperor.hand[p].is_empty() and emperor.shift_used(p)
		check(p,id+" → M9-32 旧形态改为移出",ok_shift,["战区有牌",field != null,"新卡仍在手",c("M9-32") in emperor.hand[p],"旧卡移出",c(id) in emperor.removed[p],"消耗次数",emperor.shift_used(p)])
	# DF-65 原图是三暗两无变幻，且不受每回合一次的限制。单测首次与第二次入口。
	for already_shifted: bool in [false,true]:
		var s := prepare(p,"S12-C02","DF-65")
		if already_shifted:
			unit(s,p,"M1-12",1)
			s.hand[p].append(c("M1-13"))
			apply_one(menu(s,p,c("M1-13")))
			assert(s.shift_used(p))
		var opts := menu(s,p,c("DF-65"))
		check(p,"DF-65 迪亚比露"+(" 已变幻一次" if already_shifted else " 首次变幻"),opts.size() == 1,opts.size())
	# 隐藏机能的持续加次数与变幻自身的例外不同。预置已完成的炎空结界。
	var extra := prepare(p,"M1-12","M1-13")
	var host := unit(extra,p,"AS-12",1)
	assert(extra.boards[p].place_magic(c("MR-65"),0))
	extra.boards[p].shield_targets[0] = host
	apply_one(menu(extra,p,c("M1-13")))
	var second := menu(extra,p,c("M1-12"))
	if second.size() == 1: apply_one(second)
	var ok: bool = second.size() == 1 and extra.boards[p].attack_slots[0].card_data == c("M1-12") and menu(extra,p,c("M1-13")).is_empty()
	check(p,"隐藏机能允许第二次变幻",ok,second.size())

# 使用正式对局场景检查手牌选中后的按钮，避免仅验证后台菜单。
func buttons() -> void:
	var arena := load("res://scenes/DuelArena.tscn").instantiate() as DuelArena
	root.add_child(arena)
	TurnSteps.keep_opening(arena)
	await process_frame
	arena.ai_opponent_toggle.button_pressed = false
	for pair: Array in [["M3-73","PN-04"],["M3-73","M5-72"],["M1-29","G2-23"],["M3-73","G1-69"]]:
		var s := prepare(0,pair[0],pair[1])
		arena.game_state = s
		arena._refresh_ui()
		await process_frame
		arena._on_hand_card_selected(arena.hand_container.get_child(0))
		var button := arena.btn_direct_attack
		var available: bool = button.is_visible_in_tree() and not button.disabled and button.text == "变幻"
		check(0,pair[1]+" 实际变幻按钮",available,button.text if button.is_visible_in_tree() else "不可见")
		if available and pair[1] == "G1-69":
			button.pressed.emit()
			await process_frame
			var picker := arena.get_node_or_null("EffectPicker")
			var choice: Button
			if picker:
				for node: Node in picker.find_children("*","Button",true,false):
					var option := node as Button
					if option.is_visible_in_tree() and not option.disabled and "梦境刺客" in option.text:
						choice = option
						break
			check(0,"G1-69 变幻目标可选",choice != null,"梦境刺客" if choice else "缺少可选目标")
			if not choice: continue
			choice.pressed.emit()
			check(0,"G1-69 点击确认交换",s.boards[0].attack_slots[0].card_data == c("G1-69") and s.hand[0] == [c("M3-73")],s.hand[0].size())
	arena.queue_free()
	await process_frame
