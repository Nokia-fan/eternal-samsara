extends RefCounted

## 一次灵石起动，绑定实卡本次进区的编号。209.3.d–f、305.8
## 入链即占用次数，结算时检查实际对象，不因来源离场取消独立效果。
var state: GameState
var owner: int
var serial: int
var source: CardData
var turn: int
var use_key: String
var effect: Callable
## 303.2 可增加对象时，下一步先生成另一个完整命令，不提前消费次数。
var extend_targets := Callable()
var pay_cost := Callable()
var declared := false
var completed := false

func _init(s: GameState, p: int, id: int, card: CardData, key: String, command: Callable) -> void:
	state = s
	owner = p
	serial = id
	source = card
	turn = s.current_turn
	use_key = key
	effect = command

func declare(player: int, card: CardData) -> bool:
	if declared or completed or player != owner or card != source or state.current_turn != turn: return false
	if not state.has_priority(owner) or state.used.has(use_key): return false
	var index := state.stone_index(owner,serial)
	if index < 0 or state.stones[owner][index] != source: return false
	if pay_cost.is_valid() and not pay_cost.call(): return false
	state.used[use_key] = true
	declared = true
	return true

## Callable 对目标实例是弱引用。将本命令绑定为参数，菜单与连锁存活时保持有效。
func as_callable() -> Callable:
	return execute.bind(self)

func execute(_command: RefCounted) -> Dictionary:
	if completed or state.current_turn != turn or state.is_game_over: return {}
	if not declared and not declare(owner,source): return {}
	if not state.can_resolve_effect_for(owner): return {}
	completed = true
	var follow: Variant = effect.call()
	return follow if follow is Dictionary else {}
