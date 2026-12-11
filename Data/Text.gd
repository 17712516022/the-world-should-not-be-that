extends Node

## 全局文本表（autoload）。
##
## 玩家会看到的提示文字全部写在这里，场景里只放一个 key：
##   - 提示牌 HintSign 填 hint_id，气泡内容从 HINTS 取；
##   - 状态栏提示用 Text.message(&"xxx")。
## 改文案只动这一个文件，不用再进关卡场景里翻节点。

## 提示牌文字：key -> 气泡里显示的整段文字（换行原样保留）
const HINTS := {
	## 提示牌场景自身的占位文案（关卡没填 hint_id 时看到的就是它）
	&"sign.default": "走近提示牌会自动显示这段文字。",

	## 第 1 ~ 4 关
	&"level1.position": "挡路的是绿色碰撞体。
把碰撞体往下挪：
Wall_1.collision.position_y += 300
编译后按走到右边出口按E。",

	&"level2.rotation": "第 2 关：rotation
桥的碰撞体被转了 90 度。
把它转回来：Ground_2.collision.rotation = 0
直接踩会掉下去。",

	&"level3.scale": "第 3 关：scale
桥的碰撞体只有中间一截。
把它拉长：Ground_2.collision.scale_x = 2.5
直接走会掉下去。",

	&"level4.enabled": "第 4 关：enabled
这堵墙的碰撞体可以关掉：
Wall_1.collision.enabled = false",

	&"level4.one_way": "第 4 关：one_way
前面那个平台现在是双向的，跳不上去。
把它改成单向：OneWay_1.collision.one_way = true",

	## 后期关卡
	&"level23.plate": "站在压力板上或者用东西压住压力板可以激活压力板",

	&"level28.key": "这关的钥匙在天上哦",

	&"level30.zone": "激发区域被玩家或 Area 碰到就会激发",

	&"level30.shoot": "按F键开火，可以触发激发区。",

	&"level35.hint": "咕咕咕？",
}

## 状态栏 / 交互提示：代码里用 Text.message(&"xxx") 取
const MESSAGES := {
	&"key.picked": "已拿到钥匙，出口解锁。",
	&"level.last": "已经是最后一关，全部完成。",
	&"level.unnamed": "未命名",
}

## key 写错时显示的文字，同时打一条 warning，方便在输出里发现拼错
const MISSING := "（缺少提示文本）"


## 提示牌文字：key 不存在时返回 MISSING 并报 warning
func hint(id: StringName) -> String:
	if HINTS.has(id):
		return HINTS[id]
	push_warning("Text：HINTS 里没有 %s" % id)
	return MISSING


## 状态栏提示：同上
func message(id: StringName) -> String:
	if MESSAGES.has(id):
		return MESSAGES[id]
	push_warning("Text：MESSAGES 里没有 %s" % id)
	return MISSING
