function [event,detail] = uw04_identity(x,fs,sid,uid,start_ms,threshold)
% 传入 05 的一句恢复语音及其原始会话、句号和时间。返回 06 接口对象。
if nargin<6
    threshold = voice_threshold;
end
validateattributes(start_ms,{'numeric'},{'integer','scalar','nonnegative','finite'});
validateattributes(threshold,{'numeric'},{'scalar','>=',0,'<=',1});
sid = string(sid);
uid = string(uid);
assert(isscalar(sid) && isscalar(uid) && strlength(strtrim(sid))>0 ...
    && strlength(strtrim(uid))>0 && sid~="demo",'请使用 05 提供的有效会话和句子编号。');
event = struct('sid',sid,'uid',uid,'start_ms',double(start_ms), ...
    'type',"speaker",'speaker',"未知");
detail = struct('speaker',"未知",'threshold',threshold,'names',strings(0,1), ...
    'scores',zeros(0,1),'reason',"声纹库为空",'startMs',start_ms, ...
    'confidence',"无法评分",'rule',voice_rule(threshold),'gap',NaN);
if isvector(x)
    x = x(:);
end
feature = speaker_features(x,fs);
database = fullfile(fileparts(mfilename('fullpath')),'speaker_templates.mat');
if isempty(feature)
    detail.reason = "有效语音不足，无法评分";
    return
end
if ~isfile(database)
    return
end
S = load(database,'users');
[index,score,scores,decision] = speaker_match(feature,{S.users.features},detail.rule);
if isempty(scores), return; end
detail.names = string({S.users.name})';
detail.scores = min(1,max(-1,scores));
detail.reason = decision.reason;
detail.confidence = decision.confidence;
detail.gap = decision.gap;
if decision.pending
    detail.speaker = "待确认";
end
if isfinite(score)
    event.score = min(1,max(-1,score));
end
if index>0
    event.speaker = string(S.users(index).name);
    detail.speaker = event.speaker;
end
end
