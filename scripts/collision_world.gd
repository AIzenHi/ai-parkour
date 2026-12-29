class_name CollisionWorld
extends RefCounted
## 确定性碰撞世界（零引擎物理依赖，全部使用轴对齐包围盒 AABB）。
## 坐标约定与赛道一致：x 横向、y 向上、d 沿赛道前进（世界 z = -d）。
##
## 特性：
##  - 显式层位掩码 + 对称碰撞矩阵 MATRIX，所有成对检测前都要过 can_collide()；AI↔AI 明确开启。
##  - 每个跑者（玩家与 5 名 AI）都有独立的 body / hurtbox / hitbox 三个碰撞体（见 Runner.refresh_colliders）。
##  - 接触跟踪：同一对碰撞体从「重叠」到「分开」依次派发 ENTER → STAY… → EXIT 三类事件。
##  - 静态体（护栏、地面、障碍物、道具）按 uid 缓存，随赛道流式刷新，保持事件 id 稳定。

signal collision_event(ev: int, a: RefCounted, b: RefCounted, info: Dictionary)

enum Ev { ENTER, STAY, EXIT }

# ---------------------------------------------------------------- 碰撞层（位掩码）

const L_PLAYER: int = 1 << 0
const L_AI: int = 1 << 1
const L_BOUNDARY: int = 1 << 2
const L_OBSTACLE: int = 1 << 3
const L_GROUND: int = 1 << 4
const L_PICKUP: int = 1 << 5
const L_HITBOX: int = 1 << 6
const L_HURTBOX: int = 1 << 7

const LAYER_NAMES: Dictionary = {
	L_PLAYER: "player",
	L_AI: "ai",
	L_BOUNDARY: "boundary",
	L_OBSTACLE: "obstacle",
	L_GROUND: "ground",
	L_PICKUP: "pickup",
	L_HITBOX: "hitbox",
	L_HURTBOX: "hurtbox",
}

## 显式碰撞矩阵：键 = 层，值 = 允许与之检测的层位掩码。
## can_collide(a,b) 要求「a 允许 b」且「b 允许 a」双向成立，避免单向配置造成的漏检。
## 玩家↔AI、AI↔AI、AI↔护栏/障碍物/地面/道具 全部开启；hitbox 只与 hurtbox 检测。
const MATRIX: Dictionary = {
	L_PLAYER: L_AI | L_BOUNDARY | L_OBSTACLE | L_GROUND | L_PICKUP,
	L_AI: L_PLAYER | L_AI | L_BOUNDARY | L_OBSTACLE | L_GROUND | L_PICKUP,
	L_BOUNDARY: L_PLAYER | L_AI,
	L_OBSTACLE: L_PLAYER | L_AI,
	L_GROUND: L_PLAYER | L_AI,
	L_PICKUP: L_PLAYER | L_AI,
	L_HITBOX: L_HURTBOX,
	L_HURTBOX: L_HITBOX,
}

# ---------------------------------------------------------------- 几何与子步参数

const SKIN: float = 0.02               ## 接触皮肤厚度：贴边 2cm 内仍算接触（产生 STAY 而不是反复 Enter/Exit）
const CCD_MAX_TRAVEL: float = 0.10     ## 连续碰撞检测子步：每子步最大位移（米）
const WALL_X: float = 3.56             ## 护栏内侧面 x（与赛道护栏视觉位置对齐；跑者中心最大 |x| = 3.26）
const PICKUP_HX: float = 0.62
const PICKUP_HY: float = 0.62
const PICKUP_HD: float = 0.70

const OB_HALF_W: float = 1.025         ## 障碍物半宽（视觉 2.05m）
const LOW_TOP: float = 0.86            ## 低栏顶高（需跳过）
const HIGH_BOTTOM: float = 0.95        ## 限高门横杆底高（需滑铲）
const HIGH_TOP: float = 1.55
const BLOCK_TOP: float = 2.56          ## 高墙顶高（需变道）

# ---------------------------------------------------------------- 碰撞体

class Collider extends RefCounted:
	var id: String = ""
	var kind: String = ""            ## runner / hurtbox / hitbox / boundary / obstacle / ground / pickup
	var layer: int = 0
	var owner: Variant = null        ## Runner 或赛道条目 Dictionary
	var enabled: bool = true
	var sensor: bool = false         ## 仅检测不阻挡（道具）
	var x0: float = 0.0
	var x1: float = 0.0
	var y0: float = 0.0
	var y1: float = 0.0
	var d0: float = 0.0
	var d1: float = 0.0

	func set_box(cx: float, cy: float, cd: float, hx: float, hy: float, hd: float) -> void:
		x0 = cx - hx
		x1 = cx + hx
		y0 = cy - hy
		y1 = cy + hy
		d0 = cd - hd
		d1 = cd + hd

	func set_bottom_box(cx: float, y_bottom: float, cd: float, hx: float, h: float, hd: float) -> void:
		x0 = cx - hx
		x1 = cx + hx
		y0 = y_bottom
		y1 = y_bottom + h
		d0 = cd - hd
		d1 = cd + hd

	func set_ext(x0_: float, x1_: float, y0_: float, y1_: float, d0_: float, d1_: float) -> void:
		x0 = x0_
		x1 = x1_
		y0 = y0_
		y1 = y1_
		d0 = d0_
		d1 = d1_

	func overlaps(other: Collider, skin: float = 0.02) -> bool:
		return x1 > other.x0 - skin and other.x1 > x0 - skin \
			and y1 > other.y0 - skin and other.y1 > y0 - skin \
			and d1 > other.d0 - skin and other.d1 > d0 - skin

	## 三轴重叠量：正数 = 穿透深度，负数 = 分离间隙。
	func overlap_vec(other: Collider) -> Vector3:
		return Vector3(
			minf(x1, other.x1) - maxf(x0, other.x0),
			minf(y1, other.y1) - maxf(y0, other.y0),
			minf(d1, other.d1) - maxf(d0, other.d0))

	func center() -> Vector3:
		return Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (d0 + d1) * 0.5)

	func size() -> Vector3:
		return Vector3(x1 - x0, y1 - y0, d1 - d0)

# ---------------------------------------------------------------- 状态

var runners: Array = []
var race_length: float = 780.0
var bound_left: Collider
var bound_right: Collider
var ground: Collider
var statics: Dictionary = {}          ## id -> Collider（护栏/地面/障碍/道具）
var step_count: int = 0
var stats: Dictionary = {}

var _base: Dictionary = {}            ## 护栏/地面 id 集合（不随 sync_track 清理）
var _seen: Dictionary = {}
var _contacts: Dictionary = {}        ## key -> {"a","b","kind"}
var _events: Array[Dictionary] = []

static func can_collide(layer_a: int, layer_b: int) -> bool:
	return (int(MATRIX.get(layer_a, 0)) & layer_b) != 0 and (int(MATRIX.get(layer_b, 0)) & layer_a) != 0

static func layer_name(layer: int) -> String:
	return String(LAYER_NAMES.get(layer, "?"))

## 碰撞矩阵打印（自检/日志用）：每行「层 → 可碰撞层列表」。
static func matrix_lines() -> Array[String]:
	var out: Array[String] = []
	for layer: int in [L_PLAYER, L_AI, L_BOUNDARY, L_OBSTACLE, L_GROUND, L_PICKUP, L_HITBOX, L_HURTBOX]:
		var names: Array[String] = []
		for other: int in [L_PLAYER, L_AI, L_BOUNDARY, L_OBSTACLE, L_GROUND, L_PICKUP, L_HITBOX, L_HURTBOX]:
			if can_collide(layer, other):
				names.append(layer_name(other))
		out.append("%s -> [%s]" % [layer_name(layer), ", ".join(names)])
	return out

# ---------------------------------------------------------------- 初始化与静态体刷新

func setup(race_runners: Array, race_len: float) -> void:
	runners = race_runners
	race_length = race_len
	statics.clear()
	_base.clear()
	_contacts.clear()
	_seen.clear()
	step_count = 0
	stats = {"enter": 0, "stay": 0, "exit": 0, "pairs": {}}

	bound_left = Collider.new()
	bound_left.id = "wall_left"
	bound_left.kind = "boundary"
	bound_left.layer = L_BOUNDARY
	bound_left.owner = "wall_left"
	bound_left.set_ext(-8.0, -WALL_X, -1.0, 6.0, -40.0, race_len + 40.0)

	bound_right = Collider.new()
	bound_right.id = "wall_right"
	bound_right.kind = "boundary"
	bound_right.layer = L_BOUNDARY
	bound_right.owner = "wall_right"
	bound_right.set_ext(WALL_X, 8.0, -1.0, 6.0, -40.0, race_len + 40.0)

	ground = Collider.new()
	ground.id = "ground"
	ground.kind = "ground"
	ground.layer = L_GROUND
	ground.owner = "ground"
	ground.set_ext(-8.0, 8.0, -2.0, 0.0, -40.0, race_len + 40.0)

	for c: Collider in [bound_left, bound_right, ground]:
		statics[c.id] = c
		_base[c.id] = true
	for r: Variant in runners:
		if r != null:
			r.refresh_colliders()

## 随赛道流式刷新附近的障碍物与道具碰撞体（按 uid 缓存，不重建对象）。
func sync_track(track: Variant, near_lo: float, near_hi: float) -> void:
	_seen.clear()
	for bid: String in _base.keys():
		_seen[bid] = true
	if track != null:
		for o: Dictionary in track.obstacles:
			if bool(o.get("cleared", false)):
				continue
			var od: float = float(o["d"])
			if od < near_lo or od > near_hi:
				continue
			if not o.has("uid"):
				continue
			var uid: String = "obs:%d" % int(o["uid"])
			var col: Collider = statics.get(uid, null)
			if col == null:
				col = Collider.new()
				col.id = uid
				col.kind = "obstacle"
				col.layer = L_OBSTACLE
				col.owner = o
				statics[uid] = col
			_set_obstacle_box(col, o)
			col.enabled = true
			_seen[uid] = true
		for t: Dictionary in track.tokens:
			if bool(t["taken"]) or not t.has("uid"):
				continue
			var td: float = float(t["d"])
			if td < near_lo or td > near_hi:
				continue
			var tuid: String = "tok:%d" % int(t["uid"])
			var tcol: Collider = statics.get(tuid, null)
			if tcol == null:
				tcol = Collider.new()
				tcol.id = tuid
				tcol.kind = "pickup"
				tcol.layer = L_PICKUP
				tcol.sensor = true
				tcol.owner = t
				statics[tuid] = tcol
			tcol.set_box(RaceTrack.LANE_X[int(t["lane"])], float(t["y"]), td, PICKUP_HX, PICKUP_HY, PICKUP_HD)
			_seen[tuid] = true
		# 道具箱（pickup 层 / 传感器，碰到即销毁并给予道具）
		for bx: Dictionary in track.item_boxes:
			if bool(bx["taken"]) or not bx.has("uid"):
				continue
			var bd: float = float(bx["d"])
			if bd < near_lo or bd > near_hi:
				continue
			var buid: String = "ib:%d" % int(bx["uid"])
			var bcol: Collider = statics.get(buid, null)
			if bcol == null:
				bcol = Collider.new()
				bcol.id = buid
				bcol.kind = "pickup"
				bcol.layer = L_PICKUP
				bcol.sensor = true
				bcol.owner = bx
				statics[buid] = bcol
			bcol.set_box(RaceTrack.LANE_X[int(bx["lane"])], float(bx["y"]), bd, 0.52, 0.52, 0.56)
			_seen[buid] = true
		# 加速带 / 弹跳板（pickup 层传感器，不销毁，按跑者冷却重复触发）
		for pd: Dictionary in track.pads:
			if not pd.has("uid"):
				continue
			var pdd: float = float(pd["d"])
			if pdd < near_lo or pdd > near_hi:
				continue
			var puid: String = "pad:%d" % int(pd["uid"])
			var pcol: Collider = statics.get(puid, null)
			if pcol == null:
				pcol = Collider.new()
				pcol.id = puid
				pcol.kind = "pickup"
				pcol.layer = L_PICKUP
				pcol.sensor = true
				pcol.owner = pd
				statics[puid] = pcol
			pcol.set_box(RaceTrack.LANE_X[int(pd["lane"])], 0.45, pdd, 0.92, 0.50, 1.45)
			_seen[puid] = true
	for uid: String in statics.keys():
		if not _seen.has(uid):
			statics.erase(uid)

func _set_obstacle_box(col: Collider, o: Dictionary) -> void:
	var typ: String = String(o["type"])
	if typ == "divider":
		var cx: float = float(o.get("x", -1.2))
		var hd: float = float(o.get("half_d", 10.5))
		col.set_ext(cx - 0.12, cx + 0.12, 0.0, 2.25, float(o["d"]) - hd, float(o["d"]) + hd)
		return
	var lx: float = float(o.get("x", RaceTrack.LANE_X[int(o["lane"])]))
	var od: float = float(o["d"])
	match typ:
		"low":
			col.set_ext(lx - OB_HALF_W, lx + OB_HALF_W, 0.0, LOW_TOP, od - 0.25, od + 0.25)
		"high":
			col.set_ext(lx - OB_HALF_W, lx + OB_HALF_W, HIGH_BOTTOM, HIGH_TOP, od - 0.24, od + 0.24)
		"mover":
			col.set_ext(lx - OB_HALF_W, lx + OB_HALF_W, 0.0, BLOCK_TOP, od - 0.35, od + 0.35)
		_:
			col.set_ext(lx - OB_HALF_W, lx + OB_HALF_W, 0.0, BLOCK_TOP, od - 0.35, od + 0.35)

# ---------------------------------------------------------------- 检测与事件

## 检测当前重叠并返回本步事件列表（EXIT 先于 STAY/ENTER 派发，顺序确定）。
func detect() -> Array[Dictionary]:
	_events.clear()
	var cur: Dictionary = {}
	var solids: Array = []
	var pickups: Array = []
	for uid: String in statics.keys():
		var sc: Collider = statics[uid]
		if not sc.enabled:
			continue
		if sc.kind == "obstacle":
			solids.append(sc)
		elif sc.kind == "pickup":
			pickups.append(sc)

	var n: int = runners.size()
	for i: int in n:
		var r: Variant = runners[i]
		if r == null:
			continue
		if r.body_col.enabled:
			for j: int in range(i + 1, n):
				var o2: Variant = runners[j]
				if o2 != null and o2.body_col.enabled:
					_consider(cur, r.body_col, o2.body_col)
			_consider(cur, r.body_col, bound_left)
			_consider(cur, r.body_col, bound_right)
			_consider(cur, r.body_col, ground)
			for sc: Collider in solids:
				_consider(cur, r.body_col, sc)
			for pc: Collider in pickups:
				_consider(cur, r.body_col, pc)
		if r.hit_col.enabled:
			for k: int in n:
				var v: Variant = runners[k]
				if v != null and v != r and v.hurt_col.enabled:
					_consider(cur, r.hit_col, v.hurt_col)

	# EXIT：上一接触、本步不再重叠
	for key: String in _contacts.keys():
		if not cur.has(key):
			var c: Dictionary = _contacts[key]
			_contacts.erase(key)
			_push_event(Ev.EXIT, c["a"], c["b"], String(c["kind"]), Vector3.ZERO)
	# STAY / ENTER
	for key: String in cur.keys():
		var pair: Array = cur[key]
		var a: Collider = pair[0]
		var b: Collider = pair[1]
		var kind: String = pair_kind(a, b)
		var ov: Vector3 = a.overlap_vec(b)
		if _contacts.has(key):
			_push_event(Ev.STAY, a, b, kind, ov)
		else:
			_contacts[key] = {"a": a, "b": b, "kind": kind}
			_push_event(Ev.ENTER, a, b, kind, ov)
	step_count += 1
	return _events

static func pair_kind(a: Collider, b: Collider) -> String:
	var ka: String = a.kind
	var kb: String = b.kind
	return (ka + "+" + kb) if ka <= kb else (kb + "+" + ka)

func _consider(cur: Dictionary, a: Collider, b: Collider) -> void:
	if a == null or b == null or not a.enabled or not b.enabled:
		return
	# 全部按层矩阵检测：不允许绕过矩阵的隐式忽略
	if not can_collide(a.layer, b.layer):
		return
	if not a.overlaps(b, SKIN):
		return
	var first: Collider = a
	var second: Collider = b
	if a.id > b.id:
		first = b
		second = a
	var key: String = first.id + "|" + second.id
	if not cur.has(key):
		cur[key] = [first, second]

func _push_event(ev: int, a: Collider, b: Collider, kind: String, ov: Vector3) -> void:
	var info: Dictionary = {"step": step_count, "overlap": ov}
	var e: Dictionary = {"ev": ev, "a": a, "b": b, "kind": kind, "info": info}
	_events.append(e)
	var tag: String = "enter" if ev == Ev.ENTER else ("stay" if ev == Ev.STAY else "exit")
	stats[tag] = int(stats.get(tag, 0)) + 1
	var pairs: Dictionary = stats["pairs"] as Dictionary
	var pr: Dictionary = pairs.get(kind, {"enter": 0, "stay": 0, "exit": 0})
	pr[tag] = int(pr.get(tag, 0)) + 1
	pairs[kind] = pr
	collision_event.emit(ev, a, b, info)

func contact_count() -> int:
	return _contacts.size()

func active_contact_keys() -> Array:
	return _contacts.keys()
