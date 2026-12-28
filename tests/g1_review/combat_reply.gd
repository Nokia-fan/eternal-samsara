extends "res://tests/g1_review/arena.gd"

## 与主表共用四个局面。只改变交战窗口的选择，单独记录主动响应后的结果。
func planned_response(s: GameState) -> String:
	if s.current_phase == Enums.Phase.COMBAT_SUB and s.response_player == 0 and answers == 0:
		if case_id in ["50","50.revive"]: return "51"
		if case_id in ["61","61.high"]: return "07"
	return super.planned_response(s)
