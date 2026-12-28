extends SceneTree
## 手动抄录的边界值与反例。搭建局面后只调用出牌门槛与实际法力石操作。
const F := preload("res://tests/g1_review/fixture.gd")
var tested := 0

func _init() -> void:
	run.call_deferred()

func check_cost(label: String, s: GameState, id: String, expected: int, paid: bool) -> void:
	var card := F.data(id)
	var actual := s.hand_total(0,card)
	var met := s.can_pay_hand(0,card)
	assert(actual == expected and met == paid,"%s %s 期望 %d/%s 实际 %d/%s"%[id,label,expected,paid,actual,met])
	tested += 1
	print("PASS|",id,"|",label,"|",actual,"|",met)

func run() -> void:
	CardDatabase.initialize()
	for id: String in ["M3-31","G2-26"]:
		check_cost("已受伤19",F.scene("","l=11 f=1100"),id,7,false)
		check_cost("已受伤20",F.scene("","l=10 f=1100"),id,4,true)
		check_cost("缺水",F.scene("","l=10 f=1000"),id,4,false)
	for id: String in ["M2-114","G2-259"]:
		var s := F.scene("","f=55 a=M2-16,M2-36")
		s.boards[0].deploy_formation(F.data(id))
		check_cost(id+" 免摇滚",s,"M2-108",0,true)
		check_cost(id+" 免摇滚",s,"M3-105",0,true)
		check_cost(id+" 歌手不减",s,"M2-69",3,false)
		s.boards[0].remove_formation()
		check_cost(id+" 退场",s,"M2-108",7,false)
		s = F.scene("","f=50 a=M2-16,M2-36")
		s.boards[0].deploy_formation(F.data(id))
		check_cost(id+" 缺暗",s,"M2-108",7,false)
		s = F.scene("","f=55 a=M2-16")
		s.boards[0].deploy_formation(F.data(id))
		check_cost(id+" 仅一位歌手",s,"M2-108",7,false)
	for id: String in ["M3-16","G2-58"]:
		var s := F.scene("","a="+id+" f=0000")
		check_cost(id+" 缺原色且数量不足",s,"M3-16",5,false)
		check_cost(id+" 任意色",s,"M3-25",4,true)
		s.mana_zone[0][2] = -1
		check_cost(id+" 无徽章不产生法力",s,"M3-25",4,false)
		s.mana_zone[0][2] = 0
		var u: UnitInstance = s.boards[0].attack_slots[0]
		u.effects_suppressed_this_turn = true
		check_cost(id+" 失效",s,"M3-25",4,false)
		s = F.scene("","a="+id+" f=0")
		s.mana_zone[0].append_array([0,0,0])
		check_cost(id+" 自由法力保留原色",s,"M3-25",4,false)
		s.mana_zone[0][1] = 1
		check_cost(id+" 一石补一色",s,"M3-25",4,true)
	for id: String in ["M3-119","G2-61"]:
		check_cost("有水",F.scene("","f=1200"),id,4,true)
		check_cost("无水",F.scene("","f=0200"),id,5,false)
		check_cost("神域只减无属性",F.scene("","f=0200 m=M3-85"),id,4,true)
		check_cost("神域与水并用",F.scene("","f=120 m=M3-85"),id,3,true)
	check_cost("神域不减非神",F.scene("","f=100 m=M3-85"),"M3-25",4,false)
	check_cost("神域不影响对方",F.scene("","f=3000 M=M3-85"),"M3-56",5,false)
	print("M23_COSTS_OK ",tested)
	quit()
