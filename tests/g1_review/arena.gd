extends "res://tests/test_feedback_ui.gd"

## 除开局和布置局面外，所有对战动作均通过原有测试的 press() 投递视口事件。
const Fix := preload("res://tests/g1_review/fixture.gd")
var touch_mode := OS.get_environment("G1_TOUCH") == "1"
var auto_skip := OS.get_environment("G1_AUTO") == "1"
var save_frames := DisplayServer.get_name() != "headless" and OS.get_environment("G1_FRAMES") != "0"
var case_id := ""
var target := ""
var prefer := ""
var answers := 0
var trace: Dictionary = {}
var counts: Dictionary = {}
var scene_resource := preload("res://scenes/DuelArena.tscn")

func run() -> void:
	CardDatabase.initialize()
	GameSettings.set_val("auto_pass_empty",false,false)
	GameSettings.set_val("mana_rule_mode","free_mana",false)
	var only := OS.get_environment("G1_ONLY").split(",",false)
	var total := 0
	for row: PackedStringArray in Fix.rows("scenarios"):
		case_id = row[0]
		if not only.is_empty() and case_id not in only: continue
		target = case_id.get_slice(".",0)
		prefer = row[3]
		answers = 0
		counts.clear()
		seed(122700+int(target.left(2)))
		GameSettings.set_val("auto_pass_empty",false,false)
		arena = scene_resource.instantiate()
		root.add_child(arena)
		await frame()
		TurnSteps.keep_opening(arena)
		await frame()
		GameSettings.set_val("auto_pass_empty",auto_skip,false)
		var s := Fix.scene(target,row[1])
		arena.game_state = s
		arena.ai_opponent_toggle.button_pressed = false
		arena.log_text.clear()
		arena._refresh_ui()
		await create_timer(0.5).timeout
		trace = {"trial":case_id,"id":target,"aim":row[4],"before":Fix.state(s),
			"input":"touch" if touch_mode else "mouse","size":[root.size.x,root.size.y],
			"driver":DisplayServer.get_name(),"steps":[],"menus":[],"issues":[],"auto":auto_skip,
			"hud":[],"inspected":[],"hits":[],
			"shots":[],"moments":[],"readout":[]}
		for move: String in row[2].split(" ",false):
			await action(move)
			await resolve_windows()
			await create_timer(0.55).timeout
			if find_panel("EffectPicker") or find_panel("InstantResponse"): await resolve_windows()
			trace.moments.append(Fix.state(s))
			trace.hud.append(read_hud())
			if trace.moments.size() < row[2].split(" ",false).size(): await photo("mid","第一次操作后")
		await photo("end","本局结果")
		trace.after = Fix.state(s)
		trace.resolving = s.effect_chain.is_resolving
		trace.windows_open = arena.effect_choice_open or arena.response_window_running
		trace.log = arena.log_text.get_parsed_text().strip_edges()
		trace.hp_text = [arena.p0_hp_label.text,arena.p1_hp_label.text]
		for slot: BoardSlot in arena.p0_atk_slots+arena.p0_def_slots+arena.p1_atk_slots+arena.p1_def_slots:
			if slot.occupying_unit:
				trace.readout.append([slot.slot_owner_id,slot.occupying_unit.card_data.id,slot.stats_label.text])
		Fix.dump("ui-"+case_id,trace)
		print("G1 UI ",case_id," • ",trace.steps," • ",trace.issues)
		total += 1
		arena.queue_free()
		await frame()
	assert(total > 0)
	print("G1_UI_COMPLETE ",total)
	quit(0)

func read_hud() -> Dictionary:
	var slots := []
	for slot: BoardSlot in arena.p0_atk_slots+arena.p0_def_slots+arena.p1_atk_slots+arena.p1_def_slots:
		if slot.occupying_unit:
			slots.append({"p":slot.slot_owner_id,"id":slot.occupying_unit.card_data.id,
				"zone":("攻" if slot.zone_type==ATK else "防")+str(slot.slot_index+1),
				"ap":slot.badge.power,"dp":slot.badge.defense,
				"visible":slot.badge.is_visible_in_tree(),"art":slot.art.texture!=null})
	return {"hp":[arena.p0_hp_label.text,arena.p1_hp_label.text],"board":slots,
		"hands":arena.hand_container.get_child_count(),"turn":arena.turn_label.text}

func inspect_selection() -> void:
	if not arena.inspected_card: return
	trace.inspected.append({"id":arena.inspected_card.id,"text":arena.details.get_parsed_text().strip_edges(),
		"art":arena.preview.texture!=null, "commands":labels(available(arena.activation_panel))})

func photo(key: String, title: String) -> void:
	# 同一用例同一时点仅保留首张。两次攻击保留中场及结尾。
	if counts.has(key): return
	counts[key] = true
	await create_timer(0.22).timeout
	if not save_frames: return
	await RenderingServer.frame_post_draw
	var filename := "G1-"+case_id+"-"+key+".webp"
	var img := root.get_texture().get_image()
	var result := img.save_webp(OS.get_environment("G1_OUT").path_join("shots").path_join(filename),true,0.90)
	assert(result == OK)
	trace.shots.append([filename,title])

func find_panel(key: String) -> Control:
	for node: Node in arena.get_children():
		# 同帧销毁第一层菜单并创建下一层时，Godot 会自动改名。
		var follow: bool = key == "EffectPicker" and node is ColorRect and node.z_index == 32 and arena.effect_choice_open
		if (node.name == key or follow) and node is Control and not node.is_queued_for_deletion() and node.is_visible_in_tree():
			return node as Control
	return null

func available(parent: Node) -> Array[Button]:
	var result: Array[Button] = []
	if parent:
		for b: Button in parent.find_children("*","Button",true,false):
			if b.is_visible_in_tree() and not b.is_queued_for_deletion() and not b.disabled:
				result.append(b)
	return result

func labels(options: Array[Button]) -> Array[String]:
	var result: Array[String] = []
	for b: Button in options:
		result.append(b.text.replace("\n"," · ").strip_edges())
	return result

func pick(options: Array[Button], part: String) -> Button:
	if part.is_empty(): return null
	for b: Button in options:
		if part in b.text and "查看原因" not in b.text: return b
	return null

func click(control: Control, title: String) -> void:
	if not control or not control.is_visible_in_tree() or control.is_queued_for_deletion():
		trace.issues.append(title+" 没有可见控件")
		return
	if control is BaseButton and control.disabled:
		trace.issues.append(title+" 按钮禁用")
		return
	var parent := control.get_parent()
	while parent and parent != arena:
		if parent is ScrollContainer:
			parent.ensure_control_visible(control)
			await frame()
		parent = parent.get_parent()
	trace.steps.append(title)
	var rect := control.get_global_rect()
	var in_view := root.get_visible_rect().has_point(rect.get_center())
	trace.hits.append([title,roundi(rect.size.x),roundi(rect.size.y),in_view])
	await press(control,touch_mode)

func planned_response(s: GameState) -> String:
	if case_id in ["55.own","56.own"]:
		return target if s.response_player == 0 and answers == 0 else ""
	if case_id in ["55.chain","56.chain"]:
		if s.response_player == 1 and answers == 0: return "56" if target == "55" else "55"
		if s.response_player == 0 and answers == 1: return target
	if s.response_player != 1 or answers != 0: return ""
	match case_id:
		"07.reply": return "07"
		"11.reply": return "11"
		"10.shift","10-SP37.shift": return "02"
		"22.reply": return "22"
		"27.reply": return "27"
		"70": return "07" if s.current_phase == Enums.Phase.END else ""
		"74.trigger": return "55" if not trace.moments.is_empty() else ""
		"19.protect": return "10" if not trace.moments.is_empty() else ""
	return target if target in ["12","54","55","56"] else ""

func modal(kind: String, panel: Control) -> bool:
	var options := available(panel)
	var s := arena.game_state
	var b: Button
	if kind == "优先权":
		var counter := planned_response(s)
		if not counter.is_empty():
			b = pick(options,Fix.data(counter).card_name)
			await photo("reply" if answers==0 else "again","对方响应窗口" if s.response_player==1 else "己方响应窗口")
			answers += 1
		if not b: b = pick(options,"让过优先权")
	elif kind in ["牌堆","手牌起动"]:
		b = pick(options,prefer)
		if not b: b = pick(options,"起动魔法")
		if not b and kind == "手牌起动" and not options.is_empty(): b = options[0]
		if kind == "牌堆": await photo("pile","牌堆操作")
	else:
		b = pick(options,prefer)
		if case_id.ends_with(".chain") and answers == 2: b = pick(options,"对方使用中的魔法")
		if not b:
			for option: Button in options:
				if "放弃" not in option.text and "不发动" not in option.text and "取消" not in option.text:
					b = option
					break
		if not b and not options.is_empty(): b = options[0]
		var n := int(counts.get("menu_n",0))+1
		counts.menu_n = n
		if n <= 3: await photo("choice"+str(n),"效果选择 "+str(n))
	var label := b.text.replace("\n"," · ").strip_edges() if b else ""
	trace.menus.append({"kind":kind,"options":labels(options),"pick":label,
		"priority":s.response_player,"chain":s.effect_chain.items.size(),"phase":Enums.Phase.find_key(s.current_phase)})
	if not b:
		if kind in ["牌堆","手牌起动"]: trace.steps.append(kind+"无对应操作")
		else: trace.issues.append(kind+" 未找到可选操作")
		return false
	await click(b,("P%d "%s.response_player if kind=="优先权" else "")+label)
	return true

func resolve_windows() -> void:
	for iteration in 24:
		await frame()
		var panel := find_panel("EffectPicker")
		if panel:
			if not await modal("效果",panel): return
			continue
		panel = find_panel("InstantResponse")
		if panel:
			if not await modal("优先权",panel): return
			continue
		if arena.response_window_running or arena.game_state.response_player >= 0:
			await create_timer(0.1).timeout
			continue
		return
	trace.issues.append("超过窗口数上限")

func action(move: String) -> void:
	var s := arena.game_state
	if move in ["deploy","cast","hskill","shift","stone"]:
		if arena.hand_container.get_child_count() == 0:
			trace.issues.append("无可选手牌")
			return
		await click(arena.hand_container.get_child(0),"手牌 "+s.hand[0][0].card_name)
		await photo("start","选择手牌")
		inspect_selection()
		trace.hand_selected = arena.selected_hand_card != null
		trace.hand_commands = labels(available(arena.get_node("ActionControls")))
		trace.inspect_commands = labels(available(arena.activation_panel))
		if move == "deploy":
			var index := s.boards[0].attack_slots.find(null)
			if index >= 0: await click(arena.p0_atk_slots[index],"己方攻"+str(index+1))
		elif move == "stone":
			await click(arena.btn_hand_to_mana,"手牌充能")
		elif move in ["cast","shift"] and arena.btn_direct_attack.is_visible_in_tree():
			await click(arena.btn_direct_attack,arena.btn_direct_attack.text)
		elif move == "shift":
			trace.steps.append("无变幻按钮")
		elif move == "hskill":
			await modal("手牌起动",arena.activation_panel)
		else:
			await click(arena.btn_charge_mana,arena.btn_charge_mana.text)
	elif move in ["face","guard","hit","skill"]:
		var slot := arena.p0_def_slots[0] if move == "guard" else arena.p0_atk_slots[0]
		if not slot.occupying_unit:
			trace.issues.append("当前战位为空，无法继续 "+move)
			return
		await click(slot,"己方"+("防1" if move == "guard" else "攻1")+" "+slot.occupying_unit.card_data.card_name)
		await photo("field","选中战魂或载具")
		inspect_selection()
		if move == "hit": await click(arena.p1_def_slots[0],"攻击对方防1")
		elif move == "skill": await click(arena.btn_charge_mana,arena.btn_charge_mana.text)
		elif arena.btn_direct_attack.is_visible_in_tree(): await click(arena.btn_direct_attack,arena.btn_direct_attack.text)
		else: await click(arena.p1_hp_label,"点击对方生命")
	elif move == "extra" or move == "magic":
		if move == "extra": await click(arena.pile_buttons[2],"额外卡组")
		else:
			# 旧版逐格按钮和叠牌版在场清单共用第一个魔法的点选流程。
			var zone: Control = arena.magic_zones[0]
			await click(zone.get("_slots")[0] if "_slots" in zone else zone,"己方魔法1")
		await frame()
		var panel := find_panel("PileView")
		if panel:
			var item := panel.find_child("PileCard0",true,false) as Control
			if item: await click(item,"查看首张")
			await modal("牌堆",panel)
		else: trace.issues.append("没有打开牌堆")
	elif move == "end": await click(arena.btn_end_turn,"结束回合")
	else: assert(false,"未知操作 "+move)
