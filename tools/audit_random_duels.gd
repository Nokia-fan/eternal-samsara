extends SceneTree

## Godot 4.7，直接使用联机房间的合法动作。每局独立播种，策略与游戏分开取随机数。
const Duel := preload("res://tools/wheel/engine/Match.gd")
const MODES := [
	{"opening":5,"limit":8,"draw":true,"extra":true},
	{"opening":7,"limit":7,"draw":false,"extra":false}
]
const LIMIT := 3600
const BASE := 71501
const PAIRS := 12
var decisions := 0
var counts := {}
var rng := RandomNumberGenerator.new()

func _initialize() -> void:
	CardDatabase.initialize()
	var decks := DeckManager.get_preset_decks()
	var names: Array[String] = []
	for title: String in decks:
		var deck: Dictionary = decks[title]
		if CardData.is_print_id(deck.main[0]) and Duel.validate(deck).is_empty():
			names.append(title)
	names.sort()
	if names.size() < 2:
		printerr("合法预组不足")
		quit(2)
		return
	var runs := 0
	var errors := 0
	for i in PAIRS:
		rng.seed = BASE + i
		var left := rng.randi_range(0,names.size()-1)
		var right := (left + rng.randi_range(1,names.size()-1)) % names.size()
		for mode in MODES.size():
			var key := BASE + i * 2 + mode
			var duel := Duel.new()
			print("START ",key," ",["新","旧"][mode]," ",names[left]," vs ",names[right])
			seed(key)
			rng.seed = key + 30000
			duel.start([decks[names[left]],decks[names[right]]],MODES[mode])
			var problem := exercise(duel)
			if problem.is_empty():
				print("FINISH ",key," ",duel.step," 步，胜方 ",duel.s.winner_id)
			else:
				printerr("FAIL ",key," step=",duel.step," actor=",duel.actor," ",problem)
				errors += 1
			duel.dispose()
			runs += 1
	print("DUELS ",runs," 错误 ",errors," 步数 ",decisions," ",counts)
	quit(1 if errors or runs != 2*PAIRS else 0)

func exercise(duel: Duel) -> String:
	var turn := -1
	var consecutive := 0
	while not duel.s.is_game_over:
		if duel.step >= LIMIT: return "超出步数上限，需复查"
		var actor := duel.actor
		if actor not in [0,1] or duel.actions.is_empty(): return "没有合法操作方或动作"
		if turn != duel.s.current_turn:
			turn = duel.s.current_turn
			consecutive = 0
		consecutive += 1
		for viewer: int in [-1,1-actor]:
			var snapshot := duel.view(viewer)
			if not snapshot.actions.is_empty(): return "无操作权者收到动作"
			for side in 2:
				if side == viewer: continue
				var data: Dictionary = snapshot.sides[side]
				if data.has("hand") or data.has("extra") or not data.deck is int:
					return "非本人可见隐藏区"
		var idx := pick(duel,consecutive)
		var action: Dictionary = duel.actions[idx]
		var before := duel.step
		var error := duel.play(actor,before,idx)
		if not error.is_empty() or duel.step != before+1:
			return "动作 %d %s 未按序推进 %s" % [idx,action.kind,error]
		decisions += 1
		counts[action.kind] = int(counts.get(action.kind,0))+1
	return "" if duel.s.winner_id in [0,1] else "请核对终局胜者"

func pick(duel: Duel,consecutive: int) -> int:
	var normal: Array[int] = []
	var stop := -1
	for i in duel.actions.size():
		var kind: String = duel.actions[i].kind
		if kind == "end": stop = i
		else: normal.append(i)
	if stop >= 0 and (normal.is_empty() or consecutive > 20 or rng.randf() < 0.08):
		return stop
	return normal[rng.randi_range(0,normal.size()-1)]
