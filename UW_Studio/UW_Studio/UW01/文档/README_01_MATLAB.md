# 01 语音采集与降噪（MATLAB）

## 运行

在 MATLAB 中把 `outputs` 目录设为当前目录，然后运行：

```matlab
result = part01_capture_demo(8);                  % 默认使用谱减降噪
result = part01_capture_demo(8, [], 'original'); % 原声旁路
```

程序默认录音 8 秒。请在录音开始后的前 0.5 秒保持安静，供谱减降噪估计环境噪声；之后读一段短句。程序使用默认麦克风，采样格式为 16 kHz、单声道、16-bit PCM。结果写到 `outputs/part01_results/`。

## 给 02 的接口

`result.frames.pcm`：每行一个 20 ms 的 `int16` PCM 帧，在 16 kHz 下每帧 320 个样本。第三个参数可选 `'original'` 或 `'spectral'`，选择原声旁路或谱减结果作为交给 02 的音频。

`result.frames.vad`：对应帧的讲话标记。静音帧仍保留在 PCM 序列中，VAD 只作标记，避免通信层误删句首、句尾或停顿。

`result.frames.timestampSec`：每帧起始时间（秒）。

`result.sampleRate`、`result.frames.frameSamples`：采样率和帧长参数。

02 可用以下代码读取：

```matlab
loaded = load('part01_results/part01_frames.mat');
pcmFrames = loaded.result.frames.pcm;
speechFlags = loaded.result.frames.vad;
```

## 输出文件

- `part01_raw.wav`：原始录音
- `part01_denoised.wav`：谱减后的录音
- `part01_frames.mat`：供 02 接入的帧、VAD 和时间戳
- `part01_waveforms_vad.png`：原声、处理后波形和 VAD 图

该实现不依赖额外工具箱，但录音需要 MATLAB 支持 `audiorecorder` 的音频设备。神经网络降噪档需要你们选定并提供模型，当前程序提供原声和谱减两档。首次联调时请和 02 确认采样率与帧长；若整组协议不同，统一修改本文件中的参数。
