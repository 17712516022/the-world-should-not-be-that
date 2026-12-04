class_name PlayerWalkState
extends PlayerState

## 走路：普通速度移动中。停止要等速度真的降下来才回待机，避免松手瞬间来回闪。

## 脚步声计时：进状态先等一个间隔再出第一声
var _footstep_left : float = 0.0

func enter() -> void:
	player_animation_sprite.play("Walk")
	_footstep_left = 0.34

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

	if player.is_sprinting():
		change_to(PlayerStateMachine.State.RUN)

## 走路脚步：约 0.34 秒一步，音高轻微随机，避免同一个样本听多了像机械节拍。
func _tick_footstep(delta : float) -> void:
	if not player.is_on_floor():
		return
	_footstep_left -= delta
	if _footstep_left > 0.0:
		return
	_footstep_left = 0.34
	AudioManager.play(AudioManager.Sound.Footstep, -12.0, randf_range(0.94, 1.06))
