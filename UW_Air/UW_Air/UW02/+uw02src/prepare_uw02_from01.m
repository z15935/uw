function prepared=prepare_uw02_from01(file,purpose)
%PREPARE_UW02_FROM01 Explicit PCM conversion proposal for the UW02/UW05 profile.
% No encoder or modulation: agreement and a fresh UW02 TX waveform are needed.
if nargin<2, purpose='speech'; end
assert((ischar(purpose) && isrow(purpose)) || (isstring(purpose) && isscalar(purpose)), ...
    'uw02src:UW01Purpose','purpose must be speech or music.');
purpose=char(purpose);
assert(ismember(purpose,{'speech','music'}),'uw02src:UW01Purpose','purpose must be speech or music.');
audio=uw02src.read_uw01(file);
assert(~strcmp(purpose,'music') || strcmp(audio.meta.processingMode,'original'), ...
    'uw02src:UW01MusicMode','Music requires UW01 original bypass, not spectral subtraction.');
x=uw02src.resample_audio(audio.x,audio.fs,8000);
assert(max(abs(x))<=1,'uw02src:UW01ResamplePeak', ...
    'Resampled PCM exceeds full scale; explicitly resolve gain with 01/02.');
n=numel(x); count=ceil(n/800); lastSamples=n-(count-1)*800;
padding=count*800-n;
pcmFrames=reshape(int16(round([x;zeros(padding,1)]*32768)),800,count).';
blockSamples=800*ones(count,1); blockSamples(end)=lastSamples;
blockInfo=table((0:count-1)',(0:count-1)'*100,blockSamples, ...
    'VariableNames',{'seq','start_ms','valid_samples'});
meta=audio.meta;
meta.kind='UW01_TO02_PCM_CONVERSION_PROPOSAL_NOT_MODULATED';
meta.purpose=purpose; meta.targetSampleRate=8000; meta.targetSamples=n;
meta.targetSeconds=n/8000; meta.targetBlockSamples=800;
meta.targetBlockCount=count; meta.targetLastSamples=lastSamples;
meta.targetPaddingSamples=padding;
meta.durationRoundingSeconds=n/8000-audio.meta.sourceSeconds;
meta.resampler='Base MATLAB windowed-sinc antialias filter; no gain normalization.';
meta.tailPolicy='Only valid_samples enter encoder; trailing matrix padding is not audio.';
meta.vadPolicy='Source VAD retained as side information, never deletes samples.';
meta.requiresUW02Confirmation=true;
prepared=struct('x',x,'fs',8000,'pcmFrames',pcmFrames,'blockInfo',blockInfo, ...
    'sourceVad',audio.vad,'sourceTimestampSec',audio.timestampSec,'meta',meta);
end
