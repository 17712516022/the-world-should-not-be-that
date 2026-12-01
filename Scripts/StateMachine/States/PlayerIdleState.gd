class_name PlayerIdleState
extends PlayerState

## 待机：站在地上、没在移动。
func enter() -> void:
	player_animation_sprite.play("Idle")

func physics_process(_delta : float) -> void:
	# 起跳（Player 已经把 velocity.y 设成负数）或走下平台
	if not player.is_on_floor():
		change_to(PlayerStateMachine.State.JUMP if player.velocity.y < 0.0 else PlayerStateMachine.State.FALL)
		return

	if player.velocity.y < 0.0:
		change_to(PlayerStateMachine.State.JUMP)
		return

	if absf(player.velocity.x) > 1.0:
		change_to(PlayerStateMachine.State.RUN if player.is_sprinting() else PlayerStateMachine.State.WALK)
