extends "res://tools/audit_priority_rules.gd"

## 不把出现操作或一次结算算作规则通过。每个印号从固定局面取一个可用动作。
func run() -> void:
	CardDatabase.initialize()
	var total := 0
	for card: CardData in CardDatabase.get_all_playable_cards():
		if "然后" not in card.effect_text: continue
		var rows := []
		for p in 2:
			seed(8264)
			rows.append(probe_then(card,p))
		print("THEN_ROW ",JSON.stringify({"id":card.id,"name":card.card_name,"seats":rows,"text":card.effect_text}))
		total += 1
	print("THEN_SCAN ",total)
	quit(0 if total > 0 else 2)

# 优先使用同一目标名称，防止换座后因选项顺序不同而比较了两个不同的决定。
func stable_label(opts: Dictionary) -> String:
	var labels := opts.keys()
	labels.sort()
	for key: String in labels:
		if "不发动" not in key and "放弃" not in key and "取消" not in key: return key
	return labels[0]

func probe_then(card: CardData,p: int) -> Dictionary:
	var s := state(p)
	s.current_turn = 8
	for side in 2:
		s.player_hp[side] = 20
		for id: String in ["M1-65","M1-98","M1-04"]:
			if card.id != id:
				s.hand[side].append(c(id))
				s.graveyard[side].append(c(id))
	unit(s,p,"M1-65",1)
	unit(s,1-p,"M1-04")
	unit(s,1-p,"M1-65",0,DEF)
	var source := ""
	var actor: UnitInstance
	var opts := {}
	var immediate := false
	match card.card_type:
		Enums.CardType.SPELL:
			source = "hand"
			s.hand[p].append(card)
			opts = Responses.options(s,p,true).get(card,{})
		Enums.CardType.CONTINUOUS_SPELL,Enums.CardType.FORMATION:
			if card.card_type == Enums.CardType.FORMATION:
				s.boards[p].deploy_formation(card)
				if s.boards[p].formation_slot != card: return {"status":"未布置"}
			elif not s.boards[p].add_magic(card): return {"status":"未布置"}
			for action: Dictionary in Responses.activated_effect_options(s,p,true):
				if action.card == card:
					source = action.source
					opts = action.options
					break
		Enums.CardType.BATTLE_SPIRIT,Enums.CardType.VEHICLE:
			actor = UnitInstance.new(card,p,0,ATK)
			if not s.boards[p].place_unit(actor,ATK,0) or actor not in s.boards[p].face_up_units(): return {"status":"未布置"}
			source = "field"
			opts = PrintDuel.activation_options(s,actor)
			if opts.is_empty() and "进场" in card.effect_text:
				source = "entry"
				immediate = true
				opts = PrintDuel.entry_options(s,actor)
	if opts.is_empty(): return {"status":"未见入口","zone":source}
	var label := stable_label(opts)
	var effect: Callable = opts[label]
	for i in 8:
		if not EffectChain.awaiting_targets(effect): break
		opts = EffectChain.additional_choices(effect)
		if opts.is_empty(): return {"status":"缺目标","label":label}
		label = stable_label(opts)
		effect = opts[label]
	var row := {"zone":source,"label":label}
	if not immediate and not EffectChain.is_immediate_rule(effect):
		if not s.queue_chain_effect(p,card,source,label,effect,false,actor):
			row.status = "未入链"
			return row
		s.pass_response_priority(s.response_player)
		if not s.pass_response_priority(s.response_player):
			row.status = "等待让过"
			return row
		effect = s.pop_chain_effect().effect
		row.status = "连锁"
	else: row.status = "立即"
	opts = PrintDuel.resolve(effect)
	var decisions := []
	for i in 10:
		if opts.is_empty(): break
		# 记录后续自动选择，避免把换座后默认目标不同当成结算差异。
		decisions.append(opts.keys()[0])
		opts = PrintDuel.resolve(opts.values()[0])
	row.steps = decisions
	if not opts.is_empty(): row.status = "仍需选择"
	elif row.status == "连锁":
		s.complete_chain_card()
		s.finish_chain_resolution()
	row.hp = [s.player_hp[p],s.player_hp[1-p]]
	row.hand = [s.hand[p].size(),s.hand[1-p].size()]
	row.grave = [s.graveyard[p].size(),s.graveyard[1-p].size()]
	row.pending = s.pending_leave_triggers.size()
	return row
