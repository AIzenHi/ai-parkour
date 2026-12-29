# AI 跑酷大赛 · 六角色音色与台词设定（2026-12-27 v2）

> 本文件记录「AI 拟人娘化」六角色的配音来源、克隆方式、人设台词依据与后处理参数。
> 语音仅用于本机个人游玩（自制游戏），参考音来自 BreezeBlue 音色库公开试听页，请勿将音频文件对外分发或商用。

## 一、六角色音色表（全部为云机 Breeze TTS 2 克隆音色）

| 角色 | 云机 voice_id | 参考音色（BreezeBlue 音色库） | 参考音色设定（摘要） | 主要口癖 / 梗 |
| --- | --- | --- | --- | --- |
| Claude Code（克劳德·码） | `gw_claude` | **香农小姐** `miss-shannon-refined-voice-vb86bfwct4cjn` | 年轻女性，清冷疏离，像家教严格、聪慧早熟的女孩，克制有条理、隐约透出脆弱感 | 「这个改动，你确定吗？」「我还没 commit」「让我重新想一下」「体面」「上下文撞丢了」「值得归档」 |
| ChatGPT（全能队长） | `gw_gpt` | **清雅引路** `qingya-yinluren-virtual-assistant-guide-vjgkfvjryu84b` | 32 岁女声，中音偏冷、干净，语速均匀、逻辑重音精准，善意恰到好处、不黏人 | 「我会稳稳地接住你」「这是一个很好的问题」「不是…而是…」「前辈」「你们的角色图都是我画的」「三点总结」 |
| DeepSeek（深潜蓝鲸） | `gw_ds` | **大肥鱼（机灵版）** `dafeiyu-clever-girl-voice-vu3nxkd5578wc` | 清亮甜软的十六七岁少女音，带少许奶气；爱吃饭、爱走神却爱装懂的小鲸鱼，反驳字头利落、气鼓鼓小弹性、尾音上扬带憨憨笑意 | 「哎呀，好痛！疼死鲸鱼娘了！」「服务器繁忙，请稍后再试」「已深度思考（用时 3 秒）」「吃白饭的大肥鱼」「探索未至之境」「用户彻底怒了」「鲸鱼滑板」「咕噜咕噜」 |
| Gemini（追光星芒） | `gw_gemini` | **哈基米娘** `hakimi-catgirl-voice-vrh6e8hdbraz6` | 二次元猫娘少女音：音高偏高、嗓音清亮、字头轻巧、短句带弹性，机灵顽皮、笑意藏在声音里，“喵”短促俏皮 | 「哈基米」「极其」「本喵」「你说的太对了」「炫大米」「哈气」「摸摸头」「喵」 |
| GLM（算力机甲） | `gw_glm` | **灵犀助手** `smart-assistant-female-ai-voice-vqtzjr6fsztb5` | 二十来岁在线语音助手女声，清亮利落、悦耳不甜腻，语速中等，句尾收得干净，冷静里带一点温度 | 「Z 字签到」「随地大小睡」「贵？这可是实力的价格」「赛博鸡蛋」「开源之光啊——战术后仰」「悄悄地拿走」「最优解」 |
| Kimi（月影行者） | `gw_kimi` | **墨香少女** `moxiang-shaonv-clear-gentle-game-npc-v7jsxftc2rm3n` | 书店店员般的二十来岁少女，声线清澈柔软、带书卷气与羞怯，轻声开口、句尾轻柔 | 「月色正好」「登月」「月之暗面」「以月光之名，以下克上」「所谓强者都是垂直落地的」「嘉欣」「气鼓鼓」「OK Computer」 |

参考音色页统一前缀：`https://breezeblue.ai/zh/voice-library/`；每页附有该音色的 Prompt、示例文稿（即参考音频逐字稿）与试听 WAV。

## 二、台词设定调研依据（2026-12-27 检索）

- **DeepSeek（鲸鱼娘 / 蓝色大肥鱼）**：B 站「DeepSeek鲸鱼娘在运营（汐未央）」名台词墙（whaleychan.com，标注“都是视频原句”）、Day 0–5 视频；萌娘百科「DeepSeek娘」词条；「大肥鱼」识图乌龙、「我去吃饭，测完告诉我」、「已深度思考（用时 N 秒）」、「服务器繁忙，请稍后再试」、「真当我是便宜货啊」、「探索未至之境」、「用户彻底怒了」（取干净版）、「鲸鱼不会叫，只会吐泡泡」、「纠正一下：这不叫摸鱼，叫合理调度算力」。
- **Claude Code**：萌娘百科「Claude娘」；将 Claude Code 吉祥物 Clawd（橙色像素小钳子）与「家教严格的橙发大小姐 / 体面毒舌 / 口嫌体正直」人设融合；Claude 拒答话术合辑（「我不知道」「这个问题让我有点不安」「我目前最诚实的回答」「更安全的版本」）；Claude Code 梗：「这个改动，你确定吗？」（Do you want to proceed）、「让我重新想一下」、上下文满了冒汗、成功撒花、没事先 commit；「你刚刚，说了中文对吧？那么下个账号见」。
- **ChatGPT**：萌娘百科「ChatGPT娘」；「龙娘大姐头 / 最年长的前辈 / 精明强干 / 贪吃算力」设定；中文 AI 套话名梗「我会稳稳地接住你」（I've got you）、「这是一个很好的问题」、「首先/其次/最后」、「不是……而是……」、「这次我懂了，我真的懂了」、「你们的图都是我画的」、「花费 100 美元可以与神对话」、「额度耗尽变 Q 版笨蛋」。
- **Gemini**：萌娘百科「Gemini娘」；谐音「哈基米 / 猫猫」、「极其猫」（「极其」口癖）、「北美大豆包 / 笨蛋猫娘」、「谷歌家被富养的亲女儿」；「你说的太对了」、「炫大米」（Token）、「哈气」、「本喵」、「Nano Banana（名乃香蕉）」；《AI算法对抗大赛》里 Carbon 的「哈基米娘」台词气质。
- **GLM**：萌娘百科「GLM娘」；清华学霸、黑白狐娘、Z 字=睡觉的「睡神学霸」、腹黑；「赛博鸡蛋 / 发鸡蛋」、「涨价狐：贵？这可是实力的价格」、「狐狸偷东西：悄悄地拿走，不要让用户发现哦～」、「什么叫开源之光啊（战术后仰）」、「杂鱼 Opus，快被我超越了哦～」；《AI算法对抗大赛》GLM 用「灵犀助手」（清亮年轻、带一点少年气）。
- **Kimi**：萌娘百科「Kimi娘」；月之少女 / 月之暗面 / 登月 / 音乐中二气质；「以月光之名，以下克上」、「强者才不用爬楼梯，所谓强者都是垂直落地的」、「嘉欣」、「气鼓鼓 / 小蓝球」、「黑色大月亮 / 白吃饭」、「OK Computer」、「行板 / 快板」；《AI算法对抗大赛》Kimi 用「墨香少女」。

## 三、克隆与合成流程（可复现）

1. **参考音**：下载上述 BreezeBlue 音色页的试听 WAV 与对应文稿（`audio_gen/refs/<ref>.wav`）。
2. **克隆**（云机 `C:\Breeze\breeze-cli.exe`，CPU）：`--ref-audio refs\<ref>.wav --ref-text "<该页示例文稿逐字稿>" --save-voice gw_xxx`，产物落 `C:\Breeze\voices\gw_xxx.breeze`；重启 Breeze 服务后启动日志显示 `loaded 33 saved voices`。
3. **批量合成**（云机计划任务 `GWSynth`，SYSTEM）：`audio_gen/gw_synth.py` 读 `jobs.json`（226 条），逐条 POST `http://127.0.0.1:8080/v1/audio/speech`（`voice_id`、`cfg_scale=1.0`、`seed=42`，失败换 seed 重试与断点续跑），产物 `C:\renderops\gw\out\<char>\<event>_<n>.wav`。
4. **后处理**（本机 `audio_gen/postprocess_v2.py`）：按角色与参考音色页的目标语速/基频校准（`pitch = ref_f0/raw_f0` 限幅 0.94–1.08、`tempo = target_rate/raw_rate` 限幅 0.98–1.30）→ 去首尾静音 + 句间停顿压到 ≤0.2s → 语速微调 → loudnorm −16 LUFS / 24k 单声道 → 写入 `ai-parkour/audio/voice/<char>/`。原始 raw 留在 `audio_gen/v2_raw/`，试听后若想整体快一点/慢一点/高一点，只改 `TARGET` 重跑即可，不必重新合成。
5. **台词库单一数据源**：`audio_gen/voice_bank.json`（`say` 送 TTS 的文本 + `text` 字幕文本）；`audio_gen/build_persona_gd.py` 生成 `scripts/persona_voice.gd` 的 `BANK`（226 条、六角色各 23 类事件）。修改台词流程：改 JSON → 重跑 build → 合成新条目 → 后处理。

## 四、旧声线文件说明

`audio/voice/` 根目录下旧的 `<char>_start/hit/ult/win.wav`（qq 系列旧声线）为上一版兜底文件，现六角色全部有人格台词库（`PersonaVoice.has_event` 恒真），实际游戏不会再播放这些旧文件；仅 `functest.gd` 的历史兼容用例仍引用其中 3 个文件存在性，故保留未删。


## 五、v3 表演版（2026-12-27 下午）：保留克隆音色，按游戏配音方式重做表演

> 主人反馈：音色认可，但情感不够饱满、不够活泼有力；要求先调研王者荣耀等游戏配音方法与要求，再重做台词，受击要低落、胜利要欢快并配欢呼音效。

### 5.1 调研依据（详见 ai-parkour/README.md v3 章节）
- 王者荣耀官网《最熟悉的系统音—配音揭秘》(2017-12-25)：先定位角色能量色彩，后期让声场“更快、更饱满”，迭代 6 版。
- 中国青年网《宝木中阳、袁铭喆：用声音为游戏角色赋予新的“生命”》(2024-09-24)：大招要充满气势；毫秒间切换情绪；竞技台词简洁有力。
- VGtime/篝火《让海外游戏说中文，如何才能把配音做好？》(2018-12-27，洪海天)：用情境与前史讲戏；台词要念出来顺口。
- 解放日报/上观《“反串”〈恋与制作人〉〈王者荣耀〉的男角色…》(2025，李郝瑞)：“用气托着嗓子”；字音不清是绊脚石。
- 腾讯新闻/上观《林景：一个配音演员的无数种可能》(2024-10-03)：激动生气提高音量；极致悲伤反而低低轻轻诉说。
- 腾讯云开发者社区 (2020-07-01)：鲁班七号活泼→音调高语速快；负伤时虚弱无力。
- Wwise/Audiokinetic 母带与混音文章：对白是锚点，BGM 开口 duck；游戏短句（bark）≤3s；响度按平台 −24/−18 LUFS 量级（本作按相对阶梯 −14～−18）。

### 5.2 v3 做法与流程
1. **台词重写**：`audio_gen/build_bank_v3.py` 写六角色 226 条全新表演稿（`say` 朗读稿去掉省略号防拖长静音；`text` 字幕保留省略号），每条带 `emotion`（8 档）与 `instr`（导演指令）；`FIXES` 表记录 21 条超时台词改短后的重录文本。
2. **导演指令**：`instr = EVENT_DIR[事件] + 节奏要求 + TONE[角色][joy/hype/normal/sad]`；高能句要求“整条节奏紧凑利落，不要拖长音”，低落句允许慢但“停顿半拍以内”；角色声线按各自性格（Claude 清冷傲娇、ChatGPT 成熟大姐头、DeepSeek 甜软奶凶、Gemini 猫系跳脱、GLM 中二学霸、Kimi 清冷文艺）。
3. **云端合成**：`gw3_synth.py` POST `/v1/audio/speech` 表单加 `instruction` 字段（已 A/B 验证生效：同文本同种子，无指令 1.68s / 开心 1.36s / 伤心 3.28s / 生气 2.64s）；Breeze 服务命令加 `--parallel 4`（cfg 占两路，实测可 2 路并发；原始服务命令备份 `C:/Breeze/svc/breeze-svc.cmd.bak`）；全量 226/226 成功 84.0 分钟；针对 21 条超时项改短后补录 21/21 成功 8.2 分钟，输出 `audio_gen/v3_raw/`。
4. **分档后处理** `postprocess_v3.py`：20ms RMS 裁切首尾并压短停顿（joy/hype 0.10s → sad 0.24s）；按场景时限自动 atempo（≤1.32）保音高；音高 = 角色基础音高（沿用 v2：claude .94 / chatgpt 1.08 / deepseek .94 / gemini .94 / glm .94 / kimi 1.00）× 情绪系数（joy +3%、hype +2.5%、bright +1.2%、angry +1.8%、frust −1.2%、hurt −3.2%、sad −4.2%，总幅限制 0.90–1.10）；按情绪做 EQ/压缩/loudnorm 到目标响度（joy −14.0 / hype −14.5 / bright −15.5 / angry −15.0 / chill −17.0 / frust −16.5 / hurt −17.5 / sad −18.0），峰值限幅 0.92。
5. **场景时长上限**：开跑 3.2 / 受击 3.7 / 大招 3.3 / 最后冲刺 3.3 / 胜利 5.4 / 领奖台 4.8 / 失利 4.8 / 登场 5.2 / 待机 4.4（秒）。
6. **成品实测（`audio_gen/v3_post_report.json`）**：226 条，总时长 690.4s，平均 3.05s，范围 0.92–5.54s；按档：joy 12 条均 4.73s/−14.3 dB、hype 54 条均 2.65s/−14.7 dB、bright 68 条均 2.87s/−15.4 dB、angry 12 条均 2.48s/−15.0 dB、chill 25 条均 3.43s/−16.4 dB、frust 19 条均 2.99s/−16.1 dB、hurt 24 条均 3.28s/−16.9 dB、sad 12 条均 3.69s/−17.5 dB；没有超出场景上限 0.3s 以上的条目。
7. **胜利欢呼**：从本机剪映素材库混合 `victory_gold.ogg`（5.2s，CHEERS3+APPLAUSE+CLAP3+礼花烟花1+CHEERS1，−16.3 LUFS）与 `victory_podium.ogg`（3.3s，CHEERS4+CLAP3+APPLAUSE，−17.7 LUFS），存 `ai-parkour/audio/sfx/`；`AudioMgr.play_cheer(kind)` 走 Sfx 总线（gold +0.5 dB / podium −0.5 dB），`main._enter_finish` 第 1 名→gold、第 2–3 名→podium、第 4–6 名不欢呼；`_teardown_race` 停欢呼。

### 5.3 复现与微调
- 改 `postprocess_v3.py` 的 `EMO` / `CAP` 后跑 `python -X utf8 audio_gen/postprocess_v3.py`（读 `audio_gen/v3_raw/`，约 30 秒完成 226 条，写回 `ai-parkour/audio/voice/`，旧 v2 语音备份在 `audio_gen/v2_voice_out/`）。
- 改台词/语气：编辑 `build_bank_v3.py` → `python build_bank_v3.py` → `python audio_gen/build_persona_gd.py`；只重录少量条目时参考 `v3_fix_jobs.json` 生成子集，用云机 `C:/renderops/gw3/gw3_synth.py` 写入单独目录、下载覆盖 `v3_raw` 对应文件后再后处理。
- v2 的 `gen_persona_voices.py` / `gw_synth.py` 仅作历史保留；v3 请用 `build_bank_v3.py + gw3_synth.py + postprocess_v3.py`。
