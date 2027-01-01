第 2 人 → 第 4 人、第 5 人  |  水下语音通信  v1  |  离线样例

01  先读文件，保存原始波形

解压后在 MATLAB 中将当前文件夹切到 read04.m 所在目录，运行

    [starts,rawWave,FsWave,score] = read04('mixed.wav');
    plot(score); grid on
    xlabel('Frame start (sample)'); ylabel('Normalized correlation')

默认生成 raw_日期时间.mat，记录 rawWave、FsWave、FsSpeech、sourceFile。
先保存再做相关。给定样例是发端数字波形，来源不是真实水听器。
若指定第二个参数作为保存路径，请使用新文件名。相同路径会覆盖。

    read04('BPSK_good.mat')
    read04('QPSK_good.wav')
    S = load('BPSK_good.mat');
    p = S.preambleWave;   % 756×1，带通相关模板
    x = S.txWave;         % 4609×1，完整带通实数帧

单帧 good、bad 的起点均为第 1 点。mixed.wav 依次为 BPSK、QPSK，帧号均为 0。
预期 starts = [4808;11817]，包含开头 4807 点静默。混合文件专用于定位。
单帧的 MAT 和 WAV 指同一次发射，WAV 为单声道 24 bit PCM。
要测盲同步请只读取 WAV 和 preamble.mat，计算后再看 mixed.mat 的 frameStart。

02  通用参数与前导

FsWave = 48000 Hz    发端和第 4 人同步、滤波、定位、计算时间使用这个值
FsSpeech = 8000 Hz   第 5 人解压后的单声道语音采样率
fc = 12000 Hz        Rs = 4000 Bd        sps = 12 点/符号
根升余弦 β = 0.35，跨度 10 符号，121 抽头，系数在 cfg.rrc。
这组频率用于首轮软件联调。设备扫频后统一修改，再由第 2 人生成新模板。
单帧从第一个成形样点开始，时间 t = (样点编号 - 1) / FsWave 秒。
preamble_bits.csv 为一列 63 bit，顺序如下
111111000001000011000101001111010001110010010110111011001101010
preamble.mat 包含 preambleBits、preambleWave 和参数。两种模式共用同一模板。
模板取前 63×12 点，避开帧头脉冲。每帧调整了增益，请用归一化相关。
read04 的 valid 相关峰下标直接等于帧首，不再减模板长度或群时延。
若改用 xcorr(x,p)，从对应的 lag 加 1 得到 MATLAB 下标。预滤波须另补偿延时。
演示阈值 0.88 仅用于无噪声文件，实测需校准并处理频偏、相位、定时和多径。

03  协议表，位序从 1 开始，多位字段高位先发

字段       比特位置         长度       发送方式及含义
前导       1–63             63         固定 BPSK，见上
模式       64–71             8         固定 BPSK，0 为 BPSK，1 为 QPSK
帧序号     72–87            16         固定 BPSK，从 0 开始
载荷长度   88–103           16         固定 BPSK，N 为比特数，正偶数
载荷       104 至 103+N      N         按模式调制
CRC        104+N 至 119+N   16         按模式调制，覆盖模式到载荷，不含前导

CRC-16/CCITT-FALSE，初值 FFFF，多项式 1021，不反射，末异或 0000，无额外补位。
按位计算，高位先发。ASCII 123456789 对应 29B1。
BPSK 的 0→+1、1→−1。QPSK 每两位分别控制 I 和 Q，用 (I+jQ)/√2。
实带通用 I cos(2πfc t) − Q sin(2πfc t)。每帧独立起相，帧内连续。
滤波尾完整保留，发端群延时 60 点。收端下变频后做完整匹配卷积，
第一个前导符号判决点在相对第 121 点，此后每 12 点取一个符号。
先读 103 个 BPSK 符号。后续 BPSK 读 N+16 个符号，QPSK 读 (N+16)/2 个。
若总符号数为 M，波形长度为 (M−1)×12+121 点。多帧间隔 2400 点静默。

04  已知答案和交接

good 单帧同用 256 bit 已知载荷，两种模式帧长分别为 4609 和 2977 点。
bad 在生成 CRC 后翻转第 104 位，保留原 CRC。预期仍能同步，校验不通过。
单帧 MAT 的 frameBits、payloadBits 是实际发出的位，expectedCRC 是预期结果。
第 4 人交给第 5 人时请说明帧首所指的原始采样点、FsWave、频偏估计和是否已补偿。
第 5 人用完整版 uw_rx 对齐后判决。good 是已知数据。新波形在 sessions/original 与 sessions/spectral 下，
每次随同目录 session.json 交接。两组仅用于近静音格式测试。切勿把带通文件当作人声播放。
