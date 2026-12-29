class_name RaceTrack
extends Node3D
## 无限回收的程序化赛道：11 块 30m 地块循环使用，每块随机生成障碍布局与 Token。
## 公平性约定：每个障碍行至少留一条安全车道；全宽跨栏 / 全宽限高门之后必接变道地块。
##
## 视觉分段：780m 分 3 段（每段 9 块地砖 = 270m）—— 霓虹起跑线（青蓝）/ 紫晶回廊（紫粉）/ 黄金冲刺道（金橙）；
## 地块回收时若跨入新段会重建静态装饰材质；障碍带闪烁警示灯 / LED 灯带 / 徽记，金币带脉冲光晕并上下浮动。

const TILE_LEN: float = 30.0
const POOL_SIZE: int = 11
const LANE_X: Array[float] = [-2.4, 0.0, 2.4]
const ROW_OFFSETS: Array[float] = [6.0, 16.0, 26.0]
const SECTION_TILES: int = 9

## 三段主题：名称 / 副标题 / 强调色 / 路面·车道线·边线·护栏双色 / 灯柱 / 雾色 / 环境光色。
const THEMES: Array[Dictionary] = [
	{
		"name": "霓虹起跑线", "sub": "NEON START  ·  SEGMENT 1 / 3", "accent": Color("#7fe9ff"),
		"road": Color("#131a36"), "lane": Color("#8fb6ff"), "edge": Color("#ff6fe0"),
		"rail_a": Color("#38e1ff"), "rail_b": Color("#ff4fd8"), "pylon": Color("#1a2150"),
		"fog": Color(0.20, 0.16, 0.44), "ambient": Color(0.46, 0.50, 0.86),
	},
	{
		"name": "紫晶回廊", "sub": "VIOLET ARCADE  ·  SEGMENT 2 / 3", "accent": Color("#d9a2ff"),
		"road": Color("#1a1338"), "lane": Color("#cf9dff"), "edge": Color("#ff6fd8"),
		"rail_a": Color("#a86bff"), "rail_b": Color("#ff58b8"), "pylon": Color("#231a56"),
		"fog": Color(0.27, 0.15, 0.47), "ambient": Color(0.53, 0.43, 0.90),
	},
	{
		"name": "黄金冲刺道", "sub": "GOLDEN SPRINT  ·  SEGMENT 3 / 3", "accent": Color("#ffd24a"),
		"road": Color("#20182c"), "lane": Color("#ffd98a"), "edge": Color("#ff9a3d"),
		"rail_a": Color("#ffc93d"), "rail_b": Color("#ff7a45"), "pylon": Color("#2a2038"),
		"fog": Color(0.36, 0.24, 0.18), "ambient": Color(0.62, 0.52, 0.60),
	},
]

static func section_of(dist: float) -> int:
	return clampi(int(dist / (TILE_LEN * float(SECTION_TILES))), 0, THEMES.size() - 1)

var race_len: float = 780.0
var obstacles: Array[Dictionary] = []
var tokens: Array[Dictionary] = []
var item_boxes: Array[Dictionary] = []     ## 道具箱（道具乱斗 / 每日挑战）
var pads: Array[Dictionary] = []           ## 加速带 / 弹跳板
var item_mode: bool = false
var mech_on: bool = false                  ## 机关总开关（加速带 / 弹跳板 / 滑轨高墙 / 岔路分流）

var _tiles: Array[Dictionary] = []
var _token_nodes: Array[Node3D] = []
var _beacons: Array[Dictionary] = []
var _time: float = 0.0
var _next_index: int = 0
var _uid_next: int = 1
var _last_pattern: String = ""
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

# 共享网格
var _m_road: BoxMesh
var _m_dash: BoxMesh
var _m_rail: BoxMesh
var _m_rail_base: BoxMesh
var _m_pylon: BoxMesh
var _m_pylon_cap: BoxMesh
var _m_pylon_band: BoxMesh
var _m_low: BoxMesh
var _m_low_top: BoxMesh
var _m_low_chev: BoxMesh
var _m_high: BoxMesh
var _m_high_strip: BoxMesh
var _m_high_led: BoxMesh
var _m_post: BoxMesh
var _m_block: BoxMesh
var _m_block_edge: BoxMesh
var _m_block_top: BoxMesh
var _m_block_gem: BoxMesh
var _m_block_bar: BoxMesh
var _m_beacon: SphereMesh
var _m_coin: CylinderMesh
var _m_coin_rim: TorusMesh
var _m_coin_halo: QuadMesh
var _m_gpost: BoxMesh
var _m_gbanner_start: BoxMesh
var _m_gbanner_finish: BoxMesh
var _m_fpost: BoxMesh
var _m_fglow: BoxMesh
var _m_checker: BoxMesh
var _m_ibox: BoxMesh
var _m_ibox_core: SphereMesh
var _m_pad: BoxMesh
var _m_pad_chev: BoxMesh
var _m_lamp: SphereMesh
var _m_divider: BoxMesh
var _m_divider_edge: BoxMesh
var _font_tag: Font
var _obs_time: float = 0.0
var _start_lamps: Array[StandardMaterial3D] = []
var _pad_mats: Array[Dictionary] = []

# 共享材质
var _theme_mats: Array[Dictionary] = []
var _mat_dark: StandardMaterial3D
var _mat_low: StandardMaterial3D
var _mat_low_top: StandardMaterial3D
var _mat_low_chev: StandardMaterial3D
var _mat_high: StandardMaterial3D
var _mat_high_top: StandardMaterial3D
var _mat_post: StandardMaterial3D
var _mat_block: StandardMaterial3D
var _mat_block_edge: StandardMaterial3D
var _mat_block_bar: StandardMaterial3D
var _mat_coin: StandardMaterial3D
var _mat_coin_rim: StandardMaterial3D
var _mat_coin_halo: StandardMaterial3D
var _mat_gate_dark: StandardMaterial3D
var _mat_gold: StandardMaterial3D
var _mat_white: StandardMaterial3D
var _mat_checker_dark: StandardMaterial3D
var _font_title: Font

# ---------------------------------------------------------------- 初始化

func setup(race_length: float, seed_value: int, p_item_mode: bool = false, p_mech: bool = false) -> void:
	race_len = race_length
	item_mode = p_item_mode
	mech_on = p_mech
	_rng.seed = seed_value
	_obs_time = 0.0
	_build_shared()
	_next_index = 0
	_last_pattern = ""
	for i: int in POOL_SIZE:
		var node := Node3D.new()
		node.name = "Tile%d" % i
		add_child(node)
		var th: int = section_of(float(i) * TILE_LEN)
		var st := Node3D.new()
		st.name = "Static"
		node.add_child(st)
		_build_tile_static(st, i, th)
		var content := Node3D.new()
		content.name = "Content"
		node.add_child(content)
		var idx: int = _next_index
		_next_index += 1
		node.position.z = -(float(idx) * TILE_LEN + TILE_LEN * 0.5)
		_tiles.append({"node": node, "static": st, "content": content, "index": idx, "theme": th})
		_generate(content, idx)
	_build_gates()

func _mi(parent: Node3D, mesh: Mesh, pos: Vector3, material: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.set_surface_override_material(0, material)
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi

func _mat(color: Color, roughness: float = 0.6, emission: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	return m

func _build_shared() -> void:
	_m_road = BoxMesh.new(); _m_road.size = Vector3(7.4, 0.3, TILE_LEN)
	_m_dash = BoxMesh.new(); _m_dash.size = Vector3(0.07, 0.02, 1.4)
	_m_rail_base = BoxMesh.new(); _m_rail_base.size = Vector3(0.30, 0.26, TILE_LEN)
	_m_rail = BoxMesh.new(); _m_rail.size = Vector3(0.12, 0.10, TILE_LEN)
	_m_pylon = BoxMesh.new(); _m_pylon.size = Vector3(0.7, 3.4, 0.7)
	_m_pylon_cap = BoxMesh.new(); _m_pylon_cap.size = Vector3(0.76, 0.16, 0.76)
	_m_pylon_band = BoxMesh.new(); _m_pylon_band.size = Vector3(0.76, 0.10, 0.76)
	_m_low = BoxMesh.new(); _m_low.size = Vector3(2.05, 0.80, 0.46)
	_m_low_top = BoxMesh.new(); _m_low_top.size = Vector3(2.08, 0.10, 0.50)
	_m_low_chev = BoxMesh.new(); _m_low_chev.size = Vector3(1.70, 0.16, 0.05)
	_m_high = BoxMesh.new(); _m_high.size = Vector3(2.05, 0.55, 0.44)
	_m_high_strip = BoxMesh.new(); _m_high_strip.size = Vector3(2.08, 0.09, 0.48)
	_m_high_led = BoxMesh.new(); _m_high_led.size = Vector3(0.30, 0.055, 0.035)
	_m_post = BoxMesh.new(); _m_post.size = Vector3(0.09, 1.66, 0.09)
	_m_block = BoxMesh.new(); _m_block.size = Vector3(2.05, 2.5, 0.7)
	_m_block_edge = BoxMesh.new(); _m_block_edge.size = Vector3(0.09, 2.5, 0.74)
	_m_block_top = BoxMesh.new(); _m_block_top.size = Vector3(2.12, 0.10, 0.78)
	_m_block_gem = BoxMesh.new(); _m_block_gem.size = Vector3(0.26, 0.26, 0.06)
	_m_block_bar = BoxMesh.new(); _m_block_bar.size = Vector3(1.60, 0.05, 0.04)
	_m_beacon = SphereMesh.new(); _m_beacon.radius = 0.085; _m_beacon.height = 0.17; _m_beacon.radial_segments = 12; _m_beacon.rings = 6
	_m_coin = CylinderMesh.new(); _m_coin.top_radius = 0.30; _m_coin.bottom_radius = 0.30; _m_coin.height = 0.07; _m_coin.radial_segments = 20
	_m_coin_rim = TorusMesh.new(); _m_coin_rim.inner_radius = 0.30; _m_coin_rim.outer_radius = 0.41; _m_coin_rim.rings = 24; _m_coin_rim.ring_segments = 8
	_m_gpost = BoxMesh.new(); _m_gpost.size = Vector3(0.6, 4.6, 0.6)
	_m_gbanner_start = BoxMesh.new(); _m_gbanner_start.size = Vector3(10.6, 1.05, 0.5)
	_m_fpost = BoxMesh.new(); _m_fpost.size = Vector3(0.9, 7.2, 0.9)
	_m_fglow = BoxMesh.new(); _m_fglow.size = Vector3(0.18, 6.4, 0.08)
	_m_gbanner_finish = BoxMesh.new(); _m_gbanner_finish.size = Vector3(12.2, 1.4, 0.55)
	_m_checker = BoxMesh.new(); _m_checker.size = Vector3(1.72, 0.02, 1.2)
	_m_ibox = BoxMesh.new(); _m_ibox.size = Vector3(0.62, 0.62, 0.62)
	_m_ibox_core = SphereMesh.new(); _m_ibox_core.radius = 0.17; _m_ibox_core.height = 0.34; _m_ibox_core.radial_segments = 16; _m_ibox_core.rings = 8
	_m_pad = BoxMesh.new(); _m_pad.size = Vector3(1.92, 0.05, 3.0)
	_m_pad_chev = BoxMesh.new(); _m_pad_chev.size = Vector3(1.28, 0.035, 0.30)
	_m_lamp = SphereMesh.new(); _m_lamp.radius = 0.17; _m_lamp.height = 0.34; _m_lamp.radial_segments = 16; _m_lamp.rings = 8
	_m_divider = BoxMesh.new(); _m_divider.size = Vector3(0.22, 2.2, 21.0)
	_m_divider_edge = BoxMesh.new(); _m_divider_edge.size = Vector3(0.28, 0.09, 21.0)

	# 三套主题材质（路面 / 车道线 / 边线 / 护栏双色 / 灯柱）；第 3 段路面更光滑，配合终点 SSR 镜面反光
	_theme_mats.clear()
	for ti: int in THEMES.size():
		var t: Dictionary = THEMES[ti]
		var d: Dictionary = {}
		if ti == 2:
			d["road"] = _mat(t["road"] as Color, 0.30)
			(d["road"] as StandardMaterial3D).metallic = 0.35
		else:
			d["road"] = _mat(t["road"] as Color, 0.82)
		d["lane"] = _mat(t["lane"] as Color, 0.5, 0.9)
		d["edge"] = _mat(t["edge"] as Color, 0.5, 1.0)
		d["rail_a"] = _mat(t["rail_a"] as Color, 0.4, 1.5)
		d["rail_b"] = _mat(t["rail_b"] as Color, 0.4, 1.5)
		d["pylon"] = _mat(t["pylon"] as Color, 0.6)
		_theme_mats.append(d)

	_mat_dark = _mat(Color("#1c2350"), 0.7)
	_mat_low = _mat(Color("#ff8a3d"), 0.45, 0.75)
	_mat_low_top = _mat(Color("#ffe2c4"), 0.4, 2.0)
	_mat_low_chev = _mat(Color("#3a1608"), 0.6)
	_mat_high = _mat(Color("#ff3d8b"), 0.45, 0.75)
	_mat_high_top = _mat(Color("#ffd4e8"), 0.4, 2.0)
	_mat_post = _mat(Color("#7a1e4d"), 0.55, 0.5)
	_mat_block = _mat(Color("#7a4fe0"), 0.50, 0.32)
	_mat_block_edge = _mat(Color("#b7a0ff"), 0.42, 1.45)
	_mat_block_bar = _mat(Color("#a78bfa"), 0.45, 0.85)
	_mat_coin = _mat(Color("#ffb01f"), 0.35, 1.0)
	_mat_coin_rim = _mat(Color("#ffe27a"), 0.3, 1.5)
	_mat_gate_dark = _mat(Color("#101637"), 0.55)
	_mat_gold = _mat(Color("#ffd24a"), 0.4, 1.6)
	_mat_white = _mat(Color("#f2f5ff"), 0.45, 0.8)
	_mat_checker_dark = _mat(Color("#0c1028"), 0.7)
	# 金币光晕：加色 billboard 柔光（脉冲在 update_track 里调 alpha）
	_mat_coin_halo = StandardMaterial3D.new()
	_mat_coin_halo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_coin_halo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_coin_halo.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat_coin_halo.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_mat_coin_halo.billboard_keep_scale = true
	_mat_coin_halo.albedo_texture = Vfx.soft_texture()
	_mat_coin_halo.albedo_color = Color(1.0, 0.84, 0.42, 0.26)
	_mat_coin_halo.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_coin_halo.disable_receive_shadows = true
	_m_coin_halo = QuadMesh.new()
	_m_coin_halo.size = Vector2(1.10, 1.10)
	_m_coin_halo.material = _mat_coin_halo
	_font_title = _load_title_font()
	_font_tag = _load_title_font()

func _load_title_font() -> Font:
	var fallback := SystemFont.new()
	fallback.font_names = PackedStringArray(["Consolas", "Cascadia Mono", "Arial Black", "Microsoft YaHei UI"])
	fallback.font_weight = 900
	var p: String = "res://fonts/Orbitron.ttf"
	if ResourceLoader.exists(p):
		var ff: Resource = load(p)
		if ff is Font:
			var fv := FontVariation.new()
			fv.base_font = ff as Font
			fv.variation_opentype = {2003265652: 800}   # 'wght' 轴拉粗
			fv.fallbacks = [fallback]
			return fv
	return fallback

## 闪烁警示灯：独立材质实例（不消耗 _rng，保持赛道布局与旧版一致）。
func _beacon(parent: Node3D, pos: Vector3, color: Color, energy: float, phase: float, tile: int, speed: float = 5.2, sc: float = 1.0) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.35
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	var mi := MeshInstance3D.new()
	mi.mesh = _m_beacon
	mi.set_surface_override_material(0, m)
	mi.position = pos
	mi.scale = Vector3.ONE * sc
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	_beacons.append({"mat": m, "base": energy, "phase": phase, "speed": speed, "tile": tile})

# ---------------------------------------------------------------- 地块静态装饰

func _build_tile_static(node: Node3D, parity: int, theme_idx: int) -> void:
	var tm: Dictionary = _theme_mats[theme_idx]
	_mi(node, _m_road, Vector3(0, -0.15, 0), tm["road"] as Material)
	var rail_mat: Material = (tm["rail_a"] if parity % 2 == 0 else tm["rail_b"]) as Material
	var lane_mat: Material = tm["lane"] as Material
	var edge_mat: Material = tm["edge"] as Material
	var xs: Array[float] = [-3.46, -1.2, 1.2, 3.46]
	for lx: float in xs:
		var mat: Material = edge_mat if absf(lx) > 2.0 else lane_mat
		for k: int in 10:
			var lz: float = -13.5 + float(k) * 3.0
			_mi(node, _m_dash, Vector3(lx, 0.012, lz), mat)
	# 护栏：底座中心 ±3.88（内侧面 ≈3.73）、发光横杆中心 ±3.71（内侧面 ≈3.65），与碰撞层 WALL_X=3.56 视觉贴合
	_mi(node, _m_rail_base, Vector3(-3.88, 0.13, 0), _mat_dark)
	_mi(node, _m_rail_base, Vector3(3.88, 0.13, 0), _mat_dark)
	_mi(node, _m_rail, Vector3(-3.71, 0.34, 0), rail_mat)
	_mi(node, _m_rail, Vector3(3.71, 0.34, 0), rail_mat)
	for sx: float in [-5.3, 5.3]:
		for sz: float in [-7.5, 7.5]:
			_mi(node, _m_pylon, Vector3(sx, 1.7, sz), tm["pylon"] as Material)
			_mi(node, _m_pylon_cap, Vector3(sx, 3.48, sz), rail_mat)
			_mi(node, _m_pylon_band, Vector3(sx, 2.35, sz), rail_mat)

func _build_gates() -> void:
	# 起跑拱门（d = 5）
	var sz: float = -5.0
	_mi(self, _m_gpost, Vector3(-4.95, 2.3, sz), _mat_gate_dark)
	_mi(self, _m_gpost, Vector3(4.95, 2.3, sz), _mat_gate_dark)
	_mi(self, _m_gbanner_start, Vector3(0, 4.55, sz), _mat_gate_dark)
	_label(self, "START", Vector3(0, 4.55, sz + 0.29), 0.0085, Color("#7fe9ff"), _font_title)
	_beacon(self, Vector3(-4.95, 4.72, sz + 0.32), Color("#7fe9ff"), 2.6, 0.0, -1, 5.0, 1.6)
	_beacon(self, Vector3(4.95, 4.72, sz + 0.32), Color("#7fe9ff"), 2.6, PI, -1, 5.0, 1.6)
	# 起跑信号灯排：5 盏红灯逐盏点亮 → GO 全绿（由主流程 set_start_lamps 驱动）
	var lamp_bar := BoxMesh.new()
	lamp_bar.size = Vector3(4.9, 0.46, 0.24)
	_mi(self, lamp_bar, Vector3(0.0, 5.42, sz + 0.30), _mat_gate_dark)
	_start_lamps.clear()
	for li: int in 5:
		var lm := StandardMaterial3D.new()
		lm.albedo_color = Color("#3a1620")
		lm.roughness = 0.3
		lm.emission_enabled = true
		lm.emission = Color("#ff3030")
		lm.emission_energy_multiplier = 0.10
		var lmi := MeshInstance3D.new()
		lmi.mesh = _m_lamp
		lmi.set_surface_override_material(0, lm)
		lmi.position = Vector3(-2.0 + float(li), 5.42, sz + 0.46)
		lmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		self.add_child(lmi)
		_start_lamps.append(lm)
	# 终点门（d = race_len）：金柱 + 终点横幅 + 金色警示灯 + 三道灯带
	var fz: float = -race_len
	_mi(self, _m_fpost, Vector3(-5.5, 3.6, fz), _mat_gate_dark)
	_mi(self, _m_fpost, Vector3(5.5, 3.6, fz), _mat_gate_dark)
	_mi(self, _m_fglow, Vector3(-5.5, 3.6, fz + 0.48), _mat_gold)
	_mi(self, _m_fglow, Vector3(5.5, 3.6, fz + 0.48), _mat_gold)
	_mi(self, _m_gbanner_finish, Vector3(0, 6.25, fz), _mat_gate_dark)
	_mi(self, _m_gbanner_finish, Vector3(0, 4.6, fz), _mat_gate_dark)
	_label(self, "FINISH", Vector3(0, 6.25, fz + 0.31), 0.022, Color("#ffe08a"), _font_title)
	_label(self, "AI PARKOUR CUP  -  END", Vector3(0, 4.6, fz + 0.31), 0.0075, Color("#9fe9ff"), _font_title)
	_beacon(self, Vector3(-5.5, 7.34, fz + 0.52), Color("#ffe08a"), 3.0, 0.0, -1, 4.2, 1.9)
	_beacon(self, Vector3(5.5, 7.34, fz + 0.52), Color("#ffe08a"), 3.0, PI, -1, 4.2, 1.9)
	for ci: int in 5:
		var mat: Material = _mat_white if ci % 2 == 0 else _mat_checker_dark
		_mi(self, _m_checker, Vector3(-3.44 + 1.72 * float(ci), 0.014, fz), mat)
	for gi: int in 3:
		var lx: float = -1.5 + float(gi) * 1.5
		var gm := StandardMaterial3D.new()
		gm.albedo_color = Color("#ffd24a")
		gm.emission_enabled = true
		gm.emission = Color("#ffd24a")
		gm.emission_energy_multiplier = 2.6
		var gmi := _mi(self, _m_high_led, Vector3(lx, 4.6, fz + 0.30), gm)
		gmi.scale = Vector3(2.6, 1.5, 1.0)

## 起跑灯：n_red 盏红灯点亮；green=true 时全排转绿。
func set_start_lamps(n_red: int, green: bool) -> void:
	for i: int in _start_lamps.size():
		var m: StandardMaterial3D = _start_lamps[i]
		if green:
			m.albedo_color = Color("#1be08a")
			m.emission = Color("#3dffb0")
			m.emission_energy_multiplier = 4.4
		elif i < n_red:
			m.albedo_color = Color("#ff2f2f")
			m.emission = Color("#ff2a2a")
			m.emission_energy_multiplier = 3.6
		else:
			m.albedo_color = Color("#3a1620")
			m.emission = Color("#ff3030")
			m.emission_energy_multiplier = 0.10

func _label(parent: Node3D, text: String, pos: Vector3, pixel: float, color: Color, font: Font) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = font
	l.font_size = 64
	l.pixel_size = pixel
	l.modulate = color
	l.outline_size = 10
	l.outline_modulate = Color(0.03, 0.04, 0.1, 1.0)
	l.shaded = false
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	l.position = pos
	parent.add_child(l)

# ---------------------------------------------------------------- 布局生成

func _pick_pattern() -> String:
	var options: Array[String] = ["weave", "weave", "weave", "weave", "hurdle", "hurdle", "limbo", "limbo", "gauntlet", "gauntlet", "free"]
	if _last_pattern == "hurdle" or _last_pattern == "limbo" or _last_pattern == "gauntlet":
		options = ["weave", "weave", "weave", "free"]
	return options[_rng.randi_range(0, options.size() - 1)]

func _generate(content: Node3D, index: int) -> void:
	var start_d: float = float(index) * TILE_LEN
	if start_d >= race_len - 0.01:
		return
	var pattern: String = "weave"
	if index == 0:
		pattern = "start"
	elif index == 1:
		pattern = "free"
	elif start_d >= race_len - TILE_LEN + 0.01:
		pattern = "finish"
	else:
		pattern = _pick_pattern()
	_last_pattern = pattern
	match pattern:
		"start":
			for off: float in [7.0, 9.0, 11.0, 14.0, 16.0, 18.0]:
				_add_token(content, index, start_d, 1, off, 1.0)
		"finish":
			for off: float in [3.0, 5.0, 7.0, 9.0, 11.5, 13.5]:
				_add_token(content, index, start_d, 1, off, 1.0)
		"free":
			_gen_free(content, index, start_d)
		"weave":
			_gen_weave(content, index, start_d)
		"hurdle":
			_gen_hurdle(content, index, start_d)
		"limbo":
			_gen_limbo(content, index, start_d)
		"gauntlet":
			_gen_gauntlet(content, index, start_d)
	if pattern != "start" and pattern != "finish":
		_add_extras(content, index, start_d, pattern)

## 机关与道具箱附加层：加速带 / 弹跳板 / 滑轨移动高墙 / 岔路分流 / 道具箱（仅 mech_on / item_mode 时消耗 _rng，
## 经典回归模式不改变原有赛道布局，保证 coltest 与旧基线一致）。
func _add_extras(content: Node3D, index: int, start_d: float, pattern: String) -> void:
	if index < 2 or start_d >= race_len - TILE_LEN - 0.01:
		return
	var sec: int = section_of(start_d)
	if mech_on:
		if _rng.randf() < 0.58:
			_add_pad(content, index, start_d, _rng.randi_range(0, 2), 2.4, "boost")
		if _rng.randf() < 0.44:
			_add_pad(content, index, start_d, _rng.randi_range(0, 2), 12.1, "jump")
		# 滑轨移动高墙与岔路隔墙同一地块二选一（避免 2 条道被滑墙封死 + 隔墙堵死剩下一道的死局）
		var want_mover: bool = sec >= 1 and _rng.randf() < 0.38
		var want_div: bool = sec >= 1 and (pattern == "weave" or pattern == "free" or pattern == "hurdle") and _rng.randf() < 0.34
		if want_mover and not want_div:
			_try_add_mover(content, index, start_d, 20.6)
		if want_div:
			_try_add_divider(content, index, start_d)
	if item_mode:
		for k: int in 2:
			var off: float = 11.5 if k == 0 else 22.0
			for _try: int in 4:
				var il: int = _rng.randi_range(0, 2)
				if _lane_free_at(start_d, il, off, 2.3):
					_add_item_box(content, index, start_d, il, off)
					break

func _lane_free_at(start_d: float, lane: int, offset: float, radius: float) -> bool:
	var ad: float = start_d + offset
	for o: Dictionary in obstacles:
		if int(o["lane"]) == lane and absf(float(o["d"]) - ad) < radius:
			return false
		if o.has("lanes") and (o["lanes"] as Array).has(lane) and absf(float(o["d"]) - ad) < radius:
			return false
	return true

func _add_pad(content: Node3D, index: int, start_d: float, lane: int, offset: float, kind: String) -> void:
	var lx: float = LANE_X[lane]
	var lz: float = 15.0 - offset
	var col: Color = Color("#38e1ff") if kind == "boost" else Color("#ffc94d")
	var holder := Node3D.new()
	holder.name = "Pad_" + kind
	holder.position = Vector3(lx, 0.0, lz)
	content.add_child(holder)
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(col.r * 0.35, col.g * 0.35, col.b * 0.35, 0.9)
	pm.emission_enabled = true
	pm.emission = col
	pm.emission_energy_multiplier = 0.85
	pm.roughness = 0.4
	var base := MeshInstance3D.new()
	base.mesh = _m_pad
	base.set_surface_override_material(0, pm)
	base.position = Vector3(0.0, 0.03, 0.0)
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(base)
	var cm := StandardMaterial3D.new()
	cm.albedo_color = col
	cm.emission_enabled = true
	cm.emission = col
	cm.emission_energy_multiplier = 2.2
	for k: int in 3:
		var ch := MeshInstance3D.new()
		ch.mesh = _m_pad_chev
		ch.set_surface_override_material(0, cm)
		ch.position = Vector3(0.0, 0.07, 0.9 - float(k) * 0.9)
		ch.rotation_degrees = Vector3(0.0, 0.0, 0.0)
		ch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(ch)
	# 箭头感：两片斜条组成人字形
	for k2: int in 3:
		var cv := MeshInstance3D.new()
		cv.mesh = _m_pad_chev
		cv.set_surface_override_material(0, cm)
		cv.scale = Vector3(0.5, 1.0, 0.5)
		cv.position = Vector3(0.38, 0.07, 0.9 - float(k2) * 0.9)
		cv.rotation_degrees = Vector3(0.0, 32.0, 0.0)
		cv.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(cv)
		var cv2 := MeshInstance3D.new()
		cv2.mesh = _m_pad_chev
		cv2.set_surface_override_material(0, cm)
		cv2.scale = Vector3(0.5, 1.0, 0.5)
		cv2.position = Vector3(-0.38, 0.07, 0.9 - float(k2) * 0.9)
		cv2.rotation_degrees = Vector3(0.0, -32.0, 0.0)
		cv2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(cv2)
	var lbl := String("BOOST  >>") if kind == "boost" else String("JUMP  ^")
	_label(holder, lbl, Vector3(0.0, 0.95, 1.66), 0.0045, col.lightened(0.2), _font_tag)
	_pad_mats.append({"mat": cm, "base": 2.2, "phase": float(index) * 0.7 + float(lane)})
	pads.append({"d": start_d + offset, "lane": lane, "type": kind, "tile": index, "uid": _uid_next, "node": holder, "last_use": {}, "pad": true})
	_uid_next += 1

func _add_item_box(content: Node3D, index: int, start_d: float, lane: int, offset: float) -> void:
	var lx: float = LANE_X[lane]
	var lz: float = 15.0 - offset
	var holder := Node3D.new()
	holder.name = "ItemBox"
	holder.position = Vector3(lx, 1.05, lz)
	content.add_child(holder)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#2a3c7a")
	mat.emission_enabled = true
	mat.emission = Color("#9d7bff")
	mat.emission_energy_multiplier = 1.4
	mat.roughness = 0.25
	mat.metallic = 0.3
	var cube := MeshInstance3D.new()
	cube.mesh = _m_ibox
	cube.set_surface_override_material(0, mat)
	cube.rotation_degrees = Vector3(35.0, 45.0, 0.0)
	holder.add_child(cube)
	var core_mat := StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.albedo_color = Color("#ffe9a8")
	core_mat.emission_enabled = true
	core_mat.emission = Color("#ffe08a")
	core_mat.emission_energy_multiplier = 3.0
	var core := MeshInstance3D.new()
	core.mesh = _m_ibox_core
	core.set_surface_override_material(0, core_mat)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(core)
	# 彩色问号光环：外圈加色软光
	var halo := MeshInstance3D.new()
	halo.mesh = _m_coin_halo
	halo.scale = Vector3(1.45, 1.45, 1.45)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(halo)
	_label(holder, "?", Vector3(0.0, 0.02, 0.62), 0.012, Color("#fff3c4"), _font_title)
	item_boxes.append({"d": start_d + offset, "lane": lane, "y": 1.05, "tile": index, "uid": _uid_next, "node": holder, "taken": false, "box": true})
	_uid_next += 1

func _try_add_mover(content: Node3D, index: int, start_d: float, offset: float) -> void:
	var side: int = _rng.randi_range(0, 1)
	var l_a: int = side
	var l_b: int = side + 1
	var safe_lane: int = 3 - l_a - l_b
	# 滑墙封住两条道时，第三条道必须在整块地砖内完全净空（给玩家/AI 留出明确的躲避走廊），否则可能形成无解死局
	if not _lane_free_at(start_d, safe_lane, 15.0, 12.5):
		return
	if not _lane_free_at(start_d, l_a, offset, 2.8) or not _lane_free_at(start_d, l_b, offset, 2.8):
		return
	var center: float = (LANE_X[l_a] + LANE_X[l_b]) * 0.5
	var lz: float = 15.0 - offset
	var holder := Node3D.new()
	holder.name = "Mover"
	holder.position = Vector3(center, 0.0, lz)
	content.add_child(holder)
	var ph: float = float(index) * 0.8 + 1.3
	_mi(holder, _m_block, Vector3(0.0, 1.25, 0.0), _mat_block)
	_mi(holder, _m_block_edge, Vector3(-0.99, 1.25, 0.0), _mat_block_edge)
	_mi(holder, _m_block_edge, Vector3(0.99, 1.25, 0.0), _mat_block_edge)
	_mi(holder, _m_block_top, Vector3(0.0, 2.56, 0.0), _mat_block_edge)
	_mi(holder, _m_block_gem, Vector3(0.0, 1.56, 0.36), _mat_block_bar, Vector3(0, 0, 45))
	_mi(holder, _m_block_bar, Vector3(0.0, 0.46, 0.36), _mat_block_bar)
	_beacon(holder, Vector3(-0.86, 2.70, 0.0), Color("#c9b5ff"), 2.6, ph, index, 5.8)
	_beacon(holder, Vector3(0.86, 2.70, 0.0), Color("#c9b5ff"), 2.6, ph + PI, index, 5.8)
	_label(holder, "MOVE", Vector3(0.0, 3.12, 0.0), 0.0035, Color("#e4d6ff"), _font_tag)
	obstacles.append({"d": start_d + offset, "lane": l_a, "lanes": [l_a, l_b], "type": "mover", "tile": index, "cleared": false,
		"uid": _uid_next, "x": center, "base_x": center, "amp": absf(LANE_X[l_b] - LANE_X[l_a]) * 0.5,
		"w": 1.15, "phase": ph, "node": holder, "nodes": [holder]})
	_uid_next += 1

func _try_add_divider(content: Node3D, index: int, start_d: float) -> void:
	# 岔路分流：车道 0 与 1 之间的长隔墙（offset 4.5..25.5）——左道是高风险高收益捷径，右两道平稳
	for o: Dictionary in obstacles:
		if int(o["tile"]) != index:
			continue
		if String(o["type"]) == "block" and int(o["lane"]) == 0:
			return
		if o.has("lanes") and (o["lanes"] as Array).has(0):
			return
	var dx: float = -1.2
	var holder := Node3D.new()
	holder.name = "Divider"
	holder.position = Vector3(dx, 0.0, 0.0)
	content.add_child(holder)
	_mi(holder, _m_divider, Vector3(0.0, 1.1, 0.0), _mat_block)
	_mi(holder, _m_divider_edge, Vector3(0.0, 2.22, 0.0), _mat_block_edge)
	_mi(holder, _m_divider_edge, Vector3(0.0, 0.16, 0.0), _mat_gold)
	_label(holder, "SHORTCUT >>", Vector3(0.14, 1.72, 9.2), 0.0045, Color("#ffe08a"), _font_tag)
	# 捷径奖励：左道一串 Token + 21m 处固定低栏（高风险）
	for off: float in [7.5, 9.0, 10.5, 12.0, 13.5]:
		_add_token(content, index, start_d, 0, off, 1.0)
	if _lane_free_at(start_d, 0, 21.0, 2.2):
		_make_obstacle(content, index, start_d, 0, "low", 21.0)
		_add_token(content, index, start_d, 0, 19.7, 2.4)
		_add_token(content, index, start_d, 0, 21.0, 2.65)
		_add_token(content, index, start_d, 0, 22.3, 2.4)
	# 中段再补三枚地面 Token 增加诱惑
	for off2: float in [15.5, 17.0, 18.5]:
		_add_token(content, index, start_d, 0, off2, 1.0)
	obstacles.append({"d": start_d + 15.0, "lane": -1, "type": "divider", "tile": index, "cleared": false,
		"uid": _uid_next, "x": dx, "half_d": 10.5, "nodes": [holder]})
	_uid_next += 1

func _gen_free(content: Node3D, index: int, start_d: float) -> void:
	var la: int = _rng.randi_range(0, 2)
	var lb: int = (la + _rng.randi_range(1, 2)) % 3
	for off: float in [4.0, 6.0, 8.0, 10.0, 12.0, 14.0]:
		_add_token(content, index, start_d, la, off, 1.0)
	for off: float in [18.0, 20.0, 22.0, 24.0]:
		_add_token(content, index, start_d, lb, off, 1.0)

func _gen_weave(content: Node3D, index: int, start_d: float) -> void:
	var safe_lanes: Array[int] = []
	for r: int in ROW_OFFSETS.size():
		var off: float = ROW_OFFSETS[r]
		var safe: int = _rng.randi_range(0, 2)
		if r > 0 and safe == safe_lanes[r - 1]:
			safe = (safe + _rng.randi_range(1, 2)) % 3
		safe_lanes.append(safe)
		for l: int in 3:
			if l == safe:
				continue
			if _rng.randf() < 0.28:
				continue
			var types: Array[String] = ["low", "high", "block"]
			var type: String = types[_rng.randi_range(0, 2)]
			_make_obstacle(content, index, start_d, l, type, off)
			if type == "low":
				_add_token(content, index, start_d, l, off - 1.2, 2.45)
				_add_token(content, index, start_d, l, off, 2.6)
				_add_token(content, index, start_d, l, off + 1.2, 2.45)
		_add_token(content, index, start_d, safe, off - 2.3, 1.0)
		_add_token(content, index, start_d, safe, off + 2.3, 1.0)

func _gen_hurdle(content: Node3D, index: int, start_d: float) -> void:
	for l: int in 3:
		_make_obstacle(content, index, start_d, l, "low", 16.0)
	_add_token(content, index, start_d, 1, 14.6, 2.25)
	_add_token(content, index, start_d, 1, 16.0, 2.65)
	_add_token(content, index, start_d, 1, 17.4, 2.25)
	for off: float in [5.0, 7.0, 9.0, 21.0, 23.0, 25.0]:
		_add_token(content, index, start_d, 1, off, 1.0)

func _gen_limbo(content: Node3D, index: int, start_d: float) -> void:
	for l: int in 3:
		_make_obstacle(content, index, start_d, l, "high", 16.0)
	for l: int in 3:
		_add_token(content, index, start_d, l, 14.5, 1.0)
		_add_token(content, index, start_d, l, 16.0, 1.0)
		_add_token(content, index, start_d, l, 17.5, 1.0)
	for off: float in [5.0, 7.0, 22.0, 24.0]:
		_add_token(content, index, start_d, 1, off, 1.0)

func _gen_gauntlet(content: Node3D, index: int, start_d: float) -> void:
	for l: int in 3:
		_make_obstacle(content, index, start_d, l, "low", 16.0)
	_add_token(content, index, start_d, 1, 14.6, 2.25)
	_add_token(content, index, start_d, 1, 16.0, 2.65)
	_add_token(content, index, start_d, 1, 17.4, 2.25)
	var safe: int = _rng.randi_range(0, 2)
	for l: int in 3:
		if l != safe:
			_make_obstacle(content, index, start_d, l, "block", 26.0)
	for off: float in [18.5, 20.5, 22.5, 24.4]:
		_add_token(content, index, start_d, safe, off, 1.0)

# ---------------------------------------------------------------- 障碍与 Token 节点

func _make_obstacle(content: Node3D, index: int, start_d: float, lane: int, type: String, offset: float) -> void:
	var lx: float = LANE_X[lane]
	var lz: float = 15.0 - offset
	var ph: float = float(index) * 0.9 + float(lane) * 1.7 + offset * 0.11   # 确定性相位（不动 _rng）
	var n0: int = content.get_child_count()
	# 色盲友好：除颜色外再用「形状 + 文字」双编码提示动作（JUMP 跳 / SLIDE 滑 / DODGE 绕）
	var tag_text: String = "JUMP" if type == "low" else ("SLIDE" if type == "high" else "DODGE")
	var tag_col: Color = Color("#fff1d6") if type == "low" else (Color("#ffe3f0") if type == "high" else Color("#efe6ff"))
	var tag_y: float = 1.58 if type == "low" else (2.28 if type == "high" else 3.16)
	_label(content, tag_text, Vector3(lx, tag_y, lz + 0.06), 0.0032, tag_col, _font_tag)
	match type:
		"low":
			_mi(content, _m_low, Vector3(lx, 0.40, lz), _mat_low)
			_mi(content, _m_low_top, Vector3(lx, 0.82, lz), _mat_low_top)
			_mi(content, _m_low_chev, Vector3(lx, 0.45, lz + 0.24), _mat_low_chev)
			_mi(content, _m_low_chev, Vector3(lx, 0.45, lz - 0.24), _mat_low_chev)
			# 顶角一对脉冲琥珀警示灯
			_beacon(content, Vector3(lx - 0.88, 0.93, lz), Color("#ffc24d"), 2.7, ph, index, 5.4)
			_beacon(content, Vector3(lx + 0.88, 0.93, lz), Color("#ffc24d"), 2.7, ph + PI, index, 5.4)
		"high":
			# 限高门：横杆底约 0.98m（站立角色高达 1.1m 会被挡，滑铲姿态 0.6m 可穿过），与碰撞体一致
			_mi(content, _m_high, Vector3(lx, 1.26, lz), _mat_high)
			_mi(content, _m_high_strip, Vector3(lx, 0.99, lz), _mat_high_top)
			_mi(content, _m_post, Vector3(lx - 1.03, 0.83, lz), _mat_post)
			_mi(content, _m_post, Vector3(lx + 1.03, 0.83, lz), _mat_post)
			# 横杆正面追光 LED 三连 + 立柱顶警示灯
			for i: int in 3:
				var led_col: Color = Color("#9ff5ff")
				var lm := StandardMaterial3D.new()
				lm.albedo_color = led_col
				lm.emission_enabled = true
				lm.emission = led_col
				lm.emission_energy_multiplier = 2.4
				var led := _mi(content, _m_high_led, Vector3(lx - 0.56 + float(i) * 0.56, 1.42, lz + 0.225), lm)
				led.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_beacons.append({"mat": lm, "base": 2.4, "phase": ph + float(i) * 0.85, "speed": 6.2, "tile": index})
			_beacon(content, Vector3(lx - 1.03, 1.74, lz), Color("#ff86d2"), 2.8, ph, index, 4.8)
			_beacon(content, Vector3(lx + 1.03, 1.74, lz), Color("#ff86d2"), 2.8, ph + PI, index, 4.8)
		"block":
			_mi(content, _m_block, Vector3(lx, 1.25, lz), _mat_block)
			_mi(content, _m_block_edge, Vector3(lx - 0.99, 1.25, lz), _mat_block_edge)
			_mi(content, _m_block_edge, Vector3(lx + 0.99, 1.25, lz), _mat_block_edge)
			_mi(content, _m_block_top, Vector3(lx, 2.56, lz), _mat_block_edge)
			# 正面菱形徽记 + 上下两条灯带 + 顶角警示灯
			_mi(content, _m_block_gem, Vector3(lx, 1.56, lz + 0.36), _mat_block_bar, Vector3(0, 0, 45))
			_mi(content, _m_block_bar, Vector3(lx, 0.46, lz + 0.36), _mat_block_bar)
			_mi(content, _m_block_bar, Vector3(lx, 2.12, lz + 0.36), _mat_block_bar)
			_beacon(content, Vector3(lx - 0.86, 2.70, lz), Color("#c9b5ff"), 2.6, ph, index, 5.8)
			_beacon(content, Vector3(lx + 0.86, 2.70, lz), Color("#c9b5ff"), 2.6, ph + PI, index, 5.8)
	var nodes: Array[Node3D] = []
	for k: int in range(n0, content.get_child_count()):
		var nd: Node = content.get_child(k)
		if nd is Node3D:
			nodes.append(nd as Node3D)
	obstacles.append({"d": start_d + offset, "lane": lane, "type": type, "tile": index, "cleared": false, "uid": _uid_next, "nodes": nodes})
	_uid_next += 1

func _add_token(content: Node3D, index: int, start_d: float, lane: int, offset: float, y: float) -> void:
	var tn := Node3D.new()
	tn.position = Vector3(LANE_X[lane], y, 15.0 - offset)
	content.add_child(tn)
	var disc := MeshInstance3D.new()
	disc.mesh = _m_coin
	disc.set_surface_override_material(0, _mat_coin)
	disc.rotation_degrees = Vector3(90, 0, 0)
	tn.add_child(disc)
	var rim := MeshInstance3D.new()
	rim.mesh = _m_coin_rim
	rim.set_surface_override_material(0, _mat_coin_rim)
	tn.add_child(rim)
	# 背后加色柔光晕（billboard，脉冲）
	var halo := MeshInstance3D.new()
	halo.mesh = _m_coin_halo
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tn.add_child(halo)
	tokens.append({"d": start_d + offset, "lane": lane, "y": y, "node": tn, "tile": index, "taken": false, "uid": _uid_next})
	_uid_next += 1
	_token_nodes.append(tn)

# ---------------------------------------------------------------- 循环回收

func update_track(player_d: float, dt: float) -> void:
	# 逻辑侧（固定 120Hz 模拟）：地块循环回收 + 滑轨移动高墙的横向位置；纯视觉动画（金币旋转浮动 / 光晕 / 警示灯）见 update_visuals()
	_obs_time += dt
	for o: Dictionary in obstacles:
		if o.has("amp") and not bool(o.get("cleared", false)):
			var nx: float = float(o["base_x"]) + float(o["amp"]) * sin(float(o["w"]) * _obs_time + float(o["phase"]))
			o["x"] = nx
			var mv: Node3D = o.get("node") as Node3D
			if mv != null and is_instance_valid(mv):
				mv.position.x = nx
	for i: int in _tiles.size():
		var td: Dictionary = _tiles[i]
		var idx: int = int(td["index"])
		if (float(idx) + 1.0) * TILE_LEN < player_d - 25.0:
			_recycle_tile(i)

## 逻辑侧用：当前时间（移动障碍预测 / 调试）。

## 渲染侧（每渲染帧一次，用真实 dt）：金币旋转 + 上下浮动、光晕统一脉冲、警示灯 / LED 呼吸闪烁（各自相位）。
func update_visuals(dt: float) -> void:
	_time += dt
	for t: Dictionary in tokens:
		if bool(t["taken"]):
			continue
		var tn: Node3D = t["node"] as Node3D
		if is_instance_valid(tn) and tn.visible:
			tn.rotate_y(dt * 4.0)
			tn.position.y = float(t["y"]) + 0.055 * sin(_time * 2.6 + float(int(t["uid"])) * 0.7)
	if _mat_coin_halo != null:
		_mat_coin_halo.albedo_color = Color(1.0, 0.84, 0.42, 0.22 + 0.09 * sin(_time * 4.0))
	# 道具箱：旋转 + 上下浮动；加速带/弹跳板箭头材质呼吸
	for b: Dictionary in item_boxes:
		if bool(b["taken"]):
			continue
		var bn: Node3D = b["node"] as Node3D
		if bn != null and is_instance_valid(bn) and bn.visible:
			bn.rotation.y += dt * 2.2
			bn.position.y = float(b["y"]) + 0.10 * sin(_time * 3.0 + float(int(b["uid"])) * 0.6)
			bn.scale = Vector3.ONE * (1.0 + 0.05 * sin(_time * 5.0))
	for pm: Dictionary in _pad_mats:
		var pmat: StandardMaterial3D = pm["mat"] as StandardMaterial3D
		if pmat != null:
			pmat.emission_energy_multiplier = float(pm["base"]) * (0.62 + 0.38 * sin(_time * 6.0 + float(pm["phase"])))
	var n_b: int = _beacons.size()
	for bi: int in n_b:
		var b: Dictionary = _beacons[bi]
		var m: StandardMaterial3D = b["mat"] as StandardMaterial3D
		if not is_instance_valid(m):
			continue
		var wave: float = 0.5 + 0.5 * sin(_time * float(b["speed"]) + float(b["phase"]))
		m.emission_energy_multiplier = float(b["base"]) * (0.30 + 0.70 * (wave * wave * (3.0 - 2.0 * wave)))

func _recycle_tile(slot: int) -> void:
	var td: Dictionary = _tiles[slot]
	var old_idx: int = int(td["index"])
	_prune_tile_entries(old_idx)
	var node: Node3D = td["node"] as Node3D
	var content: Node3D = td["content"] as Node3D
	if content != null and is_instance_valid(content):
		node.remove_child(content)
		content.queue_free()
	var new_idx: int = _next_index
	_next_index += 1
	node.position.z = -(float(new_idx) * TILE_LEN + TILE_LEN * 0.5)
	# 跨段回收：静态装饰（路面/车道线/护栏/灯柱配色）按新段主题重建
	var new_theme: int = section_of(float(new_idx) * TILE_LEN)
	if int(td["theme"]) != new_theme:
		var old_st: Node3D = td["static"] as Node3D
		if old_st != null and is_instance_valid(old_st):
			node.remove_child(old_st)
			old_st.queue_free()
		var ns := Node3D.new()
		ns.name = "Static"
		node.add_child(ns)
		_build_tile_static(ns, new_idx % 2, new_theme)
		td["static"] = ns
		td["theme"] = new_theme
	var new_content := Node3D.new()
	new_content.name = "Content%d" % new_idx
	node.add_child(new_content)
	td["index"] = new_idx
	td["content"] = new_content
	_generate(new_content, new_idx)

func _prune_tile_entries(tile_idx: int) -> void:
	var new_obs: Array[Dictionary] = []
	for o: Dictionary in obstacles:
		if int(o["tile"]) != tile_idx:
			new_obs.append(o)
	obstacles = new_obs
	var new_tok: Array[Dictionary] = []
	var new_nodes: Array[Node3D] = []
	for t: Dictionary in tokens:
		if int(t["tile"]) != tile_idx:
			new_tok.append(t)
			if is_instance_valid(t["node"] as Node3D):
				new_nodes.append(t["node"] as Node3D)
	tokens = new_tok
	_token_nodes = new_nodes
	var new_boxes: Array[Dictionary] = []
	for b: Dictionary in item_boxes:
		if int(b["tile"]) != tile_idx:
			new_boxes.append(b)
	item_boxes = new_boxes
	var new_pads: Array[Dictionary] = []
	for p: Dictionary in pads:
		if int(p["tile"]) != tile_idx:
			new_pads.append(p)
	pads = new_pads
	var new_beacons: Array[Dictionary] = []
	for b: Dictionary in _beacons:
		if int(b["tile"]) != tile_idx:
			new_beacons.append(b)
	_beacons = new_beacons
