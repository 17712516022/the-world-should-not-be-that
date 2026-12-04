class_name PlayerDeadState
extends PlayerState

## 死亡表现：播 Die、红闪、喷死亡粒子、抖相机，计时结束后让玩家复活。
## 冻结（不读输入 / 不受重力 / 不移动）由 Player._physics_process 在 is_dead() 时整帧跳过物理；
## 这里的计时和震屏走 _process，和屏幕刷新同步，不依赖物理帧。
##
## 时长和震屏参数在检查器里改（Player.tscn 的 PlayerDeadState 节点）。

## 死亡表现总时长；Die 两帧约 0.4 秒，留一点余量看清最后一帧
@export var death_time : float = 1
## 震屏幅度（相机像素）和时长（秒）
@export var shake_amplitude : float = 50.0
@export var shake_duration : float = 0.5

## 死亡计时还剩多少秒
var _death_left : float = 0.0
## 震屏还剩多少秒
var _shake_left : float = 0.0
## 震屏目标相机和它的原始 offset，震完还原
var _camera : Camera2D = null
var _camera_base_offset : Vector2 = Vector2.ZERO
var _shake_rng := RandomNumberGenerator.new()


func _ready() -> void:
	set_process(false)

func enter() -> void:
	_death_left = death_time
	_shake_left = shake_duration
	_shake_rng.randomize()

	player.velocity = Vector2.ZERO
	player_animation_sprite.play("Die")
	AudioManager.play(AudioManager.Sound.Death, -2.0)
	_flash_hit()
	_burst_particles()
	_bind_camera()
	set_process(true)

func exit() -> void:
	set_process(false)
	_shake_left = 0.0
	_restore_camera()

func _process(delta : float) -> void:
	_tick_shake(delta)

	_death_left = maxf(_death_left - delta, 0.0)
	if _death_left > 0.0:
		return

	set_process(false)
	player.respawn()

## 死亡瞬间整只精灵闪一下红，0.2 秒内回到原色
func _flash_hit() -> void:
	player_animation_sprite.modulate = Color(1.0, 0.45, 0.45, 1.0)
	var tween := player.create_tween()
	tween.tween_property(player_animation_sprite, "modulate", Color.WHITE, 0.2)

## 在死亡点喷一次碎片；贴图 / 数量 / 材质都配在 Player.tscn 的 DeathParticles 节点上
func _burst_particles() -> void:
	var particles := player.get_node_or_null("DeathParticles") as GPUParticles2D
	if particles != null:
		particles.burst()

## 记下相机原始 offset；没相机（单跑玩家场景）就跳过震屏
func _bind_camera() -> void:
	_camera = player.get_node_or_null("Camera2D") as Camera2D
	if _camera != null:
		_camera_base_offset = _camera.offset

func _restore_camera() -> void:
	if _camera == null:
		return
	_camera.offset = _camera_base_offset
	_camera = null

## 平方衰减：开头最猛，末尾刚好停住；停下时把 offset 放回原值
func _tick_shake(delta : float) -> void:
	if _camera == null or _shake_left <= 0.0:
		return

	_shake_left = maxf(_shake_left - delta, 0.0)
	if _shake_left <= 0.0:
		_camera.offset = _camera_base_offset
		return

	var decay := _shake_left / maxf(shake_duration, 0.01)
	var amp := shake_amplitude * decay * decay
	_camera.offset = _camera_base_offset + Vector2(
		_shake_rng.randf_range(-amp, amp),
		_shake_rng.randf_range(-amp, amp))
