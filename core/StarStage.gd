class_name StarStage
extends Resource
## 策划用的片段。实卡旁注、试写台词和玩家任务分别保存。
@export var key: String
@export var title: String
@export var place: String
@export var art: String
@export var rival: String
@export var opponent_label: String
@export var guards: Array[String] = []
@export var attackers: Array[String] = []
@export var formation: String
@export var cards: Array[String] = []
@export_multiline var evidence: String
@export_multiline var scene: String
@export var speaker: String
@export_multiline var invitation: String
@export_multiline var goal: String
@export var aid_title: String
@export var aid_image: String
@export_multiline var condition: String
@export_multiline var aid_line: String
@export_multiline var aid_effect: String
@export_multiline var ending: String
@export var endings: Dictionary[String, String] = {}
@export_multiline var retry_tip: String
