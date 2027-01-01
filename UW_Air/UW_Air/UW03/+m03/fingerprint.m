function fp = fingerprint(x,fs,p)
%FINGERPRINT Spectral local maxima -> pairs (f1,f2,delta_t).
% No melody reconstruction; works only from supplied audio samples.
x=m03.validate_wave(x,fs);
x=m03.resample_audio(x,fs,p.sampleRate); x=x-mean(x);
duration=numel(x)/p.sampleRate;
fp=struct('hash',zeros(0,1,'uint32'),'anchor',zeros(0,1), ...
    'peaks',zeros(0,2),'durationSeconds',duration,'frameSeconds',p.hop/p.sampleRate);
if numel(x)<p.window || sqrt(mean(x.^2))<1e-7, return; end
x=x/max(abs(x));
frames=1+floor((numel(x)-p.window)/p.hop);
window=.5-.5*cos(2*pi*(0:p.window-1)'/(p.window-1));
S=zeros(p.nfft/2+1,frames);
for k=1:frames
    range=(k-1)*p.hop+(1:p.window);
    spectrum=fft(x(range).*window,p.nfft);
    S(:,k)=20*log10(abs(spectrum(1:p.nfft/2+1))+1e-10);
end
low=max(2,ceil(p.minHz*p.nfft/p.sampleRate)+1);
high=min(size(S,1)-1,floor(p.maxHz*p.nfft/p.sampleRate)+1);
threshold=max(S(low:high,:),[],'all')-p.dynamicRangeDb;
peakTime=zeros(frames*p.peaksPerFrame,1);
peakFrequency=peakTime; used=0;
for t=1:frames
    column=S(:,t);
    candidates=find(column(2:end-1)>column(1:end-2) & ...
        column(2:end-1)>=column(3:end))+1;
    candidates=candidates(candidates>=low & candidates<=high & column(candidates)>threshold);
    [~,order]=sort(column(candidates),'descend'); candidates=candidates(order);
    selected=[];
    for f=reshape(candidates,1,[])
        if any(abs(selected-f)<=p.frequencyRadius), continue; end
        region=S(max(low,f-p.frequencyRadius):min(high,f+p.frequencyRadius), ...
            max(1,t-p.timeRadius):min(frames,t+p.timeRadius));
        if column(f)<max(region,[],'all'), continue; end
        selected(end+1)=f; %#ok<AGROW>
        used=used+1; peakTime(used)=t-1; peakFrequency(used)=f-1;
        if numel(selected)>=p.peaksPerFrame, break; end
    end
end
peakTime=peakTime(1:used); peakFrequency=peakFrequency(1:used);
fp.peaks=[peakTime peakFrequency];
hash=zeros(used*p.fanout,1,'uint32'); anchor=zeros(used*p.fanout,1); n=0;
for a=1:used
    dt=peakTime-peakTime(a);
    targets=find(dt>=p.minDeltaFrames & dt<=p.maxDeltaFrames);
    if isempty(targets), continue; end
    % A small deterministic fanout keeps database size and matching bounded.
    targets=targets(1:min(p.fanout,numel(targets)));
    f1=round(peakFrequency(a)/p.frequencyQuant);
    for b=reshape(targets,1,[])
        f2=round(peakFrequency(b)/p.frequencyQuant);
        d=round((peakTime(b)-peakTime(a))/p.deltaQuant);
        n=n+1; hash(n)=uint32(f1*2^18+f2*2^8+d); anchor(n)=peakTime(a);
    end
end
hash=hash(1:n); anchor=anchor(1:n);
if n>0
    [~,uniqueIndex]=unique([double(hash) anchor],'rows','stable');
    fp.hash=hash(uniqueIndex); fp.anchor=anchor(uniqueIndex);
end
end
