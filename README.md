# 这个世界不应该是这样的

一款以「渲染画面与碰撞逻辑错位」为核心的 2D 平台解谜 / 编程解谜游戏。

玩家扮演一名独立游戏开发者，远程进入一个因引擎更新导致渲染层与碰撞层全面错位的废弃项目。
画面里看到的平台、墙壁、机关是「渲染表现」，真正决定角色能否通过的是隐藏的「碰撞体」，
两者并不一致。玩家要做的不是把错位修回正常，而是利用错位走到出口。

完整设计见 [`Docs/这个世界不应该是这样的_游戏策划案_V0.1.docx`](Docs/这个世界不应该是这样的_游戏策划案_V0.1.docx)。

## 当前进度

概念阶段。工程里目前只有**角色控制原型**，核心机制（渲染体与碰撞体分离、可编辑的碰撞规则）尚未开始实现。

| 内容 | 说明 |
| --- | --- |
| `Scripts/Player.gd` | CharacterBody2D，重力 / 左右移动 / 跳跃 |
| `Scripts/StateMachine/` | 五状态机：Idle / Walk / Run / Jump / Fall |
| `Scripts/PlayerData.gd` | 玩家数值（速度、减速度、跳跃力） |
| `Scripts/PlayerDataManager.gd` | 数值计算收口，后续加重量、重力修正只改这里 |
| `Scripts/KeysUnit.gd` | 输入统一收口（A/D 移动、Shift 冲刺、空格跳跃） |
| `Scene/CollisionShape.gd` | 碰撞多边形的填充 / 描边调试绘制 |
| `Scene/test.tscn` | 当前主场景：一块地面 + 玩家 |

## 运行

用 **Godot 4.7（.NET 版）** 打开本目录，按 `F5`。主场景是 `Scene/test.tscn`。

命令行：

```bash
godot --path .
```

## 目录结构

```
Docs/            设计文档
Scene/           场景与场景内脚本（Player.tscn、test.tscn、CollisionShape.*）
Scripts/         全局脚本（Player、PlayerData、KeysUnit、StateMachine/）
icon.svg         项目图标
project.godot    工程配置（输入映射、自动加载、渲染设置）
```

## 约定

- 状态机：一个状态 = `PlayerStateMachine` 下的一个子节点，在检查器里把 `state` 选成对应枚举值即可，切换只发信号。
- `physics_process` 里先 `move_and_slide()` 再跑状态机，这样状态读到的 `is_on_floor()` 是当帧结果。
- `*.gd.uid` 要提交，不要加进 `.gitignore`。

## 许可

[MIT](LICENSE)
