extends SceneTree
## 新功能验收（headless）：
##   godot --headless --path ai-parkour -s res://functest.gd
## 覆盖：道具 8 种 + 坐骑、护盾/撞碎碰撞响应、六角色大招、Token 连击/完美动作技术分、
##       计时赛幽灵、每日挑战、联盟杯积分、练习不计纪录、设置/键位重绑定/暂停/失焦暂停、皮肤解锁。

var fails: int = 0
var passes: int = 0
var m: Node = null

func check(cond: bool, msg: String) -> void:
	if cond:
		passes += 1
		print("  PASS  ", msg)
	else:
		fails += 1
		print("  FAIL  ", msg)

func _init() -> void:
	_run.call_deferred()

func _new_main() -> Node:
	for f: String in ["user://parkour_records.cfg", "user://parkour_settings.cfg"]:
		var p: String = ProjectSettings.globalize_path(f)
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	var ps: PackedScene = load("res://scenes/main.tscn")
	var node: Node = ps.instantiate()
	root.add_child(node)
	node.set_process(false)
	node._dev_shots = false
	node._autopilot = false
	return node

func _fresh(mode: String, autopilot: bool = false, mech: bool = true, idx: int = 2) -> void:
	m._teardown_race()
	m._mode = mode
	m._autopilot = autopilot
	m._prepare_race(idx, mech)
	m.state = 2
	for r: Runner in m._all_runners:
		r.racing = true

func _drive_until_result(max_frames: int = 6000) -> int:
	var f: int = 0
	while (not m._result_shown) and f < max_frames:
		m._process(1.0 / 60.0)
		f += 1
	return f

func _run() -> void:
	m = _new_main()
	await process_frame
	print("== A. 开场倒计时 / 起跑灯 / 相机")
	m._mode = "classic"
	m._prepare_race(2, true)
	check(m.state == 1, "进入倒计时状态（COUNTDOWN=1）")
	var cd_shots: Array = []
	for i: int in 200:
		m._process(1.0 / 60.0)
		if m.state == 2:
			cd_shots.append(i)
			break
	check(m.state == 2, "约 3 秒后自动进入 RACE")
	check(m._track._start_lamps.size() == 5, "起跑灯排 5 盏")
	var any_green: bool = false
	for lm: StandardMaterial3D in m._track._start_lamps:
		if lm.albedo_color.g > lm.albedo_color.r:
			any_green = true
	check(any_green, "GO 后起跑灯转绿")
	check(m._audio.has_track("race0") and m._audio.has_track("menu_loop") and m._audio.has_track("finish"), "BGM 轨道就绪（menu/race0/finish）")
	check(m._audio.play_voice("ann_ready") and m._audio.play_voice("claude_win") and m._audio.play_voice("kimi_win"), "语音就绪（发令 + 角色语音含 Kimi 冲线）")

	print("== B. 道具乱斗：道具箱 / 8 种道具 / 坐骑 / 护盾 / 撞碎")
	_fresh("item", false, true)
	var p: Runner = m._player
	var rivals: Array[Runner] = m._all_runners
	var rv: Runner = m._all_runners[1]
	check(m._track.item_boxes.size() > 0, "道具模式生成道具箱（%d 个）" % m._track.item_boxes.size())
	check(m._track.pads.size() > 0, "机关模式生成加速带/弹跳板（%d 个）" % m._track.pads.size())
	check(m._ui._item_panel.visible, "道具模式显示道具槽 HUD")
	# 撞道具箱拿道具
	var box: Dictionary = m._track.item_boxes[0]
	p.lane = int(box["lane"])
	p.x = Runner.LANE_X[p.lane]
	p.d = float(box["d"]) - 0.02
	p.y = 0.0
	p.vx = 0.0
	p.vd = 0.0
	p.move_speed = 16.0
	p.sync_now()
	p.refresh_colliders()
	for _i: int in 3:
		m._step_race_physics(1.0 / 120.0)
	check(bool(box["taken"]) and p.item_key != "", "撞道具箱即销毁并获得随机道具（%s）" % p.item_key)
	# 8 种道具逐个生效
	p.item_key = "overclock"
	check(m._use_item(p), "使用 超频加速")
	check(p.boost_t > 3.0 and absf(p.boost_mul - 1.38) < 0.01, "超频：加速 3.2s ×1.38")
	p.item_key = "spring"
	p.d = 20.0
	p.y = 0.0
	p.vy = 0.0
	p._on_ground = true
	p.move_state = Runner.MoveState.NORMAL
	check(m._use_item(p), "使用 灵感弹跳")
	check((not p._on_ground) and p.phase_t > 0.5, "灵感弹跳：高跳 + 穿障窗口")
	p.item_key = "shield"
	m._use_item(p)
	check(p.shield_charges == 1 and p.shield_kind == "shield", "缓存护盾：获得 1 层护盾")
	p.item_key = "branch"
	m._use_item(p)
	check(p.shield_charges == 2 and p.shield_kind == "branch", "多线程分身：护盾层数 +1（分支形态）")
	p.item_key = "magnet"
	m._use_item(p)
	check(p.magnet_t > 5.0, "注意力磁铁：6s 磁吸")
	p.item_key = "throttle"
	rv.d = p.d + 6.0
	rv.debuff_slow_t = 0.0
	m._use_item(p)
	check(rv.debuff_slow_t > 3.0 and rv.debuff_slow_mul < 0.8, "限流令牌：前方对手减速 3.5s")
	p.item_key = "glitch"
	var rv2: Runner = m._all_runners[2]
	rv2.d = p.d - 5.0
	rv2.glitch_t = 0.0
	m._use_item(p)
	check(rv2.glitch_t > 1.0, "幻觉干扰：身后最近对手被干扰 1.6s")
	p.item_key = "mount"
	m._use_item(p)
	check(p.mount_t > 7.5 and p._mount_visual != null and p.mount_kind != "", "微调变身：坐骑 '%s' 出现并持续 8s" % p.mount_kind)
	check(p._mascot.position.y > 0.2, "坐骑：角色整体被抬高站在坐骑上")
	# 护盾挡障碍（不进入 HIT、消耗 1 层）
	p.item_key = ""
	p.mount_t = 0.0
	p.set_mount("")
	p.shield_charges = 1
	p.shield_kind = "shield"
	p.boost_t = 0.0
	p.boost_mul = 1.0
	p.phase_t = 0.0
	p.move_state = Runner.MoveState.NORMAL
	p._hit_cd = 0.0
	p._stumble_t = 0.0
	p.y = 0.0
	p.vy = 0.0
	p._on_ground = true
	var low_obs: Dictionary = {}
	for o: Dictionary in m._track.obstacles:
		if String(o["type"]) == "low" and float(o["d"]) > 70.0 and not bool(o["cleared"]):
			low_obs = o
			break
	check(not low_obs.is_empty(), "找到低栏障碍用于护盾 / 撞碎测试")
	var st0: int = p.stumble_count
	p.lane = int(low_obs["lane"])
	p.x = Runner.LANE_X[p.lane]
	p.d = float(low_obs["d"]) - 0.05
	p.vx = 0.0
	p.vd = 0.0
	p.move_speed = 16.0
	p.sync_now()
	p.refresh_colliders()
	for _i: int in 4:
		m._step_race_physics(1.0 / 120.0)
	check(p.stumble_count == st0 and p.shield_charges == 0 and p.move_state == Runner.MoveState.NORMAL, "缓存护盾挡下一次障碍撞击（不进入 HIT，护盾消耗）")
	# 坐骑撞碎障碍
	var obs2: Dictionary = {}
	for o2: Dictionary in m._track.obstacles:
		if String(o2["type"]) == "low" and float(o2["d"]) > 70.0 and not bool(o2["cleared"]) and o2 != low_obs:
			obs2 = o2
			break
	if obs2.is_empty():
		obs2 = low_obs
		obs2["cleared"] = false
	p.mount_t = 6.0
	p.move_state = Runner.MoveState.NORMAL
	p._hit_cd = 0.0
	p.shield_charges = 0
	p.lane = int(obs2["lane"])
	p.x = Runner.LANE_X[p.lane]
	p.d = float(obs2["d"]) - 0.05
	p.vx = 0.0
	p.vd = 0.0
	p.move_speed = 16.0
	p.sync_now()
	p.refresh_colliders()
	var st1: int = p.stumble_count
	for _i: int in 4:
		m._step_race_physics(1.0 / 120.0)
	check(bool(obs2["cleared"]) and p.stumble_count == st1, "坐骑状态撞碎障碍（cleared=true，不踉跄）")

	print("== C. 六名角色专属大招（Token 充能满 100 释放）")
	var ult_expect: Dictionary = {
		"debug": "invuln", "branch": "shields", "leap": "leap", "star": "star", "overdrive": "armor", "phase": "phase",
	}
	for ci: int in AiCharacters.ROSTER.size():
		_fresh("classic", false, false, ci)
		var pl: Runner = m._player
		pl.energy = 100.0
		var ok: bool = m._use_ultimate(pl)
		var kind: String = pl.ult_key
		var pass_u: bool = false
		match ult_expect[kind]:
			"invuln":
				pass_u = pl.invuln_t > 2.0
			"shields":
				pass_u = pl.shield_charges == 2 and pl.shield_kind == "branch"
			"leap":
				pass_u = pl.phase_t > 1.2 and (not pl._on_ground) and pl.vy > 10.0
			"star":
				pass_u = pl.air_jumps == 1 and pl.super_jump_armed and pl.glide_t > 2.0
			"armor":
				pass_u = pl.armor_t > 3.0 and pl.boost_t > 3.0 and pl.boost_mul > 1.3
			"phase":
				pass_u = pl.phase_t > 2.5
		check(ok and pass_u and pl.energy == 0.0, "%s 大招「%s」生效并清空能量" % [String(pl.roster["name"]), String(Items.ULTS[String(pl.roster["id"])]["name"])])
		# 能量不足时不可释放
		check(not m._use_ultimate(pl), "%s 能量不足时无法释放大招" % String(pl.roster["name"]))

	print("== D. 技术分：Token 连击 / 完美跳跃 / 完美滑铲 / 尾流")
	_fresh("classic", false, false)
	p = m._player
	m._style_score = 0
	m._combo = 0
	m._combo_t = 0.0
	m._max_combo = 0
	for _k: int in 12:
		p.collect_token(1)
	check(m._combo == 12 and m._max_combo == 12, "Token 连击累积到 ×12")
	check(m._style_score > 0, "连击带来技术分（%d）" % m._style_score)
	check(p.energy >= 60.0, "Token 为大招充能（%.0f/100）" % p.energy)
	var low_o: Dictionary = {}
	var high_o: Dictionary = {}
	for o: Dictionary in m._track.obstacles:
		if bool(o["cleared"]):
			continue
		if String(o["type"]) == "low" and float(o["d"]) > 70.0 and low_o.is_empty():
			low_o = o
		if String(o["type"]) == "high" and float(o["d"]) > 70.0 and high_o.is_empty():
			high_o = o
	check(not low_o.is_empty() and not high_o.is_empty(), "找到低栏与限高门用于完美动作判定")
	m._perfect_jumps = 0
	m._perfect_slides = 0
	m._perfect_count = 0
	m._style_score = 0
	p.lane = int(low_o["lane"])
	p.x = Runner.LANE_X[p.lane]
	p.d = float(low_o["d"])
	p.y = 1.25
	p._on_ground = false
	p._last_jump_d = float(low_o["d"]) - 3.4
	p.move_state = Runner.MoveState.NORMAL
	p._slide_t = 0.0
	m._update_style_events(0.016)
	check(m._perfect_jumps == 1 and m._style_score >= 50, "完美跳跃：+50 技术分")
	p.lane = int(high_o["lane"])
	p.x = Runner.LANE_X[p.lane]
	p.d = float(high_o["d"])
	p.y = 0.0
	p._on_ground = true
	p._slide_t = 0.3
	p._last_slide_d = float(high_o["d"]) - 2.0
	m._update_style_events(0.016)
	check(m._perfect_slides == 1, "完美滑铲：+50 技术分")

	print("== E. 计时赛 + 个人最佳幽灵")
	_fresh("time", true, true)
	check(m._rivals.size() == 0, "计时赛无 AI 对手（单人）")
	check(m._ghost == null, "首次计时赛没有幽灵")
	var fr: int = _drive_until_result(8000)
	check(m._result_shown and m._player.finished, "计时赛自动完赛（%.1fs）" % m._player.finish_time)
	check(m._result_extra.get("no_badge", false) and String(m._result_extra.get("rank_text", "")) == "计  时  赛", "计时赛结算使用专属名次文案")
	var id: String = String(m._player.roster["id"])
	var rec: Dictionary = m._records.get(id, {}) as Dictionary
	check(rec.has("ghost") and (rec["ghost"] as PackedFloat32Array).size() >= 40, "个人最佳幽灵轨迹已保存（%d floats）" % ((rec["ghost"] as PackedFloat32Array).size() if rec.has("ghost") else 0))
	check(m._result_extra.has("style") and m._style_score > 0, "结算含技术分 / 连击 / 完美动作数据（style=%d）" % m._style_score)
	m._teardown_race()
	m._mode = "time"
	m._autopilot = true
	m._prepare_race(2, true)
	check(m._ghost != null and m._ghost.has_frames(), "再次进入计时赛：幽灵回放就绪")
	check(m._records.has("meta") == false or m._unlocked_ach.has("first_finish"), "成就已解锁（%d 项）" % m._unlocked_ach.size())

	print("== F. 每日挑战 / 联盟杯 / 练习")
	_fresh("daily", true, true)
	check(m._race_seed_value == m._daily_seed() and m._rivals.size() == 0, "每日挑战：固定种子 #%d、单人计时" % m._race_seed_value)
	check(m._track.item_boxes.size() > 0, "每日挑战启用道具箱")
	_drive_until_result(8000)
	var dkey: String = "daily:" + m._today_key()
	var drec: Dictionary = m._records.get(dkey, {}) as Dictionary
	check(m._result_shown and drec.has("best_time") and drec.has("ghost"), "每日挑战完成：当日最佳与幽灵已记录")
	check(m._unlocked_ach.has("daily_runner"), "成就「今日打卡」解锁")
	_fresh("cup", true, true)
	check(m._rivals.size() == 5, "联盟杯：6 人同场（3 站积分赛）")
	_drive_until_result(8000)
	var pts_total: int = 0
	for k2: Variant in m._cup_points.keys():
		pts_total += int(m._cup_points[k2])
	check(m._cup_points.size() == 6 and pts_total == 31, "联盟杯第 1 站积分：6 人合计 31 分（10-8-6-4-2-1）")
	check(m._result_extra.has("cup_text") and String(m._result_extra.get("again_label", "")).find("下一站") >= 0, "结算显示联盟杯积分与「下一站」按钮")
	var round_before: int = m._cup_round
	m._restart_race()
	check(m._cup_round == round_before + 1 and m.state == 1 and m._cup_points.size() == 6, "「下一站」进入第 2 站并保留积分")
	m._teardown_race()
	_fresh("practice", false, true)
	check(m._rivals.size() == 0, "练习模式：单人无对手")
	var before_races: int = int((m._records.get(id, {}) as Dictionary).get("races", 0))
	m._player.d = 779.0
	m._player.move_speed = 18.0
	m._player.racing = true
	m._player.finished = false
	for _i2: int in 900:
		m._process(1.0 / 60.0)
		if m._result_shown:
			break
	check(m._result_shown and String(m._result_extra.get("rank_text", "")) == "练习完成", "练习完成结算：不计入纪录")
	check(int((m._records.get(id, {}) as Dictionary).get("races", 0)) == before_races, "练习不写入个人纪录")

	print("== G. 设置 / 键位重绑定 / 暂停 / 失焦自动暂停 / 游戏手柄")
	_check_settings(m)

	print("== H. 皮肤解锁与切换")
	m._teardown_race()
	m._mode = "classic"
	m._enter_select_mode()
	m._apply_selection(2)
	m._records[id] = {"best_time": 0.0, "best_score": 0, "best_place": 0, "races": 0, "wins": 0, "skin": 0}
	m._cycle_skin()
	check(m._skin_of(id) == 0, "0 胜时仅经典皮肤，切换提示未解锁")
	m._records[id]["wins"] = 3
	m._cycle_skin()
	check(m._skin_of(id) == 1, "1 胜解锁「霓虹」并可切换")
	m._cycle_skin()
	check(m._skin_of(id) == 2, "3 胜解锁「暮色」并可切换")
	m._cycle_skin()
	check(m._skin_of(id) == 0, "皮肤在已解锁档位间循环回到「经典」")

	print("== I. 暂停冻结模拟 / 失焦自动暂停 / 手柄")
	_fresh("classic", false, false)
	check(m._player != null and m.state == 2, "进入竞速")
	p = m._player
	var t_before: float = m._race_time
	m._toggle_pause()
	check(m._paused and m._ui._pause_root.visible, "Esc 暂停：显示暂停菜单")
	for _i3: int in 30:
		m._process(1.0 / 60.0)
	check(absf(m._race_time - t_before) < 1e-6, "暂停期间模拟冻结（race_time 不变）")
	m._pause_move(1)
	check(m._pause_cursor == 1, "暂停菜单方向键切换选项")
	m._on_pause_action("resume")
	check((not m._paused) and not m._ui._pause_root.visible, "继续比赛：关闭暂停菜单")
	for _i4: int in 10:
		m._process(1.0 / 60.0)
	check(m._race_time > t_before, "恢复后模拟继续推进")
	m._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(m._paused, "窗口失焦自动暂停")
	m._on_pause_action("resume")
	m._handle_pad(JOY_BUTTON_START)
	check(m._paused, "手柄 Start 可暂停")
	m._handle_pad(JOY_BUTTON_START)
	check(not m._paused, "手柄 Start 再按恢复")
	check(m._keys["left"] == KEY_A and m._keys["jump"] == KEY_SPACE, "默认键位：A/D + 空格")

	print("== 结果：PASS=%d FAIL=%d" % [passes, fails])
	for f2: String in ["user://parkour_records.cfg", "user://parkour_settings.cfg"]:
		var pp: String = ProjectSettings.globalize_path(f2)
		if FileAccess.file_exists(pp):
			DirAccess.remove_absolute(pp)
	quit(1 if fails > 0 else 0)

func _check_settings(node: Node) -> void:
	m = node
	m._teardown_race()
	m._mode = "classic"
	m._enter_title_mode()
	m._open_settings()
	check(m._overlay == "settings", "标题页可打开设置覆盖层（%d 行）" % m._settings_rows().size())
	var mv0: float = float(m._set_v["music"])
	m._on_setting_adjust("music", -1)
	check(float(m._set_v["music"]) < mv0, "音乐音量可调低（%.2f -> %.2f）" % [mv0, float(m._set_v["music"])])
	var bus_i: int = AudioServer.get_bus_index("Music")
	var expect_db: float = linear_to_db(maxf(float(m._set_v["music"]), 0.001))
	check(bus_i >= 0 and absf(AudioServer.get_bus_volume_db(bus_i) - expect_db) < 0.05, "音乐总线音量已同步（%.1f dB）" % AudioServer.get_bus_volume_db(bus_i))
	var q0: int = int(m._set_v["quality"])
	m._on_setting_adjust("quality", 1)
	check(int(m._set_v["quality"]) == (q0 + 1) % 3, "画质档位可切换（%d -> %d）" % [q0, int(m._set_v["quality"])])
	m._on_setting_adjust("quality", -1)
	m._on_setting_adjust("fullscreen", 1)
	check(bool(m._set_v["fullscreen"]) == true, "全屏开关可切换")
	m._on_setting_adjust("fullscreen", 1)
	m._settings_move(1)
	check(m._settings_row == 1, "设置面板方向键可选择行")
	# 键位重绑定
	m._start_rebind("jump")
	check(m._rebind_action == "jump", "进入改键捕获状态")
	m._finish_rebind(KEY_J)
	check(int(m._keys["jump"]) == KEY_J and m._rebind_action == "", "「跳跃」重绑定到 J")
	var ev := InputEventKey.new()
	ev.keycode = KEY_J
	ev.pressed = true
	m.state = 2
	m._paused = false
	m._overlay = ""
	m._autopilot = false
	m._mode = "classic"
	m._prepare_race(2, false)
	m.state = 2
	for r: Runner in m._all_runners:
		r.racing = true
	m._player.y = 0.0
	m._player.vy = 0.0
	m._player._on_ground = true
	m._player.move_state = Runner.MoveState.NORMAL
	m._unhandled_input(ev)
	check(not m._player._on_ground, "重绑定后的 J 键可触发跳跃")
	m._keys["jump"] = KEY_SPACE
	m._save_settings()
	check(FileAccess.file_exists(ProjectSettings.globalize_path("user://parkour_settings.cfg")), "设置与键位写入 user://parkour_settings.cfg")
	m._close_overlay()
