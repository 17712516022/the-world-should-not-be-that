class_name Ground extends StaticBody2D

## 地面。
## 碰撞体是实例化进来的 Scene/CollisionShape.tscn（一个 CollisionPolygon2D），
## 统一以 collision 暴露。
##
## 形状不由脚本生成：在关卡场景里选中这个物件的 collision 节点，
## 用编辑器的多边形工具手动画即可，脚本不会覆盖你画的点。
##
## 外观由 Sprite2D 上的 Shader/Ground.gdshader 负责，不参与碰撞：
## 上沿一条亮边往下渐隐、下沿压暗、最底 1px 暗红描边。
## 这里只把贴图几何（图集高度 / 图集内顶边 / 矩形高度）写进材质，上下沿才对得上。

## 碰撞体，外部通过 ground.collision 访问
@onready var collision: CollisionShape = %GroundCollisionShape

## 地面贴图（TextureRect）：材质里那支着色器按它的贴图和高度算上下沿
@onready var _sprite: TextureRect = $Sprite2D

func _ready() -> void:
	_push_geometry()
	# 实例上改过 offset 的高度不一样，尺寸一变就同步，免得底部描边跑偏
	_sprite.resized.connect(_push_geometry)

## 把贴图几何写进材质：
## 着色器要用 UV 换算本地像素（TextureRect 的 UV 是整张图集上的 0~1），
## 所以得知道图集多高、这块地形在图集里从哪一行开始；矩形高度另外用来定位下沿那 1px 描边
func _push_geometry() -> void:
	var material := _sprite.material as ShaderMaterial
	if material == null:
		return

	var source := _sprite.texture
	var atlas_h := 1.0
	var region_top := 0.0
	var atlas := source as AtlasTexture
	if atlas != null and atlas.atlas != null:
		atlas_h = float(atlas.atlas.get_height())
		region_top = atlas.region.position.y
	elif source != null:
		atlas_h = float(source.get_height())

	material.set_shader_parameter("uv_scale", maxf(atlas_h, 1.0))
	material.set_shader_parameter("uv_offset", region_top)
	material.set_shader_parameter("height_px", maxf(_sprite.size.y, 1.0))
