class_name WorldProps
extends Node3D
## 赛道两侧世界层（挂在 _world 下，与赛道同坐标 x / y / -d）：
##  - 近景：看台台阶 + 观众剪影（MultiMesh 复用）、灯杆、距离牌、全息广告牌（角色头像 + 口号）
##  - 中远景：城市天际线（窗格自发光贴图）、巨型 AI 芯片地标、飞艇
##  - 三段地标：霓虹赛场（霓虹拱门）/ 紫晶回廊（水晶簇 + 传送拱环）/ 黄金冲刺道（金环 + 奖杯广场 + 终点体育场）
##  - 环境粒子随分段变色（星屑 / 紫晶尘 / 金粉），update_ambient() 每渲染帧跟随玩家。

const PORTRAIT_COLS: Array[Color] = [Color("#38e1ff"), Color("#ff5fa2"), Color("#ffd24a"), Color("#9b72ff")]
const SLOGANS: Array[String] = ["AI PARKOUR CUP", "算力全开", "TOKEN 加倍", "六强争霸", "决赛开跑", "为 AI 打 CALL"]

var race_len: float = 780.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _time: float = 0.0
var _crystal_nodes: Array[Dictionary] = []
var _dust: CPUParticles3D = null
var _dust_ramp: Gradient = null
var _cur_dust_sec: int = -1
var _font_disp: Font
var _font_title: Font
var _m_win_warm: ImageTexture
var _m_win_cool: ImageTexture
var _bld_mats: Array[StandardMaterial3D] = []
var _crowd_mm: MultiMesh
var _mat_crowd: StandardMaterial3D
var _mat_frame: StandardMaterial3D
var _mat_dark: StandardMaterial3D
var _mat_gold: StandardMaterial3D
var _mat_white: StandardMaterial3D

func setup(p_race_len: float) -> void:
	race_len = p_race_len
	_rng.seed = 20261226
	_font_disp = _load_font("res://fonts/ZCOOLKuaiLe-Regular.ttf", 0)
	_font_title = _load_font("res://fonts/Orbitron.ttf", 800)
	_make_materials()
	_build_crowd_template()
	_build_skyline()
	_build_stands()
	_build_billboards()
	_build_distance_markers()
	_build_landmarks()
	_build_ambient()

func _load_font(path: String, weight: int) -> Font:
	if ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is Font:
			var fv := FontVariation.new()
			fv.base_font = res as Font
			if weight > 0:
				fv.variation_opentype = {2003265652: weight}
			return fv
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["Microsoft YaHei UI", "Arial Black", "Consolas"])
	sf.font_weight = 800 if weight > 0 else 500
	return sf

func _win_tex(seed_v: int, warm: bool) -> ImageTexture:
	var img := Image.create(16, 24, false, Image.FORMAT_RGB8)
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	for y: int in 24:
		for x: int in 16:
			var base := Color(0.03, 0.04, 0.10)
			if (x % 2 == 1) or (y % 3 == 2) or r.randf() < 0.65:
				img.set_pixel(x, y, base)
			else:
				var lit: bool = r.randf() < 0.42
				if lit:
					var k: float = r.randf_range(0.55, 1.0)
					img.set_pixel(x, y, Color(1.0, 0.82 + 0.12 * float(warm), 0.55 + 0.35 * (0.0 if warm else 1.0)) * k + Color(0, 0.05, 0.12) * (0.0 if warm else 1.0))
				else:
					img.set_pixel(x, y, Color(0.06, 0.08, 0.18))
	return ImageTexture.create_from_image(img)

func _make_materials() -> void:
	_m_win_warm = _win_tex(11, true)
	_m_win_cool = _win_tex(37, false)
	_bld_mats.clear()
	for i: int in 4:
		var m := StandardMaterial3D.new()
		var warm: bool = i % 2 == 0
		m.albedo_texture = _m_win_warm if warm else _m_win_cool
		m.albedo_color = Color(0.55, 0.6, 0.85) if i < 2 else Color(0.45, 0.5, 0.78)
		m.emission_enabled = true
		m.emission_texture = _m_win_warm if warm else _m_win_cool
		m.emission = Color(1.0, 0.86, 0.7) if warm else Color(0.6, 0.85, 1.0)
		m.emission_energy_multiplier = 1.05 if i < 2 else 0.8
		m.uv1_scale = Vector3(2.0 + float(i), 4.0 + float(i * 2), 1.0)
		m.roughness = 0.85
		_bld_mats.append(m)
	_mat_frame = _std(Color("#0b0f26"), 0.6, 0.0)
	_mat_dark = _std(Color("#070a1c"), 0.7, 0.0)
	_mat_gold = _std(Color("#ffcf4d"), 0.35, 1.4)
	_mat_white = _std(Color("#dfe8ff"), 0.4, 1.2)
	_mat_crowd = StandardMaterial3D.new()
	_mat_crowd.vertex_color_use_as_albedo = true
	_mat_crowd.roughness = 0.75
	_mat_crowd.emission_enabled = true
	_mat_crowd.emission = Color(0.25, 0.25, 0.35)
	_mat_crowd.emission_energy_multiplier = 0.25

func _std(color: Color, rough: float = 0.55, em: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	if em > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = em
	return m

func _mi(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO, sc: Vector3 = Vector3.ONE, shadow: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	mi.scale = sc
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	return _mi(parent, bm, pos, mat, rot)

func _text(parent: Node3D, text: String, pos: Vector3, pixel: float, color: Color, font: Font, rot_y: float = 0.0) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = font
	l.font_size = 64
	l.pixel_size = pixel
	l.modulate = color
	l.outline_size = 8
	l.outline_modulate = Color(0.02, 0.03, 0.09, 0.9)
	l.shaded = false
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	l.position = pos
	l.rotation_degrees = Vector3(0.0, rot_y, 0.0)
	parent.add_child(l)
	return l

# ---------------------------------------------------------------- 观众模板（MultiMesh，被所有看台复用）

func _build_crowd_template() -> void:
	var cols: Array[Color] = []
	for r: Dictionary in AiCharacters.ROSTER:
		cols.append(r["color"] as Color)
	cols.append_array([Color("#ff5fa2"), Color("#7fe9ff"), Color("#ffe08a"), Color("#d9a2ff"), Color("#6ee7a8")])
	var rows: int = 3
	var per_row: int = 30
	_crowd_mm = MultiMesh.new()
	_crowd_mm.transform_format = MultiMesh.TRANSFORM_3D
	_crowd_mm.use_colors = true
	var bm := BoxMesh.new()
	bm.size = Vector3(0.34, 0.62, 0.30)
	_crowd_mm.mesh = bm
	_crowd_mm.instance_count = rows * per_row
	var idx: int = 0
	for row: int in rows:
		for k: int in per_row:
			var x: float = 0.65 + float(row) * 1.16 + _rng.randf_range(-0.12, 0.12)
			var z: float = -5.7 + float(k) * 0.40 + (0.2 if row % 2 == 1 else 0.0)
			var y: float = 1.0 + float(row) * 0.72 + _rng.randf_range(0.0, 0.10)
			var basis := Basis.IDENTITY.scaled(Vector3(1.0, _rng.randf_range(0.86, 1.12), 1.0))
			_crowd_mm.set_instance_transform(idx, Transform3D(basis, Vector3(x, y, z)))
			var c: Color = cols[_rng.randi_range(0, cols.size() - 1)]
			_crowd_mm.set_instance_color(idx, Color(c.r * 0.72 + 0.08, c.g * 0.72 + 0.08, c.b * 0.72 + 0.1))
			idx += 1

func _add_stand(d: float, side: int, scale_f: float = 1.0) -> void:
	var stand := Node3D.new()
	stand.position = Vector3(float(side) * 9.6, 0.0, -d)
	stand.rotation_degrees = Vector3(0.0, 0.0 if side > 0 else 180.0, 0.0)
	stand.scale = Vector3.ONE * scale_f
	add_child(stand)
	for i: int in 3:
		var c := _std(Color("#0d1330") if i % 2 == 0 else Color("#131a3e"), 0.7)
		_box(stand, Vector3(1.18, 0.56 + 0.1 * float(i), 13.0), Vector3(0.62 + float(i) * 1.16, 0.44 + float(i) * 0.36, 0.0), c)
	# 后墙看板（品牌色灯带）
	_box(stand, Vector3(0.24, 3.4, 13.4), Vector3(3.92, 2.2, 0.0), _std(Color("#151c46"), 0.55))
	_box(stand, Vector3(0.10, 0.16, 13.4), Vector3(3.78, 3.86, 0.0), _std(Color("#7fe9ff"), 0.3, 1.6))
	_box(stand, Vector3(0.10, 0.10, 13.4), Vector3(3.78, 1.15, 0.0), _std(Color("#ff5fa2"), 0.3, 1.3))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = _crowd_mm
	mmi.material_override = _mat_crowd
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stand.add_child(mmi)

func _build_stands() -> void:
	# 起跑看台 + 每 ~90m 一座 + 终点体育场（更大）
	var ds: Array[float] = [26.0, 118.0, 205.0, 292.0, 386.0, 472.0, 566.0, 648.0, 728.0, 752.0, 774.0]
	for d: float in ds:
		for side: int in [-1, 1]:
			var big: float = 1.32 if d >= 728.0 else (1.08 if d == 26.0 else 1.0)
			_add_stand(d, side, big)

# ---------------------------------------------------------------- 城市天际线 + 飞艇

func _build_skyline() -> void:
	var d: float = -10.0
	while d < race_len + 60.0:
		for side: int in [-1, 1]:
			var n: int = _rng.randi_range(2, 3)
			for k: int in n:
				var w: float = _rng.randf_range(4.5, 9.0)
				var h: float = _rng.randf_range(9.0, 30.0) * (1.15 if d > 500.0 else 1.0)
				var dep: float = _rng.randf_range(5.0, 8.5)
				var x: float = float(side) * _rng.randf_range(15.5 + float(k) * 7.5, 22.0 + float(k) * 8.0)
				var z: float = -(d + float(k) * _rng.randf_range(4.0, 9.0) + _rng.randf_range(-2.0, 2.0))
				var mat: StandardMaterial3D = _bld_mats[_rng.randi_range(0, _bld_mats.size() - 1)]
				_box(self, Vector3(w, h, dep), Vector3(x, h * 0.5 - 0.45, z), mat)
				# 楼顶霓虹冠
				if _rng.randf() < 0.55:
					var nc: Color = PORTRAIT_COLS[_rng.randi_range(0, PORTRAIT_COLS.size() - 1)]
					_box(self, Vector3(w * 0.7, 0.16, dep * 0.7), Vector3(x, h + 0.05, z), _std(nc, 0.3, 1.8))
				if _rng.randf() < 0.3:
					_box(self, Vector3(0.12, 2.4, 0.12), Vector3(x, h + 1.2, z), _std(Color("#ff5a6e"), 0.3, 2.2))
		d += _rng.randf_range(14.0, 20.0)
	# 飞艇两艘（缓慢悬浮，低多边形）
	for ai: int in 2:
		var ad: float = 240.0 if ai == 0 else 610.0
		var air := Node3D.new()
		air.position = Vector3(-22.0 if ai == 0 else 24.0, 25.0 + float(ai) * 3.0, -ad)
		add_child(air)
		var hull := SphereMesh.new()
		hull.radius = 3.0
		hull.height = 6.0
		_mi(air, hull, Vector3.ZERO, _std(Color("#dfe6ff"), 0.5, 0.35), Vector3.ZERO, Vector3(2.2, 0.72, 0.78))
		_box(air, Vector3(2.4, 1.0, 3.2), Vector3(0.0, -1.7, 0.0), _std(Color("#121a3c"), 0.6))
		_box(air, Vector3(0.3, 1.5, 2.0), Vector3(5.6, 0.5, 0.0), _std(Color("#ffd24a"), 0.3, 1.5))
		_crystal_nodes.append({"node": air, "kind": "airship", "base_y": air.position.y, "phase": float(ai) * 1.7})

# ---------------------------------------------------------------- 全息广告牌

func _build_billboards() -> void:
	var defs: Array = [
		[88.0, -1, 0], [152.0, 1, 1], [236.0, -1, 2], [318.0, 1, 3],
		[402.0, -1, 4], [486.0, 1, 5], [586.0, -1, 0], [670.0, 1, 2], [742.0, -1, 3],
	]
	var bi: int = 0
	for df: Array in defs:
		_make_billboard(float(df[0]), int(df[1]), int(df[2]), bi)
		bi += 1

func _make_billboard(d: float, side: int, char_idx: int, seq: int) -> void:
	var roster: Dictionary = AiCharacters.ROSTER[clampi(char_idx, 0, AiCharacters.ROSTER.size() - 1)]
	var col: Color = roster["color"] as Color
	var bb := Node3D.new()
	bb.position = Vector3(float(side) * 10.8, 5.9, -d)
	bb.rotation_degrees = Vector3(0.0, -float(side) * 26.0, 0.0)
	add_child(bb)
	# 支架 + 画框
	_box(bb, Vector3(0.3, 4.2, 0.3), Vector3(0.0, -3.4, -0.25), _mat_dark)
	_box(bb, Vector3(6.6, 3.9, 0.28), Vector3(0.0, 0.0, 0.0), _mat_frame)
	_box(bb, Vector3(6.7, 0.14, 0.32), Vector3(0.0, 1.95, 0.02), _std(col, 0.3, 1.7))
	_box(bb, Vector3(6.7, 0.14, 0.32), Vector3(0.0, -1.95, 0.02), _std(PORTRAIT_COLS[seq % PORTRAIT_COLS.size()], 0.3, 1.5))
	var panel_mat := _std(Color(col.r * 0.16 + 0.02, col.g * 0.16 + 0.02, col.b * 0.16 + 0.05), 0.4, 0.45)
	_box(bb, Vector3(6.2, 3.5, 0.08), Vector3(0.0, 0.0, 0.16), panel_mat)
	# 角色头像（设定图圆角立绘，自发光不受光照影响）
	var pid: String = String(roster["id"])
	var pp: String = "res://ui/portraits/%s.png" % pid
	if ResourceLoader.exists(pp):
		var tex: Resource = load(pp)
		if tex is Texture2D:
			var pm := StandardMaterial3D.new()
			pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			pm.albedo_texture = tex as Texture2D
			pm.albedo_color = Color(1, 1, 1, 1)
			pm.cull_mode = BaseMaterial3D.CULL_DISABLED
			var q := QuadMesh.new()
			q.size = Vector2(2.75, 2.75)
			q.material = pm
			_mi(bb, q, Vector3(-1.55, 0.0, 0.22), pm)
	# 名字 + 一句话
	_text(bb, String(roster["name"]), Vector3(1.15, 0.62, 0.22), 0.0072, col.lightened(0.32), _font_title)
	_text(bb, String(roster["title"]), Vector3(1.15, -0.25, 0.22), 0.0052, Color("#eaf2ff"), _font_disp)
	_text(bb, SLOGANS[seq % SLOGANS.size()], Vector3(1.15, -1.05, 0.22), 0.0044, Color("#ffe08a"), _font_disp)
	# 顶部小灯条
	_box(bb, Vector3(4.6, 0.10, 0.2), Vector3(0.0, 2.12, 0.12), _mat_white)

# ---------------------------------------------------------------- 100m 距离牌

func _build_distance_markers() -> void:
	var dm: float = 100.0
	while dm < race_len - 20.0:
		var side: int = 1 if int(dm / 100.0) % 2 == 1 else -1
		var g := Node3D.new()
		g.position = Vector3(float(side) * 5.15, 0.0, -dm)
		add_child(g)
		_box(g, Vector3(0.14, 3.6, 0.14), Vector3(0.0, 1.8, 0.0), _mat_dark)
		_box(g, Vector3(1.55, 0.78, 0.10), Vector3(0.0, 3.35, 0.0), _std(Color("#141a44"), 0.45, 0.25))
		_box(g, Vector3(1.68, 0.10, 0.14), Vector3(0.0, 3.77, 0.0), _mat_gold)
		_text(g, "%d m" % int(dm), Vector3(0.0, 3.34, 0.09), 0.0046, Color("#ffe08a"), _font_title)
		_text(g, "SEGMENT %d" % (RaceTrack.section_of(dm) + 1), Vector3(0.0, 2.86, 0.0), 0.0028, Color("#9fe6ff"), _font_title)
		dm += 100.0

# ---------------------------------------------------------------- 分段地标

func _build_landmarks() -> void:
	# 第 1 段：霓虹拱门 ×2 + 巨型 AI 芯片地标（左侧）
	for rd: Array in [[104.0, Color("#38e1ff"), Color("#ff5fa2")], [196.0, Color("#7fe9ff"), Color("#9b72ff")]]:
		_make_arch(float(rd[0]), rd[1] as Color, rd[2] as Color, 4.9)
	# AI 芯片地标
	var chip := Node3D.new()
	chip.position = Vector3(-13.5, 0.0, -140.0)
	add_child(chip)
	_box(chip, Vector3(0.6, 6.0, 0.6), Vector3(0.0, 3.0, 0.0), _mat_dark)
	var chip_body := _std(Color("#0e1433"), 0.35, 0.15)
	_box(chip, Vector3(6.4, 0.9, 6.4), Vector3(0.0, 6.9, 0.0), chip_body, Vector3(0, 0, 8.0))
	for i: int in 4:
		for j: int in 4:
			var px: float = -2.4 + float(i) * 1.6
			var pz: float = -2.4 + float(j) * 1.6
			_box(chip, Vector3(0.16, 0.5, 0.16), Vector3(px, 6.05, pz), _mat_gold, Vector3(0, 0, 8.0))
			_box(chip, Vector3(0.16, 0.5, 0.16), Vector3(px, 7.78, pz), _mat_gold, Vector3(0, 0, 8.0))
	new_label(chip, "AI", Vector3(0.0, 9.15, 0.2), 0.022, Color("#7fe9ff"), _font_title)
	_box(chip, Vector3(7.0, 0.12, 7.0), Vector3(0.0, 9.85, 0.0), _std(Color("#38e1ff"), 0.3, 1.9), Vector3(0, 0, 8.0))
	# 第 2 段：水晶簇 + 传送拱环
	var cd: Array[float] = [290.0, 336.0, 388.0, 444.0, 498.0, 532.0]
	for d: float in cd:
		for side: int in [-1, 1]:
			_make_crystal_cluster(d + _rng.randf_range(-4.0, 4.0), side, _rng.randf_range(8.6, 11.0))
	for d2: float in [316.0, 418.0, 516.0]:
		_make_crystal_arch(d2, 4.95)
	# 第 3 段：金环 + 金柱列 + 奖杯广场 + 终点灯塔
	for gd: float in [560.0, 618.0, 676.0]:
		_make_gold_arch(gd, 5.05)
	for od: float in [552.0, 580.0, 606.0, 634.0]:
		for side2: int in [-1, 1]:
			var ob := Node3D.new()
			ob.position = Vector3(float(side2) * 7.2, 0.0, -od)
			add_child(ob)
			_box(ob, Vector3(0.85, 5.2, 0.85), Vector3(0.0, 2.6, 0.0), _std(Color("#2a2244"), 0.35, 0.15))
			_box(ob, Vector3(0.95, 0.22, 0.95), Vector3(0.0, 5.3, 0.0), _mat_gold)
			_box(ob, Vector3(0.96, 0.14, 0.96), Vector3(0.0, 2.9, 0.0), _std(Color("#ffb347"), 0.3, 1.7))
			_box(ob, Vector3(0.40, 1.5, 0.06), Vector3(0.0, 4.2, 0.46), _std(Color("#ffd98a"), 0.3, 1.6))
	_make_trophy_plaza(706.0)
	# 终点体育场灯塔（四座高塔 + 强光顶）
	for fx: float in [-8.4, 8.4]:
		for fz: float in [-748.0, -780.0]:
			var tw := Node3D.new()
			tw.position = Vector3(fx, 0.0, fz)
			add_child(tw)
			_box(tw, Vector3(0.55, 11.5, 0.55), Vector3(0.0, 5.75, 0.0), _mat_frame)
			_box(tw, Vector3(1.6, 0.5, 0.5), Vector3(0.0, 11.6, 0.0), _mat_white)
			_box(tw, Vector3(1.9, 0.16, 0.9), Vector3(0.0, 11.95, 0.0), _mat_gold)
			_box(tw, Vector3(0.5, 0.5, 0.5), Vector3(0.0, 11.55, 0.38), _std(Color("#fff6d8"), 0.2, 3.2))

func new_label(parent: Node3D, text: String, pos: Vector3, pixel: float, color: Color, font: Font) -> Label3D:
	return _text(parent, text, pos, pixel, color, font)

func _make_arch(d: float, c1: Color, c2: Color, radius: float) -> void:
	var tm := TorusMesh.new()
	tm.inner_radius = radius
	tm.outer_radius = radius + 0.26
	tm.rings = 48
	tm.ring_segments = 8
	_mi(self, tm, Vector3(0.0, 4.7, -d), _std(c1, 0.3, 1.5), Vector3(90.0, 0.0, 0.0))
	var tm2 := TorusMesh.new()
	tm2.inner_radius = radius + 0.34
	tm2.outer_radius = radius + 0.46
	tm2.rings = 48
	tm2.ring_segments = 6
	_mi(self, tm2, Vector3(0.0, 4.7, -d - 0.6), _std(c2, 0.3, 1.25), Vector3(90.0, 0.0, 0.0))

func _make_crystal_arch(d: float, radius: float) -> void:
	var tm := TorusMesh.new()
	tm.inner_radius = radius
	tm.outer_radius = radius + 0.30
	tm.rings = 48
	tm.ring_segments = 8
	_mi(self, tm, Vector3(0.0, 4.65, -d), _std(Color("#b47bff"), 0.25, 1.35), Vector3(90.0, 0.0, 0.0))
	for k: int in 5:
		var ang: float = PI * (0.12 + 0.19 * float(k))
		_make_crystal_shard(self, Vector3(cos(ang) * (radius - 0.2), 4.65 + sin(ang) * (radius - 0.2), -d), _rng.randf_range(0.5, 0.95), Color("#d9a2ff"), _rng.randf_range(0.8, 1.5), 1.2)

func _make_gold_arch(d: float, radius: float) -> void:
	var tm := TorusMesh.new()
	tm.inner_radius = radius
	tm.outer_radius = radius + 0.34
	tm.rings = 48
	tm.ring_segments = 10
	_mi(self, tm, Vector3(0.0, 4.8, -d), _std(Color("#ffcf4d"), 0.3, 1.7), Vector3(90.0, 0.0, 0.0))
	for s: int in 6:
		var ang2: float = float(s) * TAU / 6.0
		_box(self, Vector3(0.22, 0.22, 0.22), Vector3(cos(ang2) * (radius + 0.17), 4.8 + sin(ang2) * (radius + 0.17), -d), _std(Color("#fff2c0"), 0.2, 3.0))

func _make_crystal_shard(parent: Node3D, pos: Vector3, h: float, color: Color, tilt: float, sc: float) -> void:
	var pm := PrismMesh.new()
	pm.size = Vector3(0.62 * sc, h * 2.4, 0.62 * sc)
	pm.left_to_right = 0.5
	var mat := _std(color, 0.2, 1.45)
	var mi := _mi(parent, pm, pos, mat)
	mi.rotation_degrees = Vector3(_rng.randf_range(-9.0, 9.0), _rng.randf_range(0.0, 60.0), tilt * 11.0)

func _make_crystal_cluster(d: float, side: int, xoff: float) -> void:
	var base := Node3D.new()
	base.position = Vector3(float(side) * xoff, 0.0, -d)
	add_child(base)
	_box(base, Vector3(3.4, 0.35, 3.4), Vector3(0.0, 0.18, 0.0), _std(Color("#1c1540"), 0.5, 0.1))
	var cols: Array[Color] = [Color("#b47bff"), Color("#ff7fd0"), Color("#7fd8ff")]
	for k: int in 5:
		var h: float = _rng.randf_range(1.1, 2.6) if k > 0 else _rng.randf_range(2.6, 3.6)
		var ox: float = _rng.randf_range(-1.0, 1.0)
		var oz: float = _rng.randf_range(-1.0, 1.0)
		_make_crystal_shard(base, Vector3(ox, h * 0.82, oz), h, cols[k % cols.size()], _rng.randf_range(-2.0, 2.0), _rng.randf_range(0.9, 1.5))
	_crystal_nodes.append({"node": base, "kind": "crystal", "base_y": 0.0, "phase": d * 0.05, "d": d})
	# 悬浮的小水晶（缓慢自转）
	var fl := Node3D.new()
	fl.position = Vector3(float(side) * (xoff - 2.0), 0.0, -d - 2.0)
	add_child(fl)
	_make_crystal_shard(fl, Vector3(0.0, 6.6, 0.0), 0.75, Color("#d9a2ff"), 0.6, 0.9)
	_make_crystal_shard(fl, Vector3(0.8, 8.2, 0.3), 0.5, Color("#7fd8ff"), -0.8, 0.7)
	_crystal_nodes.append({"node": fl, "kind": "float", "base_y": 0.0, "phase": d * 0.09 + float(side), "d": d})

func _make_trophy_plaza(d: float) -> void:
	var t := Node3D.new()
	t.position = Vector3(10.6, 0.0, -d)
	add_child(t)
	_box(t, Vector3(4.2, 1.2, 4.2), Vector3(0.0, 0.6, 0.0), _std(Color("#241c38"), 0.4, 0.2))
	_box(t, Vector3(4.5, 0.16, 4.5), Vector3(0.0, 1.26, 0.0), _mat_gold)
	var gold := _std(Color("#ffd24a"), 0.28, 1.5)
	var cm := CylinderMesh.new()
	cm.top_radius = 1.9
	cm.bottom_radius = 0.55
	cm.height = 2.2
	_mi(t, cm, Vector3(0.0, 3.2, 0.0), gold)
	var cm2 := CylinderMesh.new()
	cm2.top_radius = 0.42
	cm2.bottom_radius = 0.70
	cm2.height = 1.4
	_mi(t, cm2, Vector3(0.0, 1.95, 0.0), gold)
	var tor := TorusMesh.new()
	tor.inner_radius = 1.86
	tor.outer_radius = 2.12
	tor.rings = 40
	tor.ring_segments = 10
	_mi(t, tor, Vector3(0.0, 4.3, 0.0), _std(Color("#fff0b0"), 0.25, 2.0))
	for hx: float in [-2.25, 2.25]:
		var htor := TorusMesh.new()
		htor.inner_radius = 0.62
		htor.outer_radius = 0.80
		htor.rings = 24
		htor.ring_segments = 8
		_mi(t, htor, Vector3(hx, 3.35, 0.0), gold, Vector3(0.0, 0.0, 90.0))
	_text(t, "CHAMPION", Vector3(0.0, 6.1, 0.4), 0.0105, Color("#ffe08a"), _font_title, -24.0)
	# 四周金色光柱
	for k: int in 4:
		var a: float = float(k) * PI * 0.5 + PI * 0.25
		_box(t, Vector3(0.22, 3.0, 0.22), Vector3(cos(a) * 3.2, 1.5, sin(a) * 3.2), _std(Color("#ffe08a"), 0.3, 1.6))

# ---------------------------------------------------------------- 环境粒子（跟随玩家附近飘散）

func _build_ambient() -> void:
	_dust = CPUParticles3D.new()
	_dust.name = "AmbientDust"
	_dust.amount = 64
	_dust.lifetime = 4.5
	_dust.preprocess = 4.5
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dust.emission_box_extents = Vector3(11.0, 4.0, 12.0)
	_dust.direction = Vector3(0.25, -0.4, 0.6)
	_dust.spread = 55.0
	_dust.gravity = Vector3(0.1, -0.55, 0.25)
	_dust.initial_velocity_min = 0.3
	_dust.initial_velocity_max = 1.1
	_dust.scale_amount_min = 0.05
	_dust.scale_amount_max = 0.15
	_dust.angle_min = 0.0
	_dust.angle_max = 360.0
	_dust.angular_velocity_min = -50.0
	_dust.angular_velocity_max = 50.0
	_dust.color = Color("#b9c8ff")
	_dust_ramp = Gradient.new()
	_dust_ramp.offsets = PackedFloat32Array([0.0, 0.2, 0.72, 1.0])
	_dust_ramp.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.65), Color(1, 1, 1, 0.0)])
	_dust.color_ramp = _dust_ramp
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
	_dust.mesh = q
	add_child(_dust)

## 每渲染帧：粒子跟随玩家前方 + 按分段切换飘散物配色；水晶/飞艇轻微起伏。
func update_ambient(player_d: float, section: int, dt: float) -> void:
	_time += dt
	if _dust != null:
		_dust.position = Vector3(0.0, 6.0, -(player_d + 15.0))
		if section != _cur_dust_sec:
			_cur_dust_sec = section
			if section == 0:
				_dust.color = Color("#a9c8ff")
				_dust.gravity = Vector3(0.1, -0.35, 0.3)
			elif section == 1:
				_dust.color = Color("#d9a2ff")
				_dust.gravity = Vector3(0.2, -0.15, 0.4)
			else:
				_dust.color = Color("#ffe08a")
				_dust.gravity = Vector3(0.15, -0.45, 0.5)
	for cd: Dictionary in _crystal_nodes:
		var n: Node3D = cd["node"] as Node3D
		if n == null or not is_instance_valid(n):
			continue
		var kind: String = String(cd["kind"])
		var ph: float = float(cd["phase"])
		if kind == "airship":
			n.position.y = float(cd["base_y"]) + 0.6 * sin(_time * 0.5 + ph)
			n.position.x += sin(_time * 0.2 + ph) * dt * 1.4
		elif kind == "float":
			n.position.y = 0.35 * sin(_time * 1.3 + ph)
			n.rotation.y = _time * 0.35 + ph
		elif kind == "crystal":
			n.rotation.y = 0.08 * sin(_time * 0.6 + ph)
