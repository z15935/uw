function result = match_audio(db,x,fs,opt)
%MATCH_AUDIO Consistent time-offset votes and configurable unknown rejection.
% Score is anchor coverage, not a probability. Calibrate thresholds on held-out audio.
if nargin<4, c=m03.defaults; opt=c.matcher; end
timer=tic; fp=m03.fingerprint(x,fs,db.parameters);
result=struct('recognized',false,'title','未知曲目','artist','', ...
    'trackId',0,'candidateTitle','','score',0,'votes',0,'anchors',0, ...
    'margin',0,'offsetSeconds',NaN,'querySeconds',fp.durationSeconds, ...
    'elapsedSeconds',0,'reason','insufficient_fingerprints','ranking',[]);
if fp.durationSeconds<opt.minSeconds || isempty(fp.hash)
    result.elapsedSeconds=toc(timer); return;
end
matchesTrack=zeros(0,1); offsets=zeros(0,1); queryAnchor=zeros(0,1);
for k=1:numel(fp.hash)
    range=equal_range(db.hash,fp.hash(k));
    if isempty(range) || numel(range)>opt.maxMatchesPerHash, continue; end
    matchesTrack=[matchesTrack;double(db.track(range))]; %#ok<AGROW>
    offsets=[offsets;db.anchor(range)-fp.anchor(k)]; %#ok<AGROW>
    queryAnchor=[queryAnchor;repmat(fp.anchor(k),numel(range),1)]; %#ok<AGROW>
end
if isempty(matchesTrack), result.reason='no_matching_hashes'; result.elapsedSeconds=toc(timer); return; end
votes=zeros(numel(db.tracks),1); anchors=votes; center=votes;
for id=1:numel(db.tracks)
    idx=find(matchesTrack==id);
    if isempty(idx), continue; end
    d=offsets(idx); minimum=min(d); counts=accumarray(d-minimum+1,1);
    smooth=conv(counts,ones(2*opt.offsetToleranceFrames+1,1),'same');
    [~,at]=max(smooth); center(id)=minimum+at-1;
    aligned=idx(abs(d-center(id))<=opt.offsetToleranceFrames);
    votes(id)=numel(aligned); anchors(id)=numel(unique(queryAnchor(aligned)));
end
[sortedVotes,order]=sort(votes,'descend'); best=order(1);
runner=0; if numel(sortedVotes)>1, runner=sortedVotes(2); end
coverage=anchors(best)/max(1,numel(unique(fp.anchor)));
margin=votes(best)/max(1,runner);
result.candidateTitle=db.tracks(best).title;
result.score=coverage; result.votes=votes(best); result.anchors=anchors(best);
result.margin=margin;
result.offsetSeconds=center(best)*fp.frameSeconds;
result.ranking=struct('trackId',num2cell(order), ...
    'votes',num2cell(votes(order)),'anchors',num2cell(anchors(order)));
result.recognized=votes(best)>=opt.minVotes && anchors(best)>=opt.minAnchors && ...
    coverage>=opt.minCoverage && margin>=opt.minMargin;
if result.recognized
    result.title=db.tracks(best).title; result.artist=db.tracks(best).artist;
    result.trackId=best; result.reason='accepted';
else
    result.reason='below_vote_coverage_or_margin_threshold';
end
result.elapsedSeconds=toc(timer);
end
function indices=equal_range(sorted,value)
n=numel(sorted); lo=1; hi=n+1;
while lo<hi
    mid=floor((lo+hi)/2);
    if mid<=n && sorted(mid)<value, lo=mid+1; else, hi=mid; end
end
first=lo; hi=n+1;
while lo<hi
    mid=floor((lo+hi)/2);
    if mid<=n && sorted(mid)<=value, lo=mid+1; else, hi=mid; end
end
indices=(first:lo-1)';
end
