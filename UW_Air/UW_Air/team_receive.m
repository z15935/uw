function [logFile,linesOut,details] = team_receive(out,sid,sendNow,source,mode,channel,port)
% 在 Windows 使用 06 自带运行时调用 05 转写，按定稿区间发送 PCM、身份及字幕。
arguments
    out (1,1) string
    sid (1,1) string
    sendNow (1,1) logical = false
    source (1,1) string {mustBeMember(source,["speech","custom","original","spectral","pool","air"])} = "speech"
    mode (1,1) string {mustBeMember(mode,["BPSK","QPSK"])} = "QPSK"
    channel (1,1) string {mustBeMember(channel,["direct","single","multi","custom"])} = "direct"
    port (1,1) double {mustBeInteger,mustBePositive} = 18606
end
assert(~isempty(regexp(sid,'^[a-zA-Z0-9_-]{1,70}$','once')) && sid~="demo",'请指定新会话编号');
root = fileparts(mfilename('fullpath'));
addpath(fullfile(root,'UW04'));
if source=="pool" || source=="air"
    folder = out;
    meta = load(fullfile(folder,'analysis.mat'),'mode','voiceShape');
    assert(~isempty(meta.voiceShape),'需要语音接收结果。');
    mode = meta.mode;
    channel = source;
    wav = fullfile(folder,'recovered.wav');
    T = readtable(fullfile(folder,'frames.csv'));
else
    folder = fullfile(out,source);
    stem = fullfile(folder,mode+"_"+channel);
    wav = stem+"_recovered.wav";
    T = readtable(stem+"_frames.csv");
end
assert(all(T.valid==1) || (source=="air" && any(T.valid==1)),'没有完整可用的会话。');
[x,fs] = audioread(wav);
if source=="air" && any(T.valid==0)
    % 丢包补偿仅供本地试听，不把重复的语音用作身份或字幕依据。
    for n=find(T.valid==0).'
        x((n-1)*800+(1:800)) = 0;
    end
    wav = fullfile(folder,'asr_input.wav');
    audiowrite(wav,x,fs);
end
[ok,attr] = fileattrib(wav);
assert(ok && fs==8000);
runtime = fullfile(root,'UW06','runtime','python.exe');
cmd = sprintf('"%s" -B "%s" "%s" %s',runtime,fullfile(root,'team_asr.py'),attr.Name,sid);
[code,msg] = system(cmd);
assert(code==0,'%s',msg);
lines = readlines(fullfile(folder,'subtitles',sid+"_events.jsonl"),'EmptyLineRule','skip','Encoding','UTF-8');
logFile = fullfile(folder,sid+"_06.jsonl");
fid = fopen(logFile,'w','n','UTF-8');
assert(fid>=0);
cleanup = onCleanup(@() fclose(fid));
options = weboptions('MediaType','application/json','CharacterEncoding','UTF-8','Timeout',4);
url = sprintf('http://127.0.0.1:%d/event',port);
count = 0;
linesOut = strings(0,1);
details = {};
for i=1:numel(lines)
    e = jsondecode(lines(i));
    if ~strcmp(e.type,'final')
        continue
    end
    count = count+1;
    uid = sprintf('s%03d',e.segment_id+1);
    start = round(e.start_ms);
    clip = x(round(e.start_ms*fs/1000)+1:min(end,round(e.end_ms*fs/1000)));
    [speaker,detail] = uw04_identity(clip,fs,sid,uid,start);
    if source=="air" && any(T.valid==0 & T.t0_ms<e.end_ms & T.t1_ms>start)
        speaker.speaker = "未知";
        if isfield(speaker,'score'), speaker=rmfield(speaker,'score'); end
        detail.speaker = "待确认";
        detail.confidence = "低";
        detail.reason = "语句包含丢帧";
    end
    detail.endMs = e.end_ms;
    detail.text = string(e.text);
    details{count} = detail;
    linesOut(end+1,1) = sprintf('%.2f s   %s   %s',start/1000,detail.speaker,e.text);
    key = struct('sid',sid,'uid',uid,'start_ms',start);
    for j=1:800:numel(clip)
        packet = key;
        packet.type = 'pcm';
        packet.rate = fs;
        packet.seq = (j-1)/800;
        samples = int16(round(32768*clip(j:min(end,j+799))));
        packet.data = matlab.net.base64encode(typecast(samples,'uint8'));
        publish(packet);
    end
    publish(speaker);
    caption = key;
    caption.type = 'caption';
    caption.text = e.text;
    caption.final = true;
    publish(caption);
end
if count==0 && source=="air"
    for j=1:800:numel(x)
        samples = int16(round(32768*x(j:min(end,j+799))));
        publish(struct('sid',sid,'uid','audio','start_ms',0,'type','pcm','rate',fs, ...
            'seq',(j-1)/800,'data',matlab.net.base64encode(typecast(samples,'uint8'))));
    end
end
fields = struct('mode',mode,'channel',channel,'crcOK',sum(T.valid),'total',height(T),'sentences',count,'threshold',voice_threshold());
publish(struct('type','status','sid',sid,'fields',fields));
fprintf('%d final segments. Log: %s\n',count,logFile);
    function publish(event)
        fprintf(fid,'%s\n',jsonencode(event));
        if sendNow
            webwrite(url,event,options);
        end
    end
end
