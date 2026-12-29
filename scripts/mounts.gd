class_name Mounts
extends RefCounted
## 四种坐骑变身的程序化模型（纯几何体）：鲸鱼滑板 / 星环飞轮 / 显卡推进器 / 月牙云。
## 朝向：-Z 为赛道前方（与选手一致）；meta "lift" = 角色需要抬高多少站在坐骑上；meta "spin" = 运行时自转的零件。

static func _mat(color: Color, rough: float = 0.45, em: float = 0.0, alpha: float = 1.0, add: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.roughness = rough
	if em > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = em
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if add:
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.disable_receive_shadows = true
	return m

static func _add(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO, sc: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	mi.scale = sc
	parent.add_child(mi)
	return mi

static func _sphere(parent: Node3D, r: float, mat: Material, pos: Vector3, sc: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 20
	m.rings = 10
	return _add(parent, m, mat, pos, Vector3.ZERO, sc)

static func _box(parent: Node3D, size: Vector3, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return _add(parent, m, mat, pos, rot)

static func build(kind: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Mount_" + kind
	var lift: float = 0.30
	var spin: Array[Node3D] = []
	match kind:
		"whale":
			lift = 0.34
			var body := _mat(Color("#3f5cf0"), 0.35, 0.25)
			var belly := _mat(Color("#f2f6ff"), 0.5, 0.10)
			var dark := _mat(Color("#1b2a7a"), 0.4)
			var glow := _mat(Color("#7fe9ff"), 0.3, 1.8)
			_sphere(root, 0.42, body, Vector3(0.0, 0.20, -0.05), Vector3(0.78, 0.42, 1.95))
			_sphere(root, 0.36, belly, Vector3(0.0, 0.13, -0.12), Vector3(0.72, 0.30, 1.55))
			_sphere(root, 0.10, dark, Vector3(-0.22, 0.26, -0.55))
			_sphere(root, 0.10, dark, Vector3(0.22, 0.26, -0.55))
			_box(root, Vector3(0.62, 0.06, 0.34), body, Vector3(0.0, 0.30, 0.66), Vector3(-18.0, 0.0, 0.0))
			_box(root, Vector3(0.34, 0.05, 0.28), body, Vector3(0.0, 0.44, 0.82), Vector3(-38.0, 0.0, 0.0))
			_box(root, Vector3(0.10, 0.05, 0.16), body, Vector3(-0.38, 0.22, -0.02), Vector3(0.0, 0.0, 18.0))
			_box(root, Vector3(0.10, 0.05, 0.16), body, Vector3(0.38, 0.22, -0.02), Vector3(0.0, 0.0, -18.0))
			_add(root, _strip_mesh(), glow, Vector3(0.0, 0.215, -0.20), Vector3(0.0, 0.0, 0.0), Vector3(0.86, 1.0, 0.86)).scale = Vector3(0.55, 0.01, 1.1)
		"ring":
			lift = 0.34
			var steel := _mat(Color("#cfd8ff"), 0.25, 0.6)
			var glow := _mat(Color("#b58cff"), 0.3, 1.6)
			var cyan := _mat(Color("#5ce1ff"), 0.3, 1.8)
			var tor := TorusMesh.new()
			tor.inner_radius = 0.56
			tor.outer_radius = 0.66
			tor.rings = 40
			tor.ring_segments = 10
			_add(root, tor, steel, Vector3(0.0, 0.20, 0.0), Vector3(90.0, 0.0, 0.0))
			var tor2 := TorusMesh.new()
			tor2.inner_radius = 0.38
			tor2.outer_radius = 0.43
			tor2.rings = 36
			tor2.ring_segments = 8
			var sp2: MeshInstance3D = _add(root, tor2, glow, Vector3(0.0, 0.18, -0.02), Vector3(90.0, 0.0, 0.0))
			spin.append(sp2)
			var disc := CylinderMesh.new()
			disc.top_radius = 0.38
			disc.bottom_radius = 0.38
			disc.height = 0.04
			_add(root, disc, _mat(Color("#7fe9ff"), 0.2, 0.5, 0.35, true), Vector3(0.0, 0.18, 0.0))
			for i: int in 4:
				var ang: float = float(i) * PI * 0.5 + PI * 0.25
				var cone := PrismMesh.new()
				cone.size = Vector3(0.16, 0.34, 0.05)
				_add(root, cone, cyan, Vector3(cos(ang) * 0.86, 0.22, sin(ang) * 0.86), Vector3(90.0, -rad_to_deg(ang) + 90.0, 0.0))
		"gpu":
			lift = 0.30
			var card := _mat(Color("#11183a"), 0.35, 0.05)
			var metal := _mat(Color("#9fb0d8"), 0.25, 0.35)
			var cyan := _mat(Color("#38e1ff"), 0.3, 1.9)
			var fanm := _mat(Color("#26325e"), 0.4)
			_box(root, Vector3(0.92, 0.09, 0.52), card, Vector3(0.0, 0.21, 0.0))
			_box(root, Vector3(0.98, 0.035, 0.56), metal, Vector3(0.0, 0.165, 0.0))
			_box(root, Vector3(0.66, 0.035, 0.05), cyan, Vector3(0.0, 0.262, -0.235))
			_box(root, Vector3(0.06, 0.035, 0.42), cyan, Vector3(-0.44, 0.262, 0.0))
			_box(root, Vector3(0.06, 0.035, 0.42), cyan, Vector3(0.44, 0.262, 0.0))
			for sx: float in [-0.22, 0.22]:
				var fan := Node3D.new()
				fan.position = Vector3(sx, 0.265, 0.02)
				root.add_child(fan)
				var hub := CylinderMesh.new()
				hub.top_radius = 0.11
				hub.bottom_radius = 0.11
				hub.height = 0.025
				_add(fan, hub, fanm, Vector3.ZERO)
				for b: int in 3:
					_box(fan, Vector3(0.17, 0.012, 0.05), metal, Vector3(cos(float(b) * TAU / 3.0) * 0.09, 0.012, sin(float(b) * TAU / 3.0) * 0.09), Vector3(0.0, rad_to_deg(float(b) * TAU / 3.0), 24.0))
				spin.append(fan)
			var ex := QuadMesh.new()
			ex.size = Vector2(0.72, 0.30)
			var exm := _mat(Color("#38e1ff"), 0.3, 1.2, 0.55, true)
			exm.albedo_texture = Vfx.soft_texture()
			exm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			_add(root, ex, exm, Vector3(0.0, 0.24, 0.42))
		"cloud":
			lift = 0.32
			var white := _mat(Color("#eef2ff"), 0.7, 0.18)
			var pink := _mat(Color("#ffd9ef"), 0.7, 0.10)
			var gold := _mat(Color("#ffe08a"), 0.35, 1.4)
			_sphere(root, 0.30, white, Vector3(0.0, 0.18, 0.10), Vector3(1.35, 0.52, 1.55))
			_sphere(root, 0.24, pink, Vector3(-0.34, 0.16, -0.18), Vector3(1.0, 0.55, 1.2))
			_sphere(root, 0.26, white, Vector3(0.34, 0.16, 0.20), Vector3(1.0, 0.55, 1.2))
			_sphere(root, 0.22, white, Vector3(0.12, 0.26, 0.44), Vector3(1.0, 0.6, 1.0))
			var tor := TorusMesh.new()
			tor.inner_radius = 0.17
			tor.outer_radius = 0.25
			tor.rings = 24
			tor.ring_segments = 8
			var moon: MeshInstance3D = _add(root, tor, gold, Vector3(0.46, 0.52, 0.30), Vector3(0.0, 0.0, 42.0))
			spin.append(moon)
	var spin_arr: Array = []
	for n: Node3D in spin:
		spin_arr.append(n)
	root.set_meta("lift", lift)
	root.set_meta("spin", spin_arr)
	return root

static func _strip_mesh() -> BoxMesh:
	var m := BoxMesh.new()
	m.size = Vector3(1.0, 1.0, 1.0)
	return m
