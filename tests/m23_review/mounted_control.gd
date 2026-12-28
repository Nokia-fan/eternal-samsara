extends SceneTree
## 401.2、600.3。乘员被其他玩家取得控制后，解放、返回手牌、移出都按真实归属。
const F := preload("res://tests/g1_review/fixture.gd")
const Groups := preload("res://core/VehicleGroups.gd")
const Units := preload("res://core/M1Units.gd")
const DEF := Enums.ZoneType.DEFENSE_ZONE
var checks := 0

func _init() -> void:
	run.call_deferred()

func verify(value: bool) -> void:
	checks += 1
	assert(value,str(checks))

func run() -> void:
	CardDatabase.initialize()
	for q in 2:
		var p := 1-q
		var s := F.scene("M2-18","")
		var host := F.place(s,"M2-18",p)
		var card := F.data("M2-16")
		verify(Groups.attach(s,host,card,null,q))
		var rider := Groups.passenger(host,0)
		verify(rider.owner_id == p and rider.true_owner() == q)
		verify(Groups.release(s,host,0,DEF,1))
		verify(rider == s.boards[p].defense_slots[1] and rider.true_owner() == q)
		verify(s.leave_field(rider,s.hand[p]))
		verify(s.hand[q] == [card] and s.hand[p].is_empty())
		var other := F.place(s,"M2-16",q)
		verify(Groups.attach(s,host,card,other))
		verify(other.owner_id == p and other.true_owner() == q)
		verify(Units.leave(s,other,s.removed[p]))
		verify(s.removed[q] == [card] and s.removed[p].is_empty())
		verify(Groups.attach(s,host,card,null,q))
		verify(s.leave_field(host,s.hand[p]))
		verify(s.hand[q] == [card,card] and s.hand[p] == [host.card_data])
	print("M23 控制权及乘员归属 %d 项通过"%checks)
	quit()
