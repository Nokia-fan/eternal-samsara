extends "res://tests/g2_review/basis.gd"
## 100.2、203.3–4、836.1、923.2、924.5。以五十张可构筑牌表验证数值界限。
func _init() -> void:
	CardDatabase.initialize()
	_zodiac()
	_horsemen()
	_extra()
	_counts()
	_dual()
	print("G2_CONSTRUCTION_OK")
	quit()

func _main(base: Array) -> Array:
	var result := base.duplicate()
	for i in range(98,115):
		for n in 3:
			if result.size() < 50: result.append("M1-%d" % i)
	assert(result.size() == 50)
	return result

func _legal(main: Array, extra: Array = [], side: Array = []) -> Dictionary:
	var result := DeckManager.validate_deck(main,extra,side)
	assert(result.is_legal and result.warnings.is_empty(),str(result.errors)+str(result.warnings))
	return result

func _reject(main: Array, extra: Array, side: Array, why: String) -> void:
	var result := DeckManager.validate_deck(main,extra,side)
	assert(not result.is_legal and why in str(result.errors),why+" · "+str(result.errors))

func _side(first_card: String) -> Array:
	return [first_card,"G2-11","G2-12","G2-13","G2-14","G2-15","G2-16","G2-17","G2-18","G2-19"]

func _zodiac() -> void:
	var names := ["G2-41","G2-42","G2-43","G2-44","G2-45","G2-136","M2-13"]
	var defenders: Array = []
	for id: String in names:
		for i in 3: defenders.append(id)
	defenders.pop_back()
	_legal(_main(defenders),["G2-39","G2-40"])
	defenders.pop_back()
	_reject(_main(defenders),["G2-39","G2-40"],_side("M2-13"),"20 张")
	print("G2-40 PASS 黄道卫士主卡组二十张，十九加一备牌不够")

func _horsemen() -> void:
	var riders: Array = []
	for id: String in ["G2-132","G2-133","G2-134"]:
		for i in 3: riders.append(id)
	var extra := ["G2-232","G2-225","G2-226","G2-227"]
	_legal(_main(riders),extra)
	riders.pop_back()
	_reject(_main(riders),extra,_side("G2-135"),"9 张")
	print("G2-232 PASS 三种各三张达九，八加一备牌不够，启示录封印不计")

func _extra() -> void:
	for id: String in ["G2-39","G2-40","G2-93","G2-94","G2-113","G2-151","G2-172","G2-186",
			"G2-225","G2-226","G2-227","G2-228","G2-229","G2-230","G2-231","G2-232"]:
		_reject(_main([]),[],_side(id),"额外构筑")
	_legal(_main([]),[],_side("G2-257"))
	_reject(_main([]),["G2-257","G2-257"],[],"阵型")
	print("G2-39、40、93、94、113、151、172、186、225–232 PASS 额外构筑不得放入备牌，阵型另判")

func _counts() -> void:
	# M13-58 自身也是额外卡组中的狼人，不能为自己补齐第十八张。
	var wolves: Array = []
	for id: String in ["G2-137","G2-138","G2-139","G2-140","G2-141","G2-142"]:
		for i in 3: wolves.append(id)
	_legal(_main(wolves),["M13-58"])
	wolves.pop_back()
	_reject(_main(wolves),["M13-58"],[],"18 张")
	var devices := ["G2-224","G2-224","G2-224","M8-74","M8-74","M8-74"]
	_legal(_main(devices),[],_side("M8-79"))
	devices.append("M8-79")
	_reject(_main(devices),[],[],"Device")
	print("G2-224 PASS Device 主卡组六与七张，额外与备牌不替主卡组补足数量")

func _dual() -> void:
	var mono: Array = []
	for i in range(1,16):
		for copy in 3: mono.append("M1-%02d" % i)
	mono.append_array(["M1-98","M1-98","M1-98","M1-99","M1-99"])
	_legal(mono,["SP-105","M8-23","M8-23"])
	mono[0] = "G2-16"
	var report := _legal(mono)
	assert(report.stats.by_element[FIRE] == 50 and report.stats.by_element[DARK] == 1)
	_reject(mono,["SP-105","M8-23","M8-23"],[],"源代码")
	mono[1] = "M10-09"
	_reject(mono,[],[],"3 种")
	mono[0] = "G2-60"
	_legal(mono)
	print("G2-16、60 PASS 双色逐色计数，源代码判多属性，二属性上限按去重后的颜色数")
