extends "res://tools/audit_priority_rules.gd"

## 直接放入正面战魂，测行动阶段的起动入口。构筑、进场和效果结算另测。
const Duel := preload("res://tools/wheel/engine/Match.gd")
const EXAMPLES := ["M6-01","M6-07","M6-08","M9-42","M12-46","S9-74","S11-B01"]
const CONTROLS := ["P1-41","M1-15","M8-20"]

func run() -> void:
	CardDatabase.initialize()
	seed(1095)
	var arena := load("res://scenes/DuelArena.tscn").instantiate() as DuelArena
	root.add_child(arena)
	TurnSteps.keep_opening(arena)
	await process_frame
	arena.ai_opponent_toggle.button_pressed = false
	for id: String in EXAMPLES + CONTROLS:
		for p in 2:
			var s := state(p)
			s.hand[p] = [c("M1-04"),c("M1-65")]
			var host := unit(s,p,id)
			unit(s,1-p,"M1-04")
			unit(s,1-p,"M1-65",0,DEF)
			if id in ["P1-41","M1-15"]:
				check(p,id+" 空墓地反例",PrintDuel.activation_options(s,host).is_empty(),s.graveyard[p].size())
				s.graveyard[p].append(c("P1-02" if id == "P1-41" else "M1-98"))
			if host not in s.boards[p].face_up_units() or not s.has_priority(p):
				printerr("局面无效 ",id," ",p)
				continue
			var direct := PrintDuel.activation_options(s,host).size()
			var duel := Duel.new()
			duel.s = s
			duel.advance()
			var offered := 0
			for entry: Dictionary in duel.view(p).actions:
				if entry.kind == "skill" and entry.get("id") == id and entry.zone == "attack":
					offered += 1
			var available := direct > 0 and offered > 0 and duel.actor == p
			var local := -1
			# 单机场上的详情面板仅给本地座位 0，联机动作则交换座位复测。
			if p == 0:
				arena.game_state = s
				arena._refresh_ui()
				arena._restore_inspector(c(id),p,"field")
				await process_frame
				local = 0
				for node: Node in arena.activation_panel.get_children():
					if node is Button and node.is_visible_in_tree() and not node.disabled: local += 1
				available = available and local > 0
			check(p,id+" "+c(id).card_name,available,["规则",direct,"联机",offered,"单机",local])
			duel.dispose()
	arena.queue_free()
	await process_frame
	print("MENUS ",checked," 差异 ",failed)
	quit(2 if checked != 2*(EXAMPLES.size()+CONTROLS.size())+4 else (1 if failed else 0))
