class_name AiCharacters
extends RefCounted
## 六个 AI 拟人角色的花名册数据 + 纯几何体拼装的 3D 吉祥物骨架。
## 骨架约定：root -> Pivot -> { Head 内容, ArmL, ArmR, LegL, LegR }
## 吉祥物正面朝 +Z，脚底在 y = 0。

const ROSTER: Array[Dictionary] = [
	{
		"id": "claude",
		"name": "Claude Code",
		"cn": "克劳德·码",
		"title": "终端里的小钳子",
		"desc": "橙色小怪兽 Clawd：摔了爬起来更快，还自带 Token 小加成。",
		"color": Color("#d97757"),
		"color2": Color("#f4dac8"),
		"speed": 1.00, "jump": 1.03, "steady": 0.80, "token": 1.05,
	},
	{
		"id": "chatgpt",
		"name": "ChatGPT",
		"cn": "全能队长",
		"title": "绿白旋涡机器人",
		"desc": "六边形战士：速度、弹跳、稳健全都在线，没有短板。",
		"color": Color("#10a37f"),
		"color2": Color("#f2f5f0"),
		"speed": 1.02, "jump": 1.00, "steady": 1.00, "token": 1.00,
	},
	{
		"id": "deepseek",
		"name": "DeepSeek",
		"cn": "深潜蓝鲸",
		"title": "开源深潜者",
		"desc": "头顶喷水的蓝鲸：Token 收益 +25%，越跑越富。",
		"color": Color("#4d6bfe"),
		"color2": Color("#edf2ff"),
		"speed": 1.00, "jump": 0.98, "steady": 1.00, "token": 1.25,
	},
	{
		"id": "gemini",
		"name": "Gemini",
		"cn": "追光星芒",
		"title": "多模态追光者",
		"desc": "蓝紫渐变四角星：弹跳 +10%，飞越障碍最轻松。",
		"color": Color("#4285f4"),
		"color2": Color("#9b72cb"),
		"speed": 1.01, "jump": 1.10, "steady": 1.05, "token": 1.00,
	},
	{
		"id": "glm",
		"name": "GLM",
		"cn": "算力机甲",
		"title": "Z 字机甲引擎",
		"desc": "头顶悬浮 Z 字的机甲：直线极速最快，起步就领先。",
		"color": Color("#3859ff"),
		"color2": Color("#5ce1ff"),
		"speed": 1.03, "jump": 0.96, "steady": 1.05, "token": 0.95,
	},
	{
		"id": "kimi",
		"name": "Kimi",
		"cn": "月影行者",
		"title": "长上下文夜行者",
		"desc": "戴月牙兜帽的夜行者：抗摔倒能力最强，节奏不被打断。",
		"color": Color("#6e56f8"),
		"color2": Color("#dce4ff"),
		"speed": 0.99, "jump": 1.00, "steady": 0.70, "token": 1.00,
	},
]

static var _mono_font: Font = null

static func get_roster(index: int) -> Dictionary:
	return ROSTER[clampi(index, 0, ROSTER.size() - 1)]

## 四项属性归一化到 0..1，用于选角面板的条形图。
static func stat_bars(r: Dictionary) -> Array[float]:
	var speed: float = float(r["speed"])
	var jump: float = float(r["jump"])
	var steady: float = float(r["steady"])
	var token: float = float(r["token"])
	return [
		clampf((speed - 0.96) / 0.08, 0.0, 1.0),
		clampf((jump - 0.92) / 0.20, 0.0, 1.0),
		clampf((1.08 - steady) / 0.42, 0.0, 1.0),
		clampf((token - 0.90) / 0.40, 0.0, 1.0),
	]

## 辅助字体：优先用打包进 res:// 的 Noto Sans SC（网页版无系统字体），找不到再退回 SystemFont。
static func noto_or_system(bold: bool) -> Font:
	var p: String = "res://fonts/NotoSansSC-Bold.otf" if bold else "res://fonts/NotoSansSC-Regular.otf"
	if ResourceLoader.exists(p):
		var res: Resource = load(p)
		if res is Font:
			return res as Font
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["Consolas", "Cascadia Mono", "Courier New", "Microsoft YaHei UI"])
	sf.font_weight = 700 if bold else 500
	return sf

static func mono_font() -> Font:
	if _mono_font == null:
		_mono_font = noto_or_system(true)
	return _mono_font

# ---------------------------------------------------------------- 材质与零件

static func mat(color: Color, roughness: float = 0.55, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	return m

static func neon(color: Color, energy: float = 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.3
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m

static func grad_mat(colors: Array[Color], roughness: float = 0.42) -> StandardMaterial3D:
	var g := Gradient.new()
	var offsets := PackedFloat32Array()
	var cols := PackedColorArray()
	var n: int = colors.size()
	for i: int in n:
		offsets.append(float(i) / float(maxi(n - 1, 1)))
		cols.append(colors[i])
	g.offsets = offsets
	g.colors = cols
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 8
	tex.height = 128
	tex.fill = GradientTexture2D.FILL_LINEAR
	tex.fill_from = Vector2(0.0, 0.0)
	tex.fill_to = Vector2(0.0, 1.0)
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = roughness
	return m

static func _mi(parent: Node3D, mesh: Mesh, pos: Vector3, material: Material, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE, nm: String = "") -> MeshInstance3D:
	mesh.material = material
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot
	mi.scale = scl
	if nm != "":
		mi.name = nm
	parent.add_child(mi)
	return mi

static func _box(parent: Node3D, size: Vector3, pos: Vector3, material: Material, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE, nm: String = "") -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return _mi(parent, m, pos, material, rot, scl, nm)

static func _ell(parent: Node3D, r: float, pos: Vector3, material: Material, scl: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO, nm: String = "") -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 28
	m.rings = 14
	return _mi(parent, m, pos, material, rot, scl, nm)

static func _cap(parent: Node3D, r: float, h: float, pos: Vector3, material: Material, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE, nm: String = "") -> MeshInstance3D:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = h
	m.radial_segments = 16
	m.rings = 8
	return _mi(parent, m, pos, material, rot, scl, nm)

static func _cyl(parent: Node3D, top_r: float, bottom_r: float, h: float, pos: Vector3, material: Material, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE, nm: String = "") -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = top_r
	m.bottom_radius = bottom_r
	m.height = h
	m.radial_segments = 24
	m.rings = 4
	return _mi(parent, m, pos, material, rot, scl, nm)

static func _tor(parent: Node3D, inner: float, outer: float, pos: Vector3, material: Material, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE, nm: String = "") -> MeshInstance3D:
	var m := TorusMesh.new()
	m.inner_radius = inner
	m.outer_radius = outer
	m.rings = 40
	m.ring_segments = 14
	return _mi(parent, m, pos, material, rot, scl, nm)

static func _prism(parent: Node3D, size: Vector3, pos: Vector3, material: Material, rot: Vector3 = Vector3.ZERO, nm: String = "") -> MeshInstance3D:
	var m := PrismMesh.new()
	m.size = size
	m.left_to_right = 0.5
	return _mi(parent, m, pos, material, rot, Vector3.ONE, nm)

static func _star_mesh() -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = 0.5
	m.height = 1.0
	m.radial_segments = 4
	m.rings = 2
	return m

static func _label3d(parent: Node3D, text: String, pos: Vector3, pixel: float, color: Color, font: Font, nm: String = "") -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = font
	l.font_size = 64
	l.pixel_size = pixel
	l.modulate = color
	l.outline_size = 0
	l.shaded = false
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	l.position = pos
	if nm != "":
		l.name = nm
	parent.add_child(l)
	return l

static func _limb(parent: Node3D, nm: String, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = nm
	n.position = pos
	parent.add_child(n)
	return n

# ---------------------------------------------------------------- 对外接口

const MODEL_DIR: String = "res://models"
## 混元 3D 生成的模型（models/<id>.glb）归一化：高度 / 宽度双上限，脚底落在 y=0。
const MODEL_MAX_HEIGHT: float = 1.95
const MODEL_MAX_WIDTH: float = 1.70
## 朝向修正已烘焙进 GLB：混元 Q 版模型原生面朝 -X（实测 24 个偏航视角的肤色/眼部聚集），
## rig_glb.py 的 FIX_YAW 已把它们统一转成面朝 +Z；这里仅留作个别模型的微调入口（度）。
const MODEL_YAW: Dictionary = {}
## 混元多视图 + Blender 精修模型（材质名 ToonMascot）：卡通 Shader + 描边下一遍。
const TOON_SHADER: Shader = preload("res://shaders/toon_mascot.gdshader")
const TOON_OUTLINE_SHADER: Shader = preload("res://shaders/toon_outline.gdshader")
const TOON_MAT_NAME: String = "ToonMascot"

static func build(id: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Mascot"
	var pivot := Node3D.new()
	pivot.name = "Pivot"
	root.add_child(pivot)
	if _try_build_glb(pivot, id):
		return root
	var arm_l := _limb(pivot, "ArmL", Vector3(-0.45, 1.2, 0.0))
	var arm_r := _limb(pivot, "ArmR", Vector3(0.45, 1.2, 0.0))
	var leg_l := _limb(pivot, "LegL", Vector3(-0.2, 0.56, 0.0))
	var leg_r := _limb(pivot, "LegR", Vector3(0.2, 0.56, 0.0))
	match id:
		"claude":
			_build_claude(pivot, arm_l, arm_r, leg_l, leg_r)
		"chatgpt":
			_build_chatgpt(pivot, arm_l, arm_r, leg_l, leg_r)
		"deepseek":
			_build_deepseek(pivot, arm_l, arm_r, leg_l, leg_r)
		"gemini":
			_build_gemini(pivot, arm_l, arm_r, leg_l, leg_r)
		"glm":
			_build_glm(pivot, arm_l, arm_r, leg_l, leg_r)
		"kimi":
			_build_kimi(pivot, arm_l, arm_r, leg_l, leg_r)
		_:
			_ell(pivot, 0.45, Vector3(0, 1.0, 0), mat(Color("#9aa4c8")))
	return root

# ---------------------------------------------------------------- 混元 3D 成品模型（GLB）接入

## 如果 res://models/<id>.glb 存在，就用它替代纯几何体拼装的角色；成功返回 true。
static func _try_build_glb(pivot: Node3D, id: String) -> bool:
	var path: String = MODEL_DIR + "/" + id + ".glb"
	if not ResourceLoader.exists(path):
		return false
	var res: Resource = load(path)
	if res == null or not (res is PackedScene):
		return false
	var inst: Node3D = (res as PackedScene).instantiate() as Node3D
	if inst == null:
		return false
	var holder := Node3D.new()
	holder.name = "ModelRoot"
	pivot.add_child(holder)
	holder.add_child(inst)
	# 合并全部 MeshInstance3D 的本地包围盒，得到模型自身坐标下的尺寸
	var aabb := AABB()
	var has_box: bool = false
	var stack: Array[Node] = [inst]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi: MeshInstance3D = n as MeshInstance3D
			if mi.mesh != null:
				var box: AABB = _relative_xf(mi, inst) * mi.get_aabb()
				if has_box:
					aabb = aabb.merge(box)
				else:
					aabb = box
					has_box = true
		for c: Node in n.get_children():
			stack.append(c)
	if not has_box or aabb.size.y <= 0.0001:
		return false
	var width: float = maxf(aabb.size.x, aabb.size.z)
	var s: float = minf(MODEL_MAX_HEIGHT / aabb.size.y, MODEL_MAX_WIDTH / maxf(width, 0.0001))
	inst.scale = Vector3.ONE * s
	inst.position = Vector3(-aabb.get_center().x * s, -aabb.position.y * s, -aabb.get_center().z * s)
	holder.rotation_degrees = Vector3(0.0, float(MODEL_YAW.get(id, 0.0)), 0.0)
	_soften_materials(inst, id)
	# 带骨骼的模型（rig_glb.py 自动绑定）：把 Skeleton3D 挂到 pivot 的 meta 上供 Runner 驱动
	var skel: Skeleton3D = _find_skeleton(inst)
	if skel != null:
		pivot.set_meta("skeleton", skel)
	return true

## 在模型子树里找 Skeleton3D（混元原始 GLB 没有，自动绑骨后的 GLB 才有）。
static func _find_skeleton(root: Node) -> Skeleton3D:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Skeleton3D:
			return n as Skeleton3D
		for c: Node in n.get_children():
			stack.append(c)
	return null

## 从 node 沿父链累计局部变换直到 top（不含 top 自身）。
static func _relative_xf(node: Node3D, top: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != top:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf

## 读取 models/<id>_skin_mask.png（1024 灰度，0=非皮肤 1=皮肤）。用 Image.load_from_file 直读原文件，
## 不走资源导入（避免 sRGB 解码把 mask 数值压暗），生成线性 ImageTexture；文件不存在返回 null。
static func _load_skin_mask(id: String) -> Texture2D:
	if id == "":
		return null
	var path: String = MODEL_DIR + "/" + id + "_skin_mask.png"
	var fs: String = ProjectSettings.globalize_path(path)
	if not FileAccess.file_exists(fs):
		return null
	var img: Image = Image.load_from_file(fs)
	if img == null:
		return null
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

## 精修模型（材质名 ToonMascot）→ 卡通 ShaderMaterial（贴图基色 + 两阶明暗 + 菲涅尔轮廓光）+ 描边 next_pass。
## 有 skin mask 时同时启用：脸部阴影更浅更暖（二次元脸）、不上 blob 高光、描边在脸/手处变细。
static func _toon_material(sm: StandardMaterial3D, id: String = "") -> ShaderMaterial:
	var tm := ShaderMaterial.new()
	tm.shader = TOON_SHADER
	tm.resource_name = TOON_MAT_NAME
	tm.set_shader_parameter("albedo_tex", sm.albedo_texture)
	tm.set_shader_parameter("tint", Color(1.0, 1.0, 1.0, 1.0))
	var outline := ShaderMaterial.new()
	outline.shader = TOON_OUTLINE_SHADER
	outline.set_shader_parameter("outline_color", Color(0.10, 0.07, 0.16, 1.0))
	# 描边吃一点贴图本色做「彩色线稿」，不是死黑；两个 pass 都不写 ALPHA（保持 OPAQUE 队列）
	outline.set_shader_parameter("albedo_tex", sm.albedo_texture)
	var skin_mask: Texture2D = _load_skin_mask(id)
	if skin_mask != null:
		tm.set_shader_parameter("skin_mask_tex", skin_mask)
		tm.set_shader_parameter("skin_mix", 1.0)
		outline.set_shader_parameter("skin_mask_tex", skin_mask)
		outline.set_shader_parameter("skin_mix", 1.0)
	tm.next_pass = outline
	return tm

## 统一成品模型的材质风格：压低金属度、抬高粗糙度下限，避免在暗色天空下反光发黑。
static func _soften_materials(root: Node, id: String = "") -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi: MeshInstance3D = n as MeshInstance3D
			if mi.mesh != null:
				for i: int in mi.mesh.get_surface_count():
					var m: Material = mi.get_active_material(i)
					if m is StandardMaterial3D:
						var sm: StandardMaterial3D = (m as StandardMaterial3D).duplicate() as StandardMaterial3D
						if sm.resource_name == TOON_MAT_NAME or sm.resource_name == TOON_MAT_NAME + ".001":
							mi.set_surface_override_material(i, _toon_material(sm, id))
							continue
						if sm.resource_name == "ChibiDoll":
							# 立体设定图娃娃：哑光插画质感，只吃场景灯光（不再加自发光）。
							# 之前 emission_texture=albedo + 0.55 白自发光 与主光/环境光叠加后总亮度 >1.6 倍，
							# 过曝发白并触发辉光（角色整片变白/发亮）；现在关掉自发光、去高光、反照率略压。
							sm.metallic = 0.0
							sm.metallic_specular = 0.0
							sm.roughness = 0.96
							sm.emission_enabled = false
							sm.albedo_color = Color(0.86, 0.86, 0.86, 1.0)
							sm.cull_mode = BaseMaterial3D.CULL_BACK
							# 菲涅尔轮廓光：正面保持哑光插画质感，边缘一圈「带角色自身配色」的亮边，
							# 让角色从霓虹夜景里跳出来（rim_tint 高 = 边光随反照率着色，不会把角色洗白）。
							sm.rim_enabled = true
							sm.rim = 0.34
							sm.rim_tint = 0.90
						else:
							sm.metallic = clampf(sm.metallic, 0.0, 0.2)
							sm.roughness = maxf(sm.roughness, 0.55)
						mi.set_surface_override_material(i, sm)
		for c: Node in n.get_children():
			stack.append(c)

## 应用配色皮肤（0 经典 / 1 霓虹 / 2 暮色）：给 ChibiDoll 材质乘色调 + 调整轮廓光；不改几何与碰撞。
static func apply_skin(root: Node, skin_idx: int) -> void:
	var k: int = clampi(skin_idx, 0, Items.SKIN_TINT.size() - 1)
	var tint: Color = Items.SKIN_TINT[k]
	var base := Color(0.86, 0.86, 0.86)
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi: MeshInstance3D = n as MeshInstance3D
			if mi.mesh != null:
				for i: int in mi.mesh.get_surface_count():
					var mat: Material = mi.get_surface_override_material(i)
					if mat == null:
						mat = mi.get_active_material(i)
					if mat is ShaderMaterial and (mat as ShaderMaterial).shader == TOON_SHADER:
						# 精修卡通模型：tint 直接乘到贴图基色；霓虹/暮色档同时加强轮廓光
						var shm: ShaderMaterial = mat as ShaderMaterial
						shm.set_shader_parameter("tint", tint)
						shm.set_shader_parameter("rim_strength", 0.32 if k == 0 else (0.55 if k == 1 else 0.46))
						continue
					if mat is StandardMaterial3D:
						var sm: StandardMaterial3D = mat as StandardMaterial3D
						if sm.resource_name == "ChibiDoll":
							sm.albedo_color = Color(base.r * tint.r, base.g * tint.g, base.b * tint.b, 1.0)
							sm.rim_enabled = true
							if k == 1:
								sm.rim = 0.58
								sm.rim_tint = 0.80
							elif k == 2:
								sm.rim = 0.50
								sm.rim_tint = 0.95
							else:
								sm.rim = 0.34
								sm.rim_tint = 0.90
		for c: Node in n.get_children():
			stack.append(c)

# ---------------------------------------------------------------- Claude Code · Clawd

static func _build_claude(pivot: Node3D, arm_l: Node3D, arm_r: Node3D, leg_l: Node3D, leg_r: Node3D) -> void:
	var orange := mat(Color("#d97757"), 0.62)
	var orange_dark := mat(Color("#b4532f"), 0.66)
	var cream := mat(Color("#f4dac8"), 0.7)
	var eye := mat(Color("#22130d"), 0.15)
	var glow := neon(Color("#ffd9b8"), 1.9)
	_ell(pivot, 0.5, Vector3(0, 1.02, 0), orange, Vector3(1.0, 0.95, 0.86))
	_ell(pivot, 0.5, Vector3(0, 0.93, 0.30), cream, Vector3(0.64, 0.58, 0.30))
	_ell(pivot, 0.075, Vector3(-0.19, 1.18, 0.355), eye, Vector3(1.0, 1.15, 0.7))
	_ell(pivot, 0.075, Vector3(0.19, 1.18, 0.355), eye, Vector3(1.0, 1.15, 0.7))
	_ell(pivot, 0.022, Vector3(-0.165, 1.21, 0.41), glow)
	_ell(pivot, 0.022, Vector3(0.215, 1.21, 0.41), glow)
	_box(pivot, Vector3(0.15, 0.17, 0.13), Vector3(-0.30, 1.52, -0.02), orange_dark, Vector3(0, 0, 14))
	_box(pivot, Vector3(0.15, 0.17, 0.13), Vector3(0.30, 1.52, -0.02), orange_dark, Vector3(0, 0, -14))
	_cyl(pivot, 0.024, 0.024, 0.30, Vector3(0, 1.66, 0), orange_dark)
	_ell(pivot, 0.075, Vector3(0, 1.85, 0), glow)
	_label3d(pivot, ">_", Vector3(0, 0.93, 0.48), 0.0042, Color("#6b3319"), mono_font(), "Emblem")
	_cyl(pivot, 0.0, 0.13, 0.34, Vector3(0, 0.84, -0.50), orange_dark, Vector3(-55, 0, 0))
	arm_l.position = Vector3(-0.50, 1.12, 0.0)
	arm_r.position = Vector3(0.50, 1.12, 0.0)
	var arms: Array[Node3D] = [arm_l, arm_r]
	for i: int in arms.size():
		var arm: Node3D = arms[i]
		var side: float = -1.0 if i == 0 else 1.0
		_ell(arm, 0.10, Vector3(side * 0.05, -0.10, 0.0), orange, Vector3(1.0, 1.4, 1.0))
		_ell(arm, 0.13, Vector3(side * 0.12, -0.30, 0.04), orange_dark)
		_box(arm, Vector3(0.065, 0.20, 0.11), Vector3(side * 0.06, -0.47, 0.07), cream, Vector3(0, 0, side * 12.0))
		_box(arm, Vector3(0.065, 0.20, 0.11), Vector3(side * 0.19, -0.47, 0.07), cream, Vector3(0, 0, -side * 12.0))
	leg_l.position = Vector3(-0.22, 0.56, 0.0)
	leg_r.position = Vector3(0.22, 0.56, 0.0)
	var legs: Array[Node3D] = [leg_l, leg_r]
	for leg: Node3D in legs:
		_cap(leg, 0.10, 0.34, Vector3(0, -0.20, 0), orange_dark)
		_box(leg, Vector3(0.26, 0.16, 0.40), Vector3(0, -0.48, 0.06), orange_dark)

# ---------------------------------------------------------------- ChatGPT · 旋涡机器人

static func _build_chatgpt(pivot: Node3D, arm_l: Node3D, arm_r: Node3D, leg_l: Node3D, leg_r: Node3D) -> void:
	var white := mat(Color("#f2f5f0"), 0.5)
	var green := mat(Color("#10a37f"), 0.45)
	var green_glow := neon(Color("#2be0ae"), 2.4)
	var green_soft := neon(Color("#10a37f"), 1.1)
	var dark := mat(Color("#07231d"), 0.2)
	_ell(pivot, 0.40, Vector3(0, 1.57, 0), white, Vector3(0.98, 0.95, 0.95))
	_box(pivot, Vector3(0.58, 0.26, 0.16), Vector3(0, 1.59, 0.29), dark)
	_box(pivot, Vector3(0.105, 0.13, 0.04), Vector3(-0.14, 1.60, 0.365), green_glow)
	_box(pivot, Vector3(0.105, 0.13, 0.04), Vector3(0.14, 1.60, 0.365), green_glow)
	_cyl(pivot, 0.115, 0.115, 0.10, Vector3(-0.39, 1.57, 0), white, Vector3(0, 0, 90))
	_cyl(pivot, 0.115, 0.115, 0.10, Vector3(0.39, 1.57, 0), white, Vector3(0, 0, 90))
	_tor(pivot, 0.085, 0.135, Vector3(-0.45, 1.57, 0), green_soft, Vector3(0, 0, 90))
	_tor(pivot, 0.085, 0.135, Vector3(0.45, 1.57, 0), green_soft, Vector3(0, 0, 90))
	_tor(pivot, 0.125, 0.215, Vector3(0, 2.03, 0), green_soft, Vector3(0, 0, 0))
	_tor(pivot, 0.125, 0.215, Vector3(0, 2.03, 0), green_soft, Vector3(0, 60, 0))
	_tor(pivot, 0.125, 0.215, Vector3(0, 2.03, 0), green_soft, Vector3(0, 120, 0))
	_ell(pivot, 0.46, Vector3(0, 1.02, 0), white, Vector3(0.92, 0.88, 0.76))
	_box(pivot, Vector3(0.44, 0.38, 0.08), Vector3(0, 1.03, 0.30), green)
	_tor(pivot, 0.075, 0.16, Vector3(0, 1.04, 0.35), green_glow)
	_box(pivot, Vector3(0.50, 0.48, 0.24), Vector3(0, 1.08, -0.40), green)
	_box(pivot, Vector3(0.46, 0.06, 0.05), Vector3(0, 1.16, -0.53), green_glow)
	_box(pivot, Vector3(0.30, 0.05, 0.05), Vector3(0, 0.94, -0.53), green_glow)
	arm_l.position = Vector3(-0.46, 1.24, 0.0)
	arm_r.position = Vector3(0.46, 1.24, 0.0)
	var arms: Array[Node3D] = [arm_l, arm_r]
	for arm: Node3D in arms:
		_ell(arm, 0.115, Vector3.ZERO, green)
		_cap(arm, 0.08, 0.32, Vector3(0, -0.20, 0), white)
		_ell(arm, 0.10, Vector3(0, -0.40, 0), green)
	leg_l.position = Vector3(-0.20, 0.58, 0.0)
	leg_r.position = Vector3(0.20, 0.58, 0.0)
	var legs: Array[Node3D] = [leg_l, leg_r]
	for leg: Node3D in legs:
		_cap(leg, 0.095, 0.32, Vector3(0, -0.19, 0), white)
		_box(leg, Vector3(0.24, 0.16, 0.40), Vector3(0, -0.50, 0.06), green)

# ---------------------------------------------------------------- DeepSeek · 蓝鲸

static func _build_deepseek(pivot: Node3D, arm_l: Node3D, arm_r: Node3D, leg_l: Node3D, leg_r: Node3D) -> void:
	var blue := mat(Color("#4d6bfe"), 0.5)
	var blue_dark := mat(Color("#3147c9"), 0.55)
	var pale := mat(Color("#edf2ff"), 0.55)
	var cyan := neon(Color("#7fe3ff"), 2.3)
	var eye := mat(Color("#0b1440"), 0.15)
	var glint := neon(Color("#ffffff"), 2.2)
	var blush := mat(Color("#ff9db0"), 0.6)
	_ell(pivot, 0.5, Vector3(0, 1.12, 0), blue, Vector3(1.10, 0.92, 1.04))
	_ell(pivot, 0.5, Vector3(0, 0.94, 0.30), pale, Vector3(0.80, 0.60, 0.56))
	_ell(pivot, 0.085, Vector3(-0.40, 1.25, 0.345), eye, Vector3(1.0, 1.15, 0.65))
	_ell(pivot, 0.085, Vector3(0.40, 1.25, 0.345), eye, Vector3(1.0, 1.15, 0.65))
	_ell(pivot, 0.026, Vector3(-0.37, 1.29, 0.39), glint)
	_ell(pivot, 0.026, Vector3(0.43, 1.29, 0.39), glint)
	_ell(pivot, 0.09, Vector3(-0.48, 1.07, 0.26), blush, Vector3(1.2, 0.6, 0.25), Vector3(0, -28, 0))
	_ell(pivot, 0.09, Vector3(0.48, 1.07, 0.26), blush, Vector3(1.2, 0.6, 0.25), Vector3(0, 28, 0))
	_cyl(pivot, 0.045, 0.06, 0.16, Vector3(0, 1.62, 0), blue_dark)
	_ell(pivot, 0.075, Vector3(0, 1.84, 0), cyan, Vector3(1.0, 1.2, 1.0))
	_ell(pivot, 0.062, Vector3(-0.13, 1.95, 0), cyan)
	_ell(pivot, 0.062, Vector3(0.13, 1.95, 0), cyan)
	_ell(pivot, 0.048, Vector3(-0.26, 1.86, 0), cyan)
	_ell(pivot, 0.048, Vector3(0.26, 1.86, 0), cyan)
	_prism(pivot, Vector3(0.10, 0.32, 0.46), Vector3(0, 1.52, -0.30), blue_dark, Vector3(-18, 0, 0))
	_cap(pivot, 0.13, 0.42, Vector3(0, 1.28, -0.60), blue, Vector3(-50, 0, 0))
	_ell(pivot, 0.3, Vector3(-0.20, 1.52, -0.86), blue, Vector3(0.42, 0.14, 0.34), Vector3(-25, 0, 32))
	_ell(pivot, 0.3, Vector3(0.20, 1.52, -0.86), blue, Vector3(0.42, 0.14, 0.34), Vector3(-25, 0, -32))
	arm_l.position = Vector3(-0.54, 1.12, 0.0)
	arm_r.position = Vector3(0.54, 1.12, 0.0)
	var arms: Array[Node3D] = [arm_l, arm_r]
	for i: int in arms.size():
		var arm: Node3D = arms[i]
		var side: float = -1.0 if i == 0 else 1.0
		_ell(arm, 0.30, Vector3(side * 0.06, -0.18, 0.0), blue, Vector3(0.22, 0.72, 0.5), Vector3(0, 0, side * -18.0))
	leg_l.position = Vector3(-0.22, 0.52, 0.0)
	leg_r.position = Vector3(0.22, 0.52, 0.0)
	var legs: Array[Node3D] = [leg_l, leg_r]
	for leg: Node3D in legs:
		_cap(leg, 0.095, 0.28, Vector3(0, -0.15, 0), blue_dark)
		_ell(leg, 0.2, Vector3(0, -0.435, 0.06), pale, Vector3(0.62, 0.36, 1.05))

# ---------------------------------------------------------------- Gemini · 星芒

static func _build_gemini(pivot: Node3D, arm_l: Node3D, arm_r: Node3D, leg_l: Node3D, leg_r: Node3D) -> void:
	var grad := grad_mat([Color("#5ab0ff"), Color("#7c6bff"), Color("#b07cf2"), Color("#f58ab0")], 0.38)
	var pale := mat(Color("#eef0ff"), 0.4)
	var indigo := mat(Color("#7c8bff"), 0.45)
	var violet := mat(Color("#6c63ff"), 0.45)
	var boot := mat(Color("#4b3fd6"), 0.4)
	var face := mat(Color("#141838"), 0.15)
	var gem := neon(Color("#b9c4ff"), 2.2)
	var blush := mat(Color("#ff8fb0"), 0.6)
	var star := _star_mesh()
	_mi(pivot, star.duplicate() as Mesh, Vector3(0, 1.52, 0.0), grad, Vector3.ZERO, Vector3(0.98, 1.16, 0.26), "StarA")
	_mi(pivot, star.duplicate() as Mesh, Vector3(0, 1.52, 0.0), grad, Vector3(0, 0, 45), Vector3(0.60, 0.70, 0.22), "StarB")
	_ell(pivot, 0.075, Vector3(-0.15, 1.50, 0.13), face, Vector3(1.0, 1.15, 0.6))
	_ell(pivot, 0.075, Vector3(0.15, 1.50, 0.13), face, Vector3(1.0, 1.15, 0.6))
	_ell(pivot, 0.022, Vector3(-0.128, 1.53, 0.175), neon(Color("#ffffff"), 2.4))
	_ell(pivot, 0.022, Vector3(0.172, 1.53, 0.175), neon(Color("#ffffff"), 2.4))
	_box(pivot, Vector3(0.09, 0.028, 0.03), Vector3(0, 1.345, 0.115), face)
	_ell(pivot, 0.08, Vector3(-0.27, 1.41, 0.065), blush, Vector3(1.0, 0.5, 0.25), Vector3(0, -20, 0))
	_ell(pivot, 0.08, Vector3(0.27, 1.41, 0.065), blush, Vector3(1.0, 0.5, 0.25), Vector3(0, 20, 0))
	_mi(pivot, star.duplicate() as Mesh, Vector3(0.64, 1.98, -0.10), gem, Vector3.ZERO, Vector3(0.16, 0.20, 0.09))
	_mi(pivot, star.duplicate() as Mesh, Vector3(-0.62, 2.06, -0.12), gem, Vector3.ZERO, Vector3(0.11, 0.14, 0.07))
	_ell(pivot, 0.42, Vector3(0, 0.93, 0), pale, Vector3(0.80, 0.72, 0.62))
	_mi(pivot, star.duplicate() as Mesh, Vector3(0, 0.97, 0.255), grad, Vector3.ZERO, Vector3(0.22, 0.28, 0.10))
	_mi(pivot, star.duplicate() as Mesh, Vector3(0.115, 1.08, 0.235), gem, Vector3.ZERO, Vector3(0.07, 0.09, 0.05))
	_mi(pivot, star.duplicate() as Mesh, Vector3(-0.105, 1.11, 0.235), gem, Vector3.ZERO, Vector3(0.05, 0.06, 0.04))
	arm_l.position = Vector3(-0.34, 1.03, 0.0)
	arm_r.position = Vector3(0.34, 1.03, 0.0)
	var arms: Array[Node3D] = [arm_l, arm_r]
	for arm: Node3D in arms:
		_ell(arm, 0.10, Vector3.ZERO, indigo)
		_cap(arm, 0.072, 0.30, Vector3(0, -0.18, 0), indigo)
		_ell(arm, 0.085, Vector3(0, -0.35, 0), pale)
	leg_l.position = Vector3(-0.17, 0.53, 0.0)
	leg_r.position = Vector3(0.17, 0.53, 0.0)
	var legs: Array[Node3D] = [leg_l, leg_r]
	for leg: Node3D in legs:
		_cap(leg, 0.09, 0.30, Vector3(0, -0.17, 0), violet)
		_box(leg, Vector3(0.24, 0.16, 0.38), Vector3(0, -0.45, 0.06), boot)

# ---------------------------------------------------------------- GLM · Z 字机甲

static func _build_glm(pivot: Node3D, arm_l: Node3D, arm_r: Node3D, leg_l: Node3D, leg_r: Node3D) -> void:
	var blue := mat(Color("#3a5bff"), 0.4)
	var blue_dark := mat(Color("#2a44cc"), 0.45)
	var navy := mat(Color("#0b1436"), 0.35)
	var white := mat(Color("#e9eeff"), 0.45)
	var cyan := neon(Color("#5ce1ff"), 2.4)
	var screen := mat(Color("#050c22"), 0.15)
	_box(pivot, Vector3(0.74, 0.58, 0.62), Vector3(0, 1.58, 0), blue)
	_box(pivot, Vector3(0.78, 0.10, 0.66), Vector3(0, 1.86, 0), blue_dark)
	_box(pivot, Vector3(0.56, 0.34, 0.06), Vector3(0, 1.60, 0.31), screen)
	_box(pivot, Vector3(0.10, 0.13, 0.04), Vector3(-0.13, 1.61, 0.335), cyan)
	_box(pivot, Vector3(0.10, 0.13, 0.04), Vector3(0.13, 1.61, 0.335), cyan)
	_cyl(pivot, 0.11, 0.11, 0.10, Vector3(-0.40, 1.58, 0), navy, Vector3(0, 0, 90))
	_cyl(pivot, 0.11, 0.11, 0.10, Vector3(0.40, 1.58, 0), navy, Vector3(0, 0, 90))
	_tor(pivot, 0.07, 0.125, Vector3(-0.46, 1.58, 0), cyan, Vector3(0, 0, 90))
	_tor(pivot, 0.07, 0.125, Vector3(0.46, 1.58, 0), cyan, Vector3(0, 0, 90))
	_cyl(pivot, 0.02, 0.02, 0.18, Vector3(0, 1.97, 0), blue_dark)
	var zed := Node3D.new()
	zed.name = "Zed"
	zed.position = Vector3(0, 2.2, 0)
	pivot.add_child(zed)
	_box(zed, Vector3(0.30, 0.062, 0.06), Vector3(0, 0.115, 0), cyan)
	_box(zed, Vector3(0.30, 0.062, 0.06), Vector3(0, -0.115, 0), cyan)
	_box(zed, Vector3(0.062, 0.26, 0.06), Vector3(0, 0, 0), cyan, Vector3(0, 0, 38))
	_box(pivot, Vector3(0.78, 0.62, 0.46), Vector3(0, 1.04, 0), blue)
	_box(pivot, Vector3(0.60, 0.22, 0.40), Vector3(0, 0.70, 0), blue_dark)
	_box(pivot, Vector3(0.76, 0.08, 0.47), Vector3(0, 0.79, 0), blue_dark)
	_box(pivot, Vector3(0.50, 0.34, 0.07), Vector3(0, 1.08, 0.245), white)
	_ell(pivot, 0.085, Vector3(0, 1.08, 0.28), cyan, Vector3(1.0, 1.0, 0.6))
	_tor(pivot, 0.115, 0.175, Vector3(0, 1.08, 0.29), blue)
	_box(pivot, Vector3(0.62, 0.50, 0.22), Vector3(0, 1.06, -0.33), navy)
	_box(pivot, Vector3(0.08, 0.38, 0.05), Vector3(-0.20, 1.06, -0.45), cyan)
	_box(pivot, Vector3(0.08, 0.38, 0.05), Vector3(0.20, 1.06, -0.45), cyan)
	_box(pivot, Vector3(0.20, 0.17, 0.36), Vector3(-0.49, 1.31, 0), blue_dark, Vector3(0, 0, 14))
	_box(pivot, Vector3(0.20, 0.17, 0.36), Vector3(0.49, 1.31, 0), blue_dark, Vector3(0, 0, -14))
	arm_l.position = Vector3(-0.48, 1.27, 0.0)
	arm_r.position = Vector3(0.48, 1.27, 0.0)
	var arms: Array[Node3D] = [arm_l, arm_r]
	for arm: Node3D in arms:
		_box(arm, Vector3(0.16, 0.34, 0.20), Vector3(0, -0.21, 0), blue)
		_box(arm, Vector3(0.15, 0.13, 0.19), Vector3(0, -0.43, 0), white)
	leg_l.position = Vector3(-0.20, 0.56, 0.0)
	leg_r.position = Vector3(0.20, 0.56, 0.0)
	var legs: Array[Node3D] = [leg_l, leg_r]
	for leg: Node3D in legs:
		_box(leg, Vector3(0.21, 0.36, 0.25), Vector3(0, -0.19, 0), blue)
		_box(leg, Vector3(0.215, 0.05, 0.255), Vector3(0, -0.19, 0), cyan)
		_box(leg, Vector3(0.25, 0.16, 0.42), Vector3(0, -0.48, 0.06), white)

# ---------------------------------------------------------------- Kimi · 月影兜帽

static func _build_kimi(pivot: Node3D, arm_l: Node3D, arm_r: Node3D, leg_l: Node3D, leg_r: Node3D) -> void:
	var navy := mat(Color("#1f2656"), 0.58)
	var navy_deep := mat(Color("#14183a"), 0.55)
	var violet := mat(Color("#6e56f8"), 0.45)
	var violet_soft := mat(Color("#5b54e8"), 0.5)
	var pale := mat(Color("#edebff"), 0.5)
	var visor := mat(Color("#070a1e"), 0.12)
	var eye := neon(Color("#a99bff"), 2.6)
	var moon := neon(Color("#e6ecff"), 1.9)
	var grad := grad_mat([Color("#1c2154"), Color("#3b40c4"), Color("#6e56f8")], 0.45)
	_ell(pivot, 0.40, Vector3(0, 1.57, 0), grad, Vector3(1.0, 1.0, 0.98))
	_cyl(pivot, 0.27, 0.27, 0.06, Vector3(0, 1.57, 0.38), visor, Vector3(90, 0, 0))
	_ell(pivot, 0.062, Vector3(-0.125, 1.58, 0.42), eye, Vector3(1.0, 1.2, 0.55))
	_ell(pivot, 0.062, Vector3(0.125, 1.58, 0.42), eye, Vector3(1.0, 1.2, 0.55))
	_ell(pivot, 0.02, Vector3(-0.108, 1.605, 0.455), neon(Color("#ffffff"), 2.4))
	_ell(pivot, 0.02, Vector3(0.142, 1.605, 0.455), neon(Color("#ffffff"), 2.4))
	_cyl(pivot, 0.075, 0.075, 0.03, Vector3(-0.02, 1.86, 0.31), moon, Vector3(90, 0, 0))
	_cyl(pivot, 0.060, 0.060, 0.034, Vector3(0.022, 1.875, 0.322), grad, Vector3(90, 0, 0))
	_tor(pivot, 0.36, 0.54, Vector3(0, 1.57, 0.08), navy_deep)
	_ell(pivot, 0.22, Vector3(0, 1.93, -0.28), navy_deep, Vector3(0.9, 0.75, 1.25), Vector3(-28, 0, 0))
	_tor(pivot, 0.24, 0.40, Vector3(0, 1.36, 0), violet, Vector3(90, 0, 0))
	_ell(pivot, 0.44, Vector3(0, 1.0, 0), navy, Vector3(0.88, 0.86, 0.72))
	_box(pivot, Vector3(0.40, 0.17, 0.05), Vector3(0, 0.80, 0.305), mat(Color("#232a5c"), 0.7))
	_cyl(pivot, 0.13, 0.13, 0.03, Vector3(-0.01, 1.03, 0.315), moon, Vector3(90, 0, 0))
	_cyl(pivot, 0.108, 0.108, 0.035, Vector3(0.045, 1.045, 0.327), navy, Vector3(90, 0, 0))
	_ell(pivot, 0.045, Vector3(0.64, 1.92, -0.05), moon)
	_ell(pivot, 0.035, Vector3(-0.58, 2.06, -0.02), moon)
	_ell(pivot, 0.028, Vector3(-0.52, 1.78, 0.04), moon)
	arm_l.position = Vector3(-0.40, 1.16, 0.0)
	arm_r.position = Vector3(0.40, 1.16, 0.0)
	var arms: Array[Node3D] = [arm_l, arm_r]
	for arm: Node3D in arms:
		_ell(arm, 0.10, Vector3.ZERO, violet)
		_cap(arm, 0.075, 0.30, Vector3(0, -0.18, 0), violet_soft)
		_ell(arm, 0.085, Vector3(0, -0.35, 0), pale)
	leg_l.position = Vector3(-0.18, 0.54, 0.0)
	leg_r.position = Vector3(0.18, 0.54, 0.0)
	var legs: Array[Node3D] = [leg_l, leg_r]
	for leg: Node3D in legs:
		_cap(leg, 0.095, 0.30, Vector3(0, -0.18, 0), navy)
		_box(leg, Vector3(0.25, 0.16, 0.40), Vector3(0, -0.46, 0.06), navy_deep)
		_box(leg, Vector3(0.26, 0.03, 0.41), Vector3(0, -0.54, 0.06), violet)
