extends SubViewport

## 关卡顺序：站在出口判定区里按 E 进下一关。
## 关卡节点固定叫 level，用 scene_file_path 认出当前是第几关。
## 换关只替换 level 这一个子节点：IDE、子视口、相机、碰撞体列表都跟着自动刷新。
##
## 换关中间垫一层方块溶解（VFX/LevelDissolveVFX.gd，挂在 Scene/ViewPort/SubViewport.tscn 上）：
## 先等整块面板被吃掉，再在全黑的那一帧换节点，然后从中间长回来。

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

## 状态栏显示的关卡名，顺序必须和 LEVELS 一一对应（不是按文件序号排的）。
## 6~13 关的标题就是 LEVELS 里每行末尾那句注释。
const TITLES: Array[String] = [
	"position：把碰撞体挪回该在的位置",
	"离家出走",
	"队友别卡我视野",
	"有几个真的？",
	"空气墙？",
	"如履薄冰",
	"无用",
	"找找找",
	"蚂蚁",
	"rotation：把转错方向的碰撞体转回来",
	"scale：把太短的碰撞体拉到两边",
	"enabled / one_way：开关碰撞体与单向平台",
	"综合：把五样连着用一遍",
]

const LEVEL_ROOT := "level"

## 换关溶解层所在的组（Scene/ViewPort/SubViewport.tscn 的 LevelDissolve 节点）
const DISSOLVE_GROUP := "level_dissolve"
## 全黑之后多停一拍再揭开，让新关卡先渲染一帧、贴图先更上来
const COVER_HOLD := 0.06

var _index: int = -1
var _switching: bool = false


func _ready() -> void:
	EventBus.player_interact.connect(_on_player_interact)
	EventBus.key_picked.connect(_on_key_picked)
	_index = _current_index()
	_reset_collision_display()
	if _index >= 0:
		_announce.call_deferred()


## 当前实例化的关卡排在第几号；场景里摆的不是这些关卡（比如 demo）就返回 -1，本脚本不管它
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
	_switch_level(_index)


## 拿到钥匙时在状态栏提示；真正能不能进门由出口自己的 requires_key 判断
func _on_key_picked(_key_node: Node2D) -> void:
	var editor := get_tree().get_first_node_in_group("code_editor") as CodeEditor
	if editor == null:
		return
	editor.show_message("已拿到钥匙，需要钥匙的出口解锁了。")


## 换关：读好下一关 → 溶解盖住面板 → 全黑时换节点 → 从中间长回来 → 清代码、报关卡。
## _switching 跨整段保持 true，过场里再按 E 不会叠第二次。
func _switch_level(index: int) -> void:
	_switching = true

	# 先把下一关读进内存：第一次进某关要解码贴图，塞在全黑那段里会卡住不动
	var packed := load(LEVELS[index]) as PackedScene
	if packed == null:
		push_error("LevelFlow：加载关卡失败 %s" % LEVELS[index])
		_switching = false
		return

	var dissolve := _dissolve()
	if dissolve != null:
		await dissolve.play_out()
		if not is_instance_valid(self):
			return

	# 全黑这一帧换关卡：先把「显示碰撞」按回默认的关，新关卡实例化时读到的就是关
	_reset_collision_display()
	_replace_level(packed)

	if dissolve != null:
		# 全黑里多停一拍，让新关卡先渲染一帧再揭开
		await get_tree().create_timer(COVER_HOLD).timeout
		if not is_instance_valid(self):
			return
		await dissolve.play_in()

	# 先放开交互再报关卡：_announce 万一出错（比如 TITLES 越界）也不会把 _switching 卡死
	_switching = false
	_announce()


## 只换 level 这一个子节点，别的（IDE / 子视口 / 相机 / 碰撞体列表）跟着自动刷新
func _replace_level(packed: PackedScene) -> void:
	var old := get_node_or_null(LEVEL_ROOT)
	if old != null:
		remove_child(old)
		old.queue_free()

	var level := packed.instantiate()
	level.name = LEVEL_ROOT
	add_child(level)


## 溶解层挂在 SubViewport.tscn 的根节点上，不在这个 SubViewport 底下，用组找
func _dissolve() -> LevelDissolveVFX:
	return get_tree().get_first_node_in_group(DISSOLVE_GROUP) as LevelDissolveVFX


## 进入关卡默认只看渲染画面：模式归零，已经画着碰撞体的节点跟着重画
## （换关时调用点在全黑那一帧，旧关卡的碰撞体是在遮罩底下消失的）
func _reset_collision_display() -> void:
	EventBus.collision_display_visible = false
	EventBus.collision_display_changed.emit(false)


## 换关后清空代码区、把按键交还给子视口，并在状态栏提示第几关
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
	# 进入关卡默认激活子视口：焦点留在编辑器 / 搜索框里的话，A / D 会被当成打字吞掉
	get_tree().root.gui_release_focus()
