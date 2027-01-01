function [events,logFile] = run_uw04_06(mode,sendNow,sid,threshold,port)
% 回放 05 已保存的 final 分句。默认只生成 JSONL，联调前须统一编号。
arguments
    mode (1,1) string {mustBeMember(mode,["BPSK","QPSK"])} = "BPSK"
    sendNow (1,1) logical = false
    sid (1,1) string = ""
    threshold (1,1) double = voice_threshold()
    port (1,1) double = 18606
end
root = fileparts(fileparts(mfilename('fullpath')));
folder = fullfile(root,'UW05','results');
sourceSid = "UW05_"+mode;
if sid==""
    sid = sourceSid;
end
[x,fs] = audioread(fullfile(folder,mode+"_recovered.wav"));
source = fullfile(folder,'subtitles',sourceSid+"_events.jsonl");
lines = readlines(source,'Encoding','UTF-8','EmptyLineRule','skip');
events = {};
uids = strings(0,1);
for n = 1:numel(lines)
    row = jsondecode(lines(n));
    if ~strcmp(row.type,'final')
        continue
    end
    assert(strcmp(row.session_id,sourceSid),'字幕会话与音频不一致。');
    first = round(row.start_ms*fs/1000)+1;
    last = round(row.end_ms*fs/1000);
    assert(first>=1 && last<=size(x,1) && first<=last,'字幕超出音频范围。');
    if isfield(row,'uid')
        uid = string(row.uid);
    else
        uid = string(sprintf('s%03d',row.segment_id+1));
    end
    assert(~any(uids==uid),'定稿句子编号重复。');
    uids(end+1,1) = uid;
    events{end+1,1} = uw04_identity(x(first:last,:),fs,sid,uid,row.start_ms,threshold);
end
assert(~isempty(events),'未找到定稿语句。');
fields = struct('speakerStatus','定稿分句处理完成','speakerCountProcessed',numel(events),'speakerThreshold',threshold);
events{end+1,1} = struct('sid',sid,'type',"status",'fields',fields);
out = fullfile(root,'UW04_results','06接口');
if ~isfolder(out)
    mkdir(out);
end
stamp = string(datetime('now','Format','yyyyMMdd_HHmmss_SSS'));
logFile = fullfile(out,mode+"_"+stamp+".jsonl");
fid = fopen(logFile,'w','n','UTF-8');
assert(fid>=0,'无法创建事件文件。');
cleanup = onCleanup(@() fclose(fid));
for n = 1:numel(events)
    fprintf(fid,'%s\n',jsonencode(events{n}));
    disp(jsonencode(events{n}));
end
clear cleanup
if sendNow
    for n = 1:numel(events)
        uw04_send06(events{n},port);
    end
    fprintf('06 accepted %d events.\n',numel(events));
end
end
