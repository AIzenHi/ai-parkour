class_name GameUI
extends CanvasLayer
## 全部界面（全部代码构建）：选角台 / 比赛 HUD / 冲线结算。
## 只通过信号与主流程对话，不持有任何游戏状态。
##
## 视觉：标题与按钮用站酷快乐体（OFL），数字与副标题用 Orbitron（OFL），正文用系统字体；
## 角色头像为设定图裁切（res://ui/portraits/<id>.png）；按钮/选中卡片带渐变扫光；面板切换带淡入/弹入过渡。

signal character_chosen(index: int)
signal start_requested()
signal restart_requested()
signal back_to_select_requested()
signal title_option(index: int)
signal mode_tab(index: int)
signal difficulty_pick(index: int)
signal skin_cycle()
signal pause_action(action: String)
signal setting_adjust(key: String, dir: int)
signal setting_row(row: int)
signal codex_click(action: String, arg: int)

const STAT_NAMES: Array[String] = ["速度", "弹跳", "稳健", "Token"]

class ProgressStrip extends Control:
	var _fracs: Array[float] = []
	var _colors: Array[Color] = []
	var _player: int = 0

	func set_state(fracs: Array[float], colors: Array[Color], player_idx: int) -> void:
		_fracs = fracs
		_colors = colors
		_player = player_idx
		queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var cy: float = size.y * 0.5 + 2.0
		var x0: float = 16.0
		var x1: float = w - 16.0
		draw_line(Vector2(x0 + 6.0, cy), Vector2(x1 - 6.0, cy), Color(1.0, 1.0, 1.0, 0.12), 9.0, true)
		# 分段刻度：3 段主题的分界（270m / 540m 对应 x ≈ 1/3、2/3）
		for s: int in [3, 6]:
			var sx: float = x0 + (x1 - x0) * (float(s) / 9.0)
			draw_line(Vector2(sx, cy - 10.0), Vector2(sx, cy + 8.0), Color(1.0, 1.0, 1.0, 0.30), 2.0)
		for i: int in 9:
			var tx: float = x0 + (x1 - x0) * (float(i) / 8.0)
			draw_line(Vector2(tx, cy - 4.0), Vector2(tx, cy + 4.0), Color(1.0, 1.0, 1.0, 0.10), 1.5)
		draw_rect(Rect2(x1 - 3.0, cy - 13.0, 4.0, 26.0), Color(1.0, 0.85, 0.45, 0.95))
		draw_rect(Rect2(x0 - 2.0, cy - 9.0, 3.0, 18.0), Color(0.6, 0.75, 1.0, 0.65))
		for i: int in _fracs.size():
			if i == _player:
				continue
			var px: float = x0 + (x1 - x0) * clampf(_fracs[i], 0.0, 1.0)
			draw_circle(Vector2(px, cy), 9.0, Color(0.03, 0.04, 0.1, 0.95))
			draw_circle(Vector2(px, cy), 6.2, _colors[i])
		if _player >= 0 and _player < _fracs.size():
			var px2: float = x0 + (x1 - x0) * clampf(_fracs[_player], 0.0, 1.0)
			draw_circle(Vector2(px2, cy), 13.0, Color(1.0, 1.0, 1.0, 0.96))
			draw_circle(Vector2(px2, cy), 9.5, _colors[_player])

## 分档属性条：5 格刻度，按数值 0..1 逐格部分填充（角色品牌色）。
class StatBar extends Control:
	var value: float = 0.5
	var fill_color: Color = Color("#7c9cff")

	func _init() -> void:
		custom_minimum_size = Vector2(100, 14)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_value(v: float, c: Color) -> void:
		value = clampf(v, 0.0, 1.0)
		fill_color = c
		queue_redraw()

	func _draw() -> void:
		var n: int = 5
		var gap: float = 4.0
		var cw: float = (size.x - gap * float(n - 1)) / float(n)
		var h: float = size.y
		var sb_bg := StyleBoxFlat.new()
		sb_bg.bg_color = Color(1.0, 1.0, 1.0, 0.13)
		sb_bg.set_corner_radius_all(4)
		for i: int in n:
			var x: float = float(i) * (cw + gap)
			draw_style_box(sb_bg, Rect2(x, 0.0, cw, h))
			var frac: float = clampf(value * float(n) - float(i), 0.0, 1.0)
			if frac > 0.02:
				var fg := StyleBoxFlat.new()
				fg.bg_color = fill_color
				fg.set_corner_radius_all(4)
				draw_style_box(fg, Rect2(x, 0.0, maxf(cw * frac, 9.0), h))

## HUD 金币图标：外圈暗金 + 亮金面 + 高光弧。
class CoinIcon extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(24, 24)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.5
		draw_circle(c, r, Color("#9a6410"))
		draw_circle(c, r * 0.86, Color("#ffc83d"))
		draw_circle(c, r * 0.60, Color("#ffe99a"))
		draw_arc(c, r * 0.74, -2.6, 0.7, 18, Color(1, 1, 1, 0.8), 2.0, true)

## 结算奖牌：缎带 + 金属圆章 + 中心五角星（金 / 银 / 铜 / 蓝灰）。
class MedalBadge extends Control:
	var place: int = 1
	var metal: Color = Color("#ffd24a")

	func _init() -> void:
		custom_minimum_size = Vector2(92, 96)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_place(p: int, c: Color) -> void:
		place = p
		metal = c
		queue_redraw()

	func _draw() -> void:
		var cx: float = size.x * 0.5
		var ribbon_col := Color(0.24, 0.36, 0.86)
		if place == 2:
			ribbon_col = Color(0.42, 0.50, 0.72)
		elif place == 3:
			ribbon_col = Color(0.75, 0.48, 0.30)
		elif place > 3:
			ribbon_col = Color(0.30, 0.36, 0.58)
		draw_colored_polygon(PackedVector2Array([Vector2(cx - 30, 4), Vector2(cx - 10, 4), Vector2(cx - 3, 42), Vector2(cx - 22, 42)]), ribbon_col)
		draw_colored_polygon(PackedVector2Array([Vector2(cx + 30, 4), Vector2(cx + 10, 4), Vector2(cx + 3, 42), Vector2(cx + 22, 42)]), ribbon_col.lightened(0.14))
		var mc: Vector2 = Vector2(cx, 62)
		draw_circle(mc, 32.0, Color(0.04, 0.05, 0.14, 0.9))
		draw_circle(mc, 29.0, metal.darkened(0.30))
		draw_circle(mc, 24.5, metal)
		draw_circle(mc, 19.0, metal.lightened(0.22))
		draw_arc(mc, 26.5, -2.7, -0.6, 16, Color(1, 1, 1, 0.72), 2.4, true)
		var pts := PackedVector2Array()
		for i: int in 10:
			var ang: float = -PI * 0.5 + float(i) * PI / 5.0
			var rr: float = 11.5 if i % 2 == 0 else 5.0
			pts.append(mc + Vector2(cos(ang), sin(ang)) * rr)
		draw_colored_polygon(pts, metal.darkened(0.42))

## 大招能量条：圆角底槽 + 品牌色进度 + 满能量高亮。
class UltBar extends Control:
	var frac: float = 0.0
	var fill_color: Color = Color("#7c9cff")
	var full: bool = false

	func _init() -> void:
		custom_minimum_size = Vector2(248, 14)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_state(v: float, c: Color, rdy: bool) -> void:
		frac = clampf(v, 0.0, 1.0)
		fill_color = c
		full = rdy
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(0.0, 0.0, size.x, size.y), Color(1.0, 1.0, 1.0, 0.12))
		if frac > 0.005:
			var fw: float = maxf(size.x * frac, 10.0)
			draw_rect(Rect2(0.0, 0.0, fw, size.y), fill_color.lightened(0.25) if full else fill_color)
			if full:
				draw_rect(Rect2(0.0, 1.0, fw, 3.0), Color(1, 1, 1, 0.35))

var _font_ui: Font
var _font_bold: Font
var _font_num: Font
var _portraits: Dictionary = {}
var _shimmer_tex: GradientTexture2D = null

var _root: Control
var _select_root: Control
var _hud_root: Control
var _result_root: Control

var _cards: Array[Button] = []
var _card_strips: Array[ColorRect] = []
var _card_shimmers: Array[TextureRect] = []
var _d_panel: PanelContainer
var _d_name: Label
var _d_tag: Label
var _d_desc: Label
var _d_quote: Label
var _d_best: Label
var _d_avatar: TextureRect
var _d_bars: Array[StatBar] = []
var _d_levels: Array[Label] = []

var _rank_label: Label
var _name_label: Label
var _chip: ColorRect
var _dist_label: Label
var _time_label: Label
var _token_label: Label
var _speed_label: Label
var _strip: ProgressStrip
var _center_msg: Label
var _flash: ColorRect
var _hud_hint: Label
var _debug_hint: Label
var _banner_panel: PanelContainer
var _banner_title: Label
var _banner_sub: Label
var _banner_chip: ColorRect
var _banner_tween: Tween = null
var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_tween: Tween = null

# ---- 角色语音字幕条（人格语音导演：底部居中 品牌色名牌 + 台词）
var _subtitle_panel: PanelContainer
var _subtitle_chip: ColorRect
var _subtitle_who: Label
var _subtitle_text: Label
var _subtitle_tween: Tween = null
var _subtitles_on: bool = true

var _res_rank: Label
var _res_comment: Label
var _res_record: Label
var _res_stats: Label
var _res_badge: MedalBadge
var _rows_box: VBoxContainer
var _res_panel: PanelContainer

var _flash_alpha: float = 0.0
var _flash_color: Color = Color(1.0, 0.22, 0.2)
var _msg_time_left: float = 0.0
var _selected: int = 0

# ---- 新增：标题页 / 模式条 / 道具与大招 HUD / 暂停 / 设置 / 图鉴 / 分享
var _title_root: Control
var _title_btns: Array[Button] = []
var _title_shimmers: Array[TextureRect] = []
var _title_note: Label
var _title_logo: Label
var _title_cursor: int = 0

var _mode_btns: Array[Button] = []
var _diff_btns: Array[Button] = []
var _skin_btn: Button
var _select_note: Label

var _item_panel: PanelContainer
var _item_icon_panel: PanelContainer
var _item_glyph: Label
var _item_name: Label
var _item_state: Label
var _ult_panel: PanelContainer
var _ult_label: Label
var _ult_state: Label
var _ult_bar: Control
var _style_label: Label
var _glitch_rect: ColorRect
var _glitch_left: float = 0.0
var _glitch_t: float = 0.0
var _combo_pulse: float = 0.0

var _pause_root: Control
var _pause_btns: Array[Button] = []
var _pause_cursor: int = 0

var _settings_root: Control
var _settings_title: Label
var _settings_box: VBoxContainer
var _settings_hint: Label

var _codex_root: Control
var _codex_box: VBoxContainer
var _codex_tab: int = 0

var _res_extra: Label
var _res_again_btn: Button
var _res_back_btn: Button
var _res_share_btn: Button
var _res_cup: Label

func _ready() -> void:
	layer = 10
	_font_ui = _make_font(["Microsoft YaHei UI", "Microsoft YaHei", "PingFang SC", "Noto Sans CJK SC", "SimHei", "Arial"], 500)
	_font_bold = _load_display_font("res://fonts/ZCOOLKuaiLe-Regular.ttf", _make_font(["Microsoft YaHei UI", "Microsoft YaHei", "PingFang SC", "SimHei", "Arial"], 800), 0)
	_font_num = _load_display_font("res://fonts/Orbitron.ttf", _make_font(["Consolas", "Cascadia Mono", "Courier New", "Microsoft YaHei UI"], 800), 800)
	# 角色头像（设定图裁切，带品牌色圆角底框）
	_portraits = {}
	for r: Dictionary in AiCharacters.ROSTER:
		var pid: String = String(r["id"])
		var pp: String = "res://ui/portraits/%s.png" % pid
		if ResourceLoader.exists(pp):
			var tx: Resource = load(pp)
			if tx is Texture2D:
				_portraits[pid] = tx
	_shimmer_tex = _make_shimmer_tex()
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var theme := Theme.new()
	theme.default_font = _font_ui
	theme.default_font_size = 18
	_root.theme = theme
	add_child(_root)
	_build_select()
	_build_hud()
	_build_result()
	_build_title()
	_build_pause()
	_build_settings()
	_build_codex()
	_build_debug_hint()
	enter_select()

func _build_debug_hint() -> void:
	_debug_hint = _label("碰撞调试 ON（F3 关闭）  绿=玩家  橙=AI  浅黄=hurtbox  洋红=hitbox  红=障碍  金=道具  蓝=护栏", 15, Color("#ffe27a"), _font_ui, 5, Color(0.02, 0.03, 0.08, 0.9))
	_debug_hint.position = Vector2(24, 128)
	_debug_hint.add_theme_stylebox_override("normal", _sb(Color(0.05, 0.07, 0.18, 0.72), Color(1.0, 0.86, 0.35, 0.55), 1, 10, 12, 6))
	_debug_hint.visible = false
	_debug_hint.z_index = 20
	_root.add_child(_debug_hint)

## 碰撞框调试开关对应的文字提示（F3 / --debug-colliders）。
func set_debug_hint(on: bool) -> void:
	if _debug_hint != null:
		_debug_hint.visible = on

func _process(delta: float) -> void:
	if _flash_alpha > 0.0:
		_flash_alpha = maxf(_flash_alpha - delta * 1.5, 0.0)
		_flash.color = Color(_flash_color.r, _flash_color.g, _flash_color.b, _flash_alpha)
	if _msg_time_left > 0.0:
		_msg_time_left -= delta
		if _msg_time_left <= 0.0:
			_center_msg.visible = false
	if _combo_pulse > 0.0:
		_combo_pulse = maxf(_combo_pulse - delta * 4.0, 0.0)
	if _glitch_left > 0.0:
		_glitch_left = maxf(_glitch_left - delta, 0.0)
		_glitch_t += delta
		var a: float = 0.0
		if _glitch_left > 0.0:
			a = 0.10 + 0.10 * absf(sin(_glitch_t * 41.0))
		_glitch_rect.color = Color(0.78, 0.25, 1.0, a)
		if _glitch_left <= 0.0:
			_glitch_rect.color = Color(0.78, 0.25, 1.0, 0.0)

# ---------------------------------------------------------------- 工具

func _make_font(names: Array[String], weight: int) -> Font:
	# 网页版没有系统字体：优先用打包进 res:// 的 Noto Sans SC（OFL）
	var npath: String = "res://fonts/NotoSansSC-Bold.otf" if weight > 500 else "res://fonts/NotoSansSC-Regular.otf"
	if ResourceLoader.exists(npath):
		var nres: Resource = load(npath)
		if nres is Font:
			return nres as Font
	var f := SystemFont.new()
	f.font_names = PackedStringArray(names)
	f.font_weight = weight
	return f

## 加载项目内展示字体（OFL 开源）；缺失时退回系统字体。weight>0 时用 FontVariation 拉粗可变字体的 wght 轴。
func _load_display_font(path: String, fallback: Font, weight: int) -> Font:
	if ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is Font:
			var fv := FontVariation.new()
			fv.base_font = res as Font
			if weight > 0:
				fv.variation_opentype = {2003265652: weight}   # 'wght' 轴
			fv.fallbacks = [fallback]
			return fv
	return fallback

func _make_shimmer_tex() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.40, 0.50, 0.60, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.70), Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 96
	t.height = 4
	t.fill = GradientTexture2D.FILL_LINEAR
	t.fill_from = Vector2(0.0, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	return t

## 在控件上叠加一条循环扫过的斜向高光（加色混合，父控件需裁切）。返回该高光节点（卡片选中时用 show/hide 控制）。
func _add_shimmer(parent: Control, w: float, h: float, color: Color, delay: float) -> TextureRect:
	parent.clip_contents = true
	var tr := TextureRect.new()
	tr.texture = _shimmer_tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.size = Vector2(64.0, h + 8.0)
	tr.position = Vector2(-90.0, -4.0)
	tr.modulate = Color(color.r, color.g, color.b, 0.55)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cm := CanvasItemMaterial.new()
	cm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	tr.material = cm
	parent.add_child(tr)
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_property(tr, "position:x", w + 90.0, 1.35).from(-110.0)
	tw.tween_interval(1.45)
	tw.set_loops()
	return tr

## 面板淡入过渡。
func _fade_in_root(root: Control, dur: float = 0.24) -> void:
	root.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(root, "modulate:a", 1.0, dur).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)

func _label(text: String, font_size: int, color: Color, font: Font, outline: int = 0, outline_color: Color = Color(0.02, 0.03, 0.08, 0.9)) -> Label:
	var l := Label.new()
	l.text = text
	var ls := LabelSettings.new()
	ls.font = font
	ls.font_size = font_size
	ls.font_color = color
	ls.outline_size = outline
	ls.outline_color = outline_color
	l.label_settings = ls
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _sb(bg: Color, border: Color = Color(0, 0, 0, 0), border_w: int = 0, radius: int = 14, margin_h: int = 18, margin_v: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = float(margin_h)
	sb.content_margin_right = float(margin_h)
	sb.content_margin_top = float(margin_v)
	sb.content_margin_bottom = float(margin_v)
	return sb

func _glass(border: Color = Color(0.55, 0.72, 1.0, 0.28), radius: int = 16, margin_h: int = 20, margin_v: int = 12) -> StyleBoxFlat:
	var sb := _sb(Color(0.055, 0.075, 0.17, 0.84), border, 1, radius, margin_h, margin_v)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 12
	sb.shadow_offset = Vector2(0, 4)
	return sb

func _style_button(btn: Button, bg: Color, hover: Color, pressed: Color, border: Color, border_w: int, radius: int, font: Font, font_size: int, text_color: Color) -> void:
	var mk := func(c: Color) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = c
		sb.border_color = border
		sb.set_border_width_all(border_w)
		sb.set_corner_radius_all(radius)
		sb.content_margin_left = 18.0
		sb.content_margin_right = 18.0
		sb.content_margin_top = 8.0
		sb.content_margin_bottom = 8.0
		sb.shadow_color = Color(0, 0, 0, 0.32)
		sb.shadow_size = 6
		sb.shadow_offset = Vector2(0, 3)
		return sb
	btn.add_theme_stylebox_override("normal", mk.call(bg))
	btn.add_theme_stylebox_override("hover", mk.call(hover))
	btn.add_theme_stylebox_override("pressed", mk.call(pressed))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_font_override("font", font)
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", text_color)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", text_color)
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

# ---------------------------------------------------------------- 选角界面

func _build_select() -> void:
	_select_root = Control.new()
	_select_root.name = "Select"
	_select_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_select_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_select_root)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_select_root.add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(col)

	# 标题
	var title_box := VBoxContainer.new()
	title_box.alignment = BoxContainer.ALIGNMENT_CENTER
	title_box.add_theme_constant_override("separation", -8)
	title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(title_box)
	var title := _label("AI 跑酷大赛", 84, Color("#f8f9ff"), _font_bold, 16, Color(0.06, 0.07, 0.22, 0.95))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_box.add_child(title)
	var sub := _label("AI PARKOUR CUP   ·   6 MODELS   ·   1 TRACK   ·   780 M", 19, Color("#8fe9ff"), _font_num, 8, Color(0.03, 0.04, 0.12, 0.9))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_box.add_child(sub)

	# 模式条（6 个模式按钮：经典竞速 / 道具乱斗 / 计时赛 / 每日挑战 / 联盟杯 / 练习）
	var mode_row := HBoxContainer.new()
	mode_row.alignment = BoxContainer.ALIGNMENT_CENTER
	mode_row.add_theme_constant_override("separation", 8)
	mode_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(mode_row)
	_mode_btns.clear()
	for mi: int in Items.MODE_KEYS.size():
		var mb := Button.new()
		mb.text = String((Items.MODE_INFO[Items.MODE_KEYS[mi]] as Dictionary)["name"])
		mb.focus_mode = Control.FOCUS_NONE
		mb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mb.pressed.connect(_emit_mode_tab.bind(mi))
		mode_row.add_child(mb)
		_mode_btns.append(mb)
	# 难度 + 皮肤条
	var opt_row := HBoxContainer.new()
	opt_row.alignment = BoxContainer.ALIGNMENT_CENTER
	opt_row.add_theme_constant_override("separation", 8)
	opt_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(opt_row)
	var dl := _label("难度", 14, Color(1, 1, 1, 0.62), _font_ui)
	opt_row.add_child(dl)
	_diff_btns.clear()
	for di: int in Items.DIFF_NAMES.size():
		var db := Button.new()
		db.text = Items.DIFF_NAMES[di]
		db.focus_mode = Control.FOCUS_NONE
		db.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		db.pressed.connect(_emit_difficulty.bind(di))
		opt_row.add_child(db)
		_diff_btns.append(db)
	var gapc := Control.new()
	gapc.custom_minimum_size = Vector2(26, 0)
	opt_row.add_child(gapc)
	_skin_btn = Button.new()
	_skin_btn.text = "配色皮肤：经典  (C)"
	_skin_btn.focus_mode = Control.FOCUS_NONE
	_skin_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_skin_btn.pressed.connect(func() -> void: skin_cycle.emit())
	opt_row.add_child(_skin_btn)
	_select_note = _label("", 13, Color(0.82, 0.90, 1.0, 0.72), _font_ui, 4, Color(0.02, 0.03, 0.08, 0.75))
	_select_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_select_note)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(spacer)

	# 角色卡（头像 + 名字 + 头衔 + 品牌色底条 + 选中流光）
	var card_row := HBoxContainer.new()
	card_row.alignment = BoxContainer.ALIGNMENT_CENTER
	card_row.add_theme_constant_override("separation", 10)
	card_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(card_row)
	for i: int in AiCharacters.ROSTER.size():
		var r: Dictionary = AiCharacters.ROSTER[i]
		var c: Color = r["color"] as Color
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(204, 86)
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.pressed.connect(_on_card_pressed.bind(i))
		card_row.add_child(btn)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 9)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(hb)
		hb.set_anchors_preset(Control.PRESET_FULL_RECT)
		hb.offset_left = 9.0
		hb.offset_right = -8.0
		hb.offset_top = 6.0
		hb.offset_bottom = -11.0
		var avatar := TextureRect.new()
		avatar.custom_minimum_size = Vector2(58, 58)
		avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		avatar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pid: String = String(r["id"])
		if _portraits.has(pid):
			avatar.texture = _portraits[pid] as Texture2D
		hb.add_child(avatar)
		var vb := VBoxContainer.new()
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", -1)
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(vb)
		var nl := _label(String(r["name"]), 21, Color.WHITE, _font_bold, 4, Color(0.03, 0.04, 0.12, 0.85))
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		vb.add_child(nl)
		var tl := _label(String(r["title"]), 12, Color(1, 1, 1, 0.66), _font_ui)
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		vb.add_child(tl)
		var strip := ColorRect.new()
		strip.color = c
		strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(strip)
		strip.anchor_left = 0.0
		strip.anchor_right = 1.0
		strip.anchor_top = 1.0
		strip.anchor_bottom = 1.0
		strip.offset_left = 14.0
		strip.offset_right = -14.0
		strip.offset_top = -6.0
		strip.offset_bottom = -2.0
		var shim: TextureRect = _add_shimmer(btn, 204.0, 86.0, c.lightened(0.5), 0.25 + 0.18 * float(i))
		shim.visible = false
		_cards.append(btn)
		_card_strips.append(strip)
		_card_shimmers.append(shim)

	# 详情面板
	_d_panel = PanelContainer.new()
	_d_panel.custom_minimum_size = Vector2(0, 112)
	_d_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_d_panel)
	var dh := HBoxContainer.new()
	dh.add_theme_constant_override("separation", 18)
	dh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_d_panel.add_child(dh)

	_d_avatar = TextureRect.new()
	_d_avatar.custom_minimum_size = Vector2(96, 96)
	_d_avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_d_avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_d_avatar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_d_avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dh.add_child(_d_avatar)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override("separation", 3)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dh.add_child(info)
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 12)
	name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(name_row)
	_d_name = _label("", 30, Color.WHITE, _font_bold, 6, Color(0.02, 0.03, 0.1, 0.9))
	name_row.add_child(_d_name)
	_d_tag = _label("", 17, Color(1, 1, 1, 0.74), _font_ui)
	_d_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_row.add_child(_d_tag)
	_d_desc = _label("", 15, Color(0.82, 0.86, 0.97), _font_ui)
	_d_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_d_desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(_d_desc)
	# 选角登场台词行（人格语音：选中 / 待机 / 按 V 重播时刷新为当前说的话）
	_d_quote = _label("", 15, Color(1.0, 0.90, 0.62, 0.95), _font_ui, 4, Color(0.02, 0.03, 0.1, 0.85))
	_d_quote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_d_quote.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_d_quote.clip_text = true
	info.add_child(_d_quote)
	_d_best = _label("", 14, Color(0.74, 0.82, 1.0, 0.9), _font_ui)
	_d_best.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	info.add_child(_d_best)

	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 14)
	stats.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dh.add_child(stats)
	for i: int in STAT_NAMES.size():
		var colv := VBoxContainer.new()
		colv.add_theme_constant_override("separation", 3)
		colv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stats.add_child(colv)
		var bl := _label(STAT_NAMES[i], 13, Color(1, 1, 1, 0.66), _font_ui)
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		colv.add_child(bl)
		var bar := StatBar.new()
		colv.add_child(bar)
		_d_bars.append(bar)
		var lv := _label("A", 13, Color(1, 1, 1, 0.85), _font_num)
		lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		colv.add_child(lv)
		_d_levels.append(lv)

	var start_btn := Button.new()
	start_btn.text = "开始比赛  ▶"
	start_btn.custom_minimum_size = Vector2(224, 66)
	start_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	start_btn.pressed.connect(_on_start_pressed)
	_style_button(start_btn, Color("#3657f0"), Color("#5a7dff"), Color("#2743c9"), Color(0.78, 0.88, 1.0, 0.9), 2, 20, _font_bold, 27, Color.WHITE)
	dh.add_child(start_btn)
	_add_shimmer(start_btn, 224.0, 66.0, Color(1, 1, 1, 1.0), 0.55)

	# 右上角操作提示
	var hint := _label("A D 选角   ·   V 登场   ·   Tab / 1-6 模式   ·   F 难度   ·   C 皮肤   ·   H 图鉴   ·   Enter 起跑   ·   Esc 标题", 15, Color(1, 1, 1, 0.55), _font_ui, 5, Color(0.02, 0.03, 0.08, 0.8))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_select_root.add_child(hint)
	hint.anchor_left = 1.0
	hint.anchor_right = 1.0
	hint.anchor_top = 0.0
	hint.anchor_bottom = 0.0
	hint.offset_left = -760.0
	hint.offset_right = -18.0
	hint.offset_top = 10.0
	hint.offset_bottom = 36.0

func _on_card_pressed(index: int) -> void:
	character_chosen.emit(index)

func _on_start_pressed() -> void:
	start_requested.emit()

func _stat_letter(v: float) -> String:
	if v >= 0.82:
		return "S"
	if v >= 0.60:
		return "A"
	if v >= 0.38:
		return "B"
	if v >= 0.18:
		return "C"
	return "D"

func set_selected(index: int) -> void:
	_selected = clampi(index, 0, AiCharacters.ROSTER.size() - 1)
	for i: int in _cards.size():
		var r: Dictionary = AiCharacters.ROSTER[i]
		var c: Color = r["color"] as Color
		var btn: Button = _cards[i]
		var sel: bool = i == _selected
		var base := StyleBoxFlat.new()
		base.set_corner_radius_all(14)
		base.border_color = c.lightened(0.15) if sel else Color(c.r, c.g, c.b, 0.40)
		base.set_border_width_all(3 if sel else 2)
		base.bg_color = Color(c.r * 0.32 + 0.05, c.g * 0.32 + 0.05, c.b * 0.32 + 0.08, 0.96) if sel else Color(0.065, 0.085, 0.19, 0.86)
		base.shadow_color = Color(c.r, c.g, c.b, 0.42) if sel else Color(0, 0, 0, 0.30)
		base.shadow_size = 16 if sel else 8
		base.shadow_offset = Vector2(0, 4)
		var hov := base.duplicate() as StyleBoxFlat
		hov.bg_color = Color(c.r * 0.38 + 0.06, c.g * 0.38 + 0.06, c.b * 0.38 + 0.09, 0.97) if sel else Color(0.10, 0.13, 0.27, 0.93)
		btn.add_theme_stylebox_override("normal", base)
		btn.add_theme_stylebox_override("hover", hov)
		btn.add_theme_stylebox_override("pressed", hov)
		btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		if i < _card_shimmers.size():
			_card_shimmers[i].visible = sel
	var r2: Dictionary = AiCharacters.ROSTER[_selected]
	var col: Color = r2["color"] as Color
	var cid: String = String(r2["id"])
	_d_panel.add_theme_stylebox_override("panel", _glass(Color(col.r, col.g, col.b, 0.78), 18, 20, 12))
	if _portraits.has(cid):
		_d_avatar.texture = _portraits[cid] as Texture2D
	_d_name.text = "%s" % String(r2["name"])
	_d_name.label_settings.font_color = col.lightened(0.22)
	_d_tag.text = "「%s」 · %s" % [String(r2["cn"]), String(r2["title"])]
	_d_desc.text = String(r2["desc"])
	if _d_quote != null:
		_d_quote.text = ""
	var bars: Array[float] = AiCharacters.stat_bars(r2)
	var fill_col: Color = Color(col.r * 0.55 + 0.35, col.g * 0.55 + 0.35, col.b * 0.55 + 0.35, 1.0)
	for i: int in _d_bars.size():
		var v: float = clampf(bars[i], 0.08, 1.0)
		_d_bars[i].set_value(v, fill_col)
		_d_levels[i].text = _stat_letter(v)
		_d_levels[i].label_settings.font_color = fill_col

## 选角面板显示个人最佳（best_time<=0 表示尚无记录）。
func set_best(best_time: float, best_score: int, best_place: int) -> void:
	if _d_best == null:
		return
	if best_time <= 0.0:
		_d_best.text = "尚无完赛记录 —— 跑一局，留下你的最佳成绩"
		_d_best.label_settings.font_color = Color(0.72, 0.78, 0.95, 0.72)
	else:
		_d_best.text = "个人最佳 %s   ·   最高 TOKEN %d   ·   最佳名次 第 %d 名" % [_fmt_time(best_time), best_score, best_place]
		_d_best.label_settings.font_color = Color(1.0, 0.88, 0.52, 0.95)

## 选角详情面板的「登场台词」行：text="" 时清空；color 为角色品牌色（用于调亮字色）。
func set_select_quote(text: String, color: Color = Color("#ffd24a")) -> void:
	if _d_quote == null:
		return
	_d_quote.text = "" if text == "" else ("  「%s」" % text)
	_d_quote.label_settings.font_color = color.lightened(0.42)

# ---------------------------------------------------------------- 比赛 HUD

func _build_hud() -> void:
	_hud_root = Control.new()
	_hud_root.name = "Hud"
	_hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hud_root)

	# 左上：名次
	var tl := PanelContainer.new()
	tl.add_theme_stylebox_override("panel", _glass(Color(0.55, 0.72, 1.0, 0.3), 16, 16, 10))
	tl.position = Vector2(22, 18)
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(tl)
	var tlh := HBoxContainer.new()
	tlh.add_theme_constant_override("separation", 12)
	tlh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl.add_child(tlh)
	_chip = ColorRect.new()
	_chip.custom_minimum_size = Vector2(9, 64)
	_chip.color = Color("#d97757")
	_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tlh.add_child(_chip)
	var tlv := VBoxContainer.new()
	tlv.add_theme_constant_override("separation", -2)
	tlv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tlh.add_child(tlv)
	_name_label = _label("", 17, Color(1, 1, 1, 0.78), _font_bold)
	tlv.add_child(_name_label)
	_rank_label = _label("第 1 名", 34, Color.WHITE, _font_bold, 8, Color(0.03, 0.04, 0.12, 0.95))
	tlv.add_child(_rank_label)

	# 顶部中央：进度条（带 3 段刻度）
	var tc := VBoxContainer.new()
	tc.add_theme_constant_override("separation", 0)
	tc.anchor_left = 0.5
	tc.anchor_right = 0.5
	tc.offset_left = -330.0
	tc.offset_right = 330.0
	tc.offset_top = 12.0
	tc.offset_bottom = 92.0
	tc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(tc)
	var strip_panel := PanelContainer.new()
	strip_panel.add_theme_stylebox_override("panel", _glass(Color(0.55, 0.72, 1.0, 0.28), 18, 10, 4))
	strip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tc.add_child(strip_panel)
	_strip = ProgressStrip.new()
	_strip.custom_minimum_size = Vector2(640, 46)
	_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip_panel.add_child(_strip)
	_dist_label = _label("0 / 780 m", 17, Color(1, 1, 1, 0.85), _font_num, 6, Color(0.02, 0.03, 0.08, 0.9))
	_dist_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tc.add_child(_dist_label)

	# 右上：计时与 Token（金币图标 + 数字）
	var tr := PanelContainer.new()
	tr.add_theme_stylebox_override("panel", _glass(Color(0.55, 0.72, 1.0, 0.3), 16, 18, 10))
	tr.anchor_left = 1.0
	tr.anchor_right = 1.0
	tr.offset_left = -224.0
	tr.offset_right = -22.0
	tr.offset_top = 18.0
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(tr)
	var trv := VBoxContainer.new()
	trv.add_theme_constant_override("separation", 0)
	trv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.add_child(trv)
	_time_label = _label("00:00.0", 34, Color.WHITE, _font_num)
	_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	trv.add_child(_time_label)
	var trow := HBoxContainer.new()
	trow.alignment = BoxContainer.ALIGNMENT_END
	trow.add_theme_constant_override("separation", 8)
	trow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trv.add_child(trow)
	trow.add_child(CoinIcon.new())
	_token_label = _label("0", 22, Color("#ffd24a"), _font_num)
	_token_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	trow.add_child(_token_label)
	_speed_label = _label("0 km/h", 15, Color(1, 1, 1, 0.62), _font_num)
	_speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	trv.add_child(_speed_label)
	_style_label = _label("技术分 0  ·  连击 ×0", 15, Color("#ffe08a"), _font_ui, 4, Color(0.02, 0.03, 0.08, 0.85))
	_style_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	trv.add_child(_style_label)

	# 底部操作提示
	_hud_hint = _label("A / D 变道      W / 空格 跳跃      S / ↓ 滑铲", 17, Color(1, 1, 1, 0.62), _font_ui, 6, Color(0.02, 0.03, 0.08, 0.85))
	_hud_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_root.add_child(_hud_hint)
	_hud_hint.anchor_left = 0.0
	_hud_hint.anchor_right = 1.0
	_hud_hint.anchor_top = 1.0
	_hud_hint.anchor_bottom = 1.0
	_hud_hint.offset_top = -44.0
	_hud_hint.offset_bottom = -14.0

	# 分段横幅（进度条下方居中，跨段时弹出）
	_banner_panel = PanelContainer.new()
	_banner_panel.anchor_left = 0.5
	_banner_panel.anchor_right = 0.5
	_banner_panel.anchor_top = 0.0
	_banner_panel.anchor_bottom = 0.0
	_banner_panel.offset_left = -330.0
	_banner_panel.offset_right = 330.0
	_banner_panel.offset_top = 108.0
	_banner_panel.offset_bottom = 108.0
	_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_panel.visible = false
	_banner_panel.add_theme_stylebox_override("panel", _glass(Color(0.2, 0.3, 0.6, 0.84), 16, 20, 8))
	_hud_root.add_child(_banner_panel)
	var bh := HBoxContainer.new()
	bh.alignment = BoxContainer.ALIGNMENT_CENTER
	bh.add_theme_constant_override("separation", 14)
	bh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_panel.add_child(bh)
	_banner_chip = ColorRect.new()
	_banner_chip.custom_minimum_size = Vector2(7, 46)
	_banner_chip.color = Color("#7fe9ff")
	_banner_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bh.add_child(_banner_chip)
	var btxt := VBoxContainer.new()
	btxt.add_theme_constant_override("separation", -4)
	btxt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bh.add_child(btxt)
	_banner_title = _label("", 30, Color.WHITE, _font_bold, 6, Color(0.03, 0.04, 0.12, 0.9))
	_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	btxt.add_child(_banner_title)
	_banner_sub = _label("", 12, Color(0.82, 0.92, 1.0, 0.85), _font_num)
	_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	btxt.add_child(_banner_sub)

	# 超车提示条（右侧，计时面板下方）
	_toast_panel = PanelContainer.new()
	_toast_panel.anchor_left = 1.0
	_toast_panel.anchor_right = 1.0
	_toast_panel.anchor_top = 0.0
	_toast_panel.anchor_bottom = 0.0
	_toast_panel.offset_left = -270.0
	_toast_panel.offset_right = -22.0
	_toast_panel.offset_top = 114.0
	_toast_panel.offset_bottom = 114.0
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.visible = false
	_toast_panel.add_theme_stylebox_override("panel", _glass(Color(0.2, 0.3, 0.6, 0.84), 14, 16, 6))
	_hud_root.add_child(_toast_panel)
	_toast_label = _label("", 19, Color("#9fe6ff"), _font_bold, 4, Color(0.03, 0.04, 0.12, 0.9))
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_panel.add_child(_toast_label)

	# 道具槽（左下，道具乱斗显示）
	_item_panel = PanelContainer.new()
	_item_panel.anchor_left = 0.0
	_item_panel.anchor_right = 0.0
	_item_panel.anchor_top = 1.0
	_item_panel.anchor_bottom = 1.0
	_item_panel.offset_left = 22.0
	_item_panel.offset_right = 318.0
	_item_panel.offset_top = -126.0
	_item_panel.offset_bottom = -22.0
	_item_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_item_panel.visible = false
	_item_panel.add_theme_stylebox_override("panel", _glass(Color(0.6, 0.8, 1.0, 0.35), 16, 14, 10))
	_hud_root.add_child(_item_panel)
	var ih := HBoxContainer.new()
	ih.add_theme_constant_override("separation", 12)
	ih.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_item_panel.add_child(ih)
	_item_icon_panel = PanelContainer.new()
	_item_icon_panel.custom_minimum_size = Vector2(56, 56)
	_item_icon_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_item_icon_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_item_icon_panel.add_theme_stylebox_override("panel", _sb(Color(0.2, 0.26, 0.5, 0.9), Color(1, 1, 1, 0.5), 2, 14, 0, 0))
	ih.add_child(_item_icon_panel)
	_item_glyph = _label("", 30, Color.WHITE, _font_bold)
	_item_glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_item_glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_item_icon_panel.add_child(_item_glyph)
	var ivb := VBoxContainer.new()
	ivb.add_theme_constant_override("separation", 1)
	ivb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ivb.alignment = BoxContainer.ALIGNMENT_CENTER
	ivb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ih.add_child(ivb)
	_item_name = _label("道具槽空", 19, Color.WHITE, _font_bold)
	ivb.add_child(_item_name)
	_item_state = _label("撞击道具箱可获得道具", 12, Color(1, 1, 1, 0.62), _font_ui)
	_item_state.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ivb.add_child(_item_state)

	# 大招能量槽（右下，全模式显示）
	_ult_panel = PanelContainer.new()
	_ult_panel.anchor_left = 1.0
	_ult_panel.anchor_right = 1.0
	_ult_panel.anchor_top = 1.0
	_ult_panel.anchor_bottom = 1.0
	_ult_panel.offset_left = -302.0
	_ult_panel.offset_right = -22.0
	_ult_panel.offset_top = -104.0
	_ult_panel.offset_bottom = -22.0
	_ult_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ult_panel.add_theme_stylebox_override("panel", _glass(Color(1.0, 0.85, 0.45, 0.35), 16, 14, 8))
	_hud_root.add_child(_ult_panel)
	var uv := VBoxContainer.new()
	uv.add_theme_constant_override("separation", 3)
	uv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ult_panel.add_child(uv)
	_ult_label = _label("大招 · --   [Q]", 16, Color.WHITE, _font_bold)
	uv.add_child(_ult_label)
	_ult_bar = UltBar.new()
	uv.add_child(_ult_bar)
	_ult_state = _label("能量 0 / 100", 12, Color(1, 1, 1, 0.66), _font_ui)
	uv.add_child(_ult_state)

	# 中央大字
	_center_msg = _label("", 170, Color.WHITE, _font_bold, 18, Color(0.03, 0.04, 0.14, 0.95))
	_center_msg.anchor_left = 0.5
	_center_msg.anchor_right = 0.5
	_center_msg.anchor_top = 0.42
	_center_msg.anchor_bottom = 0.42
	_center_msg.offset_left = -400.0
	_center_msg.offset_right = 400.0
	_center_msg.offset_top = -140.0
	_center_msg.offset_bottom = 80.0
	_center_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center_msg.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_center_msg.visible = false
	_hud_root.add_child(_center_msg)

	# 撞击红闪
	_flash = ColorRect.new()
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.color = Color(1.0, 0.22, 0.2, 0.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_flash)

	# 幻觉干扰紫屏（闪烁由 _process 驱动）
	_glitch_rect = ColorRect.new()
	_glitch_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_glitch_rect.color = Color(0.78, 0.25, 1.0, 0.0)
	_glitch_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_glitch_rect)

	# 角色语音字幕条：底部居中（在操作提示上方、道具栏与大招条之间的空档）
	_subtitle_panel = PanelContainer.new()
	_subtitle_panel.name = "Subtitle"
	_subtitle_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_subtitle_panel.visible = false
	_subtitle_panel.anchor_left = 0.5
	_subtitle_panel.anchor_right = 0.5
	_subtitle_panel.anchor_top = 1.0
	_subtitle_panel.anchor_bottom = 1.0
	_subtitle_panel.offset_left = -340.0
	_subtitle_panel.offset_right = 340.0
	_subtitle_panel.offset_top = -122.0
	_subtitle_panel.offset_bottom = -58.0
	_subtitle_panel.add_theme_stylebox_override("panel", _glass(Color(0.30, 0.42, 0.90, 0.86), 16, 18, 6))
	_hud_root.add_child(_subtitle_panel)
	var subh := HBoxContainer.new()
	subh.alignment = BoxContainer.ALIGNMENT_CENTER
	subh.add_theme_constant_override("separation", 12)
	subh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_subtitle_panel.add_child(subh)
	_subtitle_chip = ColorRect.new()
	_subtitle_chip.custom_minimum_size = Vector2(6, 30)
	_subtitle_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_subtitle_chip.color = Color("#4d6bfe")
	_subtitle_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	subh.add_child(_subtitle_chip)
	_subtitle_who = _label("DeepSeek", 18, Color("#9fc0ff"), _font_bold, 4, Color(0.03, 0.04, 0.12, 0.9))
	_subtitle_who.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	subh.add_child(_subtitle_who)
	_subtitle_text = _label("", 21, Color.WHITE, _font_ui, 5, Color(0.03, 0.04, 0.12, 0.9))
	_subtitle_text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	subh.add_child(_subtitle_text)

func update_hud(roster: Dictionary, is_player: bool, rank: int, total: int, dist: float, race_len: float, race_time: float, token_score: int, speed: float, fracs: Array[float], colors: Array[Color], player_idx: int) -> void:
	var col: Color = roster["color"] as Color
	_chip.color = col
	_name_label.text = String(roster["name"])
	_name_label.label_settings.font_color = col.lightened(0.25)
	_rank_label.text = "第 %d 名" % rank
	_dist_label.text = "%d / %d m" % [int(dist), int(race_len)]
	_time_label.text = _fmt_time(race_time)
	_token_label.text = "%d" % token_score
	_speed_label.text = "%d km/h" % int(speed * 3.6)
	_strip.set_state(fracs, colors, player_idx)
	_hud_hint.visible = true

func _fmt_time(t: float) -> String:
	var total: float = maxf(t, 0.0)
	var mins: int = int(total / 60.0)
	var secs: float = total - float(mins) * 60.0
	return "%02d:%04.1f" % [mins, secs]

func show_center(text: String, font_size: int, color: Color, duration: float, pop: bool = true) -> void:
	_center_msg.label_settings.font_size = font_size
	_center_msg.label_settings.font_color = color
	_center_msg.text = text
	_center_msg.visible = true
	_msg_time_left = duration
	if pop:
		_center_msg.pivot_offset = Vector2(400.0, 110.0)
		_center_msg.scale = Vector2(1.4, 1.4)
		var tw := create_tween()
		tw.tween_property(_center_msg, "scale", Vector2.ONE, 0.24).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)

## 分段横幅：「第 N 段 · 段名」+ 英文副标题，淡入停留后淡出。
func show_banner(index: int, title_text: String, sub_text: String, accent: Color) -> void:
	if _banner_panel == null:
		return
	_banner_title.text = "%s" % title_text
	_banner_title.label_settings.font_color = accent.lightened(0.35)
	_banner_sub.text = sub_text
	_banner_chip.color = accent
	var pstyle := _glass(Color(accent.r * 0.28 + 0.03, accent.g * 0.28 + 0.03, accent.b * 0.28 + 0.07, 0.90), 16, 20, 8)
	pstyle.border_color = Color(accent.r, accent.g, accent.b, 0.8)
	_banner_panel.add_theme_stylebox_override("panel", pstyle)
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner_panel.visible = true
	_banner_panel.modulate.a = 0.0
	var tw := create_tween()
	_banner_tween = tw
	tw.tween_property(_banner_panel, "modulate:a", 1.0, 0.22)
	tw.tween_interval(2.2)
	tw.tween_property(_banner_panel, "modulate:a", 0.0, 0.45)
	tw.tween_callback(func() -> void: _banner_panel.visible = false)

## 超车提示条（右侧淡入淡出）。
func toast(text: String, color: Color) -> void:
	if _toast_panel == null:
		return
	_toast_label.text = text
	_toast_label.label_settings.font_color = color
	var pstyle := _glass(Color(color.r * 0.25 + 0.03, color.g * 0.25 + 0.03, color.b * 0.25 + 0.07, 0.90), 14, 16, 6)
	pstyle.border_color = Color(color.r, color.g, color.b, 0.75)
	_toast_panel.add_theme_stylebox_override("panel", pstyle)
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_panel.visible = true
	_toast_panel.modulate.a = 0.0
	var tw := create_tween()
	_toast_tween = tw
	tw.tween_property(_toast_panel, "modulate:a", 1.0, 0.14)
	tw.tween_interval(0.95)
	tw.tween_property(_toast_panel, "modulate:a", 0.0, 0.30)
	tw.tween_callback(func() -> void: _toast_panel.visible = false)

func flash_hit() -> void:
	_flash_color = Color(1.0, 0.22, 0.2)
	_flash_alpha = 0.42
	show_center("撞到了！", 50, Color("#ff6b6b"), 0.55, false)

## 与对手/其他角色肩膀相撞：短暂金色闪屏 + 提示。
func flash_bump() -> void:
	_flash_color = Color(1.0, 0.85, 0.25)
	_flash_alpha = maxf(_flash_alpha, 0.20)
	show_center("碰撞！", 46, Color("#ffe27a"), 0.42, false)

func clear_center() -> void:
	_center_msg.visible = false
	_msg_time_left = 0.0

# ---------------------------------------------------------------- 结算

func _build_result() -> void:
	_result_root = Control.new()
	_result_root.name = "Result"
	_result_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_result_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_result_root)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.09, 0.68)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_result_root.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_result_root.add_child(cc)
	_res_panel = PanelContainer.new()
	_res_panel.custom_minimum_size = Vector2(660, 0)
	_res_panel.add_theme_stylebox_override("panel", _glass(Color(0.6, 0.75, 1.0, 0.42), 22, 30, 18))
	cc.add_child(_res_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	_res_panel.add_child(v)
	var top := _label("冲  线  ！", 32, Color("#ffd24a"), _font_bold, 10, Color(0.03, 0.04, 0.12, 0.95))
	top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(top)
	var badge_row := HBoxContainer.new()
	badge_row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(badge_row)
	_res_badge = MedalBadge.new()
	badge_row.add_child(_res_badge)
	_res_rank = _label("第 1 名", 50, Color("#ffd24a"), _font_bold, 12, Color(0.03, 0.04, 0.12, 0.95))
	_res_rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_res_rank)
	_res_comment = _label("", 20, Color("#e3e9ff"), _font_ui)
	_res_comment.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_res_comment)
	_res_record = _label("", 18, Color("#ffd24a"), _font_bold)
	_res_record.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_res_record)
	_res_stats = _label("", 17, Color(0.78, 0.84, 1.0, 0.92), _font_num)
	_res_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_res_stats)
	_res_extra = _label("", 14, Color("#ffe08a"), _font_ui, 4, Color(0.02, 0.03, 0.08, 0.85))
	_res_extra.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_res_extra.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_res_extra.visible = false
	v.add_child(_res_extra)
	_res_cup = _label("", 14, Color("#9fe6ff"), _font_ui)
	_res_cup.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_res_cup.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_res_cup.visible = false
	v.add_child(_res_cup)
	var gap1 := Control.new()
	gap1.custom_minimum_size = Vector2(0, 6)
	v.add_child(gap1)
	_rows_box = VBoxContainer.new()
	_rows_box.add_theme_constant_override("separation", 3)
	v.add_child(_rows_box)
	var gap2 := Control.new()
	gap2.custom_minimum_size = Vector2(0, 10)
	v.add_child(gap2)
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 16)
	v.add_child(btns)
	_res_again_btn = Button.new()
	_res_again_btn.text = "再来一局  (Enter)"
	_res_again_btn.custom_minimum_size = Vector2(212, 54)
	_res_again_btn.pressed.connect(func() -> void: restart_requested.emit())
	_style_button(_res_again_btn, Color("#3657f0"), Color("#5a7dff"), Color("#2743c9"), Color(0.78, 0.88, 1.0, 0.9), 2, 18, _font_bold, 21, Color.WHITE)
	btns.add_child(_res_again_btn)
	_add_shimmer(_res_again_btn, 212.0, 54.0, Color(1, 1, 1, 1.0), 0.2)
	_res_back_btn = Button.new()
	_res_back_btn.text = "换个角色  (Esc)"
	_res_back_btn.custom_minimum_size = Vector2(176, 54)
	_res_back_btn.pressed.connect(func() -> void: back_to_select_requested.emit())
	_style_button(_res_back_btn, Color(0.12, 0.15, 0.3, 0.95), Color(0.18, 0.23, 0.42, 0.98), Color(0.1, 0.12, 0.24, 0.98), Color(0.6, 0.72, 1.0, 0.5), 2, 18, _font_bold, 21, Color(0.9, 0.94, 1.0))
	btns.add_child(_res_back_btn)
	_res_share_btn = Button.new()
	_res_share_btn.text = "分享卡 (S)"
	_res_share_btn.custom_minimum_size = Vector2(150, 54)
	_res_share_btn.pressed.connect(func() -> void: pause_action.emit("share"))
	_style_button(_res_share_btn, Color(0.16, 0.42, 0.34, 0.95), Color(0.22, 0.55, 0.44, 0.98), Color(0.12, 0.34, 0.28, 0.98), Color(0.55, 0.95, 0.78, 0.55), 2, 18, _font_bold, 21, Color(0.92, 1.0, 0.96))
	btns.add_child(_res_share_btn)

func show_results(standings: Array[Dictionary], player_place: int, time: float, token_score: int, stumbles: int, record_text: String = "", is_new_best: bool = false, extra: Dictionary = {}) -> void:
	var col: Color = Color("#ffd24a")
	if player_place == 1:
		col = Color("#ffd24a")
	elif player_place == 2:
		col = Color("#d3dcf2")
	elif player_place == 3:
		col = Color("#f0a56a")
	else:
		col = Color("#9fb4ff")
	_res_badge.set_place(player_place, col)
	_res_badge.visible = not bool(extra.get("no_badge", false))
	_res_rank.text = "第 %d 名" % player_place
	_res_rank.label_settings.font_color = col
	match player_place:
		1:
			_res_comment.text = "冠军！算力全开，一骑绝尘——这座奖杯属于你。"
		2:
			_res_comment.text = "亚军！只差一个 Token 的身位，下次把弯道抢回来。"
		3:
			_res_comment.text = "季军！成功登上领奖台，稳住就是胜利。"
		4:
			_res_comment.text = "第 4 名——离奖杯只差两步，下次多攒几个 Token。"
		5:
			_res_comment.text = "第 5 名——节奏有点被打乱，下一局盯紧安全车道。"
		_:
			_res_comment.text = "第 6 名——没关系，模型还在迭代，下一版一定更强。"
	if extra.has("rank_text"):
		_res_rank.text = String(extra["rank_text"])
		if bool(extra.get("no_badge", false)):
			_res_rank.label_settings.font_color = Color("#9fe6ff")
	if extra.has("comment"):
		_res_comment.text = String(extra["comment"])
	_res_record.visible = record_text != ""
	if record_text != "":
		_res_record.text = ("★ " if is_new_best else "") + record_text
		_res_record.label_settings.font_color = Color("#ffd24a") if is_new_best else Color(0.76, 0.83, 1.0, 0.88)
	_res_stats.text = "用时 %s    ·    TOKEN %d    ·    撞障碍 %d 次" % [_fmt_time(time), token_score, stumbles]
	if extra.has("style"):
		_res_stats.text += "\n技术分 %d  ·  最高连击 ×%d  ·  完美动作 %d 次" % [int(extra.get("style", 0)), int(extra.get("combo", 0)), int(extra.get("perfect", 0))]
	if extra.has("extra_text"):
		_res_extra.text = String(extra["extra_text"])
		_res_extra.visible = _res_extra.text != ""
	else:
		_res_extra.visible = false
	if extra.has("cup_text"):
		_res_cup.text = String(extra["cup_text"])
		_res_cup.visible = _res_cup.text != ""
	else:
		_res_cup.visible = false
	if _res_again_btn != null:
		_res_again_btn.text = String(extra.get("again_label", "再来一局  (Enter)"))
	if _res_share_btn != null:
		_res_share_btn.visible = bool(extra.get("share", true))
	for c: Node in _rows_box.get_children():
		c.queue_free()
	for s: Dictionary in standings:
		var is_p: bool = bool(s["is_player"])
		var cc: Color = s["color"] as Color
		var row := PanelContainer.new()
		var rbg := Color(0.28, 0.38, 0.85, 0.36) if is_p else Color(1, 1, 1, 0.045)
		var rsb := _sb(rbg, cc if is_p else Color(0, 0, 0, 0), 2 if is_p else 0, 12, 16, 5)
		row.add_theme_stylebox_override("panel", rsb)
		_rows_box.add_child(row)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		row.add_child(h)
		var pl := _label("%d" % int(s["place"]), 24, Color(1, 1, 1, 0.92), _font_num)
		pl.custom_minimum_size = Vector2(34, 0)
		h.add_child(pl)
		var dot := Panel.new()
		dot.custom_minimum_size = Vector2(14, 14)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.add_theme_stylebox_override("panel", _sb(cc, Color(0, 0, 0, 0), 0, 7, 0, 0))
		h.add_child(dot)
		var nm := _label(String(s["name"]), 21, Color.WHITE if is_p else Color(0.9, 0.93, 1.0, 0.92), _font_bold)
		nm.custom_minimum_size = Vector2(170, 0)
		h.add_child(nm)
		var tag := _label("你" if is_p else String(s["cn"]), 15, Color(1, 1, 1, 0.55), _font_ui)
		tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(tag)
		var tt := _label(String(s["time_text"]), 20, Color(1, 1, 1, 0.88), _font_num)
		tt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(tt)
	if _res_panel != null:
		_pulse_result_panel()

# ---------------------------------------------------------------- 场景切换（带淡入 / 弹入过渡）

func enter_select() -> void:
	_hide_overlays()
	_select_root.visible = true
	_hud_root.visible = false
	_result_root.visible = false
	_fade_in_root(_select_root, 0.28)

func enter_race() -> void:
	_hide_overlays()
	_select_root.visible = false
	_hud_root.visible = true
	_result_root.visible = false
	_fade_in_root(_hud_root, 0.32)

func enter_result() -> void:
	_select_root.visible = false
	_hud_root.visible = true
	_result_root.visible = true
	_fade_in_root(_result_root, 0.24)

func _hide_overlays() -> void:
	for r: Control in [_title_root, _pause_root, _settings_root, _codex_root]:
		if r != null:
			r.visible = false

func enter_title() -> void:
	_hide_overlays()
	_select_root.visible = false
	_hud_root.visible = false
	_result_root.visible = false
	_title_root.visible = true
	_fade_in_root(_title_root, 0.35)
	if _title_logo != null:
		_title_logo.pivot_offset = _title_logo.size * 0.5
		_title_logo.scale = Vector2(1.10, 1.10)
		var tw := create_tween()
		tw.tween_property(_title_logo, "scale", Vector2.ONE, 0.55).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)

func set_title_cursor(idx: int) -> void:
	_title_cursor = clampi(idx, 0, _title_btns.size() - 1)
	for i: int in _title_btns.size():
		var b: Button = _title_btns[i]
		var sel: bool = i == _title_cursor
		var bg := Color("#3657f0") if sel else Color(0.08, 0.11, 0.26, 0.86)
		_style_button(b, bg, Color("#5a7dff") if sel else Color(0.14, 0.19, 0.38, 0.95), Color("#2743c9") if sel else bg,
			Color(0.8, 0.9, 1.0, 0.95) if sel else Color(0.55, 0.68, 1.0, 0.4), 2 if sel else 1, 18,
			_font_bold, 24 if sel else 22, Color.WHITE if sel else Color(0.86, 0.9, 1.0, 0.9))
		if i < _title_shimmers.size():
			_title_shimmers[i].visible = sel

func set_title_note(text: String) -> void:
	if _title_note != null:
		_title_note.text = text

# ================================================================ 新增界面：标题页

func _build_title() -> void:
	_title_root = Control.new()
	_title_root.name = "Title"
	_title_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_title_root)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_BEGIN
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_root.add_child(v)
	var top_pad := Control.new()
	top_pad.custom_minimum_size = Vector2(0, 46)
	top_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(top_pad)
	_title_logo = _label("AI 跑酷大赛", 112, Color("#f8f9ff"), _font_bold, 20, Color(0.06, 0.07, 0.22, 0.95))
	_title_logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_title_logo)
	var sub := _label("AI PARKOUR CUP", 30, Color("#8fe9ff"), _font_num, 10, Color(0.03, 0.04, 0.12, 0.92))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	var tag := _label("六位 AI 选手  ·  一条霓虹赛道  ·  谁是最强打工人？", 19, Color(0.86, 0.9, 1.0, 0.86), _font_ui, 6, Color(0.02, 0.03, 0.08, 0.85))
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(tag)
	# 角色在展厅中段，标题菜单压在底部
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(sp)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(row)
	var names: Array[String] = ["开始比赛  ▶", "图鉴 · 成就", "设置"]
	_title_btns.clear()
	_title_shimmers.clear()
	for i: int in names.size():
		var b := Button.new()
		b.text = names[i]
		b.custom_minimum_size = Vector2(232, 58)
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.pressed.connect(_emit_title_option.bind(i))
		row.add_child(b)
		_title_btns.append(b)
		var sh: TextureRect = _add_shimmer(b, 232.0, 58.0, Color(1, 1, 1, 1.0), 0.2 + 0.15 * float(i))
		sh.visible = false
		_title_shimmers.append(sh)
	_title_note = _label("", 16, Color("#ffe08a"), _font_ui, 4, Color(0.02, 0.03, 0.08, 0.8))
	_title_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_title_note)
	var foot := _label("↑ ↓ / A D 选择    Enter 确认    Esc 退出", 15, Color(1, 1, 1, 0.6), _font_ui, 5, Color(0.02, 0.03, 0.08, 0.8))
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(foot)
	var bot_pad := Control.new()
	bot_pad.custom_minimum_size = Vector2(0, 22)
	bot_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(bot_pad)
	set_title_cursor(0)

func _emit_title_option(i: int) -> void:
	title_option.emit(i)

func _emit_mode_tab(i: int) -> void:
	mode_tab.emit(i)

func _emit_difficulty(i: int) -> void:
	difficulty_pick.emit(i)

# ================================================================ 新增界面：模式条 / 道具 / 大招

func _pill_style(btn: Button, active: bool, col: Color, fsize: int = 15) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_button(btn, col if active else Color(0.07, 0.09, 0.2, 0.84), col.lightened(0.15) if active else Color(0.13, 0.17, 0.34, 0.94),
		col if active else Color(0.07, 0.09, 0.2, 0.9),
		Color(col.r, col.g, col.b, 0.9) if active else Color(0.55, 0.68, 1.0, 0.28), 2 if active else 1, 13, _font_ui, fsize,
		Color(1, 1, 1) if active else Color(0.82, 0.88, 1.0, 0.82))

func set_modes(mode_idx: int, diff_idx: int, skin_text: String, note: String) -> void:
	for i: int in _mode_btns.size():
		var col := Color("#3d6bff") if i % 2 == 0 else Color("#5b4fe8")
		_pill_style(_mode_btns[i], i == mode_idx, col, 15)
	for i: int in _diff_btns.size():
		_pill_style(_diff_btns[i], i == diff_idx, Color("#e8983d") if i == 2 else Color("#2f9e8f"), 14)
	if _skin_btn != null:
		_skin_btn.text = skin_text
		_pill_style(_skin_btn, false, Color("#8a5bd6"), 14)
		_skin_btn.add_theme_color_override("font_color", Color("#ffe08a"))
	if _select_note != null:
		_select_note.text = note

func update_skin_btn(text: String) -> void:
	if _skin_btn != null:
		_skin_btn.text = text

var _stat_cache_style: int = -1
var _stat_cache_combo: int = -1

func update_stats(style_score: int, combo: int) -> void:
	if _style_label == null:
		return
	if style_score == _stat_cache_style and combo == _stat_cache_combo:
		return
	_stat_cache_style = style_score
	_stat_cache_combo = combo
	_style_label.text = "技术分 %d  ·  连击 ×%d" % [style_score, combo]
	_style_label.label_settings.font_color = Color("#ffe08a") if combo >= 3 else Color(1, 1, 1, 0.72)

func set_item_hud_visible(on: bool) -> void:
	if _item_panel != null:
		_item_panel.visible = on

var _item_cache_key: String = "###"
var _item_cache_text: String = "###"

func update_item(key: String, active_text: String = "") -> void:
	if _item_panel == null:
		return
	var text: String = active_text if active_text != "" else ("撞击彩色道具箱可获得道具　[E 使用]" if key == "" else "[E] %s" % String((Items.ITEM_INFO[key] as Dictionary)["desc"]))
	if key == _item_cache_key and text == _item_cache_text:
		return
	_item_cache_key = key
	_item_cache_text = text
	if key == "" or not Items.ITEM_INFO.has(key):
		_item_glyph.text = "—"
		_item_glyph.label_settings.font_color = Color(1, 1, 1, 0.5)
		_item_icon_panel.add_theme_stylebox_override("panel", _sb(Color(0.16, 0.2, 0.4, 0.9), Color(1, 1, 1, 0.3), 1, 14, 0, 0))
		_item_name.text = "道具槽空"
		_item_name.label_settings.font_color = Color(1, 1, 1, 0.72)
		_item_state.text = text
		return
	var info: Dictionary = Items.ITEM_INFO[key] as Dictionary
	var col: Color = info["color"] as Color
	_item_glyph.text = String(info["glyph"])
	_item_glyph.label_settings.font_color = Color.WHITE
	_item_icon_panel.add_theme_stylebox_override("panel", _sb(Color(col.r * 0.55 + 0.08, col.g * 0.55 + 0.08, col.b * 0.55 + 0.08, 0.96), col.lightened(0.3), 2, 14, 0, 0))
	_item_name.text = String(info["name"])
	_item_name.label_settings.font_color = col.lightened(0.35)
	_item_state.text = text

var _ult_cache_label: String = "###"
var _ult_cache_state: String = "###"
var _ult_cache_frac: float = -1.0
var _ult_cache_ready: bool = false
var _ult_cache_col: Color = Color.BLACK

func update_ult(frac: float, ready: bool, name: String, key: String, color: Color, active_text: String = "") -> void:
	if _ult_bar == null:
		return
	var f: float = clampf(frac, 0.0, 1.0)
	if absf(f - _ult_cache_frac) > 0.002 or ready != _ult_cache_ready or color != _ult_cache_col:
		_ult_cache_frac = f
		_ult_cache_ready = ready
		_ult_cache_col = color
		(_ult_bar as UltBar).set_state(f, color, ready)
	var ltxt: String = "大招 · %s   [%s]" % [name, key]
	if ltxt != _ult_cache_label:
		_ult_cache_label = ltxt
		_ult_label.text = ltxt
		_ult_label.label_settings.font_color = color.lightened(0.35) if ready else Color(1, 1, 1, 0.9)
	var stxt: String = active_text if active_text != "" else ("能量 %d / 100  ·  %s" % [int(round(f * 100.0)), "READY! 按 Q 释放" if ready else "吃 Token 充能"])
	if stxt != _ult_cache_state:
		_ult_cache_state = stxt
		_ult_state.text = stxt
		_ult_state.label_settings.font_color = Color("#ffe08a") if ready else Color(1, 1, 1, 0.66)

func flash_glitch(dur: float = 1.6) -> void:
	_glitch_left = maxf(_glitch_left, dur)
	_glitch_t = 0.0

func set_hud_hint(text: String) -> void:
	if _hud_hint != null:
		_hud_hint.text = text

# ---- 角色语音字幕条（人格语音导演输出；设置 → 语音字幕 可关）

func show_subtitle(who: String, text: String, color: Color, dur: float) -> void:
	if _subtitle_panel == null or not _subtitles_on:
		return
	_subtitle_who.text = who
	_subtitle_who.label_settings.font_color = color.lightened(0.38)
	_subtitle_text.text = text
	_subtitle_chip.color = color
	_subtitle_panel.add_theme_stylebox_override("panel", _glass(Color(color.r, color.g, color.b, 0.82), 16, 18, 6))
	_subtitle_panel.visible = true
	_subtitle_panel.modulate.a = 0.0
	if _subtitle_tween != null and _subtitle_tween.is_valid():
		_subtitle_tween.kill()
	var tw := create_tween()
	tw.tween_property(_subtitle_panel, "modulate:a", 1.0, 0.09)
	tw.tween_interval(maxf(dur, 0.4))
	tw.tween_property(_subtitle_panel, "modulate:a", 0.0, 0.22)
	tw.tween_callback(func() -> void: _subtitle_panel.visible = false)
	_subtitle_tween = tw

func hide_subtitle() -> void:
	if _subtitle_tween != null and _subtitle_tween.is_valid():
		_subtitle_tween.kill()
	if _subtitle_panel != null:
		_subtitle_panel.visible = false

func subtitle_visible() -> bool:
	return _subtitle_panel != null and _subtitle_panel.visible

func subtitle_text() -> String:
	return _subtitle_text.text if _subtitle_text != null else ""

func set_subtitles_enabled(on: bool) -> void:
	_subtitles_on = on
	if not on:
		hide_subtitle()

# ================================================================ 新增界面：暂停

func _build_pause() -> void:
	_pause_root = Control.new()
	_pause_root.name = "Pause"
	_pause_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_root.visible = false
	_root.add_child(_pause_root)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.09, 0.66)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_root.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_root.add_child(cc)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(420, 0)
	panel.add_theme_stylebox_override("panel", _glass(Color(0.6, 0.78, 1.0, 0.42), 22, 34, 24))
	cc.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var t := _label("暂  停", 44, Color.WHITE, _font_bold, 10, Color(0.03, 0.04, 0.12, 0.95))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var sub := _label("比赛已冻结 —— 回来时从同一帧继续", 14, Color(1, 1, 1, 0.62), _font_ui)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	var acts: Array[String] = ["resume", "restart", "settings", "select"]
	var labels: Array[String] = ["继续比赛  (Esc)", "重新开始  (R)", "设置", "返回选角"]
	_pause_btns.clear()
	for i: int in acts.size():
		var b := Button.new()
		b.text = labels[i]
		b.custom_minimum_size = Vector2(352, 52)
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.pressed.connect(func() -> void: pause_action.emit(acts[i]))
		v.add_child(b)
		_pause_btns.append(b)
	set_pause_cursor(0)

func set_pause_cursor(idx: int) -> void:
	_pause_cursor = clampi(idx, 0, _pause_btns.size() - 1)
	for i: int in _pause_btns.size():
		var b: Button = _pause_btns[i]
		var sel: bool = i == _pause_cursor
		_style_button(b, Color("#3657f0") if sel else Color(0.09, 0.12, 0.27, 0.92), Color("#5a7dff") if sel else Color(0.16, 0.21, 0.4, 0.95),
			Color("#2743c9") if sel else Color(0.09, 0.12, 0.27, 0.92), Color(0.8, 0.9, 1.0, 0.9) if sel else Color(0.55, 0.68, 1.0, 0.35),
			2 if sel else 1, 16, _font_bold, 23, Color.WHITE if sel else Color(0.85, 0.9, 1.0, 0.86))

func show_pause(cursor: int = 0) -> void:
	_hide_panel_overlays_only()
	_pause_root.visible = true
	set_pause_cursor(cursor)
	_fade_in_root(_pause_root, 0.16)

func hide_pause() -> void:
	_pause_root.visible = false

func _hide_panel_overlays_only() -> void:
	for r: Control in [_settings_root, _codex_root]:
		if r != null:
			r.visible = false

# ================================================================ 新增界面：设置

func _build_settings() -> void:
	_settings_root = Control.new()
	_settings_root.name = "Settings"
	_settings_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_settings_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_settings_root.visible = false
	_root.add_child(_settings_root)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.09, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_settings_root.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_settings_root.add_child(cc)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(700, 0)
	panel.add_theme_stylebox_override("panel", _glass(Color(0.6, 0.78, 1.0, 0.42), 22, 30, 20))
	cc.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	_settings_title = _label("设  置", 38, Color.WHITE, _font_bold, 8, Color(0.03, 0.04, 0.12, 0.95))
	_settings_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_settings_title)
	_settings_box = VBoxContainer.new()
	_settings_box.add_theme_constant_override("separation", 4)
	v.add_child(_settings_box)
	_settings_hint = _label("", 14, Color(1, 1, 1, 0.66), _font_ui)
	_settings_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_settings_hint)

## rows: [{key, label, value}], cursor: 当前行, hint: 底部提示
func show_settings(rows: Array[Dictionary], cursor: int, hint: String) -> void:
	_hide_panel_overlays_only()
	_settings_root.visible = true
	_settings_root.modulate.a = 1.0
	update_settings(rows, cursor, hint)

func update_settings(rows: Array[Dictionary], cursor: int, hint: String) -> void:
	if _settings_box == null:
		return
	for c: Node in _settings_box.get_children():
		c.queue_free()
	for i: int in rows.size():
		var r: Dictionary = rows[i]
		var sel: bool = i == cursor
		var rowp := PanelContainer.new()
		rowp.add_theme_stylebox_override("panel", _sb(
			Color(0.24, 0.36, 0.82, 0.42) if sel else Color(1, 1, 1, 0.035),
			Color(0.72, 0.86, 1.0, 0.85) if sel else Color(0, 0, 0, 0), 2 if sel else 0, 10, 14, 4))
		_settings_box.add_child(rowp)
		rowp.mouse_filter = Control.MOUSE_FILTER_STOP
		rowp.gui_input.connect(_on_setting_row_input.bind(i))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rowp.add_child(h)
		var ll := _label(String(r["label"]), 18, Color.WHITE if sel else Color(0.9, 0.93, 1.0, 0.86), _font_ui)
		ll.custom_minimum_size = Vector2(190, 0)
		h.add_child(ll)
		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(sp)
		var key: String = String(r["key"])
		var is_key: bool = bool(r.get("is_key", false))
		if not is_key:
			var lb := Button.new()
			lb.text = "◀"
			lb.custom_minimum_size = Vector2(40, 30)
			lb.focus_mode = Control.FOCUS_NONE
			lb.pressed.connect(_emit_setting_adjust.bind(key, -1))
			_style_button(lb, Color(0.1, 0.14, 0.3, 0.9), Color(0.18, 0.25, 0.48, 0.95), Color(0.08, 0.11, 0.24, 0.95), Color(0.55, 0.7, 1.0, 0.4), 1, 10, _font_ui, 15, Color.WHITE)
			h.add_child(lb)
		var vl := _label(String(r["value"]), 18, Color("#ffe08a") if sel else Color(0.82, 0.9, 1.0, 0.9), _font_num if not is_key else _font_ui)
		vl.custom_minimum_size = Vector2(210, 0)
		vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		h.add_child(vl)
		if not is_key:
			var rb := Button.new()
			rb.text = "▶"
			rb.custom_minimum_size = Vector2(40, 30)
			rb.focus_mode = Control.FOCUS_NONE
			rb.pressed.connect(_emit_setting_adjust.bind(key, 1))
			_style_button(rb, Color(0.1, 0.14, 0.3, 0.9), Color(0.18, 0.25, 0.48, 0.95), Color(0.08, 0.11, 0.24, 0.95), Color(0.55, 0.7, 1.0, 0.4), 1, 10, _font_ui, 15, Color.WHITE)
			h.add_child(rb)
		else:
			var kb := Button.new()
			kb.text = "重新绑定"
			kb.custom_minimum_size = Vector2(112, 30)
			kb.focus_mode = Control.FOCUS_NONE
			kb.pressed.connect(_emit_setting_adjust.bind(key, 0))
			_style_button(kb, Color(0.1, 0.14, 0.3, 0.9), Color(0.18, 0.25, 0.48, 0.95), Color(0.08, 0.11, 0.24, 0.95), Color(0.55, 0.7, 1.0, 0.4), 1, 10, _font_ui, 14, Color(0.9, 0.94, 1.0))
			h.add_child(kb)
	if _settings_hint != null:
		_settings_hint.text = hint

func _on_setting_row_input(event: InputEvent, row: int) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		setting_row.emit(row)

func _emit_setting_adjust(key: String, dir: int) -> void:
	setting_adjust.emit(key, dir)

func hide_settings() -> void:
	_settings_root.visible = false

# ================================================================ 新增界面：图鉴 / 成就 / 玩法

func _build_codex() -> void:
	_codex_root = Control.new()
	_codex_root.name = "Codex"
	_codex_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_codex_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_codex_root.visible = false
	_root.add_child(_codex_root)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.09, 0.78)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_codex_root.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_codex_root.add_child(cc)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(1120, 640)
	panel.add_theme_stylebox_override("panel", _glass(Color(0.6, 0.78, 1.0, 0.45), 22, 26, 18))
	cc.add_child(panel)
	_codex_box = VBoxContainer.new()
	_codex_box.add_theme_constant_override("separation", 8)
	panel.add_child(_codex_box)

func hide_codex() -> void:
	_codex_root.visible = false

## data: {tab: 0..2, sel: 当前角色下标, chars: [...], achievements: [...], howto: [...]}
func show_codex(data: Dictionary) -> void:
	_hide_panel_overlays_only()
	_codex_root.visible = true
	_codex_root.modulate.a = 1.0
	var tab: int = int(data.get("tab", 0))
	_codex_tab = tab
	for c: Node in _codex_box.get_children():
		c.queue_free()
	# 顶部页签
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	_codex_box.add_child(head)
	var tnames: Array[String] = ["AI 图鉴", "成就", "玩法说明"]
	for i: int in tnames.size():
		var tb := Button.new()
		tb.text = tnames[i]
		tb.custom_minimum_size = Vector2(150, 42)
		tb.pressed.connect(func() -> void: codex_click.emit("tab", i))
		_pill_style(tb, i == tab, Color("#3d6bff"), 18)
		head.add_child(tb)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(sp)
	var hh := _label("← → 切页    ↑ ↓ 选择    Esc 关闭", 14, Color(1, 1, 1, 0.58), _font_ui)
	head.add_child(hh)
	var closeb := Button.new()
	closeb.text = "关闭 (Esc)"
	closeb.custom_minimum_size = Vector2(120, 42)
	closeb.pressed.connect(func() -> void: codex_click.emit("close", 0))
	_pill_style(closeb, false, Color("#8a5bd6"), 15)
	head.add_child(closeb)

	if tab == 0:
		_show_codex_chars(data)
	elif tab == 1:
		_show_codex_achievements(data)
	else:
		_show_codex_howto(data)

func _show_codex_chars(data: Dictionary) -> void:
	var chars: Array = data.get("chars", []) as Array
	var sel: int = clampi(int(data.get("sel", 0)), 0, maxi(chars.size() - 1, 0))
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_codex_box.add_child(body)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 6)
	left.custom_minimum_size = Vector2(300, 0)
	body.add_child(left)
	for i: int in chars.size():
		var cd: Dictionary = chars[i] as Dictionary
		var col: Color = cd["color"] as Color
		var b := Button.new()
		b.custom_minimum_size = Vector2(296, 62)
		b.focus_mode = Control.FOCUS_NONE
		b.text = "%s  ·  %s" % [String(cd["name"]), String(cd["title"])]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(func() -> void: codex_click.emit("char", i))
		_style_button(b, Color(col.r * 0.3 + 0.05, col.g * 0.3 + 0.05, col.b * 0.3 + 0.07, 0.95) if i == sel else Color(0.07, 0.09, 0.2, 0.86),
			Color(col.r * 0.4 + 0.08, col.g * 0.4 + 0.08, col.b * 0.4 + 0.1, 0.96), Color(col.r * 0.25, col.g * 0.25, col.b * 0.25, 0.95),
			col.lightened(0.2) if i == sel else Color(0.5, 0.62, 1.0, 0.3), 2 if i == sel else 1, 14, _font_bold, 20, Color.WHITE if i == sel else Color(0.86, 0.9, 1.0, 0.86))
		left.add_child(b)
	if chars.is_empty():
		return
	var cd2: Dictionary = chars[sel] as Dictionary
	var col2: Color = cd2["color"] as Color
	var right := PanelContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_stylebox_override("panel", _sb(Color(0.05, 0.07, 0.17, 0.7), Color(col2.r, col2.g, col2.b, 0.5), 1, 16, 20, 14))
	body.add_child(right)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 6)
	right.add_child(rv)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	rv.add_child(top)
	var pid: String = String(cd2["id"])
	if _portraits.has(pid):
		var av := TextureRect.new()
		av.texture = _portraits[pid] as Texture2D
		av.custom_minimum_size = Vector2(112, 112)
		av.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		av.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		top.add_child(av)
	var nv := VBoxContainer.new()
	nv.add_theme_constant_override("separation", 1)
	nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(nv)
	var nl := _label(String(cd2["name"]), 36, col2.lightened(0.25), _font_bold, 6, Color(0.02, 0.03, 0.1, 0.9))
	nv.add_child(nl)
	var tg := _label("「%s」 · %s" % [String(cd2["cn"]), String(cd2["title"])], 18, Color(1, 1, 1, 0.8), _font_ui)
	nv.add_child(tg)
	var st := _label(String(cd2["stats"]), 15, Color(1, 0.88, 0.6, 0.95), _font_ui)
	nv.add_child(st)
	var dsl := _label(String(cd2["desc"]), 15, Color(0.85, 0.9, 1.0, 0.9), _font_ui)
	dsl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dsl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.add_child(dsl)
	var lore := _label(String(cd2.get("lore", "")), 15, Color(0.82, 0.9, 1.0, 0.86), _font_ui)
	lore.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lore.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.add_child(lore)
	var ultl := _label("专属大招：%s —— %s" % [String(cd2.get("ult_name", "")), String(cd2.get("ult_desc", ""))], 15, Color("#ffe08a"), _font_ui)
	ultl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv.add_child(ultl)
	var rivl := _label("宿敌：%s" % String(cd2.get("rival", "")), 15, Color("#ff9fd0"), _font_ui)
	rv.add_child(rivl)
	var prg := _label(String(cd2.get("progress", "")), 15, Color(0.78, 0.9, 1.0, 0.88), _font_ui)
	prg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv.add_child(prg)
	var skl := _label(String(cd2.get("skins", "")), 15, Color(0.88, 0.94, 1.0, 0.9), _font_ui)
	skl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv.add_child(skl)
	var ql := _label("登场台词：“%s”" % String(cd2.get("quote", "")), 16, col2.lightened(0.3), _font_bold)
	rv.add_child(ql)

func _show_codex_achievements(data: Dictionary) -> void:
	var achs: Array = data.get("achievements", []) as Array
	var intro := _label("已解锁 %d / %d —— 成就保存在本地存档，换角色、换模式都可以继续收集。" % [int(data.get("unlocked_count", 0)), achs.size()], 15, Color(0.82, 0.9, 1.0, 0.8), _font_ui)
	_codex_box.add_child(intro)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 8)
	_codex_box.add_child(grid)
	for a: Dictionary in achs:
		var un: bool = bool(a.get("unlocked", false))
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(528, 62)
		p.add_theme_stylebox_override("panel", _sb(Color(0.12, 0.3, 0.24, 0.55) if un else Color(0.07, 0.09, 0.2, 0.7), Color(0.55, 0.95, 0.78, 0.7) if un else Color(0.5, 0.6, 1.0, 0.22), 1 if un else 0, 12, 16, 8))
		grid.add_child(p)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		p.add_child(h)
		var badge := _label("★" if un else "☆", 28, Color("#ffe08a") if un else Color(1, 1, 1, 0.3), _font_ui)
		badge.custom_minimum_size = Vector2(32, 0)
		h.add_child(badge)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		h.add_child(v)
		var nm := _label(String(a["name"]), 19, Color("#fff2c0") if un else Color(0.86, 0.9, 1.0, 0.8), _font_bold)
		v.add_child(nm)
		var ds := _label(String(a["desc"]), 14, Color(1, 1, 1, 0.62), _font_ui)
		v.add_child(ds)

func _show_codex_howto(data: Dictionary) -> void:
	var lines: Array = data.get("howto", []) as Array
	var sp0 := Control.new()
	sp0.custom_minimum_size = Vector2(0, 6)
	_codex_box.add_child(sp0)
	for ln: Variant in lines:
		var l := _label(String(ln), 19, Color(0.9, 0.94, 1.0, 0.92), _font_ui)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.add_theme_constant_override("line_spacing", 8)
		_codex_box.add_child(l)

# ================================================================ 新增界面：结算分享提示

func flash_share(text: String) -> void:
	toast(text, Color("#6ee7a8"))

## GO 瞬间的暖金色闪屏（起跑推背感）。
func flash_go() -> void:
	_flash_color = Color(1.0, 0.86, 0.42)
	_flash_alpha = 0.26

## 选角页底部提示条（皮肤解锁 / 按键绑定等即时消息）。
func notice(text: String) -> void:
	if _select_note != null:
		_select_note.text = text

## 结算面板弹入：等容器完成布局后以中心为轴从 0.92 放大回 1.0（带回弹）。
func _pulse_result_panel() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not _result_root.visible or _res_panel == null:
		return
	_res_panel.pivot_offset = _res_panel.size * 0.5
	_res_panel.scale = Vector2(0.92, 0.92)
	var tw := create_tween()
	tw.tween_property(_res_panel, "scale", Vector2.ONE, 0.36).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
