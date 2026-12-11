class_name TriggerZone
extends Area2D

## 通用激发区域：判定区里出现玩家或者别的 Area2D 就算一次“激发”，
## 每次激发固定持续 active_duration（默认 5 秒），时间到自动解除，不跟着物体离开走。
##
## 只发 EventBus 信号，自身不做游戏逻辑；关卡逻辑按节点引用或对象名去认它。
## 配套的激发门（TriggerDoor）由 AutoWiring 自动接，关卡里不用写脚本。
##
## 谁能激发：玩家（Player）和 Area2D。地面 / 墙 / 移动平台这类物理体不算 ——
## 判定区经常和地面重叠，把它们算进来区域就永远是激发状态了。
##
## 动画只是表现：平时 default，激发期间播 active，解除后回到 default。
##
## 判定区是实例化进来的 Scene/CollisionShape.tscn，统一以 collision 暴露。

## 判定区，外部通过 zone.collision 访问
@onready var collision : CollisionShape = %TriggerZoneCollisionShape
@onready var trigger_zone_sprite_2d: AnimatedSprite2D = $TriggerZoneSprite2D

## 每次激发持续多久（秒）；激发期间再被碰到会重新计时
@export var active_duration : float = 5.0

## 激发 / 解除那一下的声音：一次充能、一次泄气
const SOUND_ON := AudioManager.Sound.ZoneActivate
const SOUND_OFF := AudioManager.Sound.ZoneDeactivate
const SOUND_DB := -14.0

## 当前是否处于激发状态，外部只读
var is_active : bool = false

## 这次激发还剩几秒解除
var _remaining : float = 0.0

func _ready() -> void:
	trigger_zone_sprite_2d.play("default")
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)

func _process(delta : float) -> void:
	if not is_active:
		return
	_remaining -= delta
	if _remaining <= 0.0:
		_deactivate()

## 开始一次激发，关卡逻辑想手动触发也可以直接调；已经在激发中就重新计时
func trigger() -> void:
	_remaining = maxf(active_duration, 0.0)
	if is_active:
		return
	is_active = true
	AudioManager.play(SOUND_ON, SOUND_DB)
	_play_if_exists("active")
	EventBus.zone_activated.emit(self)

func _deactivate() -> void:
	is_active = false
	_remaining = 0.0
	AudioManager.play(SOUND_OFF, SOUND_DB - 2.0)
	_play_if_exists("default")
	EventBus.zone_deactivated.emit(self)

func _on_body_entered(body : Node2D) -> void:
	# 只认玩家：判定区常和地面 / 墙压在一起，它们进来不算激发
	if body is Player:
		trigger()

func _on_area_entered(_area : Area2D) -> void:
	trigger()

## 以后换素材时可能缺某一段动画，缺了就保持当前帧
func _play_if_exists(anim : StringName) -> void:
	if trigger_zone_sprite_2d.sprite_frames != null and trigger_zone_sprite_2d.sprite_frames.has_animation(anim):
		trigger_zone_sprite_2d.play(anim)
