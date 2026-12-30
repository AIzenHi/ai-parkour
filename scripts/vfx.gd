class_name Vfx
extends Node3D
## 纯代码合成的动作特效池（零素材）：跳跃/落地尘环、滑铲拖尾、吃币金光、撞击火花、
## 角色碰撞冲击环、变道气浪、冲线彩带礼花与 "+1 / BONK!" 浮字。
## 全部特效都挂在 _world 下，坐标与赛道/选手一致：x 横向、y 向上、-d 纵深。

const MAX_PULSES: int = 72

var _ring_tex: GradientTexture2D
var _dot_tex: GradientTexture2D
var _spark_mesh: QuadMesh
var _fade_ramp: Gradient
var _pulses: Array[Dictionary] = []
var _bursts: Array[Dictionary] = []
var _specials: Array[Dictionary] = []
static var _soft_cache: GradientTexture2D = null

func _ready() -> void:
	_ring_tex = _radial_tex([0.0, 0.50, 0.66, 0.80, 1.0], [
		Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.0), Color(1, 1, 1, 1.0), Color(1, 1, 1, 0.42), Color(1, 1, 1, 0.0)])
	_dot_tex = _radial_tex([0.0, 0.25, 0.55, 1.0], [
		Color(1, 1, 1, 1.0), Color(1, 1, 1, 0.85), Color(1, 1, 1, 0.28), Color(1, 1, 1, 0.0)])
	_fade_ramp = Gradient.new()
	_fade_ramp.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	_fade_ramp.colors = PackedColorArray([Color(1, 1, 1, 1.0), Color(1, 1, 1, 0.88), Color(1, 1, 1, 0.0)])
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _dot_tex
	mat.albedo_color = Color(1, 1, 1, 1)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_receive_shadows = true
	_spark_mesh = QuadMesh.new()
	_spark_mesh.size = Vector2(0.13, 0.13)
	_spark_mesh.material = mat

func _radial_tex(offsets: Array, colors: Array) -> GradientTexture2D:
	var g := Gradient.new()
	var offs := PackedFloat32Array()
	var cols := PackedColorArray()
	offs.resize(offsets.size())
	cols.resize(colors.size())
	for i: int in offsets.size():
		offs[i] = float(offsets[i])
		cols[i] = colors[i] as Color
	g.offsets = offs
	g.colors = cols
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 64
	t.height = 64
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	return t

## 柔光圆斑贴图（径向渐变，中心不透明 → 边缘透明）；静态缓存，供地面光斑/金币光晕/聚光束共用。
static func soft_texture() -> GradientTexture2D:
	if _soft_cache == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.4, 0.76, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1.0), Color(1, 1, 1, 0.62), Color(1, 1, 1, 0.17), Color(1, 1, 1, 0.0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.width = 64
		t.height = 64
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		_soft_cache = t
	return _soft_cache

## 贴地圆形柔光 / 接触阴影（平躺 Quad，配合 Runner 接地感与展厅展台光斑）。
## additive=true 为加色混合（品牌色光斑），false 为普通混合（暗色接触阴影）。
static func ground_disc(color: Color, size: float, additive: bool) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	mat.albedo_texture = soft_texture()
	mat.albedo_color = color
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_receive_shadows = true
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.rotation.x = -PI * 0.5
	return mi

# ---------------------------------------------------------------- 基础图元

## 地面扩散光环（默认平铺在地面，flat=false 时改为面向镜头的光斑）。
func ring(pos: Vector3, color: Color, r0: float, r1: float, life: float = 0.4, flat: bool = true) -> void:
	var mi := _make_quad(pos, _ring_tex, color, not flat, flat)
	var mat: StandardMaterial3D = mi.mesh.material as StandardMaterial3D
	_pulses.append({"type": "ring", "node": mi, "mat": mat, "t": 0.0, "life": life, "s0": r0 * 2.0, "s1": r1 * 2.0, "color": color})

## 柔光闪斑。
func flash(pos: Vector3, color: Color, s0: float, s1: float, life: float = 0.22) -> void:
	var mi := _make_quad(pos, _dot_tex, color, true, false)
	var mat: StandardMaterial3D = mi.mesh.material as StandardMaterial3D
	_pulses.append({"type": "flash", "node": mi, "mat": mat, "t": 0.0, "life": life, "s0": s0, "s1": s1, "color": color})

## 飘字（"+1" / "BONK!" 等）。
func popup(pos: Vector3, text: String, color: Color, rise: float = 0.95, life: float = 0.68) -> void:
	var l := Label3D.new()
	l.text = text
	# 飘字含中文（撞碎!/超车! 等）：显式用打包的 Noto Sans SC，避免网页版缺字/方框
	l.font = AiCharacters.noto_or_system(true)
	l.font_size = 96
	l.pixel_size = 0.0056
	l.modulate = color
	l.outline_size = 22
	l.outline_modulate = Color(0.04, 0.05, 0.12, 0.95)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.shaded = false
	l.position = pos
	add_child(l)
	_pulses.append({"type": "label", "node": l, "t": 0.0, "life": life, "rise": rise, "base": pos, "color": color})

## CPU 粒子爆发（一次性）。
func sparks(pos: Vector3, color: Color, count: int = 14, speed_min: float = 1.6, speed_max: float = 4.2,
		life: float = 0.5, gravity: float = -8.0, spread: float = 180.0, dir: Vector3 = Vector3(0, 1, 0),
		radius: float = 0.2, size: float = 1.0, damping: float = 1.4) -> void:
	var p := CPUParticles3D.new()
	p.amount = count
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.93
	p.randomness = 0.35
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radius
	p.direction = dir.normalized()
	p.spread = spread
	p.initial_velocity_min = speed_min
	p.initial_velocity_max = speed_max
	p.gravity = Vector3(0.0, gravity, 0.0)
	p.damping_min = damping
	p.damping_max = damping * 1.9
	p.scale_amount_min = size * 0.65
	p.scale_amount_max = size * 1.35
	p.angle_min = 0.0
	p.angle_max = 360.0
	p.angular_velocity_min = -200.0
	p.angular_velocity_max = 200.0
	p.color = color
	p.color_ramp = _fade_ramp
	p.mesh = _spark_mesh
	p.position = pos
	add_child(p)
	p.emitting = true
	_bursts.append({"node": p, "t": 0.0, "life": life + 0.3})

func _make_quad(pos: Vector3, tex: Texture2D, color: Color, billboard: bool, flat: bool) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_texture = tex
	mat.albedo_color = color
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_receive_shadows = true
	if billboard:
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.billboard_keep_scale = true
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 1.0)
	q.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	if flat:
		mi.rotation.x = -PI * 0.5
	add_child(mi)
	return mi

func _process(dt: float) -> void:
	var i: int = _pulses.size() - 1
	while i >= 0:
		var d: Dictionary = _pulses[i]
		d["t"] = float(d["t"]) + dt
		var k: float = clampf(float(d["t"]) / float(d["life"]), 0.0, 1.0)
		var node: Node3D = d["node"] as Node3D
		if not is_instance_valid(node) or k >= 1.0:
			if is_instance_valid(node):
				node.queue_free()
			_pulses.remove_at(i)
			i -= 1
			continue
		var typ: String = String(d["type"])
		var col: Color = d["color"] as Color
		if typ == "ring":
			var e: float = 1.0 - pow(1.0 - k, 2.4)
			var s: float = lerpf(float(d["s0"]), float(d["s1"]), e)
			node.scale = Vector3(s, s, 1.0)
			var mat: StandardMaterial3D = d["mat"] as StandardMaterial3D
			mat.albedo_color = Color(col.r, col.g, col.b, pow(1.0 - k, 1.5))
		elif typ == "flash":
			var e2: float = 1.0 - pow(1.0 - k, 2.0)
			var s2: float = lerpf(float(d["s0"]), float(d["s1"]), e2)
			node.scale = Vector3(s2, s2, 1.0)
			var mat2: StandardMaterial3D = d["mat"] as StandardMaterial3D
			mat2.albedo_color = Color(col.r, col.g, col.b, pow(1.0 - k, 2.0))
		elif typ == "label":
			var l: Label3D = node as Label3D
			var base: Vector3 = d["base"] as Vector3
			l.position = base + Vector3(0.0, float(d["rise"]) * (1.0 - pow(1.0 - k, 2.0)), 0.0)
			var pop: float = 0.72 + 0.36 * clampf(k * 6.0, 0.0, 1.0)
			l.pixel_size = 0.0056 * pop
			l.modulate = Color(col.r, col.g, col.b, 1.0 - smoothstep(0.55, 1.0, k))
		i -= 1
	var j: int = _bursts.size() - 1
	while j >= 0:
		var b: Dictionary = _bursts[j]
		b["t"] = float(b["t"]) + dt
		if float(b["t"]) >= float(b["life"]):
			var bn: Node = b["node"] as Node
			if is_instance_valid(bn):
				bn.queue_free()
			_bursts.remove_at(j)
		j -= 1
	var si: int = _specials.size() - 1
	while si >= 0:
		var sd: Dictionary = _specials[si]
		sd["t"] = float(sd["t"]) + dt
		var st: float = float(sd["t"])
		var slife: float = float(sd["life"])
		var snode: Node3D = sd["node"] as Node3D
		if not is_instance_valid(snode) or st >= slife:
			if is_instance_valid(snode):
				snode.queue_free()
			_specials.remove_at(si)
			si -= 1
			continue
		var env_a: float = smoothstep(0.0, 0.35, st) * (1.0 - smoothstep(slife - 0.95, slife, st))
		var styp: String = String(sd["type"])
		if styp == "beam":
			snode.rotation.y = sin(st * 0.85) * 0.55
			var mats: Array = sd["mats"] as Array
			for k: int in mats.size():
				var m: StandardMaterial3D = mats[k] as StandardMaterial3D
				var base: Color = m.get_meta("base_col") as Color
				m.albedo_color = Color(base.r, base.g, base.b, base.a * env_a * (0.80 + 0.20 * sin(st * 5.0 + float(k) * 1.3)))
		elif styp == "trophy":
			var bq: float = 0.25 + 0.95 * clampf(st / 0.55, 0.0, 1.0)
			if st < 0.55:
				var tt: float = clampf(st / 0.55, 0.0, 1.0)
				var u: float = tt - 1.0
				bq = 0.25 + 0.95 * (1.0 + 2.70158 * u * u * u + 1.70158 * u * u)
			var tease: float = clampf(1.0 - smoothstep(slife - 0.85, slife, st), 0.0, 1.0)
			snode.scale = Vector3.ONE * maxf(bq * (0.55 + 0.45 * tease), 0.01)
			snode.rotation.y += dt * 1.8
			var rise: float = 0.42 * smoothstep(0.0, 0.5, st)
			snode.position.y = float(sd["base_y"]) + rise + 0.075 * sin(st * 2.6)
			var acc: float = float(sd.get("spark_acc", 0.0)) + dt
			if acc >= 0.26 and st > 0.4 and st < slife - 1.1:
				acc = 0.0
				var tc: Color = sd["color"] as Color
				sparks(snode.position + Vector3(randf_range(-0.32, 0.32), randf_range(-0.28, 0.38), 0.15), tc.lightened(0.25), 4, 0.4, 1.4, 0.55, 1.4, 180.0, Vector3(0, 1, 0), 0.15, 0.55, 1.0)
			sd["spark_acc"] = acc
		si -= 1

# ---------------------------------------------------------------- 组合特效

func fx_start(pos: Vector3) -> void:
	ring(pos + Vector3(0, 0.04, 0), Color("#ffd24a"), 0.25, 1.9, 0.55)
	flash(pos + Vector3(0, 0.7, 0), Color("#ffe9a8"), 0.6, 2.6, 0.3)
	sparks(pos + Vector3(0, 0.12, 0), Color("#ffd24a"), 24, 2.0, 4.2, 0.55, -6.0, 75.0, Vector3(0, 1, 0), 0.3, 1.0)

func fx_jump(pos: Vector3, color: Color) -> void:
	ring(pos + Vector3(0, 0.04, 0), color, 0.2, 1.05, 0.34)
	sparks(pos + Vector3(0, 0.06, 0), color, 10, 0.8, 2.0, 0.32, -2.0, 70.0, Vector3(0, 1, 0), 0.16, 0.75, 2.2)

func fx_land(pos: Vector3, color: Color) -> void:
	ring(pos + Vector3(0, 0.04, 0), color, 0.3, 1.4, 0.42)
	ring(pos + Vector3(0, 0.04, 0), Color("#ffffff"), 0.15, 0.82, 0.26)
	sparks(pos + Vector3(0, 0.05, 0), color, 14, 0.9, 2.2, 0.42, -5.0, 85.0, Vector3(0, 1, 0), 0.25, 0.85, 2.4)

func fx_slide(pos: Vector3, color: Color) -> void:
	ring(pos + Vector3(0, 0.05, 0.1), color, 0.3, 1.55, 0.5)
	sparks(pos + Vector3(0, 0.12, 0.5), color, 18, 2.0, 4.6, 0.5, -3.5, 42.0, Vector3(0, 0.45, 1.0), 0.22, 0.95, 1.6)

func fx_slide_trail(pos: Vector3, color: Color) -> void:
	sparks(pos + Vector3(0, 0.08, 0.5), color, 4, 0.7, 1.7, 0.28, -2.0, 38.0, Vector3(0, 0.5, 1.0), 0.2, 0.8, 2.6)

func fx_token(pos: Vector3, color: Color, pop_text: String = "+1") -> void:
	ring(pos, color, 0.15, 0.95, 0.3)
	flash(pos, color, 0.4, 1.5, 0.22)
	sparks(pos, color, 12, 1.6, 3.2, 0.45, -4.0, 180.0, Vector3(0, 1, 0), 0.12, 0.8, 1.2)
	if pop_text != "":
		popup(pos + Vector3(0.0, 0.35, 0.0), pop_text, Color("#ffe27a"), 0.95, 0.66)

func fx_hit(pos: Vector3, color: Color = Color("#ff6b5e")) -> void:
	ring(pos, color, 0.3, 1.9, 0.5)
	ring(pos, Color("#ffd24a"), 0.15, 1.2, 0.34)
	flash(pos, Color("#ffe1c8"), 0.7, 2.8, 0.2)
	sparks(pos, color, 24, 3.0, 7.4, 0.55, -13.0, 170.0, Vector3(0, 1, 0), 0.3, 1.15, 1.0)
	sparks(pos, Color("#ffd24a"), 10, 2.2, 5.0, 0.5, -11.0, 160.0, Vector3(0, 1, 0), 0.25, 0.95, 1.0)

func fx_bump(pos: Vector3, color: Color = Color("#fff2b8")) -> void:
	ring(pos, color, 0.22, 1.45, 0.42)
	ring(pos, Color("#ffffff"), 0.12, 0.82, 0.24)
	flash(pos, Color("#fff7dd"), 0.5, 2.1, 0.18)
	sparks(pos, color, 16, 2.2, 5.2, 0.45, -10.0, 180.0, Vector3(0, 1, 0), 0.22, 1.0, 1.3)
	sparks(pos, Color("#ffffff"), 8, 1.6, 3.6, 0.35, -6.0, 180.0, Vector3(0, 1, 0), 0.2, 0.8, 1.2)

func fx_lane(pos: Vector3, dir: int, color: Color) -> void:
	sparks(pos + Vector3(-float(dir) * 0.3, 0.12, 0.2), color, 8, 0.9, 2.4, 0.32, -1.2, 50.0, Vector3(-float(dir), 0.35, 0.2), 0.15, 0.8, 2.4)
	ring(pos + Vector3(0, 0.04, 0), color, 0.15, 0.82, 0.28)

func fx_confetti(pos: Vector3, color: Color) -> void:
	flash(pos, color, 0.7, 3.0, 0.32)
	sparks(pos, color, 26, 4.0, 8.6, 1.05, -7.0, 85.0, Vector3(0, 1, 0), 0.55, 1.25, 0.6)
	sparks(pos, Color("#ffffff"), 10, 3.0, 6.4, 0.9, -6.0, 85.0, Vector3(0, 1, 0), 0.45, 1.0, 0.6)

func fx_finish(pos: Vector3) -> void:
	var cols: Array[Color] = [Color("#ffd24a"), Color("#ff5fa2"), Color("#5ce1ff"), Color("#9b72ff"), Color("#7dffb2")]
	for i: int in cols.size():
		var c: Color = cols[i]
		var off: Vector3 = Vector3((float(i) - 2.0) * 0.55, 1.6 + float(i % 3) * 0.35, 0.2)
		flash(pos + off, c, 0.5, 2.0, 0.3)
		sparks(pos + off, c, 20, 3.0, 6.6, 0.85, -6.5, 95.0, Vector3(0, 1, 0), 0.35, 1.25, 0.9)
	ring(pos + Vector3(0, 0.05, 0), Color("#ffd24a"), 0.4, 2.9, 0.75)
	ring(pos + Vector3(0, 0.05, 0), Color("#ff5fa2"), 0.25, 2.1, 0.6)


## 冲线冠军聚光束：终点线后排开 9 道扇扫光柱（加色柔光，缓缓左右扫动并呼吸闪烁）。
func fx_beams(center: Vector3, cols: Array[Color]) -> void:
	var g := Node3D.new()
	g.position = center
	add_child(g)
	var mats: Array = []
	for i: int in 7:
		var c: Color = cols[i % cols.size()]
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.albedo_texture = soft_texture()
		mat.albedo_color = Color(c.r, c.g, c.b, 0.0)
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.disable_receive_shadows = true
		mat.set_meta("base_col", Color(c.r, c.g, c.b, 0.19))
		var q := QuadMesh.new()
		q.size = Vector2(0.58 + 0.14 * float(i % 3), 10.6 + 1.2 * float(i % 2))
		q.material = mat
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var fx: float = (float(i) - 3.0) / 3.0
		mi.position = Vector3(fx * 4.9, 5.0, -2.1 + 0.30 * float(i % 2))
		mi.rotation.z = -fx * 0.24
		mi.rotation.y = fx * 0.22
		g.add_child(mi)
		mats.append(mat)
	_specials.append({"type": "beam", "node": g, "t": 0.0, "life": 5.2, "mats": mats})

## 冠军奖杯（纯几何体）：金/银/铜三色，冲线后从角色头顶升起、自转、撒金粉。
func fx_trophy(pos: Vector3, color: Color) -> void:
	var t: Node3D = _build_trophy(color)
	t.position = pos
	add_child(t)
	_specials.append({"type": "trophy", "node": t, "t": 0.0, "life": 6.2, "base_y": pos.y, "color": color, "spark_acc": 0.0})
	flash(pos + Vector3(0, 0.35, 0.2), color.lightened(0.3), 0.6, 2.6, 0.32)
	ring(pos + Vector3(0, 0.05, 0.2), color, 0.25, 1.9, 0.5, false)

func _build_trophy(color: Color) -> Node3D:
	var root := Node3D.new()
	var gold := StandardMaterial3D.new()
	gold.albedo_color = color
	gold.metallic = 0.55
	gold.roughness = 0.28
	gold.emission_enabled = true
	gold.emission = color
	gold.emission_energy_multiplier = 0.5
	var dark := StandardMaterial3D.new()
	dark.albedo_color = color.darkened(0.45)
	dark.metallic = 0.5
	dark.roughness = 0.36
	dark.emission_enabled = true
	dark.emission = color
	dark.emission_energy_multiplier = 0.18
	var em := StandardMaterial3D.new()
	em.albedo_color = Color(1.0, 1.0, 1.0)
	em.emission_enabled = true
	em.emission = color.lightened(0.4)
	em.emission_energy_multiplier = 1.6
	var parts: Array = []
	var bm := CylinderMesh.new(); bm.top_radius = 0.17; bm.bottom_radius = 0.23; bm.height = 0.09; bm.radial_segments = 28
	parts.append([bm, dark, Vector3(0, 0.045, 0), Vector3.ZERO])
	var bm2 := CylinderMesh.new(); bm2.top_radius = 0.13; bm2.bottom_radius = 0.17; bm2.height = 0.055; bm2.radial_segments = 24
	parts.append([bm2, gold, Vector3(0, 0.118, 0), Vector3.ZERO])
	var sm := CylinderMesh.new(); sm.top_radius = 0.035; sm.bottom_radius = 0.06; sm.height = 0.15; sm.radial_segments = 18
	parts.append([sm, gold, Vector3(0, 0.22, 0), Vector3.ZERO])
	var cm := CylinderMesh.new(); cm.top_radius = 0.235; cm.bottom_radius = 0.07; cm.height = 0.32; cm.radial_segments = 32
	parts.append([cm, gold, Vector3(0, 0.45, 0), Vector3.ZERO])
	var rm := TorusMesh.new(); rm.inner_radius = 0.215; rm.outer_radius = 0.262; rm.rings = 32; rm.ring_segments = 10
	parts.append([rm, gold, Vector3(0, 0.61, 0), Vector3(90, 0, 0)])
	for sx: float in [-1.0, 1.0]:
		var hm := TorusMesh.new(); hm.inner_radius = 0.052; hm.outer_radius = 0.086; hm.rings = 20; hm.ring_segments = 8
		parts.append([hm, gold, Vector3(sx * 0.265, 0.47, 0), Vector3(0, 90, 0)])
	var dm := BoxMesh.new(); dm.size = Vector3(0.12, 0.12, 0.03)
	parts.append([dm, em, Vector3(0, 0.47, 0.165), Vector3(0, 0, 45)])
	for p: Array in parts:
		var mi := MeshInstance3D.new()
		mi.mesh = p[0] as Mesh
		mi.set_surface_override_material(0, p[1] as Material)
		mi.position = p[2] as Vector3
		mi.rotation_degrees = p[3] as Vector3
		root.add_child(mi)
	var lt := OmniLight3D.new()
	lt.light_color = color.lightened(0.3)
	lt.light_energy = 1.4
	lt.omni_range = 3.6
	lt.omni_attenuation = 1.3
	lt.position = Vector3(0, 0.55, 0.25)
	lt.shadow_enabled = false
	root.add_child(lt)
	root.scale = Vector3.ONE * 0.25
	return root
