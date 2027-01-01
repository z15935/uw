function [events,session]=recognize_uw05(db,jsonlFile,options)
%RECOGNIZE_UW05 Recognize continuous valid audio spans with UW05 session/time IDs.
if nargin<3, c=m03.defaults; options=c.matcher; end
session=m03.read_uw05(jsonlFile); events=struct([]);
for k=1:numel(session.runs)
    run=session.runs(k);
    id=sprintf('%s_music_%03d',session.sessionId,k);
    event=m03.recognize_recovered(db,run.x,session.fs,id,run.startSeconds,options);
    event.session_id=session.sessionId; event.segment_id=id;
    event.start_ms=run.startSeconds*1000; event.end_ms=run.endSeconds*1000;
    event.source_seqs=run.seqs; event.concealed=false;
    if isempty(events), events=event; else, events(end+1)=event; end %#ok<AGROW> One result per valid span.
end
end
