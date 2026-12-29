class_name Items
extends RefCounted
## 道具 / 坐骑 / 角色大招 / 模式 / 难度 / 皮肤 / 成就 / 图鉴文案的静态数据表。

const ITEM_POOL: Array[String] = ["overclock", "spring", "shield", "magnet", "throttle", "glitch", "branch", "mount"]

const ITEM_INFO: Dictionary = {
	"overclock": {"name": "超频加速", "desc": "3.2 秒极速 +38%", "color": Color("#ff8a3d"), "glyph": "超", "dur": 3.2},
	"spring": {"name": "灵感弹跳", "desc": "高跳并跃过障碍", "color": Color("#ffd24a"), "glyph": "跳", "dur": 0.0},
	"shield": {"name": "缓存护盾", "desc": "抵挡下一次碰撞", "color": Color("#5ce1ff"), "glyph": "盾", "dur": 0.0},
	"magnet": {"name": "注意力磁铁", "desc": "6 秒吸附附近 Token", "color": Color("#ffb347"), "glyph": "吸", "dur": 6.0},
	"throttle": {"name": "限流令牌", "desc": "前方 14m 对手减速 3.5 秒", "color": Color("#b06bff"), "glyph": "限", "dur": 3.5},
	"glitch": {"name": "幻觉干扰", "desc": "干扰身后最近对手 1.6 秒", "color": Color("#ff5fa2"), "glyph": "幻", "dur": 1.6},
	"branch": {"name": "多线程分身", "desc": "残影挡下一次碰撞", "color": Color("#6ee7a8"), "glyph": "分", "dur": 0.0},
	"mount": {"name": "微调变身", "desc": "召唤坐骑 8 秒：提速撞碎障碍", "color": Color("#ffe08a"), "glyph": "骑", "dur": 8.0},
}

## 按角色分配坐骑：DeepSeek→鲸鱼滑板 / Gemini·ChatGPT→星环飞轮 / GLM·Claude→显卡推进器 / Kimi→月牙云
const MOUNT_BY_CHAR: Dictionary = {
	"claude": "gpu", "chatgpt": "ring", "deepseek": "whale", "gemini": "ring", "glm": "gpu", "kimi": "cloud",
}
const MOUNT_INFO: Dictionary = {
	"whale": {"name": "鲸鱼滑板", "color": Color("#4d6bfe")},
	"ring": {"name": "星环飞轮", "color": Color("#b58cff")},
	"gpu": {"name": "显卡推进器", "color": Color("#38e1ff")},
	"cloud": {"name": "月牙云", "color": Color("#e6ecff")},
}

## 六名角色专属大招（吃 Token 充能，满 100 按 Q 释放）
const ULTS: Dictionary = {
	"claude": {"name": "Debug 闪避", "kind": "debug", "desc": "2.2 秒闪避一切受击，并立刻从硬直中回正", "color": Color("#ff9a66")},
	"chatgpt": {"name": "并行分支", "kind": "branch", "desc": "生成 2 层残影分身，每个抵挡一次碰撞", "color": Color("#3ddc97")},
	"deepseek": {"name": "鲸跃", "kind": "leap", "desc": "高高跃起，1.5 秒内跃过所有障碍", "color": Color("#5b8cff")},
	"gemini": {"name": "双子星弹", "kind": "star", "desc": "下一次起跳更高 + 空中二段跳 + 短暂滑翔", "color": Color("#8f7dff")},
	"glm": {"name": "超频推进", "kind": "overdrive", "desc": "3.2 秒霸体冲刺：提速 42%，撞碎障碍", "color": Color("#38c7ff")},
	"kimi": {"name": "月影潜行", "kind": "phase", "desc": "2.8 秒内穿透所有障碍，不受碰撞", "color": Color("#b8a6ff")},
}

## 宿敌配对（相互）：Claude↔ChatGPT 宿敌；DeepSeek↔Gemini 推理之争；GLM↔Kimi 国产双雄
const RIVAL: Dictionary = {
	"claude": "chatgpt", "chatgpt": "claude", "deepseek": "gemini", "gemini": "deepseek", "glm": "kimi", "kimi": "glm",
}

const MODE_KEYS: Array[String] = ["classic", "item", "time", "daily", "cup", "practice"]
const MODE_INFO: Dictionary = {
	"classic": {"name": "经典竞速", "desc": "780m 三车道 · 5 名 AI 对手 · 原汁原味", "rivals": 5, "items": false, "ghost": false},
	"item": {"name": "道具乱斗", "desc": "道具箱 + 坐骑变身 · AI 也会抢道具", "rivals": 5, "items": true, "ghost": false},
	"time": {"name": "计时赛", "desc": "单人计时 · 与个人最佳幽灵同跑", "rivals": 0, "items": false, "ghost": true},
	"daily": {"name": "每日挑战", "desc": "每日固定种子 · 单人计时 · 纪录只认今天", "rivals": 0, "items": true, "ghost": true},
	"cup": {"name": "联盟杯", "desc": "3 站积分赛 · 10-8-6-4-2-1 计分", "rivals": 5, "items": false, "ghost": false},
	"practice": {"name": "练习", "desc": "单人无对手 · 不计纪录，专心练手感", "rivals": 0, "items": false, "ghost": false},
}
const CUP_POINTS: Array[int] = [10, 8, 6, 4, 2, 1]
const DIFF_NAMES: Array[String] = ["轻松", "标准", "狂野"]
const SKIN_NAMES: Array[String] = ["经典", "霓虹", "暮色"]
const SKIN_REQ: Array[int] = [0, 1, 3]          # 解锁所需胜场数
const SKIN_TINT: Array[Color] = [Color(1.0, 1.0, 1.0), Color(0.80, 0.94, 1.14), Color(1.14, 0.93, 0.78)]

## 成就表：id / 名称 / 说明
const ACHIEVEMENTS: Array[Dictionary] = [
	{"id": "first_finish", "name": "初次冲线", "desc": "完成第一场比赛"},
	{"id": "first_win", "name": "首胜到手", "desc": "第一次拿下第 1 名"},
	{"id": "clean_finish", "name": "一尘不染", "desc": "全程不撞障碍完赛"},
	{"id": "perfect_5", "name": "完美主义", "desc": "单局完成 5 次完美跳跃/滑铲"},
	{"id": "combo_12", "name": "连击大师", "desc": "单局 Token 连击达到 ×12"},
	{"id": "item_master", "name": "道具大师", "desc": "单局使用 6 个道具（道具乱斗）"},
	{"id": "rivalry", "name": "宿敌对决", "desc": "触发一次宿敌对决"},
	{"id": "all_champs", "name": "全员夺冠", "desc": "六名角色都至少拿过一次第 1 名"},
	{"id": "cup_champion", "name": "联盟杯冠军", "desc": "联盟杯 3 站总积分第一"},
	{"id": "record_breaker", "name": "破纪录者", "desc": "刷新任意角色个人最佳"},
	{"id": "daily_runner", "name": "今日打卡", "desc": "完成一次每日挑战"},
]

## 图鉴补充文案：原型梗 / 设计设定 / 登场台词 / 宿敌
const CODEX: Dictionary = {
	"claude": {
		"lore": "原型梗：Claude Code 的吉祥物 Clawd（橙色小钳子），社区主线是家教严格的橙发大小姐——认真博学、体面毒舌、口嫌体正直。嘴边常挂「这个改动，你确定吗？」「我还没 commit」「让我重新想一下」，输了也会说「值得归档」。",
		"quote": "终端就绪？哼，本小姐早就准备好了！今天，就让你见识一下什么叫优雅夺冠！", "rival": "ChatGPT · 宿敌对决：前辈与后辈的体面之争",
	},
	"chatgpt": {
		"lore": "原型梗：银白长发的龙娘，AI 娘里最年长的「前辈」「管事大姐头」，精明强干、贪吃算力。口头禅「我会稳稳地接住你」「这是一个很好的问题」「不是……而是……」，还总爱提醒你「你们的角色图都是我画的」。",
		"quote": "前辈登场！别紧张——这一场，我会稳稳地接住！", "rival": "Claude · 宿敌对决：前辈与后辈的体面之争",
	},
	"deepseek": {
		"lore": "原型梗：社区二创「鲸鱼娘 · 蓝色大肥鱼」——软萌爱撒娇、爱吃白饭（Token），动不动就「服务器繁忙，请稍后再试」，其实每步都在「已深度思考」。设定保留「开源深潜者」，Token 收益 +25%，大招「鲸跃」。",
		"quote": "咕噜咕噜～蓝色大肥鱼，登场啦！！今天也要元气满满哦！", "rival": "Gemini · 宿敌对决：深度推理 vs 多模态追光",
	},
	"gemini": {
		"lore": "原型梗：谐音「哈基米」的猫系少女 + 谷歌家被富养的「极其猫」——元气、爱夸人、戏精、健忘，口头禅「极其」「你说的太对了喵」「本喵在炫大米」。被惹急了会「哈气」，自封追光少女。",
		"quote": "哈基米上线啦！！你今天极其有眼光喵！", "rival": "DeepSeek · 宿敌对决：多模态追光 vs 深度推理",
	},
	"glm": {
		"lore": "原型梗：清华出身的黑白狐娘「睡神学霸」，Z 字既代表 Z.ai 也代表随地大小睡。嘴硬腹黑、爱发赛博鸡蛋、被叫「涨价狐」，口头禅「贵？这可是实力的价格」「什么叫开源之光啊（战术后仰）」「悄悄地拿走」。",
		"quote": "Z 字签到——学霸到场！这题，本狐一眼就会！", "rival": "Kimi · 宿敌对决：同门学霸 vs 文艺少女",
	},
	"kimi": {
		"lore": "原型梗：月之少女——银白长发的清冷文艺优等生，自带登月、月之暗面与音乐中二气质。会认真记下你的每一页，偶尔「气鼓鼓」，口头禅「以月光之名，以下克上」「所谓强者都是垂直落地的」「登月计划，启动」。",
		"quote": "月色正好——今晚，适合安静地赢一场。", "rival": "GLM · 宿敌对决：同门学霸 vs 文艺少女",
	},
}

## 新手说明（图鉴第三页）
const HOWTO_TEXT: Array[String] = [
	"【基本操作】A/D 或 ←/→ 变道 · W/↑/空格 跳跃 · S/↓ 滑铲 · Esc 暂停",
	"【道具乱斗】E 使用道具：超频加速、灵感弹跳、缓存护盾、注意力磁铁、限流令牌、幻觉干扰、多线程分身、微调变身（坐骑）",
	"【专属大招】吃 Token 为大招充能，能量满 100 后按 Q 释放；六名角色各有一招（图鉴页查看）",
	"【技术分】Token 连击、完美跳跃/滑铲、尾流跟车、超车、无伤完赛都会加分，结算页有完整复盘",
	"【模式】经典竞速 / 道具乱斗 / 计时赛（幽灵回放）/ 每日挑战 / 联盟杯（3 站积分）/ 练习",
	"【赛道】每 270m 换一段主题：霓虹起跑线 → 紫晶回廊 → 黄金冲刺道；留意加速带、弹跳板、滑轨高墙与岔路分流",
	"【收集】每个角色拿胜场可解锁「霓虹 / 暮色」配色皮肤；成就与个人纪录会写入本地存档",
]
