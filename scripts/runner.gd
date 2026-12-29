class_name Runner
extends Node3D
## 赛道上的选手：玩家与 5 名 AI 对手共用同一套状态机、碰撞体与动画驱动。
## 位置约定：d 为沿赛道前进的里程（米），节点放在 _world 里，位置 = (x, y, -d)。
##
## 物理与碰撞（每个跑者都是独立碰撞体，不只给主角配）：
##  - body_col  : 主碰撞体（层 PLAYER / AI），参与 跑者↔跑者、护栏、障碍物、地面、道具 的层矩阵检测
##  - hurt_col  : 受击框（层 HURTBOX），尺寸/位置随姿态同步（滑铲变矮、腾空上移、受击略胀）
##  - hit_col   : 肩撞攻击框（层 HITBOX），仅在肩撞攻击窗口按动画进度前探摆动
## 状态机（MoveState）：NORMAL → HIT（受击硬直）→ RESET（平滑复位）→ NORMAL；
##   OUT_OF_CONTROL（失控漂移）→ RESET；FINISHED（冲线后退出碰撞）。
## 位移全部缓动/阻尼：车道转向指数阻尼；被撞的横向/纵向击退用速度积分 + 阻尼，绝无瞬移。

## 撞到障碍、开始减速时发出。
signal stumbled(runner: Runner)
## 冲过终点线时发出。
signal crossed_finish(runner: Runner)
## 成功起跳时发出（玩家与 AI 共用，音频只监听玩家）。
signal jumped(runner: Runner)
## 成功滑铲时发出。
signal slid(runner: Runner)
## 吃到 Token 时发出。
signal token_collected(runner: Runner)
## 与其他选手发生肩撞时发出。
signal bumped(runner: Runner)
## 运动状态切换时发出（state: MoveState）。
signal state_changed(runner: Runner, new_state: int)

enum MoveState { NORMAL, HIT, OUT_OF_CONTROL, RESET, FINISHED }

const LANE_X: Array[float] = [-2.4, 0.0, 2.4]
const GRAVITY: float = 42.0
const JUMP_V: float = 13.0
const SLIDE_TIME: float = 0.62
const BASE_SPEED: float = 15.5
const TOP_SPEED: float = 22.0

# ---- 简化碰撞体（随姿态/关键帧同步）
const BODY_HW: float = 0.30            ## 主碰撞体半宽
const BODY_HD: float = 0.20            ## 主碰撞体半深（沿 d）
const STAND_H: float = 1.10            ## 站立高
const SLIDE_H: float = 0.58            ## 滑铲高（可穿过底高 0.95 的限高门）
const AIR_H: float = 1.02              ## 腾空高
const HIT_H: float = 1.06              ## 受击硬直高
const HURT_HW: float = 0.36
const HURT_HD: float = 0.26

# ---- 碰撞响应/状态时间参数
const SHOVE_TIME: float = 0.55         ## 肩撞攻击窗口（hitbox 激活）
const BUMP_TIME: float = 0.55          ## 肩撞姿态（倾斜护住）时长
const OUT_OF_CONTROL_TIME: float = 0.55
const RESET_MAX_TIME: float = 0.85     ## 复位兜底：超时也平滑回到车道
const KNOCK_DAMP: float = 5.5          ## 击退速度阻尼（1/s）
const HIT_IMMUNITY: float = 0.30       ## 受击结束后的无敌余量

var roster_index: int = 0
var roster: Dictionary = {}
var is_player: bool = false
var lane: int = 1
var d: float = 0.0
var x: float = 0.0
var y: float = 0.0
var vy: float = 0.0
var move_speed: float = 0.0
var race_len: float = 780.0
var racing: bool = false
var finished: bool = false
var prep_pose: float = 0.0            ## 起跑预备：0 = 原地热身小跑，1 = 下蹲蓄力（倒计时最后 0.9 秒）
var finish_time: float = 0.0
var token_count: int = 0
var token_score: float = 0.0
var stumble_count: int = 0
## 冲刺/测试倍率：速度上限乘数（默认 1.0；用于高速 CCD 验收与后续冲刺道具）。
var speed_scale: float = 1.0
## 当前模拟时刻（由主循环每 tick 写入，用于记录 finish_time）。
var race_time: float = 0.0

# ---- 物理与状态
var move_state: int = MoveState.NORMAL
var vx: float = 0.0                    ## 横向击退速度（米/秒）
var vd: float = 0.0                    ## 纵向击退速度（+ 前推 / - 后弹，米/秒）
var _hit_t: float = 0.0
var _uncontrol_t: float = 0.0
var _reset_t: float = 0.0
var _hit_cd: float = 0.0
var _shove_t: float = 0.0
var _shove_dir: int = 0
var _bump_t: float = 0.0
var _bump_dir: int = 0
var _slow_t: float = 0.0

# ---- 独立碰撞体
var col_index: int = -1
var body_col: CollisionWorld.Collider = null
var hurt_col: CollisionWorld.Collider = null
var hit_col: CollisionWorld.Collider = null

# ---- 渲染插值（固定步长模拟 + 帧间插值）
var _prev_x: float = 0.0
var _prev_y: float = 0.0
var _prev_d: float = 0.0

# ---- 动画
var _on_ground: bool = true
var _slide_t: float = 0.0
var _stumble_t: float = 0.0
var _anim_phase: float = 0.0
var _mascot: Node3D = null
var _pivot: Node3D = null
var _arm_l: Node3D = null
var _arm_r: Node3D = null
var _leg_l: Node3D = null
var _leg_r: Node3D = null
var _special: Node3D = null
## 自动绑骨模型（混元/立体娃娃 GLB + rig_glb.py）的骨骼驱动状态；纯几何体吉祥物用 _arm_l/_leg_l 等节点。
var _skel: Skeleton3D = null
var _rig_idx: Array[int] = []
var _rig_cur: Array[Vector3] = []
var _rig_rest: Array[Quaternion] = []
var _has_rig: bool = false
## 挤压拉伸（squash & stretch）：只作用于 _mascot 根节点。
var _sq_y: float = 1.0
var _sq_xz: float = 1.0
var _was_air: bool = false
var _land_t: float = 0.0
## 接地感：贴地接触阴影 + 品牌色柔光斑（跟随角色但不随跳跃离地，腾空时缩小变淡）
var _ground_fx: Node3D = null
var _ground_shadow: StandardMaterial3D = null
var _ground_glow: StandardMaterial3D = null

# ---- 道具 / 大招 / 状态效果 / 皮肤 / 坐骑（全部默认中性，不影响经典模式与物理回归）
var item_key: String = ""              ## 当前持有的道具 id（"" = 空）
var energy: float = 0.0                ## 大招能量 0..100（吃 Token 充能）
var ult_key: String = ""               ## 角色大招 id（Items.ULTS 的键）
var boost_t: float = 0.0               ## 通用加速剩余时间
var boost_mul: float = 1.0             ## 通用加速倍率
var invuln_t: float = 0.0              ## 闪避免疫（Claude 大招 Debug 闪避）
var phase_t: float = 0.0               ## 穿障（Kimi 月影潜行 / DeepSeek 鲸跃 / 道具）
var armor_t: float = 0.0               ## 霸体冲刺（GLM 超频推进）
var magnet_t: float = 0.0              ## 注意力磁铁剩余时间
var debuff_slow_t: float = 0.0         ## 被限流减速剩余时间
var debuff_slow_mul: float = 0.55
var glitch_t: float = 0.0              ## 被幻觉干扰剩余时间
var mount_t: float = 0.0               ## 坐骑变剩余时间
var mount_kind: String = ""
var glide_t: float = 0.0               ## 滑翔剩余时间（下落限速）
var air_jumps: int = 0                 ## 空中剩余跳跃次数（双子星弹）
var super_jump_armed: bool = false     ## 下一次起跳强化（灵感弹跳 / 双子星弹）
var slip_t: float = 0.0                ## 尾流跟车（每 tick 由主循环重设）
var shield_charges: int = 0            ## 护盾 / 分身抵挡次数
var shield_kind: String = ""           ## "shield" / "branch"
var skin_idx: int = 0                  ## 配色皮肤 0 经典 / 1 霓虹 / 2 暮色
var _last_jump_d: float = -999.0       ## 最近一次起跳里程（完美跳跃判定）
var _last_slide_d: float = -999.0      ## 最近一次滑铲里程（完美滑铲判定）
var _mount_visual: Node3D = null
var _mount_spin: Array = []
var _mount_lift: float = 0.0
var _guard_bubble: MeshInstance3D = null
var _guard_mat: StandardMaterial3D = null
var _mount_ready: bool = true

const RIG_BONES: Array[String] = ["Hips", "Spine", "Head", "UpperArmL", "ForearmL", "UpperArmR", "ForearmR", "UpperLegL", "LowerLegL", "UpperLegR", "LowerLegR"]
const RIG_HIPS: int = 0
const RIG_SPINE: int = 1
const RIG_HEAD: int = 2
const RIG_UARM_L: int = 3
const RIG_FARM_L: int = 4
const RIG_UARM_R: int = 5
const RIG_FARM_R: int = 6
const RIG_ULEG_L: int = 7
const RIG_LLEG_L: int = 8
const RIG_ULEG_R: int = 9
const RIG_LLEG_R: int = 10

# ---- AI 决策状态（由 main._ai_think 写入）
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _ai_speed_noise: float = 1.0
var _ai_wobble_phase: float = 0.0
var _ai_lane_timer: float = 4.0
var _ai_target_speed: float = 0.0
var _ai_decided_uid: int = -1
var _ai_plan_ok: bool = true
var _ai_skill: float = 0.88
var _ai_item_t: float = 1.4

func setup(index: int, player: bool, race_length: float, start_lane: int, start_d: float, seed_value: int, slot: int = 0) -> void:
	roster_index = index
	roster = AiCharacters.get_roster(index)
	is_player = player
	race_len = race_length
	lane = start_lane
	d = start_d
	x = LANE_X[lane]
	col_index = slot
	name = "Runner_" + String(roster["id"])
	_rng.seed = seed_value
	_ai_speed_noise = _rng.randf_range(0.962, 1.018)
	_ai_wobble_phase = _rng.randf_range(0.0, TAU)
	_ai_lane_timer = _rng.randf_range(2.5, 6.0)
	_ai_skill = _rng.randf_range(0.84, 0.95)
	_mascot = AiCharacters.build(String(roster["id"]))
	_mascot.rotation.y = PI
	add_child(_mascot)
	_pivot = _mascot.get_node_or_null("Pivot") as Node3D
	if _pivot != null:
		_arm_l = _pivot.get_node_or_null("ArmL") as Node3D
		_arm_r = _pivot.get_node_or_null("ArmR") as Node3D
		_leg_l = _pivot.get_node_or_null("LegL") as Node3D
		_leg_r = _pivot.get_node_or_null("LegR") as Node3D
		_special = _pivot.get_node_or_null("Zed") as Node3D
		_setup_rig()
	var ud: Dictionary = Items.ULTS.get(String(roster["id"]), {}) as Dictionary
	ult_key = String(ud.get("kind", ""))
	_create_colliders()
	_build_ground_fx()
	_build_status_fx()
	sync_now()

## 状态特效：半透明护盾/霸体/闪避光罩（加色球壳，常隐藏，按状态点亮）。
func _build_status_fx() -> void:
	_guard_mat = StandardMaterial3D.new()
	_guard_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_guard_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_guard_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_guard_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_guard_mat.albedo_color = Color(0.4, 0.9, 1.0, 0.16)
	_guard_mat.disable_receive_shadows = true
	var sm := SphereMesh.new()
	sm.radius = 0.78
	sm.height = 1.58
	sm.radial_segments = 24
	sm.rings = 12
	_guard_bubble = MeshInstance3D.new()
	_guard_bubble.mesh = sm
	_guard_bubble.material_override = _guard_mat
	_guard_bubble.position = Vector3(0.0, 0.82, 0.0)
	_guard_bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_guard_bubble.visible = false
	add_child(_guard_bubble)

## 换装坐骑（kind == "" 卸下）：模型挂在本节点下、角色整体抬高坐在/站在坐骑上。
func set_mount(kind: String) -> void:
	if _mount_visual != null and is_instance_valid(_mount_visual):
		remove_child(_mount_visual)
		_mount_visual.queue_free()
	_mount_visual = null
	_mount_spin = []
	_mount_lift = 0.0
	mount_kind = kind
	if kind != "":
		_mount_visual = Mounts.build(kind)
		add_child(_mount_visual)
		_mount_lift = float(_mount_visual.get_meta("lift", 0.3))
		_mount_spin = _mount_visual.get_meta("spin", []) as Array
		move_child(_mount_visual, 0)
	if _mascot != null:
		_mascot.position.y = _mount_lift

## 应用配色皮肤（经典 / 霓虹 / 暮色）。
func set_skin(idx: int) -> void:
	skin_idx = clampi(idx, 0, Items.SKIN_TINT.size() - 1)
	if _mascot != null:
		AiCharacters.apply_skin(_mascot, skin_idx)

func _animate_mount(dt: float) -> void:
	if _mount_visual == null or not is_instance_valid(_mount_visual):
		return
	_mount_visual.position.y = 0.02 + 0.035 * sin(race_time * 6.2)
	for n: Variant in _mount_spin:
		var nd: Node3D = n as Node3D
		if nd != null and is_instance_valid(nd):
			nd.rotation.y += dt * (9.0 if mount_kind == "gpu" else 2.6)
	if _guard_bubble != null:
		var show_b: bool = shield_charges > 0 or invuln_t > 0.0 or phase_t > 0.0 or armor_t > 0.0
		_guard_bubble.visible = show_b
		if show_b:
			var gc: Color = Color(0.35, 0.88, 1.0, 0.16)
			if invuln_t > 0.0:
				gc = Color(1.0, 0.62, 0.32, 0.20)
			elif phase_t > 0.0:
				gc = Color(0.68, 0.45, 1.0, 0.20)
			elif armor_t > 0.0:
				gc = Color(0.30, 0.72, 1.0, 0.20)
			elif shield_kind == "branch":
				gc = Color(0.42, 0.95, 0.66, 0.15)
			_guard_mat.albedo_color = gc
			var pulse: float = 1.0 + 0.04 * sin(race_time * 9.0)
			_guard_bubble.scale = Vector3(pulse, pulse, pulse)

## 脚下：暗色柔边接触阴影（普通混合）+ 角色品牌色加色光斑；两者都放在 runner 本地坐标、
## 由 apply_visual 每帧按渲染高度反向抵消 y，使它们始终贴在地面上。
func _build_ground_fx() -> void:
	_ground_fx = Node3D.new()
	_ground_fx.name = "GroundFx"
	add_child(_ground_fx)
	var c: Color = roster["color"] as Color
	var shadow: MeshInstance3D = Vfx.ground_disc(Color(0.0, 0.0, 0.03, 0.42), 1.05, false)
	shadow.position = Vector3(0.0, 0.012, 0.0)
	_ground_fx.add_child(shadow)
	_ground_shadow = (shadow.mesh as QuadMesh).material as StandardMaterial3D
	var glow: MeshInstance3D = Vfx.ground_disc(Color(c.r, c.g, c.b, 0.17), 1.18, true)
	glow.position = Vector3(0.0, 0.008, 0.0)
	_ground_fx.add_child(glow)
	_ground_glow = (glow.mesh as QuadMesh).material as StandardMaterial3D

## 取 AiCharacters 在 pivot 上留的 Skeleton3D meta，并解析 11 根骨骼的下标。
func _setup_rig() -> void:
	_has_rig = false
	_skel = null
	if _pivot == null or not _pivot.has_meta("skeleton"):
		return
	var sk: Skeleton3D = _pivot.get_meta("skeleton") as Skeleton3D
	if sk == null or sk.get_bone_count() < RIG_BONES.size():
		return
	_skel = sk
	_rig_idx.clear()
	_rig_cur.clear()
	_rig_rest.clear()
	for bone_name: String in RIG_BONES:
		var bi: int = sk.find_bone(bone_name)
		if bi < 0:
			_skel = null
			_rig_idx.clear()
			_rig_cur.clear()
			_rig_rest.clear()
			return
		_rig_idx.append(bi)
		_rig_cur.append(Vector3.ZERO)
		# 旧 rig（rest 旋转=单位）恒返回单位四元数，保持原语义；Blender 导出的新骨架 rest 含骨轴朝向，
		# 驱动时用 Q * rest 把旋转重新解释到模型空间（见 _animate_rig）。
		_rig_rest.append(sk.get_bone_rest(bi).basis.get_rotation_quaternion())
	_has_rig = true

# ---------------------------------------------------------------- 碰撞体

func _create_colliders() -> void:
	body_col = CollisionWorld.Collider.new()
	body_col.id = "runner:%d" % col_index
	body_col.kind = "runner"
	body_col.layer = CollisionWorld.L_PLAYER if is_player else CollisionWorld.L_AI
	body_col.owner = self
	hurt_col = CollisionWorld.Collider.new()
	hurt_col.id = "hurt:%d" % col_index
	hurt_col.kind = "hurtbox"
	hurt_col.layer = CollisionWorld.L_HURTBOX
	hurt_col.owner = self
	hit_col = CollisionWorld.Collider.new()
	hit_col.id = "hit:%d" % col_index
	hit_col.kind = "hitbox"
	hit_col.layer = CollisionWorld.L_HITBOX
	hit_col.owner = self
	hit_col.enabled = false

## 当前姿态对应的碰撞高度（与动画状态同步）。
func pose_height() -> float:
	if _slide_t > 0.0:
		return SLIDE_H
	if not _on_ground:
		return AIR_H
	if move_state == MoveState.HIT or _stumble_t > 0.0:
		return HIT_H
	return STAND_H * clampf(_sq_y, 0.96, 1.04)

## 每 tick（及每个碰撞子步）调用：把 body/hurtbox/hitbox 同步到当前姿态与动画进度。
func refresh_colliders() -> void:
	if body_col == null:
		return
	var h: float = pose_height()
	body_col.set_bottom_box(x, y, d, BODY_HW, h, BODY_HD)
	# 受击框：随姿态变形（滑铲变矮、腾空上移、受击略胀大）
	var hit_grow: float = 0.05 if (move_state == MoveState.HIT or _stumble_t > 0.0) else 0.0
	var half_h: float = h * 0.55 + 0.02 + hit_grow
	hurt_col.set_box(x, y + h * 0.55, d, HURT_HW + hit_grow, half_h, HURT_HD + 0.03 + hit_grow * 0.5)
	hurt_col.enabled = body_col.enabled
	# 攻击框：肩撞攻击窗口内随动画进度（swing）从肩侧向前探出并扫动
	if body_col.enabled and _shove_t > 0.0 and racing and not finished and move_state != MoveState.HIT:
		var prog: float = clampf(1.0 - _shove_t / SHOVE_TIME, 0.0, 1.0)
		var swing: float = sin(PI * prog)
		var dirf: float = float(_shove_dir)
		hit_col.set_box(x + dirf * (0.24 + 0.20 * swing), y + 0.62, d + 0.30 + 0.18 * swing,
			0.24 + 0.05 * swing, 0.24 + 0.04 * swing, 0.40)
		hit_col.enabled = true
	else:
		hit_col.enabled = false

func _deactivate_colliders() -> void:
	if body_col != null:
		body_col.enabled = false
	if hurt_col != null:
		hurt_col.enabled = false
	if hit_col != null:
		hit_col.enabled = false

# ---------------------------------------------------------------- 状态查询

func is_invulnerable() -> bool:
	return move_state == MoveState.HIT or _hit_cd > 0.0 or finished or not racing

func is_sliding() -> bool:
	return _slide_t > 0.0

func is_airborne() -> bool:
	return not _on_ground

func is_stumbling() -> bool:
	return move_state == MoveState.HIT or _stumble_t > 0.0

func is_out_of_control() -> bool:
	return move_state == MoveState.OUT_OF_CONTROL

func is_resetting() -> bool:
	return move_state == MoveState.RESET

func is_shoving() -> bool:
	return _shove_t > 0.0

func can_jump() -> bool:
	return racing and not finished and _on_ground and move_state == MoveState.NORMAL

func can_slide() -> bool:
	return racing and not finished and _on_ground and move_state == MoveState.NORMAL

func can_air_jump() -> bool:
	return racing and not finished and (not _on_ground) and air_jumps > 0 and move_state == MoveState.NORMAL

func state_name() -> String:
	match move_state:
		MoveState.HIT: return "HIT"
		MoveState.OUT_OF_CONTROL: return "OUT_OF_CONTROL"
		MoveState.RESET: return "RESET"
		MoveState.FINISHED: return "FINISHED"
	return "NORMAL"

func _set_state(st: int) -> void:
	if move_state == st:
		return
	move_state = st
	state_changed.emit(self, st)

# ---------------------------------------------------------------- 操作（玩家与 AI 共用）

func move_lane(dir: int) -> void:
	if not racing or finished or dir == 0:
		return
	if move_state == MoveState.HIT or move_state == MoveState.OUT_OF_CONTROL:
		return
	lane = clampi(lane + dir, 0, 2)

func jump() -> void:
	if can_jump():
		var v: float = JUMP_V * float(roster["jump"])
		if super_jump_armed:
			super_jump_armed = false
			v *= 1.44
		vy = v
		_on_ground = false
		_slide_t = 0.0
		_last_jump_d = d
		jumped.emit(self)
	elif can_air_jump():
		air_jumps -= 1
		vy = JUMP_V * float(roster["jump"]) * 0.94
		_last_jump_d = d
		jumped.emit(self)

func slide() -> void:
	if not can_slide():
		return
	_slide_t = SLIDE_TIME
	_last_slide_d = d
	slid.emit(self)

## 受击：进入 HIT 硬直（踉跄动画 + 降速），可附带击退速度（push_x 横向 / push_d 纵向）。
func apply_hit(_reason: String = "hit", push_x: float = 0.0, push_d: float = 0.0, hard: bool = false) -> bool:
	if finished or not racing:
		return false
	if invuln_t > 0.0:
		return false
	if move_state == MoveState.HIT or move_state == MoveState.OUT_OF_CONTROL or _hit_cd > 0.0:
		return false
	_slide_t = 0.0
	_shove_t = 0.0
	_hit_t = 0.9 * float(roster["steady"]) * (1.12 if hard else 1.0)
	_stumble_t = _hit_t
	_hit_cd = _hit_t + HIT_IMMUNITY
	vx += push_x
	vd += push_d
	move_speed *= 0.45
	stumble_count += 1
	_set_state(MoveState.HIT)
	stumbled.emit(self)
	return true

## 兼容旧接口：撞障碍受击。
func apply_stumble() -> void:
	apply_hit("stumble", 0.0, -1.2)

## 失控：重击/撞护栏后短暂失去转向控制，靠击退速度漂移并大幅摇晃，随后进入 RESET。
func enter_out_of_control(push_x: float = 0.0, push_d: float = 0.0) -> bool:
	if finished or not racing:
		return false
	if move_state == MoveState.OUT_OF_CONTROL:
		return false
	# 注意：允许从 HIT 升级为 OUT_OF_CONTROL（受击踉跄时被撞上护栏 → 失控）
	_slide_t = 0.0
	_shove_t = 0.0
	_stumble_t = 0.0
	_hit_t = 0.0
	_uncontrol_t = OUT_OF_CONTROL_TIME
	_reset_t = 0.0
	_hit_cd = maxf(_hit_cd, OUT_OF_CONTROL_TIME + 0.25)
	vx += push_x
	vd += push_d
	move_speed *= 0.6
	_set_state(MoveState.OUT_OF_CONTROL)
	return true

## 被撞/撞人后的肩撞姿态与短时减速（数值由碰撞派发器决定）。
func apply_bump(dir: int, slow_time: float = 0.6) -> void:
	if dir == 0:
		return
	_bump_t = BUMP_TIME
	_bump_dir = 1 if dir > 0 else -1
	_slow_t = maxf(_slow_t, slow_time)
	bumped.emit(self)

## 发起肩撞攻击：激活 hitbox 一段窗口，姿态同肩撞；方向 dir 为攻向（+1 → +x）。
func start_shove(dir: int) -> void:
	if finished or not racing:
		return
	_shove_dir = 1 if dir >= 0 else -1
	_shove_t = SHOVE_TIME
	_bump_t = maxf(_bump_t, BUMP_TIME)
	_bump_dir = _shove_dir

func collect_token(count: int) -> void:
	token_count += count
	token_score += float(count) * float(roster["token"])
	energy = minf(100.0, energy + 5.0 * float(count))
	token_collected.emit(self)

## 立刻消耗一次护盾/分身抵挡（返回 true 表示挡下）。
func consume_guard() -> bool:
	if shield_charges > 0:
		shield_charges -= 1
		if shield_charges <= 0:
			shield_kind = ""
		return true
	return false

## 当前是否处于「穿过障碍/不受障碍影响」状态。
func ignores_obstacles() -> bool:
	return phase_t > 0.0

## 当前是否处于「撞碎障碍」状态（坐骑 / 霸体冲刺）。
func smashes_obstacles() -> bool:
	return mount_t > 0.0 or armor_t > 0.0

# ---------------------------------------------------------------- 逐 tick 计时与状态机

## 每个固定模拟 tick 调用一次（不是每个碰撞子步）：推进受击/失控/复位计时与状态切换。
func tick_timers(dt: float) -> void:
	if boost_t > 0.0:
		boost_t = maxf(boost_t - dt, 0.0)
		if boost_t <= 0.0:
			boost_mul = 1.0
	if invuln_t > 0.0:
		invuln_t = maxf(invuln_t - dt, 0.0)
	if phase_t > 0.0:
		phase_t = maxf(phase_t - dt, 0.0)
	if armor_t > 0.0:
		armor_t = maxf(armor_t - dt, 0.0)
	if magnet_t > 0.0:
		magnet_t = maxf(magnet_t - dt, 0.0)
	if debuff_slow_t > 0.0:
		debuff_slow_t = maxf(debuff_slow_t - dt, 0.0)
	if glitch_t > 0.0:
		glitch_t = maxf(glitch_t - dt, 0.0)
	if glide_t > 0.0:
		glide_t = maxf(glide_t - dt, 0.0)
	if slip_t > 0.0:
		slip_t = maxf(slip_t - dt, 0.0)
	if mount_t > 0.0:
		mount_t = maxf(mount_t - dt, 0.0)
		if mount_t <= 0.0:
			set_mount("")
	if _hit_cd > 0.0:
		_hit_cd = maxf(_hit_cd - dt, 0.0)
	if _shove_t > 0.0:
		_shove_t = maxf(_shove_t - dt, 0.0)
	if _bump_t > 0.0:
		_bump_t = maxf(_bump_t - dt, 0.0)
		if _bump_t <= 0.0:
			_bump_dir = 0
	if _slow_t > 0.0:
		_slow_t = maxf(_slow_t - dt, 0.0)
	if _slide_t > 0.0:
		_slide_t = maxf(_slide_t - dt, 0.0)
	match move_state:
		MoveState.HIT:
			_hit_t = maxf(_hit_t - dt, 0.0)
			_stumble_t = _hit_t
			if _hit_t <= 0.0:
				_enter_reset()
		MoveState.OUT_OF_CONTROL:
			_uncontrol_t = maxf(_uncontrol_t - dt, 0.0)
			if _uncontrol_t <= 0.0:
				_enter_reset()
		MoveState.RESET:
			_reset_t += dt
			if (absf(x - LANE_X[lane]) < 0.06 and _on_ground and absf(vx) < 0.5) or _reset_t >= RESET_MAX_TIME:
				_reset_t = 0.0
				_set_state(MoveState.NORMAL)
		_:
			_stumble_t = 0.0
	if finished:
		_slide_t = 0.0
		_shove_t = 0.0
		_stumble_t = 0.0

## 进入复位：朝当前车道中心平滑归位（阻尼转向，绝不会瞬移）。
func _enter_reset() -> void:
	_stumble_t = 0.0
	_hit_t = 0.0
	_uncontrol_t = 0.0
	if _on_ground and absf(x - LANE_X[lane]) < 0.06 and absf(vx) < 0.5:
		_reset_t = 0.0
		_set_state(MoveState.NORMAL)
		return
	_reset_t = 0.0
	_set_state(MoveState.RESET)

# ---------------------------------------------------------------- 物理积分（每个碰撞子步调用）

func integrate(dt: float) -> void:
	# 击退速度阻尼衰减（横向 / 纵向）
	vd *= exp(-dt * KNOCK_DAMP)
	vx *= exp(-dt * (KNOCK_DAMP * (0.8 if move_state == MoveState.OUT_OF_CONTROL else 1.25)))
	# 竖直方向：重力（起跳后由地面碰撞事件负责落地）
	if not _on_ground and (racing or finished):
		if glide_t > 0.0 and vy < -2.4:
			vy = -2.4
		vy -= GRAVITY * dt
		y += vy * dt
	if finished:
		move_speed = lerpf(move_speed, 0.0, 1.0 - exp(-dt * 4.5))
		d = clampf(d + (move_speed + vd) * dt, 0.0, race_len)
		x += vx * dt
		if y < 0.0:
			y = 0.0
			vy = 0.0
			_on_ground = true
		return
	if not racing:
		move_speed = 0.0
		return
	# 横向：车道缓动（按状态取转向增益）+ 击退位移
	var steer: float = 0.0
	var state_factor: float = 1.0
	var accel: float = 2.6
	match move_state:
		MoveState.HIT:
			steer = 2.0
			state_factor = 0.40
			accel = 9.0
		MoveState.OUT_OF_CONTROL:
			steer = 0.0
			state_factor = 0.55
			accel = 5.0
		MoveState.RESET:
			steer = 10.0
			state_factor = 0.80
			accel = 5.0
		_:
			steer = 14.0 if is_player else 9.0
	if steer > 0.0:
		x = lerpf(x, LANE_X[lane], 1.0 - exp(-dt * steer))
	x += vx * dt
	# 纵向：目标速度缓动（玩家按进度极速；AI 由 _ai_think 写 _ai_target_speed）
	var cap: float = lerpf(BASE_SPEED, TOP_SPEED, clampf(d / race_len, 0.0, 1.0)) * float(roster["speed"]) * speed_scale
	var want: float = cap if is_player else (_ai_target_speed if _ai_target_speed > 0.0 else cap)
	want *= state_factor
	if _slow_t > 0.0:
		want *= 0.80
	if boost_t > 0.0:
		want *= boost_mul
	if debuff_slow_t > 0.0:
		want *= debuff_slow_mul
	if mount_t > 0.0:
		want *= 1.22
	if slip_t > 0.0:
		want *= 1.06
	move_speed = lerpf(move_speed, want, 1.0 - exp(-dt * accel))
	d += (move_speed + vd) * dt
	if d < 0.0:
		d = 0.0
		vd = maxf(vd, 0.0)
	if y < 0.0:
		y = 0.0
		vy = 0.0
		_on_ground = true
	if d >= race_len:
		_cross_finish()

func _cross_finish() -> void:
	d = race_len
	finished = true
	racing = false
	finish_time = race_time
	_slide_t = 0.0
	_shove_t = 0.0
	_stumble_t = 0.0
	_hit_t = 0.0
	_uncontrol_t = 0.0
	_reset_t = 0.0
	_deactivate_colliders()
	_set_state(MoveState.FINISHED)
	crossed_finish.emit(self)

# ---------------------------------------------------------------- 渲染插值

## 每个固定 tick 开始（积分前）记录上一状态，用于帧间插值。
func capture_prev() -> void:
	_prev_x = x
	_prev_y = y
	_prev_d = d

## 重置/初始时让插值状态与当前位置一致。
func sync_now() -> void:
	_prev_x = x
	_prev_y = y
	_prev_d = d
	refresh_colliders()
	position = Vector3(x, y, -d)

## 每渲染帧调用：在上一 tick 与当前 tick 状态之间插值定位，保证任意帧率下运动连续。
func apply_visual(alpha: float) -> void:
	var a: float = clampf(alpha, 0.0, 1.0)
	var ry: float = lerpf(_prev_y, y, a)
	position = Vector3(lerpf(_prev_x, x, a), ry, -lerpf(_prev_d, d, a))
	if _ground_fx != null:
		# 本地 y 抵消角色离地高度：世界 y 恒定贴地（0.03~0.04）
		_ground_fx.position = Vector3(0.0, 0.04 - ry, 0.0)
		var k: float = clampf(1.0 - ry * 0.24, 0.55, 1.0)
		_ground_fx.scale = Vector3(k, 1.0, k)
		if _ground_shadow != null:
			_ground_shadow.albedo_color = Color(0.0, 0.0, 0.03, 0.42 * (0.55 + 0.45 * k))
		if _ground_glow != null:
			var cc: Color = roster["color"] as Color
			_ground_glow.albedo_color = Color(cc.r, cc.g, cc.b, 0.17 * (0.5 + 0.5 * k))

func interp_state(alpha: float) -> Vector3:
	var a: float = clampf(alpha, 0.0, 1.0)
	return Vector3(lerpf(_prev_x, x, a), lerpf(_prev_y, y, a), lerpf(_prev_d, d, a))

# ---------------------------------------------------------------- 动画

func _bump_tilt() -> float:
	if _bump_t <= 0.0 or _bump_dir == 0:
		return 0.0
	return float(_bump_dir) * sin(PI * clampf(1.0 - _bump_t / BUMP_TIME, 0.0, 1.0))

func _animate(dt: float) -> void:
	_animate_mount(dt)
	if _pivot == null:
		return
	if _has_rig:
		_animate_rig(dt)
		return
	var limbs: bool = _arm_l != null and _arm_r != null and _leg_l != null and _leg_r != null
	if not racing and not finished:
		# 起跑倒计时：原地小跑热身
		_anim_phase += dt * 11.0
		var sw: float = sin(_anim_phase)
		if limbs:
			_leg_l.rotation.x = sw * 0.7
			_leg_r.rotation.x = -sw * 0.7
			_arm_l.rotation.x = -sw * 0.65
			_arm_r.rotation.x = sw * 0.65
		_pivot.position.y = absf(sw) * 0.06
		_pivot.rotation.x = lerpf(_pivot.rotation.x, 0.14, dt * 8.0)
		_pivot.rotation.z = lerpf(_pivot.rotation.z, sw * 0.05 + 0.30 * _bump_tilt() if not limbs else 0.0, dt * 8.0)
		_pivot.rotation.y = lerpf(_pivot.rotation.y, 0.0, dt * 8.0)
		return
	if finished:
		_anim_phase += dt * 7.0
		var cheer: float = absf(sin(_anim_phase))
		if limbs:
			_arm_l.rotation.x = lerpf(_arm_l.rotation.x, -2.75, dt * 8.0)
			_arm_r.rotation.x = lerpf(_arm_r.rotation.x, -2.75, dt * 8.0)
			_arm_l.rotation.z = 0.35
			_arm_r.rotation.z = -0.35
			_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 0.0, dt * 8.0)
			_leg_r.rotation.x = lerpf(_leg_r.rotation.x, 0.0, dt * 8.0)
		_pivot.position.y = lerpf(_pivot.position.y, cheer * 0.14, dt * 10.0)
		_pivot.rotation.x = lerpf(_pivot.rotation.x, 0.0, dt * 8.0)
		if limbs:
			_pivot.rotation.z = lerpf(_pivot.rotation.z, 0.0, dt * 8.0)
			_pivot.rotation.y = lerpf(_pivot.rotation.y, 0.0, dt * 8.0)
		else:
			_pivot.rotation.z = lerpf(_pivot.rotation.z, sin(_anim_phase * 0.8) * 0.28, dt * 10.0)
			_pivot.rotation.y = lerpf(_pivot.rotation.y, sin(_anim_phase * 0.6) * 0.55, dt * 10.0)
		_mascot.rotation.y = lerp_angle(_mascot.rotation.y, 0.0, dt * 5.0)
		return
	_anim_phase += dt * (4.0 + move_speed * 0.62)
	var s: float = sin(_anim_phase)
	var c: float = cos(_anim_phase)
	if _stumble_t > 0.0 or move_state == MoveState.HIT or move_state == MoveState.OUT_OF_CONTROL:
		_pivot.rotation.x = lerpf(_pivot.rotation.x, -0.45 + s * 0.4, dt * 16.0)
		_pivot.rotation.z = lerpf(_pivot.rotation.z, c * 0.5, dt * 16.0)
		_pivot.position.y = lerpf(_pivot.position.y, 0.03 + absf(s) * 0.06, dt * 14.0)
		if limbs:
			_arm_l.rotation.x = lerpf(_arm_l.rotation.x, -1.3 + s * 0.9, dt * 16.0)
			_arm_r.rotation.x = lerpf(_arm_r.rotation.x, -1.3 - s * 0.9, dt * 16.0)
			_leg_l.rotation.x = lerpf(_leg_l.rotation.x, s * 0.8, dt * 16.0)
			_leg_r.rotation.x = lerpf(_leg_r.rotation.x, -s * 0.8, dt * 16.0)
		else:
			_pivot.rotation.y = lerpf(_pivot.rotation.y, s * 0.35, dt * 16.0)
		return
	if _slide_t > 0.0:
		_pivot.rotation.x = lerpf(_pivot.rotation.x, -1.0, dt * 18.0)
		_pivot.rotation.z = lerpf(_pivot.rotation.z, 0.0, dt * 14.0)
		_pivot.position.y = lerpf(_pivot.position.y, -0.32, dt * 18.0)
		if limbs:
			_arm_l.rotation.x = lerpf(_arm_l.rotation.x, -2.2, dt * 18.0)
			_arm_r.rotation.x = lerpf(_arm_r.rotation.x, -2.2, dt * 18.0)
			_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 1.1, dt * 18.0)
			_leg_r.rotation.x = lerpf(_leg_r.rotation.x, 1.1, dt * 18.0)
		else:
			_pivot.rotation.y = lerpf(_pivot.rotation.y, 0.0, dt * 14.0)
		return
	if not _on_ground:
		_pivot.rotation.x = lerpf(_pivot.rotation.x, 0.16, dt * 14.0)
		_pivot.rotation.z = lerpf(_pivot.rotation.z, 0.0, dt * 12.0)
		_pivot.position.y = lerpf(_pivot.position.y, 0.0, dt * 14.0)
		if limbs:
			_arm_l.rotation.x = lerpf(_arm_l.rotation.x, -2.5, dt * 14.0)
			_arm_r.rotation.x = lerpf(_arm_r.rotation.x, -2.5, dt * 14.0)
			_leg_l.rotation.x = lerpf(_leg_l.rotation.x, -0.9, dt * 14.0)
			_leg_r.rotation.x = lerpf(_leg_r.rotation.x, 0.55, dt * 14.0)
		else:
			_pivot.rotation.x = lerpf(_pivot.rotation.x, -0.12, dt * 12.0)
			_pivot.rotation.y = lerpf(_pivot.rotation.y, c * 0.16, dt * 12.0)
		return
	var swing: float = clampf(move_speed / 18.0, 0.35, 1.0)
	if limbs:
		_leg_l.rotation.x = s * 0.85 * swing
		_leg_r.rotation.x = -s * 0.85 * swing
		_arm_l.rotation.x = -s * 0.80 * swing
		_arm_r.rotation.x = s * 0.80 * swing
		_arm_l.rotation.z = 0.0
		_arm_r.rotation.z = 0.0
	_pivot.position.y = absf(s) * 0.075
	var lean: float = clampf((LANE_X[lane] - x) * 0.20, -0.22, 0.22)
	if limbs:
		_pivot.rotation.x = lerpf(_pivot.rotation.x, 0.20, dt * 8.0)
		_pivot.rotation.z = lerpf(_pivot.rotation.z, -lean, dt * 10.0)
		_pivot.rotation.y = lerpf(_pivot.rotation.y, 0.0, dt * 8.0)
	else:
		_pivot.rotation.x = lerpf(_pivot.rotation.x, 0.24, dt * 8.0)
		_pivot.rotation.z = lerpf(_pivot.rotation.z, -lean * 1.15 + s * 0.085 * swing + 0.32 * _bump_tilt(), dt * 12.0)
		_pivot.rotation.y = lerpf(_pivot.rotation.y, c * 0.10 * swing, dt * 10.0)
	if _special != null:
		_special.rotation.y += dt * 2.4

# ---------------------------------------------------------------- 自动绑骨模型：程序化跑步 / 跳跃 / 滑铲 / 受击 / 失控 / 复位 / 庆祝
# 坐标约定（rig_glb.py 已把模型烘焙为面朝 +Z）：X 轴旋转 = 前后摆（负值 = 向下垂的肢体向前摆，
# 正值 = 向后摆），Z 轴旋转 = 左右外展（左肢负值向外、右肢正值向外），Y 轴旋转 = 拧转。

const RIG_RUN_FREQ_BASE: float = 5.4
const RIG_RUN_FREQ_SPEED: float = 0.78

## 步态目标姿态（局部欧拉）。phase 为步态相位（2π = 左右各迈一步）；swing 0..1 控制幅度。
func _rig_run_targets(t: Array[Vector3], phase: float, swing: float) -> void:
	var s: float = sin(phase)
	# 腿：大腿绕髋前后摆；屈膝抬脚发生在「后摆 → 前摆」的回收阶段（^1.5 让抬起更利落）
	var thigh: float = 0.80 * swing
	var knee: float = 1.20 * swing
	t[RIG_ULEG_L] = Vector3(-thigh * s + 0.04, 0.0, -0.035)
	t[RIG_ULEG_R] = Vector3(thigh * s + 0.04, 0.0, 0.035)
	var kl: float = maxf(0.0, cos(phase - 0.30))
	var kr: float = maxf(0.0, cos(phase + PI - 0.30))
	t[RIG_LLEG_L] = Vector3(knee * kl * sqrt(kl), 0.0, 0.0)
	t[RIG_LLEG_R] = Vector3(knee * kr * sqrt(kr), 0.0, 0.0)
	# 手臂：与同侧腿反相，肘部前屈成小跑姿势，向外张一点让轮廓更活泼
	var arm: float = 0.66 * swing
	t[RIG_UARM_L] = Vector3(0.10 + arm * s, 0.0, -0.20 - 0.06 * swing)
	t[RIG_UARM_R] = Vector3(0.10 - arm * s, 0.0, 0.20 + 0.06 * swing)
	t[RIG_FARM_L] = Vector3(-0.95 + 0.22 * swing * s, 0.0, 0.0)
	t[RIG_FARM_R] = Vector3(-0.95 - 0.22 * swing * s, 0.0, 0.0)
	# 躯干：小幅前倾 + 反向扭腰 + 左右小晃（waddle）；头部反向稳定并带一点歪头
	var s2: float = sin(2.0 * phase + 0.55)
	t[RIG_HIPS] = Vector3(0.03, 0.09 * s, 0.065 * s)
	t[RIG_SPINE] = Vector3(0.17 + 0.03 * s2, -0.16 * s, 0.045 * s)
	t[RIG_HEAD] = Vector3(-0.15 - 0.045 * s2, 0.13 * s, -0.07 * sin(phase + 0.45))

func _animate_rig(dt: float) -> void:
	var t: Array[Vector3] = []
	for i: int in RIG_BONES.size():
		t.append(Vector3.ZERO)
	var rate: float = 15.0
	var sq_y: float = 1.0
	var sq_xz: float = 1.0
	if _was_air and _on_ground:
		_land_t = 0.18
	_was_air = not _on_ground
	_land_t = maxf(_land_t - dt, 0.0)
	var land: float = sin(PI * clampf(_land_t / 0.18, 0.0, 1.0)) * 0.085
	if not racing and not finished:
		# 起跑倒计时：先原地小跑热身，最后 0.9 秒下蹲蓄力（prep_pose 0→1），GO 瞬间冲出
		var prep: float = clampf(prep_pose, 0.0, 1.0)
		_anim_phase += dt * 10.0 * (1.0 - 0.85 * prep)
		var sw: float = sin(_anim_phase)
		_rig_run_targets(t, _anim_phase, 0.62 * (1.0 - 0.80 * prep))
		var b0: float = (0.5 - 0.5 * cos(2.0 * _anim_phase + 0.55)) * (1.0 - 0.8 * prep)
		_pivot.position.y = lerpf(_pivot.position.y, 0.015 + 0.05 * b0 - 0.15 * prep, dt * lerpf(14.0, 22.0, prep))
		_pivot.rotation.x = lerpf(_pivot.rotation.x, 0.07 + 0.40 * prep, dt * lerpf(10.0, 20.0, prep))
		_pivot.rotation.z = lerpf(_pivot.rotation.z, 0.05 * sw * (1.0 - prep) + 0.30 * _bump_tilt(), dt * 12.0)
		_pivot.rotation.y = lerpf(_pivot.rotation.y, 0.0, dt * 12.0)
		if prep > 0.01:
			t[RIG_UARM_L] = t[RIG_UARM_L].lerp(Vector3(0.55, 0.0, -0.35), prep)
			t[RIG_UARM_R] = t[RIG_UARM_R].lerp(Vector3(0.55, 0.0, 0.35), prep)
			t[RIG_FARM_L] = t[RIG_FARM_L].lerp(Vector3(-0.85, 0.0, 0.0), prep)
			t[RIG_FARM_R] = t[RIG_FARM_R].lerp(Vector3(-0.85, 0.0, 0.0), prep)
			t[RIG_ULEG_L] = t[RIG_ULEG_L].lerp(Vector3(-0.62, 0.0, -0.06), prep)
			t[RIG_ULEG_R] = t[RIG_ULEG_R].lerp(Vector3(-0.62, 0.0, 0.06), prep)
			t[RIG_LLEG_L] = t[RIG_LLEG_L].lerp(Vector3(1.05, 0.0, 0.0), prep)
			t[RIG_LLEG_R] = t[RIG_LLEG_R].lerp(Vector3(1.05, 0.0, 0.0), prep)
			t[RIG_SPINE] = t[RIG_SPINE].lerp(Vector3(0.34, 0.0, 0.0), prep)
			t[RIG_HEAD] = t[RIG_HEAD].lerp(Vector3(-0.28, 0.0, 0.0), prep)
		rate = 40.0
		sq_y = 0.985 + 0.030 * b0 - 0.035 * prep
		sq_xz = 1.008 - 0.015 * b0 + 0.030 * prep
	elif finished:
		# 冲线庆祝：蹦跳 + 双臂高举交替挥舞 + 小碎步 + 歪头
		_anim_phase += dt * 7.6
		var w: float = sin(_anim_phase * 1.7)
		var cw: float = cos(_anim_phase * 1.7)
		var b3: float = absf(w)
		t[RIG_UARM_L] = Vector3(-2.50 + 0.10 * w, 0.0, -0.50 + 0.34 * w)
		t[RIG_FARM_L] = Vector3(-0.28, 0.0, 0.0)
		t[RIG_UARM_R] = Vector3(-2.50 - 0.10 * w, 0.0, 0.50 + 0.34 * w)
		t[RIG_FARM_R] = Vector3(-0.28, 0.0, 0.0)
		t[RIG_SPINE] = Vector3(-0.07, 0.08 * w, 0.05 * w)
		t[RIG_HEAD] = Vector3(-0.10 + 0.05 * cw, 0.0, 0.10 * w)
		t[RIG_ULEG_L] = Vector3(-0.26 + 0.26 * w, 0.0, -0.04)
		t[RIG_LLEG_L] = Vector3(0.34 * maxf(0.0, w), 0.0, 0.0)
		t[RIG_ULEG_R] = Vector3(-0.26 - 0.26 * w, 0.0, 0.04)
		t[RIG_LLEG_R] = Vector3(0.34 * maxf(0.0, -w), 0.0, 0.0)
		_pivot.position.y = lerpf(_pivot.position.y, b3 * 0.17, dt * 15.0)
		_pivot.rotation.x = lerpf(_pivot.rotation.x, 0.0, dt * 9.0)
		_pivot.rotation.z = lerpf(_pivot.rotation.z, 0.05 * w, dt * 9.0)
		_pivot.rotation.y = lerpf(_pivot.rotation.y, 0.0, dt * 9.0)
		# 专属胜利姿势：ChatGPT / GLM 原地转圈跳，DeepSeek / Kimi 扭腰摇摆舞
		var cstyle: int = roster_index % 3
		if cstyle == 1:
			_pivot.rotation.y = _anim_phase * 0.56
		elif cstyle == 2:
			_pivot.rotation.z = 0.24 * w
			_pivot.rotation.y = 0.28 * sin(_anim_phase * 0.55)
		rate = 14.0
		sq_y = 0.975 + 0.048 * b3
		sq_xz = 1.020 - 0.022 * b3
		_mascot.rotation.y = lerp_angle(_mascot.rotation.y, 0.0, dt * 5.0)
	elif move_state == MoveState.HIT or _stumble_t > 0.0:
		# 受击硬直：张牙舞爪地踉跄
		_anim_phase += dt * (9.0 + move_speed * 0.35)
		var s: float = sin(_anim_phase)
		var c: float = cos(_anim_phase)
		_pivot.rotation.x = lerpf(_pivot.rotation.x, -0.42 + s * 0.38, dt * 16.0)
		_pivot.rotation.z = lerpf(_pivot.rotation.z, c * 0.48, dt * 16.0)
		_pivot.rotation.y = lerpf(_pivot.rotation.y, s * 0.30, dt * 16.0)
		_pivot.position.y = lerpf(_pivot.position.y, 0.03 + absf(s) * 0.07, dt * 14.0)
		t[RIG_SPINE] = Vector3(-0.22 + s * 0.22, 0.0, c * 0.12)
		t[RIG_HEAD] = Vector3(0.14, 0.0, -c * 0.10)
		t[RIG_UARM_L] = Vector3(-1.25 + s * 0.85, 0.0, -0.50)
		t[RIG_FARM_L] = Vector3(-0.45, 0.0, 0.0)
		t[RIG_UARM_R] = Vector3(-1.25 - s * 0.85, 0.0, 0.50)
		t[RIG_FARM_R] = Vector3(-0.45, 0.0, 0.0)
		t[RIG_ULEG_L] = Vector3(0.55 * s, 0.0, -0.08)
		t[RIG_LLEG_L] = Vector3(0.45 * maxf(0.0, s), 0.0, 0.0)
		t[RIG_ULEG_R] = Vector3(-0.55 * s, 0.0, 0.08)
		t[RIG_LLEG_R] = Vector3(0.45 * maxf(0.0, -s), 0.0, 0.0)
		rate = 16.0
	elif move_state == MoveState.OUT_OF_CONTROL or _uncontrol_t > 0.0:
		# 失控：大幅左右摇晃、双臂乱挥、踉跄碎步
		_anim_phase += dt * 15.0
		var su: float = sin(_anim_phase)
		var cu: float = cos(_anim_phase * 0.75 + 0.4)
		_pivot.rotation.x = lerpf(_pivot.rotation.x, -0.16 + su * 0.10, dt * 20.0)
		_pivot.rotation.z = lerpf(_pivot.rotation.z, 0.44 * cu, dt * 20.0)
		_pivot.rotation.y = lerpf(_pivot.rotation.y, 0.52 * su, dt * 20.0)
		_pivot.position.y = lerpf(_pivot.position.y, 0.04 + absf(su) * 0.05, dt * 16.0)
		t[RIG_SPINE] = Vector3(-0.16, 0.26 * su, 0.30 * cu)
		t[RIG_HEAD] = Vector3(0.10, -0.18 * su, -0.22 * cu)
		t[RIG_UARM_L] = Vector3(-1.75 + 0.55 * su, 0.0, -0.78)
		t[RIG_FARM_L] = Vector3(-0.30, 0.0, 0.0)
		t[RIG_UARM_R] = Vector3(-1.75 - 0.55 * su, 0.0, 0.78)
		t[RIG_FARM_R] = Vector3(-0.30, 0.0, 0.0)
		t[RIG_ULEG_L] = Vector3(-0.32 + 0.55 * su, 0.0, -0.10)
		t[RIG_LLEG_L] = Vector3(0.48 * maxf(0.0, su), 0.0, 0.0)
		t[RIG_ULEG_R] = Vector3(-0.32 - 0.55 * su, 0.0, 0.10)
		t[RIG_LLEG_R] = Vector3(0.48 * maxf(0.0, -su), 0.0, 0.0)
		rate = 18.0
		sq_y = 0.975 + 0.030 * absf(cu)
		sq_xz = 1.012 - 0.020 * absf(cu)
	elif move_state == MoveState.RESET:
		# 复位：张开双臂找平衡、躯干回正、逐渐收回步态
		_anim_phase += dt * (RIG_RUN_FREQ_BASE + move_speed * RIG_RUN_FREQ_SPEED * 0.65)
		_rig_run_targets(t, _anim_phase, 0.58)
		var rec: float = clampf(1.0 - _reset_t / 0.55, 0.0, 1.0)
		var wob: float = sin(_reset_t * 17.0) * rec
		t[RIG_SPINE] = Vector3(0.05, 0.08 * sin(_anim_phase), 0.16 * wob)
		t[RIG_HEAD] = Vector3(-0.10, 0.0, -0.10 * wob)
		t[RIG_UARM_L] = Vector3(-0.52 - 0.22 * rec, 0.0, -0.72 - 0.16 * rec)
		t[RIG_UARM_R] = Vector3(-0.52 - 0.22 * rec, 0.0, 0.72 + 0.16 * rec)
		t[RIG_FARM_L] = Vector3(-0.55, 0.0, 0.0)
		t[RIG_FARM_R] = Vector3(-0.55, 0.0, 0.0)
		var b4: float = 0.5 - 0.5 * cos(2.0 * _anim_phase + 0.55)
		var kp4: float = 1.0 - exp(-dt * 24.0)
		_pivot.position.y = lerpf(_pivot.position.y, 0.012 + 0.05 * b4, kp4)
		_pivot.rotation.x = lerpf(_pivot.rotation.x, 0.06, kp4)
		_pivot.rotation.z = lerpf(_pivot.rotation.z, 0.14 * wob + 0.03 * sin(_anim_phase), kp4)
		_pivot.rotation.y = lerpf(_pivot.rotation.y, 0.0, kp4)
		rate = 32.0
		sq_y = 0.985 + 0.030 * b4
		sq_xz = 1.008 - 0.015 * b4
	elif _slide_t > 0.0:
		# 滑铲：整体后仰 + 双腿前伸 + 双臂后张
		_pivot.rotation.x = lerpf(_pivot.rotation.x, -1.0, dt * 18.0)
		_pivot.rotation.z = lerpf(_pivot.rotation.z, 0.0, dt * 14.0)
		_pivot.rotation.y = lerpf(_pivot.rotation.y, 0.0, dt * 14.0)
		_pivot.position.y = lerpf(_pivot.position.y, -0.30, dt * 18.0)
		t[RIG_SPINE] = Vector3(0.30, 0.0, 0.0)
		t[RIG_HEAD] = Vector3(-0.28, 0.0, 0.0)
		t[RIG_UARM_L] = Vector3(0.95, 0.0, -0.42)
		t[RIG_FARM_L] = Vector3(-0.35, 0.0, 0.0)
		t[RIG_UARM_R] = Vector3(0.95, 0.0, 0.42)
		t[RIG_FARM_R] = Vector3(-0.35, 0.0, 0.0)
		t[RIG_ULEG_L] = Vector3(-1.08, 0.0, -0.04)
		t[RIG_LLEG_L] = Vector3(0.25, 0.0, 0.0)
		t[RIG_ULEG_R] = Vector3(-0.78, 0.0, 0.04)
		t[RIG_LLEG_R] = Vector3(0.55, 0.0, 0.0)
		rate = 16.0
		sq_y = 0.94
		sq_xz = 1.03
	elif not _on_ground:
		# 腾空：小兔子式收腿（一腿高抬、一腿后勾）+ 双臂张开保持平衡，上升时略微拉长
		_anim_phase += dt * 3.4
		var w2: float = sin(_anim_phase)
		_pivot.rotation.x = lerpf(_pivot.rotation.x, 0.02, dt * 14.0)
		_pivot.rotation.z = lerpf(_pivot.rotation.z, 0.0, dt * 12.0)
		_pivot.rotation.y = lerpf(_pivot.rotation.y, 0.0, dt * 12.0)
		_pivot.position.y = lerpf(_pivot.position.y, 0.0, dt * 14.0)
		t[RIG_SPINE] = Vector3(0.04, 0.0, 0.0)
		t[RIG_HEAD] = Vector3(-0.16, 0.0, 0.04 * w2)
		t[RIG_UARM_L] = Vector3(-2.15 + w2 * 0.10, 0.0, -0.42)
		t[RIG_FARM_L] = Vector3(-0.35, 0.0, 0.0)
		t[RIG_UARM_R] = Vector3(-2.15 - w2 * 0.10, 0.0, 0.42)
		t[RIG_FARM_R] = Vector3(-0.35, 0.0, 0.0)
		t[RIG_ULEG_L] = Vector3(-1.12, 0.0, -0.06)
		t[RIG_LLEG_L] = Vector3(1.20, 0.0, 0.0)
		t[RIG_ULEG_R] = Vector3(-0.50, 0.0, 0.06)
		t[RIG_LLEG_R] = Vector3(0.95, 0.0, 0.0)
		rate = 20.0
		var stretch: float = clampf(vy / JUMP_V, -1.0, 1.0)
		sq_y = 1.0 + 0.048 * stretch
		sq_xz = 1.0 - 0.026 * stretch
	else:
		# 奔跑主循环：流畅跟随正弦 + 双拍弹跳 + 左右小晃 + 挤压拉伸
		_anim_phase += dt * (RIG_RUN_FREQ_BASE + move_speed * RIG_RUN_FREQ_SPEED)
		var swing: float = clampf(move_speed / 16.0, 0.48, 1.0)
		_rig_run_targets(t, _anim_phase, swing)
		var bounce: float = 0.5 - 0.5 * cos(2.0 * _anim_phase + 0.55)
		var lean: float = clampf((LANE_X[lane] - x) * 0.20, -0.22, 0.22)
		var kp: float = 1.0 - exp(-dt * 26.0)
		_pivot.position.y = lerpf(_pivot.position.y, 0.012 + 0.082 * bounce, kp)
		_pivot.rotation.x = lerpf(_pivot.rotation.x, 0.07, kp)
		_pivot.rotation.z = lerpf(_pivot.rotation.z, -lean * 1.10 + 0.060 * sin(_anim_phase + 0.40) * swing + 0.32 * _bump_tilt(), kp)
		_pivot.rotation.y = lerpf(_pivot.rotation.y, 0.05 * sin(_anim_phase) * swing, kp)
		rate = 55.0
		sq_y = 0.972 + 0.052 * bounce
		sq_xz = 1.015 - 0.015 * bounce
	# 肩撞姿态：身体侧倾、双臂外张护住，持续到 _bump_t 结束
	var bk: float = clampf(_bump_t / BUMP_TIME, 0.0, 1.0)
	if bk > 0.0 and _bump_dir != 0:
		var sb: float = sin(PI * (1.0 - bk))
		var sdir: float = float(_bump_dir)
		t[RIG_SPINE] = Vector3(t[RIG_SPINE].x - 0.12 * sb, t[RIG_SPINE].y, t[RIG_SPINE].z + 0.32 * sb * sdir)
		t[RIG_HEAD] = Vector3(t[RIG_HEAD].x, t[RIG_HEAD].y, t[RIG_HEAD].z + 0.12 * sb * sdir)
		t[RIG_UARM_L] = Vector3(t[RIG_UARM_L].x - 0.35 * sb, 0.0, t[RIG_UARM_L].z - 0.55 * sb)
		t[RIG_UARM_R] = Vector3(t[RIG_UARM_R].x - 0.35 * sb, 0.0, t[RIG_UARM_R].z + 0.55 * sb)
	# 落地缓冲挤压
	sq_y -= land
	sq_xz += land * 0.5
	var ks: float = 1.0 - exp(-dt * 26.0)
	_sq_y = lerpf(_sq_y, sq_y, ks)
	_sq_xz = lerpf(_sq_xz, sq_xz, ks)
	_mascot.scale = Vector3(_sq_xz, _sq_y, _sq_xz)
	var k: float = 1.0 - exp(-dt * rate)
	for i: int in RIG_BONES.size():
		_rig_cur[i] = _rig_cur[i].lerp(t[i], k)
		_skel.set_bone_pose_rotation(_rig_idx[i], Quaternion.from_euler(_rig_cur[i]) * _rig_rest[i])
	if _special != null:
		_special.rotation.y += dt * 2.4
