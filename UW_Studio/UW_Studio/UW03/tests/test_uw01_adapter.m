function report=test_uw01_adapter
%TEST_UW01_ADAPTER Real supplied frames plus nonmusical signal fixtures.
root=fileparts(fileparts(mfilename('fullpath'))); addpath(root);
out=fullfile(root,'results','uw01_adapter_test'); if ~isfolder(out), mkdir(out); end
base=fullfile(root,'integration_inputs','UW01_capture','运行结果');
original=fullfile(base,'原声模式','part01_frames.mat');
spectral=fullfile(base,'谱减模式','part01_frames.mat');
a=m03.read_uw01(original); assert(numel(a.x)==16000 && ~any(a.vad));
p=m03.prepare_uw02_from01(original,'music');
assert(p.fs==8000 && numel(p.x)==8000 && isequal(size(p.pcmFrames),[10 800]));
assert(p.meta.targetLastSamples==800 && p.meta.targetPaddingSamples==0);
assertError(@()m03.prepare_uw02_from01(spectral,'music'),'m03:UW01MusicMode');
assertError(@()m03.read_wave(original),'m03:WaveContract');
% Verify row-major reconstruction, signed PCM scale and silent-frame retention.
rngBefore=rng; restore=onCleanup(@()rng(rngBefore)); rng(1701,'twister');
s=load(original,'result'); result=s.result;
x=.02*randn(16001,1); x(3201:6400)=0;
result=withSamples(result,x);
file=fullfile(out,'nonmusical_rows.mat'); save(file,'result','-v7');
a=m03.read_uw01(file);
assert(isequal(a.x,double(int16(round(x*32767)))/32768));
assert(all(a.x(3201:6400)==0) && numel(a.x)==16001);
p=m03.prepare_uw02_from01(file,'speech');
assert(numel(p.x)==8001 && height(p.blockInfo)==11 && p.meta.targetLastSamples==1);
assert(p.blockInfo.start_ms(end)==1000 && p.blockInfo.valid_samples(end)==1);
assert(all(p.pcmFrames(end,2:end)==0) && ~any(p.sourceVad));
assert(p.meta.durationRoundingSeconds<=1/8000);
% A 6 kHz engineering tone must be attenuated before downsampling to 8 kHz.
t=(0:15999)'/16000;
result=withSamples(result,.1*sin(2*pi*2000*t)); save(file,'result','-v7');
low=m03.prepare_uw02_from01(file,'speech');
result=withSamples(result,.1*sin(2*pi*6000*t)); save(file,'result','-v7');
high=m03.prepare_uw02_from01(file,'speech');
ratio=norm(high.x(201:end-200))/norm(low.x(201:end-200));
assert(ratio<.02,'m03:UW01Alias','Downsampling alias rejection is too weak.');
result.frames.timestampSec(2)=.03; save(file,'result','-v7');
assertError(@()m03.read_uw01(file),'m03:UW01Timeline');
result.frames.timestampSec(2)=.02; result.frames.pcm(1,2)=int16(12345);
save(file,'result','-v7'); assertError(@()m03.read_uw01(file),'m03:UW01PCM');
report=struct('passed',true,'matlabVersion',version,'sourceRowOrderVerified',true, ...
    'silencePreserved',true,'tailSamplesVerified',true,'musicBypassRequired',true, ...
    'aliasAmplitudeRatio',ratio,'microphoneOpened',false, ...
    'denoisingEffectivenessValidated',false,'newTXWaveformGenerated',false);
m03.write_json(fullfile(out,'uw01_adapter_report.json'),report);
disp('PASS: UW01 rows / silence / tail / antialias / music bypass / malformed input.');
end
function r=withSamples(r,x)
r.raw=x; r.processed=x; r.denoised=x; r.processingMode='original';
count=ceil(numel(x)/320); pad=[x;zeros(count*320-numel(x),1)];
r.frames.pcm=reshape(int16(round(pad*32767)),320,count).';
r.frames.vad=false(count,1); r.frames.timestampSec=(0:count-1)'*.02;
end
function assertError(action,identifier)
try
    action(); error('m03:ExpectedError','Expected %s.',identifier);
catch problem
    assert(strcmp(problem.identifier,identifier),'Unexpected %s: %s',problem.identifier,problem.message);
end
end
