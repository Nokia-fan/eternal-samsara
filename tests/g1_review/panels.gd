extends "res://tests/test_feedback_ui.gd"

## 独立查看每条记录的实际卡图和战场文字，不执行卡片效果。
const F := preload("res://tests/g1_review/fixture.gd")

func run() -> void:
	seed(1227)
	CardDatabase.initialize()
	GameSettings.set_val("auto_pass_empty",false,false)
	var scene := preload("res://scenes/DuelArena.tscn")
	var results := {}
	var only := OS.get_environment("G1_CARDS").split(",",false)
	for row: PackedStringArray in F.rows("prints"):
		var code := row[0]
		if not only.is_empty() and code not in only: continue
		var c := F.data(code)
		arena = scene.instantiate()
		root.add_child(arena)
		await frame()
		TurnSteps.keep_opening(arena)
		await frame()
		arena.game_state = F.scene(code,"e=*" if code=="44" else "h=*")
		arena.ai_opponent_toggle.button_pressed = false
		arena.log_text.clear()
		arena._refresh_ui()
		await create_timer(0.5).timeout
		var label: Label
		var details: RichTextLabel
		var art: TextureRect
		if code == "44":
			await press(arena.pile_buttons[2],true)
			await create_timer(0.4).timeout
			var pile := arena.get_node("PileView")
			await press(pile.find_child("PileCard0",true,false),true)
			label = pile.find_child("PileCardTitle",true,false)
			details = pile.find_children("*","RichTextLabel",true,false)[0]
			art = label.get_parent().find_children("*","TextureRect",false,false)[0]
		else:
			await press(arena.hand_container.get_child(0),true)
			label = arena.get_node("SidePanel/PanelTitle")
			details = arena.details
			art = arena.preview
		await create_timer(0.45).timeout
		var shown := details.get_parsed_text().strip_edges()
		var line := details.get_character_line(shown.find(c.effect_text.strip_edges())+c.effect_text.strip_edges().length()-1)
		var edge := details.get_line_offset(line)+details.get_line_height(line)
		var entry := {"title":label.text, "art":art.texture!=null and art.is_visible_in_tree(),
			"text":shown, "visible":details.is_visible_in_tree(),
			"content":c.effect_text.strip_edges() in shown,
			"last_line":line+1, "last_edge":roundi(edge), "page":roundi(details.get_v_scroll_bar().page),
			"visible_lines":details.get_visible_line_count(), "text_lines":details.get_line_count(),
			"bar_width":roundi(details.get_v_scroll_bar().size.x),
			"named":c.card_name in label.text,
			"scrolls":details.get_v_scroll_bar().visible, "shot":"",
			"touchscreen_available":DisplayServer.is_touchscreen_available()}
		if DisplayServer.get_name() != "headless" and OS.get_environment("G1_FRAMES") != "0":
			await RenderingServer.frame_post_draw
			var file := "G1-"+code+"-detail.webp"
			var dest := OS.get_environment("G1_OUT").path_join("shots").path_join(file)
			var ok := root.get_texture().get_image().save_webp(dest,true,0.9)
			assert(ok==OK)
			entry.shot = file
		if entry.scrolls:
			var bar := details.get_v_scroll_bar()
			entry["range"] = roundi(bar.max_value-bar.page)
			entry["drag"] = await reach_bottom(details,"drag")
			if OS.get_environment("G1_FRAMES")!="0" and DisplayServer.get_name()!="headless" and code in ["01","44","60"]:
				await RenderingServer.frame_post_draw
				var file := "G1-"+code+"-scroll.webp"
				var dest := OS.get_environment("G1_OUT").path_join("shots").path_join(file)
				var ok := root.get_texture().get_image().save_webp(dest,true,0.9)
				assert(ok==OK)
				entry["drag_shot"] = file
			# 各种输入各自从顶部开始。input 路径保留项目原有的触摸转鼠标设置。
			details.scroll_to_line(0)
			await frame()
			entry["input"] = await reach_bottom(details,"input")
			details.scroll_to_line(0)
			await frame()
			entry["bar"] = await drag_thumb(bar)
			details.scroll_to_line(0)
			await frame()
			entry["wheel"] = await reach_bottom(details,"wheel")
			if OS.get_environment("G1_FRAMES")!="0" and DisplayServer.get_name()!="headless" and code in ["01","44","60"]:
				await RenderingServer.frame_post_draw
				var file := "G1-"+code+"-wheel.webp"
				var dest := OS.get_environment("G1_OUT").path_join("shots").path_join(file)
				var ok := root.get_texture().get_image().save_webp(dest,true,0.9)
				assert(ok==OK)
				entry["wheel_shot"] = file
			entry["touchscreen_input"] = await touchscreen_swipe(details,label)
		results[code] = entry
		arena.queue_free()
		await frame()
	F.dump("panels",results)
	print("G1_PANELS_COMPLETE ",results.size())
	quit(0)

func touchscreen_swipe(details: RichTextLabel, label: Label) -> Dictionary:
	details.scroll_to_line(0)
	await frame()
	var before := panel_state(label)
	var available_before := DisplayServer.is_touchscreen_available()
	var emulate_touch := Input.emulate_touch_from_mouse
	# Xvfb 没有触屏。只在这一轮启用 Godot 的触屏模拟，经 Input 投递原触摸手势。
	if not available_before: Input.emulate_touch_from_mouse = true
	var available := DisplayServer.is_touchscreen_available()
	var result := await reach_bottom(details,"input")
	Input.emulate_touch_from_mouse = emulate_touch
	result["available"] = available
	result["unchanged"] = details.is_visible_in_tree() and before == panel_state(label)
	return result

func panel_state(label: Label) -> Dictionary:
	return {"title":label.text, "game":F.state(arena.game_state), "log":arena.log_text.get_parsed_text(),
		"inspected":arena.inspected_card, "selected":arena.selected_hand_card,
		"effect":arena.effect_choice_open, "response":arena.response_window_running}

func drag_thumb(bar: VScrollBar) -> Dictionary:
	# 在轨道上半部抓取滑块，走与项目设置一致的触摸转鼠标路径。
	var rect := bar.get_global_rect()
	var pos := rect.position+rect.size*Vector2(0.5,0.20)
	var start := bar.value
	var finger := InputEventScreenTouch.new()
	finger.pressed = true
	finger.position = pos
	touch_event(finger,"input")
	await frame()
	var delta := Vector2(0,rect.size.y*0.1)
	for j in 8:
		var drag := InputEventScreenDrag.new()
		drag.position = pos+delta*(j+1)
		drag.relative = delta
		drag.screen_relative = delta
		touch_event(drag,"input")
		await process_frame
	var up := InputEventScreenTouch.new()
	up.pressed = false
	up.position = pos+delta*8
	touch_event(up,"input")
	await frame()
	return {"start":roundi(start),"end":roundi(bar.value),"ok":bar.value+bar.page>=bar.max_value-1}

func touch_event(event: InputEvent, route: String) -> void:
	if route == "input":
		var native := event.xformed_by(root.get_final_transform())
		Input.parse_input_event(native)
		Input.flush_buffered_events()
	else:
		root.push_input(event,true)

func reach_bottom(details: RichTextLabel, route: String) -> Dictionary:
	var bar := details.get_v_scroll_bar()
	var received := {"touch":0,"mouse":0,"motion":0,"drag":0}
	var counter := func(event: InputEvent) -> void:
		if event is InputEventScreenTouch: received.touch += 1
		if event is InputEventScreenDrag: received.drag += 1
		if event is InputEventMouseMotion: received.motion += 1
		if event is InputEventMouseButton: received.mouse += 1
	details.gui_input.connect(counter)
	var start := bar.value
	var box := details.get_global_rect()
	var origin := box.position+box.size*Vector2(0.42,0.82)
	var delta := Vector2(0,-box.size.y*0.15)
	var tries := 0
	while bar.value+bar.page < bar.max_value-1 and tries < 24:
		tries += 1
		if route != "wheel":
			var finger := InputEventScreenTouch.new()
			finger.pressed = true
			finger.position = origin
			touch_event(finger,route)
			await process_frame
			for j in range(1,5):
				var drag := InputEventScreenDrag.new()
				drag.position = origin+delta*j
				drag.relative = delta
				drag.screen_relative = delta
				drag.velocity = delta*25
				touch_event(drag,route)
				await process_frame
			var up := InputEventScreenTouch.new()
			up.pressed = false
			up.position = origin+delta*4
			touch_event(up,route)
		else:
			for down: bool in [true,false]:
				var wheel := InputEventMouseButton.new()
				wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
				wheel.position = origin
				wheel.global_position = origin
				wheel.factor = 1.0
				wheel.pressed = down
				root.push_input(wheel,true)
		await frame()
		if tries >= 2 and is_equal_approx(start,bar.value): break
	details.gui_input.disconnect(counter)
	return {"attempts":tries,"start":roundi(start),"end":roundi(bar.value),
		"ok":bar.value+bar.page>=bar.max_value-1,"events":received}
