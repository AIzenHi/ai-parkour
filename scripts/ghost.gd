class_name GhostRunner
extends Node3D
## 计时赛 / 每日挑战的「个人最佳幽灵」：回放录制的轨迹帧 [t, x, y, d]（20Hz 采样，线性插值）。
## 视觉是同角色的半透明青蓝全息剪影（保留 Q 版轮廓、加色混合）。

var frames: PackedFloat32Array = PackedFloat32Array()
var ghost_time: float = 0.0
var _model: Node3D = null
var _idx: int = 0
var _ghost_mat: StandardMaterial3D = null

func setup(char_id: String, p_frames: PackedFloat32Array, tint: Color = Color("#7fe9ff")) -> void:
	frames = p_frames
	_idx = 0
	_ghost_mat = StandardMaterial3D.new()
	_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_ghost_mat.albedo_color = Color(tint.r, tint.g, tint.b, 0.36)
	_ghost_mat.emission_enabled = true
	_ghost_mat.emission = tint
	_ghost_mat.emission_energy_multiplier = 0.8
	_ghost_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ghost_mat.disable_receive_shadows = true
	_model = AiCharacters.build(char_id)
	_model.rotation.y = PI
	for mi: MeshInstance3D in _collect_meshes(_model):
		mi.material_override = _ghost_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_model)
	visible = false

func _collect_meshes(root: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			out.append(n as MeshInstance3D)
		for c: Node in n.get_children():
			stack.append(c)
	return out

func has_frames() -> bool:
	return frames.size() >= 8

func total_time() -> float:
	if frames.size() < 4:
		return 0.0
	return frames[frames.size() - 4]

## 按比赛时间 t 采样幽灵位置；超过录制终点后隐藏。
func update_ghost(t: float) -> void:
	if frames.size() < 8:
		visible = false
		return
	var n: int = frames.size() / 4
	var last_t: float = frames[(n - 1) * 4]
	if t > last_t + 0.3:
		visible = false
		return
	visible = true
	if _idx >= n - 1:
		_idx = maxi(0, n - 2)
	while _idx < n - 2 and frames[(_idx + 1) * 4] < t:
		_idx += 1
	var t0: float = frames[_idx * 4]
	var t1: float = frames[(_idx + 1) * 4]
	var k: float = clampf((t - t0) / maxf(t1 - t0, 0.0001), 0.0, 1.0)
	var x: float = lerpf(frames[_idx * 4 + 1], frames[(_idx + 1) * 4 + 1], k)
	var y: float = lerpf(frames[_idx * 4 + 2], frames[(_idx + 1) * 4 + 2], k)
	var d: float = lerpf(frames[_idx * 4 + 3], frames[(_idx + 1) * 4 + 3], k)
	position = Vector3(x, y, -d)
	if _ghost_mat != null:
		_ghost_mat.albedo_color = Color(0.5, 0.92, 1.0, 0.28 + 0.08 * sin(t * 5.0))
	if _model != null:
		_model.position.y = 0.03 * sin(t * 6.0)
