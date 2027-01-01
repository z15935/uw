第 2 人给 04 和 05 的语音联调样例
BPSK_speech.wav 和 QPSK_speech.wav 是同一句话的 48 kHz 带通波形，按原采样率同步，不要当作人声播放。
沿用上次联调包的 preamble.mat 和 read04.m。两种模式各 46 帧，序号 0 到 45。先盲测，再用 reference/frame_starts.csv 核对 MATLAB 起点，第一点编号为 1。
input_8k.wav 是送入 ADPCM 编码器的 8 kHz 单声道语音参考。05 解码后用 8000 Hz 播放，按此文件比较。
demo.wav 是重采样前 22050 Hz 的 Windows 合成语音原文件。两份语音均为合成示例，仅供流程测试。真人声纹注册和验证需另用经本人同意的独立真人录音。
