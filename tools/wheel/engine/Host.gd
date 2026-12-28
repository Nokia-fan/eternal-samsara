extends SceneTree
## Python 持有房间与账号。这里仅接收白名单内的规则、卡号和当前步序。
const Duel := preload("res://tools/wheel/engine/Match.gd")
var tables: Dictionary = {}

func _initialize() -> void:
	CardDatabase.initialize()
	var game_script: Script = Duel
	if not game_script.can_instantiate() or not CardDatabase.get_card("M1-01"):
		quit(1)
		return
	print("EW:", JSON.stringify({"ready":true}))
	while true:
		# 一次开局含两份经过筛选的牌表。默认 1024 字节会把合法请求拆成两段。
		var line := OS.read_string_from_stdin(32768)
		if line.is_empty(): break
		var msg: Variant = JSON.parse_string(line)
		if not msg is Dictionary: break
		print("EW:", JSON.stringify(_dispatch(msg), "", false))
	for duel: Duel in tables.values(): duel.dispose()
	quit()

func _dispatch(msg: Dictionary) -> Dictionary:
	var room := str(msg.get("room",""))
	var duel := tables.get(room) as Duel
	match msg.op:
		"ping": return {"ok": true}
		"check": return {"error": Duel.validate(msg.deck)}
		"drop":
			if duel: duel.dispose()
			tables.erase(room)
			return {}
		"start":
			for deck: Dictionary in msg.decks:
				var error := Duel.validate(deck)
				if error: return {"error":error}
			if duel: duel.dispose()
			duel = Duel.new()
			tables[room] = duel
			duel.start(msg.decks, msg.rules)
		"play":
			if not duel: return {"error":"对局已结束。"}
			var error := duel.play(int(msg.player), int(msg.step), int(msg.index))
			if error: return {"error":error}
		_: return {"error":"未知指令。"}
	if not duel.s.is_game_over and (duel.actions.is_empty() or duel.actor not in [0,1]):
		# 单桌缺少合法的下一步时回到准备页，其余房间继续进行。
		duel.dispose()
		tables.erase(room)
		return {"aborted":true}
	var result := {"views":[duel.view(0),duel.view(1),duel.view(-1)]}
	if duel.s.is_game_over:
		duel.dispose()
		tables.erase(room)
	return result
