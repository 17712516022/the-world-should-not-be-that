# 这个世界不应该是这样的

一款以「渲染画面与碰撞逻辑错位」为核心的 2D 平台解谜 / 编程解谜游戏。

玩家扮演一名独立游戏开发者，远程进入一个因引擎更新导致渲染层与碰撞层全面错位的废弃项目。
画面里看到的平台、墙壁、机关是「渲染表现」，真正决定角色能否通过的是隐藏的「碰撞体」，
两者并不一致。玩家要做的不是把错位修回正常，而是利用错位走到出口。

完整设计见 [`Docs/这个世界不应该是这样的_游戏策划案_V0.1.docx`](Docs/这个世界不应该是这样的_游戏策划案_V0.1.docx)。

## 当前进度

概念阶段。已有**角色控制原型**、**关卡物件**、**子视口**、**IDE 界面原型**四块基础；可编辑的碰撞规则已有第一版（见下方「规则语言」），渲染体与碰撞体错位的核心机制尚未开始实现。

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

**视口**

| 内容 | 说明 |
| --- | --- |
| `Scene/ViewPort/SubViewport.tscn` | 子视口：玩家、地面、`Camera2D` 都跑在 `SubViewport` 里，`SubViewportContainer` 把画面填满右侧面板（随面板尺寸伸缩） |
| `Scene/Player.tscn` 的 `Camera2D` | 挂在玩家下面，`position_smoothing` 跟随 |
| `Scene/test.tscn` | 主场景：`Control` 根铺满窗口，左侧 IDE（0–700）、右侧子视口（700–1280），两块等高对齐 |

**IDE 界面**

| 内容 | 说明 |
| --- | --- |
| `Scene/IDE/IDE.tscn` | IDE 界面：标题栏（含「编译」）/ 代码区 / 侧边栏（碰撞体列表）/ 状态栏 |
| `Scripts/IDE/CodeEditor.gd` | 代码编辑器行为：着色、自动补齐、自动取焦、行列回写状态栏 |
| `Scripts/IDE/CodeCompiler.gd` | 规则编译器：词法、表达式解析、编译期求值 |
| `Scripts/IDE/CodeRunner.gd` | 在场景里找碰撞体，编译后把结果写回节点属性 |
| `Scripts/IDE/CompileButton.gd` | 「编译」按钮：先查错，通过才应用并把按键交给子视口 |
| `Scripts/IDE/CollisionList.gd` | 侧边栏的碰撞体列表，运行时扫描 `level` 组 |
| `Scripts/ViewPort/ExitButton.gd` | 子视口左上角「退出」按钮：把焦点还给代码编辑器 |

## 规则语言

代码区里写的是控制碰撞体的规则，一行一条：

```
GroundCollisionShape.position_x += 5
WallCollisionShape.scale_x = GroundCollisionShape.scale_x * 2
```

- 左边固定是 `碰撞体.属性`，碰撞体名就是场景里碰撞体节点的名字（侧边栏列出的那些）；
- 属性只有 `scale_x`、`scale_y`、`position_x`、`position_y`、`rotation`（度）；
- 运算符 `=` `+=` `-=` `*=` `/=`，右边是纯算术表达式，可以引用任意碰撞体的当前值；
- `#` 到行尾是注释；
- 有错不执行：点「编译」时任意一行出错都会留在编辑器、光标跳到第一处错误；全部通过才应用规则并把按键交给子视口。

## 操作

- 启动后焦点在代码编辑器：此时按键不会传给子视口，角色不动。
- IDE 标题栏的 **编译**：查错 → 应用规则 → 焦点交给子视口，A/D/Shift/空格开始控制角色。
- 子视口左上角的 **退出**：焦点回到代码编辑器，继续写规则。

## 运行

用 **Godot 4.7（.NET 版）** 打开本目录，按 `F5`。主场景是 `Scene/test.tscn`。

单独看 IDE 界面：在编辑器里打开 `Scene/IDE/IDE.tscn` 按 `F6`，代码区可以直接打字。

命令行：

```bash
# 主场景
godot --path .

# 只跑 IDE 界面
godot --path . res://Scene/IDE/IDE.tscn
```

## 目录结构

```
Docs/              设计文档
Scene/             场景
  Props/           地面 / 墙壁 / 出口等物件场景
  ViewPort/        子视口场景（SubViewportContainer + SubViewport）
  IDE/             IDE 界面场景
  Player.tscn      玩家
  CollisionShape.tscn  共享碰撞体场景
  test.tscn        当前主场景
Scripts/
  AutoLoad/        自动加载：KeysUnit、PlayerDataManager、EventBus
  Props/           物件脚本（Ground / Wall / Exit）
  StateMachine/    玩家状态机
  IDE/             IDE 脚本（编辑器、编译器、执行器、编译按钮、碰撞体列表）
  ViewPort/        子视口 UI（退出按钮）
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

**子视口**

- `SubViewport` 是独立的 `World2D`：玩家、地面、相机必须放在同一个 `SubViewport` 里，只把玩家拖进去而地面留在外面会直接掉穿。
- 相机挂在 `Player/Camera2D`，`SubViewport.size` 就是相机的可视范围；想改取景调 `zoom` 或改视口尺寸。
- 容器 `stretch = true` 时子视口尺寸跟容器走，不要手填 `SubViewport.size`。

**IDE 界面**

- 代码区是真正的 `CodeEdit`：视觉（字体、行距、行号、当前行高亮）配在场景里，行为（着色、自动补齐、自动取焦、状态栏行列）在 `Scripts/IDE/CodeEditor.gd`。
- 侧边栏列出 `level` 组里的碰撞体（`CollisionPolygon2D` / `CollisionShape2D` 的节点名），和代码里能写的名字、自动补齐的候选是同一份数据。
- 写代码时按键不进子视口：`KeysUnit.is_typing()` 检测焦点是否在文本输入框里，是就返回空输入。所以切换靠「编译 / 退出」两个按钮，不靠快捷键。

**版本管理**

- `*.gd.uid` 要提交，不要加进 `.gitignore`。
- `.godot/` 是编辑器缓存，不入库。

## 许可

[MIT](LICENSE)
