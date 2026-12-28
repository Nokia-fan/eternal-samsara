extends "res://tests/g1_review/arena.gd"

## 只布置起始状态，操作使用 DuelArena 的真实点击及触摸入口，记录逃逸的弹层和每步 HUD。
var planned := ""
var preferences := PackedStringArray()

static func _capture(s: GameState) -> Dictionary:
	var snap := Fix.state(s)
	for p in 2:
		snap.sides[p]["formation"] = s.boards[p].formation_slot.id if s.boards[p].formation_slot else ""
		snap.sides[p]["counters"] = s.boards[p].get("magic_counters").duplicate() if "magic_counters" in s.boards[p] else {}
		snap.sides[p]["charged"] = p == s.active_player_id and s.has_placed_mana_this_turn
		snap.sides[p]["summoned"] = s.spirit_used(p)
		var i := 0
		for u: UnitInstance in s.boards[p].face_up_units(true):
			var details: Dictionary = snap.sides[p].units[i]
			if "mounted_units" in u and not u.mounted_spirits.is_empty():
				details["rider_enchant"] = []
				for seat in u.mounted_spirits.size():
					var rider: UnitInstance = u.get("mounted_units").get(seat)
					details["rider_enchant"].append(Fix.ids(rider.attached_enchantments) if rider else [])
			details["special_ward"] = s.boards[p].prevents_special_damage(u)
			details["max_attacks"] = u.get_max_attacks_per_turn()
			details["first"] = preload("res://core/FantasyDamage.gd").strikes_first(s,u)
			details["advance"] = u.call("has_advance_keyword") if u.has_method("has_advance_keyword") else (u.temporary_attack_from_defense or u.card_data.has_advance)
			details["flying"] = u.call("flies") if u.has_method("flies") else u.card_data.has_flying
			details["suppressed"] = u.effects_suppressed_this_turn
			details["marks"] = u.call("counter_list").map(func(item: Dictionary) -> String: return item.name) if u.has_method("counter_list") else []
			details["stats_suppressed"] = u.call("stats_suppressed") if u.has_method("stats_suppressed") else false
			details["piercing"] = preload("res://core/FantasyDamage.gd").has_piercing(s,u)
			details["enemy_move_block"] = s.call("blocks_effect_move",u,1-p) if s.has_method("blocks_effect_move") else false
			details["last_move_turn"] = u.last_move_turn
			details["untargetable_magic"] = bool(u.get("untargetable_magic")) if "untargetable_magic" in u else false
			details["m4"] = bool(u.get_meta("m23_resist_four",false))
			details["regen_bonus"] = u.get("enchanted_regeneration") if "enchanted_regeneration" in u else 0
			details["shield"] = s.boards[p].shield_value_for(u)
			details["cannot_be_moved_by_card_effect_this_turn"] = u.cannot_be_moved_by_card_effect_this_turn
			details["temporary_attack_from_defense"] = u.temporary_attack_from_defense
			details["field_total_cost"] = u.call("field_total_cost") if u.has_method("field_total_cost") else u.card_data.total_cost
			details["can_defend"] = u.can_defend()
			details["owner"] = u.call("true_owner") if u.has_method("true_owner") else u.owner_id
			details["defense"] = u.temporary_defense or u.card_data.has_defense
			i += 1
	return snap

func planned_response(s: GameState) -> String:
	if not planned.is_empty() and answers == 0:
		var player := 0 if planned.begins_with("p") else 1
		if s.response_player == player:
			var id := planned.substr(1)
			# 多步场景中，只有可操作的响应按钮出现才耗掉这次应答。
			var panel := find_panel("InstantResponse")
			if not panel or not pick(available(panel),Fix.data(id).card_name): return ""
			if id == "S1-06" and Fix.data(id) not in s.hand[player]: return ""
			return id
	return ""

func modal(kind: String,panel: Control) -> bool:
	var step := int(counts.get("menu_n",0)) if kind == "效果" else 0
	prefer = preferences[mini(preferences.size()-1,step)]
	if kind == "牌堆" and pick(available(panel),"起动魔法"):
		prefer = "起动魔法"
	elif kind == "牌堆" and case_id.ends_with(".base"):
		var options := available(panel)
		for prefix: String in ["使用阵型","额外放置","放入法力区"]:
			if pick(options,prefix):
				prefer = prefix
				break
		var title := panel.find_child("PileCardTitle",true,false) as Label
		if title: trace.pile = title.text
		var hints := []
		for node: Label in panel.find_children("*","Label",true,false):
			if node.is_visible_in_tree() and not node.text.is_empty(): hints.append(node.text)
		trace.pile_labels = hints
		if not pick(options,prefer): prefer = "返回对局"
	return await super.modal(kind,panel)

func _zone(move: String) -> void:
	if move == "formation" and arena.game_state.boards[0].formation_slot == null:
		await action("extra")
		return
	var mana := move == "stoneactivate"
	await click(arena.p0_mana_panel if mana else arena.foundations[0].get_node("FieldPreview"),"打开法力区" if mana else "打开阵型")
	await frame()
	var panel := find_panel("PileView")
	if not panel: panel = arena.activation_panel
	var cell := panel.find_child("PileCard0",true,false) as Control
	if cell: await click(cell,"选择首张")
	await frame()
	var button := panel.find_child("ActivateStone" if mana else "ActivateFormation",true,false) as Button
	if not button: button = pick(available(panel),"灵石规则" if mana else preferences[-1])
	if not button and not mana and not available(panel).is_empty(): button = available(panel)[0]
	await photo("zone","区域操作")
	if button: await click(button,button.text)
	else: trace.issues.append("未找到区域起动入口")

func run() -> void:
	CardDatabase.initialize()
	GameSettings.set_val("mana_rule_mode","free_mana",false)
	var batch := FileAccess.open(OS.get_environment("PACK_SCENARIOS"),FileAccess.READ)
	assert(batch != null)
	var total := 0
	batch.get_line()
	while not batch.eof_reached():
		var line := batch.get_line()
		if line.is_empty() or line.begins_with("#"): continue
		var row := line.split("|")
		assert(row.size() == 5,line)
		case_id = row[0]
		target = case_id.get_slice(".",0)
		planned = row[3].get_slice("@",1) if "@" in row[3] else ""
		preferences = row[3].get_slice("@",0).split(">")
		prefer = preferences[0]
		answers = 0
		counts.clear()
		seed(122700+case_id.hash())
		GameSettings.set_val("auto_pass_empty",false,false)
		arena = scene_resource.instantiate()
		root.add_child(arena)
		await frame()
		TurnSteps.keep_opening(arena)
		await frame()
		GameSettings.set_val("auto_pass_empty",auto_skip,false)
		var s := place_scenario(target,row[1])
		arena.game_state = s
		arena.ai_opponent_toggle.button_pressed = false
		arena.log_text.clear()
		arena._refresh_ui()
		await create_timer(0.5).timeout
		trace = {"trial":case_id,"id":target,"aim":row[4],"before":_capture(s),
			"input":"touch" if touch_mode else "mouse","size":[root.size.x,root.size.y],
			"driver":DisplayServer.get_name(),"steps":[],"menus":[],"issues":[],"auto":auto_skip,
			"hud":[],"inspected":[],"hits":[],"shots":[],"moments":[],"readout":[]}
		for move: String in row[2].split(" ",false):
			match move:
				"draw": arena._show_turn_start()
				"stoneactivate","formation": await _zone(move)
				"guard_hit":
					await click(arena.p0_def_slots[0],"己方防守区")
					await photo("field","从防守区攻击")
					await click(arena.p1_def_slots[0],"对方防守区")
				"inspect":
					await click(arena.hand_container.get_child(0),"选择手牌")
					inspect_selection()
					trace.hand_commands = labels(available(arena.get_node("ActionControls")))
					trace.hand_selected = arena.selected_hand_card != null
					await photo("start","选择手牌")
				"move","move_back":
					var forward := move == "move"
					var source_slot: Control = arena.p0_atk_slots[0] if forward else arena.p0_def_slots[0]
					var dest_slot: Control = arena.p0_def_slots[1] if forward else arena.p0_atk_slots[1]
					await click(source_slot,"选择攻1" if forward else "选择防1")
					inspect_selection()
					await photo("field","通过战位移动")
					await click(dest_slot,"移至防2" if forward else "移至攻2")
				"panel1","panel2","panel3":
					var unit_slot := int(move.right(1))
					await click(arena.p0_atk_slots[unit_slot-1],"选择攻%d" % unit_slot)
					inspect_selection()
					await photo("field","侧栏战位起动")
					var options := available(arena.activation_panel)
					var chosen := pick(options,preferences[mini(preferences.size()-1,int(counts.get("menu_n",0)))])
					if not chosen and not options.is_empty(): chosen = options[0]
					if chosen: await click(chosen,"侧栏 · "+chosen.text)
					else: trace.issues.append("侧栏没有该单位的起动")
				"inspect_field":
					await click(arena.p0_atk_slots[0],"选择战位")
					inspect_selection()
					await photo("field","观察战位")
				"inspect_guard":
					await click(arena.p0_def_slots[0],"选择防守区")
					inspect_selection()
					await photo("field","观察防守区")
				_: await action(move)
			await resolve_windows()
			await create_timer(0.55).timeout
			if find_panel("EffectPicker") or find_panel("InstantResponse"): await resolve_windows()
			trace.moments.append(_capture(s))
			trace.hud.append(read_hud())
			if trace.moments.size() < row[2].split(" ",false).size(): await photo("mid","中间状态")
		var life_before := [str(s.player_hp[0]),str(s.player_hp[1])]
		if trace.hud[-1].hp != life_before:
			trace.delayed_life = [trace.hud[-1].hp]
			for _i in 4:
				await create_timer(0.45).timeout
				trace.delayed_life.append(read_hud().hp)
		await photo("end","本局结果")
		trace.after = _capture(s)
		trace.resolving = s.effect_chain.is_resolving
		trace.windows_open = arena.effect_choice_open or arena.response_window_running
		trace.pile_open = find_panel("PileView") != null
		trace.log = arena.log_text.get_parsed_text().strip_edges()
		trace.hp_text = [arena.p0_hp_label.text,arena.p1_hp_label.text]
		for slot: BoardSlot in arena.p0_atk_slots+arena.p0_def_slots+arena.p1_atk_slots+arena.p1_def_slots:
			if slot.occupying_unit:
				trace.readout.append([slot.slot_owner_id,slot.occupying_unit.card_data.id,slot.stats_label.text])
		Fix.dump("ui-"+case_id,trace)
		print("PACK_UI ",case_id," ",trace.issues)
		total += 1
		arena.queue_free()
		await frame()
	print("PACK_UI_COMPLETE ",total)
	quit(0)

## 手动检验与自动试次使用同一初态，含武装、搭乘和回合开始条件。
static func place_scenario(code: String, setup: String) -> GameState:
	var parts := setup.split(";")
	var s := Fix.scene(code,parts[0])
	for key: String in parts.slice(1):
		if key == "draw": s.start_turn()
		elif key.begins_with("removed="): s.removed[0].assign(Fix.cards(key.substr(8).replace("*",code)))
		elif key.begins_with("REMOVED="): s.removed[1].assign(Fix.cards(key.substr(8).replace("*",code)))
		elif key.begins_with("counter="):
			if "magic_counters" in s.boards[0]:
				var pool: Dictionary = s.boards[0].get("magic_counters")
				pool[0] = int(key.substr(8))
		elif key.begins_with("enemy_arm="):
			PrintDuel.attach_arm(s.boards[1].attack_slots[0],Fix.data(key.substr(10).replace("*",code)))
		elif key.begins_with("arm="):
			PrintDuel.attach_arm(s.boards[0].attack_slots[0],Fix.data(key.substr(4).replace("*",code)))
		elif key.begins_with("blood="):
			var name_slot := key.substr(6)
			var victim: UnitInstance = s.boards[1 if name_slot.begins_with("A") else 0].attack_slots[int(name_slot.right(1))-1]
			if victim.has_method("add_named_counter"): victim.call("add_named_counter","血红")
		elif key.begins_with("riders="):
			s.boards[0].attack_slots[0].mounted_spirits.assign(Fix.cards(key.substr(7).replace("*",code)))
		elif key.begins_with("def_riders="):
			s.boards[1].defense_slots[0].mounted_spirits.assign(Fix.cards(key.substr(11).replace("*",code)))
		elif key.begins_with("enemy_riders="):
			s.boards[1].attack_slots[0].mounted_spirits.assign(Fix.cards(key.substr(13).replace("*",code)))
		elif key.begins_with("form="): s.boards[0].formation_slot = Fix.data(key.substr(5))
		elif key.begins_with("FORM="): s.boards[1].formation_slot = Fix.data(key.substr(5))
		else: assert(false,"未知场景 "+key)
	if (";riders=" in setup or ";enemy_riders=" in setup or ";def_riders=" in setup) and ResourceLoader.exists("res://core/VehicleGroups.gd"):
		var vehicle: Script = load("res://core/VehicleGroups.gd")
		vehicle.call("refresh",s)
	if s.has_method("refresh_print_effects"): s.call("refresh_print_effects")
	return s
