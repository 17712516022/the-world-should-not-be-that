extends Node

## 自动接线（autoload）：关卡里不用再写 DemoWiring 那样的接线脚本。
## 信号发出来的时候现算要交给哪个物件，所以换关卡、关卡里动态加删物件都不用重新注册。
##
## 现在接的关系：
##   开关   switch_toggled          -> 开关门 set_open
##   压力板 pressure_plate_changed  -> 压力门 set_pressed
##   激发区 zone_activated          -> 激发门 set_open(true)
##   激发区 zone_deactivated        -> 激发门 set_open(false)
##
## 配对规则（门这边配）：
##   门填了 switch_name / plate_name / zone_name -> 只认名字完全一样的那个开关 / 压力板 / 激发区
##   留空                                        -> 归本关离它最近的那个开关 / 压力板 / 激发区
##
## 一关里有多个开关（压力板 / 激发区）、却只有一个门时，每个开关都会认为门归自己（离谁都不远），
## 这种关卡给门填名字就行。
##
## 以后要接别的物件，照这几条连法再加一条 EventBus 信号 + 一个配对函数即可。

func _ready() -> void:
	EventBus.switch_toggled.connect(_on_switch_toggled)
	EventBus.pressure_plate_changed.connect(_on_pressure_plate_changed)
	EventBus.zone_activated.connect(_on_zone_activated)
	EventBus.zone_deactivated.connect(_on_zone_deactivated)


func _on_switch_toggled(is_on : bool, switch_node : Node2D) -> void:
	if not is_instance_valid(switch_node) or not switch_node.is_inside_tree():
		return

	var root := scene_root_of(switch_node)
	for door in find_switch_doors(root):
		# 填了名字就只认名字，不再看距离；留空才按最近的开关配
		if door.switch_name != &"":
			if String(door.switch_name) != String(switch_node.name):
				continue
		elif nearest_switch(door, root) != switch_node:
			continue
		door.set_open(is_on)


func _on_pressure_plate_changed(pressed : bool, plate : Node2D, _body : Node2D) -> void:
	if not is_instance_valid(plate) or not plate.is_inside_tree():
		return

	var root := scene_root_of(plate)
	for door in find_pressure_doors(root):
		# 填了名字就只认名字，不再看距离；留空才按最近的压力板配
		if door.plate_name != &"":
			if String(door.plate_name) != String(plate.name):
				continue
		elif nearest_plate(door, root) != plate:
			continue
		door.set_pressed(pressed)


func _on_zone_activated(zone : Node2D) -> void:
	_set_trigger_doors(zone, true)


func _on_zone_deactivated(zone : Node2D) -> void:
	_set_trigger_doors(zone, false)


## 激发区的状态直接给激发门；开多久由激发区自己的 active_duration（默认 5 秒）决定，
## 门只是跟着开 / 关，不另算一份时间。
func _set_trigger_doors(zone : Node2D, open : bool) -> void:
	if not is_instance_valid(zone) or not zone.is_inside_tree():
		return

	var root := scene_root_of(zone)
	for door in find_trigger_doors(root):
		# 填了名字就只认名字，不再看距离；留空才按最近的激发区配
		if door.zone_name != &"":
			if String(door.zone_name) != String(zone.name):
				continue
		elif nearest_zone(door, root) != zone:
			continue
		door.set_open(open)


## 物件所在的“这一关”：往上爬到父节点是视口 / 窗口的那一层
static func scene_root_of(node : Node) -> Node:
	var current : Node = node
	while current.get_parent() != null and not (current.get_parent() is Viewport):
		current = current.get_parent()
	return current

## 这一关里所有的开关门
static func find_switch_doors(root : Node) -> Array[SwitchDoor]:
	var found : Array[SwitchDoor] = []
	_collect_switch_doors(root, found)
	return found

## 这一关里所有的压力门
static func find_pressure_doors(root : Node) -> Array[PressureDoor]:
	var found : Array[PressureDoor] = []
	_collect_pressure_doors(root, found)
	return found

## 这一关里所有的激发门
static func find_trigger_doors(root : Node) -> Array[TriggerDoor]:
	var found : Array[TriggerDoor] = []
	_collect_trigger_doors(root, found)
	return found

## 这一关里所有的激发区
static func find_zones(root : Node) -> Array[TriggerZone]:
	var found : Array[TriggerZone] = []
	_collect_zones(root, found)
	return found

## 这一关里所有的开关
static func find_switches(root : Node) -> Array[Switch]:
	var found : Array[Switch] = []
	_collect_switches(root, found)
	return found

## 这一关里所有的压力板
static func find_plates(root : Node) -> Array[PressurePlate]:
	var found : Array[PressurePlate] = []
	_collect_plates(root, found)
	return found

## 离这个门最近的开关；距离一样时按节点名比一次，保证每帧算出来都一样
static func nearest_switch(door : Node2D, root : Node) -> Node2D:
	return _nearest(door, find_switches(root))

## 离这个门最近的压力板
static func nearest_plate(door : Node2D, root : Node) -> Node2D:
	return _nearest(door, find_plates(root))

## 离这个门最近的激发区
static func nearest_zone(door : Node2D, root : Node) -> Node2D:
	return _nearest(door, find_zones(root))

static func _nearest(door : Node2D, candidates : Array) -> Node2D:
	var best : Node2D = null
	var best_distance : float = INF
	for node in candidates:
		var distance : float = door.global_position.distance_squared_to(node.global_position)
		if distance < best_distance:
			best = node
			best_distance = distance
		elif is_equal_approx(distance, best_distance) and best != null and String(node.name) < String(best.name):
			best = node
	return best

## 撞到门就不再往下钻：物件自己的子节点里不会再有同类物件
static func _collect_switch_doors(root : Node, out : Array[SwitchDoor]) -> void:
	for child in root.get_children():
		if child is SwitchDoor:
			out.append(child)
		else:
			_collect_switch_doors(child, out)

static func _collect_pressure_doors(root : Node, out : Array[PressureDoor]) -> void:
	for child in root.get_children():
		if child is PressureDoor:
			out.append(child)
		else:
			_collect_pressure_doors(child, out)

static func _collect_switches(root : Node, out : Array[Switch]) -> void:
	for child in root.get_children():
		if child is Switch:
			out.append(child)
		else:
			_collect_switches(child, out)

static func _collect_plates(root : Node, out : Array[PressurePlate]) -> void:
	for child in root.get_children():
		if child is PressurePlate:
			out.append(child)
		else:
			_collect_plates(child, out)

static func _collect_trigger_doors(root : Node, out : Array[TriggerDoor]) -> void:
	for child in root.get_children():
		if child is TriggerDoor:
			out.append(child)
		else:
			_collect_trigger_doors(child, out)

static func _collect_zones(root : Node, out : Array[TriggerZone]) -> void:
	for child in root.get_children():
		if child is TriggerZone:
			out.append(child)
		else:
			_collect_zones(child, out)
