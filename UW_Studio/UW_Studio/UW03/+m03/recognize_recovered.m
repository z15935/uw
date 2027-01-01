function event = recognize_recovered(db,x,fs,segmentId,startSeconds,options)
%RECOGNIZE_RECOVERED Integration API: member 05 audio -> member 06 event.
if nargin<6, c=m03.defaults; options=c.matcher; end
result=m03.match_audio(db,x,fs,options);
event=struct('type','music_recognition','segmentId',segmentId, ...
    'startSeconds',startSeconds,'endSeconds',startSeconds+numel(x)/fs, ...
    'inputSource','member05_recovered_audio','result',result);
end
