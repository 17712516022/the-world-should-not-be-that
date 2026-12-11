extends SubViewport

## 关卡顺序：站在出口判定区里按 E 进下一关。
## 关卡节点固定叫 level，用 scene_file_path 认出当前是第几关。
## 换关只替换 level 这一个子节点：IDE、子视口、相机、碰撞体列表都跟着自动刷新。
##
## 换关中间垫一层方块溶解（VFX/LevelDissolveVFX.gd，挂在 Scene/ViewPort/SubViewport.tscn 上）：
## 先等整块面板被吃掉，再在全黑的那一帧换节点，然后从中间长回来。

const LEVELS: Array[String] = [
	"res://Scene/Level/level1.tscn",
	"res://Scene/Level/level2.tscn",
	"res://Scene/Level/level3.tscn",
	"res://Scene/Level/level4.tscn",
	"res://Scene/Level/Level6.tscn",#离家出走
	"res://Scene/Level/Level7.tscn",#队友别卡我视野
	"res://Scene/Level/Level8.tscn",#有几个真的？
	"res://Scene/Level/Level9.tscn",#空气墙？
	"res://Scene/Level/Level10.tscn",#如履薄冰
	"res://Scene/Level/Level11.tscn",#无用
	"res://Scene/Level/Level12.tscn",#找找找
	"res://Scene/Level/Level13.tscn",#蚂蚁
	"res://Scene/Level/Level14.tscn",#Switch
	"res://Scene/Level/Level15.tscn",#箱子
	"res://Scene/Level/Level16.tscn",#炼狱
	"res://Scene/Level/Level17.tscn",#登神
	"res://Scene/Level/Level18.tscn",#牙齿
	"res://Scene/Level/Level19.tscn",#让我们向下
	"res://Scene/Level/Level20.tscn",#快过来
	"res://Scene/Level/Level21.tscn",#Switch大师
	"res://Scene/Level/Level23.tscn",#压力板
	"res://Scene/Level/Level22.tscn",#我需要视野
	"res://Scene/Level/Level24.tscn",#你走
	"res://Scene/Level/Level25.tscn",#归去来兮
	"res://Scene/Level/Level26.tscn",#焦头烂额
	"res://Scene/Level/Level27.tscn",#滑翔机
	"res://Scene/Level/Level28.tscn",#飞起来
	"res://Scene/Level/Level29.tscn",#这关真的没有问题吗？
	
	"res://Scene/Level/Level30.tscn",#激发区
	"res://Scene/Level/Level31.tscn",#5秒
	"res://Scene/Level/Level32.tscn",#下沉地面
	"res://Scene/Level/Level33.tscn",#虚幻
	"res://Scene/Level/Level34.tscn",#shoot
	"res://Scene/Level/Level35.tscn",#有提示
	"res://Scene/Level/Level36.tscn",#似敌似友
	"res://Scene/Level/Level37.tscn",#结束了
	
]

## 状态栏显示的关卡名，顺序必须和 LEVELS 一一对应（第 N 个就是第 N 关）。
## 教学关的描述沿用原来的写法，后面的关卡名就是 LEVELS 里每行末尾那句注释。
const TITLES: Array[String] = [
	"position",
	"rotation",
	"scale",
	"单向平台",
	"离家出走",
	"队友别卡我",
	"有几个真的？",
	"空气墙？",
	"如履薄冰",
	"无用",
	"找找找",
	"蚂蚁",
	"Switch",
	"箱子",
	"炼狱",
	"登神",
	"牙齿",
	"让我们向下",
	"快过来",
	"Switch大师",
	"压力板",
	"我需要视野",
	"你走",
	"归去来兮",
	"焦头烂额",
	"滑翔机",
	"飞起来",
	"这关真的没有问题吗？",
	"激发区",
	"5秒",
	"下沉地面",
	"虚幻",
	"shoot",
	"有提示",
	"似敌似友",
	"结束了",
]

const LEVEL_ROOT := "level"

## 换关溶解层所在的组（Scene/ViewPort/SubViewport.tscn 的 LevelDissolve 节点）
const DISSOLVE_GROUP := "level_dissolve"
## 进关时在子视口中央浮出的关卡名（Scene/ViewPort/SubViewport.tscn 的 LevelTitle 节点）
const TITLE_GROUP := "level_title"
## 从标题进关时的落地过场（VFX/EntryTransition.gd）：它盖着屏幕时先别浮名字
const ENTRY_GROUP := "entry_transition"
## 全黑之后多停一拍再揭开，让新关卡先渲染一帧、贴图先更上来
const COVER_HOLD := 0.06

var _index: int = -1
var _switching: bool = false


func _ready() -> void:
	# 关卡曲：换关、重开都还是同一首，不会重头播
	AudioManager.play_level_bgm()
	EventBus.player_interact.connect(_on_player_interact)
	EventBus.key_picked.connect(_on_key_picked)
	_index = _current_index()
	# 先把「显示碰撞」按回默认，换关卡节点时它读到的就是关
	_reset_collision_display()
	# 从标题「继续游戏」进来的话，再把场景里摆的关卡换成存档那一关
	var from_title := _apply_pending_start()
	if _index >= 0:
		# 从标题开的局要立刻落档：新游戏会把旧进度覆盖成第 1 关。
		# 直接跑 test.tscn 调试时没有起点，就不动存档
		if from_title:
			_save_progress()
		_announce.call_deferred()

## 当前实例化的关卡排在第几号；场景里摆的不是这些关卡（比如 demo）就返回 -1，本脚本不管它
func _current_index() -> int:
	var current := get_node_or_null(LEVEL_ROOT)
	if current == null:
		return -1
	return LEVELS.find(current.scene_file_path)


## 标题点「继续游戏」时 SaveManager 留了起点：场景里默认摆的是 level1，
## 这里先换成存档那一关，再按正常进关流程报关卡。
## 换节点和按 E 过关共用 _replace_level，别的子节点照旧自动刷新。
## 返回这一局是不是从标题点按钮开的（是的话要马上写存档）。
func _apply_pending_start() -> bool:
	var start := SaveManager.consume_pending_start()
	var index := int(start["index"])
	if index < 0:
		return false

	# 关卡列表顺序改过的话，按存档里的路径找回同一关；找不到再退回存下的序号
	var path := str(start["path"])
	if not path.is_empty():
		var by_path := LEVELS.find(path)
		if by_path >= 0:
			index = by_path
	index = clampi(index, 0, LEVELS.size() - 1)

	if index != _index:
		var packed := load(LEVELS[index]) as PackedScene
		if packed == null:
			push_error("LevelFlow：加载关卡失败 %s" % LEVELS[index])
			return true
		_index = index
		_replace_level(packed)
	return true


## 进关后把当前关卡写进存档：从标题开的局和按 E 过的关走同一条路
func _save_progress() -> void:
	if _index >= 0 and _index < LEVELS.size():
		SaveManager.save_level(_index, LEVELS[_index])


func _on_player_interact(_body: Node2D, target: Node2D) -> void:
	if _index < 0 or _switching or not (target is Exit):
		return
	if _index + 1 >= LEVELS.size():
		# 最后一关的出口只是提示，人还停在这一关：状态栏报一声就好，不再浮关卡名
		_announce(Text.message(&"level.last"), false)
		return
	_index += 1
	_switch_level(_index)


## 拿到钥匙时在状态栏提示；真正能不能进门由出口自己的 requires_key 判断
func _on_key_picked(_key_node: Node2D) -> void:
	var editor := get_tree().get_first_node_in_group("code_editor") as CodeEditor
	if editor == null:
		return
	editor.show_message(Text.message(&"key.picked"))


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

	await _swap_with_dissolve(packed)
	if not is_instance_valid(self):
		return

	# 先放开交互再报关卡：_announce 万一出错（比如 TITLES 越界）也不会把 _switching 卡死
	_switching = false
	_announce()


## 重开当前关（暂停菜单的「重启关卡」）：把关卡节点换成同一关的新实例。
## 关卡序号和存档都不动，只是这一关从头来一遍；清代码和报关卡号和换关一样。
func restart_level() -> void:
	if _switching or _index < 0 or _index >= LEVELS.size():
		return

	var packed := load(LEVELS[_index]) as PackedScene
	if packed == null:
		push_error("LevelFlow：加载关卡失败 %s" % LEVELS[_index])
		return

	_switching = true
	await _swap_with_dissolve(packed)
	if not is_instance_valid(self):
		return
	_switching = false
	_announce()


## 溶解盖住面板 → 全黑那一帧换关卡节点 → 从中间长回来。
## 换关和重开当前关共用这一段，调用前 _switching 已经置 true。
func _swap_with_dissolve(packed: PackedScene) -> void:
	# 上一关的名字还在慢慢淡的话先收掉：溶解要盖住整块面板，别让名字浮在它上面
	_hide_level_title()

	var dissolve := _dissolve()
	if dissolve != null:
		await dissolve.play_out()
		if not is_instance_valid(self):
			return

	# 全黑这一帧换关卡：先把「显示碰撞」按回默认的关，新关卡实例化时读到的就是关
	_reset_collision_display()
	_replace_level(packed)
	_save_progress()

	if dissolve != null:
		# 全黑里多停一拍，让新关卡先渲染一帧再揭开
		await get_tree().create_timer(COVER_HOLD).timeout
		if not is_instance_valid(self):
			return
		await dissolve.play_in()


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


## 进入关卡时把碰撞显示清干净：探针收掉并补满每关的次数、IDE 的选中也取消。
## 已经画着碰撞体的节点跟着重画（换关时调用点在全黑那一帧，旧关卡的碰撞体是在遮罩底下消失的）
func _reset_collision_display() -> void:
	EventBus.reset_peek()
	# 选中是上一关的节点，换关后必然失效；侧边栏重新点一次就从新的关卡里选
	EventBus.set_inspect_target(null)


## 换关后清空代码区、把按键交还给子视口、在状态栏提示第几关，
## 并让子视口中央浮出关卡名（show_title 为 false 时只报状态栏，不浮名字）。
func _announce(extra: String = "", show_title: bool = true) -> void:
	# TITLES 和 LEVELS 一样长，后面新加的关卡还没起名就先显示「未命名」，别让越界把状态栏打空
	var title : String = TITLES[_index] if _index >= 0 and _index < TITLES.size() else Text.message(&"level.unnamed")
	if show_title:
		_show_level_title(title)

	var editor := get_tree().get_first_node_in_group("code_editor") as CodeEditor
	if editor == null:
		return

	editor.text = ""
	editor.set_caret_line(0)
	editor.set_caret_column(0)

	var message := "第 %d / %d 关：%s" % [_index + 1, LEVELS.size(), title]
	if not extra.is_empty():
		message += "（%s）" % extra
	editor.show_message(message)
	# 进入关卡默认激活子视口：焦点留在编辑器 / 搜索框里的话，A / D 会被当成打字吞掉
	get_tree().root.gui_release_focus()


## 在子视口中央浮出关卡名。从标题进关时底下还压着开机 / 雪花过场，
## 等它收尾再浮，免得名字在雪花里闪一下。
func _show_level_title(title: String) -> void:
	var banner := get_tree().get_first_node_in_group(TITLE_GROUP) as LevelTitleVFX
	if banner == null:
		return

	var entry := get_tree().get_first_node_in_group(ENTRY_GROUP) as EntryTransition
	if entry != null and entry.visible:
		await entry.finished
		if not is_instance_valid(self):
			return

	banner.show_title(title, _index + 1, LEVELS.size())


## 换关 / 重开前先把名字收掉
func _hide_level_title() -> void:
	var banner := get_tree().get_first_node_in_group(TITLE_GROUP) as LevelTitleVFX
	if banner != null:
		banner.hide_now()
