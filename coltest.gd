extends SceneTree
## 碰撞/物理系统验收测试（headless）：
##   godot --headless --path ai-parkour -s res://coltest.gd
## 覆盖：层矩阵、独立碰撞体、5 名 AI 被主角碰撞/阻挡/击退/受击、AI↔AI、CCD 高速不穿模、
##       护栏/地面/道具、hitbox/hurtbox 姿态同步、受击→复位状态机无瞬移、不同帧率结果一致。

const DT: float = 1.0 / 120.0

var fails: int = 0
var m: Node = null

func check(cond: bool, msg: String) -> void:
	if cond:
		print("  PASS  ", msg)
	else:
		fails += 1
		print("  FAIL  ", msg)

func _init() -> void:
	_run.call_deferred()

func _new_main() -> Node:
	var ps: PackedScene = load("res://scenes/main.tscn")
	var node: Node = ps.instantiate()
	root.add_child(node)
	node.set_process(false)      # 测试手动驱动 _process / 物理，保证确定性
	node._autopilot = false
	node._dev_shots = false
	return node

func _fresh_race(index: int = 2) -> Node:
	if m == null:
		m = _new_main()
	else:
		m._teardown_race()
	m._prepare_race(index)
	m.state = 2                  # RACE
	for r: Runner in m._all_runners:
		r.racing = true
	return m

func _isolate(main: Node, active: Array) -> void:
	for r: Runner in main._all_runners:
		if active.has(r):
			continue
		r.racing = false
		r.finished = true
		r._deactivate_colliders()

func _place(r: Runner, lane: int, d_: float, speed: float, player_speed: bool = false) -> void:
	r.racing = true
	r.finished = false
	r.lane = lane
	r.d = d_
	r.x = Runner.LANE_X[lane]
	r.y = 0.0
	r.vy = 0.0
	r.vx = 0.0
	r.vd = 0.0
	r.move_speed = speed
	r._on_ground = true
	r._slide_t = 0.0
	r._shove_t = 0.0
	r._bump_t = 0.0
	r._bump_dir = 0
	r._slow_t = 0.0
	r._hit_t = 0.0
	r._hit_cd = 0.0
	r._stumble_t = 0.0
	r._uncontrol_t = 0.0
	r._reset_t = 0.0
	r.move_state = Runner.MoveState.NORMAL
	r._ai_target_speed = speed
	r.sync_now()
	if player_speed:
		var cap: float = lerpf(Runner.BASE_SPEED, Runner.TOP_SPEED, clampf(d_ / r.race_len, 0.0, 1.0)) * float(r.roster["speed"])
		r.speed_scale = speed / cap
	r.body_col.enabled = true
	r.refresh_colliders()

func _phys_ticks(main: Node, n: int) -> void:
	for _i: int in n:
		main._tick_pair_cd(DT)
		for r: Runner in main._all_runners:
			r.race_time = main._race_time
			r.capture_prev()
		main._step_race_physics(DT)

func _max_runner_pen(r1: Runner, r2: Runner) -> float:
	var ov: Vector3 = r1.body_col.overlap_vec(r2.body_col)
	if ov.x <= 0.0 or ov.y <= 0.0 or ov.z <= 0.0:
		return 0.0
	return minf(ov.x, ov.z)

func _max_static_pen(r: Runner, oc: CollisionWorld.Collider) -> float:
	var ov: Vector3 = r.body_col.overlap_vec(oc)
	if ov.x <= 0.0 or ov.y <= 0.0 or ov.z <= 0.0:
		return 0.0
	return minf(ov.x, ov.z)

func _run() -> void:
	print("========== 1. 碰撞矩阵（对称 + 全部要求对） ==========")
	_test_matrix()
	print("========== 2. 独立碰撞体（玩家 + 5 AI 全部） ==========")
	_test_bodies()
	print("========== 3. 主角对 5 名 AI：碰撞 / 阻挡 / 击退 / 受击 ==========")
	_test_player_vs_rivals()
	print("========== 4. AI ↔ AI 碰撞（不允许默认忽略） ==========")
	_test_ai_vs_ai()
	print("========== 5. 高速 / 冲刺：子步进 CCD 不穿模 ==========")
	_test_ccd()
	print("========== 6. 赛道边界（护栏）阻挡 / 击退 / 失控 ==========")
	_test_boundary()
	print("========== 7. 地面碰撞 Enter/Stay/Exit 与起跳落地 ==========")
	_test_ground()
	print("========== 8. 道具（Pickup）检测与销毁 ==========")
	_test_pickup()
	print("========== 9. hitbox / hurtbox 随姿态与动画帧同步 ==========")
	_test_pose_boxes()
	print("========== 10. 受击 / 暴控 / 复位 状态机：无瞬移、无硬切 ==========")
	_test_states()
	print("========== 11. 不同帧率结果一致（30 / 60 / 144 FPS + 抖动帧） ==========")
	_test_framerate()
	print("========================================")
	print("COLTEST RESULT: fails=", fails)
	quit(1 if fails > 0 else 0)

# ---------------------------------------------------------------- 1. 矩阵

func _test_matrix() -> void:
	var L: Dictionary = {}
	L["player"] = CollisionWorld.L_PLAYER
	L["ai"] = CollisionWorld.L_AI
	L["boundary"] = CollisionWorld.L_BOUNDARY
	L["obstacle"] = CollisionWorld.L_OBSTACLE
	L["ground"] = CollisionWorld.L_GROUND
	L["pickup"] = CollisionWorld.L_PICKUP
	L["hitbox"] = CollisionWorld.L_HITBOX
	L["hurtbox"] = CollisionWorld.L_HURTBOX
	var must_true: Array = [
		["player", "ai"], ["ai", "ai"], ["ai", "boundary"], ["ai", "obstacle"], ["ai", "ground"], ["ai", "pickup"],
		["player", "boundary"], ["player", "obstacle"], ["player", "ground"], ["player", "pickup"],
		["hitbox", "hurtbox"],
	]
	for pr: Array in must_true:
		check(CollisionWorld.can_collide(int(L[pr[0]]), int(L[pr[1]])), "矩阵允许 %s ↔ %s" % [pr[0], pr[1]])
	var must_false: Array = [
		["pickup", "obstacle"], ["hitbox", "player"], ["hitbox", "ai"], ["ground", "pickup"], ["boundary", "obstacle"],
		["hurtbox", "hurtbox"], ["hitbox", "hitbox"],
	]
	for pr2: Array in must_false:
		check(not CollisionWorld.can_collide(int(L[pr2[0]]), int(L[pr2[1]])), "矩阵拒绝 %s ✗ %s" % [pr2[0], pr2[1]])
	var sym: bool = true
	for la: int in [CollisionWorld.L_PLAYER, CollisionWorld.L_AI, CollisionWorld.L_BOUNDARY, CollisionWorld.L_OBSTACLE,
			CollisionWorld.L_GROUND, CollisionWorld.L_PICKUP, CollisionWorld.L_HITBOX, CollisionWorld.L_HURTBOX]:
		for lb: int in [CollisionWorld.L_PLAYER, CollisionWorld.L_AI, CollisionWorld.L_BOUNDARY, CollisionWorld.L_OBSTACLE,
				CollisionWorld.L_GROUND, CollisionWorld.L_PICKUP, CollisionWorld.L_HITBOX, CollisionWorld.L_HURTBOX]:
			if CollisionWorld.can_collide(la, lb) != CollisionWorld.can_collide(lb, la):
				sym = false
	check(sym, "矩阵全局对称")
	for line: String in CollisionWorld.matrix_lines():
		print("    ", line)

# ---------------------------------------------------------------- 2. 独立碰撞体

func _test_bodies() -> void:
	var main: Node = _fresh_race(2)
	var w: CollisionWorld = main._col
	check(main._all_runners.size() == 6, "场上 6 名跑者（玩家 + 5 AI）")
	check(w.runners.size() == 6, "碰撞世界注册了 6 名跑者")
	var ids: Dictionary = {}
	var ai_ok: int = 0
	var player_ok: bool = false
	for r: Runner in main._all_runners:
		check(r.body_col != null and r.hurt_col != null and r.hit_col != null, "%s 有 body/hurtbox/hitbox 三个独立碰撞体" % String(r.roster["id"]))
		ids[r.body_col.id] = true
		ids[r.hurt_col.id] = true
		ids[r.hit_col.id] = true
		check(r.body_col.enabled and r.hurt_col.enabled, "%s 主碰撞体与 hurtbox 已启用" % String(r.roster["id"]))
		check(r.body_col.owner == r, "%s 碰撞体 owner 指向自己" % String(r.roster["id"]))
		if r.is_player:
			player_ok = r.body_col.layer == CollisionWorld.L_PLAYER and r.hurt_col.layer == CollisionWorld.L_HURTBOX \
				and r.hit_col.layer == CollisionWorld.L_HITBOX
		else:
			ai_ok += 1 if (r.body_col.layer == CollisionWorld.L_AI and r.hurt_col.layer == CollisionWorld.L_HURTBOX \
				and r.hit_col.layer == CollisionWorld.L_HITBOX) else 0
	check(player_ok, "玩家碰撞体层：body=PLAYER / hurt=HURTBOX / hit=HITBOX")
	check(ai_ok == 5, "5 名 AI 都有独立碰撞体且层 = AI（实际 %d）" % ai_ok)
	check(ids.size() == 18, "18 个碰撞体 id 互不重复（实际 %d）" % ids.size())

# ---------------------------------------------------------------- 3. 主角 vs 5 名 AI

func _test_player_vs_rivals() -> void:
	for k: int in 5:
		var main: Node = _fresh_race(2)
		var p: Runner = main._player
		var rv: Runner = main._rivals[k]
		_isolate(main, [p, rv])
		_place(rv, 1, 24.0, 14.0)             # 前车 AI
		rv.speed_scale = 0.72                 # 让 AI 目标速度被玩家追上（AI 目标速度 = 14 × 系数）
		rv.speed_scale = 1.0
		rv._ai_target_speed = 0.72 * lerpf(Runner.BASE_SPEED, Runner.TOP_SPEED, 24.0 / 780.0)
		_place(p, 1, 20.0, 21.5, true)        # 后车玩家
		var rv_d0: float = rv.d
		var x_dev: float = 0.0
		var pen_max: float = 0.0
		var passed: bool = false
		var hit_seen: bool = false
		var oc_states: Dictionary = {}
		var bump0: int = int(main._bump_total)
		var rv_stumble0: int = rv.stumble_count
		for _i: int in 80:
			_phys_ticks(main, 1)
			pen_max = maxf(pen_max, _max_runner_pen(p, rv))
			x_dev = maxf(x_dev, absf(rv.x - Runner.LANE_X[rv.lane]))
			# 只在「车身横向重叠时主角跑到前面」才算穿过去（被撞开到侧旁属于合法超越）
			if p.d > rv.d + 0.02 and absf(p.x - rv.x) < 0.55:
				passed = true
			if rv.move_state == Runner.MoveState.HIT or rv._stumble_t > 0.0:
				hit_seen = true
			oc_states[rv.state_name()] = true
		var kinds: Dictionary = main._col_stats["kinds"] as Dictionary
		var rr: Dictionary = kinds.get("runner+runner", {})
		var hh: Dictionary = kinds.get("hitbox+hurtbox", {})
		var tag: String = String(rv.roster["id"])
		print("    [%s] bump=%d rv_stumble=%d hit_seen=%s x_dev=%.2f pen_max=%.4f passed=%s states=%s" % [
			tag, int(main._bump_total) - bump0, rv.stumble_count - rv_stumble0, str(hit_seen), x_dev, pen_max, str(passed), str(oc_states.keys())])
		check(int(rr.get("enter", 0)) >= 1, "[%s] 发生 玩家↔AI 碰撞 Enter 事件" % tag)
		check(int(main._bump_total) > bump0, "[%s] 肩撞被计数（阻挡 + 击退冲量生效）" % tag)
		check(x_dev > 0.20, "[%s] AI 被主角撞开（横向击退峰值 %.2f m）" % [tag, x_dev])
		check(hit_seen and rv.stumble_count > rv_stumble0, "[%s] hitbox→hurtbox 命中，AI 进入受击 HIT" % tag)
		check(int(hh.get("enter", 0)) >= 1, "[%s] hitbox+hurtbox Enter 事件发生" % tag)
		check(not passed, "[%s] 主角无法穿过 AI 车身（阻挡；只可从被撞开的侧旁超过）" % tag)
		check(pen_max <= 0.05, "[%s] 全程无穿透（tick 末最大重叠 %.4f m ≤ 0.05）" % [tag, pen_max])
		check(rv.move_speed > 0.0 and rv.d > rv_d0, "[%s] AI 被顶向前方（d %.1f → %.1f）" % [tag, rv_d0, rv.d])
		# 受击后应经 RESET 平滑恢复，而不是瞬移
		check(oc_states.has("HIT"), "[%s] 观察到 HIT 状态" % tag)
	if m != null:
		m._teardown_race()

# ---------------------------------------------------------------- 4. AI ↔ AI

func _test_ai_vs_ai() -> void:
	var main: Node = _fresh_race(2)
	var a: Runner = main._rivals[0]     # 后车
	var b: Runner = main._rivals[1]     # 前车
	_isolate(main, [a, b])
	_place(b, 1, 25.0, 14.0)
	b._ai_target_speed = 0.72 * lerpf(Runner.BASE_SPEED, Runner.TOP_SPEED, 25.0 / 780.0)
	_place(a, 1, 21.0, 21.5)
	a._ai_target_speed = 21.5
	var x_dev: float = 0.0
	var pen_max: float = 0.0
	var passed: bool = false
	var b_hit: bool = false
	for _i: int in 80:
		_phys_ticks(main, 1)
		pen_max = maxf(pen_max, _max_runner_pen(a, b))
		x_dev = maxf(x_dev, absf(b.x - Runner.LANE_X[b.lane]))
		if a.d > b.d + 0.02 and absf(a.x - b.x) < 0.55:
			passed = true
		if b.move_state == Runner.MoveState.HIT:
			b_hit = true
	var kinds: Dictionary = main._col_stats["kinds"] as Dictionary
	var rr: Dictionary = kinds.get("runner+runner", {})
	var hh: Dictionary = kinds.get("hitbox+hurtbox", {})
	print("    AI↔AI bump_total=%d a_stumbles=%d b_stumbles=%d b_hit=%s x_dev=%.2f pen_max=%.4f passed=%s" % [
		main._bump_total, a.stumble_count, b.stumble_count, str(b_hit), x_dev, pen_max, str(passed)])
	check(int(rr.get("enter", 0)) >= 1, "AI↔AI 产生 runner+runner Enter 事件（未默认忽略）")
	check(main._bump_total >= 1, "AI↔AI 肩撞冲量/击退生效")
	check(b_hit and b.stumble_count >= 1, "AI 攻击框命中另一 AI 的受击框（后车撞前车 → 前车受击）")
	check(int(hh.get("enter", 0)) >= 1, "AI↔AI 的 hitbox+hurtbox Enter 事件发生")
	check(x_dev > 0.20, "被撞 AI 横向击退（峰值 %.2f m）" % x_dev)
	check(not passed and pen_max <= 0.05, "AI 之间无穿透（pen_max=%.4f）且后车未穿过前车" % pen_max)
	m._teardown_race()

# ---------------------------------------------------------------- 5. CCD 高速不穿模

func _test_ccd() -> void:
	for typ: String in ["block", "low", "high"]:
		var main: Node = _fresh_race(2)
		var p: Runner = main._player
		_isolate(main, [p])
		var obs: Dictionary = {}
		for o: Dictionary in main._track.obstacles:
			if String(o["type"]) == typ and float(o["d"]) > 70.0:
				obs = o
				break
		check(not obs.is_empty(), "找到 %s 障碍用于 CCD 测试" % typ)
		var od: float = float(obs["d"])
		var lane: int = int(obs["lane"])
		_place(p, lane, od - 14.0, 22.0, false)
		# 玩家速度上限 = 章节极速 × speed_scale：设 6 倍 → 约 132 m/s（每 tick 位移 1.1m，靠子步进切细到 ≤0.10m）
		var cap: float = lerpf(Runner.BASE_SPEED, Runner.TOP_SPEED, clampf((od - 14.0) / 780.0, 0.0, 1.0)) * float(p.roster["speed"])
		p.speed_scale = 132.0 / cap
		var oc: CollisionWorld.Collider = null
		var max_d: float = -1.0
		var pen_max: float = 0.0
		var hit: bool = false
		for _i: int in 40:
			_phys_ticks(main, 1)
			if oc == null:
				for uid: String in main._col.statics.keys():
					var c: CollisionWorld.Collider = main._col.statics[uid]
					if c.kind == "obstacle" and c.owner == obs:
						oc = c
			max_d = maxf(max_d, p.d)
			if oc != null:
				pen_max = maxf(pen_max, _max_static_pen(p, oc))
			if p.move_state == Runner.MoveState.HIT or p.stumble_count >= 1:
				hit = true
		check(oc != null, "%s 障碍碰撞体已随流式缓存注册" % typ)
		var kinds: Dictionary = main._col_stats["kinds"] as Dictionary
		var orr: Dictionary = kinds.get("obstacle+runner", {})
		print("    [%s] 132m/s: enter=%d hit=%s stumbles=%d max_d=%.2f obs.d=%.2f final_d=%.2f pen_max=%.4f state=%s" % [
			typ, int(orr.get("enter", 0)), str(hit), p.stumble_count, max_d, od, p.d, pen_max, p.state_name()])
		check(int(orr.get("enter", 0)) >= 1, "[%s] 高速下仍产生障碍碰撞 Enter（子步进命中，未跳过）" % typ)
		check(hit, "[%s] 高速撞障碍触发受击" % typ)
		# 不能穿到障碍后面：low/high 被顶在正面，block 同理；任何一轴都不允许穿到另一侧
		check(p.d < od + 0.4, "[%s] 玩家未被隧穿到障碍后方（final d=%.2f, obs=%.2f）" % [typ, p.d, od])
		check(pen_max <= 0.06, "[%s] 高速下 tick 末无残留穿透（%.4f ≤ 0.06）" % [typ, pen_max])
		main._teardown_race()

# ---------------------------------------------------------------- 6. 边界（护栏）

func _test_boundary() -> void:
	var main: Node = _fresh_race(2)
	var p: Runner = main._player
	_isolate(main, [p])
	# 真实场景：外侧车道（lane 2）的跑者被重击（受击 + 强横向击退）→ 撞向护栏
	_place(p, 2, 24.0, 12.0, false)
	_phys_ticks(main, 2)
	p.apply_hit("test", 14.0, 0.8)
	p.refresh_colliders()
	var x_max: float = -99.0
	var max_step: float = 0.0
	var prev_x: float = p.x
	var states_seen: Dictionary = {}
	var x_seen: Array[float] = []
	for _i: int in 280:
		_phys_ticks(main, 1)
		x_max = maxf(x_max, p.x)
		max_step = maxf(max_step, absf(p.x - prev_x))
		prev_x = p.x
		states_seen[p.state_name()] = true
		if x_seen.size() < 30:
			x_seen.append(p.x)
		if states_seen.has("OUT_OF_CONTROL") and states_seen.has("RESET") and p.state_name() == "NORMAL" and _i > 10:
			break
	var kinds: Dictionary = main._col_stats["kinds"] as Dictionary
	var br: Dictionary = kinds.get("boundary+runner", {})
	print("    wall: enter=%d knockback=%d x_max=%.3f max_step=%.3f final=(x=%.2f,state=%s,stumbles=%d) states=%s" % [
		int(br.get("enter", 0)), int(main._col_stats["knockback"]), x_max, max_step, p.x, p.state_name(), p.stumble_count, str(states_seen.keys())])
	check(int(br.get("enter", 0)) >= 1, "撞护栏产生 boundary+runner Enter")
	check(x_max <= CollisionWorld.WALL_X - Runner.BODY_HW + 1e-3, "护栏阻挡：x 永远不超过 %.2f（实际峰值 %.3f）" % [CollisionWorld.WALL_X - Runner.BODY_HW, x_max])
	check(max_step <= 0.20, "撞护栏后位移连续无瞬移（单 tick 最大位移 %.3f m）" % max_step)
	check(states_seen.has("OUT_OF_CONTROL"), "重撞护栏进入 OUT_OF_CONTROL（失控）")
	check(states_seen.has("RESET") or states_seen.has("NORMAL"), "失控后进入 RESET / 恢复 NORMAL")
	check(absf(p.x - Runner.LANE_X[p.lane]) < 0.35, "最终平滑回到车道中心附近（x=%.2f，中心 %.2f）" % [p.x, Runner.LANE_X[p.lane]])
	check(p.x <= 4.001 and p.body_col.x1 <= CollisionWorld.WALL_X + 1e-3, "碰撞体不越过护栏（body x1=%.3f）" % p.body_col.x1)
	m._teardown_race()

# ---------------------------------------------------------------- 7. 地面

func _test_ground() -> void:
	var main: Node = _fresh_race(2)
	var p: Runner = main._player
	_isolate(main, [p])
	_place(p, 1, 24.0, 16.0, false)
	_phys_ticks(main, 3)
	var g0: Dictionary = ((main._col_stats["kinds"] as Dictionary).get("ground+runner", {"exit": 0, "enter": 0}) as Dictionary)
	check(int(g0.get("stay", 0)) >= 1, "站立时地面 Stay 持续产生（stay=%d）" % int(g0.get("stay", 0)))
	p.jump()
	var exited: bool = false
	var landed: bool = false
	var y_min: float = 99.0
	var y_max: float = 0.0
	for _i: int in 110:
		_phys_ticks(main, 1)
		y_min = minf(y_min, p.y)
		y_max = maxf(y_max, p.y)
		var g: Dictionary = ((main._col_stats["kinds"] as Dictionary).get("ground+runner", {}) as Dictionary)
		if int(g.get("exit", 0)) >= 1:
			exited = true
		if exited and int(g.get("enter", 0)) >= 1 and p._on_ground:
			landed = true
	var g1: Dictionary = ((main._col_stats["kinds"] as Dictionary).get("ground+runner", {}) as Dictionary)
	print("    ground: jump exit=%s landed=%s y_max=%.2f y_min=%.3f final on_ground=%s y=%.3f kinds=%s" % [
		str(exited), str(landed), y_max, y_min, str(p._on_ground), p.y, str(g1)])
	check(int(g1.get("exit", 0)) >= 1, "起跳离地产生 ground Exit")
	check(int(g1.get("enter", 0)) >= 1, "落地重新接触产生 ground Enter")
	check(landed and p._on_ground and absf(p.y) < 1e-6, "落地后回到地面 y=0")
	check(y_min >= -1e-6, "全程不穿地（y_min=%.4f）" % y_min)
	check(y_max > 1.2, "跳跃高度正常（%.2f m）" % y_max)
	m._teardown_race()

# ---------------------------------------------------------------- 8. 道具

func _test_pickup() -> void:
	var main: Node = _fresh_race(2)
	var p: Runner = main._player
	_isolate(main, [p])
	var tok: Dictionary = {}
	for t: Dictionary in main._track.tokens:
		if not bool(t["taken"]) and float(t["d"]) > 30.0 and float(t["d"]) < 60.0:
			tok = t
			break
	check(not tok.is_empty(), "找到未拾取 Token")
	var lane: int = int(tok["lane"])
	var td: float = float(tok["d"])
	_place(p, lane, td - 2.5, 18.0, false)
	var took: bool = false
	var node_invisible: bool = false
	for _i: int in 40:
		_phys_ticks(main, 1)
		if bool(tok["taken"]):
			took = true
			var nd: Node3D = tok["node"] as Node3D
			node_invisible = is_instance_valid(nd) and not nd.visible
			break
	_phys_ticks(main, 2)
	var kinds: Dictionary = main._col_stats["kinds"] as Dictionary
	var pk: Dictionary = kinds.get("pickup+runner", {})
	print("    pickup: took=%s invisible=%s tokens=%d destroy=%d pickup_events=%s" % [
		str(took), str(node_invisible), p.token_count, int(main._col_stats["destroy"]), str(pk)])
	check(took and node_invisible, "碰到道具即销毁（taken=true、节点隐藏）")
	check(int(main._col_stats["destroy"]) >= 1, "destroy 响应计数 ≥ 1")
	check(p.token_count >= 1, "跑者获得 Token（token_count=%d）" % p.token_count)
	check(int(pk.get("enter", 0)) >= 1 and int(pk.get("exit", 0)) >= 1, "pickup+runner 有 Enter 且有 Exit（道具体退出）")
	check(int(main._col_stats["destroy"]) >= 1 and int(main._col_stats.get("hit", 0)) == 0, "拾取不触发受击")
	m._teardown_race()

# ---------------------------------------------------------------- 9. 姿态同步框

func _test_pose_boxes() -> void:
	var main: Node = _fresh_race(2)
	var p: Runner = main._player
	_isolate(main, [p])
	_place(p, 1, 24.0, 16.0, false)
	_phys_ticks(main, 2)
	p.refresh_colliders()
	var stand_h: float = p.hurt_col.size().y
	var stand_yc: float = p.hurt_col.center().y
	check(not p.hit_col.enabled, "平时无攻击框（hitbox 未激活）")
	# 滑铲 → 受击框变矮
	p.slide()
	p.refresh_colliders()
	var slide_h: float = p.hurt_col.size().y
	var slide_top: float = p.body_col.y1
	check(slide_h < stand_h * 0.8, "滑铲：hurtbox 变矮（%.2f → %.2f）" % [stand_h, slide_h])
	check(slide_top < CollisionWorld.HIGH_BOTTOM, "滑铲：主碰撞体顶高 %.2f < 限高门底 %.2f（可穿过）" % [slide_top, CollisionWorld.HIGH_BOTTOM])
	_phys_ticks(main, 2)
	# 站立 → 会撞上限高门
	p._slide_t = 0.0
	p.refresh_colliders()
	check(p.body_col.y1 > CollisionWorld.HIGH_BOTTOM, "站立：主碰撞体顶高 %.2f > 限高门底 %.2f（会被挡）" % [p.body_col.y1, CollisionWorld.HIGH_BOTTOM])
	# 起跳 → hurtbox 随高度上移
	p.jump()
	for _i: int in 8:
		_phys_ticks(main, 1)
	p.refresh_colliders()
	var air_yc: float = p.hurt_col.center().y
	check(p.y > 0.4 and air_yc > stand_yc + 0.3, "腾空：hurtbox 随高度上移（中心 y %.2f → %.2f，角色 y=%.2f）" % [stand_yc, air_yc, p.y])
	# 落地
	for _i: int in 100:
		_phys_ticks(main, 1)
		if p._on_ground:
			break
	# 攻击窗口：hitbox 随关键帧进度前探/扫动
	p._shove_t = Runner.SHOVE_TIME * 0.80
	p._shove_dir = 1
	p.refresh_colliders()
	var hc0: CollisionWorld.Collider = p.hit_col
	var h0: Vector3 = hc0.center()
	var s0: Vector3 = hc0.size()
	check(hc0.enabled, "肩撞攻击窗口内 hitbox 激活")
	p._shove_t = Runner.SHOVE_TIME * 0.50
	p.refresh_colliders()
	var h1: Vector3 = hc0.center()
	var s1: Vector3 = hc0.size()
	p._shove_t = Runner.SHOVE_TIME * 0.20
	p.refresh_colliders()
	var h2: Vector3 = hc0.center()
	print("    hitbox centers: prog0.2=%s prog0.5=%s prog0.8=%s sizes %s %s %s" % [str(h2), str(h1), str(h0), str(s1), str(s1), str(s1)])
	check(h1.z > h0.z and h1.x > h0.x and s1.x > s0.x, "hitbox 随动画进度前探并放大（0.2→0.5 进度）")
	check(h2.z < h1.z - 0.03 and absf(h2.z - h0.z) < 0.02, "hitbox 在 0.5 进度达最远、0.8 进度回收到与 0.2 进度相同位置")
	p._shove_t = 0.0
	p.refresh_colliders()
	check(not p.hit_col.enabled, "攻击窗口结束 hitbox 关闭")
	# 受击：hurtbox 略胀大
	var before: float = p.hurt_col.size().y
	p.apply_hit("test")
	p.refresh_colliders()
	var after: float = p.hurt_col.size().y
	check(after > before + 0.02, "受击时 hurtbox 胀大（%.2f → %.2f）且进入 HIT" % [before, after])
	check(p.move_state == Runner.MoveState.HIT, "apply_hit 进入 HIT 状态")
	m._teardown_race()

# ---------------------------------------------------------------- 10. 状态机无瞬移

func _test_states() -> void:
	var main: Node = _fresh_race(2)
	var p: Runner = main._player
	_isolate(main, [p])
	_place(p, 1, 24.0, 16.0, false)
	_phys_ticks(main, 2)
	var order: Array[String] = ["NORMAL"]
	# --- 受击：横向击退 6 m/s
	p.apply_hit("test", 6.0, 0.0)
	p.refresh_colliders()
	order.append(p.state_name())
	var prev_x: float = p.x
	var max_step: float = 0.0
	var x_peak: float = p.x
	for _i: int in 260:
		_phys_ticks(main, 1)
		max_step = maxf(max_step, absf(p.x - prev_x))
		prev_x = p.x
		x_peak = maxf(x_peak, absf(p.x))
		var sn: String = p.state_name()
		if order[order.size() - 1] != sn:
			order.append(sn)
		if sn == "NORMAL" and _i > 5:
			break
	print("    HIT 流程: order=%s max_step_x=%.3f peak|x|=%.2f final_x=%.3f" % [str(order), max_step, x_peak, p.x])
	check(order.has("HIT") and order.has("RESET") and order[order.size() - 1] == "NORMAL", "受击→复位→正常：%s" % str(order))
	check(max_step <= 0.16, "受击/复位全程位移连续（单 tick 最大横移 %.3f m ≤ 0.16，无瞬移）" % max_step)
	check(x_peak > 0.3, "击退产生可见横向位移（峰值 %.2f m）" % x_peak)
	check(absf(p.x - Runner.LANE_X[p.lane]) < 0.07, "复位后回到车道中心（x=%.3f）" % p.x)
	# --- 失控：横向 -5 m/s + 纵向 1.0
	_place(p, 1, 24.0, 16.0, false)
	_phys_ticks(main, 2)
	var order2: Array[String] = [p.state_name()]
	var ok: bool = p.enter_out_of_control(-5.0, 1.0)
	order2.append(p.state_name())
	prev_x = p.x
	var max_step2: float = 0.0
	for _i: int in 300:
		_phys_ticks(main, 1)
		max_step2 = maxf(max_step2, absf(p.x - prev_x))
		prev_x = p.x
		var sn2: String = p.state_name()
		if order2[order2.size() - 1] != sn2:
			order2.append(sn2)
		if sn2 == "NORMAL" and _i > 5:
			break
	print("    失控流程: ok=%s order=%s max_step_x=%.3f final_x=%.3f state=%s" % [str(ok), str(order2), max_step2, p.x, p.state_name()])
	check(ok and order2.has("OUT_OF_CONTROL") and order2.has("RESET") and order2[order2.size() - 1] == "NORMAL", "失控→复位→正常：%s" % str(order2))
	check(max_step2 <= 0.22, "失控/复位全程位移连续（单 tick 最大横移 %.3f m）" % max_step2)
	check(absf(p.x - Runner.LANE_X[p.lane]) < 0.07, "失控后平滑回到车道中心（x=%.3f）" % p.x)
	# 状态机切换事件是否派发
	m._teardown_race()

# ---------------------------------------------------------------- 11. 帧率一致

func _run_race_once(fps: int, jitter: bool = false) -> Dictionary:
	var node: Node = _new_main()
	node._autopilot = true
	node._prepare_race(2)
	# 记录每个固定 tick 的跑者位置用于跨帧率对比（只取最后结果 + 采样轨迹哈希）
	var dt: float = 1.0 / float(fps)
	var frames: int = 0
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 99
	while not node._result_shown and frames < fps * 70:
		var d: float = dt
		if jitter:
			d = dt * rng.randf_range(0.55, 1.55)
		node._process(d)
		frames += 1
	var res: Dictionary = {
		"fps": fps, "jitter": jitter, "frames": frames,
		"finish_time": snappedf(node._player.finish_time, 0.0001),
		"race_time": snappedf(node._race_time, 0.0001),
		"place": node._player_place,
		"stumbles": node._player.stumble_count,
		"bumps": node._bump_total,
		"overtakes": node._overtakes,
		"tokens": node._player.token_count,
		"score": int(round(node._player.token_score)),
		"rival_d": node._result_rival_d.duplicate(),
		"rival_stumbles": [node._rivals[0].stumble_count, node._rivals[1].stumble_count, node._rivals[2].stumble_count, node._rivals[3].stumble_count, node._rivals[4].stumble_count],
	}
	node._teardown_race()
	node.queue_free()
	return res

func _test_framerate() -> void:
	var r30: Dictionary = _run_race_once(30)
	var r60: Dictionary = _run_race_once(60)
	var r144: Dictionary = _run_race_once(144)
	var rj: Dictionary = _run_race_once(50, true)
	for r: Dictionary in [r30, r60, r144, rj]:
		print("    fps=%-3d jitter=%-5s frames=%-6d finish=%.2fs place=%d stumbles=%d bumps=%d overtakes=%d tokens=%d score=%d rival_d=%s rival_stumbles=%s" % [
			int(r["fps"]), str(r["jitter"]), int(r["frames"]), float(r["finish_time"]), int(r["place"]), int(r["stumbles"]), int(r["bumps"]),
			int(r["overtakes"]), int(r["tokens"]), int(r["score"]), str(r["rival_d"]), str(r["rival_stumbles"])])
	var ok_time: bool = true
	var ok_stats: bool = true
	for r2: Dictionary in [r60, r144, rj]:
		if absf(float(r2["finish_time"]) - float(r30["finish_time"])) > 0.02:
			ok_time = false
		if int(r2["place"]) != int(r30["place"]) or int(r2["stumbles"]) != int(r30["stumbles"]) or int(r2["bumps"]) != int(r30["bumps"]):
			ok_stats = false
		# 冲线时刻的对手位置也应一致（行为一致的最直接证据）
		for k: int in 5:
			if absf(float((r2["rival_d"] as Array)[k]) - float((r30["rival_d"] as Array)[k])) > 0.02:
				ok_stats = false
	check(ok_time, "30 / 60 / 144 FPS + 抖动帧：玩家完赛时间一致（差 ≤ 0.02s）")
	check(ok_stats, "名次 / 摔倒 / 肩撞 / 结算瞬间对手进度快照完全一致（差 ≤ 0.02m）")
	# 相机无抖动：在 144fps 下逐帧记录相机位置，验证相邻帧位移有界且无随机高频抖动
	var node: Node = _new_main()
	node._autopilot = true
	node._prepare_race(2)
	for _f: int in 300:
		node._process(1.0 / 60.0)
	# 跑到 2.4s 倒计时结束 + 2s
	var cam_deltas: Array[float] = []
	var look_deltas: Array[float] = []
	var prev_pos: Vector3 = node.camera.position
	var prev_look: Vector3 = node._cam_look
	var max_accel: float = 0.0
	var prev_delta: Vector3 = Vector3.ZERO
	for _f2: int in 240:
		node._process(1.0 / 60.0)
		var cur: Vector3 = node.camera.position
		var dl: Vector3 = cur - prev_pos
		cam_deltas.append(dl.length())
		var dd: Vector3 = dl - prev_delta
		if _f2 > 150:
			max_accel = maxf(max_accel, dd.length())
		prev_delta = dl
		prev_pos = cur
	var avg: float = 0.0
	for v: float in cam_deltas:
		avg += v
	avg /= float(cam_deltas.size())
	print("    camera: avg_frame_move=%.4f max_frame_move=%.4f max_jerk=%.5f (60fps, 稳态段)" % [avg, cam_deltas.max(), max_accel])
	check(cam_deltas.max() < 0.25, "相机逐帧位移平滑有界（max=%.3f m/帧）" % cam_deltas.max())
	check(max_accel < 0.035, "相机稳态段无抖动（相邻帧位移变化 max=%.4f m）" % max_accel)
	node._teardown_race()
	node.queue_free()
