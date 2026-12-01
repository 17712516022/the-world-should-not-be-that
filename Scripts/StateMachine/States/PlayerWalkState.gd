class_name PlayerWalkState
extends PlayerState

## 走路：普通速度移动中。停止要等速度真的降下来才回待机，避免松手瞬间来回闪。
func enter() -> void:
	player_animation_sprite.play("Walk")

func physics_process(_delta : float) -> void:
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
