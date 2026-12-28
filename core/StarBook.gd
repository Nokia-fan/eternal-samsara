extends Resource
## 顺序仅供阅读，与关卡进度、卡组和世界档案解锁相互独立。
const Excerpt := preload("res://core/StarExcerpt.gd")
@export var entries: Array[Excerpt] = []

func section_starts() -> Array[int]:
	var starts: Array[int] = []
	for i in entries.size():
		if i == 0 or entries[i].thread_name != entries[i-1].thread_name:
			starts.append(i)
	return starts
