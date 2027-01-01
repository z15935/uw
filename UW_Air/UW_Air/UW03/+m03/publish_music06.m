function [reply,message]=publish_music06(event,sid,options)
%PUBLISH_MUSIC06 Publish music outcome as documented UW06 status fields.
% UW06 does not document a music event type; do not submit caption/speaker.
if nargin<3, c=m03.defaults; options=c.receiver06; end
assert(isscalar(event) && isfield(event,'result'),'m03:UW06Music','Expected one music event.');
r=event.result;
title='未知曲目';
if r.recognized, title=char(r.title); end
fields=containers.Map('KeyType','char','ValueType','any');
fields('来源')='03：05恢复音频的本地识曲';
fields('识曲结果')=title;
fields('识曲判定')=logical(r.recognized);
fields('识曲分数')=r.score;
fields('识曲一致投票')=r.votes;
fields('识曲片段')=char(string(event.segmentId));
fields('识曲起点毫秒')=event.startSeconds*1000;
fields('识曲终点毫秒')=event.endSeconds*1000;
fields('识曲算法耗时秒')=r.elapsedSeconds;
if isfield(event,'session_id'), fields('05原会话')=char(event.session_id); end
[reply,request]=m03.uw06_http('status',sid,fields,options);
message=struct('sid',char(sid),'type','status','fields',fields,'request',request);
end
