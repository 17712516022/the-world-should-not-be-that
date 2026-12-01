class_name PlayerJumpState
extends PlayerState

## 上升段：速度 y 由负转正（到顶点）时交给下落。
func enter() -> void:
	player_animation_sprite.play("Fall")

func physics_process(_delta : float) -> void:
	if player.velocity.y >= 0.0:
		change_to(PlayerStateMachine.State.FALL)
