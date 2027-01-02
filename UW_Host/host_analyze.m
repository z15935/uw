function [logFile,linesOut,details]=host_analyze(folder,sid,sendNow,root)
% Adapted from UW_Studio team_receive. Count actual UV packets.
assert(isfolder(fullfile(root,'UW04')) && isfile(fullfile(root,'team_asr.py')),'请指定含 team_asr.py 的 UW_Studio 文件夹');
addpath(fullfile(root,'UW04'));
sid=string(sid);
assert(~isempty(regexp(sid,'^[a-zA-Z0-9_-]{1,70}$','once')));
meta=load(fullfile(folder,'receipt.mat'));
mode=meta.mode; channel='host';
T=table(true(meta.count,1),'VariableNames',{'valid'});
wav=fullfile(folder,'recovered.wav');
[x,fs] = audioread(wav);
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
url = 'http://127.0.0.1:18606/event';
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

