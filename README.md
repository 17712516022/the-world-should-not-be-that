# 这个世界不应该是这样的

一款以「渲染画面与碰撞逻辑错位」为核心的 2D 平台解谜 / 编程解谜游戏。

玩家扮演一名独立游戏开发者，远程进入一个因引擎更新导致渲染层与碰撞层全面错位的废弃项目。
画面里看到的平台、墙壁、机关是「渲染表现」，真正决定角色能否通过的是隐藏的「碰撞体」，
两者并不一致。玩家要做的不是把错位修回正常，而是利用错位走到出口。

完整设计见 [`Docs/这个世界不应该是这样的_游戏策划案_V0.1.docx`](Docs/这个世界不应该是这样的_游戏策划案_V0.1.docx)。

## 当前进度

概念阶段。已有**角色控制原型**和**关卡物件**两套基础，核心机制（渲染体与碰撞体错位、可编辑的碰撞规则）尚未开始实现。

**角色**

| 内容 | 说明 |
| --- | --- |
| `Scripts/Player.gd` | CharacterBody2D，重力 / 左右移动 / 跳跃 |
| `Scripts/StateMachine/` | 五状态机：Idle / Walk / Run / Jump / Fall |
| `Scripts/PlayerData.gd` | 玩家数值（速度、减速度、跳跃力） |
| `Scripts/AutoLoad/PlayerDataManager.gd` | 数值计算收口，后续加重量、重力修正只改这里 |
| `Scripts/AutoLoad/KeysUnit.gd` | 输入统一收口（A/D 移动、Shift 冲刺、空格跳跃） |

**物件**

| 内容 | 说明 |
| --- | --- |
| `Scene/Props/Ground.tscn` | 地面：`StaticBody2D` + 碰撞体 |
| `Scene/Props/Wall.tscn` | 墙壁：`StaticBody2D` + 碰撞体 |
| `Scene/Props/Exit.tscn` | 出口：`Area2D` + 判定区域，进入时广播事件 |
| `Scripts/Props/*.gd` | 三个物件脚本，统一以 `collision` 暴露碰撞体 |
| `Scene/CollisionShape.tscn` | 共享的碰撞体场景（`CollisionPolygon2D`），物件里实例化它 |

**其它**

| 内容 | 说明 |
| --- | --- |
| `Scripts/AutoLoad/EventBus.gd` | 全局信号总线，目前有 `player_enter_exit` |
| `Scripts/CollisionShape.gd` | 碰撞多边形的填充 / 描边绘制 |
| `Scene/test.tscn` | 当前主场景 |

## 运行

用 **Godot 4.7（.NET 版）** 打开本目录，按 `F5`。主场景是 `Scene/test.tscn`。

命令行：

```bash
godot --path .
```

## 目录结构

```
Docs/              设计文档
Scene/             场景
  Props/           地面 / 墙壁 / 出口等物件场景
  Player.tscn      玩家
  CollisionShape.tscn  共享碰撞体场景
  test.tscn        当前主场景
Scripts/
  AutoLoad/        自动加载：KeysUnit、PlayerDataManager、EventBus
  Props/           物件脚本（Ground / Wall / Exit）
  StateMachine/    玩家状态机
  Player.gd        玩家控制
  PlayerData.gd    玩家数值
  CollisionShape.gd 碰撞多边形绘制
icon.svg           项目图标
project.godot      工程配置（输入映射、自动加载、渲染设置）
```

## 约定

**碰撞形状**

- 物件的碰撞体是 `Scene/CollisionShape.tscn` 的实例，类型是 `CollisionPolygon2D`。
- 形状**不由脚本生成**：在关卡场景里实例化物件后，右键实例勾选「可编辑子节点」，选中 `XxxCollisionShape`，用多边形工具手动画点。这套点是关卡场景里的实例覆盖，不会改 `Scene/Props/` 里的原始场景。
- 三个物件脚本统一以 `collision` 暴露碰撞体（`ground.collision` / `wall.collision` / `exit.collision`），脚本不会覆盖你画的多边形。

**事件**

- 出口进入时发 `EventBus.player_enter_exit(body)`，不要在物件里直接找关卡管理器。

**玩家**

- 状态机：一个状态 = `PlayerStateMachine` 下的一个子节点，在检查器里把 `state` 选成对应枚举值即可，切换只发信号。
- `physics_process` 里先 `move_and_slide()` 再跑状态机，这样状态读到的 `is_on_floor()` 是当帧结果。

**版本管理**

- `*.gd.uid` 要提交，不要加进 `.gitignore`。
- `.godot/` 是编辑器缓存，不入库。

## 许可

[MIT](LICENSE)
