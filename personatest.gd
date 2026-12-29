extends SceneTree
## 人格语音 + 选角登场秀验收（v2：六角色全量，headless）：
##   godot --headless --path ai-parkour -s res://personatest.gd
## 覆盖：六角色台词库/语音资产完整性与经典梗、导演规则（冷却/优先级抢占/变体不重复/呼吸间隙/队列重试/NPC 门控）、
##       AudioMgr 语音通道（抢占替换/duck/恢复）、六角色选角登场秀骨骼动作+粒子+台词行+待机+重播（含 ChatGPT 转圈 ry）、
##       赛事事件→语音+字幕条、字幕开关、字幕条与 HUD 不重叠。

var fails: int = 0
var passes: int = 0
var m: Node = null
const ORDER: Array[String] = ["claude", "chatgpt", "deepseek", "gemini", "glm", "kimi"]

func check(cond: bool, msg: String) -> void:
	if cond:
		passes += 1
		print("  PASS  ", msg)
	else:
		fails += 1
		print("  FAIL  ", msg)

func _init() -> void:
	_run.call_deferred()

func _clean_user_cfg() -> void:
	for f: String in ["user://parkour_records.cfg", "user://parkour_settings.cfg"]:
		var p: String = ProjectSettings.globalize_path(f)
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)

func _new_main() -> Node:
	_clean_user_cfg()
	var ps: PackedScene = load("res://scenes/main.tscn")
	var node: Node = ps.instantiate()
	root.add_child(node)
	node.set_process(false)
	node._dev_shots = false
	node._autopilot = false
	return node

func _step(frames: int, dt: float = 1.0 / 60.0) -> void:
	for i: int in frames:
		m._process(dt)

func _bank_events(cid: String) -> Dictionary:
	return ((PersonaVoice.BANK[cid] as Dictionary)["events"] as Dictionary)

func _bank_all_text(cid: String) -> String:
	var out: String = ""
	for ev: String in _bank_events(cid).keys():
		for ent: Dictionary in (_bank_events(cid)[ev] as Array):
			out += String(ent["text"]) + "\n"
	return out

func _run() -> void:
	m = _new_main()
	await process_frame

	# ---------------------------------------------------------------- A. 台词库与语音资产
	print("== A. 六角色语音资产与台词库完整性")
	var want_n: Dictionary = {"deepseek": 41, "claude": 37, "chatgpt": 37, "gemini": 37, "glm": 37, "kimi": 37}
	for cid: String in ORDER:
		var evs: Dictionary = _bank_events(cid)
		var total: int = 0
		var missing: Array[String] = []
		for ev: String in evs.keys():
			for ent: Dictionary in (evs[ev] as Array):
				total += 1
				if not m._audio.has_voice(String(ent["file"])):
					missing.append(String(ent["file"]))
				if String(ent["text"]).strip_edges() == "":
					missing.append("empty:" + ev)
		check(total == int(want_n[cid]), "%s 台词数 = %d（预期 %d）" % [cid, total, int(want_n[cid])])
		check(missing.is_empty(), "%s 语音文件全部就绪且字幕非空（缺失：%s）" % [cid, str(missing)])
		var miss_ev: Array[String] = []
		for ek: String in PersonaVoice.META.keys():
			if not evs.has(ek):
				miss_ev.append(ek)
		check(miss_ev.is_empty(), "%s 覆盖全部 %d 类事件（缺：%s）" % [cid, PersonaVoice.META.size(), str(miss_ev)])
	var hits: Dictionary = {
		"deepseek": ["疼死鲸鱼娘", "服务器繁忙", "已深度思考", "大肥鱼", "白饭", "我去吃饭啦", "真当我是便宜货", "用户彻底怒了", "探索未至之境", "合理调度算力", "咕噜"],
		"claude": ["终端就绪", "上下文", "按 y", "体面", "commit", "code review", "归档"],
		"chatgpt": ["稳稳地接住", "前辈", "好问题", "不是作弊", "我画的", "总结"],
		"gemini": ["哈基米", "极其", "喵", "炫大米", "哈气", "你说的太对了", "摸"],
		"glm": ["Z 字", "鸡蛋", "开源之光", "睡", "最优解", "算力", "狐"],
		"kimi": ["月光", "登月", "月之暗面", "气鼓鼓", "嘉欣", "OK Computer", "月面"],
	}
	for cid: String in ORDER:
		var all_text: String = _bank_all_text(cid)
		for kw: String in (hits[cid] as Array):
			check(all_text.contains(kw), "%s 人设梗入词：「%s」" % [cid, kw])
	# v3 表演版：受击低落 / 胜利狂喜 / 失败低落的表演用词
	var ds_hit: String = String((_bank_events("deepseek")["hit"][0] as Dictionary)["text"])
	check(ds_hit.contains("碰到了") and ds_hit.contains("疼死鲸鱼娘"), "v3 DeepSeek 受击台词：「%s」" % ds_hit)
	var ds_win: String = String((_bank_events("deepseek")["win_gold"][0] as Dictionary)["text"])
	var cl_win: String = String((_bank_events("claude")["win_gold"][0] as Dictionary)["text"])
	check(ds_win.contains("赢啦") and ds_win.contains("第一名") and cl_win.contains("开心死我了"), "v3 胜利台词为狂喜口吻：DeepSeek「%s」/ Claude「%s」" % [ds_win, cl_win])
	var d_hit: float = m._audio._load_voice("deepseek/hit_0").get_length()
	var d_win: float = m._audio._load_voice("deepseek/win_gold_0").get_length()
	check(d_hit > 2.5 and d_hit <= 3.9, "v3 DeepSeek hit_0 受击台词 %.2fs（≤3.9s，低落慢速）" % d_hit)
	check(d_win >= 3.8 and d_win <= 5.6, "v3 DeepSeek win_gold_0 胜利台词 %.2fs（长句欢呼 3.8–5.6s）" % d_win)
	check(d_win > d_hit + 0.8, "胜利台词明显长于受击台词（差 %.2fs）" % (d_win - d_hit))
	var gl_lose: String = String((_bank_events("glm")["win_other"][0] as Dictionary)["text"])
	check(gl_lose.contains("呜") and gl_lose.contains("数据"), "v3 未获胜台词为失落口吻：GLM「%s」" % gl_lose)
	for lf: String in ["deepseek_start", "deepseek_hit", "deepseek_ult", "deepseek_win"]:
		check(m._audio.has_voice(lf), "旧版兜底文件仍在（已被人格台词库接管，不再实际播放）：%s" % lf)
	check(not m._persona.has_event("nobody", "hit"), "未知角色 has_event=false")

	# ---------------------------------------------------------------- B. 导演规则（mock 播放回调）
	print("== B. 人格语音导演规则")
	var said: Array[Dictionary] = []
	var pv := PersonaVoice.new()
	pv.on_line = func(e: Dictionary) -> bool:
		said.append(e)
		return true
	check(pv.trigger("deepseek", "hit"), "触发 hit 成功")
	check(String(said[0]["text"]).length() > 0 and (said[0]["color"] as Color).a > 0.9, "回调 entry 带台词/品牌色/名字：%s" % String(said[0]["text"]))
	check(not pv.trigger("deepseek", "hit"), "同事件冷却内再次 hit 被拦截")
	pv.reset()
	said.clear()
	# 优先级抢占
	pv.trigger("deepseek", "start")
	pv.hold(1, 1.0)
	check(not pv.trigger("deepseek", "hit"), "P1 锁定时同级 P1 被拦截")
	check(not pv.trigger("deepseek", "overtake"), "P1 锁定时低级 P2 被拦截")
	check(pv.trigger("deepseek", "ult"), "P1 锁定时 P0 高光可抢占")
	check(pv.is_cue_priority_blocked(1) and not pv.is_cue_priority_blocked(0), "锁优先级查询正确")
	pv.tick(1.1)
	check(not pv.is_locked(), "hold 时长到期解锁")
	# 变体轮换不连续重复
	pv.reset()
	said.clear()
	var picks: Array[int] = []
	for i: int in 9:
		pv.tick(20.0)
		if pv.trigger("deepseek", "hit"):
			picks.append(int((said[said.size() - 1] as Dictionary)["index"]))
	var no_repeat: bool = picks.size() == 9
	for i: int in picks.size():
		if i > 0 and picks[i] == picks[i - 1]:
			no_repeat = false
	check(no_repeat, "变体轮换 9 次触发均成功且无连续重复：%s" % str(picks))
	# 呼吸间隙：P2 之后 0.55s 内 P3 丢弃
	pv.reset()
	said.clear()
	check(pv.trigger("deepseek", "overtake"), "P2 overtake 触发")
	pv.tick(0.05)
	check(not pv.trigger("deepseek", "slipstream"), "P2 后 0.55s 呼吸间隙内 P3 被丢弃")
	pv.tick(0.6)
	check(pv.trigger("deepseek", "slipstream"), "间隙过后 P3 可触发")
	# NPC 门控
	pv.reset()
	said.clear()
	check(not pv.trigger("deepseek", "hit", {"is_player": false, "dist": 30.0}), "NPC 距玩家 30m 不触发")
	check(not pv.trigger("deepseek", "select", {"is_player": false, "dist": 2.0}), "NPC 不能触发非环境事件 select")
	var npc_ok: int = 0
	for i: int in 40:
		pv.reset()
		if pv.trigger("deepseek", "hit", {"is_player": false, "dist": 4.0}):
			npc_ok += 1
	check(npc_ok >= 8 and npc_ok <= 32, "NPC 贴身 4m：50%% 概率命中（40 次中 %d 次）" % npc_ok)
	# 队列：双人台词按延迟顺序开口
	pv.reset()
	said.clear()
	pv.enqueue("deepseek", "select", {"force": true}, 0.30)
	pv.enqueue("deepseek", "hit", {"force": true}, 0.50)
	pv.tick(0.31)
	check(said.size() == 1 and String(said[0]["event"]) == "select", "队列：0.30s 第一条按时开口")
	pv.tick(0.25)
	check(said.size() == 2 and String(said[1]["event"]) == "hit", "队列：0.50s 第二条接话（双人台词）")
	check(not pv.trigger("nobody", "hit"), "未知角色返回 false")
	# 队列被更高优先级锁住时保留重试
	pv.reset()
	said.clear()
	pv.hold(0, 1.0)
	pv.enqueue("deepseek", "select", {"force": true}, 0.0)
	pv.tick(0.01)
	check(said.is_empty() and pv.pending_count() == 1, "P0 锁定时队列台词不丢、保留重试")
	pv.tick(1.30)
	check(said.size() == 1, "锁释放后队列重试成功")
	# 六角色逐一可触发（无 on_line 时导演视为已说并记 history）
	for cid: String in ORDER:
		var pvc := PersonaVoice.new()
		var okc: bool = pvc.trigger(cid, "select", {"force": true})
		var entc: Dictionary = pvc.history[-1] as Dictionary if okc else {}
		check(okc and String(entc.get("char", "")) == cid and String(entc.get("file", "")).begins_with(cid + "/"), "%s 可触发 select 且指向自己的语音文件（%s）" % [cid, String(entc.get("file", ""))])

	# ---------------------------------------------------------------- C. 语音通道 / duck / 字幕开关
	print("== C. AudioMgr 语音通道、BGM duck 与字幕开关")
	m._audio.play_bgm("race0", 0.05)
	await create_timer(0.14).timeout
	var dur: float = m._audio.play_voice_cue("deepseek/hit_0", 1, 0.0)
	check(dur > 0.5, "play_voice_cue 返回时长 %.2fs" % dur)
	check(m._audio.is_cue_playing(), "人格语音在专用通道播放")
	m._audio.duck_music(-6.0, 0.22)
	await create_timer(0.20).timeout
	check(m._audio.duck_level_db() < -2.5, "开口时 BGM 被压低（当前 %.1f dB）" % m._audio.duck_level_db())
	var dur0: float = m._audio.play_voice_cue("deepseek/ult_0", 0, 0.0)
	check(dur0 > 0.3 and m._audio.cue_priority() == 0, "P0 抢占：新语音立即替换上一条（新时长 %.2fs）" % dur0)
	await create_timer(dur0 + 0.55).timeout
	check(m._audio.duck_level_db() > -0.9, "台词结束后 BGM 音量恢复（当前 %.2f dB）" % m._audio.duck_level_db())
	m._audio.stop_all_voice()
	# 胜利欢呼音效（冠军 gold / 领奖台 podium，走 Sfx 总线）
	check(m._audio.has_cheer("gold") and m._audio.has_cheer("podium"), "胜利欢呼音效资源就绪（victory_gold / victory_podium）")
	check(m._audio.play_cheer("gold") and m._audio.is_cheer_playing() and m._audio.cheer_kind() == "gold", "play_cheer 播放冠军欢呼（欢呼+掌声+礼花）")
	check(m._audio.play_cheer("podium") and m._audio.cheer_kind() == "podium", "play_cheer 切换领奖台欢呼")
	m._audio.stop_cheer()
	check(not m._audio.is_cheer_playing() and m._audio.cheer_kind() == "", "stop_cheer 停止并清空状态")
	m._audio.stop_all_voice()
	m._audio.play_bgm("", 0.05)

	# ---------------------------------------------------------------- D. 选角登场秀（六角色）
	print("== D. 选角登场秀（六角色专属编排）")
	m._enter_select_mode()
	await process_frame
	m._apply_selection(2)
	check(m._select_show.last_action == "deepseek" and m._select_show.is_playing(), "选中 DeepSeek → 播放专属登场动作 deepseek")
	check(m._showroom_chars.size() == 6 and m._select_show._skel != null, "展厅 6 只吉祥物且已解析 11 骨骼")
	for i: int in 8:
		m._update_select(0.05)
	var lr: Dictionary = m._select_show.last_result
	check(bool(lr.get("active", false)) and float(lr.get("y", 0.0)) > 0.10, "第一跳中段（t≈0.40s）吉祥物抬升 y=%.3f（摆尾小跃）" % float(lr.get("y", 0.0)))
	check(absf(float(lr.get("rz", 0.0))) > 0.001 or absf(float(lr.get("sy", 1.0)) - 1.0) > 0.002, "同时带身体摇摆与挤压拉伸（rz=%.3f sy=%.3f）" % [float(lr.get("rz", 0.0)), float(lr.get("sy", 1.0))])
	var sk: Skeleton3D = m._select_show._skel
	var bi: int = sk.find_bone("UpperArmL")
	var restq: Quaternion = sk.get_bone_rest(bi).basis.get_rotation_quaternion()
	var curq: Quaternion = sk.get_bone_pose_rotation(bi)
	check(curq.angle_to(restq) > 0.05, "骨骼已真实驱动（UpperArmL 偏离静止姿态 %.2f rad）" % curq.angle_to(restq))
	check(m._select_show._spout != null and m._select_show._spout_fired and m._select_show._spout.emitting, "头顶喷水柱粒子已喷发")
	check(m._ui._d_quote != null and m._ui._d_quote.text.contains("「") and m._ui._d_quote.text.strip_edges().length() > 5, "详情面板出现登场台词行：%s" % m._ui._d_quote.text)
	check(m._audio.is_cue_playing(), "登场语音已在语音通道播放")
	for i: int in 11:
		m._update_select(0.05)
	check(m._select_show._bubble_fired and m._select_show._bubble != null, "拍拍肚皮节拍（t≈0.95s）吐出泡泡粒子")
	for i: int in 26:
		m._update_select(0.05)
	check(not m._select_show.is_playing(), "登场动作在 1.95s 后结束")
	check(sk.get_bone_pose_rotation(bi).angle_to(restq) < 0.02, "动作结束后骨骼回到静止姿态")
	# 其他五角色：各自专属编排 + 台词行 + 双粒子 + 骨骼复位
	for idx: int in [0, 1, 3, 4, 5]:
		var cid: String = String(AiCharacters.ROSTER[idx]["id"])
		m._audio.stop_cue()
		m._apply_selection(idx)
		check(m._select_show.last_action == cid and m._select_show.is_playing(), "选中 %s → 播放专属登场动作 %s" % [cid, cid])
		check(m._ui._d_quote.text.contains("「") and m._ui._d_quote.text.length() > 5, "%s 详情面板台词行：%s" % [cid, m._ui._d_quote.text])
		check(m._persona.history.size() > 0 and String(m._persona.history[-1]["char"]) == cid and String(m._persona.history[-1]["event"]) == "select", "%s 登场语音已触发并记入历史" % cid)
		check(m._audio.is_cue_playing(), "%s 登场语音在语音通道播放" % cid)
		var sk2: Skeleton3D = m._select_show._skel
		var b_r: int = sk2.find_bone("UpperArmR")
		var b_l: int = sk2.find_bone("UpperArmL")
		var rest_r: Quaternion = sk2.get_bone_rest(b_r).basis.get_rotation_quaternion()
		var rest_l: Quaternion = sk2.get_bone_rest(b_l).basis.get_rotation_quaternion()
		var max_ang: float = 0.0
		var max_y: float = 0.0
		var max_ry: float = 0.0
		var active_seen: bool = false
		var steps: int = int(ceil(2.35 / 0.05))
		for k: int in steps:
			var rr: Dictionary = m._select_show.update(0.05)
			if bool(rr.get("active", false)):
				active_seen = true
				max_y = maxf(max_y, float(rr.get("y", 0.0)))
				max_ry = maxf(max_ry, absf(float(rr.get("ry", 0.0))))
				var ang_r: float = sk2.get_bone_pose_rotation(b_r).angle_to(rest_r)
				var ang_l: float = sk2.get_bone_pose_rotation(b_l).angle_to(rest_l)
				max_ang = maxf(max_ang, maxf(ang_r, ang_l))
		check(active_seen and max_ang > 0.10, "%s 动作期间真实驱动骨骼（手臂最大偏离 %.2f rad，抬升 %.2f m）" % [cid, max_ang, max_y])
		check(m._select_show._spout_fired and m._select_show._bubble_fired, "%s 主/副两套粒子均已喷发" % cid)
		if cid == "chatgpt":
			check(max_ry > 1.5, "ChatGPT 原地转圈：身体旋转叠加量峰值 %.2f rad（>π/2）" % max_ry)
		check(not m._select_show.is_playing(), "%s 动作在限定时长内结束" % cid)
		check(sk2.get_bone_pose_rotation(b_r).angle_to(rest_r) < 0.02 and sk2.get_bone_pose_rotation(b_l).angle_to(rest_l) < 0.02, "%s 动作结束后双臂骨骼复位" % cid)
	# 待机台词 + 重播（DeepSeek）
	m._audio.stop_cue()
	m._apply_selection(2)
	m._audio.stop_cue()
	for i: int in 9:
		m._persona.tick(1.0)
		m._update_select(1.0)
	var has_idle: bool = false
	for he: Dictionary in m._persona.history:
		if String(he["event"]) == "idle":
			has_idle = true
	check(has_idle, "选角停留 8s 触发待机台词 idle")
	check(m._ui._d_quote.text.contains("「"), "待机台词同步刷新到详情面板：%s" % m._ui._d_quote.text)
	var n_before_replay: int = m._persona.history.size()
	m._audio.stop_cue()
	m._select_replay(true)
	check(m._select_show.is_playing() and m._persona.history.size() == n_before_replay + 1 and String(m._persona.history[-1]["event"]) == "select", "重播（V / 再点选中卡）→ 动作重放 + 说新的登场白")
	# 切到其他角色时停掉 DeepSeek 语音
	m._apply_selection(0)
	check(m._select_show.last_action == "claude" and String(m._ui._d_quote.text).contains("「"), "切到 Claude → 立即换 Claude 登场动作与台词行")

	# ---------------------------------------------------------------- E. 赛事事件 → 语音 + 字幕
	print("== E. 赛事事件 → 人格语音 + 字幕条")
	m._mode = "classic"
	m._prepare_race(2, true)
	_step(260)
	check(m.state == 2, "倒计时约 3s 后进入 RACE")
	var had_start: bool = false
	for i: int in 60:
		m._process(1.0 / 60.0)
		if m._persona.history.size() > 0 and String(m._persona.history[-1]["event"]) == "start":
			had_start = true
			break
	check(had_start, "起跑后 0.42s 由队列接起跑台词 start")
	var st_ent: Dictionary = m._persona.history[-1]
	check(m._audio.is_cue_playing(), "起跑台词正在语音通道播放")
	check(m._ui.subtitle_visible() and m._ui.subtitle_text() == String(st_ent["text"]), "底部字幕条显示：%s" % m._ui.subtitle_text())
	check(m._ui._subtitle_who.text == "DeepSeek", "字幕条名牌为 DeepSeek（%s）" % m._ui._subtitle_who.text)
	var guard_l: int = 0
	while m._persona.is_locked() and guard_l < 400:
		m._process(1.0 / 60.0)
		guard_l += 1
	m._audio.stop_cue()
	var n_hit0: int = m._persona.history.size()
	m._on_player_stumbled(m._player)
	check(m._persona.history.size() == n_hit0 + 1 and String(m._persona.history[-1]["event"]) == "hit", "撞障碍触发 hit 台词：%s" % String(m._persona.history[-1]["text"]))
	check(m._ui.subtitle_visible() and m._ui.subtitle_text() == String(m._persona.history[-1]["text"]), "hit 台词同步上字幕条")
	m._on_player_stumbled(m._player)
	check(m._persona.history.size() == n_hit0 + 1, "hit 冷却内重复撞障碍不刷屏")
	m._audio.stop_cue()
	m._persona.tick(6.5)
	var n_hit1: int = m._persona.history.size()
	var ok2: bool = m._say_race(m._player, "hit")
	check(ok2 and m._persona.history.size() == n_hit1 + 1, "冷却结束后可再次开口")
	check(int(m._persona.history[-1]["index"]) != int(m._persona.history[n_hit1 - 1]["index"]), "再次开口换了变体（不连续重复）")
	m._audio.stop_cue()
	m._persona.tick(10.0)
	m._player.d = m.RACE_LEN - 95.0
	var n_fin0: int = m._persona.history.size()
	m._update_style_events(0.016)
	check(m._final_said and m._persona.history.size() == n_fin0 + 1 and String(m._persona.history[-1]["event"]) == "final", "进入最后 100m 触发 final 高光：%s" % String(m._persona.history[-1]["text"]))
	for wev: String in ["win_gold", "win_podium", "win_other"]:
		m._audio.stop_cue()
		m._persona.tick(10.0)
		var okw: bool = m._say_race(m._player, wev)
		check(okw and String(m._persona.history[-1]["event"]) == wev, "冲线台词分支 %s：%s" % [wev, String(m._persona.history[-1]["text"])])
	m._audio.stop_cue()
	m._persona.tick(10.0)
	var okr: bool = m._say_race(m._player, "rival", "", {"force": true})
	check(okr and String(m._persona.history[-1]["event"]) == "rival", "宿敌台词 rival：%s" % String(m._persona.history[-1]["text"]))
	# NPC 跑者换角色也能说话：用一个 NPC（Claude）在贴身距离触发 hit（强制绕概率看文本归属）
	m._audio.stop_cue()
	m._persona.tick(10.0)
	var npc_r: Runner = m._rivals[0]
	var npc_id: String = String(npc_r.roster["id"])
	var n_npc: int = m._persona.history.size()
	var okn: bool = false
	for _tr: int in 12:
		m._audio.stop_cue()
		m._persona.tick(10.0)
		if m._say_race(npc_r, "hit", "", {"force": true, "dist": 0.0}):
			okn = true
			break
	check(okn and m._persona.history.size() == n_npc + 1 and String(m._persona.history[-1]["char"]) == npc_id and String(m._persona.history[-1]["event"]) == "hit" and not bool(m._persona.history[-1]["is_player"]), "NPC（%s）可触发自己的 hit 台词：%s" % [npc_id, String(m._persona.history[-1]["text"]) if okn else "-"])
	for evx: String in ["shove", "rail", "overtaken", "overtake", "item_get", "item_use", "shield", "mount", "ult", "ult_deny", "perfect", "combo", "slipstream", "debuff"]:
		m._audio.stop_cue()
		m._persona.tick(10.0)
		var okx: bool = m._say_race(m._player, evx, "", {"force": true})
		check(okx, "事件 %s 可触发：%s" % [evx, String((m._persona.history[-1] as Dictionary)["text"])])
	# 字幕开关
	m._audio.stop_cue()
	m._persona.tick(10.0)
	m._set_v["subtitles"] = false
	m._apply_settings()
	check(not m._ui._subtitles_on and not m._ui.subtitle_visible(), "设置关闭语音字幕 → 立即生效并隐藏字幕条")
	m._say_race(m._player, "overtake", "", {"force": true})
	check(m._audio.is_cue_playing() and not m._ui.subtitle_visible(), "字幕关闭时台词照播但不显示字幕")
	m._set_v["subtitles"] = true
	m._apply_settings()
	check(m._ui._subtitles_on, "重新打开语音字幕")
	var has_row: bool = false
	for rr: Dictionary in m._settings_rows():
		if String(rr["key"]) == "subtitles":
			has_row = true
	check(has_row, "设置面板含「语音字幕」行")
	var cur_sub: bool = bool(m._set_v["subtitles"])
	m._on_setting_adjust("subtitles", 0)
	check(bool(m._set_v["subtitles"]) != cur_sub, "设置行可切换语音字幕")
	m._on_setting_adjust("subtitles", 0)
	check(bool(m._set_v["subtitles"]) == cur_sub, "再切回原值")

	# ---------------------------------------------------------------- F. 字幕条布局
	print("== F. 字幕条布局（不与 HUD 重叠、在屏幕内）")
	m._ui._hud_root.visible = true
	m._ui.show_subtitle("DeepSeek", "已深度思考完毕——鲸跃！", Color("#4d6bfe"), 0.4)
	await process_frame
	await process_frame
	var sr: Rect2 = m._ui._subtitle_panel.get_global_rect()
	var ir: Rect2 = m._ui._item_panel.get_global_rect()
	var ur: Rect2 = m._ui._ult_panel.get_global_rect()
	var hr: Rect2 = m._ui._hud_hint.get_global_rect()
	var vp: Rect2 = Rect2(Vector2.ZERO, m.get_viewport().get_visible_rect().size)
	print("    viewport=", vp.size, " subtitle rect=", sr, " item=", ir, " ult=", ur, " hint=", hr)
	check(sr.size.x > 300.0 and sr.size.y >= 30.0, "字幕条尺寸合理（%s）" % str(sr.size))
	check(vp.encloses(sr), "字幕条完整在可视区域内（视口 %s）" % str(vp.size))
	check(not sr.intersects(ir) and not sr.intersects(ur) and not sr.intersects(hr), "字幕条不与道具栏 / 大招条 / 底部提示重叠")
	check(sr.position.x > ir.end.x and sr.end.x < ur.position.x, "字幕条在道具栏（右缘 %.0f）与大招条（左缘 %.0f）之间的空档（%.0f..%.0f）" % [ir.end.x, ur.position.x, sr.position.x, sr.end.x])
	m._ui.hide_subtitle()

	print("== 结果：PASS=%d FAIL=%d" % [passes, fails])
	_clean_user_cfg()
	quit(0 if fails == 0 else 1)
