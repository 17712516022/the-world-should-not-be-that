extends Node

## 自动接线（autoload）：关卡里不用再写 DemoWiring 那样的接线脚本。
## 信号发出来的时候现算要交给哪个物件，所以换关卡、关卡里动态加删物件都不用重新注册。
##
## 现在接的关系：
##   开关 switch_toggled -> 开关门 set_open
##
## 配对规则（门这边配）：
##   门的 switch_name 填了名字 -> 只认名字完全一样的那个开关
##   门的 switch_name 留空     -> 归本关离它最近的那个开关
##
## 一关里有多个开关、却只有一个门时，每个开关都会认为门归自己（离谁都不远），
## 这种关卡给门填 switch_name 就行。
##
## 以后要接别的物件（比如压力板 -> 单向平台），照 _on_switch_toggled 的写法
## 再连一条 EventBus 信号 + 一个配对函数即可。

func _ready() -> void:
	EventBus.switch_toggled.connect(_on_switch_toggled)


func _on_switch_toggled(is_on : bool, switch_node : Node2D) -> void:
	if not is_instance_valid(switch_node) or not switch_node.is_inside_tree():
		return

	var root := scene_root_of(switch_node)
	for door in find_doors(root):
		if door.switch_name != &"" and String(door.switch_name) != String(switch_node.name):
			continue
		if nearest_switch(door, root) != switch_node:
			continue
		door.set_open(is_on)


## 物件所在的“这一关”：往上爬到父节点是视口 / 窗口的那一层
static func scene_root_of(node : Node) -> Node:
	var current : Node = node
	while current.get_parent() != null and not (current.get_parent() is Viewport):
		current = current.get_parent()
	return current

## 这一关里所有的开关门
static func find_doors(root : Node) -> Array[SwitchDoor]:
	var found : Array[SwitchDoor] = []
	_collect_doors(root, found)
	return found

## 这一关里所有的开关
static func find_switches(root : Node) -> Array[Switch]:
	var found : Array[Switch] = []
	_collect_switches(root, found)
	return found

## 离这个门最近的开关；距离一样时按节点名比一次，保证每帧算出来都一样
static func nearest_switch(door : Node2D, root : Node) -> Node2D:
	var best : Node2D = null
	var best_distance : float = INF
	for node in find_switches(root):
		var distance : float = door.global_position.distance_squared_to(node.global_position)
		if distance < best_distance:
			best = node
			best_distance = distance
		elif is_equal_approx(distance, best_distance) and best != null and String(node.name) < String(best.name):
			best = node
	return best

## 撞到开关门就不再往下钻：物件自己的子节点里不会再有同类物件
static func _collect_doors(root : Node, out : Array[SwitchDoor]) -> void:
	for child in root.get_children():
		if child is SwitchDoor:
			out.append(child)
		else:
			_collect_doors(child, out)

static func _collect_switches(root : Node, out : Array[Switch]) -> void:
	for child in root.get_children():
		if child is Switch:
			out.append(child)
		else:
			_collect_switches(child, out)
