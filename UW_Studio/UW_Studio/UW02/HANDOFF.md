# 成员 02 交接单  |  MATLAB 文件联调

**本批只验证格式与链路。** 01 的原声和谱减文件各 1 秒，均未检测到讲话。保留完整静音，没有换入合成语音。两组分别放在 sessions/original 和 sessions/spectral，请勿混用同名文件。新版工程继续用 UW02 v1 空口格式。

## 01 → 02

沿用 16 kHz 单声道 PCM16，result.frames.pcm 每行 320 点、20 ms，按行还原并去除尾部填充。用 frames.vad 和 timestampSec 做旁注，保留全部有效样本。补录清晰讲话后请发 part01_frames.mat，若要对比降噪，请用同一段原声做两种处理。

02 接受 03 的 8 kHz、每块 800 点适配方案。读取 MAT 的浮点 x 和 fs，核对 pcmFrames、blockInfo.valid_samples。每个块最多 100 ms，末帧只发有效点。02 完整工程直接运行 run02('part01_frames.mat','sessions/take01') 即可更新波形。独立交接包提供预生成结果和接收侧示例。

## 02 → 03

每个目录的 BPSK_speech 和 QPSK_speech 均提供 WAV、MAT 两种格式。MAT 里 x/fs 与 txWave/FsWave 等价。可直接用 m03.read_wave 读取任一格式。参数表为 *_parameters.csv，参考位在 reference/*_bits.mat，frameIds 从 0 开始，knownBits{k} 是载荷位，frameBits{k} 是完整帧。

| 项目 | 两次输入共用的设置 |
|---|---|
| 带通实数波形 | 48000 Hz 单声道，24 位 WAV |
| 载波与符号率 | 12000 Hz，4000 Bd，12 点/符号 |
| 成形与间隔 | RRC，滚降 0.35，跨度 10 符号，间隔 2400 点 |
| BPSK | 228970 点，约 4.7702 s |
| QPSK | 132010 点，约 2.7502 s |
| 人声采样率 | 8000 Hz，1 秒，8000 点 |

本批发射文件归一化峰值绝对值均小于 0.356。数字峰值见 session.json，不代表模拟设备电平。reference/input_8k.wav 仅用于事后核对。音乐试验限用 original 模式的用户提供片段，调用 run02(file,out,'music')。相同协议分段传输，文件后缀为 _music，识曲能力待验证。

## 02 → 04

在解压根目录运行。参考起点放在 reference/*_starts.csv，按 MATLAB 从 1 计数。先盲测再查表。

```matlab
addpath('share04')
d = fullfile('sessions','original');
[starts,rawWave,FsWave,score] = read04(fullfile(d,'QPSK_speech.wav'));
plot(score)
```

本批每条波形应有 10 个起点，第一帧从第 1 点开始。BPSK 相邻起点差 23137 点，QPSK 差 13441 点。经过 03 信道后按实际接收坐标交给 05。完整帧表、前导序列和 CRC 参数见 share04/README.txt。

## 02 → 05

随包提供 interop/UW05_core，来自 03 的存档。以下示例接上一步，改用 BPSK 时同步修改文件名与 s.BPSK.modeId。每个文件是独立会话，序号从 0 重启。

```matlab
addpath('interop/UW05_core')
addpath('patch05','-begin')
s = jsondecode(fileread(fullfile(d,'session.json')));
F = uw05_rx(rawWave,FsWave,starts,0);
[x,T,stats] = uw05_audio(F,s.QPSK.modeId,s.frameCount,s.lastSamples);
disp(stats)
audiowrite('recovered_05.wav',x,s.FsSpeech)
```

BPSK 模式号为 0，QPSK 为 1。本批 frameCount=10、lastSamples=800。后续用每次的 session.json，不能沿用旧样例 46/469。即使漏掉尾帧，也按发送端给出的期望长度补偿。时间轴基于恢复后的 8 kHz PCM。两组原始音频及两种模式请分开记录。

**02 的 ADPCM 定义**　每帧开始 q=0、step=0.01。预测值 0.9q。先发负号位 b，再发幅度位 h，绝对残差大于等于步长时 h=1。新 q 为 0.9q+(1−2b)(0.5+h)step，立即限幅至 [−1,1]，再输出并参与下次预测。步长乘以 0.76+0.94h，再限于 [1/32768,0.6]。每点 2 bit。

03 存档里的 05 解码器缺少 q 限幅。用正负满幅阶跃测试，旧版峰值达到 1.220905。patch05/uw05_adpcm.m 已补齐，保留旧文件供复测。在 05 自己的工程中请检查 which uw05_adpcm -all，当前目录同名文件会优先。若已有等价修正则无需替换。02 另测 837 点输入，两种模式都按 800+37 点恢复，末帧只发送 74 个载荷位。

**验收记录**　validation.csv 覆盖两份输入、两种调制和直连或 03 单径仿真两类条件，每组检测及 CRC 通过 10/10。单径设置为延时 3 ms、衰减 2 dB、输入参考信噪比 25 dB。未进行真人声纹、字幕、硬件或水池验收。
