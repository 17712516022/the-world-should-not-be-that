class_name PlayerFallState
extends PlayerState

## 下落段：落地直接按当前速度回到待机/走路/冲刺（没有 Land 缓冲状态）。

func enter() -> void:
	player_animation_sprite.play("Fall")

func physics_process(_delta : float) -> void:
	if player.is_on_floor():
		if absf(player.velocity.x) > 1.0:
			change_to(PlayerStateMachine.State.RUN if player.is_sprinting() else PlayerStateMachine.State.WALK)
		else:
			change_to(PlayerStateMachine.State.IDLE)
		return
	
	if player.velocity.y < 0.0:
		change_to(PlayerStateMachine.State.JUMP)
