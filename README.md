# 听澜 · 六人语音通信实验

使用 Windows x64 和 MATLAB R2024a。下载并完整解压 [main 分支](https://github.com/z15935/uw/archive/refs/heads/main.zip)。在 MATLAB 切到对应内层目录，不要递归添加两套工程。更换工程前关闭旧窗口。

|场景|当前文件夹|启动命令|操作说明|
|---|---|---|---|
|独立短语音上位机|UW_Host|start_host|[双编码对照、收发和实机接口](UW_Host/README.md)|
|陆地双机|UW_Air/UW_Air|start_air|[双机使用说明](UW_Air/UW_Air/双机使用说明.md)|
|水声仿真和设备文件收发|UW_Studio/UW_Studio|start_team|[启动与验收](UW_Studio/UW_Studio/00_启动与验收.md) · [通信机水池操作](UW_Studio/UW_Studio/03_学长通信机水池操作.md)|

## 让接收端识别说话人

- 组内接收电脑首次安装时，在所需工程目录运行 `unlock_voices`，选择负责人私下提供的 UW_group.key。两个工程分别操作。已有模板不会覆盖。重启界面后即可使用六人库。密钥不要上传或放进仓库。
- 其他下载者可直接用声纹账号管理注册自己的录音，也可运行 `build_voices(uigetdir)` 选文件夹，每人十段，文件名如 成员甲_01.wav 至 成员甲_10.wav，至少两人。前三段注册，接着两段校准，末五段留出。没有模板时显示未知。组内原录音和个人测试历史不公开，历史报告可自行建库生成。
- 两套工程包含相同的加密模板。六人留出测试正确 19/30，10 句待确认，1 句误认。模拟干扰下准确率下降，身份需复核。见 [完成度与交接整改](UW_Studio/UW_Studio/01_六人完成度与交接整改.md)。

## 本地问答模型

[下载 Release 中的 qwen.gguf](https://github.com/z15935/uw/releases/download/v1.0-model/qwen.gguf)，分别放在 UW_Air/UW_Air/UW06/model/ 和 UW_Studio/UW_Studio/UW06/model/，缺目录就新建。仅使用一套时只需放该套。该模型供 06 问答，声纹由 04 独立处理。各目录 MANIFEST.sha256 只列随仓库发布的工程文件。

模型 SHA-256 为 `6a1a2eb6d15622bf3c96857206351ba97e1af16c30d7a74ee38970e434e9407e`。

## 通信机进度

新增的 UW_Host 可独立录音、选择团队 ADPCM 或开源 Codec 2、分包、收发和播放。四秒样例按 480 字节上限分别为 18 包和 1 包。700C 在现有六人库上 30 句均判未知。已验证本机 UDP 回环，实机仍需固件透传支持或协议适配。原始波形方案继续保留在 UW_Studio。

MATLAB 通过波形文件对接厂商上位机。BPSK 已知 100 帧和 QPSK 合成语音 46 帧通过软件回环。请先向设备方确认采样率和接收原始波形导出方式。应用包需厂商编码器。尚未实机下水，当前按分段语音设计。
