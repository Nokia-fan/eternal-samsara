extends SceneTree

## 固定抄件与实际 CardDatabase 比对。只设置初态，检查不改引擎字段。
## 以命令行 -- output.json 保存每条预期和实值，兼容修复前没有双色/手牌费用接口的版本。
const F := preload("res://tests/g1_review/fixture.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const OK_PLAY := Enums.ActionResult.SUCCESS
const PLAYER := Enums.TargetType.PLAYER
const COLORS := "火水风地光暗无"
const TYPES := ["战魂","载具","魔法","持续魔法","阵型"]
const VEHICLE := {
	"M2-15":["海盗",3], "M2-17":["海底人",1], "M2-18":["海底人",4], "M2-19":["海底人",3],
	"M2-22":["黑潮",2], "M2-23":["黑潮",6], "M2-24":["黑潮",6], "M2-34":["羽系",1],
	"M3-24":["人类",3], "M3-27":["黑潮",2], "M3-28":["黑潮",3], "M3-29":["黑潮",99],
	"M3-31":["海底人或谋士",6], "M3-35":["谋士",2]
}
const DEDICATED := {"M2-15":"基德","M2-100":"铃兰","M3-24":"萨古夫","M3-35":"黄月英","M3-40":"阿托利斯","M3-104":"阿斯卡特","M3-116":"阿斯卡特"}
const SHIELDS := {"M2-15":2,"M2-54":3,"M2-55":3,"M2-56":4,"M3-64":6,"M3-67":3,"M3-115":4}
const RESISTS := {"M2-25":3,"M2-58":4,"M2-59":3,"M2-122":3,"M3-74":9}
const REGEN := {"M2-57":2,"M3-31":3,"M3-115":4}
const ARMY := {"M2-05":30,"M2-20":50,"M3-08":30}
var code := ""
var failures := 0
var checks: Array[Dictionary] = []

func _init() -> void:
	run.call_deferred()

func check(label: String, want: Variant, got: Variant, kind: String = "卡面") -> void:
	var ok: bool = want == got
	checks.append({"id":code,"kind":kind,"label":label,"want":want,"got":got,"ok":ok})
	if not ok:
		failures += 1
		print("不符|",code,"|",label,"|",want,"|",got)

func run() -> void:
	seed(231223)
	CardDatabase.initialize()
	var ids := {}
	for c: CardData in CardDatabase.get_all_cards():
		if c.id.begins_with("M2-") or c.id.begins_with("M3-"):
			ids[c.id] = c
	var f := FileAccess.open("res://tests/m23_review/prints.psv",FileAccess.READ)
	assert(f)
	var columns := f.get_line().split("|").size()
	var seen := {}
	while not f.eof_reached():
		var line := f.get_line()
		if line.is_empty(): continue
		var r := line.split("|")
		code = r[0]
		assert(r.size() == columns and not seen.has(code))
		seen[code] = true
		check("实卡注册",true,ids.has(code))
		if not ids.has(code): continue
		inspect(ids[code],r)
		assert((ids[code] as CardData).id == r[0])
	assert(seen.size()==242)
	for id: String in ids:
		if not seen.has(id):
			code = id
			check("超出实物清单的编号",true,false)
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		var file := FileAccess.open(args[0],FileAccess.WRITE)
		assert(file)
		file.store_string(JSON.stringify(checks))
		file.close()
	print("M23_PRINTS rows=",seen.size()," current=",ids.size()," checks=",checks.size()," diff=",failures)
	quit(1 if failures else 0)

func keywords(c: CardData) -> String:
	var flags := {
		"瞬间":c.is_instant,"闪现":c.has_flash,"先攻":c.first_strike,"突袭":c.has_piercing,
		"防守":c.has_defense,"飞翔":c.has_flying,"进击":c.has_advance,"虔诚":c.is_devout,
		"回合唯一":c.is_round_unique,"场上唯一":c.is_unique_on_field,"圣域":c.is_sanctuary,
		"灵魂武装":c.has_soul_arm,"结界":c.is_enchant,"额外构筑":c.is_extra_deck,
		"持续":c.card_type == Enums.CardType.CONTINUOUS_SPELL,"卡组唯一":c.is_deck_unique,
		"埋伏":c.has_ambush
	}
	var values: Array[String] = []
	for k: String in flags:
		if flags[k]: values.append(k)
	return ",".join(values)

func printed_cost(c: CardData) -> String:
	var out := ""
	var free := c.total_cost
	for k: int in 6:
		if c.element_cost.has(k):
			out += COLORS[k]+str(c.element_cost[k])
			free -= int(c.element_cost[k])
	if free: out += "无"+str(free)
	if c.variable_cost: out += "无X"
	return out if out else "-"

func printed_colors(c: CardData) -> String:
	var out := COLORS[c.primary_element]
	if c.has_method("has_element"):
		for color: int in 6:
			if color != c.primary_element and c.call("has_element",color): out += COLORS[color]
	return out

func inspect(c: CardData, r: PackedStringArray) -> void:
	var kw := r[9].split(",",false)
	check("名称",r[1],c.card_name)
	check("属性",r[2],printed_colors(c))
	check("类型",r[5],TYPES[c.card_type])
	check("费用",r[4],printed_cost(c))
	check("标签顺序",r[8],",".join(c.subtypes))
	check("卡头能力",r[9],keywords(c))
	check("原印攻防",[int(r[6]),int(r[7])],[c.attack_power,c.defense_power])
	check("独立数字能力",[SHIELDS.get(code,0),RESISTS.get(code,0),REGEN.get(code,0),ARMY.get(code,0)],
		[c.shield_value,c.magic_resist,c.regeneration_value,c.army_limit])
	check("载具限制及容量",VEHICLE.get(code,["",0]),[c.boarding_trait,c.boarding_capacity])
	check("灵魂武装修正",[0,2 if code=="M3-40" else 0],[c.arm_ap_bonus,c.arm_dp_bonus])
	check("专用名称",DEDICATED.get(code,""),c.dedicated_target_name)
	check("正文",r[10].replace("↵","\n"),c.effect_text)
	check("注释",r[11],c.flavor_text)
	check("同版链接",r[12],c.reprint_of)
	check("图像可读",true,FileAccess.file_exists(c.art_path))
	var emblem := int(c.call("produced_mana")) if c.has_method("produced_mana") else int(c.primary_element)
	check("法力石徽章",r[3],"-" if emblem < 0 else COLORS[emblem])
	if r[5] == "阵型":
		check("阵型仅进入额外卡组",true,c.is_extra_deck,"构筑")
		return
	var charge := F.scene(code,"h=*,* f=-")
	check("第一张可充能",true,charge.place_card_as_mana(0,c),"充能")
	check("本回合不能再充能",false,charge.place_card_as_mana(0,c),"充能")
	check("充能后牌位与产出",[[code],[code],[COLORS.find(r[3])]],
		[F.ids(charge.hand[0]),F.ids(charge.stones[0]),charge.mana_zone[0]],"充能")
	var mana: Array = []
	for i in range(0,0 if r[4]=="-" else r[4].length(),2):
		var color := COLORS.find(r[4][i])
		assert(color >= 0)
		for j: int in int(r[4][i+1]): mana.append(color)
	var s := F.scene(code,"h=* f=-")
	s.mana_zone[0] = mana.duplicate()
	check("图示费用满足",true,can_pay(s,c),"费用")
	if not mana.is_empty():
		s.mana_zone[0] = mana.slice(0,-1)
		check("少一法力",false,can_pay(s,c),"费用")
		s.mana_zone[0].append(-1)
		check("无法力徽章不能补总数",false,can_pay(s,c),"费用")
	for color: int in 6:
		if color not in mana: continue
		s.mana_zone[0] = mana.duplicate()
		s.mana_zone[0][mana.find(color)] = Enums.Element.NEUTRAL
		check("总数足够但缺"+COLORS[color],false,can_pay(s,c),"费用")
	s.mana_zone[0] = mana.duplicate()
	for i: int in mana.size():
		if mana[i] == Enums.Element.NEUTRAL: s.mana_zone[0][i] = Enums.Element.EARTH
	check("通用费可用其他颜色",true,can_pay(s,c),"费用")
	if code == "M3-106":
		check("暗二不够宣言 X=1",false,can_pay(s,c,1),"费用")
		s.mana_zone[0].append(0)
		check("暗二火一可宣言 X=1",true,can_pay(s,c,1),"费用")
		check("暗二火一仍不足 X=2",false,can_pay(s,c,2),"费用")
	if r[5] in ["战魂","载具"]: inspect_unit(c,mana,kw)

func can_pay(s: GameState,c: CardData,x: int = -1) -> bool:
	if s.has_method("can_pay_hand"): return s.call("can_pay_hand",0,c,x)
	return ActionValidator.check_mana_threshold(c,s.mana_zone[0])

func inspect_unit(c: CardData,mana: Array,kw: PackedStringArray) -> void:
	var s := F.scene(code,"h=* f=-")
	s.mana_zone[0] = mana.duplicate()
	var played := PrintDuel.deploy(s,0,c,ATK,0,true)
	check("空场通常部署且不消耗法力",true,played and s.mana_zone[0]==mana,"使用")
	var repeated := F.scene(code,"h=* f=-")
	repeated.mana_zone[0] = mana.duplicate()
	if c.card_type == Enums.CardType.VEHICLE: repeated.used["vehicle_0"] = true
	else: repeated.has_summoned_spirit_this_turn = true
	check("同类名额已用，闪现例外","闪现" in kw,ActionValidator.can_play_card(repeated,0,c,ATK,0)==OK_PLAY,"使用")
	var duplicate := F.scene(code,"h=* a=* f=-")
	duplicate.mana_zone[0] = mana.duplicate()
	check("同名在场，唯一限制","场上唯一" not in kw,ActionValidator.can_play_card(duplicate,0,c,DEF,1)==OK_PLAY,"使用")
	var guard := F.scene(code,"a=* D=G1-07")
	var a: UnitInstance = guard.boards[0].attack_slots[0]
	check("敌防守区有单位禁止攻击玩家",false,ActionValidator.can_declare_attack(guard,a,PLAYER,-1)==OK_PLAY,"战斗")
	var defense := F.scene(code,"a=G1-07 A=*")
	var target: UnitInstance = defense.boards[1].attack_slots[0]
	check("防守可在攻击区拦截","防守" in kw,target in CombatResolver.defense_candidates(defense,defense.boards[0].attack_slots[0],PLAYER,-1),"战斗")
	var from_def := F.scene(code,"d=*")
	var u: UnitInstance = from_def.boards[0].defense_slots[0]
	# 古柏巨匠没有印刷的进击关键词，也给自己在内的己方战魂授予进击。
	check("进击可从防守区发起","进击" in kw or c.id == "M2-37",ActionValidator.can_declare_attack(from_def,u,PLAYER,-1)==OK_PLAY,"战斗")
