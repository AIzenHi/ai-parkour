extends Node3D
## AI 跑酷大赛主流程：选角展厅 → 倒计时 → 竞速 → 冲线结算。
## 玩家与 5 个 AI 对手同场跑 780m 三车道赛道。
##
## 物理 / 碰撞架构：
##  - 固定模拟步长 SIM_DT = 1/120s：所有比赛逻辑都在固定步里推进；渲染帧只做「帧间插值 + 相机阻尼 + HUD」，
##    所以 30 / 60 / 144 FPS 下比赛行为一致、运动连续不卡顿。
##  - CollisionWorld：显式层矩阵 + 接触事件（OnCollisionEnter / Stay / Exit）统一派发到 _dispatch_collision；
##    每名跑者（玩家与 5 名 AI）都有独立 body / hurtbox / hitbox 碰撞体。
##  - CCD：每个固定 tick 内按最快跑者位移再分子步（单子步位移 ≤ 0.10m），高速/冲刺也不会穿模。
##  - 响应：阻挡（位置推出）、击退（冲量→速度积分）、受击（HIT 硬直）、失控（短暂失去转向）、复位（阻尼归位）、
##    分离（去重叠）、销毁（道具被吃掉 / 冲线后碰撞体退出模拟）。
##  - 相机：纯阻尼跟随 + 平滑 FOV 冲击，全程无随机震动。

enum GameState { SELECT, COUNTDOWN, RACE, FINISH, TITLE }

const RACE_LEN: float = 780.0
const COUNT_STEP: float = 0.8
const COUNT_LEAD: float = 0.62        ## 倒计时先亮 READY?，0.62s 后开始 3-2-1
const SETTINGS_PATH: String = "user://parkour_settings.cfg"
const KEY_ACTION_ORDER: Array[Array] = [["left", "变道左"], ["right", "变道右"], ["jump", "跳跃"], ["slide", "滑铲"], ["item", "道具"], ["ult", "大招"]]
const SELECT_CAM_POS: Vector3 = Vector3(0.0, 2.35, 8.9)
const SELECT_CAM_LOOK: Vector3 = Vector3(0.0, 0.55, 0.0)
const SHOWROOM_SPACING: float = 2.05

# ---- 固定步长模拟
const SIM_DT: float = 1.0 / 120.0
const MAX_SIM_STEPS_PER_FRAME: int = 12
const REAL_DT_CLAMP: float = 0.10

# ---- 碰撞响应参数
const BUMP_CD: float = 1.15             ## 同一对跑者两次肩撞冲量/击退的最小间隔（秒）
const BUMP_SLOW_TRAIL: float = 0.65     ## 后车（撞人者）被阻挡的减速时间
const BUMP_SLOW_LEAD: float = 0.28      ## 前车（被顶者）的轻微减速时间
const KNOCK_LATERAL_LEAD: float = 3.0   ## 被追尾的前车横向击退初速基数
const KNOCK_LAT_SIDE: float = 2.3       ## 并排侧撞的横向击退初速基数
const MAX_CCD_SUBSTEPS: int = 64

var state: GameState = GameState.SELECT
var selected_index: int = 0

var camera: Camera3D
var _ui: GameUI
var _sfx: Sfx

# 选角展厅
var _showroom: Node3D
var _showroom_chars: Array[Node3D] = []
var _showroom_ring_mats: Array[StandardMaterial3D] = []
var _select_t: float = 0.0

# 比赛
var _race_root: Node3D = null
var _world: Node3D = null
var _track: RaceTrack = null
var _player: Runner = null
var _rivals: Array[Runner] = []
var _all_runners: Array[Runner] = []
var _race_time: float = 0.0
var _countdown_t: float = 0.0
var _countdown_shown: int = -1
var _finish_clock: float = 0.0
var _result_shown: bool = false
var _player_place: int = 0
var _standings: Array[Dictionary] = []
var _cam_look: Vector3 = SELECT_CAM_LOOK
var _seed_counter: int = 0
var _env: Environment = null
## 当前赛道分段（0..2）；跨段时切雾色/环境色并弹段名横幅
var _section: int = 0
## 展台品牌色光斑材质（随选中态调亮）
var _showroom_pad_glows: Array[StandardMaterial3D] = []
## 个人最佳记录（user://parkour_records.cfg，按角色 id 分节）
var _records: Dictionary = {}
var _record_prev: Dictionary = {}
var _record_text: String = ""
var _record_new: bool = false
const RECORDS_PATH: String = "user://parkour_records.cfg"

# 碰撞 / 物理 / 特效状态
var _col: CollisionWorld = null
var _debug_viz: ColliderDebug = null
var _debug_colliders: bool = false
var _vfx: Vfx = null
var _sim_accum: float = 0.0
var _fov_kick: float = 0.0
var _pair_cd: Dictionary = {}
var _col_stats: Dictionary = {}
var _bump_total: int = 0
var _overtakes: int = 0
var _was_ahead: Dictionary = {}
var _prev_lane: int = 1
var _slide_fx_t: float = 0.0
var _finish_fx_n: int = 0
## 结算面板弹出那一刻的对手进度快照（用于帧率一致性验收；与渲染帧切分无关）
var _result_rival_d: Array[float] = []

# 开发模式（自动试玩 + 截图）
var _dev_shots: bool = false
var _autopilot: bool = false
var _dev_forced_char: bool = false
var _shot_dir: String = ""
var _wall_time: float = 0.0

# ---- 外层框架：音频 / 设置 / 标题 / 暂停 / 覆盖层 / 模式 / 难度 / 成就 / 幽灵
var _audio: AudioMgr = null
var _sun: DirectionalLight3D = null
var _set_v: Dictionary = {"master": 0.85, "music": 0.65, "sfx": 0.90, "voice": 0.90, "quality": 1, "fullscreen": false, "difficulty": 1, "subtitles": true}
var _keys: Dictionary = {"left": KEY_A, "right": KEY_D, "jump": KEY_SPACE, "slide": KEY_S, "item": KEY_E, "ult": KEY_Q}
var _overlay: String = ""            ## "" / "settings" / "codex"
var _paused: bool = false
var _title_cursor: int = 0
var _pause_cursor: int = 0
var _settings_row: int = 0
var _rebind_action: String = ""
var _codex_tab: int = 0
var _codex_sel: int = 0
var _mode: String = "classic"
var _difficulty: int = 1
var _mech_on: bool = false
var _unlocked_ach: Dictionary = {}

# ---- 多模式 / 冲线仪式 / 道具 / 技术分 / 幽灵 / 展示
var _props: WorldProps = null
var _ghost: GhostRunner = null
var _ghost_frames: PackedFloat32Array = PackedFloat32Array()
var _ghost_acc: float = 0.0
var _ghost_recording: bool = false
var _rng_item: RandomNumberGenerator = RandomNumberGenerator.new()
var _style_score: int = 0
var _combo: int = 0
var _combo_t: float = 0.0
var _max_combo: int = 0
var _perfect_jumps: int = 0
var _perfect_slides: int = 0
var _perfect_count: int = 0
var _items_used: int = 0
var _ults_used: int = 0
var _draft_score_t: float = 0.0
var _max_speed: float = 0.0
var _section_times: Array[float] = [0.0, 0.0, 0.0]
var _section_marks: int = 0
var _rival_cd: float = 0.0
var _rival_hit: bool = false
var _clean_finish: bool = true
var _cup_round: int = 0
var _cup_points: Dictionary = {}
var _cup_champion_id: String = ""
var _podium_root: Node3D = null
var _podium_nodes: Array[Dictionary] = []
var _podium_shown: bool = false
var _podium_t: float = 0.0
var _podium_font_cache: Font = null
var _share_busy: bool = false
var _race_seed_value: int = 0
var _result_extra: Dictionary = {}
var _magnet_acc: float = 0.0
var _perf_mode: bool = false

# ---- 人格语音 + 选角登场秀（A 阶段：DeepSeek 样板先行）
var _persona: PersonaVoice = null
var _select_show: SelectShow = SelectShow.new()
var _select_show_idx: int = -1
var _select_idle_t: float = 0.0
var _select_show_applied: Dictionary = {}   # 每只展厅吉祥物上一帧叠加的登场秀偏移（y/rx），用于把偏移从平滑基准里剥离
var _final_said: bool = false

## 开发用：分项开关测 FPS，定位性能热点（-- --perf）。
func _perf_line(tag: String) -> void:
	print("PERF %s fps=%d d=%.0f nodes=%d orphans=%d draws=%d prims=%d vmem=%.0fMB" % [tag, int(Engine.get_frames_per_second()), _player.d if _player != null else 0.0, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)), float(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)) / 1048576.0])

func _perf_test() -> void:
	_mode = "classic"
	_prepare_race(selected_index, true)
	_autopilot = true
	var t: float = 0.0
	var next_p: float = 2.0
	var guard: int = 0
	while guard < 9000 and not _result_shown:
		await get_tree().process_frame
		t += get_process_delta_time()
		guard += 1
		if t >= next_p and _player != null:
			next_p += 2.5
			print("PERF t=%.1f fps=%d d=%.0f sec=%d ssr=%s draws=%d objs=%d state=%d" % [t, int(Engine.get_frames_per_second()), _player.d, _section, str(_env.ssr_enabled), int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)), state])
	await _wait_seconds(1.5)
	print("PERF end fps=%d state=%d place=%d" % [int(Engine.get_frames_per_second()), state, _player_place])
	get_tree().quit()

func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for a: String in args:
		if a == "--shots":
			_dev_shots = true
			_autopilot = true
		elif a == "--autopilot":
			_autopilot = true
		elif a == "--debug-colliders":
			_debug_colliders = true
		elif a == "--perf":
			_autopilot = true
			_perf_mode = true
		elif a.begins_with("--char="):
			selected_index = clampi(int(a.substr(7)), 0, AiCharacters.ROSTER.size() - 1)
			_dev_forced_char = true
	_shot_dir = ProjectSettings.globalize_path("res://shots")
	DirAccess.make_dir_recursive_absolute(_shot_dir)
	_load_records()
	_load_settings()
	_build_environment()
	_build_camera()
	_build_showroom()
	_audio = AudioMgr.new()
	_audio.name = "Audio"
	add_child(_audio)
	_sfx = Sfx.new()
	_sfx.name = "Sfx"
	add_child(_sfx)
	_apply_settings()
	_ui = GameUI.new()
	_ui.name = "UI"
	add_child(_ui)
	_ui.character_chosen.connect(_on_ui_character_chosen)
	_ui.start_requested.connect(_start_from_select)
	_ui.restart_requested.connect(_restart_race)
	_ui.back_to_select_requested.connect(_back_to_select)
	_ui.title_option.connect(_on_title_option)
	_ui.mode_tab.connect(_on_mode_tab)
	_ui.difficulty_pick.connect(_on_difficulty_pick)
	_ui.skin_cycle.connect(_cycle_skin)
	_ui.pause_action.connect(_on_pause_action)
	_ui.setting_adjust.connect(_on_setting_adjust)
	_ui.setting_row.connect(_on_setting_row)
	_ui.codex_click.connect(_on_codex_click)
	_persona = PersonaVoice.new()
	_persona.on_line = _speak_persona_line
	_ui.set_subtitles_enabled(bool(_set_v.get("subtitles", true)))
	_difficulty = clampi(int(_set_v.get("difficulty", 1)), 0, 2)
	_title_cursor = 0
	_enter_title_mode()
	if _dev_shots:
		_dev_script()
	elif _perf_mode:
		_perf_test()

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("#060920")
	sm.sky_horizon_color = Color("#4a2f88")
	sm.sky_curve = 0.09
	sm.sky_energy_multiplier = 1.0
	sm.ground_horizon_color = Color("#2a1d60")
	sm.ground_bottom_color = Color("#04050e")
	sm.ground_curve = 0.05
	sm.sun_angle_max = 2.0
	sm.sun_curve = 0.05
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.46, 0.5, 0.86)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.08
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_strength = 1.0
	env.glow_bloom = 0.1
	env.glow_hdr_threshold = 1.05
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.fog_enabled = true
	env.fog_light_color = Color(0.2, 0.16, 0.44)
	env.fog_light_energy = 1.0
	env.fog_density = 0.0068
	env.fog_sky_affect = 0.5
	env.fog_aerial_perspective = 0.45
	# 屏幕空间反射：让展厅高光地面映出角色与霓虹环的倒影（赛道路面粗糙 0.82，不受影响）
	env.ssr_enabled = true
	env.ssr_max_steps = 48
	env.ssr_fade_in = 0.16
	env.ssr_fade_out = 2.2
	env.ssr_depth_tolerance = 0.32
	_env = env
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.name = "KeyLight"
	sun.rotation_degrees = Vector3(-52.0, -32.0, 0.0)
	sun.light_color = Color(1.0, 0.94, 0.86)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 75.0
	add_child(sun)
	_sun = sun

	var fill := DirectionalLight3D.new()
	fill.name = "FillLight"
	fill.rotation_degrees = Vector3(-22.0, 140.0, 0.0)
	fill.light_color = Color(0.55, 0.52, 1.0)
	fill.light_energy = 0.6
	fill.shadow_enabled = false
	add_child(fill)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "MainCamera"
	camera.fov = 44.0
	camera.near = 0.15
	camera.far = 520.0
	add_child(camera)
	camera.current = true
	camera.position = SELECT_CAM_POS
	camera.look_at(SELECT_CAM_LOOK, Vector3.UP)
	_cam_look = SELECT_CAM_LOOK

# ---------------------------------------------------------------- 选角展厅

func _showroom_x(i: int) -> float:
	return (float(i) - 2.5) * SHOWROOM_SPACING

func _build_showroom() -> void:
	_showroom = Node3D.new()
	_showroom.name = "Showroom"
	add_child(_showroom)
	_showroom_pad_glows.clear()
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color("#0b0f2c")
	floor_mat.roughness = 0.10
	floor_mat.metallic = 0.55
	var floor_mesh := CylinderMesh.new()
	floor_mesh.top_radius = 14.5
	floor_mesh.bottom_radius = 14.5
	floor_mesh.height = 0.6
	floor_mesh.radial_segments = 64
	var floor_mi := MeshInstance3D.new()
	floor_mi.mesh = floor_mesh
	floor_mi.material_override = floor_mat
	floor_mi.position = Vector3(0.0, -0.30, 0.0)
	_showroom.add_child(floor_mi)
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 10.4
	ring_mesh.outer_radius = 10.72
	ring_mesh.rings = 80
	ring_mesh.ring_segments = 8
	var ring_mi := MeshInstance3D.new()
	ring_mi.mesh = ring_mesh
	ring_mi.material_override = AiCharacters.neon(Color("#5b8cff"), 1.2)
	ring_mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	ring_mi.position = Vector3(0.0, 0.05, 0.0)
	_showroom.add_child(ring_mi)
	_build_showroom_backdrop()
	for i: int in AiCharacters.ROSTER.size():
		var r: Dictionary = AiCharacters.ROSTER[i]
		var c: Color = r["color"] as Color
		var px: float = _showroom_x(i)
		var pad_mesh := CylinderMesh.new()
		pad_mesh.top_radius = 1.12
		pad_mesh.bottom_radius = 1.22
		pad_mesh.height = 0.16
		pad_mesh.radial_segments = 40
		var pad_mat := StandardMaterial3D.new()
		pad_mat.albedo_color = Color("#141a44")
		pad_mat.roughness = 0.16
		pad_mat.metallic = 0.55
		var pad := MeshInstance3D.new()
		pad.mesh = pad_mesh
		pad.material_override = pad_mat
		pad.position = Vector3(px, 0.08, 0.0)
		_showroom.add_child(pad)
		# 展台接地：柔边接触阴影 + 品牌色柔光斑（选中时更亮）
		var pad_shadow: MeshInstance3D = Vfx.ground_disc(Color(0.0, 0.0, 0.02, 0.55), 1.52, false)
		pad_shadow.position = Vector3(px, 0.166, 0.0)
		_showroom.add_child(pad_shadow)
		var pad_glow: MeshInstance3D = Vfx.ground_disc(Color(c.r, c.g, c.b, 0.26), 3.2, true)
		pad_glow.position = Vector3(px, 0.171, 0.0)
		_showroom.add_child(pad_glow)
		_showroom_pad_glows.append((pad_glow.mesh as QuadMesh).material as StandardMaterial3D)
		var pring_mesh := TorusMesh.new()
		pring_mesh.inner_radius = 1.12
		pring_mesh.outer_radius = 1.26
		pring_mesh.rings = 48
		pring_mesh.ring_segments = 8
		var pring_mat := AiCharacters.neon(c, 1.0)
		var pring := MeshInstance3D.new()
		pring.mesh = pring_mesh
		pring.material_override = pring_mat
		pring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		pring.position = Vector3(px, 0.17, 0.0)
		_showroom.add_child(pring)
		_showroom_ring_mats.append(pring_mat)
		var bar_mesh := BoxMesh.new()
		bar_mesh.size = Vector3(0.10, 4.8, 0.10)
		var bar := MeshInstance3D.new()
		bar.mesh = bar_mesh
		bar.material_override = AiCharacters.neon(c, 1.4)
		bar.position = Vector3(px, 2.5, -2.7)
		_showroom.add_child(bar)
		var mascot: Node3D = AiCharacters.build(String(r["id"]))
		mascot.position = Vector3(px, 0.16, 0.0)
		_showroom.add_child(mascot)
		_showroom_chars.append(mascot)
		AiCharacters.apply_skin(mascot, _skin_of(String(r["id"])))

func _update_select(dt: float) -> void:
	_select_t += dt
	# 镜头先平滑靠近轨道机位（从结算/竞速镜头回来时不硬切），角色朝向再对镜头
	var orbit_pos: Vector3 = Vector3(sin(_select_t * 0.35) * 0.22, 2.35 + sin(_select_t * 0.5) * 0.05, 8.9 + cos(_select_t * 0.3) * 0.12)
	camera.position = camera.position.lerp(orbit_pos, 1.0 - exp(-dt * 5.5))
	_cam_look = _cam_look.lerp(SELECT_CAM_LOOK, 1.0 - exp(-dt * 6.0))
	camera.look_at(_cam_look, Vector3.UP)
	camera.fov = lerpf(camera.fov, 44.0, 1.0 - exp(-dt * 3.5))
	var cam_pos: Vector3 = camera.position
	# 选角登场秀（A 样板：DeepSeek）：当前选中角色的骨骼表演叠加量
	var show_y: float = 0.0
	var show_rx: float = 0.0
	var show_ry: float = 0.0
	var show_rz: float = 0.0
	var show_sy: float = 1.0
	var show_bump: float = 0.0
	if state == GameState.SELECT and _select_show_idx == selected_index and _select_show != null:
		var sh: Dictionary = _select_show.update(dt)
		if bool(sh.get("active", false)):
			show_y = float(sh["y"])
			show_rx = float(sh["rx"])
			show_ry = float(sh.get("ry", 0.0))
			show_rz = float(sh["rz"])
			show_sy = float(sh["sy"])
			show_bump = float(sh["bump"])
	for i: int in _showroom_chars.size():
		var m: Node3D = _showroom_chars[i]
		if m == null or not is_instance_valid(m):
			continue
		var sel: bool = i == selected_index
		var phase: float = 0.0 if sel else float(i) * 1.1
		# 每个角色都转向镜头（正面朝向我）；基础动作 = 小幅摇摆/点头；登场秀偏移直接叠加（不经平滑，动作更跟手）
		var look_yaw: float = atan2(cam_pos.x - m.position.x, cam_pos.z - 0.0)
		var sway: float = sin(_select_t * (1.35 if sel else 0.70) + phase) * (0.105 if sel else 0.065)
		var nod: float = sin(_select_t * (2.4 if sel else 1.3) + phase)
		var prev_show: Dictionary = _select_show_applied.get(i, {"y": 0.0, "rx": 0.0, "ry": 0.0}) as Dictionary
		var prev_y: float = float(prev_show.get("y", 0.0))
		var prev_rx: float = float(prev_show.get("rx", 0.0))
		var prev_ry: float = float(prev_show.get("ry", 0.0))
		# 转向镜头 + 轻摆；登场秀的转圈（ry）作为叠加量直接加，并从平滑基准里剥离上一帧偏移
		var base_yaw: float = m.rotation.y - prev_ry
		m.rotation.y = lerp_angle(base_yaw, look_yaw + sway, 1.0 - exp(-dt * 7.0)) + (show_ry if sel else 0.0)
		var base_rx: float = m.rotation.x - prev_rx
		var rx_base: float = nod * 0.022 * (1.0 if sel else 0.5)
		m.rotation.x = lerp_angle(base_rx, rx_base, 1.0 - exp(-dt * 6.0)) + (show_rx if sel else 0.0)
		m.rotation.z = lerp_angle(m.rotation.z, 0.0, 1.0 - exp(-dt * 12.0)) + (show_rz if sel else 0.0)
		var target_scale: float = 1.13 if sel else 0.94
		var s: float = lerpf(m.scale.x, target_scale, 1.0 - exp(-dt * 8.0))
		var sy: float = show_sy if sel else 1.0
		m.scale = Vector3(s, s * sy, s)
		var base_ty: float = 0.16
		if sel:
			base_ty = 0.16 + 0.10 + 0.05 * sin(_select_t * 2.2)
		var base_y: float = m.position.y - prev_y
		m.position.y = lerpf(base_y, base_ty, 1.0 - exp(-dt * 8.0)) + (show_y if sel else 0.0)
		_select_show_applied[i] = {"y": show_y if sel else 0.0, "rx": show_rx if sel else 0.0, "ry": show_ry if sel else 0.0}
		var mat: StandardMaterial3D = _showroom_ring_mats[i]
		var ring_t: float = (2.8 + 2.4 * show_bump) if sel else 0.35
		mat.emission_energy_multiplier = lerpf(mat.emission_energy_multiplier, ring_t, 1.0 - exp(-dt * 8.0))
		if i < _showroom_pad_glows.size():
			var gc: Color = AiCharacters.ROSTER[i]["color"] as Color
			var gm: StandardMaterial3D = _showroom_pad_glows[i]
			var ga: float = minf((0.60 + 0.24 * show_bump) if sel else 0.24, 0.92)
			gm.albedo_color = Color(gc.r, gc.g, gc.b, lerpf(gm.albedo_color.a, ga, 1.0 - exp(-dt * 8.0)))
	# 选角待机：每 ~8s 让当前角色说一句（P3 环境级：正忙 / 冷却中 / 无可说事件时静默丢弃）
	if state == GameState.SELECT and _overlay == "" and not _paused and _persona != null:
		_select_idle_t += dt
		if _select_idle_t >= 8.0:
			_select_idle_t = 0.0
			var sid: String = String(AiCharacters.ROSTER[clampi(selected_index, 0, AiCharacters.ROSTER.size() - 1)]["id"])
			if _persona.has_event(sid, "idle"):
				_persona.trigger(sid, "idle", {})

# ---------------------------------------------------------------- 状态切换

func _enter_title_mode() -> void:
	_teardown_race()
	_clear_overlays()
	_paused = false
	if _persona != null:
		_persona.reset()
	if _select_show != null:
		_select_show.reset()
	_select_show_idx = -1
	_select_show_applied.clear()
	if _ui != null:
		_ui.hide_subtitle()
	state = GameState.TITLE
	if _showroom != null:
		_showroom.visible = true
	if _env != null:
		_env.ssr_enabled = _set_v.get("quality", 1) >= 1
	_apply_theme_env(0, true)
	_ui.enter_title()
	_title_cursor = 0
	_ui.set_title_cursor(0)
	_ui.set_title_note(_title_note_text())
	_ui.set_debug_hint(false)
	_audio.play_bgm("menu_loop", 0.6)

func _title_note_text() -> String:
	var wins: int = 0
	var races: int = 0
	for id: String in _records.keys():
		var r: Dictionary = _records[id] as Dictionary
		if r.has("wins") or r.has("races"):
			wins += int(r.get("wins", 0))
			races += int(r.get("races", 0))
	return "累计完赛 %d 场  ·  夺冠 %d 次  ·  成就 %d / %d" % [races, wins, _unlocked_ach.size(), Items.ACHIEVEMENTS.size()]

func _enter_select_mode() -> void:
	_teardown_race()
	_clear_overlays()
	_paused = false
	_cup_round = 0
	_cup_points = {}
	_cup_champion_id = ""
	state = GameState.SELECT
	if _showroom != null:
		_showroom.visible = true
	if _env != null:
		_env.ssr_enabled = _set_v.get("quality", 1) >= 1   # 展厅镜面地面倒影（竞速时仅终点直道按需开启）
	_apply_theme_env(0, true)
	_ui.enter_select()
	_ui.set_selected(selected_index)
	_refresh_select_best()
	_ui.set_debug_hint(false)
	_audio.play_bgm("menu_loop", 0.5)
	if _persona != null:
		_persona.reset()
	if _select_show != null:
		_select_show.reset()
	_select_show_idx = -1
	_select_show_applied.clear()
	_select_show_focus(true)

## 选角登场秀：把表演器对准当前选中的展厅吉祥物，播专属动作并（若有台词库）说一句登场白。
func _select_show_focus(announce: bool) -> void:
	if _showroom == null or _showroom_chars.is_empty() or _select_show == null:
		return
	var idx: int = clampi(selected_index, 0, _showroom_chars.size() - 1)
	var id: String = String(AiCharacters.ROSTER[idx]["id"])
	if _select_show_idx != idx or not _select_show.is_playing():
		_select_show.focus(_showroom_chars[idx], id)
		_select_show_idx = idx
	_select_show.play()
	_select_idle_t = 0.0
	if not announce:
		return
	if _persona != null and _persona.has_event(id, "select"):
		_persona.trigger(id, "select", {"force": true, "interrupt": true})
	else:
		if _audio != null:
			_audio.stop_cue()
		if _ui != null:
			_ui.set_select_quote("")
			_ui.hide_subtitle()

## 重播当前角色的登场动作与语音（按 V / 再点一次选中的卡片 / 换肤后）。
func _select_replay(with_voice: bool = true) -> void:
	if state != GameState.SELECT or _overlay != "" or _showroom_chars.is_empty():
		return
	if _select_show_idx != selected_index:
		_select_show_focus(with_voice)
		return
	_select_show.play()
	_select_idle_t = 0.0
	if with_voice and _persona != null:
		var id: String = String(AiCharacters.ROSTER[selected_index]["id"])
		if _persona.has_event(id, "select"):
			_persona.trigger(id, "select", {"force": true, "interrupt": true})
		else:
			_sfx.play("click")

## 人格语音导演的播放出口：AudioMgr 语音通道 + BGM duck + 底部字幕条（选角时同步到详情面板台词行）。
func _speak_persona_line(entry: Dictionary) -> bool:
	if _audio == null:
		return false
	var prio: int = int(entry["prio"])
	var dur: float = _audio.play_voice_cue(String(entry["file"]), prio, 0.0)
	if dur <= 0.0:
		return false
	if _persona != null:
		_persona.hold(prio, dur + 0.16)
	_audio.duck_music(-6.0, dur + 0.02)
	var col: Color = entry["color"] as Color
	if _ui != null:
		if state == GameState.SELECT:
			_ui.set_select_quote(String(entry["text"]), col)
		elif bool(_set_v.get("subtitles", true)):
			var who: String = String(entry["name"])
			if not bool(entry.get("is_player", true)):
				who += " · 对手"
			_ui.show_subtitle(who, String(entry["text"]), col, dur + 0.55)
	if _dev_shots:
		print("PERSONA %s/%s p%d idx=%d %.2fs  %s" % [String(entry["char"]), String(entry["event"]), prio, int(entry["index"]), dur, String(entry["text"])])
	return true

## 比赛中的事件语音入口：优先人格台词库（含 NPC 距离门控 / 概率）；无台词库时玩家回退旧版单句。
func _say_race(r: Runner, event: String, legacy: String = "", ctx: Dictionary = {}) -> bool:
	if r == null or _persona == null:
		return false
	var cid: String = String(r.roster["id"])
	if not _persona.has_event(cid, event):
		if r == _player and legacy != "" and _audio != null:
			_audio.play_voice(legacy)
		return false
	var c: Dictionary = ctx.duplicate()
	if r == _player:
		c["is_player"] = true
		return _persona.trigger(cid, event, c)
	c["is_player"] = false
	if not c.has("dist"):
		c["dist"] = absf(r.d - (_player.d if _player != null else r.d))
	return _persona.trigger(cid, event, c)

func _apply_selection(index: int) -> void:
	var n: int = AiCharacters.ROSTER.size()
	selected_index = (index % n + n) % n
	_ui.set_selected(selected_index)
	_refresh_select_best()
	_select_show_focus(true)

func _on_ui_character_chosen(index: int) -> void:
	if state == GameState.SELECT and _overlay == "" and _paused == false:
		if index != selected_index:
			_apply_selection(index)
			_sfx.play("click")
		else:
			_select_replay(true)

func _step_selection(dir: int) -> void:
	if state == GameState.SELECT:
		_apply_selection(selected_index + dir)
		_sfx.play("click")

func _start_from_select() -> void:
	if state != GameState.SELECT or _overlay != "":
		return
	if _mode == "cup":
		_cup_round = 0
		_cup_points = {}
		_cup_champion_id = ""
	_prepare_race(selected_index, true)

func _restart_race() -> void:
	if state == GameState.COUNTDOWN or state == GameState.RACE:
		_paused = false
		_clear_overlays()
		_prepare_race(selected_index, _mech_on)
		return
	if state != GameState.FINISH or not _result_shown:
		return
	if _mode == "cup" and _cup_round < 2:
		_cup_round += 1
		_prepare_race(selected_index, _mech_on)
	elif _mode == "cup":
		_cup_round = 0
		_cup_points = {}
		_cup_champion_id = ""
		_prepare_race(selected_index, _mech_on)
	else:
		_prepare_race(selected_index, _mech_on)

func _back_to_select() -> void:
	if state == GameState.FINISH and not _result_shown:
		return
	if state != GameState.FINISH and state != GameState.RACE and state != GameState.COUNTDOWN:
		return
	_paused = false
	_clear_overlays()
	_teardown_race()
	_enter_select_mode()

func _teardown_race() -> void:
	if _race_root != null and is_instance_valid(_race_root):
		if _race_root.get_parent() == self:
			remove_child(_race_root)
		_race_root.queue_free()
	_race_root = null
	_world = null
	_track = null
	_vfx = null
	_col = null
	_debug_viz = null
	_player = null
	_rivals = []
	_all_runners = []
	_pair_cd.clear()
	_was_ahead.clear()
	_col_stats = {}
	_props = null
	_ghost = null
	_podium_root = null
	_podium_nodes = []
	_podium_shown = false
	_ghost_frames = PackedFloat32Array()
	if _persona != null:
		_persona.cancel_pending()
	if _audio != null:
		_audio.stop_cheer()
	if _ui != null:
		_ui.hide_subtitle()
	if _env != null and state != GameState.SELECT and state != GameState.TITLE:
		_env.ssr_enabled = false

func _new_col_stats() -> Dictionary:
	return {"enter": 0, "stay": 0, "exit": 0, "block": 0, "knockback": 0, "hit": 0,
		"separate": 0, "destroy": 0, "hitbox_hit": 0, "kinds": {}}

func _prepare_race(index: int, mech: bool = false) -> void:
	_teardown_race()
	_paused = false
	_clear_overlays()
	if _persona != null:
		_persona.reset()
	_final_said = false
	_mech_on = mech
	selected_index = clampi(index, 0, AiCharacters.ROSTER.size() - 1)
	_showroom.visible = false
	if _env != null:
		_env.ssr_enabled = false
	_ui.clear_center()
	_ui.enter_race()
	_race_root = Node3D.new()
	_race_root.name = "RaceRoot"
	add_child(_race_root)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("#050817")
	gm.roughness = 0.95
	var pmesh := PlaneMesh.new()
	pmesh.size = Vector2(520.0, 1100.0)
	var gmi := MeshInstance3D.new()
	gmi.mesh = pmesh
	gmi.material_override = gm
	gmi.position = Vector3(0.0, -0.44, -330.0)
	_race_root.add_child(gmi)
	_world = Node3D.new()
	_world.name = "World"
	_race_root.add_child(_world)
	_vfx = Vfx.new()
	_vfx.name = "Vfx"
	_world.add_child(_vfx)
	_seed_counter += 1
	var mode_i: Dictionary = Items.MODE_INFO.get(_mode, Items.MODE_INFO["classic"]) as Dictionary
	var rivals_on: bool = int(mode_i["rivals"]) > 0
	var item_on: bool = bool(mode_i["items"])
	var ghost_on: bool = bool(mode_i["ghost"])
	var seed_value: int = 0
	if _mode == "daily":
		seed_value = _daily_seed()
	elif _mode == "cup":
		seed_value = 7001 + _cup_round * 1777
	elif _autopilot:
		seed_value = 4242 + _seed_counter * 977
	else:
		seed_value = int(Time.get_unix_time_from_system()) % 1000000 + _seed_counter * 131
	_race_seed_value = seed_value
	_rng_item.seed = seed_value * 31 + 7
	_track = RaceTrack.new()
	_track.name = "Track"
	_world.add_child(_track)
	_track.setup(RACE_LEN, seed_value, item_on, mech)
	_props = WorldProps.new()
	_props.name = "WorldProps"
	_world.add_child(_props)
	_props.setup(RACE_LEN)
	# 幽灵（计时赛 / 每日挑战的个人最佳回放）
	_ghost = null
	_ghost_frames = PackedFloat32Array()
	_ghost_acc = 0.0
	_ghost_recording = ghost_on and _mode != "practice"
	var pid: String = String(AiCharacters.get_roster(selected_index)["id"])
	if ghost_on and _mode != "practice":
		var gk: String = _active_record_key()
		var grec: Dictionary = _records.get(gk, {}) as Dictionary
		if grec.has("ghost") and grec.has("ghost_time"):
			var gfr: PackedFloat32Array = grec["ghost"] as PackedFloat32Array
			var gchar: String = String(grec.get("ghost_char", pid))
			if gfr.size() >= 8 and gchar == pid:
				_ghost = GhostRunner.new()
				_ghost.name = "Ghost"
				_world.add_child(_ghost)
				_ghost.setup(pid, gfr)
	_player = Runner.new()
	_world.add_child(_player)
	_player.setup(selected_index, true, RACE_LEN, 1, 0.0, 7, 0)
	_player.crossed_finish.connect(_on_player_crossed)
	_player.stumbled.connect(_on_player_stumbled)
	_player.jumped.connect(_on_player_jumped)
	_player.slid.connect(_on_player_slid)
	_player.token_collected.connect(_on_player_token)
	_player.set_skin(_skin_of(pid))
	_all_runners.append(_player)
	# 发车格：三条车道各站 2 人（同车道前后错开 >1.35m，避免一开跑就互撞）
	var rival_lanes: Array[int] = [0, 2, 1, 0, 2]
	var rival_offsets: Array[float] = [1.8, -1.6, 2.6, -2.9, 3.0]
	var slot: int = 0
	if rivals_on:
		for i: int in AiCharacters.ROSTER.size():
			if i == selected_index:
				continue
			var rv := Runner.new()
			_world.add_child(rv)
			rv.setup(i, false, RACE_LEN, rival_lanes[slot], rival_offsets[slot], 31 + i * 13 + _seed_counter * 3, slot + 1)
			_rivals.append(rv)
			_all_runners.append(rv)
			slot += 1
	_race_time = 0.0
	_countdown_t = 0.0
	_countdown_shown = -1
	_finish_clock = 0.0
	_result_shown = false
	_player_place = 0
	_standings = []
	_sim_accum = 0.0
	_fov_kick = 0.0
	_bump_total = 0
	_overtakes = 0
	_prev_lane = _player.lane
	_slide_fx_t = 0.0
	_finish_fx_n = 0
	_result_rival_d = []
	_result_extra = {}
	_col_stats = _new_col_stats()
	_record_prev = (_records.get(_active_record_key(), {}) as Dictionary).duplicate(true)
	_record_text = ""
	_record_new = false
	_section = 0
	_apply_theme_env(0, true)
	_pair_cd.clear()
	_was_ahead.clear()
	for rv: Runner in _rivals:
		_was_ahead[rv.col_index] = rv.d > _player.d
	# 技术分 / 道具 / 大招 / 表现统计重置
	_style_score = 0
	_combo = 0
	_combo_t = 0.0
	_max_combo = 0
	_perfect_jumps = 0
	_perfect_slides = 0
	_perfect_count = 0
	_items_used = 0
	_ults_used = 0
	_draft_score_t = 0.0
	_max_speed = 0.0
	_section_times = [0.0, 0.0, 0.0]
	_section_marks = 0
	_rival_cd = 0.0
	_rival_hit = false
	_clean_finish = true
	_magnet_acc = 0.0
	# 碰撞世界：全员独立碰撞体 + 护栏/地面 + 流式障碍/道具/道具箱/加速带
	_col = CollisionWorld.new()
	_col.setup(_all_runners, RACE_LEN)
	_debug_viz = ColliderDebug.new()
	_debug_viz.name = "ColliderDebug"
	_world.add_child(_debug_viz)
	_ui.set_debug_hint(_debug_colliders)
	_ui.set_item_hud_visible(item_on)
	_ui.update_item("", "")
	_ui.flash_glitch(0.01)
	_ui.set_hud_hint(_race_hint_text(item_on))
	_track.set_start_lamps(0, false)
	_audio.play_bgm("", 0.2)
	_audio.stop_all_voice()
	state = GameState.COUNTDOWN
	_world.position.z = _player.d
	_update_hud()

# ---------------------------------------------------------------- 主循环：固定步长模拟 + 渲染插值

func _process(delta: float) -> void:
	_wall_time += delta
	var real_dt: float = clampf(delta, 0.0, REAL_DT_CLAMP)
	if state == GameState.SELECT or state == GameState.TITLE:
		if _persona != null:
			_persona.tick(real_dt)
		_update_select(real_dt)
		return
	if _paused or _overlay != "" or _rebind_action != "":
		return
	if _persona != null:
		_persona.tick(real_dt)
	var dil: float = _finish_dilation()
	_sim_accum += real_dt * dil
	var steps: int = 0
	while _sim_accum >= SIM_DT and steps < MAX_SIM_STEPS_PER_FRAME:
		_simulate_step(SIM_DT)
		_sim_accum -= SIM_DT
		steps += 1
	if steps >= MAX_SIM_STEPS_PER_FRAME:
		_sim_accum = 0.0
	var alpha: float = clampf(_sim_accum / SIM_DT, 0.0, 1.0)
	_fov_kick *= exp(-real_dt * 5.5)
	_render_frame(real_dt, alpha)

## 冲线慢动作：FINISH 后前 0.30 秒（模拟时钟）把模拟速度放慢到 0.36×（约 0.83 秒真实时间），
## 之后恢复正常；是否触发只取决于模拟时钟，30/60/144FPS 下比赛状态仍完全一致。
func _finish_dilation() -> float:
	if state == GameState.FINISH and _finish_clock < 0.30:
		return 0.36
	return 1.0

func _simulate_step(dt: float) -> void:
	match state:
		GameState.COUNTDOWN:
			_countdown_t += dt
			var prep: float = clampf((_countdown_t - 1.85) / 0.9, 0.0, 1.0)
			for r: Runner in _all_runners:
				r.race_time = 0.0
				r.capture_prev()
				r.prep_pose = prep
				r.tick_timers(dt)
				r.refresh_colliders()
				r._animate(dt)
			# 起跑灯：0.35s 起每 0.46s 亮一盏红灯（共 5 盏）
			var nred: int = 0
			if _countdown_t >= 0.35:
				nred = clampi(int((_countdown_t - 0.35) / 0.46) + 1, 0, 5)
			if _track != null and _countdown_t < COUNT_LEAD + COUNT_STEP * 3.0:
				_track.set_start_lamps(nred, false)
			var step: int = 0
			if _countdown_t >= COUNT_LEAD:
				step = 1 + int((_countdown_t - COUNT_LEAD) / COUNT_STEP)
			if step != _countdown_shown:
				_countdown_shown = step
				match step:
					0:
						_ui.show_center("READY?", 74, Color("#9fe6ff"), 0.56, true)
						_sfx.play("ready")
						_audio.play_voice("ann_ready")
					1:
						_ui.show_center("3", 180, Color("#ffe27a"), 0.74)
						_sfx.play("count")
					2:
						_ui.show_center("2", 180, Color("#ffc24d"), 0.74)
						_sfx.play("count")
					3:
						_ui.show_center("1", 180, Color("#ff8a5c"), 0.74)
						_sfx.play("count")
					4:
						_begin_race()
		GameState.RACE:
			_race_time += dt
			_step_race_sim(dt, _race_time)
		GameState.FINISH:
			_finish_clock += dt
			_step_race_sim(dt, _race_time + _finish_clock)
			_update_finish_presentation(dt)
		_:
			pass

func _begin_race() -> void:
	state = GameState.RACE
	_race_time = 0.0
	for r: Runner in _all_runners:
		r.racing = true
		r.prep_pose = 0.0
		r._ai_target_speed = 0.0
	if _track != null:
		_track.set_start_lamps(5, true)
	_ui.show_center("GO!", 156, Color("#ffd24a"), 0.62)
	_ui.flash_go()
	_sfx.play("go")
	_audio.play_voice("ann_go")
	_fov_kick = 6.0
	if _vfx != null:
		_vfx.fx_start(Vector3(_player.x, 0.03, -_player.d))
		_vfx.fx_start(Vector3(0.0, 0.03, 0.0))
	if _player != null:
		var pid_s: String = String(_player.roster["id"])
		if _persona != null and _persona.has_event(pid_s, "start"):
			# 等发令员“开跑！”收尾 0.42s 再接角色起跑台词
			_persona.enqueue(pid_s, "start", {"force": true}, 0.42)
		else:
			_audio.play_voice(pid_s + "_start")
	_announce_section(0)

func _step_race_sim(dt: float, clock: float) -> void:
	_tick_pair_cd(dt)
	for r: Runner in _all_runners:
		r.race_time = clock
		r.capture_prev()
	_ai_think_all(dt, clock)
	if _autopilot and state == GameState.RACE and _player != null and _player.racing and not _player.finished:
		_autopilot_step(dt)
	_update_slipstreams()
	_update_magnets(dt)
	_step_race_physics(dt)
	_track.update_track(_player.d, dt)
	_emit_player_action_fx(dt)
	_update_style_events(dt)
	_record_ghost_tick(dt, clock)
	_update_overtakes()
	if _ghost != null:
		_ghost.update_ghost(_race_time)

## 物理核心：每 tick 内再按最快跑者位移分子步（CCD 子步进）→ 积分 → 同步碰撞体 → 检测 → 统一派发事件。
func _step_race_physics(dt: float) -> void:
	if _col == null:
		return
	for r: Runner in _all_runners:
		r.tick_timers(dt)
	var max_speed: float = 0.0
	var lo: float = 1e9
	var hi: float = -1e9
	for r: Runner in _all_runners:
		if r.body_col != null and r.body_col.enabled:
			max_speed = maxf(max_speed, absf(r.move_speed) + absf(r.vd) + absf(r.vx) + absf(r.vy) * 0.5)
			lo = minf(lo, r.d)
			hi = maxf(hi, r.d)
	if lo > hi:
		lo = _player.d
		hi = _player.d
	var n_sub: int = maxi(1, int(ceil(max_speed * dt / CollisionWorld.CCD_MAX_TRAVEL)))
	n_sub = mini(n_sub, MAX_CCD_SUBSTEPS)
	var dt_sub: float = dt / float(n_sub)
	var win_lo: float = lo - 12.0
	var win_hi: float = hi + 32.0
	for _s: int in n_sub:
		for r: Runner in _all_runners:
			r.integrate(dt_sub)
		for r: Runner in _all_runners:
			r.refresh_colliders()
		_col.sync_track(_track, win_lo, win_hi)
		var events: Array[Dictionary] = _col.detect()
		_dispatch_collision_events(events)
	for r: Runner in _all_runners:
		r._animate(dt)
		r.refresh_colliders()

## 渲染帧：只做插值定位、相机阻尼跟随、HUD 刷新、碰撞框调试绘制（全部用真实 dt，不影响模拟）。
func _render_frame(real_dt: float, alpha: float) -> void:
	for r: Runner in _all_runners:
		r.apply_visual(alpha)
	if _player == null:
		return
	var p_state: Vector3 = _player.interp_state(alpha)
	_world.position.z = p_state.z
	match state:
		GameState.COUNTDOWN, GameState.RACE:
			_update_camera_race(real_dt, p_state.x, p_state.y)
		GameState.FINISH:
			_update_camera_finish(real_dt, p_state.x, p_state.y)
		_:
			pass
	# 镜头近裁剪：进入镜头前方 2.2m 内的 AI 隐藏；领奖台阶段所有跑者让位给领奖台
	for rv: Runner in _rivals:
		if rv == null:
			continue
		var ahead_cam: float = camera.position.z - _world.position.z + rv.d
		rv.visible = ahead_cam >= 2.2 and not _podium_shown
	_update_hud()
	if _track != null:
		_track.update_visuals(real_dt)
	if _props != null:
		_props.update_ambient(_player.d, _section if state != GameState.COUNTDOWN else 0, real_dt)
	_update_section_visual(p_state.z, real_dt)
	_update_podium_visual(real_dt)
	# 终点直道 SSR：仅在第三段最后 135m 且画质 ≥ 中时开启（竞速前段关闭保帧率）
	if _env != null:
		var want_ssr: bool = (state == GameState.RACE) and _player.d >= RACE_LEN - 135.0 and int(_set_v.get("quality", 1)) >= 1
		if _env.ssr_enabled != want_ssr:
			_env.ssr_enabled = want_ssr
	if _debug_colliders and _debug_viz != null and _col != null:
		var shifts: Dictionary = {}
		for r: Runner in _all_runners:
			var ip: Vector3 = r.interp_state(alpha)
			shifts[r] = Vector3(ip.x - r.x, ip.y - r.y, ip.z - r.d)
		_debug_viz.refresh(_col, shifts, p_state.z)
	elif _debug_viz != null:
		_debug_viz.clear()

func _update_camera_race(dt: float, px: float, py: float) -> void:
	if _player == null:
		return
	if state == GameState.COUNTDOWN:
		_update_camera_countdown(dt, px)
		return
	var speed_ratio: float = clampf((_player.move_speed - 15.0) / 8.0, 0.0, 1.0)
	var fov_target: float = lerpf(63.0, 71.0, speed_ratio) + _fov_kick
	camera.fov = lerpf(camera.fov, fov_target, 1.0 - exp(-dt * 2.8))
	# 机位比旧版略低略近（角色更有存在感），高速时缓慢拉远 + 抬高增强速度感；全程指数阻尼
	var desired: Vector3 = Vector3(px * 0.48, 4.10 + 0.30 * speed_ratio, 6.30 + 1.15 * speed_ratio)
	camera.position = camera.position.lerp(desired, 1.0 - exp(-dt * 6.5))
	var look_target: Vector3 = Vector3(px * 0.30, 1.26 + py * 0.25, -7.2)
	_cam_look = _cam_look.lerp(look_target, 1.0 - exp(-dt * 8.0))
	camera.look_at(_cam_look, Vector3.UP)

## 开场镜头：READY? 时停在选手正面特写，随 3-2-1 沿弧线拉到正后方追尾机位（二次贝塞尔 + smoothstep）。
func _update_camera_countdown(dt: float, px: float) -> void:
	var k: float = clampf(_countdown_t / 2.72, 0.0, 1.0)
	var e: float = k * k * (3.0 - 2.0 * k)
	var p0 := Vector3(px + 0.62, 1.26, -2.45)
	var p1 := Vector3(px + 3.1, 2.9, 2.1)
	var p2 := Vector3(px * 0.48, 4.10, 6.30)
	var u: float = 1.0 - e
	camera.position = p0 * (u * u) + p1 * (2.0 * u * e) + p2 * (e * e)
	var l0 := Vector3(px, 0.96, 0.10)
	var l1 := Vector3(px * 0.55, 1.30, -2.6)
	var l2 := Vector3(px * 0.30, 1.26, -7.2)
	_cam_look = l0 * (u * u) + l1 * (2.0 * u * e) + l2 * (e * e)
	camera.look_at(_cam_look, Vector3.UP)
	camera.fov = lerpf(47.0, 63.0, e)
	if k >= 1.0:
		var speed_ratio: float = clampf((_player.move_speed - 15.0) / 8.0, 0.0, 1.0)
		camera.fov = lerpf(camera.fov, lerpf(63.0, 71.0, speed_ratio) + _fov_kick, 1.0 - exp(-dt * 2.8))

func _update_camera_finish(dt: float, px: float, py: float) -> void:
	if _finish_clock < 0.34:
		# 慢动作环绕：从侧后绕到侧前，收进选手的脸与漂浮奖杯
		var k: float = clampf(_finish_clock / 0.34, 0.0, 1.0)
		var e: float = k * k * (3.0 - 2.0 * k)
		var ang: float = lerpf(0.42, -1.22, e)
		var rad: float = 3.45
		var desired_o: Vector3 = Vector3(px + sin(ang) * rad, 1.82 + 0.22 * e, cos(ang) * rad)
		camera.position = camera.position.lerp(desired_o, 1.0 - exp(-dt * 16.0))
		_cam_look = _cam_look.lerp(Vector3(px, 1.02 + py * 0.3, 0.15), 1.0 - exp(-dt * 14.0))
		camera.look_at(_cam_look, Vector3.UP)
		camera.fov = lerpf(camera.fov, 52.0 + _fov_kick, 1.0 - exp(-dt * 6.0))
		return
	if _podium_shown:
		# 3D 领奖台机位：正对终点后方 9m 的领奖台（世界 z ≈ -9）
		var pz: float = _world.position.z - (RACE_LEN + 9.0)
		var desired_p: Vector3 = Vector3(0.0, 2.55, pz + 8.1)
		camera.position = camera.position.lerp(desired_p, 1.0 - exp(-dt * 3.0))
		_cam_look = _cam_look.lerp(Vector3(0.0, 1.62, pz), 1.0 - exp(-dt * 3.4))
		camera.look_at(_cam_look, Vector3.UP)
		camera.fov = lerpf(camera.fov, 48.0 + _fov_kick, 1.0 - exp(-dt * 2.4))
		return
	var desired: Vector3 = Vector3(px * 0.4 + 1.4, 2.5, 4.85)
	camera.position = camera.position.lerp(desired, 1.0 - exp(-dt * 2.6))
	_cam_look = _cam_look.lerp(Vector3(px + 0.15, 1.5, py * 0.25 + 0.12), 1.0 - exp(-dt * 3.2))
	camera.look_at(_cam_look, Vector3.UP)
	camera.fov = lerpf(camera.fov, 55.0 + _fov_kick, 1.0 - exp(-dt * 2.4))

func _show_runners_for_podium(show_r: bool) -> void:
	for r: Runner in _all_runners:
		if r != null:
			r.visible = show_r

func _update_finish_presentation(_dt: float) -> void:
	# 冲线高光：慢动作阶段的礼花 bursts（左右两侧错落炸开）
	var fx_times: Array[float] = [0.24, 0.52, 0.82]
	var fx_cols: Array[Color] = [Color("#ff5fa2"), Color("#5ce1ff"), Color("#9b72ff")]
	while _finish_fx_n < fx_times.size() and _finish_clock >= fx_times[_finish_fx_n]:
		if _vfx != null and _player != null:
			var side: float = (float(_finish_fx_n) - 1.0) * 2.4
			_vfx.fx_confetti(Vector3(_player.x + 2.6 + side, 3.0, -_player.d + 2.2), fx_cols[_finish_fx_n % fx_cols.size()])
		_finish_fx_n += 1
	# 0.36s：切入 3D 领奖台（隐藏赛道上的跑者，展示站上领奖台的前三名克隆）
	if _finish_clock >= 0.36 and not _podium_shown and _podium_root != null:
		_podium_shown = true
		_show_runners_for_podium(false)
		_podium_root.visible = true
		if _vfx != null:
			_vfx.fx_confetti(Vector3(-2.2, 4.4, -(RACE_LEN + 9.6)), Color("#ffd24a"))
			_vfx.fx_confetti(Vector3(2.2, 4.9, -(RACE_LEN + 9.6)), Color("#5ce1ff"))
			_vfx.fx_confetti(Vector3(0.0, 5.4, -(RACE_LEN + 10.2)), Color("#ff5fa2"))
	# 1.62s：弹出结算面板
	if not _result_shown and _finish_clock >= 1.62:
		_result_shown = true
		_result_rival_d = []
		for rv: Runner in _rivals:
			_result_rival_d.append(snappedf(rv.d, 0.01))
		_result_extra = _build_result_extra()
		_ui.enter_result()
		_ui.show_results(_standings, _player_place, _player.finish_time, int(round(_player.token_score)), _player.stumble_count, _record_text, _record_new, _result_extra)

# ---------------------------------------------------------------- 碰撞事件统一派发（OnCollisionEnter / Stay / Exit）

func _dispatch_collision(ev: int, a: CollisionWorld.Collider, b: CollisionWorld.Collider, info: Dictionary) -> void:
	match ev:
		CollisionWorld.Ev.ENTER:
			_on_collision_enter(a, b, info)
		CollisionWorld.Ev.STAY:
			_on_collision_stay(a, b, info)
		CollisionWorld.Ev.EXIT:
			_on_collision_exit(a, b, info)

func _dispatch_collision_events(events: Array[Dictionary]) -> void:
	for e: Dictionary in events:
		_dispatch_collision(int(e["ev"]), e["a"] as CollisionWorld.Collider, e["b"] as CollisionWorld.Collider, e["info"] as Dictionary)

func _stat_add(key: String, n: int = 1) -> void:
	_col_stats[key] = int(_col_stats.get(key, 0)) + n

func _stat_pair(kind: String, ev: String) -> void:
	var kinds: Dictionary = _col_stats["kinds"] as Dictionary
	var d: Dictionary = kinds.get(kind, {"enter": 0, "stay": 0, "exit": 0})
	d[ev] = int(d.get(ev, 0)) + 1
	kinds[kind] = d

func _owner_runner(col: CollisionWorld.Collider) -> Runner:
	if col.kind == "runner" or col.kind == "hitbox" or col.kind == "hurtbox":
		return col.owner as Runner
	return null

func _on_collision_enter(a: CollisionWorld.Collider, b: CollisionWorld.Collider, _info: Dictionary) -> void:
	_stat_add("enter")
	var kind: String = CollisionWorld.pair_kind(a, b)
	_stat_pair(kind, "enter")
	match kind:
		"runner+runner":
			_enter_runner_runner(a, b)
		"boundary+runner":
			_enter_runner_boundary(a, b)
		"obstacle+runner":
			_enter_runner_obstacle(a, b)
		"ground+runner":
			_enter_runner_ground(a, b)
		"pickup+runner":
			_enter_runner_pickup(a, b)
		"hitbox+hurtbox":
			_enter_hitbox_hurtbox(a, b)
		_:
			pass

func _on_collision_stay(a: CollisionWorld.Collider, b: CollisionWorld.Collider, _info: Dictionary) -> void:
	_stat_add("stay")
	var kind: String = CollisionWorld.pair_kind(a, b)
	_stat_pair(kind, "stay")
	match kind:
		"runner+runner":
			# 持续接触：只做位置分离，不重复施加冲量/受击
			var r1: Runner = _owner_runner(a)
			var r2: Runner = _owner_runner(b)
			if r1 != null and r2 != null:
				_separate_runner_pair(r1, r2)
		"obstacle+runner":
			var r: Runner = _owner_runner(b if b.kind == "runner" else a)
			var oc: CollisionWorld.Collider = a if a.kind == "obstacle" else b
			if r != null and not r.ignores_obstacles() and not r.smashes_obstacles():
				_block_runner_obstacle(r, oc)
		"boundary+runner":
			var rb: Runner = _owner_runner(b if b.kind == "runner" else a)
			var wc: CollisionWorld.Collider = a if a.kind == "boundary" else b
			if rb != null:
				_block_runner_boundary(rb, String(wc.id) == "wall_left")
		"ground+runner":
			var rg: Runner = _owner_runner(b if b.kind == "runner" else a)
			if rg != null and rg.y < 0.0:
				rg.y = 0.0
				rg.vy = 0.0
				rg._on_ground = true
		"hitbox+hurtbox":
			# 攻击窗口尚未结束且目标刚脱离保护 → 允许在 STAY 中命中
			_enter_hitbox_hurtbox(a, b)
		_:
			pass

func _on_collision_exit(a: CollisionWorld.Collider, b: CollisionWorld.Collider, _info: Dictionary) -> void:
	_stat_add("exit")
	_stat_pair(CollisionWorld.pair_kind(a, b), "exit")

# ---- 地面 / 护栏 / 障碍 / 道具 响应

func _enter_runner_ground(a: CollisionWorld.Collider, b: CollisionWorld.Collider) -> void:
	var r: Runner = _owner_runner(b if b.kind == "runner" else a)
	if r == null:
		return
	var was_air: bool = not r._on_ground
	r.y = 0.0
	r.vy = 0.0
	r._on_ground = true
	_stat_add("block")
	if was_air and not r.finished and r == _player:
		if _vfx != null:
			_vfx.fx_land(Vector3(r.x, 0.02, -r.d), (r.roster["color"] as Color).lightened(0.25))
		_sfx.play("land")
		_fov_kick -= 1.0

func _block_runner_boundary(r: Runner, wall_left: bool) -> void:
	if wall_left:
		r.x = maxf(r.x, -(CollisionWorld.WALL_X - Runner.BODY_HW))
	else:
		r.x = minf(r.x, CollisionWorld.WALL_X - Runner.BODY_HW)
	r.refresh_colliders()

func _enter_runner_boundary(a: CollisionWorld.Collider, b: CollisionWorld.Collider) -> void:
	var r: Runner = _owner_runner(b if b.kind == "runner" else a)
	var wc: CollisionWorld.Collider = a if a.kind == "boundary" else b
	if r == null:
		return
	var wall_left: bool = String(wc.id) == "wall_left"
	var sign_x: float = -1.0 if wall_left else 1.0
	_block_runner_boundary(r, wall_left)
	_stat_add("block")
	var into: float = r.vx * sign_x          # 撞向护栏的横向速度（>0 表示朝墙）
	if into > 0.2:
		# 击退：把横向速度反向衰减（弹回内侧），不瞬移
		r.vx = -into * 0.40 * sign_x
		_stat_add("knockback")
	if into > 1.8:
		# 重撞护栏：失控漂移（进入 OUT_OF_CONTROL → 之后平滑 RESET）
		if not r.enter_out_of_control(-sign_x * 1.5, -0.4):
			r.apply_hit("wall", -sign_x * 1.6, -0.3)
		_say_race(r, "rail")
	if _vfx != null:
		_vfx.fx_bump(Vector3(r.x + sign_x * 0.30, 0.90, -r.d), Color("#9fc2ff"))
	if r == _player:
		_sfx.play("bump")
		_ui.flash_bump()
		_fov_kick -= 1.6
	if _dev_shots:
		print("WALL runner=%s side=%s into=%.1f x=%.2f" % [String(r.roster["id"]), "L" if wall_left else "R", into, r.x])

## 位置阻挡：沿最小穿透轴把跑者推出障碍体（不穿透）。
func _block_runner_obstacle(r: Runner, oc: CollisionWorld.Collider) -> void:
	if r == null or r.body_col == null or not r.body_col.enabled:
		return
	var ov: Vector3 = r.body_col.overlap_vec(oc)
	if ov.x <= 0.0 or ov.z <= 0.0:
		return
	if ov.x < ov.z:
		var cx: float = (oc.x0 + oc.x1) * 0.5
		if r.x < cx:
			r.x -= ov.x
		else:
			r.x += ov.x
	else:
		var cd: float = (oc.d0 + oc.d1) * 0.5
		if r.d < cd:
			r.d -= ov.z
		else:
			r.d += ov.z
	r.refresh_colliders()

func _enter_runner_obstacle(a: CollisionWorld.Collider, b: CollisionWorld.Collider) -> void:
	var r: Runner = _owner_runner(b if b.kind == "runner" else a)
	var oc: CollisionWorld.Collider = a if a.kind == "obstacle" else b
	if r == null or oc.owner == null:
		return
	var o: Dictionary = oc.owner as Dictionary
	if not r.racing or r.finished:
		return
	if bool(o.get("cleared", false)):
		return
	# 穿障状态（月影潜行 / 鲸跃 / 灵感弹跳）：直接穿过，不阻挡、不受击
	if r.ignores_obstacles():
		return
	# 撞碎状态（坐骑变身 / 超频推进霸体）：障碍直接粉碎
	if r.smashes_obstacles():
		_smash_obstacle(r, oc, o)
		return
	# 缓存护盾 / 多线程分身：抵挡一次撞击（不进入 HIT，只轻微反推）
	if r.shield_charges > 0:
		var gk: String = r.shield_kind
		r.consume_guard()
		_stat_add("block")
		_guard_feedback(r, oc, "分身抵挡!" if gk == "branch" else "护盾抵挡!")
		return
	var was_x: float = r.x
	_block_runner_obstacle(r, oc)
	_stat_add("block")
	_stat_add("knockback")
	# 受击：按撞击速度向后弹开 + 硬直；若已在硬直/无敌帧则只阻挡减速
	var spd: float = maxf(r.move_speed, 3.0)
	var back_v: float = -clampf(0.22 * spd, 1.6, 4.6)
	var side_v: float = clampf((r.x - was_x) * 8.0, -2.0, 2.0)
	var applied: bool = r.apply_hit("obstacle", side_v, back_v)
	if applied:
		_stat_add("hit")
	else:
		r.vd = minf(r.vd, -0.8)
		r.move_speed *= 0.55
	if r != _player:
		# NPC 撞障碍：人格台词按贴身距离（≤10m）+ 50% 概率开口
		_say_race(r, "hit")
	if r != _player and _vfx != null:
		_vfx.fx_hit(Vector3(r.x, r.y + 0.85, -r.d + 0.25), Color("#ff8a70"))
	if _dev_shots:
		print("HIT-OBS t=%.2f runner=%s obs=%s lane=%d d=%.1f r.d=%.1f applied=%s state=%s" % [
			_race_time, String(r.roster["id"]), String(o["type"]), int(o["lane"]), float(o["d"]), r.d, str(applied), r.state_name()])

func _enter_runner_pickup(a: CollisionWorld.Collider, b: CollisionWorld.Collider) -> void:
	var r: Runner = _owner_runner(b if b.kind == "runner" else a)
	var pc: CollisionWorld.Collider = a if a.kind == "pickup" else b
	if r == null or pc.owner == null or not r.racing or r.finished:
		return
	var t: Dictionary = pc.owner as Dictionary
	# 道具箱：销毁并给予随机道具
	if t.has("box"):
		if bool(t["taken"]):
			return
		t["taken"] = true
		var bnode: Node3D = t["node"] as Node3D
		if is_instance_valid(bnode):
			bnode.visible = false
		_stat_add("destroy")
		_give_item(r)
		return
	# 加速带 / 弹跳板：不销毁，按跑者独立冷却重复触发
	if t.has("pad"):
		var now_t: float = _race_time + _finish_clock
		var lu: Dictionary = t["last_use"] as Dictionary
		if now_t - float(lu.get(r.col_index, -99.0)) < 1.1:
			return
		lu[r.col_index] = now_t
		_use_pad(r, String(t["type"]), t)
		return
	if bool(t["taken"]):
		return
	# 销毁：道具从赛道移除（隐藏节点 + 标记已取），之后碰撞体随 sync_track 退出并派发 EXIT
	t["taken"] = true
	var node: Node3D = t["node"] as Node3D
	if is_instance_valid(node):
		node.visible = false
	_stat_add("destroy")
	r.collect_token(1)
	if r != _player and _vfx != null:
		_vfx.fx_token(Vector3(Runner.LANE_X[int(t["lane"])], float(t["y"]), -float(t["d"])), Color("#ffd24a"), "")

## 撞碎障碍（坐骑 / 霸体冲刺）：标记 cleared、隐藏节点（碰撞体随 sync_track 退出）、火花与提示。
func _smash_obstacle(r: Runner, oc: CollisionWorld.Collider, o: Dictionary) -> void:
	o["cleared"] = true
	var nodes: Array = o.get("nodes", []) as Array
	for nd: Variant in nodes:
		if nd is Node3D and is_instance_valid(nd as Node3D):
			(nd as Node3D).visible = false
	_stat_add("destroy")
	_stat_add("block")
	var col: Color = (r.roster["color"] as Color).lightened(0.2)
	var pos := Vector3(r.x, r.y + 0.85, -r.d + 0.35)
	if _vfx != null:
		_vfx.fx_hit(pos, col)
		_vfx.popup(pos + Vector3(0.0, 0.8, 0.0), "撞碎!" if r.mount_t > 0.0 else "碾碎!", col, 0.9, 0.55)
	if r == _player:
		_sfx.play("bump")
		_ui.flash_bump()
	if _dev_shots:
		print("SMASH t=%.2f runner=%s type=%s" % [_race_time, String(r.roster["id"]), String(o.get("type", "?"))])

## 护盾 / 分身挡下撞击：把剩余穿透推出去、给一点反推与反馈。
func _guard_feedback(r: Runner, oc: CollisionWorld.Collider, text: String) -> void:
	_block_runner_obstacle(r, oc)
	r.vd = minf(r.vd, 0.0) - 0.5
	r.move_speed *= 0.92
	_stat_add("knockback")
	var pos := Vector3(r.x, r.y + 0.95, -r.d + 0.3)
	if _vfx != null:
		_vfx.fx_bump(pos, Color("#7fe9ff"))
		_vfx.popup(pos + Vector3(0.0, 0.75, 0.0), text, Color("#8fe9ff"), 0.9, 0.55)
	if r == _player:
		_sfx.play("block")
		_say_race(r, "shield")

## 加速带 / 弹跳板触发。
func _use_pad(r: Runner, kind: String, t: Dictionary) -> void:
	if kind == "boost":
		_apply_boost(r, 1.30, 2.2)
		if _vfx != null:
			_vfx.fx_token(Vector3(r.x, r.y + 0.7, -r.d), Color("#38e1ff"), "加速!")
		if r == _player:
			_sfx.play("pad")
	elif kind == "jump":
		if r.racing and not r.finished and r._on_ground and r.move_state == Runner.MoveState.NORMAL:
			r._slide_t = 0.0
			r.vy = Runner.JUMP_V * float(r.roster["jump"]) * 1.56
			r._on_ground = false
			r._last_jump_d = r.d
			r.jumped.emit(r)
			if _vfx != null:
				_vfx.fx_jump(Vector3(r.x, 0.03, -r.d), Color("#ffd24a"))
			if r == _player:
				_sfx.play("pad")
				_fov_kick += 2.0
	if _vfx != null and bool(t.get("first_fire", true)):
		t["first_fire"] = false

func _apply_boost(r: Runner, mul: float, dur: float) -> void:
	r.boost_mul = maxf(r.boost_mul if r.boost_t > 0.0 else 1.0, mul)
	r.boost_t = maxf(r.boost_t, dur)

# ---- 跑者 ↔ 跑者（肩撞：分离 + 阻挡 + 击退 + 攻击框激活）

func _separate_runner_pair(r1: Runner, r2: Runner) -> void:
	if r1 == null or r2 == null or r1.body_col == null or r2.body_col == null:
		return
	if not r1.body_col.enabled or not r2.body_col.enabled:
		return
	var ov: Vector3 = r1.body_col.overlap_vec(r2.body_col)
	if ov.x <= 0.0001 or ov.z <= 0.0001:
		return
	if ov.x < ov.z:
		var dirx: float = 1.0 if (r2.x - r1.x) >= 0.0 else -1.0
		if absf(r2.x - r1.x) < 0.0005:
			dirx = 1.0 if r1.col_index < r2.col_index else -1.0
		r1.x -= dirx * ov.x * 0.5
		r2.x += dirx * ov.x * 0.5
	else:
		var dird: float = 1.0 if (r2.d - r1.d) >= 0.0 else -1.0
		if absf(r2.d - r1.d) < 0.0005:
			dird = 1.0 if r1.col_index < r2.col_index else -1.0
		r1.d -= dird * ov.z * 0.5
		r2.d += dird * ov.z * 0.5
	r1.refresh_colliders()
	r2.refresh_colliders()

func _enter_runner_runner(a: CollisionWorld.Collider, b: CollisionWorld.Collider) -> void:
	var r1: Runner = a.owner as Runner
	var r2: Runner = b.owner as Runner
	if r1 == null or r2 == null:
		return
	# 1) 分离：位置去重叠（阻挡对方穿过自己）
	_separate_runner_pair(r1, r2)
	if not (r1.racing and r2.racing) or r1.finished or r2.finished:
		return
	r1.refresh_colliders()
	r2.refresh_colliders()
	var ck: String = "%d-%d" % [mini(r1.col_index, r2.col_index), maxi(r1.col_index, r2.col_index)]
	# 1.5) 状态效果：闪避/霸体不被撞退；护盾/分身各消耗一层并把对方弹开
	if r1.invuln_t > 0.0 or r2.invuln_t > 0.0 or r1.armor_t > 0.0 or r2.armor_t > 0.0:
		_stat_add("separate")
		_pair_cd[ck] = BUMP_CD
		return
	if r1.shield_charges > 0 or r2.shield_charges > 0:
		_stat_add("separate")
		_stat_add("block")
		_pair_cd[ck] = BUMP_CD
		var ldir: float = 1.0 if (r2.x - r1.x) >= 0.0 else -1.0
		if r1.shield_charges > 0:
			var k1: String = r1.shield_kind
			r1.consume_guard()
			if r2.shield_charges > 0:
				r2.consume_guard()
			else:
				r2.vx += ldir * 3.0
				r2.vd -= 1.2
				r2.apply_bump(int(ldir), 0.5)
			if _vfx != null:
				_vfx.fx_bump(Vector3(r1.x, 0.95, -r1.d), Color("#7fe9ff"))
				if r1 == _player or r2 == _player:
					_vfx.popup(Vector3(r1.x, 1.85, -r1.d), "分身抵挡!" if k1 == "branch" else "护盾抵挡!", Color("#8fe9ff"), 0.9, 0.55)
			if r1 == _player or r2 == _player:
				_sfx.play("block")
			return
		if r2.shield_charges > 0:
			var k2: String = r2.shield_kind
			r2.consume_guard()
			r1.vx -= ldir * 3.0
			r1.vd -= 1.2
			r1.apply_bump(int(-ldir), 0.5)
			if _vfx != null:
				_vfx.fx_bump(Vector3(r2.x, 0.95, -r2.d), Color("#7fe9ff"))
				if r1 == _player or r2 == _player:
					_vfx.popup(Vector3(r2.x, 1.85, -r2.d), "分身抵挡!" if k2 == "branch" else "护盾抵挡!", Color("#8fe9ff"), 0.9, 0.55)
			if r1 == _player or r2 == _player:
				_sfx.play("block")
			return
	# 2) 同一对跑者冷却中：只分离，不重复击退/受击
	if _pair_cd.has(ck):
		_stat_add("separate")
		return
	var dx: float = r2.x - r1.x
	var dd: float = r2.d - r1.d
	var s1: float = r1.move_speed + r1.vd
	var s2: float = r2.move_speed + r2.vd
	var lat: float = 1.0 if dx >= 0.0 else -1.0
	if absf(dx) <= 0.02:
		lat = 1.0 if (r1.col_index % 2 == 0) else -1.0
	var lat_close: float = (r1.vx - r2.vx) * lat if absf(dx) > 0.001 else 0.0
	if absf(dd) > 0.10:
		# --- 追尾 / 被追尾
		var attacker: Runner = null
		var victim: Runner = null
		var closing: float = 0.0
		if dd > 0.0 and s1 > s2 + 0.35:
			attacker = r1
			victim = r2
			closing = s1 - s2
		elif dd < 0.0 and s2 > s1 + 0.35:
			attacker = r2
			victim = r1
			closing = s2 - s1
		if attacker != null:
			_stat_add("separate")
			_stat_add("knockback")
			_stat_add("block")
			_pair_cd[ck] = BUMP_CD
			var lat_v: float = lat
			var c_lat: float = clampf(closing, 0.5, 8.0)
			# 前车被顶开（击退）：横向 + 纵向初速
			victim.vx += lat_v * (KNOCK_LATERAL_LEAD + 0.42 * c_lat)
			victim.vd += 0.9 + 0.28 * c_lat
			victim.apply_bump(int(lat_v), BUMP_SLOW_LEAD)
			# 后车（撞击者）被阻挡：反冲 + 减速 + 肩撞攻击框
			attacker.vx -= lat_v * (1.4 + 0.16 * c_lat)
			attacker.vd -= 0.7 + 0.10 * c_lat
			attacker.move_speed *= 0.84
			attacker.apply_bump(int(lat_v), BUMP_SLOW_TRAIL)
			if closing >= 1.2:
				attacker.start_shove(int(lat_v))
			_bump_total += 1
			_bump_feedback(attacker, victim, lat_v)
			if _dev_shots:
				print("BUMP t=%.2f d=%.1f closing=%.1f dx=%.2f atk=%s vic=%s" % [
					_race_time, victim.d, closing, dx, String(attacker.roster["id"]), String(victim.roster["id"])])
			return
		# 同速并行贴合：只分离 + 轻微擦碰减速
		_stat_add("separate")
		_pair_cd[ck] = BUMP_CD
		r1.move_speed *= 0.97
		r2.move_speed *= 0.97
		r1.apply_bump(int(lat), 0.22)
		r2.apply_bump(int(lat), 0.22)
		return
	# --- 并排侧撞
	if absf(lat_close) > 1.0:
		var attacker2: Runner = r1 if lat_close > 0.0 else r2
		var victim2: Runner = r2 if attacker2 == r1 else r1
		var sdir: int = int(lat) if attacker2 == r1 else -int(lat)
		_stat_add("separate")
		_stat_add("knockback")
		_stat_add("block")
		_pair_cd[ck] = BUMP_CD
		var k: float = KNOCK_LAT_SIDE + 0.25 * absf(lat_close)
		r1.vx -= lat * k
		r2.vx += lat * k
		r1.move_speed *= 0.93
		r2.move_speed *= 0.93
		attacker2.apply_bump(sdir, BUMP_SLOW_TRAIL)
		victim2.apply_bump(sdir, BUMP_SLOW_LEAD)
		attacker2.start_shove(sdir)
		_bump_total += 1
		_bump_feedback(attacker2, victim2, float(sdir))
		if _dev_shots:
			print("BUMP t=%.2f d=%.1f side=%.1f dx=%.2f atk=%s vic=%s" % [
				_race_time, (r1.d + r2.d) * 0.5, lat_close, dx, String(attacker2.roster["id"]), String(victim2.roster["id"])])
	else:
		_stat_add("separate")

func _bump_feedback(attacker: Runner, victim: Runner, _lat_v: float) -> void:
	var mid: Vector3 = Vector3((attacker.x + victim.x) * 0.5, 0.92 + minf(attacker.y, victim.y) * 0.5, -(attacker.d + victim.d) * 0.5)
	if _vfx != null:
		_vfx.fx_bump(mid)
		if attacker == _player or victim == _player:
			_vfx.popup(mid + Vector3(0.0, 0.9, 0.0), "BONK!", Color("#ffe27a"), 0.8, 0.55)
	if attacker == _player or victim == _player:
		_sfx.play("bump")
		_ui.flash_bump()
		_fov_kick -= 2.0

# ---- 攻击框 ↔ 受击框（hitbox / hurtbox 随姿势与动画帧同步）

func _enter_hitbox_hurtbox(a: CollisionWorld.Collider, b: CollisionWorld.Collider) -> void:
	var hc: CollisionWorld.Collider = a if a.kind == "hitbox" else b
	var uc: CollisionWorld.Collider = b if a.kind == "hitbox" else a
	var attacker: Runner = hc.owner as Runner
	var victim: Runner = uc.owner as Runner
	if attacker == null or victim == null or attacker == victim:
		return
	if not attacker.racing or attacker.finished or not victim.racing or victim.finished:
		return
	if attacker._shove_t <= 0.0:
		return
	if victim._hit_cd > 0.0 or victim.move_state == Runner.MoveState.HIT or victim.move_state == Runner.MoveState.OUT_OF_CONTROL:
		return
	var dirf: float = float(attacker._shove_dir)
	if victim.invuln_t > 0.0 or victim.armor_t > 0.0:
		attacker._shove_t = 0.0
		return
	if victim.shield_charges > 0:
		var vk: String = victim.shield_kind
		victim.consume_guard()
		attacker._shove_t = 0.0
		attacker.vx -= dirf * 2.6
		attacker.vd -= 0.8
		attacker.apply_bump(attacker._shove_dir * -1, 0.45)
		if _vfx != null:
			_vfx.fx_bump(Vector3(victim.x, 0.95, -victim.d), Color("#7fe9ff"))
			if attacker == _player or victim == _player:
				_vfx.popup(Vector3(victim.x, 1.85, -victim.d), "分身抵挡!" if vk == "branch" else "护盾抵挡!", Color("#8fe9ff"), 0.9, 0.55)
		if attacker == _player or victim == _player:
			_sfx.play("block")
			if victim == _player:
				_say_race(victim, "shield")
		return
	var ok: bool = victim.apply_hit("shove", dirf * 3.0, 1.1)
	attacker._shove_t = 0.0          # 本次攻击判定被消耗（避免同一击多子步连判）
	if not ok:
		return
	_stat_add("hit")
	_stat_add("hitbox_hit")
	_stat_add("knockback")
	_say_race(victim, "shove")
	var mid: Vector3 = Vector3((hc.x0 + hc.x1 + uc.x0 + uc.x1) * 0.25, (uc.y0 + uc.y1) * 0.5, -((hc.d0 + hc.d1 + uc.d0 + uc.d1) * 0.25))
	if _vfx != null:
		_vfx.fx_hit(mid, Color("#ff8fd8"))
		if attacker == _player or victim == _player:
			_vfx.popup(mid + Vector3(0.0, 0.8, 0.0), "HIT!", Color("#ffb3ec"), 0.85, 0.55)
	if _dev_shots:
		print("HITBOX t=%.2f atk=%s vic=%s dir=%d d=%.1f" % [
			_race_time, String(attacker.roster["id"]), String(victim.roster["id"]), attacker._shove_dir, victim.d])

# ---- 事件触发的通用反馈

func _on_player_stumbled(runner: Runner) -> void:
	_ui.flash_hit()
	_sfx.play("hit")
	_fov_kick -= 3.2
	_combo = 0
	_combo_t = 0.0
	if _player != null:
		_say_race(_player, "hit", String(_player.roster["id"]) + "_hit")
	if _vfx != null and runner != null:
		_vfx.fx_hit(Vector3(runner.x, runner.y + 0.85, -runner.d + 0.2))

func _on_player_jumped(_runner: Runner) -> void:
	_sfx.play("jump")
	if _vfx != null and _player != null:
		var col: Color = (_player.roster["color"] as Color).lightened(0.25)
		_vfx.fx_jump(Vector3(_player.x, 0.03, -_player.d), col)

func _on_player_slid(_runner: Runner) -> void:
	_sfx.play("slide")
	if _vfx != null and _player != null:
		_vfx.fx_slide(Vector3(_player.x, 0.02, -_player.d), Color("#9fe6ff"))

func _on_player_token(_runner: Runner) -> void:
	_combo_t = 2.2
	_combo += 1
	_max_combo = maxi(_max_combo, _combo)
	var gain: int = 10 * mini(_combo, 6)
	_style_score += gain
	_sfx.play_var("token", 1.0 + 0.035 * float(mini(_combo, 12)))
	if _vfx != null and _player != null:
		_vfx.fx_token(Vector3(_player.x, _player.y + 1.1, -_player.d), Color("#ffd24a"), "+1")
		if _combo >= 3 and _combo % 3 == 0:
			_vfx.popup(Vector3(_player.x, 2.25, -_player.d - 0.4), "连击 ×%d  +%d" % [_combo, gain], Color("#ffe27a"), 0.9, 0.6)
	if _combo >= 3 and _combo % 3 == 0:
		_sfx.play("combo")
		_ui.toast("Token 连击 ×%d  ·  技术分 +%d" % [_combo, gain], Color("#ffe27a"))
		_say_race(_player, "combo")

## 玩家动作的持续型/切换型特效（变道气浪、滑铲拖尾）；落地在 ground ENTER 里触发。
func _emit_player_action_fx(dt: float) -> void:
	if _vfx == null or _player == null:
		return
	var p: Runner = _player
	var col: Color = (p.roster["color"] as Color).lightened(0.25)
	if p.lane != _prev_lane:
		_vfx.fx_lane(Vector3(p.x, 0.02, -p.d), p.lane - _prev_lane, col)
		_sfx.play("lane")
		_prev_lane = p.lane
	if p.is_sliding():
		_slide_fx_t -= dt
		if _slide_fx_t <= 0.0:
			_slide_fx_t = 0.055
			_vfx.fx_slide_trail(Vector3(p.x, 0.0, -p.d), Color("#9fe6ff"))
	else:
		_slide_fx_t = 0.0

## 超车管理：主角从后方超过任意对手时给一次「超车!」提示并计数（AI 的超车由 _ai_think 的变道绕行处理）。
func _update_overtakes() -> void:
	if _player == null:
		return
	var rid: String = String(Items.RIVAL.get(String(_player.roster["id"]), ""))
	for rv: Runner in _rivals:
		var key: int = rv.col_index
		var ahead: bool = rv.d > _player.d + 0.02
		var was: bool = bool(_was_ahead.get(key, ahead))
		if was and not ahead:
			_overtakes += 1
			_style_score += 15
			if _vfx != null:
				_vfx.popup(Vector3(_player.x, 1.95, -_player.d - 0.6), "超车!", Color("#9fe6ff"), 0.95, 0.62)
			if _ui != null:
				_ui.toast("超车！  ×%d   +15" % _overtakes, Color("#9fe6ff"))
			if String(rv.roster["id"]) == rid and _rival_cd <= 0.0:
				_trigger_rival(rv, true)
			else:
				_say_race(_player, "overtake")
			if _dev_shots:
				print("OVERTAKE t=%.2f over=%s" % [_race_time, String(rv.roster["id"])])
		elif (not was) and ahead:
			if String(rv.roster["id"]) == rid and _rival_cd <= 0.0 and _player.racing:
				_trigger_rival(rv, false)
			else:
				# 被超：先让超车者（NPC 距离门控 / 概率）开口，0.55s 后玩家接话
				_persona.enqueue(String(rv.roster["id"]), "overtake", {"is_player": false, "dist": 0.0}, 0.0)
				_persona.enqueue(String(_player.roster["id"]), "overtaken", {"is_player": true}, 0.55)
		_was_ahead[key] = ahead

## 宿敌对决：主角与自己的宿敌互相反超时触发（每 9 秒一次），播报 + 技术分 +50。
func _trigger_rival(rv: Runner, player_passed: bool) -> void:
	if _player == null or rv == null:
		return
	_rival_cd = 9.0
	_rival_hit = true
	_style_score += 50
	var pn: String = String(_player.roster["name"])
	var rn: String = String(rv.roster["name"])
	if _ui != null:
		_ui.toast("宿敌对决！ %s %s %s  +50" % [pn, "反超" if player_passed else "被超", rn], Color("#ffd24a"))
	_sfx.play("rival")
	_say_race(_player, "rival", "", {"force": true})
	if _persona != null:
		if player_passed:
			_persona.enqueue(String(rv.roster["id"]), "overtaken", {"is_player": false, "dist": 0.0}, 0.6)
		else:
			_persona.enqueue(String(rv.roster["id"]), "overtake", {"is_player": false, "dist": 0.0}, 0.6)
	if _vfx != null:
		var mid := Vector3((_player.x + rv.x) * 0.5, 0.95, -(_player.d + rv.d) * 0.5)
		_vfx.fx_bump(mid)
		_vfx.popup(mid + Vector3(0.0, 1.15, 0.0), "宿敌对决!", Color("#ffe27a"), 1.05, 0.75)
	if _dev_shots:
		print("RIVAL t=%.2f with=%s passed=%s" % [_race_time, rv.roster["id"], str(player_passed)])

func _tick_pair_cd(dt: float) -> void:
	for key: String in _pair_cd.keys():
		var left: float = float(_pair_cd[key]) - dt
		if left <= 0.0:
			_pair_cd.erase(key)
		else:
			_pair_cd[key] = left

func _on_player_crossed(_runner: Runner) -> void:
	_player.finish_time = _race_time
	_enter_finish()

func _enter_finish() -> void:
	if state == GameState.FINISH:
		return
	state = GameState.FINISH
	_finish_clock = 0.0
	_result_shown = false
	_finish_fx_n = 0
	_podium_shown = false
	if _vfx != null and _player != null:
		_vfx.fx_finish(Vector3(_player.x, 0.25, -_player.d + 1.6))
	_build_standings()
	_clean_finish = _player.stumble_count == 0
	if _clean_finish and _mode != "practice":
		_style_score += 200
	# 联盟杯：每站按名次 10-8-6-4-2-1 计分，第 3 站决出总冠军
	if _mode == "cup":
		for i: int in _standings.size():
			var sid: String = String(_standings[i]["id"])
			var pts: int = Items.CUP_POINTS[mini(i, Items.CUP_POINTS.size() - 1)]
			_cup_points[sid] = int(_cup_points.get(sid, 0)) + pts
		if _cup_round >= 2:
			_cup_champion_id = _pick_cup_champion()
	_commit_record()
	_build_podium()
	_audio.play_bgm("finish", 0.12)
	if _player != null:
		var pid_w: String = String(_player.roster["id"])
		var wev: String = "win_gold" if _player_place == 1 else ("win_podium" if _player_place <= 3 else "win_other")
		_say_race(_player, wev, pid_w + "_win", {"force": true, "interrupt": true})
		# 胜利欢呼音效：前 3 名才响（冠军 = 欢呼+掌声+礼花，二三名 = 欢呼+掌声），第 4-6 名只有失落的台词、不欢呼
		if _player_place <= 3 and _audio != null:
			var ck: String = "gold" if _player_place == 1 else "podium"
			_audio.play_cheer(ck)
			if _dev_shots:
				print("CHEER kind=%s place=%d" % [ck, _player_place])
	_sfx.play("finish")
	if _vfx != null and _player != null:
		# 慢动作阶段的奖杯：放在玩家身侧（跟随环绕镜头）
		var mcol := Color(0, 0, 0, 0)
		if _player_place == 1:
			mcol = Color("#ffd24a")
		elif _player_place == 2:
			mcol = Color("#dfe7fa")
		elif _player_place == 3:
			mcol = Color("#f0a56a")
		if mcol.a > 0.0:
			_vfx.fx_trophy(Vector3(_player.x + 0.62, 1.62, -_player.d + 0.98), mcol)
	if _clean_finish and _ui != null:
		_ui.toast("无伤完赛！技术分 +200", Color("#6ee7a8"))
	_check_achievements()
	if _dev_shots:
		print("FINISH place=%d record_new=%s record=%s style=%d max_combo=%d" % [_player_place, str(_record_new), _record_text, _style_score, _max_combo])

func _progress_key(r: Runner) -> float:
	if r.finished:
		return RACE_LEN * 2.0 + (1000.0 - r.finish_time)
	return r.d

func _compute_rank() -> int:
	var mine: float = _progress_key(_player)
	var rank: int = 1
	for r: Runner in _all_runners:
		if r != _player and _progress_key(r) > mine:
			rank += 1
	return rank

func _build_standings() -> void:
	var entries: Array[Dictionary] = []
	for r: Runner in _all_runners:
		var t: float = 0.0
		if r.finished:
			t = r.finish_time
		else:
			var remaining: float = maxf(RACE_LEN - r.d, 0.0)
			t = _race_time + remaining / maxf(r.move_speed, 9.0)
		entries.append({"runner": r, "time": t})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["time"]) < float(b["time"]))
	_standings = []
	_player_place = 6
	var winner_time: float = float(entries[0]["time"])
	for i: int in entries.size():
		var e: Dictionary = entries[i]
		var r: Runner = e["runner"] as Runner
		var tt: float = float(e["time"])
		var time_text: String = _fmt_time(tt) if i == 0 else "+%.1fs" % maxf(tt - winner_time, 0.0)
		if r == _player:
			_player_place = i + 1
		_standings.append({
			"place": i + 1,
			"id": String(r.roster["id"]),
			"name": String(r.roster["name"]),
			"cn": String(r.roster["cn"]),
			"color": r.roster["color"],
			"is_player": r == _player,
			"time_text": time_text,
		})

func _fmt_time(t: float) -> String:
	var total: float = maxf(t, 0.0)
	var mins: int = int(total / 60.0)
	var secs: float = total - float(mins) * 60.0
	return "%02d:%04.1f" % [mins, secs]

func _update_hud() -> void:
	if _ui == null or _player == null or _all_runners.is_empty():
		return
	var fracs: Array[float] = []
	var colors: Array[Color] = []
	for r: Runner in _all_runners:
		fracs.append(clampf(r.d / RACE_LEN, 0.0, 1.0))
		var c: Color = r.roster["color"] as Color
		colors.append(c.lightened(0.18))
	var pidx: int = _all_runners.find(_player)
	_ui.update_hud(_player.roster, true, _compute_rank(), _all_runners.size(), _player.d, RACE_LEN, _race_time, int(round(_player.token_score)), _player.move_speed, fracs, colors, pidx)
	_ui.update_stats(_style_score, _combo)
	# 大招能量槽
	var ud: Dictionary = Items.ULTS.get(String(_player.roster["id"]), {}) as Dictionary
	var ready: bool = _player.energy >= 100.0
	var utxt: String = ""
	if _player.armor_t > 0.0:
		utxt = "超频推进中  %.1fs" % _player.armor_t
	elif _player.phase_t > 0.0 and _player.ult_key == "phase":
		utxt = "月影潜行中  %.1fs" % _player.phase_t
	elif _player.invuln_t > 0.0:
		utxt = "Debug 闪避中  %.1fs" % _player.invuln_t
	elif _player.glide_t > 0.0:
		utxt = "滑翔中  %.1fs  ·  空中跳 ×%d" % [_player.glide_t, _player.air_jumps]
	elif _player.phase_t > 0.0:
		utxt = "鲸跃穿障中  %.1fs" % _player.phase_t
	_ui.update_ult(_player.energy / 100.0, ready, String(ud.get("name", "")), _key_name(_keys["ult"]), ud.get("color", Color("#7c9cff")) as Color, utxt)
	# 道具槽（空槽时显示当前生效的道具状态）
	var itxt: String = ""
	if _player.item_key == "":
		var parts: Array[String] = []
		if _player.boost_t > 0.0:
			parts.append("加速 %.1fs" % _player.boost_t)
		if _player.shield_charges > 0:
			parts.append(("分身 ×%d" if _player.shield_kind == "branch" else "护盾 ×%d") % _player.shield_charges)
		if _player.magnet_t > 0.0:
			parts.append("磁铁 %.1fs" % _player.magnet_t)
		if _player.mount_t > 0.0:
			parts.append("坐骑 %.1fs" % _player.mount_t)
		if _player.debuff_slow_t > 0.0:
			parts.append("被限流 %.1fs" % _player.debuff_slow_t)
		if _player.glitch_t > 0.0:
			parts.append("幻觉干扰 %.1fs" % _player.glitch_t)
		itxt = " · ".join(parts)
	_ui.update_item(_player.item_key, itxt)

# ---------------------------------------------------------------- AI 决策：避障、超车变道、平滑走位

func _ai_think_all(dt: float, clock: float) -> void:
	for rv: Runner in _rivals:
		_ai_think(rv, dt, clock)

func _obs_blocks_lane(o: Dictionary, l: int) -> bool:
	if o.has("lanes"):
		return (o["lanes"] as Array).has(l)
	return int(o["lane"]) == l

## 岔路隔墙判定：仅存在于车道 0 与 1 之间（x=-1.2）；隔墙区间内禁止跨 0↔1 变道。
func _path_divider_blocked(r: Runner, from_l: int, to_l: int) -> bool:
	var a: int = mini(from_l, to_l)
	var b: int = maxi(from_l, to_l)
	if not (a <= 0 and b >= 1):
		return false
	for o: Dictionary in _track.obstacles:
		if String(o["type"]) != "divider" or bool(o.get("cleared", false)):
			continue
		var od: float = float(o["d"])
		var hd: float = float(o.get("half_d", 10.5))
		if od - hd > r.d + 8.0 or od + hd < r.d - 1.2:
			continue
		return true
	return false

func _diff_speed() -> float:
	if _difficulty <= 0:
		return 0.955
	if _difficulty >= 2:
		return 1.032
	return 1.0

func _diff_skill() -> float:
	if _difficulty <= 0:
		return 0.90
	if _difficulty >= 2:
		return 1.10
	return 1.0

func _diff_band() -> float:
	if _difficulty <= 0:
		return 0.55
	if _difficulty >= 2:
		return 1.15
	return 1.0

func _diff_item_rate() -> float:
	if _difficulty <= 0:
		return 1.0
	if _difficulty >= 2:
		return 1.55
	return 1.25

func _ai_lane_clearance(rv: Runner, l: int, horizon: float) -> float:
	# 目标车道「净空」：到最近障碍的距离；若该车道身侧/刚超过 4.5m 内有障碍（rel<0.45）则视为占道（返回 0）
	var gap: float = 999.0
	for o: Dictionary in _track.obstacles:
		if bool(o.get("cleared", false)) or not _obs_blocks_lane(o, l):
			continue
		var rel: float = float(o["d"]) - rv.d
		if rel <= -4.5:
			continue
		if rel < 0.45:
			return 0.0
		if rel > horizon:
			continue
		if rel < gap:
			gap = rel
	return gap

func _runner_ahead_block(rv: Runner, x_center: float, horizon: float) -> bool:
	for o: Runner in _all_runners:
		if o == rv or o == null:
			continue
		var dd: float = o.d - rv.d
		if dd < 0.6 or dd > horizon:
			continue
		if absf(o.x - x_center) < 0.62:
			return true
	return false

func _ai_try_ultimate(rv: Runner) -> bool:
	var gap: float = _ai_lane_clearance(rv, rv.lane, 12.0)
	var ok: bool = false
	match rv.ult_key:
		"debug":
			ok = gap < 7.0
		"branch":
			ok = gap < 7.5
		"leap":
			ok = gap > 2.4 and gap < 6.2 and rv.can_jump()
		"star":
			ok = gap < 6.5
		"overdrive":
			ok = gap > 9.5
		"phase":
			ok = gap < 4.5
	if not ok:
		return false
	return _use_ultimate(rv)

func _ai_think(rv: Runner, dt: float, clock: float) -> void:
	if not rv.racing or rv.finished:
		return
	# 目标速度：章节极速 × 角色属性 × 个体噪声 × 摆动 × 橡皮筋（按难度缩放）× 难度速度系数
	var progress: float = clampf(rv.d / RACE_LEN, 0.0, 1.0)
	var cap: float = lerpf(Runner.BASE_SPEED, Runner.TOP_SPEED, progress) * float(rv.roster["speed"]) * rv._ai_speed_noise * _diff_speed()
	cap *= 1.0 + 0.028 * sin(rv._ai_wobble_phase + clock * 0.85)
	var diff: float = rv.d - _player.d
	var band: float = 1.0
	if diff > 26.0:
		band = 0.93
	elif diff > 11.0:
		band = 0.975
	elif diff < -26.0:
		band = 1.075
	elif diff < -11.0:
		band = 1.03
	band = 1.0 + (band - 1.0) * _diff_band()
	rv._ai_target_speed = cap * band
	# 幻觉干扰：AI 也会手忙脚乱（随机漂移 + 降速）
	if rv.glitch_t > 0.0:
		rv._ai_target_speed *= 0.72
		if rv._rng.randf() < dt * 1.6:
			rv.move_lane(1 if rv._rng.randf() < 0.5 else -1)
		return
	# 道具使用：AI 也抢道具箱、按自己的节奏释放
	if rv.item_key != "":
		rv._ai_item_t -= dt
		if rv._ai_item_t <= 0.0:
			_use_item(rv)
			rv._ai_item_t = rv._rng.randf_range(1.0, 2.4) / _diff_item_rate()
	if rv.move_state != Runner.MoveState.NORMAL:
		return
	# 专属大招：能量满 100 时按角色与路况释放
	if rv.energy >= 100.0 and _ai_try_ultimate(rv):
		return
	var horizon: float = 26.0
	# ---- 当前车道最近障碍
	var next_o: Dictionary = {}
	var next_gap: float = _ai_lane_clearance(rv, rv.lane, horizon)
	if next_gap <= horizon:
		for o: Dictionary in _track.obstacles:
			if bool(o.get("cleared", false)) or not _obs_blocks_lane(o, rv.lane):
				continue
			var rel: float = float(o["d"]) - rv.d
			if rel < 0.45 or rel > horizon:
				continue
			if absf(float(o["d"]) - (rv.d + next_gap)) < 0.6:
				next_o = o
				break
	var handled: bool = false
	if not next_o.is_empty():
		var uid: int = int(next_o["uid"])
		if rv._ai_decided_uid != uid:
			rv._ai_decided_uid = uid
			rv._ai_plan_ok = rv._rng.randf() < clampf(rv._ai_skill * _diff_skill(), 0.5, 0.985)
		var typ: String = String(next_o["type"])
		# 低栏跳、限高门滑（技能判定通过才做；失败则按「绕行」处理）；mover 移动高墙只能绕
		if rv._ai_plan_ok:
			if typ == "low":
				if next_gap > 2.9 and next_gap < 5.4 and rv.can_jump():
					rv.jump()
					return
			elif typ == "high":
				if next_gap > 1.05 and next_gap < 3.4 and rv.can_slide():
					rv.slide()
					return
		var need: bool = typ == "block" or typ == "mover" or (not rv._ai_plan_ok) \
			or (typ == "low" and next_gap < 2.9) or (typ == "high" and next_gap < 1.0)
		if need:
			handled = _ai_pick_lane_and_move(rv, next_gap, horizon)
			if not handled and next_gap < 14.0:
				# 目标车道暂时被占 / 来不及并线：提前收油让步，留出空档再变道，不硬撞
				rv._ai_target_speed *= lerpf(0.55, 1.0, clampf((next_gap - 5.0) / 9.0, 0.0, 1.0))
	# ---- 超车：本车道前方有人且正在接近 → 平滑变道绕过去（避免追尾）
	if not handled and rv.move_state == Runner.MoveState.NORMAL and next_gap > 5.0:
		for o2: Runner in _all_runners:
			if o2 == rv or o2 == null or o2.finished:
				continue
			var dd: float = o2.d - rv.d
			if dd < 1.2 or dd > 7.0:
				continue
			if absf(o2.x - rv.x) > 0.85:
				continue
			var closing: float = (rv.move_speed + rv.vd) - (o2.move_speed + o2.vd)
			if closing > 0.4:
				if _ai_try_lane_change(rv, dd, 20.0, o2):
					handled = true
				break
	# ---- 偶尔的巡航换道（当前与目标车道都足够空、隔墙放行、且无跑者）
	if not handled and next_gap > 13.0:
		rv._ai_lane_timer -= dt
		if rv._ai_lane_timer <= 0.0:
			rv._ai_lane_timer = rv._rng.randf_range(3.6, 7.2)
			var dirs: Array[int] = [1, -1]
			if rv._rng.randf() < 0.5:
				dirs = [-1, 1]
			for dr: int in dirs:
				var nl: int = rv.lane + dr
				if nl < 0 or nl > 2:
					continue
				if _path_divider_blocked(rv, rv.lane, nl):
					continue
				if _ai_lane_clearance(rv, nl, 20.0) > 19.0 and not _runner_ahead_block(rv, Runner.LANE_X[nl], 7.0):
					rv.move_lane(dr)
					break

## 避障选道：在 3 条车道里挑净空最大的车道并朝它平滑变道。
## 允许「借道连跳」：中间车道净空足够完成一次变道（> 7.5m）即可先切过去、下一 tick 再切向最终车道。
func _ai_pick_lane_and_move(rv: Runner, threat_gap: float, horizon: float) -> bool:
	var clr: Array[float] = [
		_ai_lane_clearance(rv, 0, horizon),
		_ai_lane_clearance(rv, 1, horizon),
		_ai_lane_clearance(rv, 2, horizon),
	]
	clr[rv.lane] = minf(clr[rv.lane], threat_gap)
	var best_l: int = rv.lane
	var best_c: float = clr[rv.lane]
	for l: int in 3:
		if l == rv.lane:
			continue
		if _path_divider_blocked(rv, rv.lane, l):
			continue
		if clr[l] > best_c + 2.5 and clr[l] > 6.5:
			best_c = clr[l]
			best_l = l
	if best_l == rv.lane:
		return false
	var dir: int = 1 if best_l > rv.lane else -1
	var nl: int = rv.lane + dir
	if _path_divider_blocked(rv, rv.lane, nl):
		return false
	var need_clr: float = 4.2 if nl == best_l else 7.5
	if clr[nl] <= need_clr:
		return false
	# 目标车道前方有跑者：距离还充裕（>9.5m）时先让行/减速等空档；迫近时才强行并线（由碰撞系统处理擦碰）
	if _runner_ahead_block(rv, Runner.LANE_X[nl], 4.5) and threat_gap > 9.5:
		return false
	rv.move_lane(dir)
	return true

## 超车/侧向绕行用的单步变道：相邻车道净空须大于威胁距离，且目标位置附近没有别的跑者。
func _ai_try_lane_change(rv: Runner, threat_gap: float, horizon: float, avoid_runner: Runner = null) -> bool:
	var best_dir: int = 0
	var best_score: float = -1.0
	# 超车变道只并入净空 ≥12m 的车道，避免刚并过去就贴脸障碍
	var need: float = maxf(12.0, threat_gap + 2.2)
	for dr: int in [1, -1]:
		var nl: int = rv.lane + dr
		if nl < 0 or nl > 2:
			continue
		if _path_divider_blocked(rv, rv.lane, nl):
			continue
		var clr: float = _ai_lane_clearance(rv, nl, horizon)
		if clr < need:
			continue
		if _runner_ahead_block(rv, Runner.LANE_X[nl], 5.0):
			continue
		if avoid_runner != null and avoid_runner.d - rv.d > -1.5 and avoid_runner.d - rv.d < 6.0 and absf(avoid_runner.x - Runner.LANE_X[nl]) < 1.15:
			continue
		if clr > best_score:
			best_score = clr
			best_dir = dr
	if best_dir != 0:
		rv.move_lane(best_dir)
		return true
	return false

# ---------------------------------------------------------------- 自动试玩（开发 / 自测用）

func _autopilot_step(_dt: float) -> void:
	if not _autopilot or _player == null or not _player.racing or _player.finished:
		return
	var p: Runner = _player
	# 自动试玩也会用道具和大招（用于覆盖 道具乱斗 / 大招 的整条链路）
	if p.item_key != "" and p.move_state == Runner.MoveState.NORMAL:
		_use_item(p)
	if p.energy >= 100.0 and p.move_state == Runner.MoveState.NORMAL:
		_use_ultimate(p)
	if p.move_state == Runner.MoveState.HIT or p.move_state == Runner.MoveState.OUT_OF_CONTROL:
		return
	var horizon: float = 27.0
	var lane_cost: Array[float] = [0.0, 0.0, 0.0]
	var lane_hot: Array[bool] = [false, false, false]
	var next_in_lane: Array[float] = [999.0, 999.0, 999.0]
	var rows: Dictionary = {}
	for o: Dictionary in _track.obstacles:
		if bool(o["cleared"]) or String(o["type"]) == "divider":
			continue
		var od: float = float(o["d"])
		var rel: float = od - p.d
		if rel < -1.2 or rel > horizon:
			continue
		var tlanes: Array = (o["lanes"] as Array) if o.has("lanes") else [int(o["lane"])]
		for lnv: Variant in tlanes:
			var ln: int = int(lnv)
			if rel < 0.2:
				lane_hot[ln] = true
				lane_cost[ln] += 26.0
				continue
			if rel <= 4.5:
				lane_hot[ln] = true
			if od < next_in_lane[ln]:
				next_in_lane[ln] = od
			lane_cost[ln] += horizon + 1.0 - rel + (4.0 if String(o["type"]) == "mover" else 0.0)
			var key: int = int(round(od))
			var rr: Dictionary = rows.get(key, {"n": 0, "types": []})
			rr["n"] = int(rr["n"]) + 1
			(rr["types"] as Array).append(String(o["type"]))
			rows[key] = rr
	# 全宽障碍行
	var full_low_d: float = 999.0
	var full_high_d: float = 999.0
	for key: int in rows.keys():
		var rr2: Dictionary = rows[key] as Dictionary
		var types: Array = rr2["types"] as Array
		if int(rr2["n"]) >= 3 and not types.has("block") and not types.has("mover"):
			if types.has("high"):
				full_high_d = minf(full_high_d, float(key))
			elif types.has("low"):
				full_low_d = minf(full_low_d, float(key))
	# 1) 全宽限高门 → 滑铲
	var dist_high: float = full_high_d - p.d
	if dist_high > 1.15 and dist_high < 2.9 and not p.is_sliding() and p.can_slide():
		p.slide()
		return
	# 2) 全宽跨栏 → 起跳
	var dist_low: float = full_low_d - p.d
	if dist_low > 3.0 and dist_low < 4.3 and p.can_jump():
		p.jump()
		return
	# 3) 选择未来 27m 内代价最低、且路径上没有「烫手车道」/ 岔路隔墙的车道
	var target_lane: int = p.lane
	var best_cost: float = lane_cost[p.lane] - 0.01
	for l: int in 3:
		if l == p.lane:
			continue
		if _path_divider_blocked(p, p.lane, l):
			continue
		var ok: bool = true
		var step_dir: int = 1 if l > p.lane else -1
		var k: int = p.lane + step_dir
		while true:
			if lane_hot[k]:
				ok = false
				break
			if k == l:
				break
			k += step_dir
		if ok and lane_cost[l] < best_cost:
			best_cost = lane_cost[l]
			target_lane = l
	if target_lane != p.lane:
		p.move_lane(1 if target_lane > p.lane else -1)
		return
	# 4) 本车道单个障碍：该跳就跳，该铲就铲
	var my_gap2: float = next_in_lane[p.lane] - p.d
	var hit_type: String = ""
	for o2: Dictionary in _track.obstacles:
		if bool(o2["cleared"]) or not _obs_blocks_lane(o2, p.lane):
			continue
		if absf(float(o2["d"]) - next_in_lane[p.lane]) < 0.01:
			hit_type = String(o2["type"])
			break
	if hit_type == "low" and my_gap2 > 3.0 and my_gap2 < 4.3 and p.can_jump():
		p.jump()
	elif hit_type == "high" and my_gap2 > 1.15 and my_gap2 < 2.9 and not p.is_sliding() and p.can_slide():
		p.slide()

# ---------------------------------------------------------------- 展厅背景 / 记录 / 分段主题（美观扩展）

## 选角展厅背景：远处巨月 + 柔光晕 + 双倾斜星环 + 漂浮星尘（冷紫 / 暖金）。
func _build_showroom_backdrop() -> void:
	var moon_mat := StandardMaterial3D.new()
	moon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	moon_mat.albedo_color = Color("#c9bdff")
	var moon_mesh := SphereMesh.new()
	moon_mesh.radius = 2.15
	moon_mesh.height = 4.3
	moon_mesh.radial_segments = 48
	moon_mesh.rings = 24
	var moon := MeshInstance3D.new()
	moon.mesh = moon_mesh
	moon.material_override = moon_mat
	moon.position = Vector3(0.35, 2.2, -13.8)
	moon.scale = Vector3(0.95, 0.95, 0.30)
	moon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_showroom.add_child(moon)
	var halo_mat := StandardMaterial3D.new()
	halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	halo_mat.albedo_texture = Vfx.soft_texture()
	halo_mat.albedo_color = Color(0.52, 0.44, 0.95, 0.40)
	halo_mat.disable_receive_shadows = true
	var halo_q := QuadMesh.new()
	halo_q.size = Vector2(8.6, 8.6)
	halo_q.material = halo_mat
	var halo := MeshInstance3D.new()
	halo.mesh = halo_q
	halo.position = Vector3(0.35, 2.2, -15.0)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_showroom.add_child(halo)
	var ring_defs: Array = [
		[3.65, 3.76, Color("#b89cff"), 1.3, Vector3(76.0, 0.0, -19.0), -13.6],
		[4.65, 4.73, Color("#67d9ff"), 1.0, Vector3(104.0, 0.0, 22.0), -13.3],
	]
	for rd: Array in ring_defs:
		var tm := TorusMesh.new()
		tm.inner_radius = float(rd[0])
		tm.outer_radius = float(rd[1])
		tm.rings = 96
		tm.ring_segments = 6
		var rmi := MeshInstance3D.new()
		rmi.mesh = tm
		rmi.material_override = AiCharacters.neon(rd[2] as Color, float(rd[3]))
		rmi.rotation_degrees = rd[4] as Vector3
		rmi.position = Vector3(0.35, 2.2, float(rd[5]))
		rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_showroom.add_child(rmi)
	_showroom.add_child(_make_dust(46, Color("#b9c8ff"), Vector3(7.4, 2.1, 3.0), Vector3(0.0, 2.25, -0.9), 7.5, 0.05, 0.16))
	_showroom.add_child(_make_dust(22, Color("#ffe3a3"), Vector3(6.8, 1.8, 3.2), Vector3(0.0, 2.05, -1.2), 6.5, 0.05, 0.13))

## 漂浮星尘粒子（加色柔光点，循环飘散）。
func _make_dust(amount: int, color: Color, extents: Vector3, pos: Vector3, life: float, s_min: float, s_max: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = extents
	p.position = pos
	p.direction = Vector3(0.0, 0.0, 0.0)
	p.spread = 80.0
	p.gravity = Vector3(0.0, 0.09, 0.0)
	p.initial_velocity_min = 0.04
	p.initial_velocity_max = 0.26
	p.scale_amount_min = s_min
	p.scale_amount_max = s_max
	p.angle_min = 0.0
	p.angle_max = 360.0
	p.angular_velocity_min = -22.0
	p.angular_velocity_max = 22.0
	p.color = color
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.22, 0.72, 1.0])
	ramp.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.7), Color(1, 1, 1, 0.0)])
	p.color_ramp = ramp
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_texture = Vfx.soft_texture()
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1, 1, 1, 1)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_receive_shadows = true
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 1.0)
	q.material = mat
	p.mesh = q
	return p

## 个人最佳成绩持久化：user://parkour_records.cfg
## 分节：角色 id（best_time / best_score / best_place / races / wins / style_best / skin / ghost…）、
##       daily:YYYYMMDD（每日最佳 + 幽灵）、meta（成就解锁表）。
func _load_records() -> void:
	_records = {}
	_unlocked_ach = {}
	var cfg := ConfigFile.new()
	if cfg.load(RECORDS_PATH) != OK:
		return
	for id: String in cfg.get_sections():
		if id == "meta":
			var av: Variant = cfg.get_value("meta", "achievements", {})
			if av is Dictionary:
				_unlocked_ach = (av as Dictionary).duplicate()
			continue
		var d: Dictionary = {
			"best_time": float(cfg.get_value(id, "best_time", 0.0)),
			"best_score": int(cfg.get_value(id, "best_score", 0)),
			"best_place": int(cfg.get_value(id, "best_place", 0)),
			"races": int(cfg.get_value(id, "races", 0)),
		}
		if cfg.has_section_key(id, "wins"):
			d["wins"] = int(cfg.get_value(id, "wins", 0))
		if cfg.has_section_key(id, "style_best"):
			d["style_best"] = int(cfg.get_value(id, "style_best", 0))
		if cfg.has_section_key(id, "skin"):
			d["skin"] = int(cfg.get_value(id, "skin", 0))
		if cfg.has_section_key(id, "ghost"):
			var gv: Variant = cfg.get_value(id, "ghost", PackedFloat32Array())
			if gv is PackedFloat32Array:
				d["ghost"] = gv
		if cfg.has_section_key(id, "ghost_time"):
			d["ghost_time"] = float(cfg.get_value(id, "ghost_time", 0.0))
		if cfg.has_section_key(id, "ghost_char"):
			d["ghost_char"] = String(cfg.get_value(id, "ghost_char", ""))
		_records[id] = d

func _save_records() -> void:
	var cfg := ConfigFile.new()
	for id: String in _records.keys():
		var r: Dictionary = _records[id] as Dictionary
		cfg.set_value(id, "best_time", float(r.get("best_time", 0.0)))
		cfg.set_value(id, "best_score", int(r.get("best_score", 0)))
		cfg.set_value(id, "best_place", int(r.get("best_place", 0)))
		cfg.set_value(id, "races", int(r.get("races", 0)))
		if r.has("wins"):
			cfg.set_value(id, "wins", int(r["wins"]))
		if r.has("style_best"):
			cfg.set_value(id, "style_best", int(r["style_best"]))
		if r.has("skin"):
			cfg.set_value(id, "skin", int(r["skin"]))
		if r.has("ghost"):
			cfg.set_value(id, "ghost", r["ghost"])
		if r.has("ghost_time"):
			cfg.set_value(id, "ghost_time", float(r["ghost_time"]))
		if r.has("ghost_char"):
			cfg.set_value(id, "ghost_char", String(r["ghost_char"]))
	cfg.set_value("meta", "achievements", _unlocked_ach)
	cfg.save(RECORDS_PATH)

## 当前模式的纪录键：角色 id；每日挑战是 daily:YYYYMMDD；联盟杯不写个人最佳。
func _today_key() -> String:
	var dt: Dictionary = Time.get_date_dict_from_system()
	return "%04d%02d%02d" % [int(dt["year"]), int(dt["month"]), int(dt["day"])]

func _daily_seed() -> int:
	var dt: Dictionary = Time.get_date_dict_from_system()
	return int(dt["year"]) * 10000 + int(dt["month"]) * 100 + int(dt["day"]) + 2026

func _active_record_key() -> String:
	if _mode == "daily":
		return "daily:" + _today_key()
	return String(AiCharacters.get_roster(selected_index)["id"])

## 当前角色已解锁的最高皮肤（胜场门槛：经典 0 / 霓虹 1 / 暮色 3）。
func _skin_of(id: String) -> int:
	var r: Dictionary = _records.get(id, {}) as Dictionary
	var wins: int = int(r.get("wins", 0))
	var sk: int = clampi(int(r.get("skin", 0)), 0, 2)
	while sk > 0 and wins < Items.SKIN_REQ[sk]:
		sk -= 1
	return sk

func _refresh_select_best() -> void:
	if _ui == null:
		return
	var id: String = String(AiCharacters.get_roster(selected_index)["id"])
	var r: Dictionary = _records.get(id, {}) as Dictionary
	if r.is_empty() or float(r.get("best_time", 0.0)) <= 0.0:
		_ui.set_best(-1.0, 0, 0)
	else:
		_ui.set_best(float(r.get("best_time", -1.0)), int(r.get("best_score", 0)), int(r.get("best_place", 0)))
	_refresh_select_mode_ui()

## 冲线时结算纪录 / 幽灵 / 胜场；生成与历史最佳的对比文案（_record_text / _record_new）。
func _commit_record() -> void:
	if _player == null or _player.finish_time <= 0.0 or _mode == "practice":
		return
	var id: String = String(_player.roster["id"])
	var t: float = _player.finish_time
	var sc: int = int(round(_player.token_score))
	var prev: Dictionary = _record_prev
	var key: String = _active_record_key()
	# 每日挑战：只记当天最佳 + 今日幽灵
	if _mode == "daily":
		var had_d: bool = prev.has("best_time") and float(prev.get("best_time", 0.0)) > 0.0
		_record_new = (not had_d) or t < float(prev["best_time"]) - 0.005
		if _record_new:
			if had_d:
				_record_text = "今日新纪录！比今日最佳快 %.2f 秒（原 %s）" % [float(prev["best_time"]) - t, _fmt_time(float(prev["best_time"]))]
			else:
				_record_text = "首次完成今日挑战，已记录今日最佳！"
		else:
			_record_text = "今日最佳 %s  ·  本次 +%.2f 秒" % [_fmt_time(float(prev["best_time"])), maxf(t - float(prev["best_time"]), 0.0)]
		var cur_d: Dictionary = (_records.get(key, {}) as Dictionary).duplicate()
		if _record_new:
			cur_d["best_time"] = t
			cur_d["best_score"] = sc
			cur_d["best_place"] = 1
		if _ghost_recording and _ghost_frames.size() >= 8 and (_record_new or not cur_d.has("ghost")):
			cur_d["ghost"] = _ghost_frames
			cur_d["ghost_time"] = t
			cur_d["ghost_char"] = id
		cur_d["races"] = int(cur_d.get("races", 0)) + 1
		_records[key] = cur_d
		_save_records()
		return
	# 联盟杯：站点成绩只累加胜场 / 完赛 / 最佳技术分，不覆盖个人最佳时间与幽灵
	if _mode == "cup":
		var cc: Dictionary = (_records.get(id, {}) as Dictionary).duplicate()
		cc["races"] = int(cc.get("races", 0)) + 1
		cc["wins"] = int(cc.get("wins", 0)) + (1 if _player_place == 1 else 0)
		cc["style_best"] = maxi(int(cc.get("style_best", 0)), _style_score)
		if not cc.has("skin"):
			cc["skin"] = 0
		_records[id] = cc
		_record_new = false
		_record_text = ""
		_save_records()
		return
	# 经典竞速 / 道具乱斗 / 计时赛：个人最佳
	var had: bool = prev.has("best_time") and float(prev.get("best_time", 0.0)) > 0.0
	_record_new = (not had) or t < float(prev["best_time"]) - 0.005
	if had:
		var diff: float = t - float(prev["best_time"])
		if _record_new:
			_record_text = "新纪录！比个人最佳快 %.2f 秒（原最佳 %s）" % [-diff, _fmt_time(float(prev["best_time"]))]
		else:
			_record_text = "个人最佳 %s  ·  本次 +%.2f 秒" % [_fmt_time(float(prev["best_time"])), maxf(diff, 0.0)]
	else:
		_record_text = "首次完赛，已记录个人最佳！"
	var cur: Dictionary = (_records.get(id, {}) as Dictionary).duplicate()
	cur["best_time"] = minf(float(cur.get("best_time", 99999.0)), t)
	cur["best_score"] = maxi(int(cur.get("best_score", 0)), sc)
	cur["best_place"] = mini(int(cur.get("best_place", 99)), _player_place if _player_place > 0 else 99)
	cur["races"] = int(cur.get("races", 0)) + 1
	var rivals_n: int = int((Items.MODE_INFO.get(_mode, {}) as Dictionary).get("rivals", 0))
	cur["wins"] = int(cur.get("wins", 0)) + (1 if (_player_place == 1 and rivals_n > 0) else 0)
	cur["style_best"] = maxi(int(cur.get("style_best", 0)), _style_score)
	if not cur.has("skin"):
		cur["skin"] = 0
	if _ghost_recording and _ghost_frames.size() >= 8 and (_record_new or not cur.has("ghost")):
		cur["ghost"] = _ghost_frames
		cur["ghost_time"] = t
		cur["ghost_char"] = id
	_records[id] = cur
	_save_records()

## 按分段主题平滑过渡雾色与环境光（instant=true 立即切，用于进入选角/开局重置）。
func _apply_theme_env(sec: int, instant: bool, dt: float = 0.0) -> void:
	if _env == null:
		return
	var th: Dictionary = RaceTrack.THEMES[clampi(sec, 0, RaceTrack.THEMES.size() - 1)]
	var k: float = 1.0 if instant else (1.0 - exp(-dt * 1.8))
	_env.fog_light_color = _env.fog_light_color.lerp(th["fog"] as Color, k)
	_env.ambient_light_color = _env.ambient_light_color.lerp(th["ambient"] as Color, k)

func _announce_section(sec: int) -> void:
	var th: Dictionary = RaceTrack.THEMES[clampi(sec, 0, RaceTrack.THEMES.size() - 1)]
	if _ui != null:
		_ui.show_banner(sec, String(th["name"]), String(th["sub"]), th["accent"] as Color)
	# 自适应 BGM：三段主题各配一首递进变奏（起跑轻快 → 紫晶加鼓 → 黄金冲刺）
	var tracks: Array[String] = ["race0", "race1", "race2"]
	if _audio != null and state == GameState.RACE:
		_audio.play_bgm(tracks[clampi(sec, 0, 2)], 0.5)
	if _dev_shots:
		print("SECTION %d %s t=%.2f" % [sec, String(th["name"]), _race_time])

## 每渲染帧：按玩家进度判断所在分段，跨段时弹横幅并平滑切换雾色/环境色。
func _update_section_visual(dist: float, dt: float) -> void:
	var sec: int = RaceTrack.section_of(dist)
	if sec != _section:
		_section = sec
		if state == GameState.RACE:
			_announce_section(sec)
	_apply_theme_env(_section, false, dt)

# ---------------------------------------------------------------- 碰撞调试开关

func _set_debug_colliders(on: bool) -> void:
	_debug_colliders = on
	if _ui != null:
		_ui.set_debug_hint(on and state != GameState.SELECT)
	if _debug_viz != null and not on:
		_debug_viz.clear()

# ---------------------------------------------------------------- 开发模式截图脚本

func _wait_seconds(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _save_shot(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = _shot_dir.path_join(file_name)
	img.save_png(path)
	print("shot: ", file_name, " ", img.get_size())

func _dev_clock() -> String:
	if _player == null:
		return "t=%.1fs" % _wall_time
	return "wall=%.1fs race=%.1fs d=%.0f fps=%d" % [_wall_time, _race_time, _player.d, int(Engine.get_frames_per_second())]

func _dev_script() -> void:
	await _wait_seconds(1.5)
	await _save_shot("00_title.png")
	# 标题页 → 图鉴 / 成就 / 玩法说明截图（再关闭）
	_on_title_option(1)
	await _wait_seconds(0.45)
	await _save_shot("00a_codex.png")
	_on_codex_click("tab", 1)
	await _wait_seconds(0.35)
	await _save_shot("00b_achievements.png")
	_on_codex_click("tab", 2)
	await _wait_seconds(0.35)
	await _save_shot("00c_howto.png")
	_on_codex_click("close", 0)
	await _wait_seconds(0.35)
	_on_title_option(0)
	await _wait_seconds(0.6)
	_apply_selection(0)
	await _wait_seconds(0.9)
	await _save_shot("01_select_claude.png")
	_apply_selection(3)
	await _wait_seconds(1.0)
	await _save_shot("02_select_gemini.png")
	_apply_selection(4)
	await _wait_seconds(0.6)
	await _save_shot("03_select_glm.png")
	if not _dev_forced_char:
		# DeepSeek 选角登场秀（A 样板）：动作中段抓帧 + 详情面板台词行（PERSONA select 日志）
		_apply_selection(2)
		await _wait_seconds(0.46)
		await _save_shot("03b_select_deepseek.png")
		print("SELECT SHOW action=%s playing=%s quote=%s" % [_select_show.last_action, str(_select_show.is_playing()), _ui._d_quote.text if _ui._d_quote != null else ""])
		await _wait_seconds(1.7)
	else:
		await _wait_seconds(0.7)
	_start_from_select()
	await _wait_seconds(0.55)
	await _save_shot("04a_countdown_ready.png")
	await _wait_seconds(0.65)
	await _save_shot("04_countdown.png")
	await _wait_seconds(2.25)
	await _save_shot("04b_go.png")
	# 人格语音字幕条：等起跑台词的字幕条出现后抓一帧（04c）
	var sub_guard: int = 0
	while (not _ui.subtitle_visible()) and sub_guard < 240:
		await get_tree().process_frame
		sub_guard += 1
	await _wait_seconds(0.12)
	await _save_shot("04c_subtitle_voice.png")
	print("SUBTITLE visible=%s text=%s guard=%d" % [str(_ui.subtitle_visible()), _ui.subtitle_text(), sub_guard])
	await _wait_seconds(1.7)
	await _save_shot("05_race_early.png")
	print("early ", _dev_clock())
	await _wait_seconds(4.3)
	await _save_shot("06_race_mid.png")
	print("mid ", _dev_clock())
	await _wait_seconds(6.3)
	await _save_shot("07_race_late.png")
	print("late ", _dev_clock())
	# 等跨入第 2 段（270m）时抓一张段名横幅
	var g_sec: int = 0
	while _section < 1 and g_sec < 6000:
		await get_tree().process_frame
		g_sec += 1
	await _wait_seconds(0.45)
	await _save_shot("07b_section_banner.png")
	var guard: int = 0
	while state != GameState.FINISH and guard < 18000:
		await get_tree().process_frame
		guard += 1
	await _wait_seconds(0.42)
	await _save_shot("08a_finish_moment.png")
	await _wait_seconds(0.62)
	await _save_shot("08b_podium.png")
	while not _result_shown and guard < 20000:
		await get_tree().process_frame
		guard += 1
	await _wait_seconds(0.7)
	await _save_shot("08_result.png")
	print("DEV SUMMARY state=", state, " place=", _player_place, " time=", _fmt_time(_player.finish_time), " record=", _record_text, " new=", _record_new, " tokens=", _player.token_count, " score=", int(round(_player.token_score)), " style=", _style_score, " max_combo=", _max_combo, " perfect=", _perfect_count, " stumbles=", _player.stumble_count, " bumps=", _bump_total, " overtakes=", _overtakes, " d=", _player.d, " guard=", guard, " ", _dev_clock())
	print("COL STATS ", _col_stats)
	for r: Runner in _all_runners:
		print("  RUNNER %-8s state=%s stumbles=%d tokens=%d bumps=%d d=%.1f x=%.2f lane=%d" % [
			String(r.roster["id"]), r.state_name(), r.stumble_count, r.token_count, 0, r.d, r.x, r.lane])
	for s: Dictionary in _standings:
		print("  #", s["place"], " ", s["name"], " ", s["time_text"])
	# 分享卡（把当前结算画面存成 PNG）
	await _save_share_card(true)
	# 回选角 → 再开一局
	_back_to_select()
	await _wait_seconds(0.8)
	await _save_shot("09_back_to_select.png")
	print("BACK-TO-SELECT state=", state, " showroom_visible=", _showroom.visible, " race_root=", _race_root)
	_start_from_select()
	await _wait_seconds(1.2)
	print("RESTART state=", state, " player=", _player != null, " d=", _player.d if _player != null else -1.0, " rivals=", _rivals.size())
	await _save_shot("10_restart.png")
	# 暂停 → 设置覆盖层 → 关闭 → 恢复
	await _wait_seconds(0.4)
	_toggle_pause()
	await _wait_seconds(0.3)
	print("PAUSE paused=", _paused, " state=", state)
	await _save_shot("17_pause.png")
	_on_pause_action("settings")
	await _wait_seconds(0.3)
	print("SETTINGS overlay=", _overlay, " rows=", _settings_rows().size())
	await _save_shot("18_settings.png")
	_close_overlay()
	await _wait_seconds(0.25)
	_on_pause_action("resume")
	await _wait_seconds(0.2)
	# 碰撞框调试开关实机截图（同旧版：先冻结时间）
	await _wait_seconds(5.2)
	Engine.time_scale = 0.0
	await get_tree().process_frame
	await _save_shot("11_race_ready.png")
	_set_debug_colliders(true)
	await get_tree().process_frame
	await _save_shot("12_debug_colliders.png")
	print("DEBUG VIZ boxes=", _debug_viz.last_box_count if _debug_viz != null else 0, " kinds=", _debug_viz.last_kind_counts if _debug_viz != null else {})
	_set_debug_colliders(false)
	Engine.time_scale = 1.0
	# 第二轮：道具乱斗自动试玩（道具箱 / 坐骑 / 大招 / 加速带 / 弹跳板 / 滑轨 / 岔路 / 世界层）
	_enter_select_mode()
	await _wait_seconds(0.5)
	_set_mode_idx(1)
	await _wait_seconds(0.6)
	await _save_shot("13_select_item_mode.png")
	_start_from_select()
	await _wait_seconds(3.3)
	await _wait_seconds(2.0)
	await _save_shot("14_item_race.png")
	await _wait_seconds(4.5)
	await _save_shot("15_item_mid.png")
	guard = 0
	while state != GameState.FINISH and guard < 18000:
		await get_tree().process_frame
		guard += 1
	while not _result_shown and guard < 20000:
		await get_tree().process_frame
		guard += 1
	await _wait_seconds(0.7)
	await _save_shot("16_item_result.png")
	print("ITEM SUMMARY place=", _player_place, " time=", _fmt_time(_player.finish_time), " style=", _style_score, " items_used=", _items_used, " ults=", _ults_used, " stumbles=", _player.stumble_count, " boxes=", _track.item_boxes.size() if _track != null else -1, " pads=", _track.pads.size() if _track != null else -1)
	for line: String in CollisionWorld.matrix_lines():
		print("COL MATRIX ", line)
	var evc: Dictionary = {}
	for he: Dictionary in _persona.history:
		var ek: String = String(he["char"]) + "/" + String(he["event"])
		evc[ek] = int(evc.get(ek, 0)) + 1
	print("PERSONA SUMMARY said=%d breakdown=%s" % [_persona.history.size(), evc])
	get_tree().quit()

# ---------------------------------------------------------------- 输入（键盘可重绑定 + 手柄 + 覆盖层 / 暂停状态机）

func _is_action_key(ke: InputEventKey, action: String) -> bool:
	var code: int = int(ke.keycode)
	if code == int(_keys.get(action, -1)):
		return true
	# 方向键 / 备用键固定保留，改键只改主键
	match action:
		"left":
			return code == KEY_LEFT
		"right":
			return code == KEY_RIGHT
		"jump":
			return code == KEY_W or code == KEY_UP
		"slide":
			return code == KEY_S or code == KEY_DOWN
	return false

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		var jb: InputEventJoypadButton = event as InputEventJoypadButton
		if jb.pressed:
			_handle_pad(jb.button_index)
		return
	if event is InputEventJoypadMotion:
		var jm: InputEventJoypadMotion = event as InputEventJoypadMotion
		if absf(jm.axis_value) > 0.6 and _overlay == "" and _rebind_action == "" and not _paused:
			var jd: int = 1 if jm.axis_value > 0.0 else -1
			if jm.axis == JOY_AXIS_LEFT_X:
				if state == GameState.SELECT:
					_step_selection(jd)
				elif state == GameState.RACE and _player != null and not _player.finished:
					_player_do_lane(jd)
		return
	if not (event is InputEventKey):
		return
	var ke: InputEventKey = event as InputEventKey
	if not ke.pressed or ke.echo:
		return
	var code: int = ke.keycode
	# F3：碰撞框调试开关（所有状态可用）
	if code == KEY_F3:
		_set_debug_colliders(not _debug_colliders)
		return
	# 0) 改键捕获
	if _rebind_action != "":
		if code == KEY_ESCAPE:
			_finish_rebind(-1)
		else:
			_finish_rebind(code)
		return
	# 1) 覆盖层（设置 / 图鉴）优先
	if _overlay == "settings":
		_settings_key(code)
		return
	if _overlay == "codex":
		_codex_key(code)
		return
	# 2) 暂停菜单
	if _paused:
		_pause_key(code)
		return
	# 3) 各状态
	match state:
		GameState.TITLE:
			if code == KEY_UP or code == KEY_W or code == KEY_LEFT or code == KEY_A:
				_title_move(-1)
			elif code == KEY_DOWN or code == KEY_S or code == KEY_RIGHT or code == KEY_D:
				_title_move(1)
			elif code == KEY_ENTER or code == KEY_KP_ENTER or code == KEY_SPACE:
				_title_activate()
			elif code == KEY_ESCAPE:
				get_tree().quit()
		GameState.SELECT:
			if _is_action_key(ke, "left"):
				_step_selection(-1)
			elif _is_action_key(ke, "right"):
				_step_selection(1)
			elif code == KEY_ENTER or code == KEY_KP_ENTER:
				_start_from_select()
			elif code == KEY_TAB:
				_cycle_mode(-1 if ke.shift_pressed else 1)
			elif code >= KEY_1 and code <= KEY_6:
				_set_mode_idx(code - KEY_1)
			elif code == KEY_F:
				_on_difficulty_pick((_difficulty + 1) % 3)
			elif code == KEY_C:
				_cycle_skin()
			elif code == KEY_V:
				_select_replay(true)
			elif code == KEY_H:
				_on_title_option(1)
			elif code == KEY_ESCAPE:
				_enter_title_mode()
		GameState.COUNTDOWN:
			if code == KEY_ESCAPE:
				_toggle_pause()
		GameState.RACE:
			if code == KEY_ESCAPE:
				_toggle_pause()
			elif _is_action_key(ke, "left"):
				_player_do_lane(-1)
			elif _is_action_key(ke, "right"):
				_player_do_lane(1)
			elif _is_action_key(ke, "jump"):
				_player_do_jump()
			elif _is_action_key(ke, "slide"):
				_player_do_slide()
			elif code == int(_keys.get("item", KEY_E)) or code == KEY_E:
				_player_do_item()
			elif code == int(_keys.get("ult", KEY_Q)) or code == KEY_Q:
				_player_do_ult()
		GameState.FINISH:
			if not _result_shown:
				return
			if code == KEY_ENTER or code == KEY_KP_ENTER:
				_restart_race()
			elif code == KEY_ESCAPE:
				_back_to_select()
			elif code == KEY_S:
				_save_share_card()
		_:
			pass

func _handle_pad(btn: int) -> void:
	if _overlay == "codex":
		if btn == JOY_BUTTON_B or btn == JOY_BUTTON_START:
			_close_overlay()
		elif btn == JOY_BUTTON_LEFT_SHOULDER:
			_codex_tab = (_codex_tab + 2) % 3
			_ui.show_codex(_codex_data())
		elif btn == JOY_BUTTON_RIGHT_SHOULDER:
			_codex_tab = (_codex_tab + 1) % 3
			_ui.show_codex(_codex_data())
		return
	if _overlay == "settings":
		if btn == JOY_BUTTON_B or btn == JOY_BUTTON_START:
			_close_overlay()
		elif btn == JOY_BUTTON_DPAD_UP:
			_settings_move(-1)
		elif btn == JOY_BUTTON_DPAD_DOWN:
			_settings_move(1)
		elif btn == JOY_BUTTON_DPAD_LEFT:
			_on_setting_adjust(String((_settings_rows()[_settings_row] as Dictionary)["key"]), -1)
		elif btn == JOY_BUTTON_DPAD_RIGHT or btn == JOY_BUTTON_A:
			_on_setting_adjust(String((_settings_rows()[_settings_row] as Dictionary)["key"]), 1)
		return
	if _paused:
		if btn == JOY_BUTTON_START or btn == JOY_BUTTON_B:
			_on_pause_action("resume")
		elif btn == JOY_BUTTON_DPAD_UP:
			_pause_move(-1)
		elif btn == JOY_BUTTON_DPAD_DOWN:
			_pause_move(1)
		elif btn == JOY_BUTTON_A:
			_pause_activate()
		return
	match state:
		GameState.TITLE:
			if btn == JOY_BUTTON_DPAD_UP:
				_title_move(-1)
			elif btn == JOY_BUTTON_DPAD_DOWN:
				_title_move(1)
			elif btn == JOY_BUTTON_A or btn == JOY_BUTTON_START:
				_title_activate()
		GameState.SELECT:
			if btn == JOY_BUTTON_DPAD_LEFT or btn == JOY_BUTTON_LEFT_SHOULDER:
				_step_selection(-1)
			elif btn == JOY_BUTTON_DPAD_RIGHT or btn == JOY_BUTTON_RIGHT_SHOULDER:
				_step_selection(1)
			elif btn == JOY_BUTTON_A:
				_start_from_select()
			elif btn == JOY_BUTTON_Y:
				_cycle_mode(1)
			elif btn == JOY_BUTTON_X:
				_cycle_skin()
			elif btn == JOY_BUTTON_START:
				_on_difficulty_pick((_difficulty + 1) % 3)
			elif btn == JOY_BUTTON_B:
				_enter_title_mode()
		GameState.COUNTDOWN:
			if btn == JOY_BUTTON_START:
				_toggle_pause()
		GameState.RACE:
			if btn == JOY_BUTTON_LEFT_SHOULDER or btn == JOY_BUTTON_DPAD_LEFT:
				_player_do_lane(-1)
			elif btn == JOY_BUTTON_RIGHT_SHOULDER or btn == JOY_BUTTON_DPAD_RIGHT:
				_player_do_lane(1)
			elif btn == JOY_BUTTON_A or btn == JOY_BUTTON_DPAD_UP:
				_player_do_jump()
			elif btn == JOY_BUTTON_B or btn == JOY_BUTTON_DPAD_DOWN:
				_player_do_slide()
			elif btn == JOY_BUTTON_X:
				_player_do_item()
			elif btn == JOY_BUTTON_Y:
				_player_do_ult()
			elif btn == JOY_BUTTON_START:
				_toggle_pause()
		GameState.FINISH:
			if not _result_shown:
				return
			if btn == JOY_BUTTON_A or btn == JOY_BUTTON_START:
				_restart_race()
			elif btn == JOY_BUTTON_B:
				_back_to_select()

func _player_do_lane(dir: int) -> void:
	if _player == null or _paused:
		return
	if _player.glitch_t > 0.0:
		dir = -dir      # 被幻觉干扰：左右反向
	_player.move_lane(dir)

func _player_do_jump() -> void:
	if _player != null and not _paused:
		_player.jump()

func _player_do_slide() -> void:
	if _player != null and not _paused:
		_player.slide()

func _player_do_item() -> void:
	if _player != null and not _paused:
		_use_item(_player)

func _player_do_ult() -> void:
	if _player != null and not _paused:
		if not _use_ultimate(_player):
			# 能量不够按大招：人格语音「能量还没吃够」提示（有冷却，不会连发）
			if state == GameState.RACE and _player.racing and not _player.finished and _player.energy < 100.0:
				_say_race(_player, "ult_deny")

# ---------------------------------------------------------------- 设置 / 标题 / 暂停 / 图鉴 交互

func _clear_overlays() -> void:
	_overlay = ""
	_rebind_action = ""
	if _ui != null:
		_ui.hide_settings()
		_ui.hide_codex()

func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	for k: String in ["master", "music", "sfx", "voice"]:
		_set_v[k] = clampf(float(cfg.get_value("audio", k, _set_v[k])), 0.0, 1.0)
	_set_v["quality"] = clampi(int(cfg.get_value("video", "quality", _set_v["quality"])), 0, 2)
	_set_v["fullscreen"] = bool(cfg.get_value("video", "fullscreen", _set_v["fullscreen"]))
	_set_v["difficulty"] = clampi(int(cfg.get_value("game", "difficulty", _set_v["difficulty"])), 0, 2)
	_set_v["subtitles"] = bool(cfg.get_value("game", "subtitles", _set_v["subtitles"]))
	for a: Array in KEY_ACTION_ORDER:
		var key: String = String(a[0])
		_keys[key] = int(cfg.get_value("keys", key, _keys[key]))

func _save_settings() -> void:
	var cfg := ConfigFile.new()
	for k: String in ["master", "music", "sfx", "voice"]:
		cfg.set_value("audio", k, float(_set_v[k]))
	cfg.set_value("video", "quality", int(_set_v["quality"]))
	cfg.set_value("video", "fullscreen", bool(_set_v["fullscreen"]))
	cfg.set_value("game", "difficulty", int(_difficulty))
	cfg.set_value("game", "subtitles", bool(_set_v.get("subtitles", true)))
	for a: Array in KEY_ACTION_ORDER:
		var key: String = String(a[0])
		cfg.set_value("keys", key, int(_keys[key]))
	cfg.save(SETTINGS_PATH)

func _apply_settings() -> void:
	if _audio != null:
		_audio.apply_volumes(float(_set_v["master"]), float(_set_v["music"]), float(_set_v["sfx"]), float(_set_v["voice"]))
	if _ui != null:
		_ui.set_subtitles_enabled(bool(_set_v.get("subtitles", true)))
	_apply_quality()
	if DisplayServer.get_name() != "headless":
		var want_fs: bool = bool(_set_v.get("fullscreen", false))
		var wm: int = DisplayServer.window_get_mode()
		var is_fs: bool = wm == DisplayServer.WINDOW_MODE_FULLSCREEN or wm == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
		if want_fs != is_fs:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if want_fs else DisplayServer.WINDOW_MODE_WINDOWED)

func _apply_quality() -> void:
	var q: int = clampi(int(_set_v.get("quality", 1)), 0, 2)
	if DisplayServer.get_name() != "headless":
		match q:
			0:
				get_viewport().msaa_3d = Viewport.MSAA_DISABLED
			1:
				get_viewport().msaa_3d = Viewport.MSAA_2X
			_:
				get_viewport().msaa_3d = Viewport.MSAA_4X
	if _env != null:
		_env.glow_enabled = q >= 1
		if state == GameState.TITLE or state == GameState.SELECT:
			_env.ssr_enabled = q >= 1
	if _sun != null:
		_sun.shadow_enabled = q >= 1

func _key_name(code: int) -> String:
	var s: String = OS.get_keycode_string(code)
	match s:
		"Space":
			return "空格"
		"Left":
			return "←"
		"Right":
			return "→"
		"Up":
			return "↑"
		"Down":
			return "↓"
		"Enter":
			return "回车"
		"Escape":
			return "Esc"
		"Tab":
			return "Tab"
	if s == "":
		return "键%d" % code
	return s

func _settings_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	rows.append({"key": "master", "label": "主音量", "value": "%d%%" % int(round(float(_set_v["master"]) * 100.0))})
	rows.append({"key": "music", "label": "音乐音量", "value": "%d%%" % int(round(float(_set_v["music"]) * 100.0))})
	rows.append({"key": "sfx", "label": "音效音量", "value": "%d%%" % int(round(float(_set_v["sfx"]) * 100.0))})
	rows.append({"key": "voice", "label": "语音音量", "value": "%d%%" % int(round(float(_set_v["voice"]) * 100.0))})
	rows.append({"key": "subtitles", "label": "语音字幕", "value": "开" if bool(_set_v.get("subtitles", true)) else "关"})
	var ql: Array[String] = ["低", "中", "高"]
	rows.append({"key": "quality", "label": "画质档位", "value": ql[clampi(int(_set_v["quality"]), 0, 2)]})
	rows.append({"key": "fullscreen", "label": "全屏显示", "value": "开" if bool(_set_v["fullscreen"]) else "关"})
	for a: Array in KEY_ACTION_ORDER:
		var k: String = String(a[0])
		rows.append({"key": "key_" + k, "label": "按键 · " + String(a[1]), "value": _key_name(int(_keys[k])), "is_key": true})
	return rows

func _settings_hint() -> String:
	return "↑↓ 选择   ←→ 调整   Enter：改键 / 确认   Esc 返回"

func _refresh_settings() -> void:
	_ui.update_settings(_settings_rows(), _settings_row, "请按下新的按键…（Esc 取消）" if _rebind_action != "" else _settings_hint())

func _open_settings() -> void:
	_overlay = "settings"
	_rebind_action = ""
	_settings_row = 0
	_ui.hide_pause()
	_ui.hide_codex()
	_ui.show_settings(_settings_rows(), _settings_row, _settings_hint())

func _settings_move(dir: int) -> void:
	_settings_row = clampi(_settings_row + dir, 0, _settings_rows().size() - 1)
	_sfx.play("click")
	_refresh_settings()

func _settings_key(code: int) -> void:
	if code == KEY_UP or code == KEY_W:
		_settings_move(-1)
	elif code == KEY_DOWN or code == KEY_S:
		_settings_move(1)
	elif code == KEY_LEFT or code == KEY_A:
		_on_setting_adjust(String((_settings_rows()[_settings_row] as Dictionary)["key"]), -1)
	elif code == KEY_RIGHT or code == KEY_D:
		_on_setting_adjust(String((_settings_rows()[_settings_row] as Dictionary)["key"]), 1)
	elif code == KEY_ENTER or code == KEY_KP_ENTER or code == KEY_SPACE:
		_on_setting_adjust(String((_settings_rows()[_settings_row] as Dictionary)["key"]), 0)
	elif code == KEY_ESCAPE:
		_close_overlay()

func _on_setting_row(row: int) -> void:
	if _overlay != "settings":
		return
	_settings_row = clampi(row, 0, _settings_rows().size() - 1)
	_refresh_settings()

func _on_setting_adjust(key: String, dir: int) -> void:
	_sfx.play("click")
	match key:
		"master", "music", "sfx", "voice":
			var v: float = float(_set_v.get(key, 0.8))
			v = clampf(snappedf(v + float(dir) * 0.05, 0.05), 0.0, 1.0)
			_set_v[key] = v
			_apply_settings()
			_save_settings()
			_refresh_settings()
		"quality":
			var q: int = int(_set_v.get("quality", 1))
			_set_v["quality"] = ((q + 1) % 3) if dir == 0 else ((q + dir + 3) % 3)
			_apply_settings()
			_save_settings()
			_refresh_settings()
		"fullscreen":
			_set_v["fullscreen"] = not bool(_set_v.get("fullscreen", false))
			_apply_settings()
			_save_settings()
			_refresh_settings()
		"subtitles":
			_set_v["subtitles"] = not bool(_set_v.get("subtitles", true))
			_apply_settings()
			_save_settings()
			_refresh_settings()
		_:
			if key.begins_with("key_"):
				_start_rebind(key.substr(4))

func _start_rebind(action: String) -> void:
	_rebind_action = action
	_refresh_settings()

func _finish_rebind(code: int) -> void:
	var action: String = _rebind_action
	_rebind_action = ""
	if action != "" and code >= 0:
		_keys[action] = code
		_save_settings()
		if _ui != null:
			_ui.set_hud_hint(_race_hint_text(_mode == "item" or _mode == "daily"))
			if state == GameState.SELECT:
				_ui.notice("已把「%s」绑定到 %s" % [action, _key_name(code)])
	_sfx.play("click")
	_refresh_settings()

func _close_overlay() -> void:
	_overlay = ""
	_rebind_action = ""
	_ui.hide_settings()
	_ui.hide_codex()
	if _paused:
		_ui.show_pause(_pause_cursor)
	_save_settings()

func _on_title_option(i: int) -> void:
	_sfx.play("click")
	match i:
		0:
			_enter_select_mode()
		1:
			_open_codex(0)
		2:
			_open_settings()

func _title_move(dir: int) -> void:
	_title_cursor = (_title_cursor + dir + 3) % 3
	_ui.set_title_cursor(_title_cursor)
	_sfx.play("click")

func _title_activate() -> void:
	_on_title_option(_title_cursor)

func _open_codex(tab: int = 0) -> void:
	_overlay = "codex"
	_codex_tab = clampi(tab, 0, 2)
	_codex_sel = selected_index
	_ui.hide_settings()
	_ui.show_codex(_codex_data())

func _on_codex_click(action: String, arg: int) -> void:
	match action:
		"tab":
			_codex_tab = clampi(arg, 0, 2)
		"char":
			_codex_sel = clampi(arg, 0, AiCharacters.ROSTER.size() - 1)
			_codex_tab = 0
		"close":
			_close_overlay()
			return
	_sfx.play("click")
	_ui.show_codex(_codex_data())

func _codex_key(code: int) -> void:
	if code == KEY_ESCAPE or code == KEY_H:
		_close_overlay()
	elif code == KEY_LEFT or code == KEY_A:
		_codex_tab = (_codex_tab + 2) % 3
		_ui.show_codex(_codex_data())
	elif code == KEY_RIGHT or code == KEY_D:
		_codex_tab = (_codex_tab + 1) % 3
		_ui.show_codex(_codex_data())
	elif code == KEY_1 or code == KEY_2 or code == KEY_3:
		_codex_tab = (code - KEY_1) if code <= KEY_3 else 0
		_ui.show_codex(_codex_data())
	elif code == KEY_UP or code == KEY_W:
		_codex_sel = (_codex_sel + AiCharacters.ROSTER.size() - 1) % AiCharacters.ROSTER.size()
		_codex_tab = 0
		_ui.show_codex(_codex_data())
	elif code == KEY_DOWN or code == KEY_S:
		_codex_sel = (_codex_sel + 1) % AiCharacters.ROSTER.size()
		_codex_tab = 0
		_ui.show_codex(_codex_data())

func _rank_letter(v: float) -> String:
	if v >= 0.82:
		return "S"
	if v >= 0.60:
		return "A"
	if v >= 0.38:
		return "B"
	if v >= 0.18:
		return "C"
	return "D"

func _codex_data() -> Dictionary:
	var chars: Array[Dictionary] = []
	for i: int in AiCharacters.ROSTER.size():
		var r: Dictionary = AiCharacters.ROSTER[i]
		var id: String = String(r["id"])
		var rec: Dictionary = _records.get(id, {}) as Dictionary
		var cx: Dictionary = Items.CODEX.get(id, {}) as Dictionary
		var ud: Dictionary = Items.ULTS.get(id, {}) as Dictionary
		var wins: int = int(rec.get("wins", 0))
		var bars: Array[float] = AiCharacters.stat_bars(r)
		var sk_parts: Array[String] = []
		for k: int in 3:
			if wins >= Items.SKIN_REQ[k]:
				sk_parts.append("%s（已解锁）" % Items.SKIN_NAMES[k])
			else:
				sk_parts.append("%s（需胜场 %d）" % [Items.SKIN_NAMES[k], Items.SKIN_REQ[k]])
		var bp: int = int(rec.get("best_place", 0))
		chars.append({
			"id": id, "name": String(r["name"]), "cn": String(r["cn"]), "title": String(r["title"]), "color": r["color"],
			"desc": String(r["desc"]),
			"stats": "速度 %s  ·  弹跳 %s  ·  稳健 %s  ·  Token %s" % [_rank_letter(bars[0]), _rank_letter(bars[1]), _rank_letter(bars[2]), _rank_letter(bars[3])],
			"lore": String(cx.get("lore", "")), "quote": String(cx.get("quote", "")), "rival": String(cx.get("rival", "")),
			"ult_name": String(ud.get("name", "")), "ult_desc": String(ud.get("desc", "")),
			"progress": "胜场 %d  ·  完赛 %d  ·  最佳技术分 %d  ·  最佳名次 %s" % [wins, int(rec.get("races", 0)), int(rec.get("style_best", 0)), ("第 %d 名" % bp) if bp > 0 else "—"],
			"skins": "配色皮肤：" + " / ".join(sk_parts),
		})
	var ach_list: Array[Dictionary] = []
	for a: Dictionary in Items.ACHIEVEMENTS:
		ach_list.append({"name": String(a["name"]), "desc": String(a["desc"]), "unlocked": _unlocked_ach.has(String(a["id"]))})
	var howto: Array = Items.HOWTO_TEXT.duplicate()
	howto.append("【当前按键】%s" % _race_hint_text(_mode == "item" or _mode == "daily"))
	return {"tab": _codex_tab, "sel": clampi(_codex_sel, 0, maxi(chars.size() - 1, 0)), "chars": chars, "achievements": ach_list, "unlocked_count": _unlocked_ach.size(), "howto": howto}

func _toggle_pause() -> void:
	if state != GameState.RACE and state != GameState.COUNTDOWN:
		return
	if _paused:
		_on_pause_action("resume")
	else:
		_paused = true
		_overlay = ""
		_pause_cursor = 0
		_ui.show_pause(0)
		_sfx.play("click")

func _pause_move(dir: int) -> void:
	_pause_cursor = (_pause_cursor + dir + 4) % 4
	_ui.set_pause_cursor(_pause_cursor)
	_sfx.play("click")

func _pause_activate() -> void:
	var acts: Array[String] = ["resume", "restart", "settings", "select"]
	_on_pause_action(acts[clampi(_pause_cursor, 0, 3)])

func _pause_key(code: int) -> void:
	if code == KEY_ESCAPE:
		_on_pause_action("resume")
	elif code == KEY_UP or code == KEY_W:
		_pause_move(-1)
	elif code == KEY_DOWN or code == KEY_S:
		_pause_move(1)
	elif code == KEY_ENTER or code == KEY_KP_ENTER or code == KEY_SPACE:
		_pause_activate()
	elif code == KEY_R:
		_on_pause_action("restart")

func _on_pause_action(action: String) -> void:
	match action:
		"resume":
			if not _paused:
				return
			_paused = false
			_overlay = ""
			_ui.hide_pause()
			_ui.hide_settings()
			_sfx.play("click")
		"restart":
			_paused = false
			_overlay = ""
			_ui.hide_pause()
			_ui.hide_settings()
			_sfx.play("click")
			_prepare_race(selected_index, _mech_on)
		"settings":
			_open_settings()
		"select":
			_back_to_select()
		"share":
			_save_share_card()

# ---------------------------------------------------------------- 选角：模式 / 难度 / 皮肤

func _race_hint_text(item_on: bool) -> String:
	var s: String = "%s / %s 变道    %s 跳跃    %s 滑铲    %s 大招" % [_key_name(int(_keys["left"])), _key_name(int(_keys["right"])), _key_name(int(_keys["jump"])), _key_name(int(_keys["slide"])), _key_name(int(_keys["ult"]))]
	if item_on:
		s += "    %s 道具" % _key_name(int(_keys["item"]))
	if _mode == "time" or _mode == "daily":
		s += "    ·    追上青蓝幽灵"
	return s

func _refresh_select_mode_ui() -> void:
	if _ui == null:
		return
	var midx: int = maxi(0, Items.MODE_KEYS.find(_mode))
	var id: String = String(AiCharacters.get_roster(selected_index)["id"])
	var wins: int = int((_records.get(id, {}) as Dictionary).get("wins", 0))
	var sk: int = _skin_of(id)
	var unlocked_n: int = 0
	for k: int in 3:
		if wins >= Items.SKIN_REQ[k]:
			unlocked_n += 1
	var note: String = "%s  ·  难度：%s" % [String((Items.MODE_INFO.get(_mode, {}) as Dictionary).get("desc", "")), Items.DIFF_NAMES[clampi(_difficulty, 0, 2)]]
	if _mode == "cup":
		note = "联盟杯 · 3 站积分赛（10-8-6-4-2-1 计分）  ·  难度：%s  ·  开局重置积分" % Items.DIFF_NAMES[clampi(_difficulty, 0, 2)]
	elif _mode == "daily":
		note = "每日挑战 %s  ·  固定种子 #%d  ·  单人计时  ·  纪录只认今天" % [_today_key(), _daily_seed()]
	elif _mode == "practice":
		note = "练习模式  ·  单人无对手  ·  不计纪录与成就"
	_ui.set_modes(midx, clampi(_difficulty, 0, 2), "配色皮肤：%s  (C)  %d/3" % [Items.SKIN_NAMES[sk], unlocked_n], note)

func _on_mode_tab(i: int) -> void:
	if state == GameState.SELECT and _overlay == "":
		_set_mode_idx(i)

func _set_mode_idx(i: int) -> void:
	var idx: int = clampi(i, 0, Items.MODE_KEYS.size() - 1)
	var new_mode: String = Items.MODE_KEYS[idx]
	if new_mode != _mode or new_mode != "cup":
		if new_mode != "cup":
			_cup_round = 0
			_cup_points = {}
			_cup_champion_id = ""
	_mode = new_mode
	_sfx.play("click")
	_refresh_select_best()

func _cycle_mode(dir: int) -> void:
	if state != GameState.SELECT or _overlay != "":
		return
	var n: int = Items.MODE_KEYS.size()
	var cur: int = maxi(0, Items.MODE_KEYS.find(_mode))
	_set_mode_idx((cur + dir + n) % n)

func _on_difficulty_pick(i: int) -> void:
	if state == GameState.SELECT and _overlay == "":
		_difficulty = clampi(i, 0, 2)
		_set_v["difficulty"] = _difficulty
		_save_settings()
		_sfx.play("click")
		_refresh_select_mode_ui()

func _cycle_skin() -> void:
	if state != GameState.SELECT or _overlay != "":
		return
	var id: String = String(AiCharacters.get_roster(selected_index)["id"])
	var wins: int = int((_records.get(id, {}) as Dictionary).get("wins", 0))
	var cur: int = _skin_of(id)
	var order: Array[int] = [0]
	for k: int in range(1, 3):
		if wins >= Items.SKIN_REQ[k]:
			order.append(k)
	_sfx.play("click")
	if order.size() <= 1:
		_refresh_select_mode_ui()
		_ui.notice("还没有解锁皮肤 —— 拿 1 场胜利解锁「霓虹」，3 场解锁「暮色」")
		return
	var next: int = order[(order.find(cur) + 1) % order.size()]
	var rec: Dictionary = (_records.get(id, {}) as Dictionary).duplicate()
	rec["skin"] = next
	_records[id] = rec
	_save_records()
	if selected_index < _showroom_chars.size():
		AiCharacters.apply_skin(_showroom_chars[selected_index], next)
	_refresh_select_mode_ui()
	_ui.notice("已切换配色皮肤：%s（已解锁 %d / 3）" % [Items.SKIN_NAMES[next], order.size()])
	_select_replay(true)

# ---------------------------------------------------------------- 道具 / 大招 / 技术分 / 幽灵 / 磁铁 / 尾流

func _give_item(r: Runner) -> void:
	if r == null or not r.racing or r.finished:
		return
	var pool: Array = Items.ITEM_POOL
	var key: String = String(pool[_rng_item.randi_range(0, pool.size() - 1)])
	r.item_key = key
	if r == _player:
		var info: Dictionary = Items.ITEM_INFO[key] as Dictionary
		_sfx.play("item_get")
		_ui.toast("获得道具：%s   [%s 使用]" % [String(info["name"]), _key_name(int(_keys["item"]))], info["color"] as Color)
		_ui.update_item(key)
		if _vfx != null:
			_vfx.popup(Vector3(r.x, r.y + 2.05, -r.d - 0.5), String(info["name"]), info["color"] as Color, 1.0, 0.7)
		_say_race(r, "item_get")
	else:
		r._ai_item_t = r._rng.randf_range(0.8, 2.0)

func _popup_for(r: Runner, text: String, color: Color) -> void:
	if _vfx != null and r != null:
		_vfx.popup(Vector3(r.x, r.y + 2.05, -r.d - 0.4), text, color, 1.0, 0.75)

func _use_item(r: Runner) -> bool:
	if r == null or not r.racing or r.finished or r.item_key == "":
		return false
	if r.move_state == Runner.MoveState.HIT or r.move_state == Runner.MoveState.OUT_OF_CONTROL:
		return false
	var key: String = r.item_key
	r.item_key = ""
	_apply_item(r, key)
	if r == _player:
		_items_used += 1
		_sfx.play("item_use")
		_ui.update_item("", "")
		_say_race(r, "item_use")
	else:
		r._ai_item_t = r._rng.randf_range(1.0, 2.4) / _diff_item_rate()
	if _dev_shots:
		print("ITEM t=%.2f %s used=%s" % [_race_time, String(r.roster["id"]), key])
	return true

func _pick_glitch_target(r: Runner) -> Runner:
	var behind: Runner = null
	var behind_dd: float = 99.0
	var ahead: Runner = null
	var ahead_dd: float = 99.0
	for o: Runner in _all_runners:
		if o == r or o == null or not o.racing or o.finished:
			continue
		var dd: float = r.d - o.d
		if dd > 0.5 and dd < 18.0 and dd < behind_dd:
			behind_dd = dd
			behind = o
		elif dd < -0.5 and dd > -9.0 and -dd < ahead_dd:
			ahead_dd = -dd
			ahead = o
	if behind != null:
		return behind
	return ahead

func _apply_item(r: Runner, key: String) -> void:
	var info: Dictionary = Items.ITEM_INFO[key] as Dictionary
	var col: Color = info["color"] as Color
	match key:
		"overclock":
			_apply_boost(r, 1.38, 3.2)
			_popup_for(r, "超频加速!", col)
			if r == _player:
				_sfx.play("boost")
				_fov_kick += 1.8
		"spring":
			if r.can_jump():
				r._slide_t = 0.0
				r.vy = Runner.JUMP_V * float(r.roster["jump"]) * 1.50
				r._on_ground = false
				r._last_jump_d = r.d
				r.phase_t = maxf(r.phase_t, 0.95)
				r.jumped.emit(r)
			else:
				r.super_jump_armed = true
			_popup_for(r, "灵感弹跳!", col)
			if r == _player:
				_sfx.play("pad")
		"shield":
			r.shield_charges = maxi(r.shield_charges, 1)
			r.shield_kind = "shield"
			_popup_for(r, "缓存护盾!", col)
			if r == _player:
				_sfx.play("shield")
		"magnet":
			r.magnet_t = 6.0
			_popup_for(r, "注意力磁铁!", col)
			if r == _player:
				_sfx.play("pad")
		"throttle":
			for o: Runner in _all_runners:
				if o == r or o == null or not o.racing or o.finished:
					continue
				var dd: float = o.d - r.d
				if dd > 0.0 and dd < 14.0:
					o.debuff_slow_t = 3.5
					o.debuff_slow_mul = 0.72
					if o == _player or r == _player:
						_popup_for(o, "被限流!", col)
						if o == _player:
							_sfx.play("throttle")
							_ui.toast("被限流令牌击中！减速 3.5 秒", col)
							_say_race(o, "debuff")
			_popup_for(r, "限流令牌!", col)
			if r == _player:
				_sfx.play("throttle")
		"glitch":
			var target: Runner = _pick_glitch_target(r)
			if target != null:
				target.glitch_t = 1.6
				if target == _player:
					_ui.flash_glitch(1.6)
					_ui.toast("被幻觉干扰！左右方向反转 1.6 秒", col)
					_sfx.play("glitch")
					_say_race(target, "debuff")
				if target != r:
					_popup_for(target, "幻觉干扰!", col)
			_popup_for(r, "幻觉干扰!", col)
			if r == _player:
				_sfx.play("glitch")
		"branch":
			r.shield_charges += 1
			r.shield_kind = "branch"
			_popup_for(r, "多线程分身!", col)
			if r == _player:
				_sfx.play("shield")
		"mount":
			r.mount_t = 8.0
			r.set_mount(String(Items.MOUNT_BY_CHAR.get(String(r.roster["id"]), "gpu")))
			var mi: Dictionary = Items.MOUNT_INFO.get(r.mount_kind, {}) as Dictionary
			_popup_for(r, "坐骑 · %s!" % String(mi.get("name", "")), mi.get("color", col) as Color)
			if r == _player:
				_sfx.play("mount")
				_ui.toast("微调变身 · %s！提速 + 撞碎障碍 8 秒" % String(mi.get("name", "")), col)
				_say_race(r, "mount")
		_:
			pass

func _use_ultimate(r: Runner) -> bool:
	if r == null or not r.racing or r.finished or r.energy < 100.0:
		return false
	if r.move_state == Runner.MoveState.HIT or r.move_state == Runner.MoveState.OUT_OF_CONTROL:
		return false
	var ud: Dictionary = Items.ULTS.get(String(r.roster["id"]), {}) as Dictionary
	var col: Color = ud.get("color", Color("#7c9cff")) as Color
	var uname: String = String(ud.get("name", "大招"))
	match r.ult_key:
		"debug":
			r.invuln_t = maxf(r.invuln_t, 2.2)
		"branch":
			r.shield_charges += 2
			r.shield_kind = "branch"
		"leap":
			if not r.can_jump():
				return false
			r._slide_t = 0.0
			r.vy = Runner.JUMP_V * float(r.roster["jump"]) * 1.62
			r._on_ground = false
			r._last_jump_d = r.d
			r.phase_t = maxf(r.phase_t, 1.5)
			r.jumped.emit(r)
		"star":
			r.super_jump_armed = true
			r.air_jumps = maxi(r.air_jumps, 1)
			r.glide_t = 3.0
		"overdrive":
			r.armor_t = 3.2
			_apply_boost(r, 1.42, 3.2)
		"phase":
			r.phase_t = maxf(r.phase_t, 2.8)
		_:
			return false
	r.energy = 0.0
	if _vfx != null:
		_vfx.fx_start(Vector3(r.x, r.y + 0.03, -r.d))
		_vfx.fx_bump(Vector3(r.x, r.y + 0.95, -r.d), col)
		_vfx.popup(Vector3(r.x, r.y + 2.3, -r.d - 0.5), uname + "!", col, 1.15, 0.85)
	if r == _player:
		_ults_used += 1
		_sfx.play("ult")
		_say_race(r, "ult", String(r.roster["id"]) + "_ult")
		_fov_kick += 2.2
		if _dev_shots:
			print("ULT t=%.2f %s %s" % [_race_time, String(r.roster["id"]), uname])
	return true

func _update_magnets(dt: float) -> void:
	var any: bool = false
	for r: Runner in _all_runners:
		if r.magnet_t > 0.0 and r.racing and not r.finished:
			any = true
			break
	if not any:
		return
	_magnet_acc += dt
	if _magnet_acc < 0.10:
		return
	_magnet_acc = 0.0
	for r: Runner in _all_runners:
		if r.magnet_t <= 0.0 or not r.racing or r.finished:
			continue
		for t: Dictionary in _track.tokens:
			if bool(t["taken"]):
				continue
			var td: float = float(t["d"])
			if td < r.d - 0.5 or td > r.d + 9.5:
				continue
			if absf(Runner.LANE_X[int(t["lane"])] - r.x) > 2.6:
				continue
			t["taken"] = true
			var nd: Node3D = t["node"] as Node3D
			if is_instance_valid(nd):
				nd.visible = false
			_stat_add("destroy")
			r.collect_token(1)
			if _vfx != null:
				_vfx.fx_token(Vector3(Runner.LANE_X[int(t["lane"])], float(t["y"]), -td), Color("#ffb347"), "+1" if r == _player else "")

func _update_slipstreams() -> void:
	for r: Runner in _all_runners:
		if not r.racing or r.finished:
			continue
		for o: Runner in _all_runners:
			if o == r or o == null or not o.racing or o.finished:
				continue
			var dd: float = o.d - r.d
			if dd > 0.8 and dd < 4.8 and absf(o.x - r.x) < 0.9:
				r.slip_t = maxf(r.slip_t, 0.16)
				break

func _award_perfect(text: String) -> void:
	_perfect_count += 1
	_style_score += 50
	_sfx.play("perfect")
	_say_race(_player, "perfect")
	if _vfx != null and _player != null:
		_vfx.popup(Vector3(_player.x, 2.35, -_player.d - 0.3), "%s +50" % text, Color("#ffe27a"), 0.9, 0.62)

func _update_style_events(dt: float) -> void:
	if _combo_t > 0.0:
		_combo_t = maxf(_combo_t - dt, 0.0)
		if _combo_t <= 0.0:
			_combo = 0
	if _rival_cd > 0.0:
		_rival_cd = maxf(_rival_cd - dt, 0.0)
	if _player == null or not _player.racing or _player.finished or state != GameState.RACE:
		return
	_max_speed = maxf(_max_speed, _player.move_speed + _player.vd)
	# 最后 100m 高光台词（每局一次）
	if not _final_said and _player.d >= RACE_LEN - 100.0:
		_final_said = true
		_say_race(_player, "final", "", {"force": true, "interrupt": true})
	if _section_marks < 2 and _player.d >= 270.0 * float(_section_marks + 1):
		_section_times[_section_marks] = _race_time
		_section_marks += 1
	# 完美跳跃 / 完美滑铲：以较晚的起跳/滑铲时机越过对应障碍，奖励 +50
	for o: Dictionary in _track.obstacles:
		if bool(o.get("cleared", false)) or bool(o.get("scored", false)):
			continue
		var typ: String = String(o["type"])
		if typ != "low" and typ != "high":
			continue
		var od: float = float(o["d"])
		if absf(od - _player.d) > 0.72:
			continue
		var lane_i: int = int(o["lane"])
		if lane_i < 0 or absf(_player.x - RaceTrack.LANE_X[lane_i]) > 1.02:
			continue
		o["scored"] = true
		if typ == "low":
			if (not _player._on_ground) and _player.y > 0.80:
				if od - _player._last_jump_d <= 4.4:
					_perfect_jumps += 1
					_award_perfect("完美跳跃")
		elif typ == "high":
			if _player.is_sliding():
				if od - _player._last_slide_d <= 3.2:
					_perfect_slides += 1
					_award_perfect("完美滑铲")
	# 尾流跟车：贴身跟在对手身后每 0.8s 结算 25 技术分
	if _player.slip_t > 0.0:
		_draft_score_t += dt
		if _draft_score_t >= 0.8:
			_draft_score_t -= 0.8
			_style_score += 25
			_sfx.play("combo")
			_say_race(_player, "slipstream")
			if _vfx != null:
				_vfx.popup(Vector3(_player.x, 2.15, -_player.d - 0.5), "尾流加速 +25", Color("#9fe6ff"), 0.85, 0.55)
	else:
		_draft_score_t = 0.0

func _record_ghost_tick(dt: float, clock: float) -> void:
	if not _ghost_recording or _player == null or not _player.racing or _player.finished:
		return
	_ghost_acc += dt
	while _ghost_acc >= 0.05:
		_ghost_acc -= 0.05
		_ghost_frames.append(clock)
		_ghost_frames.append(_player.x)
		_ghost_frames.append(_player.y)
		_ghost_frames.append(_player.d)

# ---------------------------------------------------------------- 领奖台 / 结算数据 / 分享卡 / 成就

func _podium_font() -> Font:
	if _podium_font_cache == null:
		var p: String = "res://fonts/Orbitron.ttf"
		if ResourceLoader.exists(p):
			var res: Resource = load(p)
			if res is Font:
				var fv := FontVariation.new()
				fv.base_font = res as Font
				fv.variation_opentype = {2003265652: 800}
				fv.fallbacks = [AiCharacters.noto_or_system(true)]
				_podium_font_cache = fv
		if _podium_font_cache == null:
			# 网页版没有系统字体：退回打包的 Noto Sans SC，再不行才用 SystemFont
			_podium_font_cache = AiCharacters.noto_or_system(true)
	return _podium_font_cache

## 3D 领奖台：终点后 9m 的金银铜三级台阶 + 前三名角色克隆 + 地台光环 + 背光光束。
func _build_podium() -> void:
	_podium_root = Node3D.new()
	_podium_root.name = "Podium"
	_podium_root.position = Vector3(0.0, 0.0, -(RACE_LEN + 9.0))
	_podium_root.visible = false
	_world.add_child(_podium_root)
	_podium_nodes = []
	_podium_t = 0.0
	var steps: Array = [[0.0, 1.02, Color("#ffd24a")], [-1.95, 0.70, Color("#cfd8ee")], [1.95, 0.46, Color("#e89a5c")]]
	for i: int in 3:
		var x: float = float(steps[i][0])
		var h: float = float(steps[i][1])
		var sc: Color = steps[i][2] as Color
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(sc.r * 0.55, sc.g * 0.55, sc.b * 0.55)
		m.metallic = 0.55
		m.roughness = 0.25
		m.emission_enabled = true
		m.emission = sc
		m.emission_energy_multiplier = 0.35
		var bm := BoxMesh.new()
		bm.size = Vector3(2.2, h, 1.9)
		var mi := MeshInstance3D.new()
		mi.mesh = bm
		mi.material_override = m
		mi.position = Vector3(x, h * 0.5, 0.0)
		_podium_root.add_child(mi)
		var em := BoxMesh.new()
		em.size = Vector3(2.26, 0.09, 1.96)
		var top := MeshInstance3D.new()
		top.mesh = em
		top.material_override = AiCharacters.neon(sc, 1.6)
		top.position = Vector3(x, h + 0.02, 0.0)
		_podium_root.add_child(top)
		var l := Label3D.new()
		l.text = "%d" % (i + 1)
		l.font = _podium_font()
		l.font_size = 96
		l.pixel_size = 0.0085
		l.modulate = Color("#fff6d8")
		l.outline_size = 10
		l.outline_modulate = Color(0.05, 0.04, 0.1, 0.9)
		l.position = Vector3(x, h * 0.5, 0.96)
		_podium_root.add_child(l)
	# 地台 + 金环
	var floor_m := StandardMaterial3D.new()
	floor_m.albedo_color = Color("#0c1230")
	floor_m.roughness = 0.18
	floor_m.metallic = 0.5
	var fm := CylinderMesh.new()
	fm.top_radius = 5.0
	fm.bottom_radius = 5.0
	fm.height = 0.12
	fm.radial_segments = 48
	var fmi := MeshInstance3D.new()
	fmi.mesh = fm
	fmi.material_override = floor_m
	fmi.position = Vector3(0.0, -0.05, 0.0)
	_podium_root.add_child(fmi)
	var ring := TorusMesh.new()
	ring.inner_radius = 4.9
	ring.outer_radius = 5.12
	ring.rings = 48
	ring.ring_segments = 6
	var rmi := MeshInstance3D.new()
	rmi.mesh = ring
	rmi.material_override = AiCharacters.neon(Color("#ffd24a"), 1.3)
	rmi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	rmi.position = Vector3(0.0, 0.02, 0.0)
	_podium_root.add_child(rmi)
	if _vfx != null:
		var cols: Array[Color] = [Color("#ffd24a"), Color("#ff5fa2"), Color("#5ce1ff"), Color("#9b72ff")]
		_vfx.fx_beams(Vector3(0.0, 0.0, -(RACE_LEN + 11.3)), cols)
	# 前三名角色克隆站上领奖台（面向镜头 +Z）
	for i2: int in mini(3, _standings.size()):
		var sd: Dictionary = _standings[i2]
		var cid: String = String(sd["id"])
		var x2: float = float(steps[i2][0])
		var h2: float = float(steps[i2][1])
		var clone: Node3D = AiCharacters.build(cid)
		clone.rotation.y = 0.0
		clone.position = Vector3(x2, h2 + 0.08, 0.15)
		clone.scale = Vector3.ONE * 1.16
		_podium_root.add_child(clone)
		AiCharacters.apply_skin(clone, _skin_of(cid))
		_podium_nodes.append({"node": clone, "base_y": h2 + 0.08, "phase": float(i2) * 1.9, "idx": i2})
	var ol := OmniLight3D.new()
	ol.light_color = Color("#ffe6b8")
	ol.light_energy = 3.0
	ol.omni_range = 12.0
	ol.position = Vector3(0.0, 4.6, 2.6)
	_podium_root.add_child(ol)

func _update_podium_visual(dt: float) -> void:
	if _podium_root == null or not _podium_root.visible or _podium_nodes.is_empty():
		return
	_podium_t += dt
	for nd: Dictionary in _podium_nodes:
		var n: Node3D = nd["node"] as Node3D
		if n == null or not is_instance_valid(n):
			continue
		var ph: float = float(nd["phase"])
		var idx: int = int(nd["idx"])
		n.position.y = float(nd["base_y"]) + absf(sin(_podium_t * 3.1 + ph)) * 0.11
		if idx == 0:
			n.rotation.y = 0.20 * sin(_podium_t * 1.3 + ph)
		elif idx == 1:
			n.rotation.y = _podium_t * 0.9 + ph
		else:
			n.rotation.y = 0.35 * sin(_podium_t * 2.0 + ph)

func _pick_cup_champion() -> String:
	var best_id: String = ""
	var best_pts: int = -1
	for id: Variant in _cup_points.keys():
		var p: int = int(_cup_points[id])
		if p > best_pts:
			best_pts = p
			best_id = String(id)
	return best_id

func _build_result_extra() -> Dictionary:
	var ex: Dictionary = {"style": _style_score, "combo": _max_combo, "perfect": _perfect_count, "share": _mode != "practice"}
	var parts: Array[String] = []
	parts.append("最高时速 %.0f km/h" % (_max_speed * 3.6))
	parts.append("超车 %d 次" % _overtakes)
	parts.append("完美跳跃 %d · 完美滑铲 %d" % [_perfect_jumps, _perfect_slides])
	var t1: float = _section_times[0]
	var t2: float = _section_times[1]
	var t3: float = _player.finish_time
	if t1 > 0.0 and t2 > t1:
		parts.append("三段用时 %s / %s / %s" % [_fmt_time(t1), _fmt_time(t2 - t1), _fmt_time(maxf(t3 - t2, 0.0))])
	if _mode == "item" or _mode == "daily":
		parts.append("使用道具 %d 次" % _items_used)
	parts.append("释放大招 %d 次" % _ults_used)
	parts.append("无伤完赛" if _clean_finish else "撞障碍 %d 次" % _player.stumble_count)
	ex["extra_text"] = "  ·  ".join(parts)
	if _mode == "cup":
		var names: Dictionary = {}
		for rr: Dictionary in AiCharacters.ROSTER:
			names[String(rr["id"])] = String(rr["name"])
		var ids: Array = _cup_points.keys()
		ids.sort_custom(func(a: Variant, b: Variant) -> bool: return int(_cup_points[a]) > int(_cup_points[b]))
		var segs: Array[String] = []
		for cid: Variant in ids:
			segs.append("%s %d" % [String(names.get(String(cid), String(cid))), int(_cup_points[cid])])
		var cup_line: String = "联盟杯第 %d / 3 站  ·  总积分：%s" % [_cup_round + 1, "  |  ".join(segs)]
		if _cup_round >= 2:
			cup_line += "\n联盟杯总冠军：%s！" % String(names.get(_cup_champion_id, _cup_champion_id))
		ex["cup_text"] = cup_line
		ex["again_label"] = "下一站  (Enter)" if _cup_round < 2 else "新一届联盟杯  (Enter)"
	elif _mode == "time":
		ex["rank_text"] = "计  时  赛"
		ex["comment"] = "单人计时完赛 —— 青蓝幽灵是你自己的最佳回放，下一局再快一点。"
		ex["no_badge"] = true
	elif _mode == "daily":
		ex["rank_text"] = "每日挑战"
		ex["comment"] = "今日固定种子完赛 —— 明天换新赛道，每日纪录只认今天。"
		ex["no_badge"] = true
	elif _mode == "practice":
		ex["rank_text"] = "练习完成"
		ex["comment"] = "练习不计纪录与成就 —— 手感练熟，回选角开一局正赛吧。"
		ex["no_badge"] = true
	return ex

func _save_share_card(dev_silent: bool = false) -> void:
	if _share_busy or _player == null:
		return
	_share_busy = true
	if not dev_silent:
		_sfx.play("share")
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var dir: String = ProjectSettings.globalize_path("user://share")
	if OS.has_feature("editor"):
		dir = ProjectSettings.globalize_path("res://share")
	DirAccess.make_dir_recursive_absolute(dir)
	var id: String = String(_player.roster["id"])
	var stamp: String = Time.get_datetime_string_from_system().replace(":", "").replace("T", "_").replace("-", "")
	var path: String = dir.path_join("share_%s_%s.png" % [id, stamp])
	var err: int = img.save_png(path)
	_share_busy = false
	if _dev_shots:
		print("SHARE path=", path, " err=", err)
	if not dev_silent and _ui != null:
		if err == OK:
			_ui.toast("分享卡已保存：%s" % path, Color("#6ee7a8"))
		else:
			_ui.toast("分享卡保存失败（err=%d）" % err, Color("#ff8a7a"))

func _ach_unlock(id: String) -> void:
	if _unlocked_ach.has(id):
		return
	_unlocked_ach[id] = true
	var nm: String = id
	for a: Dictionary in Items.ACHIEVEMENTS:
		if String(a["id"]) == id:
			nm = String(a["name"])
			break
	if _ui != null:
		_ui.toast("成就解锁：%s" % nm, Color("#ffe27a"))
	_sfx.play("unlock")
	_save_records()
	if _dev_shots:
		print("ACHIEVEMENT ", id)

func _check_achievements() -> void:
	if _mode == "practice":
		return
	var rivals_n: int = int((Items.MODE_INFO.get(_mode, {}) as Dictionary).get("rivals", 0))
	var ids: Array[String] = []
	if _player != null:
		ids.append("first_finish")
	if _player_place == 1 and rivals_n > 0:
		ids.append("first_win")
	if _clean_finish:
		ids.append("clean_finish")
	if _perfect_count >= 5:
		ids.append("perfect_5")
	if _max_combo >= 12:
		ids.append("combo_12")
	if _items_used >= 6:
		ids.append("item_master")
	if _rival_hit:
		ids.append("rivalry")
	if _mode == "cup" and _cup_round >= 2 and _cup_champion_id == String(_player.roster["id"]):
		ids.append("cup_champion")
	if _record_new and (_mode == "classic" or _mode == "item" or _mode == "time" or _mode == "daily"):
		ids.append("record_breaker")
	if _mode == "daily":
		ids.append("daily_runner")
	var all_w: bool = true
	for r: Dictionary in AiCharacters.ROSTER:
		if int((_records.get(String(r["id"]), {}) as Dictionary).get("wins", 0)) < 1:
			all_w = false
			break
	if all_w:
		ids.append("all_champs")
	for aid: String in ids:
		_ach_unlock(aid)

# ---------------------------------------------------------------- 失焦自动暂停（无障碍：切出窗口自动冻结比赛）

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if _dev_shots or _autopilot or _perf_mode:
			return
		if (state == GameState.RACE or state == GameState.COUNTDOWN) and not _paused and _overlay == "" and _rebind_action == "":
			_toggle_pause()
