extends SubViewport

## 五关的顺序：站在出口判定区里按 E 进下一关。
## 关卡节点固定叫 level，用 scene_file_path 认出当前是第几关。
## 换关只替换 level 这一个子节点：IDE、子视口、相机、碰撞体列表都跟着自动刷新。

const LEVELS: Array[String] = [
	"res://Scene/Level/level1.tscn",
	"res://Scene/Level/Level6.tscn",#离家出走
	"res://Scene/Level/Level7.tscn",#队友别卡我视野
	"res://Scene/Level/Level8.tscn",#有几个真的？
	"res://Scene/Level/Level9.tscn",#空气墙？
	"res://Scene/Level/Level10.tscn",#如履薄冰
	"res://Scene/Level/Level11.tscn",#无用
	"res://Scene/Level/Level12.tscn",#找找找
	"res://Scene/Level/Level13.tscn",#蚂蚁
	
	"res://Scene/Level/level2.tscn",
	"res://Scene/Level/level3.tscn",
	"res://Scene/Level/level4.tscn",
	"res://Scene/Level/level5.tscn",
]

const TITLES: Array[String] = [
	"position：把碰撞体挪回该在的位置",
	"rotation：把转错方向的碰撞体转回来",
	"scale：把太短的碰撞体拉到两边",
	"enabled / one_way：开关碰撞体与单向平台",
	"综合：把五样连着用一遍",
]

const LEVEL_ROOT := "level"

var _index: int = -1
var _switching: bool = false


func _ready() -> void:
	EventBus.player_interact.connect(_on_player_interact)
	EventBus.key_picked.connect(_on_key_picked)
	_index = _current_index()
	if _index >= 0:
		_announce.call_deferred()


## 当前实例化的关卡排在第几号；场景里摆的不是这五关（比如 demo）就返回 -1，本脚本不管它
func _current_index() -> int:
	var current := get_node_or_null(LEVEL_ROOT)
	if current == null:
		return -1
	return LEVELS.find(current.scene_file_path)


func _on_player_interact(_body: Node2D, target: Node2D) -> void:
	if _index < 0 or _switching or not (target is Exit):
		return
	if _index + 1 >= LEVELS.size():
		_announce("已经是最后一关，全部完成。")
		return
	_index += 1
	_load_level(_index)


## 拿到钥匙时在状态栏提示；真正能不能进门由出口自己的 requires_key 判断
func _on_key_picked(_key_node: Node2D) -> void:
	var editor := get_tree().get_first_node_in_group("code_editor") as CodeEditor
	if editor == null:
		return
	editor.show_message("已拿到钥匙，需要钥匙的出口解锁了。")


func _load_level(index: int) -> void:
	_switching = true

	var old := get_node_or_null(LEVEL_ROOT)
	if old != null:
		remove_child(old)
		old.queue_free()

	var packed := load(LEVELS[index]) as PackedScene
	if packed == null:
		push_error("LevelFlow：加载关卡失败 %s" % LEVELS[index])
		_switching = false
		return

	var level := packed.instantiate()
	level.name = LEVEL_ROOT
	add_child(level)

	_switching = false
	_announce()


## 换关后清空代码区、把焦点还给编辑器，并在状态栏提示第几关
func _announce(extra: String = "") -> void:
	var editor := get_tree().get_first_node_in_group("code_editor") as CodeEditor
	if editor == null:
		return

	editor.text = ""
	editor.set_caret_line(0)
	editor.set_caret_column(0)

	var message := "第 %d / %d 关：%s" % [_index + 1, LEVELS.size(), TITLES[_index]]
	if not extra.is_empty():
		message += "（%s）" % extra
	editor.show_message(message)
	# IDE 收起来的时候不抢焦点：看不见的编辑器拿到焦点，按键会被当成打字吞掉
	if editor.is_visible_in_tree():
		editor.grab_focus()
