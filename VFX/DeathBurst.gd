class_name DeathBurst
extends GPUParticles2D

## 死亡时喷一圈像素碎片。
## 数量 / 寿命 / 贴图 / 材质 / 颜色全部写在 Player.tscn 的 DeathParticles 节点上，
## 脚本只负责在死亡那一帧重新起一轮。
func burst() -> void:
	restart()
