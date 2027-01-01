水下语音通信｜05 解调、语音恢复与中文字幕
交接对象  02 · 03 · 04 · 06     协议  UW02 v1     样本  离线合成语音

首次接收请先看 00_交付须知_请先读.txt，内含各成员取件路径、给 04 的转发消息及验收限制。

一、先听恢复结果
完整解压后打开 Replay.html。可切换 BPSK / QPSK，播放真实解码 WAV，查看本次识别的临时字幕与定稿事件、听辨校对稿。该页仅回放预存结果，无需安装软件。首次打开请点播放。
两份恢复录音均为 8000 Hz、单声道、PCM16、36,469 个采样点、4.558625 秒。内容按听辨记为“水下通信测试，一、二、三”。两路 PCM 完全相同，选一份即可。
不要直接播放 data/speech 下的 48 kHz 调制波形。input_8k.wav 和 demo.wav 是 02 的参考文件，接收解码不读取它们。

二、按成员取件
04 声纹组　取 results/QPSK_recovered.wav，另有 results/BPSK_recovered.wav 供交叉验证。
    这是同一段 Windows 合成语音，两份文件不能当作两名说话人，也不能充当注册和验证的独立样本。仅可检查读入与特征提取接口。六人声纹需本人同意的真人注册录音和独立测试录音。
03 识曲组　用上述 WAV 检查分段与读取。按 results/QPSK_audio.jsonl 的 offset_samples、samples 抽取音频，跳过 concealed=true 的块。现有材料无授权音乐载荷，不能用本例报告识曲成绩。新编码格式需与 02 另行约定。
06 集成组　默认会话 UW05_QPSK。读取 results/QPSK_audio.jsonl、results/QPSK_recovered.wav 和 results/subtitles/UW05_QPSK_events.jsonl。BPSK 同理。按接口说明接入播放、身份和字幕，避免重复播两种模式。原始结果见 *_raw.jsonl。离线演示可手动选择 reviewed.srt 并标注“听辨校对稿”。
02 调制组　results/verification.csv 是无噪声实测，results/awgn.csv 是已知帧加噪仿真。*_rx.mat 内含逐帧判决比特和复符号，可继续做星座图。请确认下面的 ADPCM 约定是否也适用于后续版本。

三、复现
1. MATLAB R2024b 已验证。将当前文件夹切到本 README 所在目录。执行 run05 重新解调两份带通 WAV 并写入 results。执行 verify05 可重跑并核对帧首、错误帧、载荷、PCM 和丢帧处理，重采样验证需要 Signal Processing Toolbox 的 resample。执行 compare05 重做 1,400 帧 AWGN 仿真。命令会更新同名结果。
2. Windows x64，Python 3.11 x64 含 pip。双击 Start_ASR.cmd。首次从随附 wheels 安装到 asr/.packages，不联网、不修改系统 Python 包。播放器异步播放 QPSK 恢复音，控制台打印 partial / final，live/ 保存新转写。只要看和听已录结果，可直接打开 Replay.html。
3. 命令行运行 Start_ASR.cmd check 可静音转写。运行 Start_ASR.cmd test 完成六项计时回放，将覆盖 results/subtitles 中的机器结果和 cer.csv，保留校对稿。回放页和报告记录首次测试快照，不会跟随重跑改写。
4. 处理新的 8 kHz PCM16 单声道 WAV，先运行一次启动器，在本目录执行
   python -B asr/subtitles.py "录音路径.wav" --session NEW001 --play
   请使用安装依赖时的 Python 3.11，若有多版本可将 python 换为 py -3.11。会话编号限英文、数字、下划线和短横线。重复编号会覆盖 live 里的同名结果。
5. 详见 接口说明.txt、测试与错字分析.txt。SHA256SUMS.txt 用于检查初始解压文件，重新运行后结果文件可能改变。

四、边界及下一批输入
现有两个原包均来自 02，未见独立的 04 同步输出。本次从带通 WAV 自行定位，事后用参考 CSV 验证。未接入水听器，不能据此宣称水池、真人对讲、多人声纹或识曲通过。建议下一轮由 04 提供原始单通道 WAV、帧起点、残余频偏和补偿说明，由 02 提供会话总帧数、末帧有效样本数及正式编解码参数，由 01 提供真人十句与逐字稿。
本批 2 bit × 8000 Hz = 16 kb/s。有效速率 BPSK 3.32 kb/s、QPSK 5.72 kb/s，无法持续供给实时播放。请先采用录一段、传一段、播一段的方式。实时字幕演示针对已恢复音频的流式输入。

第三方材料
data/ 下保留 02 两个包的文件和说明。tests/tts0–3.wav 为 Windows Microsoft Huihui Desktop 单独合成的本地测试音，文稿见 tests/references.csv。
本地识别采用 Vosk API 0.3.45 与未修改的 vosk-model-small-cn-0.22。来源 https://alphacephei.com/vosk/models 和 https://pypi.org/project/vosk/0.3.45/ 。Apache 2.0 文本见 asr/Apache-2.0.txt。随附 Windows x64 离线依赖保留原 wheel 元数据及各自许可。
