function [x,info,side]=uw02_input(input,purpose)
% Accept a UW01 result MAT, m03 prepared struct / MAT, WAV, or struct(x,fs).
if nargin<2, purpose='speech'; end
assert(ismember(string(purpose),["speech","music"]));
side=struct('vad',[],'timeSec',[]);
info=struct('source','memory','processingMode','unspecified','purpose',char(purpose));
if isstruct(input)
    a=input;
else
    [~,n,e]=fileparts(input);
    info.source=char(strcat(n,e));
    if strcmpi(e,'.wav')
        [a.x,a.fs]=audioread(input);
    else
        vars=whos('-file',input);
        if any(strcmp({vars.name},'result'))
            a=uw02src.prepare_uw02_from01(input,purpose);
        else
            a=load(input);
        end
    end
end
assert(isscalar(a) && ~isfield(a,'txWave') && ~isfield(a,'rawWave'), ...
    'Select microphone PCM, not a carrier waveform.');
if isfield(a,'meta') && isfield(a.meta,'processingMode')
    info.processingMode=a.meta.processingMode;
end
if strcmp(purpose,'music')
    assert(strcmp(info.processingMode,'original'),'Music requires original-mode input from 01.');
end
if isfield(a,'sourceVad'), side.vad=a.sourceVad(:); end
if isfield(a,'sourceTimestampSec'), side.timeSec=a.sourceTimestampSec(:); end
if ~isempty(side.vad), assert(numel(side.timeSec)==numel(side.vad)); end
assert(isfield(a,'fs') && isscalar(a.fs) && ismember(a.fs,[8000 16000]), ...
    'Use 8 kHz or 16 kHz mono PCM.');
info.inputHz=a.fs;
if isfield(a,'meta') && isfield(a.meta,'sourceSampleRate'), info.inputHz=a.meta.sourceSampleRate; end
if isfield(a,'pcmFrames')
    P=a.pcmFrames;
    assert(a.fs==8000 && isa(P,'int16') && size(P,2)==800 && size(P,1)>0);
    b=a.blockInfo; n=size(P,1); valid=double(b.valid_samples(:));
    assert(isequal(double(b.seq(:)),(0:n-1)') && isequal(double(b.start_ms(:)),(0:n-1)'*100));
    assert(numel(valid)==n && all(valid(1:end-1)==800) && valid(end)>=1 && ...
        valid(end)<=800 && valid(end)==fix(valid(end)),'Invalid tail length');
    flat=reshape(P.',[],1);
    assert(all(flat(sum(valid)+1:end)==0),'Expected zero padding');
    if isfield(a,'x')
        assert(isvector(a.x) && isfloat(a.x) && numel(a.x)==sum(valid));
        x=double(a.x(:));
        assert(isequal(int16(round(32768*x)),flat(1:numel(x))),'PCM and x disagree');
    else
        x=double(flat(1:sum(valid)))/32768;
    end
else
    assert(isfield(a,'x') && isvector(a.x) && (isfloat(a.x) || isa(a.x,'int16')));
    x=double(a.x(:));
    if isa(a.x,'int16'), x=x/32768; end
    if a.fs==16000, x=uw02src.resample_audio(x,16000,8000); end
end
assert(~isempty(x) && isreal(x) && all(isfinite(x)) && max(abs(x))<=1,'Invalid PCM level or samples');
info.inputPeak=max(abs(x));
info.inputRms=sqrt(mean(x.^2));
info.vadFrames=numel(side.vad);
info.speechFrames=nnz(side.vad);
info.formatOnly=info.inputPeak<.001 || (info.vadFrames>0 && info.speechFrames==0 && strcmp(purpose,'speech'));
if info.formatOnly
    fprintf('FORMAT TEST: low level or no speech detected. No gain or trimming applied.\n');
end
end
