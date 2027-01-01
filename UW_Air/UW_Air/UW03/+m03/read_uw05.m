function session=read_uw05(jsonlFile)
%READ_UW05 Parse UW05 audio events without joining across loss or missing blocks.
% start_ms/end_ms use decoded PCM time, not passband-waveform time.
lines=readlines(jsonlFile,'Encoding','UTF-8'); lines=lines(strlength(strtrim(lines))>0);
assert(~isempty(lines),'m03:UW05Events','The JSONL file is empty.');
proto=struct('seq',0,'offset',0,'samples',0,'startSeconds',0,'endSeconds',0, ...
    'concealed',false,'status','','file','','x',[]);
chunks=repmat(proto,numel(lines),1); sessionId=''; fs=[]; previousFile='';
audio=[]; currentFs=[];
for k=1:numel(lines)
    e=jsondecode(char(lines(k)));
    required={'session_id','type','seq','start_ms','end_ms','file','sample_rate', ...
        'offset_samples','samples','concealed','status'};
    assert(all(isfield(e,required)) && strcmp(e.type,'audio'), ...
        'm03:UW05Events','Every line must be a UW05 audio event.');
    validateattributes(e.seq,{'numeric'},{'scalar','integer','finite','>=',0});
    validateattributes(e.offset_samples,{'numeric'},{'scalar','integer','finite','>=',0});
    validateattributes(e.samples,{'numeric'},{'scalar','integer','finite','>=',1});
    validateattributes(e.sample_rate,{'numeric'},{'scalar','integer','>=',1000,'<=',384000});
    validateattributes(e.start_ms,{'numeric'},{'scalar','real','finite','>=',0});
    validateattributes(e.end_ms,{'numeric'},{'scalar','real','finite','>',e.start_ms});
    assert(isscalar(e.concealed) && (islogical(e.concealed) || ...
        (isnumeric(e.concealed) && ismember(e.concealed,[0 1]))), ...
        'm03:UW05Events','concealed must be a boolean.');
    if k==1, sessionId=char(e.session_id); fs=e.sample_rate; end
    assert(strcmp(e.session_id,sessionId) && e.sample_rate==fs, ...
        'm03:UW05Events','Use one session and sample rate per input JSONL.');
    assert(abs(e.start_ms-e.offset_samples/fs*1000)<501/fs && ...
        abs(e.end_ms-(e.offset_samples+e.samples)/fs*1000)<501/fs, ...
        'm03:UW05Timeline','Event timestamps do not match PCM offsets.');
    file=char(e.file);
    if ~java.io.File(file).isAbsolute(), file=fullfile(fileparts(jsonlFile),file); end
    if ~strcmp(file,previousFile)
        [audio,currentFs]=m03.read_wave(file); previousFile=file;
    end
    assert(currentFs==fs && e.offset_samples+e.samples<=numel(audio), ...
        'm03:UW05Range','Event range/sample rate does not match its WAV.');
    range=e.offset_samples+(1:e.samples);
    chunks(k)=struct('seq',e.seq,'offset',e.offset_samples,'samples',e.samples, ...
        'startSeconds',e.offset_samples/fs,'endSeconds',(e.offset_samples+e.samples)/fs, ...
        'concealed',logical(e.concealed),'status',char(e.status),'file',file,'x',audio(range));
end
[~,order]=sort([chunks.offset]); chunks=chunks(order);
assert(numel(unique([chunks.seq]))==numel(chunks),'m03:UW05Events','Duplicate event sequence.');
if numel(chunks)>1
    assert(all(diff([chunks.seq])>0),'m03:UW05Events','Sequence and PCM time order disagree.');
    assert(all([chunks(2:end).offset]>=[chunks(1:end-1).offset]+[chunks(1:end-1).samples]), ...
        'm03:UW05Events','Audio event ranges overlap.');
end
runs=struct('x',{},'startSeconds',{},'endSeconds',{},'seqs',{});
previousGood=false;
for k=1:numel(chunks)
    chunk=chunks(k); good=~chunk.concealed && strcmp(chunk.status,'ok');
    if ~good, previousGood=false; continue; end
    adjacent=k>1 && chunk.offset==chunks(k-1).offset+chunks(k-1).samples && ...
        chunk.seq==chunks(k-1).seq+1;
    if previousGood && adjacent
        runs(end).x=[runs(end).x;chunk.x];
        runs(end).endSeconds=chunk.endSeconds;
        runs(end).seqs(end+1)=chunk.seq;
    else
        runs(end+1)=struct('x',chunk.x,'startSeconds',chunk.startSeconds, ...
            'endSeconds',chunk.endSeconds,'seqs',chunk.seq); %#ok<AGROW> One entry per uninterrupted span.
    end
    previousGood=true;
end
session=struct('sessionId',sessionId,'fs',fs,'chunks',chunks,'runs',runs, ...
    'events',numel(chunks),'concealedBlocks',nnz([chunks.concealed]), ...
    'goodSamples',sum([runs.endSeconds]-[runs.startSeconds])*fs, ...
    'timelineSeconds',max([chunks.endSeconds]),'source',char(jsonlFile));
end
