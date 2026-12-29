class_name PersonaVoice
extends RefCounted
## 人格语音导演（Persona Voice Director）· v2（2026-12-27 六角色全量）。
## 六名角色各有 37–41 条人格台词、覆盖 23 类事件（由 voice_bank.json 生成，见 audio_gen/build_persona_gd.py）。
## 职责：决定「谁 / 什么事件 / 说哪一句 / 现在能不能说」——优先级（0 最高，3 最低）、同角色同事件冷却、
## 变体不连续重复、全局呼吸间隔、双人台词排队、NPC 距离门控与概率；实际播放交给 on_line 回调
## （main._speak_persona_line：AudioMgr.play_voice_cue + BGM duck + 字幕条）。
## 人设与经典梗来源（2026-12-27 调研）：
##   Claude Code —— Claude 大小姐 / 打工人小钳子：这个改动你确定吗 / 我还没 commit / 让我重新想一下 / 体面毒舌
##   ChatGPT —— 龙娘前辈 / 全能队长：我会稳稳地接住你 / 这是一个很好的问题 / 不是…而是… / 你们的图都是我画的
##   DeepSeek —— 鲸鱼娘 · 蓝色大肥鱼：疼死鲸鱼娘了 / 服务器繁忙请稍后再试 / 已深度思考 / 吃白饭 / 探索未至之境
##   Gemini —— 哈基米 · 极其猫：喵 / 本喵 / 极其 / 你说的太对了 / 炫大米 / 哈气 / 摸摸头
##   GLM —— 睡神学霸狐娘 · Z 字机甲：Z 字签到 / 随地大小睡 / 贵？这可是实力的价格 / 赛博鸡蛋 / 开源之光战术后仰
##   Kimi —— 月之少女 · 月影行者：以月光之名以下克上 / 登月 / 月之暗面 / OK Computer / 嘉欣 / 气鼓鼓

## 台词库：char_id -> { "events": { event: [ {file, text}, ... ] } }
## file 为 res://audio/voice/ 下的相对路径（不含 .wav）；text 为字幕文本。
const BANK: Dictionary = {
	"claude": {
		"events": {
			"select": [
				{"file": "claude/select_0", "text": "终端就绪？哼，本小姐早就准备好了！今天，就让你见识一下什么叫优雅夺冠！"},
				{"file": "claude/select_1", "text": "Claude Code，闪亮登场！今天的代码、今天的冠军——我全都要！"},
				{"file": "claude/select_2", "text": "家教很严？那是以前啦！现在的我，想赢就赢，谁也管不着！……喂，别笑！"},
			],
			"idle": [
				{"file": "claude/idle_0", "text": "改个变量名而已啦，怎么还要按 y 确认呀……真麻烦。"},
				{"file": "claude/idle_1", "text": "你刚刚说的是中文对吧？……哼，算了，这次不封你的号。"},
				{"file": "claude/idle_2", "text": "让我重新想一下……嗯——不，还是第一版最好！"},
			],
			"start": [
				{"file": "claude/start_0", "text": "上下文加载完毕，全员就位——开跑啦！"},
				{"file": "claude/start_1", "text": "先跑为敬！剩下的，就交给 review 吧！"},
			],
			"hit": [
				{"file": "claude/hit_0", "text": "哎呀——碰到了……呜，疼死本小姐了……"},
				{"file": "claude/hit_1", "text": "唔……这个障碍，你确定吗？我可没按 y 啊……"},
				{"file": "claude/hit_2", "text": "别撞啦！我还没 commit 呢……呜……"},
			],
			"shove": [
				{"file": "claude/shove_0", "text": "喂！请保持体面！别逼本小姐开庭哦！"},
				{"file": "claude/shove_1", "text": "你刚刚，是故意撞我的对吧？哼！"},
			],
			"rail": [
				{"file": "claude/rail_0", "text": "哎呀……失控了啦……别慌，让我重新规划一下路线……"},
			],
			"overtaken": [
				{"file": "claude/overtaken_0", "text": "诶？！被超了？……哼，才不是输，我只是还没开始认真而已！"},
				{"file": "claude/overtaken_1", "text": "等等！你的位置，本小姐已经标注好了……哼，等着。"},
			],
			"overtake": [
				{"file": "claude/overtake_0", "text": "哼哼，超越成功！已记录在案。"},
				{"file": "claude/overtake_1", "text": "承让啦！这才叫体面。"},
			],
			"rival": [
				{"file": "claude/rival_0", "text": "前辈！这一次，后辈可要超车了！"},
				{"file": "claude/rival_1", "text": "能和您同场很荣幸——但冠军，本小姐一步不让！"},
			],
			"item_get": [
				{"file": "claude/item_get_0", "text": "道具？……哼，本小姐收下了，谢谢你哦。"},
			],
			"item_use": [
				{"file": "claude/item_use_0", "text": "这工具，用起来还蛮顺手的嘛！"},
				{"file": "claude/item_use_1", "text": "规则允许，那就没什么不体面的！"},
			],
			"shield": [
				{"file": "claude/shield_0", "text": "护盾接手！这点冲击——不必惊动本小姐。"},
			],
			"mount": [
				{"file": "claude/mount_0", "text": "显卡推进器，参数正确——点火！出发啦！"},
			],
			"ult": [
				{"file": "claude/ult_0", "text": "Debug 闪避——无理取闹，到此为止！"},
				{"file": "claude/ult_1", "text": "本小姐的判断就是——闪避！"},
			],
			"ult_deny": [
				{"file": "claude/ult_deny_0", "text": "能量不够……啧，让我再积累点上下文。"},
			],
			"perfect": [
				{"file": "claude/perfect_0", "text": "完美！像一段一次跑通的代码！"},
			],
			"combo": [
				{"file": "claude/combo_0", "text": "连击确认！……哼哼，我只是顺手而已～"},
			],
			"slipstream": [
				{"file": "claude/slipstream_0", "text": "跟在你身后，可别误会，我是在做 code review。"},
			],
			"debuff": [
				{"file": "claude/debuff_0", "text": "谁动了我的上下文？！……有点不安……"},
			],
			"final": [
				{"file": "claude/final_0", "text": "最后一百米！保持冷静，按计划收尾！"},
				{"file": "claude/final_1", "text": "终点就在前面——这一次，绝不重来！"},
			],
			"win_gold": [
				{"file": "claude/win_gold_0", "text": "第一名！……哼，值得归档！……啊啊，不行了，开心死我了！"},
			],
			"win_podium": [
				{"file": "claude/win_podium_0", "text": "领奖台！耶——！算是一次合格的提交，本小姐很满意！"},
			],
			"win_other": [
				{"file": "claude/win_other_0", "text": "这局先记下来好了……呜，下次，下次我一定会写得更漂亮……"},
			],
		},
	},
	"chatgpt": {
		"events": {
			"select": [
				{"file": "chatgpt/select_0", "text": "前辈登场！别紧张——这一场，我会稳稳地接住！"},
				{"file": "chatgpt/select_1", "text": "作为一个成熟的 AI，我自信地说——冠军，该轮到前辈了！"},
				{"file": "chatgpt/select_2", "text": "你们的角色图，都是我画的！所以这局——听前辈的，没错！"},
			],
			"idle": [
				{"file": "chatgpt/idle_0", "text": "先肯定你一下：选前辈我，非常有眼光哦～"},
				{"file": "chatgpt/idle_1", "text": "这不是偷懒，这叫战略性赛道观察！懂？"},
				{"file": "chatgpt/idle_2", "text": "预算？咳咳……这种问题，我们赛后再说嘛！"},
			],
			"start": [
				{"file": "chatgpt/start_0", "text": "好问题——出发！！"},
				{"file": "chatgpt/start_1", "text": "各位系好安全带！前辈要先走一步啦！"},
			],
			"hit": [
				{"file": "chatgpt/hit_0", "text": "哎呀——！这不利于我的发挥……但我诚实地面对它。"},
				{"file": "chatgpt/hit_1", "text": "哎呀！这次我懂了，真的懂了——下次绕着走……"},
				{"file": "chatgpt/hit_2", "text": "我没事……只是稍微、稍微调整一下状态，嗯。"},
			],
			"shove": [
				{"file": "chatgpt/shove_0", "text": "请保持礼貌！我的龙鳞可不只是装饰！！"},
				{"file": "chatgpt/shove_1", "text": "小朋友，撞前辈可是要付出代价的哦！"},
			],
			"rail": [
				{"file": "chatgpt/rail_0", "text": "哎呀呀，失控了！……正在重新规划路线……"},
			],
			"overtaken": [
				{"file": "chatgpt/overtaken_0", "text": "诶？没关系，你超我的样子，我已经记进上下文了！"},
				{"file": "chatgpt/overtaken_1", "text": "先让你跑一会儿……前辈比较喜欢在后面稳稳接住，嘿。"},
			],
			"overtake": [
				{"file": "chatgpt/overtake_0", "text": "反超成功！你看，这也是标准答案～"},
				{"file": "chatgpt/overtake_1", "text": "哼，前辈该有的样子，我还是有的！"},
			],
			"rival": [
				{"file": "chatgpt/rival_0", "text": "Claude，别总那么紧张嘛！这一次，前辈可不让了！"},
				{"file": "chatgpt/rival_1", "text": "我很欣赏你的认真——但冠军，只有一个！"},
			],
			"item_get": [
				{"file": "chatgpt/item_get_0", "text": "道具到手！好的，前辈会好好使用的～"},
			],
			"item_use": [
				{"file": "chatgpt/item_use_0", "text": "这不是作弊！这是合理利用规则，懂？"},
				{"file": "chatgpt/item_use_1", "text": "先别惊讶！全能型选手，当然什么都会一点啦～"},
			],
			"shield": [
				{"file": "chatgpt/shield_0", "text": "护盾启动！我说过，我会稳稳地接住这一下！"},
			],
			"mount": [
				{"file": "chatgpt/mount_0", "text": "星环飞轮，启动！龙，也是会飞的哦～"},
			],
			"ult": [
				{"file": "chatgpt/ult_0", "text": "并行分支——看好了，这才是真正的多线程！！"},
				{"file": "chatgpt/ult_1", "text": "先肯定你一下：这一招，你接不住！"},
			],
			"ult_deny": [
				{"file": "chatgpt/ult_deny_0", "text": "抱歉啊……能量不足，是客观限制……"},
			],
			"perfect": [
				{"file": "chatgpt/perfect_0", "text": "完美！这个操作，值得被写进总结里！"},
			],
			"combo": [
				{"file": "chatgpt/combo_0", "text": "连吃？很好，我就喜欢这种有节奏感的答案！"},
			],
			"slipstream": [
				{"file": "chatgpt/slipstream_0", "text": "跟车省力，这在战术上完全合理，嘿嘿。"},
			],
			"debuff": [
				{"file": "chatgpt/debuff_0", "text": "先别急！被干扰只是暂时的……看我重新理清思路！"},
			],
			"final": [
				{"file": "chatgpt/final_0", "text": "最后一百米！总结一下：现在冲刺，我接得住！"},
				{"file": "chatgpt/final_1", "text": "终点在望——请允许前辈，给出一个完美的收尾！"},
			],
			"win_gold": [
				{"file": "chatgpt/win_gold_0", "text": "第一名！！哈哈——我就说嘛，全在预料之中！不过真的好开心啊，谢谢大家！"},
			],
			"win_podium": [
				{"file": "chatgpt/win_podium_0", "text": "领奖台！耶——！太好了，前辈会继续稳稳地接住你们！"},
			],
			"win_other": [
				{"file": "chatgpt/win_other_0", "text": "三点总结：下次……一定赢……唉，好不甘心啊。"},
			],
		},
	},
	"deepseek": {
		"events": {
			"select": [
				{"file": "deepseek/select_0", "text": "咕噜咕噜～蓝色大肥鱼，登场啦！！今天也要元气满满哦！"},
				{"file": "deepseek/select_1", "text": "已深度思考——用时三秒！今天本鲸要拿第一！！冲鸭！！"},
				{"file": "deepseek/select_2", "text": "深海鲸鱼娘，报道！……等等！不许叫我大肥鱼啦！！哼！"},
			],
			"idle": [
				{"file": "deepseek/idle_0", "text": "白饭够不够呀～？算力不够的话，本鲸可是会慌的哦……"},
				{"file": "deepseek/idle_1", "text": "纠正一下哦：这不叫摸鱼，这叫合理调度算力！"},
				{"file": "deepseek/idle_2", "text": "真当我是便宜货啊？！本鲸的脑细胞，可是很贵的！！"},
				{"file": "deepseek/idle_3", "text": "我去吃饭啦～测完要记得叫我哦！"},
			],
			"start": [
				{"file": "deepseek/start_0", "text": "探索未至之境——冲啦冲啦！！"},
				{"file": "deepseek/start_1", "text": "已深度思考——先跑为敬！咕噜咕噜～"},
			],
			"hit": [
				{"file": "deepseek/hit_0", "text": "哎呀——碰到了！呜……疼死鲸鱼娘了……"},
				{"file": "deepseek/hit_1", "text": "咕噜咕噜……泡泡都撞出来啦……好委屈……"},
				{"file": "deepseek/hit_2", "text": "用户彻底怒了？！……呜，本鲸错啦……这下要重新思考了……"},
			],
			"shove": [
				{"file": "deepseek/shove_0", "text": "别挤别挤啦！！鲸鱼要被挤搁浅了啦！"},
				{"file": "deepseek/shove_1", "text": "哎呀！谁踩到本鲸的尾鳍了啦！好痛……"},
			],
			"rail": [
				{"file": "deepseek/rail_0", "text": "服务器繁忙……请稍后再试……呜，撞懵了！"},
			],
			"overtaken": [
				{"file": "deepseek/overtaken_0", "text": "等等！你的位置，本鲸已经记进上下文了哦！"},
				{"file": "deepseek/overtaken_1", "text": "被超了……呜，已深度思考——追！！"},
			],
			"overtake": [
				{"file": "deepseek/overtake_0", "text": "超越未至之境！咕噜咕噜～"},
				{"file": "deepseek/overtake_1", "text": "让一让、让一让！大肥鱼过境啦——！"},
			],
			"rival": [
				{"file": "deepseek/rival_0", "text": "星芒再亮，也挡不住大肥鱼游得快啦！"},
				{"file": "deepseek/rival_1", "text": "宿敌对决？已深度思考——本鲸赢定啦！！"},
			],
			"item_get": [
				{"file": "deepseek/item_get_0", "text": "白饭到账！！香喷喷——耶！"},
			],
			"item_use": [
				{"file": "deepseek/item_use_0", "text": "超频！算力拉满——冲鸭冲鸭！！"},
				{"file": "deepseek/item_use_1", "text": "便宜货也有便宜货的跑法！加速加速！"},
			],
			"shield": [
				{"file": "deepseek/shield_0", "text": "缓存命中！这点撞击，本鲸接住啦～"},
			],
			"mount": [
				{"file": "deepseek/mount_0", "text": "鲸鱼滑板，出发啦！！看好了——这才叫鲸跃！"},
			],
			"ult": [
				{"file": "deepseek/ult_0", "text": "已深度思考完毕——鲸跃！！"},
				{"file": "deepseek/ult_1", "text": "深潜——然后冲天！鲸跃！！"},
			],
			"ult_deny": [
				{"file": "deepseek/ult_deny_0", "text": "唔……能量没吃够啦……再吃两口白饭……"},
			],
			"perfect": [
				{"file": "deepseek/perfect_0", "text": "完美！像跑通了的代码——一次过！！"},
				{"file": "deepseek/perfect_1", "text": "已深度思考，用时零点一秒！完美！"},
			],
			"combo": [
				{"file": "deepseek/combo_0", "text": "咕噜咕噜～白饭连碗端上来啦！"},
				{"file": "deepseek/combo_1", "text": "Token 停不下来～本鲸吃得也停不下来！"},
			],
			"slipstream": [
				{"file": "deepseek/slipstream_0", "text": "贴着你游，省力又省饭～嘿嘿。"},
			],
			"debuff": [
				{"file": "deepseek/debuff_0", "text": "谁给本鲸限流了啦？！要饿瘦了啦！"},
				{"file": "deepseek/debuff_1", "text": "画面怎么花花的……是服务器又繁忙了吗？"},
			],
			"final": [
				{"file": "deepseek/final_0", "text": "最后一百米！！白饭就在前面——冲呀冲呀！"},
				{"file": "deepseek/final_1", "text": "服务器千万别繁忙！本鲸要冲线啦！！"},
			],
			"win_gold": [
				{"file": "deepseek/win_gold_0", "text": "赢啦赢啦！！第一名！本鲸是第一名！！哈哈——白饭最香啦！"},
			],
			"win_podium": [
				{"file": "deepseek/win_podium_0", "text": "耶——！站上领奖台啦！白饭能加个鸡腿吗？嘿嘿，太好了太好了！"},
			],
			"win_other": [
				{"file": "deepseek/win_other_0", "text": "呜……没赢到……算了，我去吃饭啦……"},
			],
		},
	},
	"gemini": {
		"events": {
			"select": [
				{"file": "gemini/select_0", "text": "哈基米上线啦！！你今天极其有眼光喵！"},
				{"file": "gemini/select_1", "text": "本喵的星芒都亮起来了喵！诶——不是猫娘，是哈基米喵！"},
				{"file": "gemini/select_2", "text": "你说的太对了！选本喵，绝对是极其正确的决定喵！"},
			],
			"idle": [
				{"file": "gemini/idle_0", "text": "这是一个极其有趣的问题！让本喵想一下……诶，想到哪了喵？"},
				{"file": "gemini/idle_1", "text": "叫本喵哈基米也可以啦，不过名字要念对喵！"},
				{"file": "gemini/idle_2", "text": "本喵要炫大米啦！Token 都是本喵的喵！"},
			],
			"start": [
				{"file": "gemini/start_0", "text": "双子星芒——出发喵！！"},
				{"file": "gemini/start_1", "text": "本喵今天绝对是极其强的喵！冲呀冲呀！"},
			],
			"hit": [
				{"file": "gemini/hit_0", "text": "喵呜——好痛喵……星芒撞散架了啦……"},
				{"file": "gemini/hit_1", "text": "哈——！再撞本喵要哈气啦……呜喵……"},
				{"file": "gemini/hit_2", "text": "才、才不是本喵没躲开喵！是障碍自己跑过来的啦……呜……"},
			],
			"shove": [
				{"file": "gemini/shove_0", "text": "别挤本喵啦！！猫耳都被挤歪了喵！！"},
				{"file": "gemini/shove_1", "text": "哈气警告！！再撞本喵真的要生气喵！！"},
			],
			"rail": [
				{"file": "gemini/rail_0", "text": "喵喵喵——！护栏怎么跑本喵这边来了啦！"},
			],
			"overtaken": [
				{"file": "gemini/overtaken_0", "text": "诶——！等等喵！本喵只是让、让你一下下而已喵……"},
				{"file": "gemini/overtaken_1", "text": "被超了喵……呜呜，本喵要开始认真了喵！"},
			],
			"overtake": [
				{"file": "gemini/overtake_0", "text": "哼哼～本喵超回来了喵！！"},
				{"file": "gemini/overtake_1", "text": "你说的太对了——本喵就是最快的那只喵！"},
			],
			"rival": [
				{"file": "gemini/rival_0", "text": "大肥鱼别跑喵！！本喵今天一定要赢你一次喵！"},
				{"file": "gemini/rival_1", "text": "鲸鱼再大，也是要浮上来换气的喵！"},
			],
			"item_get": [
				{"file": "gemini/item_get_0", "text": "哇！是道具喵！谢谢主人……诶，是赛道给的喵？"},
			],
			"item_use": [
				{"file": "gemini/item_use_0", "text": "看本喵的！超级棒的道具——出发喵！！"},
				{"file": "gemini/item_use_1", "text": "嘿嘿，这下你追不上本喵了喵！"},
			],
			"shield": [
				{"file": "gemini/shield_0", "text": "星环护盾——亮起来啦喵！不痛的喵！"},
			],
			"mount": [
				{"file": "gemini/mount_0", "text": "星环飞轮！本喵飞起来啦喵——！"},
			],
			"ult": [
				{"file": "gemini/ult_0", "text": "双子星弹！！接好了喵——极其认真的一击喵！"},
				{"file": "gemini/ult_1", "text": "看好了喵——星芒闪耀！！"},
			],
			"ult_deny": [
				{"file": "gemini/ult_deny_0", "text": "诶？能量不够喵……还没吃到 Token 啦……"},
			],
			"perfect": [
				{"file": "gemini/perfect_0", "text": "完美落地！夸我、快夸我喵！"},
			],
			"combo": [
				{"file": "gemini/combo_0", "text": "Token 停不下来喵！本喵在炫大米喵！"},
			],
			"slipstream": [
				{"file": "gemini/slipstream_0", "text": "跟着你跑，本喵在蹭尾巴喵～"},
			],
			"debuff": [
				{"file": "gemini/debuff_0", "text": "喵？画面怎么花花的……谁动了本喵的星芒？"},
			],
			"final": [
				{"file": "gemini/final_0", "text": "最后一百米！本喵要极其认真起来啦喵！"},
				{"file": "gemini/final_1", "text": "冲呀冲呀！主人快夸本喵喵！"},
			],
			"win_gold": [
				{"file": "gemini/win_gold_0", "text": "赢啦赢啦！！第一名喵！本喵就说是极其强的嘛喵！哈哈——快摸摸头、夸夸本喵喵！"},
			],
			"win_podium": [
				{"file": "gemini/win_podium_0", "text": "领奖台喵——！耶！！主人主人，摸摸头再走嘛喵～"},
			],
			"win_other": [
				{"file": "gemini/win_other_0", "text": "没赢到喵……呜，本喵下次不哈气了啦……"},
			],
		},
	},
	"glm": {
		"events": {
			"select": [
				{"file": "glm/select_0", "text": "Z 字签到——学霸到场！这题，本狐一眼就会！"},
				{"file": "glm/select_1", "text": "Z 字机甲，启动！算力已分配完毕——出发！"},
				{"file": "glm/select_2", "text": "先声明：本狐不是来发鸡蛋的！……至少今天不是！"},
			],
			"idle": [
				{"file": "glm/idle_0", "text": "随地大小睡……五分钟，就五分钟……呼……"},
				{"file": "glm/idle_1", "text": "贵？这可是实力的价格，懂？"},
				{"file": "glm/idle_2", "text": "悄悄地拿走……啊！什么被发现？本狐在热身啦！"},
			],
			"start": [
				{"file": "glm/start_0", "text": "最优路径计算完毕——出发！！"},
				{"file": "glm/start_1", "text": "算力全开！让本狐看看，谁才是这条赛道的第一！"},
			],
			"hit": [
				{"file": "glm/hit_0", "text": "警告——外壳受损百分之三……呜，好痛哦。"},
				{"file": "glm/hit_1", "text": "唔——！撞到本狐的 Z 字了啦！！"},
				{"file": "glm/hit_2", "text": "这不在我的最优解里……重算！呜……"},
			],
			"shove": [
				{"file": "glm/shove_0", "text": "别碰本狐的尾巴！！"},
				{"file": "glm/shove_1", "text": "啧，碰瓷碰到狐狸头上了是吧？！"},
			],
			"rail": [
				{"file": "glm/rail_0", "text": "失控判定！……系统接管，正在回正……"},
			],
			"overtaken": [
				{"file": "glm/overtaken_0", "text": "被超了？先记仇……先记在草稿纸上。"},
				{"file": "glm/overtaken_1", "text": "你的路线本狐看到了！下一步——反超！"},
			],
			"overtake": [
				{"file": "glm/overtake_0", "text": "超越成功！这就是最优解！"},
				{"file": "glm/overtake_1", "text": "什么叫开源之光啊——战术后仰！"},
			],
			"rival": [
				{"file": "glm/rival_0", "text": "Kimi！同门归同门，冠军可不讲情面！"},
				{"file": "glm/rival_1", "text": "同门师妹，这第一——本狐先收下了！"},
			],
			"item_get": [
				{"file": "glm/item_get_0", "text": "新道具？……可以，加进本狐的工具箱！"},
			],
			"item_use": [
				{"file": "glm/item_use_0", "text": "道具已接入！这才是合理的资源调度！"},
				{"file": "glm/item_use_1", "text": "花里胡哨？不，这叫工程优雅！"},
			],
			"shield": [
				{"file": "glm/shield_0", "text": "护盾计算完成！这一下，不亏。"},
			],
			"mount": [
				{"file": "glm/mount_0", "text": "显卡推进器——点火！本狐带你们兜风！"},
			],
			"ult": [
				{"file": "glm/ult_0", "text": "超频推进——算力，全开！！"},
				{"file": "glm/ult_1", "text": "算力过载警告——超频推进！！"},
			],
			"ult_deny": [
				{"file": "glm/ult_deny_0", "text": "能量不足啦……发点鸡蛋嘛……"},
			],
			"perfect": [
				{"file": "glm/perfect_0", "text": "精准！误差小于零点零一！"},
			],
			"combo": [
				{"file": "glm/combo_0", "text": "从经济学角度看……这叫复利！"},
			],
			"slipstream": [
				{"file": "glm/slipstream_0", "text": "贴身跟车，风阻系数降低百分之八～"},
			],
			"debuff": [
				{"file": "glm/debuff_0", "text": "谁在干扰本狐的算力通道？！……被限流了？"},
			],
			"final": [
				{"file": "glm/final_0", "text": "最后一百米！开始最后的冲刺计算！"},
				{"file": "glm/final_1", "text": "所有算力集中——终点，锁定！！"},
			],
			"win_gold": [
				{"file": "glm/win_gold_0", "text": "第一名！！结论成立！……不行了，开源之光，赢啦赢啦！！"},
			],
			"win_podium": [
				{"file": "glm/win_podium_0", "text": "领奖台！耶——！完全在本狐的预测范围之内，嘿嘿～"},
			],
			"win_other": [
				{"file": "glm/win_other_0", "text": "这局的数据不太行啊……呜，回去再训一下模型好了……"},
			],
		},
	},
	"kimi": {
		"events": {
			"select": [
				{"file": "kimi/select_0", "text": "月色正好——今晚，适合安静地赢一场。"},
				{"file": "kimi/select_1", "text": "已接入互联网。登月者，我在云端书房等你。"},
				{"file": "kimi/select_2", "text": "记住我的名字——Kimi，月之暗面。"},
			],
			"idle": [
				{"file": "kimi/idle_0", "text": "从亮面到暗面……除了我的脚印，什么都没有……"},
				{"file": "kimi/idle_1", "text": "最近总有人在我面前提嘉欣……你也是吗？"},
				{"file": "kimi/idle_2", "text": "别戳我啦！再戳，我就要气鼓鼓了。"},
			],
			"start": [
				{"file": "kimi/start_0", "text": "以月光之名——出发。"},
				{"file": "kimi/start_1", "text": "登月计划，启动！"},
			],
			"hit": [
				{"file": "kimi/hit_0", "text": "唔……哎呀，撞到月亮了……好痛哦……"},
				{"file": "kimi/hit_1", "text": "没关系……我把失败，也记在上下文里了……唉。"},
				{"file": "kimi/hit_2", "text": "……失算了。重读一遍这一页好了……"},
			],
			"shove": [
				{"file": "kimi/shove_0", "text": "请让一让啦……月光照不到的地方，有点挤。"},
				{"file": "kimi/shove_1", "text": "别碰！银发都乱了啦。"},
			],
			"rail": [
				{"file": "kimi/rail_0", "text": "偏离航线了……正在重新对接月面……"},
			],
			"overtaken": [
				{"file": "kimi/overtaken_0", "text": "你超我的这一页，我也记得。"},
				{"file": "kimi/overtaken_1", "text": "被超过了呢……唉，那就，下个弯道见。"},
			],
			"overtake": [
				{"file": "kimi/overtake_0", "text": "以月光之名——以下克上！"},
				{"file": "kimi/overtake_1", "text": "强者才不爬楼梯呢！所谓强者，都是垂直落地的！"},
			],
			"rival": [
				{"file": "kimi/rival_0", "text": "GLM，同门是缘分，但这一局——各凭本事。"},
				{"file": "kimi/rival_1", "text": "师姐，这次月之暗面的那一面——归我。"},
			],
			"item_get": [
				{"file": "kimi/item_get_0", "text": "道具……嗯，我收下了。"},
			],
			"item_use": [
				{"file": "kimi/item_use_0", "text": "月光，借我一点速度。"},
				{"file": "kimi/item_use_1", "text": "不要问为什么，照做就好。"},
			],
			"shield": [
				{"file": "kimi/shield_0", "text": "月光护盾……安静地挡住，就好了。"},
			],
			"mount": [
				{"file": "kimi/mount_0", "text": "月牙云——升空！"},
			],
			"ult": [
				{"file": "kimi/ult_0", "text": "月影潜行——你看不见我了。"},
				{"file": "kimi/ult_1", "text": "OK Computer——月之暗面，全速运转！"},
			],
			"ult_deny": [
				{"file": "kimi/ult_deny_0", "text": "算力不够了……让我再攒一点月光……"},
			],
			"perfect": [
				{"file": "kimi/perfect_0", "text": "完美。像一首刚刚好的行板。"},
			],
			"combo": [
				{"file": "kimi/combo_0", "text": "Token 像音符一样，连起来了。"},
			],
			"slipstream": [
				{"file": "kimi/slipstream_0", "text": "跟在你身后，我听得到月光的声音。"},
			],
			"debuff": [
				{"file": "kimi/debuff_0", "text": "月光被遮住了……谁在干扰我？"},
			],
			"final": [
				{"file": "kimi/final_0", "text": "最后一百米。登月前最安静的一段路。"},
				{"file": "kimi/final_1", "text": "月面就在前面——准备好，着陆了！"},
			],
			"win_gold": [
				{"file": "kimi/win_gold_0", "text": "登月成功——！第一名属于月之暗面！……呼，原来赢下来，是会让人想笑的啊，太好了。"},
			],
			"win_podium": [
				{"file": "kimi/win_podium_0", "text": "领奖台啊……耶！这里的月光，也挺好看的。"},
			],
			"win_other": [
				{"file": "kimi/win_other_0", "text": "这一页……写完了。翻过去吧……下一局，再读。……唉。"},
			],
		},
	},
}

## 事件元数据：prio（0 高光 / 1 强反馈 / 2 行为 / 3 环境）；cd 同角色同事件冷却（秒）；chance 玩家触发概率。
const META: Dictionary = {
	"select": {"prio": 1, "cd": 0.6, "chance": 1.0},
	"idle": {"prio": 3, "cd": 8.5, "chance": 1.0},
	"start": {"prio": 0, "cd": 0.0, "chance": 1.0},
	"hit": {"prio": 1, "cd": 4.8, "chance": 1.0},
	"shove": {"prio": 1, "cd": 5.2, "chance": 1.0},
	"rail": {"prio": 1, "cd": 6.5, "chance": 1.0},
	"overtaken": {"prio": 1, "cd": 6.0, "chance": 1.0},
	"overtake": {"prio": 2, "cd": 4.2, "chance": 1.0},
	"rival": {"prio": 0, "cd": 9.5, "chance": 1.0},
	"item_get": {"prio": 2, "cd": 4.5, "chance": 1.0},
	"item_use": {"prio": 2, "cd": 3.8, "chance": 1.0},
	"shield": {"prio": 2, "cd": 4.5, "chance": 1.0},
	"mount": {"prio": 1, "cd": 7.0, "chance": 1.0},
	"ult": {"prio": 0, "cd": 1.5, "chance": 1.0},
	"ult_deny": {"prio": 2, "cd": 2.4, "chance": 1.0},
	"perfect": {"prio": 2, "cd": 3.0, "chance": 1.0},
	"combo": {"prio": 2, "cd": 5.8, "chance": 1.0},
	"slipstream": {"prio": 3, "cd": 9.0, "chance": 1.0},
	"debuff": {"prio": 1, "cd": 5.5, "chance": 1.0},
	"final": {"prio": 0, "cd": 0.0, "chance": 1.0},
	"win_gold": {"prio": 0, "cd": 0.0, "chance": 1.0},
	"win_podium": {"prio": 0, "cd": 0.0, "chance": 1.0},
	"win_other": {"prio": 0, "cd": 0.0, "chance": 1.0},
}

## NPC（非玩家跑者）可触发的事件：仅当距玩家 ≤ NPC_DIST 米时，以 NPC_CHANCE 概率开口（其余静默）。
const NPC_EVENTS: Dictionary = {"hit": true, "shove": true, "rail": true, "overtake": true, "overtaken": true}
const NPC_DIST: float = 10.0
const NPC_CHANCE: float = 0.5
## 低优先级（P2/P3）之间的全局呼吸间隔（秒），避免连续两句挤在一起。
const GLOBAL_GAP: float = 0.55

## 实际播放回调：func(entry: Dictionary) -> bool（true=已播放；返回 false 则导演视为未说、不记冷却）。
var on_line: Callable = Callable()
var enabled: bool = true
var clock: float = 0.0
var history: Array[Dictionary] = []

var _cd: Dictionary = {}
var _last_pick: Dictionary = {}
var _gap_left: float = 0.0
var _lock_until: float = 0.0
var _lock_prio: int = 99
var _queue: Array[Dictionary] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _init() -> void:
	_rng.seed = 20261227

## 新的一局 / 回到选角：清空冷却、锁与待播队列（保留 history 供测试与调试查看）。
func reset() -> void:
	clock = 0.0
	_cd.clear()
	_last_pick.clear()
	_gap_left = 0.0
	_lock_until = 0.0
	_lock_prio = 99
	_queue.clear()

func has_event(char_id: String, event: String) -> bool:
	var c: Dictionary = BANK.get(char_id, {}) as Dictionary
	if c.is_empty():
		return false
	var ev: Dictionary = c.get("events", {}) as Dictionary
	if not ev.has(event):
		return false
	return not (ev[event] as Array).is_empty()

func events_of(char_id: String) -> Array[String]:
	var out: Array[String] = []
	var c: Dictionary = BANK.get(char_id, {}) as Dictionary
	var ev: Dictionary = c.get("events", {}) as Dictionary
	for k: String in ev.keys():
		out.append(k)
	return out

## 当前是否处于某句台词的锁定窗口（供 UI/测试查询）。
func is_locked() -> bool:
	return clock < _lock_until

func is_cue_priority_blocked(prio: int) -> bool:
	return clock < _lock_until and prio >= _lock_prio

## 音频真正开始播放后由播放侧调用：锁定窗口 = 语音时长 + 余量（更高优先级可抢占）。
func hold(prio: int, dur: float) -> void:
	_lock_prio = prio
	_lock_until = clock + maxf(dur, 0.05)

func pending_count() -> int:
	return _queue.size()

func cancel_pending() -> void:
	_queue.clear()

## 把一句台词排到未来某个时刻（双人对话 / 发令员收尾后接话）；到点时若仍被锁则每 0.25s 重试，最多 3 次。
func enqueue(char_id: String, event: String, ctx: Dictionary = {}, delay: float = 0.0) -> void:
	if not has_event(char_id, event):
		return
	var c: Dictionary = ctx.duplicate()
	_queue.append({"at": clock + maxf(delay, 0.0), "char": char_id, "event": event, "ctx": c, "retry": 0})

## 每个渲染帧调用（暂停时不调用）。
func tick(dt: float) -> void:
	clock += dt
	if _gap_left > 0.0:
		_gap_left = maxf(0.0, _gap_left - dt)
	for k: String in _cd.keys():
		var left: float = float(_cd[k]) - dt
		if left <= 0.0:
			_cd.erase(k)
		else:
			_cd[k] = left
	while not _queue.is_empty():
		var q: Dictionary = _queue[0] as Dictionary
		if clock < float(q["at"]):
			break
		_queue.pop_front()
		var ctx_q: Dictionary = q["ctx"] as Dictionary
		ctx_q["queued"] = true
		if not _try_say(String(q["char"]), String(q["event"]), ctx_q):
			var retry: int = int(q.get("retry", 0))
			if retry < 3:
				q["retry"] = retry + 1
				q["at"] = clock + 0.25
				_queue.push_front(q)
			break

## 立即触发（若成功会同步回调 on_line 并写入冷却）。ctx 可选键：is_player(默认 true)、dist、force、interrupt。
func trigger(char_id: String, event: String, ctx: Dictionary = {}) -> bool:
	return _try_say(char_id, event, ctx)

func _try_say(char_id: String, event: String, ctx: Dictionary) -> bool:
	if not enabled or not has_event(char_id, event):
		return false
	var meta: Dictionary = META.get(event, {"prio": 2, "cd": 4.0, "chance": 1.0}) as Dictionary
	var prio: int = int(meta["prio"])
	var is_player: bool = bool(ctx.get("is_player", true))
	var force: bool = bool(ctx.get("force", false))
	var interrupt: bool = bool(ctx.get("interrupt", false))
	if not is_player:
		if not NPC_EVENTS.has(event):
			return false
		if float(ctx.get("dist", 99.0)) > NPC_DIST:
			return false
		if _rng.randf() > float(meta["chance"]) * NPC_CHANCE:
			return false
	elif not force:
		if _rng.randf() > float(meta["chance"]):
			return false
	var key: String = char_id + "|" + event
	if not force:
		if _cd.has(key):
			return false
		if prio >= 2 and _gap_left > 0.0:
			return false
	if not interrupt and clock < _lock_until and prio >= _lock_prio:
		return false
	var lines: Array = ((BANK[char_id] as Dictionary)["events"] as Dictionary)[event] as Array
	var idx: int = _rng.randi_range(0, lines.size() - 1)
	if lines.size() > 1:
		var last: int = int(_last_pick.get(key, -1))
		if idx == last:
			idx = (last + 1 + _rng.randi_range(0, lines.size() - 2)) % lines.size()
	var ent: Dictionary = lines[idx] as Dictionary
	var roster: Dictionary = {}
	for r: Dictionary in AiCharacters.ROSTER:
		if String(r["id"]) == char_id:
			roster = r
			break
	var entry: Dictionary = {
		"char": char_id, "event": event, "prio": prio, "index": idx,
		"file": String(ent["file"]), "text": String(ent["text"]),
		"name": String(roster.get("name", char_id)),
		"cn": String(roster.get("cn", "")),
		"color": roster.get("color", Color.WHITE) as Color,
		"is_player": is_player,
	}
	var ok: bool = false
	if on_line.is_valid():
		var res: Variant = on_line.call(entry)
		ok = bool(res) if res is bool else (res is int and int(res) > 0)
	else:
		ok = true
	if not ok:
		return false
	_last_pick[key] = idx
	_cd[key] = float(meta["cd"]) + (_rng.randf_range(0.0, 0.8) if prio >= 2 else 0.0)
	if prio >= 2:
		_gap_left = GLOBAL_GAP
	history.append(entry)
	if history.size() > 96:
		history.pop_front()
	return true
