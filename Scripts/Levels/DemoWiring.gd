extends Node2D

## demo 关卡的接线示例：物件只负责发 EventBus 信号，这里按节点引用接起来。
## 正式关卡照这个写法各自写一份，不要让物件互相拿引用。
##
## 开关     -> 移动平台启停
## 压力板   -> 单向平台的碰撞开关
## 触发区域 -> 尖刺的碰撞开关

@onready var _switch_1: Switch = $Switch_1
@onready var _plate_1: PressurePlate = $PressurePlate_1
@onready var _zone_1: TriggerZone = $TriggerZone_1
@onready var _platform_1: MovingPlatform = $MovingPlatform_1
@onready var _one_way_1: OneWayPlatform = $OneWay_1
@onready var _hazard_1: Hazard = $Hazard_1


func _ready() -> void:
	EventBus.switch_toggled.connect(_on_switch_toggled)
	EventBus.pressure_plate_changed.connect(_on_pressure_plate_changed)
	EventBus.zone_entered.connect(_on_zone_entered)
	EventBus.zone_exited.connect(_on_zone_exited)


func _on_switch_toggled(is_on: bool, switch_node: Node2D) -> void:
	if switch_node != _switch_1:
		return
	_platform_1.set_moving(is_on)


func _on_pressure_plate_changed(pressed: bool, plate: Node2D, _body: Node2D) -> void:
	if plate != _plate_1:
		return
	# 物理回调里改碰撞要延迟，不能当帧直接写 disabled
	_one_way_1.collision.set_enabled_deferred(not pressed)


func _on_zone_entered(zone: Node2D, body: Node2D) -> void:
	if zone != _zone_1 or not body is Player:
		return
	_hazard_1.collision.set_enabled_deferred(false)


func _on_zone_exited(zone: Node2D, body: Node2D) -> void:
	if zone != _zone_1 or not body is Player:
		return
	_hazard_1.collision.set_enabled_deferred(true)
