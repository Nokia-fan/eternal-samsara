extends SceneTree

## 白皮书 206.1.d、804.7、828。直接检查逐枚身份和跨区修正，配合 counters.psv 的真实施放。
const F := preload("res://tests/g1_review/fixture.gd")
const T := preload("res://tests/m23_review/trial.gd")
const Marks := preload("res://core/FieldCounters.gd")
const Field := preload("res://core/M23Field.gd")
var checks := 0
var failed: Array[String] = []

func _init() -> void:
	CardDatabase.initialize()
	_stones()
	_hosts()
	_native()
	_lethal()
	print("M23_MARKS checks=",checks," failures=",failed)
	quit(0 if failed.is_empty() else 1)

func check(ok: bool,why: String) -> void:
	checks += 1
	if not ok: failed.append(why)

func _stones() -> void:
	var s := F.scene("M3-94","a=13 f=-")
	var u := T.at(s,"a1")
	u.add_named_counter("血红")
	u.adjust_counters(1,2)
	check(s.leave_field(u,s.stones[0]),"战魂移到法力区")
	var e := Field.entries(s,0,F.data("M2-121"),[0])[0]
	check(e.kind == "stone" and Marks.list(s,e) == u.counter_list(),"转石保留两枚原指示物")
	var first := Marks.list(s,e)[0]
	check(Marks.add(s,e,"水晶"),"石上另放水晶")
	check(Marks.remove(s,0,F.data("M1-138"),e,first),"移除原血红")
	check(not Marks.remove(s,0,F.data("M1-138"),e,first),"不能重复移除")
	var moved := F.place(s,"13")
	check(s.take_stone(0,0,moved) == moved.card_data,"法力区返回战区")
	check(not Marks.present(s,e) and s.stone_marks.is_empty(),"石位记录不残留")
	check(moved.current_ap == 2 and moved.max_dp == 4 and moved.current_dp == 4,"重获攻防修正，未重复计算")
	var marks := moved.counter_list()
	check(marks.size() == 2 and marks[1].name == "水晶","保留战斗修正和额外附着水晶")
	moved.add_named_counter("血红")
	check(moved.counter_list()[2].serial > marks[0].serial,"新标记不复用原序号")
	check(s.leave_field(moved,s.stones[0]),"再次移至法力区")
	s.move_stone_out(0,0,"grave")
	check(s.stone_marks.is_empty() and F.ids(s.graveyard[0]) == ["G1-13"],"离场仅牌入墓，不携带指示物")

func _hosts() -> void:
	var s := T.setup("M3-94","a=13 j=a1:M3-40 k=a1:M2-93 m=M3-75 b=M3-111 s=07")
	var c := F.data("M2-121")
	var all := Field.entries(s,0,c,[0])
	check(all.size() == 6,"战魂、武装、结界、持续魔法、阵型和石各一")
	for e: Dictionary in all:
		check(Marks.add(s,e,"水晶") and Marks.add(s,e,"血红"),"可单独放置两种 "+e.label)
		var exposed := Marks.list(s,e)
		exposed[0].name = "改动读取结果"
		check(Marks.list(s,e)[0].name == "水晶","外部读取不能改原件 "+e.label)
	var remove := func(e: Dictionary,mark: Dictionary) -> bool: return Marks.remove(s,0,c,e,mark)
	var choices := Marks.options(s,0,c,[0],"只移除血红",remove,"血红")
	check(choices.size() == 6,"按名称过滤六张上的血红")
	for key: String in choices:
		check(choices[key].call(),"逐件移除 "+key)
	for e: Dictionary in all:
		check(Marks.list(s,e).size() == 1 and Marks.list(s,e)[0].name == "水晶","仅水晶保留 "+e.label)
	var magic := Marks.magic(s,0,0)
	var old := Marks.list(s,magic)[0]
	s.boards[0].remove_magic(0)
	s.boards[0].place_magic(magic.card,0)
	check(not Marks.remove(s,0,c,magic,old) and Marks.list(s,Marks.magic(s,0,0)).is_empty(),"同名新魔法不继承旧牌的标记")
	s.boards[0].remove_formation()
	s.boards[0].deploy_formation(F.data("M3-111"))
	check(s.boards[0].formation_marks.is_empty(),"重新部署阵型清空标记")

func _native() -> void:
	var s := F.scene("S3-04","m=S3-04")
	var e := Marks.magic(s,0,0)
	for i in 3:
		Marks.add(s,e,"灵能")
	var old := Marks.list(s,e)[0]
	Marks.add(s,e,"水晶")
	check(s.boards[0].magic_counters[0] == 3,"不同种水晶不扩大原生灵能数量")
	check(Marks.spend_magic(s,0,0,"灵能",3),"消费三枚灵能")
	check(Marks.list(s,e).size() == 1 and Marks.list(s,e)[0].name == "水晶","留下一枚水晶")
	Marks.add(s,e,"灵能")
	check(not Marks.remove(s,0,F.data("M2-121"),e,old),"原生指示物不能由补放的另一枚替代")
	check(s.boards[0].magic_counters[0] == 1,"新放的一枚保持原样")

func _lethal() -> void:
	var s := F.scene("M2-121","a=13")
	var e := Field.entries(s,0,F.data("M2-121"),[0])[0]
	e.unit.adjust_counters(0,2)
	e.unit.current_dp -= 2
	var mark := Marks.list(s,e)[0]
	check(Marks.remove(s,0,F.data("M2-121"),e,mark),"移除增加防御的标记")
	check(s.boards[0].attack_slots[0] == null and F.ids(s.graveyard[0]) == ["G1-13"],"防御归零进入墓地")
