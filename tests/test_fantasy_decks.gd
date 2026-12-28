extends SceneTree

func _init() -> void:
	CardDatabase.initialize()
	_test_traits()
	_test_source_code()
	_test_eighteen()
	print("PASS Fantasy deck alternatives, sideboard, Source Code and 18-spirit minimums")
	quit()

## 用普通魔法补足 50 张，避免其他战魂干扰待测限定。
func _main(seed_ids: Array) -> Array:
	var main := seed_ids.duplicate()
	for n in range(98,115):
		for copy in 3:
			if main.size() < 50: main.append("M1-%d" % n)
	return main

func _legal(main: Array, extra: Array = [], side: Array = []) -> void:
	var result := DeckManager.validate_deck(main,extra,side)
	assert(result.is_legal and result.warnings.is_empty(),str(result.errors)+str(result.warnings))

func _reject(main: Array, extra: Array, reason: String, side: Array = []) -> void:
	var result := DeckManager.validate_deck(main,extra,side)
	assert(not result.is_legal and reason in str(result.errors),reason+" · "+str(result.errors))

func _test_traits() -> void:
	var alternatives := {
		"M10-18":["三国","龙","幻典战灵"], "M10-19":["红楼","植物","幻典战灵"],
		"M10-55":["幻典战灵","吸血鬼"], "M10-74":["幻典战灵","英灵","瓦尔基莉"],
		"M10-98":["幻典战灵","瓦尔基莉","英灵"]
	}
	for id: String in alternatives:
		var c := CardDatabase.get_card(id)
		assert(c.deck_restriction_or_traits == alternatives[id],id)
		assert(c.is_extra_deck == (id in ["M10-18","M10-74","M10-98"]),id)
		var extra: Array = [id] if c.is_extra_deck else []
		var main := _main([] if c.is_extra_deck else [id])
		_reject(main,extra,c.card_name,["M1-07"])
		main[1] = "M1-07"
		_reject(main,extra,c.card_name)
	_legal(_main(["M13-07","M4-20","M9-05"]),["M10-18"])
	_legal(_main(["M10-19","M1-45","M9-05"]))
	_legal(_main(["M10-55","M2-67","M9-05"]))
	_legal(_main(["M10-54","M2-13","M3-59","M9-05"]),["M10-74","M10-98"])
	_reject(_main(["M10-98","M10-54"]),[],"额外卡组专属卡")

func _test_source_code() -> void:
	var main := _main(["M10-19","M1-07"])
	_reject(main,[],"黛玉")
	_legal(main,["SP-105","M10-18"])
	_reject(main,["SP-105","M10-74"],"美鞭")
	_reject(main,["SP-105","M8-23","M8-23"],"源代码")
	_legal(main,["SP-105","M8-67","M8-67","M1-144"])
	_reject(main,["SP-105","M8-67","M8-80"],"源代码")
	_reject(main,["SP-105","SP-105"],"卡组唯一")
	var mono: Array = []
	for i in range(1,16):
		for copy in 3: mono.append("M1-%02d" % i)
	mono.append_array(["M1-98","M1-98","M1-98","M1-99","M1-99"])
	_legal(mono,["SP-105","M8-67","M8-80","M8-23","M8-23"])

func _test_eighteen() -> void:
	var spirits: Array = []
	for id: String in ["M4-06","M4-07","M11-01","M9-05","M9-06","M9-08"]:
		for copy in 3: spirits.append(id)
	_legal(_main(spirits),["M11-02"])
	spirits.pop_back()
	_reject(_main(spirits),["M11-02","SP-105"],"18")
	# 大灰狼自身占一张，同时满足多个特征也只计一次。
	spirits[0] = "M2-57"
	spirits.append("6TH-01")
	_legal(_main(spirits))
	spirits.pop_front()
	_reject(_main(spirits),["SP-105"],"18")
