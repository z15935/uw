function [s,status] = ingest_packet(s,p)
%INGEST_PACKET Reassemble by offsets; support reordering, detect gaps/overlap.
if isempty(s)
    s=struct('session',p.session,'fs',p.fs,'totalSamples',p.totalSamples, ...
        'count',p.count,'x',nan(p.totalSamples,1), ...
        'received',false(p.totalSamples,1),'seen',false(p.count,1), ...
        'offsets',nan(p.count,1),'lengths',nan(p.count,1),'complete',false);
end
if p.session~=s.session, status='other_session'; return; end
assert(p.fs==s.fs && p.totalSamples==s.totalSamples && p.count==s.count, ...
    'm03:Packet','Inconsistent session metadata.');
range=p.offset+(1:p.payloadSamples);
if s.seen(p.index)
    assert(s.offsets(p.index)==p.offset && s.lengths(p.index)==p.payloadSamples && ...
        isequal(s.x(range),p.samples),'m03:Packet','Conflicting duplicate packet.');
    status='duplicate'; return;
end
assert(~any(s.received(range)),'m03:Packet','Overlapping packet sample ranges.');
s.x(range)=p.samples; s.received(range)=true; s.seen(p.index)=true;
s.offsets(p.index)=p.offset; s.lengths(p.index)=p.payloadSamples;
s.complete=all(s.seen) && all(s.received);
status='accepted';
end
