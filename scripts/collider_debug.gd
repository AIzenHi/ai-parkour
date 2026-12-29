class_name ColliderDebug
extends Node3D
## 碰撞框调试显示：把 CollisionWorld 中的全部碰撞体（玩家/AI 主碰撞体、hurtbox、hitbox、
## 护栏、地面、障碍物、道具）按层着色画成线框，挂在与赛道同坐标的 _world 下，随插值偏移同步。
## 通过 F3 或命令行 `-- --debug-colliders` 开关。

const COL_PLAYER: Color = Color(0.05, 0.62, 0.34)      # 绿：玩家主碰撞体
const COL_AI: Color = Color(0.85, 0.42, 0.08)          # 橙：AI 主碰撞体
const COL_HURT: Color = Color(0.86, 0.78, 0.22)        # 浅黄：hurtbox（受击框）
const COL_HIT: Color = Color(0.88, 0.16, 0.70)         # 洋红：hitbox（肩撞攻击框）
const COL_BOUNDARY: Color = Color(0.16, 0.34, 0.88)    # 蓝：护栏边界
const COL_OBSTACLE: Color = Color(0.92, 0.16, 0.20)    # 红：障碍物
const COL_GROUND: Color = Color(0.34, 0.40, 0.60)      # 灰蓝：地面
const COL_PICKUP: Color = Color(0.88, 0.66, 0.08)      # 金：道具 Token

const NEAR_D: float = 44.0
const MAX_BOXES: int = 220

const EDGES: Array[int] = [0, 1, 1, 2, 2, 3, 3, 0, 4, 5, 5, 6, 6, 7, 7, 4, 0, 4, 1, 5, 2, 6, 3, 7]

var _mesh: ImmediateMesh
var _mi: MeshInstance3D
var _mat: StandardMaterial3D
var _built: bool = false
## 最近一次刷新绘制的统计（自检 / 日志用）
var last_box_count: int = 0
var last_kind_counts: Dictionary = {}

func _ready() -> void:
	_mesh = ImmediateMesh.new()
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.vertex_color_use_as_albedo = true
	_mat.no_depth_test = true          # 透视显示：被遮挡处的碰撞框也可见，便于验收
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.disable_receive_shadows = true
	_mi = MeshInstance3D.new()
	_mi.mesh = _mesh
	_mi.material_override = _mat
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mi.extra_cull_margin = 1000.0
	add_child(_mi)
	visible = false

func clear() -> void:
	visible = false
	if _mesh != null:
		_mesh.clear_surfaces()
	_built = false
	last_box_count = 0

## 每渲染帧重建线框。shifts: Runner -> Vector3(interp - sim)（x, y, d 差值），让碰撞框跟插值后的模型对齐。
func refresh(world: CollisionWorld, shifts: Dictionary, focus_d: float) -> void:
	visible = true
	if world == null:
		return
	var boxes: Array[Dictionary] = []
	# --- 静态体：护栏 / 地面 / 障碍 / 道具
	for uid: String in world.statics.keys():
		var sc: CollisionWorld.Collider = world.statics[uid]
		if not sc.enabled:
			continue
		var c: Color = COL_GROUND
		match sc.kind:
			"boundary": c = COL_BOUNDARY
			"obstacle":
				if absf((sc.d0 + sc.d1) * 0.5 - focus_d) > NEAR_D:
					continue
				c = COL_OBSTACLE
			"pickup":
				if absf((sc.d0 + sc.d1) * 0.5 - focus_d) > NEAR_D:
					continue
				c = COL_PICKUP
			"ground": c = COL_GROUND
			_: c = COL_GROUND
		boxes.append({"col": sc, "color": c, "shift": Vector3.ZERO})
	# --- 跑者：主碰撞体 / hurtbox / hitbox（各自独立碰撞体）
	for r: Variant in world.runners:
		if r == null:
			continue
		var sh: Vector3 = shifts.get(r, Vector3.ZERO)
		if r.body_col.enabled:
			boxes.append({"col": r.body_col, "color": COL_PLAYER if r.is_player else COL_AI, "shift": sh})
		if r.hurt_col.enabled:
			boxes.append({"col": r.hurt_col, "color": COL_HURT, "shift": sh})
		if r.hit_col.enabled:
			boxes.append({"col": r.hit_col, "color": COL_HIT, "shift": sh})
	_rebuild(boxes)

func _rebuild(boxes: Array[Dictionary]) -> void:
	_mesh.clear_surfaces()
	var total: int = mini(boxes.size(), MAX_BOXES)
	last_box_count = total
	last_kind_counts = {}
	if total <= 0:
		_built = false
		return
	_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for i: int in total:
		var entry: Dictionary = boxes[i]
		var col: CollisionWorld.Collider = entry["col"] as CollisionWorld.Collider
		var c: Color = entry["color"] as Color
		var shift: Vector3 = entry["shift"] as Vector3
		var kk: String = col.kind + ("_player" if (col.kind == "runner" and col.owner is Runner and (col.owner as Runner).is_player) else "")
		last_kind_counts[kk] = int(last_kind_counts.get(kk, 0)) + 1
		var x0: float = col.x0 + shift.x
		var x1: float = col.x1 + shift.x
		var y0: float = col.y0 + shift.y
		var y1: float = col.y1 + shift.y
		var z0: float = -(col.d0 + shift.z)
		var z1: float = -(col.d1 + shift.z)
		var corners: Array[Vector3] = [
			Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x0, y1, z0),
			Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1),
		]
		_mesh.surface_set_color(c)
		for e: int in EDGES.size():
			_mesh.surface_add_vertex(corners[EDGES[e]])
	_mesh.surface_end()
	_built = true
