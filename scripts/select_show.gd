class_name SelectShow
extends RefCounted
## 选角台「登场秀」表演器 v2（六角色全员专属编排 + 粒子，2026-12-27）。
## 全部用 11 根骨骼 + 整体位移/旋转/挤压 + 两套 CPUParticles 粒子（A 主粒子 / B 副粒子）程序化演出；
## update() 返回叠加量给 main._update_select：{active, y, rx, ry, rz, sy, bump}。
## 角色编排：DeepSeek 摆尾小跃+喷水+拍肚皮吐泡泡；Claude 敲键盘+伸懒腰+比 OK；
##          ChatGPT 叉腰点头+转圈挥手；Gemini 两连跳+摘星+猫爪比心；
##          GLM 机械敬礼+推进器喷焰+叉腰定格；Kimi 掩口打哈欠+伸懒腰+轻晃提裙。

const BONES: Array[String] = ["Hips", "Spine", "Head", "UpperArmL", "ForearmL", "UpperArmR", "ForearmR", "UpperLegL", "LowerLegL", "UpperLegR", "LowerLegR"]
const I_HIPS: int = 0
const I_SPINE: int = 1
const I_HEAD: int = 2
const I_UARM_L: int = 3
const I_FARM_L: int = 4
const I_UARM_R: int = 5
const I_FARM_R: int = 6
const I_ULEG_L: int = 7
const I_LLEG_L: int = 8
const I_ULEG_R: int = 9
const I_LLEG_R: int = 10

const DUR: Dictionary = {
	"deepseek": 1.95, "claude": 2.05, "chatgpt": 2.15, "gemini": 2.05, "glm": 2.00, "kimi": 2.25, "wave": 1.15,
}

## 粒子预设：pos/dir/grav 用 [x,y,z]；colors 用 [[r,g,b,a], ...]；a_at / b_at 为触发时刻（秒）。
const FX: Dictionary = {
	"deepseek": {
		"a_at": 0.28,
		"a": {"pos": [0.0, 1.72, 0.0], "dir": [0.0, 1.0, 0.0], "spread": 18.0, "v0": 2.3, "v1": 3.6, "grav": [0.0, -5.5, 0.0], "life": 0.85, "amount": 30, "s0": 0.09, "s1": 0.19, "damp": 0.9, "colors": [[0.62, 0.90, 1.0, 0.95], [0.35, 0.65, 1.0, 0.0]]},
		"b_at": 0.76,
		"b": {"pos": [0.0, 1.26, 0.20], "dir": [0.0, 1.0, 0.0], "spread": 62.0, "v0": 0.55, "v1": 1.15, "grav": [0.0, 0.55, 0.0], "life": 1.2, "amount": 16, "s0": 0.10, "s1": 0.22, "damp": 0.5, "colors": [[0.72, 0.90, 1.0, 0.85], [0.55, 0.80, 1.0, 0.0]]},
	},
	"claude": {
		"a_at": 0.20,
		"a": {"pos": [0.0, 1.30, 0.30], "dir": [0.0, 1.0, 0.0], "spread": 70.0, "v0": 0.35, "v1": 0.95, "grav": [0.0, 0.35, 0.0], "life": 0.9, "amount": 22, "s0": 0.06, "s1": 0.13, "damp": 0.9, "colors": [[1.0, 0.70, 0.48, 0.95], [1.0, 0.50, 0.25, 0.0]]},
		"b_at": 1.42,
		"b": {"pos": [0.0, 1.45, 0.18], "dir": [0.0, 1.0, 0.0], "spread": 85.0, "v0": 0.20, "v1": 0.70, "grav": [0.0, -0.40, 0.0], "life": 0.85, "amount": 14, "s0": 0.05, "s1": 0.10, "damp": 0.8, "colors": [[1.0, 0.94, 0.82, 0.9], [0.72, 0.90, 1.0, 0.0]]},
	},
	"chatgpt": {
		"a_at": 0.50,
		"a": {"pos": [0.0, 1.0, 0.05], "dir": [0.0, 1.0, 0.0], "spread": 90.0, "v0": 0.90, "v1": 1.70, "grav": [0.0, 0.40, 0.0], "life": 1.0, "amount": 26, "s0": 0.07, "s1": 0.15, "damp": 0.6, "colors": [[0.45, 0.95, 0.78, 0.92], [0.80, 0.95, 1.0, 0.85], [0.85, 0.65, 1.0, 0.0]]},
		"b_at": 1.30,
		"b": {"pos": [0.5, 1.90, 0.25], "dir": [0.0, 1.0, 0.0], "spread": 55.0, "v0": 0.50, "v1": 1.20, "grav": [0.0, -1.50, 0.0], "life": 0.8, "amount": 14, "s0": 0.06, "s1": 0.12, "damp": 0.7, "colors": [[1.0, 0.93, 0.62, 0.95], [0.50, 0.95, 0.78, 0.0]]},
	},
	"gemini": {
		"a_at": 0.12,
		"a": {"pos": [0.0, 1.35, 0.10], "dir": [0.0, 1.0, 0.0], "spread": 75.0, "v0": 0.90, "v1": 2.00, "grav": [0.0, -1.20, 0.0], "life": 1.0, "amount": 28, "s0": 0.08, "s1": 0.17, "damp": 0.8, "colors": [[0.55, 0.78, 1.0, 0.95], [0.72, 0.55, 1.0, 0.90], [0.96, 0.58, 0.80, 0.85], [1.0, 1.0, 1.0, 0.0]]},
		"b_at": 1.12,
		"b": {"pos": [0.55, 2.10, 0.20], "dir": [0.0, 1.0, 0.0], "spread": 50.0, "v0": 0.40, "v1": 1.00, "grav": [0.0, -0.80, 0.0], "life": 0.8, "amount": 12, "s0": 0.05, "s1": 0.11, "damp": 0.6, "colors": [[1.0, 0.96, 0.78, 0.95], [0.72, 0.80, 1.0, 0.0]]},
	},
	"glm": {
		"a_at": 0.50,
		"a": {"pos": [0.0, 1.05, -0.28], "dir": [0.0, -0.08, -1.0], "spread": 18.0, "v0": 1.8, "v1": 3.0, "grav": [0.0, 0.30, 0.0], "life": 0.55, "amount": 26, "s0": 0.08, "s1": 0.16, "damp": 0.4, "colors": [[0.45, 0.85, 1.0, 0.95], [0.25, 0.50, 1.0, 0.0]]},
		"b_at": 0.80,
		"b": {"pos": [0.0, 1.25, 0.0], "dir": [0.0, 1.0, 0.0], "spread": 120.0, "v0": 0.40, "v1": 1.00, "grav": [0.0, -0.60, 0.0], "life": 0.8, "amount": 16, "s0": 0.05, "s1": 0.11, "damp": 0.7, "colors": [[0.55, 0.90, 1.0, 0.9], [0.35, 0.60, 1.0, 0.0]]},
	},
	"kimi": {
		"a_at": 0.28,
		"a": {"pos": [0.0, 1.30, 0.10], "dir": [0.0, 1.0, 0.0], "spread": 85.0, "v0": 0.30, "v1": 0.85, "grav": [0.0, 0.25, 0.0], "life": 1.5, "amount": 22, "s0": 0.07, "s1": 0.17, "damp": 0.4, "colors": [[0.82, 0.88, 1.0, 0.88], [0.62, 0.72, 1.0, 0.0]]},
		"b_at": 1.00,
		"b": {"pos": [0.0, 1.95, 0.05], "dir": [0.0, 1.0, 0.0], "spread": 70.0, "v0": 0.35, "v1": 0.90, "grav": [0.0, -0.50, 0.0], "life": 1.0, "amount": 12, "s0": 0.05, "s1": 0.11, "damp": 0.6, "colors": [[1.0, 1.0, 1.0, 0.92], [0.75, 0.82, 1.0, 0.0]]},
	},
	"wave": {
		"a_at": 0.12,
		"a": {"pos": [0.0, 1.45, 0.12], "dir": [0.0, 1.0, 0.0], "spread": 80.0, "v0": 0.35, "v1": 0.9, "grav": [0.0, -0.4, 0.0], "life": 0.85, "amount": 14, "s0": 0.05, "s1": 0.11, "damp": 0.7, "colors": [[1.0, 0.92, 0.70, 0.9], [1.0, 0.85, 0.60, 0.0]]},
	},
}

var last_result: Dictionary = {}
var last_action: String = ""

var _mascot: Node3D = null
var _pivot: Node3D = null
var _char: String = ""
var _skel: Skeleton3D = null
var _bidx: Array[int] = []
var _rest: Array[Quaternion] = []
var _cur: Array[Vector3] = []
var _tgt: Array[Vector3] = []
var _action: String = ""
var _t: float = 0.0
var _dur: float = 0.0
var _spout: CPUParticles3D = null
var _bubble: CPUParticles3D = null
var _spout_fired: bool = false
var _bubble_fired: bool = false
var _a_at: float = 0.0
var _b_at: float = 999.0
var _bump: float = 0.0
var _fx_owner: Node3D = null

## 把表演器对准某只展厅吉祥物（会先把上一只的骨骼与粒子复位）。
func focus(mascot: Node3D, char_id: String) -> void:
	reset()
	if mascot == null or not is_instance_valid(mascot):
		return
	_mascot = mascot
	_char = char_id
	_pivot = mascot.get_node_or_null("Pivot") as Node3D
	_skel = null
	_bidx.clear()
	_rest.clear()
	_cur.clear()
	_tgt.clear()
	if _pivot != null and _pivot.has_meta("skeleton"):
		var sk: Skeleton3D = _pivot.get_meta("skeleton") as Skeleton3D
		if sk != null and sk.get_bone_count() >= BONES.size():
			var idxs: Array[int] = []
			var ok: bool = true
			for bn: String in BONES:
				var bi: int = sk.find_bone(bn)
				if bi < 0:
					ok = false
					break
				idxs.append(bi)
			if ok:
				_skel = sk
				_bidx = idxs
				for bi2: int in _bidx:
					_rest.append(sk.get_bone_rest(bi2).basis.get_rotation_quaternion())
					_cur.append(Vector3.ZERO)
					_tgt.append(Vector3.ZERO)
	_ensure_fx()

## 开始本次角色的登场动作。
func play() -> void:
	if _mascot == null or not is_instance_valid(_mascot):
		return
	_action = _char if DUR.has(_char) else "wave"
	last_action = _action
	_t = 0.0
	_dur = float(DUR.get(_action, 1.15))
	_spout_fired = false
	_bubble_fired = false
	_bump = 1.0
	for i: int in _cur.size():
		_cur[i] = Vector3.ZERO
	_configure_fx()

func is_playing() -> bool:
	return _action != ""

func reset() -> void:
	_restore_rest()
	_action = ""
	_t = 0.0
	_dur = 0.0
	_bump = 0.0
	_stop_fx()
	_skel = null
	_mascot = null
	_pivot = null
	_char = ""
	last_result = {}

func _stop_fx() -> void:
	if _spout != null and is_instance_valid(_spout):
		_spout.emitting = false
	if _bubble != null and is_instance_valid(_bubble):
		_bubble.emitting = false

func _restore_rest() -> void:
	if _skel != null and is_instance_valid(_skel):
		for i: int in _bidx.size():
			_skel.set_bone_pose_rotation(_bidx[i], _rest[i])
	for i: int in _cur.size():
		_cur[i] = Vector3.ZERO

func _ensure_fx() -> void:
	if _fx_owner == _mascot and _spout != null and is_instance_valid(_spout):
		return
	_fx_owner = _mascot
	_spout = _make_particles()
	_spout.name = "ShowFxPrimary"
	_mascot.add_child(_spout)
	_bubble = _make_particles()
	_bubble.name = "ShowFxSecondary"
	_mascot.add_child(_bubble)

func _make_particles() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var qm := QuadMesh.new()
	qm.size = Vector2(1.0, 1.0)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = Vfx.soft_texture()
	m.albedo_color = Color.WHITE
	m.vertex_color_use_as_albedo = true
	m.disable_receive_shadows = true
	qm.material = m
	p.mesh = qm
	return p

func _v3(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))

func _apply_preset(p: CPUParticles3D, d: Dictionary) -> void:
	if p == null or not is_instance_valid(p) or d.is_empty():
		return
	p.position = _v3(d["pos"] as Array)
	p.direction = _v3(d["dir"] as Array)
	p.spread = float(d["spread"])
	p.amount = int(d["amount"])
	p.lifetime = float(d["life"])
	p.explosiveness = 0.9
	p.randomness = 0.35
	p.initial_velocity_min = float(d["v0"])
	p.initial_velocity_max = float(d["v1"])
	p.gravity = _v3(d["grav"] as Array)
	var damp: float = float(d.get("damp", 0.7))
	p.damping_min = damp * 0.6
	p.damping_max = damp * 1.2
	p.scale_amount_min = float(d["s0"])
	p.scale_amount_max = float(d["s1"])
	p.emitting = false
	var cols: Array = d["colors"] as Array
	var offs := PackedFloat32Array()
	var cs := PackedColorArray()
	var n: int = cols.size()
	for i: int in n:
		var c: Array = cols[i] as Array
		offs.append(float(i) / float(maxi(n - 1, 1)))
		cs.append(Color(float(c[0]), float(c[1]), float(c[2]), float(c[3])))
	var g := Gradient.new()
	g.offsets = offs
	g.colors = cs
	p.color_ramp = g

func _configure_fx() -> void:
	var fx: Dictionary = FX.get(_action, FX["wave"]) as Dictionary
	_a_at = float(fx.get("a_at", 0.15))
	_b_at = float(fx.get("b_at", 999.0))
	if fx.has("a"):
		_apply_preset(_spout, fx["a"] as Dictionary)
	if fx.has("b"):
		_apply_preset(_bubble, fx["b"] as Dictionary)

func _fire(p: CPUParticles3D) -> void:
	if p == null or not is_instance_valid(p):
		return
	p.emitting = false
	p.restart()
	p.emitting = true

func _bell(x: float) -> float:
	if x <= 0.0 or x >= 1.0:
		return 0.0
	return sin(PI * x)

## 每帧推进；返回叠加量（无表演时返回 active=false 的零值字典）。
func update(dt: float) -> Dictionary:
	if _action == "" or _mascot == null or not is_instance_valid(_mascot):
		return {"active": false, "y": 0.0, "rx": 0.0, "ry": 0.0, "rz": 0.0, "sy": 1.0, "bump": 0.0}
	_t += dt
	if _t >= _dur:
		_action = ""
		_restore_rest()
		last_result = {"active": false, "y": 0.0, "rx": 0.0, "ry": 0.0, "rz": 0.0, "sy": 1.0, "bump": 0.0}
		return last_result
	for i: int in _tgt.size():
		_tgt[i] = Vector3.ZERO
	var y: float = 0.0
	var sy: float = 1.0
	var rz: float = 0.0
	var rx: float = 0.0
	var ry: float = 0.0
	var t: float = _t
	var tgt: Array[Vector3] = _tgt
	match _action:
		"deepseek":
			_choreo_deepseek(t, tgt)
			var d: Array = _choreo_out
			y = float(d[0]); sy = float(d[1]); rz = float(d[2]); rx = float(d[3]); ry = float(d[4])
		"claude":
			_choreo_claude(t, tgt)
			var d: Array = _choreo_out
			y = float(d[0]); sy = float(d[1]); rz = float(d[2]); rx = float(d[3]); ry = float(d[4])
		"chatgpt":
			_choreo_chatgpt(t, tgt)
			var d: Array = _choreo_out
			y = float(d[0]); sy = float(d[1]); rz = float(d[2]); rx = float(d[3]); ry = float(d[4])
		"gemini":
			_choreo_gemini(t, tgt)
			var d: Array = _choreo_out
			y = float(d[0]); sy = float(d[1]); rz = float(d[2]); rx = float(d[3]); ry = float(d[4])
		"glm":
			_choreo_glm(t, tgt)
			var d: Array = _choreo_out
			y = float(d[0]); sy = float(d[1]); rz = float(d[2]); rx = float(d[3]); ry = float(d[4])
		"kimi":
			_choreo_kimi(t, tgt)
			var d: Array = _choreo_out
			y = float(d[0]); sy = float(d[1]); rz = float(d[2]); rx = float(d[3]); ry = float(d[4])
		_:
			_choreo_wave(t, tgt)
			var d: Array = _choreo_out
			y = float(d[0]); sy = float(d[1]); rz = float(d[2]); rx = float(d[3]); ry = float(d[4])
	# 粒子触发
	if not _spout_fired and _spout != null and t >= _a_at:
		_spout_fired = true
		_fire(_spout)
	if not _bubble_fired and _bubble != null and t >= _b_at:
		_bubble_fired = true
		_fire(_bubble)
	var k: float = 1.0 - exp(-dt * 22.0)
	for i: int in _cur.size():
		_cur[i] = _cur[i].lerp(_tgt[i], k)
	if _skel != null and is_instance_valid(_skel):
		for i: int in _bidx.size():
			# Q * rest：把登场编排的欧拉量按模型空间轴叠加到骨骼 rest 朝向上（旧 rig 的 rest 为单位，结果不变）
			_skel.set_bone_pose_rotation(_bidx[i], Quaternion.from_euler(_cur[i]) * _rest[i])
	_bump = maxf(0.0, _bump - dt * 2.6)
	last_result = {"active": true, "y": y, "rx": rx, "ry": ry, "rz": rz, "sy": sy, "bump": _bump}
	return last_result

# 编舞函数把 [y, sy, rz, rx, ry] 写进这里（避免多层 Dictionary 分配）
var _choreo_out: Array = [0.0, 1.0, 0.0, 0.0, 0.0]

func _choreo_deepseek(t: float, tgt: Array[Vector3]) -> void:
	var y: float = 0.0
	var sy: float = 1.0
	var rz: float = 0.0
	var rx: float = 0.0
	# ① 蓄力下蹲 [0, 0.18]
	if t < 0.18:
		var u: float = t / 0.18
		var cr: float = sin(PI * 0.5 * u)
		y -= 0.06 * cr
		sy = 1.0 - 0.05 * cr
		tgt[I_SPINE] = Vector3(0.16 * cr, 0.0, 0.0)
		tgt[I_UARM_L] = Vector3(0.25 * cr, 0.0, -0.30 * cr)
		tgt[I_UARM_R] = Vector3(0.25 * cr, 0.0, 0.30 * cr)
	# ② 摆尾小跃 + 头顶喷水柱 [0.18, 0.64]
	var h1: float = _bell((t - 0.18) / 0.46)
	if h1 > 0.0:
		y += 0.30 * h1
		sy = 1.0 + 0.075 * h1
		rz = 0.15 * sin((t - 0.18) * 16.0) * h1
		tgt[I_UARM_L] = Vector3(-0.55 * h1, 0.0, -1.05 * h1)
		tgt[I_UARM_R] = Vector3(-0.55 * h1, 0.0, 1.05 * h1)
		tgt[I_FARM_L] = Vector3(-0.28 * h1, 0.0, 0.0)
		tgt[I_FARM_R] = Vector3(-0.28 * h1, 0.0, 0.0)
		tgt[I_HEAD] = Vector3(-0.18 * h1, 0.0, 0.0)
		tgt[I_SPINE] = Vector3(-0.10 * h1, 0.0, 0.0)
		tgt[I_ULEG_L] = Vector3(-0.48 * h1, 0.0, -0.14 * h1)
		tgt[I_ULEG_R] = Vector3(-0.48 * h1, 0.0, 0.14 * h1)
		tgt[I_LLEG_L] = Vector3(0.82 * h1, 0.0, 0.0)
		tgt[I_LLEG_R] = Vector3(0.82 * h1, 0.0, 0.0)
	# ③ 拍拍肚皮两下 + 第二小跳 + 泡泡 [0.70, 1.30]
	if t >= 0.70 and t < 1.30:
		var u2: float = (t - 0.70) / 0.60
		var pat: float = sin(u2 * PI * 4.0)
		var env: float = sin(PI * clampf(u2, 0.0, 1.0))
		if u2 < 0.5:
			y += 0.085 * sin(PI * clampf(u2 * 2.0, 0.0, 1.0))
		tgt[I_UARM_L] = Vector3(-1.02 - 0.18 * pat, 0.0, 0.26)
		tgt[I_UARM_R] = Vector3(-1.02 + 0.18 * pat, 0.0, -0.26)
		tgt[I_FARM_L] = Vector3(-1.05 - 0.42 * maxf(0.0, pat), 0.0, -0.34)
		tgt[I_FARM_R] = Vector3(-1.05 - 0.42 * maxf(0.0, -pat), 0.0, 0.34)
		tgt[I_HEAD] = Vector3(0.12 * env, 0.0, 0.15 * sin(env * PI * 4.0) * env)
		tgt[I_SPINE] = Vector3(0.13 * env, 0.0, 0.07 * sin(env * PI * 4.0) * env)
	# ④ 挥手定格 [1.30, 1.95]
	if t >= 1.30:
		var u3: float = clampf((t - 1.30) / 0.22, 0.0, 1.0)
		var calm: float = 1.0 - 0.35 * clampf((t - 1.66) / 0.28, 0.0, 1.0)
		tgt[I_UARM_R] = Vector3(-2.20 * u3, 0.0, (0.42 + 0.26 * sin(t * 13.0)) * calm * u3)
		tgt[I_FARM_R] = Vector3(-0.38 * u3, 0.0, 0.0)
		tgt[I_UARM_L] = Vector3(-0.20 * u3, 0.0, -0.34 * u3)
		tgt[I_FARM_L] = Vector3(-0.80 * u3, 0.0, 0.0)
		tgt[I_HEAD] = Vector3(0.0, 0.0, 0.17 * sin(t * 3.0) * u3)
		tgt[I_SPINE] = Vector3(0.0, 0.0, 0.05 * sin(t * 3.0) * u3)
		rz = 0.055 * sin(t * 4.4) * u3
	_choreo_out = [y, sy, rz, rx, 0.0]

func _choreo_claude(t: float, tgt: Array[Vector3]) -> void:
	var y: float = 0.0
	var sy: float = 1.0
	var rz: float = 0.0
	# 预备抬臂 [0, 0.14]
	if t < 0.14:
		var u: float = t / 0.14
		tgt[I_UARM_L] = Vector3(-0.85 * u, 0.0, -0.10 * u)
		tgt[I_UARM_R] = Vector3(-0.85 * u, 0.0, 0.10 * u)
		tgt[I_FARM_L] = Vector3(-1.15 * u, 0.0, 0.0)
		tgt[I_FARM_R] = Vector3(-1.15 * u, 0.0, 0.0)
		tgt[I_SPINE] = Vector3(0.08 * u, 0.0, 0.0)
	# 敲键盘 [0.14, 0.92]
	if t >= 0.14 and t < 0.92:
		var tap: float = sin((t - 0.14) * 20.0)
		var k: float = clampf((t - 0.14) / 0.10, 0.0, 1.0) * clampf((0.92 - t) / 0.10, 0.0, 1.0)
		tgt[I_UARM_L] = Vector3(-0.88 - 0.10 * tap * k, 0.0, -0.12)
		tgt[I_UARM_R] = Vector3(-0.88 + 0.10 * tap * k, 0.0, 0.12)
		tgt[I_FARM_L] = Vector3(-1.22 + 0.26 * tap * k, 0.0, 0.0)
		tgt[I_FARM_R] = Vector3(-1.22 - 0.26 * tap * k, 0.0, 0.0)
		tgt[I_HEAD] = Vector3(0.05 * sin(t * 9.0) * k, 0.0, 0.04 * sin(t * 4.5))
		tgt[I_SPINE] = Vector3(0.10 + 0.02 * sin(t * 9.0), 0.0, 0.02 * sin(t * 4.5))
		rz = 0.03 * sin((t - 0.14) * 7.2) * k
		y = 0.015 * absf(sin((t - 0.14) * 9.0)) * k
	# 伸懒腰 [0.92, 1.38]
	var su: float = _bell((t - 0.92) / 0.46)
	if su > 0.0:
		tgt[I_UARM_L] = Vector3(-2.50 * su, 0.0, -0.36 * su)
		tgt[I_UARM_R] = Vector3(-2.50 * su, 0.0, 0.36 * su)
		tgt[I_FARM_L] = Vector3(-0.25 * su, 0.0, 0.0)
		tgt[I_FARM_R] = Vector3(-0.25 * su, 0.0, 0.0)
		tgt[I_SPINE] = Vector3(-0.16 * su, 0.0, 0.0)
		tgt[I_HEAD] = Vector3(-0.20 * su, 0.0, 0.0)
		y += 0.05 * su
		sy = 1.0 + 0.05 * su
	# 右手比 OK 定格 [1.38, 2.05]
	if t >= 1.38:
		var u3: float = clampf((t - 1.38) / 0.20, 0.0, 1.0)
		var sway3: float = clampf((t - 1.86) / 0.19, 0.0, 1.0)
		tgt[I_UARM_R] = Vector3(-1.35 * u3, 0.0, 0.34 * u3)
		tgt[I_FARM_R] = Vector3(-1.55 * u3, 0.0, 0.0)
		tgt[I_UARM_L] = Vector3(-0.10 * u3, 0.0, -0.30 * u3)
		tgt[I_FARM_L] = Vector3(-0.45 * u3, 0.0, 0.0)
		tgt[I_HEAD] = Vector3(0.04 * u3, 0.0, 0.13 * u3 * (1.0 - 0.4 * sway3))
		tgt[I_SPINE] = Vector3(0.03 * u3, 0.0, 0.03 * sin(t * 3.0) * u3)
		rz = 0.04 * sin(t * 3.6) * u3
	_choreo_out = [y, sy, rz, 0.0, 0.0]

func _choreo_chatgpt(t: float, tgt: Array[Vector3]) -> void:
	var y: float = 0.0
	var sy: float = 1.0
	var rz: float = 0.0
	var ry: float = 0.0
	# 叉腰 + 点头 [0, 0.50]
	if t < 0.50:
		var u: float = clampf(t / 0.14, 0.0, 1.0)
		var nod: float = sin(t * 14.0) * 0.09 * clampf((0.44 - t) / 0.08, 0.0, 1.0)
		tgt[I_UARM_L] = Vector3(0.10 * u, 0.0, -0.62 * u)
		tgt[I_UARM_R] = Vector3(0.10 * u, 0.0, 0.62 * u)
		tgt[I_FARM_L] = Vector3(-0.95 * u, 0.0, 0.50 * u)
		tgt[I_FARM_R] = Vector3(-0.95 * u, 0.0, -0.50 * u)
		tgt[I_HEAD] = Vector3(nod, 0.0, 0.0)
		tgt[I_SPINE] = Vector3(-0.04 * u, 0.0, 0.03 * sin(t * 7.0))
		y = 0.012 * absf(sin(t * 7.0)) * u
	# 原地转圈 [0.44, 1.16]
	if t >= 0.44 and t < 1.16:
		var u2: float = (t - 0.44) / 0.72
		var e2: float = u2 * u2 * (3.0 - 2.0 * u2)
		ry = TAU * e2
		var sp: float = _bell(u2)
		tgt[I_UARM_L] = Vector3(-0.25, 0.0, -0.95 * sp - 0.15)
		tgt[I_UARM_R] = Vector3(-0.25, 0.0, 0.95 * sp + 0.15)
		tgt[I_FARM_L] = Vector3(-0.35 * sp, 0.0, 0.0)
		tgt[I_FARM_R] = Vector3(-0.35 * sp, 0.0, 0.0)
		tgt[I_HEAD] = Vector3(-0.05 * sp, 0.0, 0.10 * sp)
		y = 0.06 * sp
		sy = 1.0 + 0.03 * sp
	# 挥手定格 [1.16, 2.15]
	if t >= 1.16:
		var u3: float = clampf((t - 1.16) / 0.20, 0.0, 1.0)
		var calm: float = 1.0 - 0.35 * clampf((t - 1.86) / 0.29, 0.0, 1.0)
		tgt[I_UARM_R] = Vector3(-2.25 * u3, 0.0, (0.42 + 0.24 * sin(t * 13.0)) * calm * u3)
		tgt[I_FARM_R] = Vector3(-0.36 * u3, 0.0, 0.0)
		tgt[I_UARM_L] = Vector3(0.08 * u3, 0.0, -0.55 * u3)
		tgt[I_FARM_L] = Vector3(-0.85 * u3, 0.0, 0.45 * u3)
		tgt[I_HEAD] = Vector3(0.0, 0.0, 0.10 * sin(t * 2.6) * u3)
		tgt[I_SPINE] = Vector3(0.0, 0.0, 0.04 * sin(t * 3.4) * u3)
		rz = 0.05 * sin(t * 4.2) * u3
	_choreo_out = [y, sy, rz, 0.0, ry]

func _choreo_gemini(t: float, tgt: Array[Vector3]) -> void:
	var y: float = 0.0
	var sy: float = 1.0
	var rz: float = 0.0
	# 两次轻点跳 [0.08, 0.80]
	var h1: float = _bell((t - 0.08) / 0.34)
	var h2: float = _bell((t - 0.46) / 0.34)
	var hh: float = h1 + h2
	if hh > 0.0:
		y += 0.17 * h1 + 0.15 * h2
		sy += 0.04 * hh
		rz = 0.12 * sin(t * 15.0) * hh
		tgt[I_UARM_L] = Vector3(-1.05 * hh, 0.0, -0.75 * hh)
		tgt[I_UARM_R] = Vector3(-1.05 * hh, 0.0, 0.75 * hh)
		tgt[I_FARM_L] = Vector3(-0.55 * hh, 0.0, 0.0)
		tgt[I_FARM_R] = Vector3(-0.55 * hh, 0.0, 0.0)
		tgt[I_HEAD] = Vector3(-0.10 * hh, 0.0, 0.10 * sin(t * 12.0))
		tgt[I_ULEG_L] = Vector3(-0.30 * hh, 0.0, -0.08)
		tgt[I_ULEG_R] = Vector3(-0.30 * hh, 0.0, 0.08)
		tgt[I_LLEG_L] = Vector3(0.42 * hh, 0.0, 0.0)
		tgt[I_LLEG_R] = Vector3(0.42 * hh, 0.0, 0.0)
	# 摘星 [0.90, 1.46]
	var st: float = _bell((t - 0.90) / 0.56)
	if st > 0.0:
		tgt[I_UARM_R] = Vector3(-2.45 * st, 0.0, 0.38 * st)
		tgt[I_FARM_R] = Vector3(-0.22 * st, 0.0, 0.0)
		tgt[I_UARM_L] = Vector3(-0.15 * st, 0.0, -0.55 * st)
		tgt[I_HEAD] = Vector3(-0.20 * st, 0.0, -0.10 * st)
		tgt[I_SPINE] = Vector3(-0.08 * st, 0.0, 0.0)
		y += 0.04 * st
		sy += 0.035 * st
	# 猫爪比心收尾 [1.46, 2.05]
	if t >= 1.46:
		var u3: float = clampf((t - 1.46) / 0.20, 0.0, 1.0)
		var b3: float = 0.5 + 0.5 * sin((t - 1.46) * 9.0)
		tgt[I_UARM_L] = Vector3(-1.30 * u3, 0.0, 0.30 * u3)
		tgt[I_UARM_R] = Vector3(-1.30 * u3, 0.0, -0.30 * u3)
		tgt[I_FARM_L] = Vector3(-1.55 * u3, 0.0, 0.30 * u3)
		tgt[I_FARM_R] = Vector3(-1.55 * u3, 0.0, -0.30 * u3)
		tgt[I_HEAD] = Vector3(0.04 * u3, 0.0, 0.16 * u3)
		tgt[I_SPINE] = Vector3(0.04 * u3, 0.0, 0.05 * sin((t - 1.46) * 4.5) * u3)
		y += 0.025 * b3 * u3
		rz = 0.06 * sin((t - 1.46) * 4.5) * u3
	_choreo_out = [y, sy, rz, 0.0, 0.0]

func _choreo_glm(t: float, tgt: Array[Vector3]) -> void:
	var y: float = 0.0
	var sy: float = 1.0
	var rz: float = 0.0
	# 待机自检 [0, 0.34]
	if t < 0.36:
		var u: float = clampf(t / 0.12, 0.0, 1.0)
		tgt[I_UARM_L] = Vector3(0.05 * u, 0.0, -0.16 * u)
		tgt[I_UARM_R] = Vector3(0.05 * u, 0.0, 0.16 * u)
		rz = 0.018 * sin(t * 40.0) * u
		sy = 1.0 + 0.015 * u
	# 机械敬礼 [0.34, 1.12]
	if t >= 0.34 and t < 1.12:
		var u2: float = clampf((t - 0.34) / 0.16, 0.0, 1.0) * (1.0 - clampf((t - 0.98) / 0.14, 0.0, 1.0))
		var nod: float = sin(clampf((t - 0.36) / 0.5, 0.0, 1.0) * PI * 2.0) * 0.09
		tgt[I_UARM_R] = Vector3(-1.65 * u2, 0.0, 0.30 * u2)
		tgt[I_FARM_R] = Vector3(-1.95 * u2, 0.0, 0.0)
		tgt[I_UARM_L] = Vector3(0.06 * u2, 0.0, -0.10 * u2)
		tgt[I_HEAD] = Vector3(0.04 * u2 + nod, 0.0, 0.0)
		tgt[I_SPINE] = Vector3(-0.03 * u2, 0.0, 0.0)
	# 推进器喷焰造成的身体前倾与抬升 [0.50, 1.12]
	var jt: float = _bell((t - 0.50) / 0.62)
	if jt > 0.0:
		tgt[I_SPINE] = tgt[I_SPINE] + Vector3(0.14 * jt, 0.0, 0.0)
		tgt[I_HEAD] = tgt[I_HEAD] + Vector3(-0.10 * jt, 0.0, 0.0)
		y += 0.055 * jt
		sy += 0.025 * jt
	# 收尾叉腰定格 [1.12, 2.0]
	if t >= 1.12:
		var u3: float = clampf((t - 1.12) / 0.20, 0.0, 1.0)
		var tick: float = sin(clampf((t - 1.30) / 0.25, 0.0, 1.0) * PI * 2.0) * 0.08
		tgt[I_UARM_L] = Vector3(-0.02 * u3, 0.0, -0.42 * u3)
		tgt[I_UARM_R] = Vector3(-0.02 * u3, 0.0, 0.42 * u3)
		tgt[I_FARM_L] = Vector3(-0.75 * u3, 0.0, 0.40 * u3)
		tgt[I_FARM_R] = Vector3(-0.75 * u3, 0.0, -0.40 * u3)
		tgt[I_HEAD] = Vector3(tick, 0.0, 0.0)
	_choreo_out = [y, sy, rz, 0.0, 0.0]

func _choreo_kimi(t: float, tgt: Array[Vector3]) -> void:
	var y: float = 0.0
	var sy: float = 1.0
	var rz: float = 0.0
	# 静立低头 [0, 0.30]
	if t < 0.30:
		var u: float = clampf(t / 0.14, 0.0, 1.0)
		tgt[I_HEAD] = Vector3(0.10 * u, 0.0, 0.04 * u)
		tgt[I_SPINE] = Vector3(0.04 * u, 0.0, 0.0)
		tgt[I_UARM_L] = Vector3(0.0, 0.0, -0.06 * u)
		tgt[I_UARM_R] = Vector3(0.0, 0.0, 0.06 * u)
	# 掩口打哈欠 [0.24, 0.86]
	var yu: float = _bell((t - 0.24) / 0.62)
	if yu > 0.0:
		tgt[I_UARM_R] = Vector3(-1.05 * yu, 0.0, -0.22 * yu)
		tgt[I_FARM_R] = Vector3(-2.10 * yu, 0.0, -0.15 * yu)
		tgt[I_UARM_L] = Vector3(-0.10 * yu, 0.0, -0.10 * yu)
		tgt[I_FARM_L] = Vector3(-0.35 * yu, 0.0, 0.0)
		tgt[I_HEAD] = Vector3(0.14 * yu, 0.0, 0.08 * yu)
		tgt[I_SPINE] = Vector3(0.09 * yu, 0.0, 0.03 * yu)
		sy += 0.02 * yu
		y -= 0.015 * yu
	# 伸懒腰 [0.82, 1.58]
	var su: float = _bell((t - 0.82) / 0.76)
	if su > 0.0:
		tgt[I_UARM_L] = Vector3(-2.45 * su, 0.0, -0.30 * su)
		tgt[I_UARM_R] = Vector3(-2.45 * su, 0.0, 0.30 * su)
		tgt[I_FARM_L] = Vector3(-0.22 * su, 0.0, 0.0)
		tgt[I_FARM_R] = Vector3(-0.22 * su, 0.0, 0.0)
		tgt[I_SPINE] = Vector3(-0.17 * su, 0.0, 0.0)
		tgt[I_HEAD] = Vector3(-0.16 * su, 0.0, 0.0)
		y += 0.05 * su
		sy += 0.05 * su
	# 垂手轻晃提裙 [1.58, 2.25]
	if t >= 1.58:
		var u3: float = clampf((t - 1.58) / 0.22, 0.0, 1.0)
		var calm: float = 1.0 - 0.3 * clampf((t - 2.0) / 0.25, 0.0, 1.0)
		tgt[I_UARM_R] = Vector3(-0.40 * u3, 0.0, 0.46 * u3)
		tgt[I_FARM_R] = Vector3(-0.85 * u3, 0.0, 0.0)
		tgt[I_UARM_L] = Vector3(-0.10 * u3, 0.0, -0.30 * u3)
		tgt[I_FARM_L] = Vector3(-0.55 * u3, 0.0, 0.0)
		tgt[I_HEAD] = Vector3(0.02 * u3, 0.0, 0.12 * sin((t - 1.58) * 2.8) * u3 * calm)
		tgt[I_SPINE] = Vector3(0.0, 0.0, 0.04 * sin((t - 1.58) * 2.8) * u3 * calm)
		rz = 0.04 * sin((t - 1.58) * 3.3) * u3 * calm
	_choreo_out = [y, sy, rz, 0.0, 0.0]

func _choreo_wave(t: float, tgt: Array[Vector3]) -> void:
	var u0: float = clampf(t / 0.16, 0.0, 1.0)
	var hop: float = _bell((t - 0.08) / 0.46)
	var y: float = 0.10 * hop
	var sy: float = 1.0 + 0.04 * hop
	var rz: float = 0.045 * sin(t * 6.0) * u0
	tgt[I_UARM_R] = Vector3(-2.10 * u0, 0.0, (0.40 + 0.24 * sin(t * 14.0)) * u0)
	tgt[I_FARM_R] = Vector3(-0.40 * u0, 0.0, 0.0)
	tgt[I_HEAD] = Vector3(0.0, 0.0, 0.14 * u0 * (1.0 - 0.5 * clampf((t - 0.80) / 0.30, 0.0, 1.0)))
	_choreo_out = [y, sy, rz, 0.0, 0.0]
