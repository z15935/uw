function session = studio_run(file,mode,channel,processing,sendNow,params,progress)
% 单次会话采用同一编号贯穿采集、调制、信道、接收、恢复与接收台。
arguments
    file (1,1) string
    mode (1,1) string {mustBeMember(mode,["BPSK","QPSK"])} = "QPSK"
    channel (1,1) string {mustBeMember(channel,["direct","single","multi","custom"])} = "single"
    processing (1,1) string {mustBeMember(processing,["original","spectral","neural","music"])} = "original"
    sendNow (1,1) logical = false
    params struct = struct()
    progress function_handle = @disp
end
root = studio_setup;
sid = "RX"+string(datetime('now','Format','yyyyMMdd_HHmmss_SSS'));
out = fullfile(root,'sessions',sid);
assert(~isfolder(out),'会话已存在。');
mkdir(out);
progress("01 采集、分帧与活动检测");
samples = studio_read(file,16000);
assert(numel(samples)>=8000,'请选择至少半秒的录音。');
purpose = "speech";
if processing=="music"
    processing = "original";
    purpose = "music";
end
capture = part01_capture_demo(numel(samples)/16000,char(out),char(processing),samples);
selection = struct('out',out,'mode',mode,'channel',channel,'purpose',purpose,'params',params);
save(fullfile(out,'settings.mat'),'sid','selection','processing');
progress("02 编码调制  →  03 信道  →  04 盲同步  →  05 解码");
T = run_team(fullfile(out,'part01_frames.mat'),selection);
stem = fullfile(out,'custom',mode+"_"+channel);
wav = stem+"_recovered.wav";
[x,fs] = audioread(wav);
session = struct('sid',sid,'folder',out,'wav',wav,'summary',T,'stem',stem, ...
    'vad',nnz(capture.frames.vad),'lines',strings(0,1),'sent',false);
session.details = {};
save(fullfile(out,'session.mat'),'session');
progress("分析恢复音频与接收状态");
if T.lost>0
    session.lines = "丢帧 "+T.lost+"，已保存补偿音频。暂停身份和字幕回传以免误认。";
elseif purpose=="music"
    bank = fullfile(root,'private','music.mat');
    if isfile(bank)
        lib = load(bank,'db');
        match = m03.recognize_recovered(lib.db,x,fs,sid,0);
        session.lines = string(match.result.title)+"  匹配分 "+match.result.score;
        save(fullfile(out,'music_result.mat'),'match');
    else
        session.lines = "尚未导入授权曲库。";
    end
    if sendNow
        fields = struct('music',session.lines,'mode',mode,'crcOK',T.crcOK);
        uw04_send06(struct('sid',sid,'type','status','fields',fields));
        session.sent = true;
    end
else
    [~,session.lines,session.details] = team_receive(out,sid,sendNow,'custom',mode,channel);
    session.sent = sendNow;
    if isempty(session.lines)
        session.lines = "没有定稿字幕。请检查输入电平及语音内容。";
    end
end
save(fullfile(out,'session.mat'),'session');
progress("会话已保存  "+sid);
end
