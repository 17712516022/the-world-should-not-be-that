class_name PlayerRunState
extends PlayerState

## 脚步计时：冲刺时步伐更密
var _footstep_left : float = 0.0

func enter() -> void:
	player_animation_sprite.play("Walk")
	_footstep_left = 0.22

func physics_process(delta : float) -> void:
	_tick_footstep(delta)

	if not player.is_on_floor():
		change_to(PlayerStateMachine.State.JUMP if player.velocity.y < 0.0 else PlayerStateMachine.State.FALL)
		return

	if player.velocity.y < 0.0:
		change_to(PlayerStateMachine.State.JUMP)
		return

	if absf(player.velocity.x) <= 1.0:
		change_to(PlayerStateMachine.State.IDLE)
		return

	if not player.is_sprinting():
		change_to(PlayerStateMachine.State.WALK)

## 冲刺脚步：约 0.22 秒一步，比走路稍响一点。
func _tick_footstep(delta : float) -> void:
	if not player.is_on_floor():
		return
	_footstep_left -= delta
	if _footstep_left > 0.0:
		return
	_footstep_left = 0.22
	AudioManager.play(AudioManager.Sound.Footstep, -10.0, randf_range(0.94, 1.06))
