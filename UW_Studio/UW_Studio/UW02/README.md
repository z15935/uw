# 成员 02  |  水下语音编码与调制  ·  MATLAB 工程 v2

本版继续使用 UW02 v1 空口协议，更新了 01 输入、03 波形接口及 05 重组参数。Windows MATLAB R2024b 已运行。离线执行，无需连接设备、联网、采集或播放。只将 MATLAB 当前目录切换至含 run02.m 的文件夹，不要递归添加路径，避免同时加载两份同名的 05 解码器。

**本批使用 01 的实际交接文件。** 两段各 1 秒，均为 50 个采集帧，VAD 标出 0 个讲话帧，音量近乎静音。新会话没有混入旧合成语音。静音仍会被编码，调制波形含前导、帧头、载荷和 CRC，所以带通波形有明显幅度。CRC 通过只能说明数据传输正确。声纹、转写、人声清晰度和降噪效果需要新的讲话样本。两种采集模式的原始录音不同，不能当作同一句话的前后对照。

## 先跑一遍

**已有输出可直接交接。** 运行以下命令将更新随包样例的同名输出。新录音请指定另一个保存目录。

```matlab
run02                       % 读两份 8 kHz MAT，生成双模式波形和已知帧
T = verify02();             % 对照 01 原 MAT，跑 03/05 离线测试
P = compare02();            % 对 original 做白噪声仿真并出图
```

## 拿到新录音后

下面三种入口任选一种。首选 01 的完整 MAT。文件在别处时传完整路径。也可只传第一个参数，生成带时间戳的会话目录。

```matlab
r = run02('part01_frames.mat','sessions/take01');
r = run02('UW01_original_to02_8k_pcm.mat','sessions/take02');
r = run02('person01.wav','sessions/take03');   % 8 或 16 kHz 单声道
```

也可在 03 工程路径已加载时传入 `p = m03.prepare_uw02_from01(file,'speech')` 生成的结构体，再调用 `run02(p,'sessions/take04')`。对内存数组用 `run02(struct('x',pcm,'fs',8000),'sessions/take05')`。浮点 PCM 幅度在 ±1 内，int16 除以 32768。传 WAV 时不能携带 VAD 和原采集时间戳。新录音执行 `compare02('sessions/take01')` 生成对应曲线。verify02 专门回归随包基准样例。

给 03、04、05 交接同一个新会话目录及 share04 的共用前导。提醒 05 每次读 session.json。每帧独立编码，载荷长为有效点数的两倍，尾部不传矩阵填充。共享参考答案前，04 可先只取 WAV 和前导盲测。

## 工程导航

| 内容 | 位置 |
|---|---|
| 编码、比特、校验、成形与发射 | uw_adpcm.m、uw_bits.m、uw_crc.m、uw_config.m、uw_tx.m、uw_carrier.m |
| PCM 校验、连续帧与回读 | uw02_input.m、uw02_stream.m、uw_rx.m |
| 01 和 03 的格式样例 | input 下分别保留原始 part01_frames.mat、转换后的 PCM MAT |
| 02 新会话 | sessions/original 与 sessions/spectral。相关路径见 HANDOFF.md |
| 04 同步、正确帧及损坏帧 | share04，协议表见 share04/README.txt |
| 每种模式 100 帧已知比特 | known 下的 MAT 与 WAV。用 known02 重建，pool02 按序号去重统计 |
| 联调数据 | validation.csv 每行代表一个模式和信道条件，Channel03 为 1 表示经过仿真 |
| 性能与星座图 | sessions/original 下的 performance.csv、performance.png、constellations.png |
| 水池记录 | pool_log.csv 为空表，尚未池测 |

## 验证范围

01 原声和谱减各自从 16 kHz 的 PCM 行还原，转换后与 03 提供的浮点样例逐样本一致。verify02 对直连 WAV 和经过 03 仿真的 MAT 分别执行 05 自动同步，随后才与参考起点和发送位比较。03 单径测试使用输入参考 SNR 25 dB、衰减 2 dB、延时 3 ms 即 144 点、增益 1、随机种子 20261230。8 组各 10 帧，逐位正确，05 每组输出 8000 点。MaxDiffVs24bit 对比的是 02 解码参考的 WAV 量化误差，不能代表原始语音与有损解码的误差。

compare02 使用已知帧首、相同帧内均方功率、每个信噪比三轮实带通白噪声仿真。BER 对全部载荷位统计，吞吐量只计有效帧。这里的近静音载荷具有特殊比特分布，换成真人讲话后应重测。当前 1 秒样例的两种波形分别长 4.7702 和 2.7502 秒，含帧间间隔。16 kbit/s 的编码码率高于有效速率，先按分段方式传输。12 kHz 载波待硬件扫频确认。

## 代码来源与版本

+uw02src 基于 03 v1.3 的 PCM 适配函数，改为独立命名空间。interop 下的 03 读文件、信道函数和 UW05_core 来自所提供的 03 工程，保留原逻辑。标为 05交付包.zip 的附件与 01 交付包逐字节相同，因此本次只能核对 03 留存的 05 版本。patch05 单独给出兼容修正，不改原包。详情见 HANDOFF.md。
