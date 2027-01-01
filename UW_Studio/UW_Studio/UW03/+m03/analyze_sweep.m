function r = analyze_sweep(tx,rx,fs,band)
%ANALYZE_SWEEP Relative response, not calibrated sound pressure or power.
tx=m03.validate_wave(tx,fs); rx=m03.validate_wave(rx,fs);
if nargin<4, band=[0 fs/2]; end
validateattributes(band,{'numeric'},{'vector','numel',2,'finite','>=',0,'<=',fs/2});
assert(band(2)>band(1),'m03:Sweep','Invalid analysis band.');
assert(norm(tx)>eps && norm(rx)>eps,'m03:Sweep','TX and RX must contain signal.');
nfft=2^nextpow2(numel(tx)+numel(rx)-1);
correlation=real(ifft(fft(rx,nfft).*fft(flipud(tx),nfft)));
[~,peak]=max(abs(correlation(1:numel(tx)+numel(rx)-1)));
lag=peak-numel(tx);
txStart=max(1,1-lag); rxStart=max(1,1+lag);
n=min(numel(tx)-txStart+1,numel(rx)-rxStart+1);
assert(n>=256,'m03:Sweep','Insufficient overlapping samples after alignment.');
a=tx(txStart:txStart+n-1); b=rx(rxStart:rxStart+n-1);
windowSize=min(4096,2^floor(log2(n)));
hop=windowSize/2; w=.5-.5*cos(2*pi*(0:windowSize-1)'/(windowSize-1));
Sxx=zeros(windowSize,1); Syy=Sxx; Sxy=Sxx; segments=0;
for first=1:hop:n-windowSize+1
    X=fft(a(first:first+windowSize-1).*w);
    Y=fft(b(first:first+windowSize-1).*w);
    Sxx=Sxx+abs(X).^2; Syy=Syy+abs(Y).^2; Sxy=Sxy+conj(X).*Y;
    segments=segments+1;
end
keep=(1:floor(windowSize/2)+1)'; f=(keep-1)*fs/windowSize;
H=Sxy(keep)./(Sxx(keep)+max(Sxx)*1e-10+eps);
coherence=abs(Sxy(keep)).^2./(Sxx(keep).*Syy(keep)+eps);
excited=Sxx(keep)>max(Sxx)*1e-4;
valid=excited & f>=band(1) & f<=band(2);
assert(any(valid),'m03:Sweep','No excited bins inside requested band.');
absoluteDb=20*log10(abs(H)+eps);
relativeDb=absoluteDb-max(absoluteDb(valid));
r=struct('frequencyHz',f,'gainDb',absoluteDb,'relativeDb',relativeDb, ...
    'coherence',min(1,max(0,coherence)),'valid',valid,'delaySamples',lag, ...
    'delaySeconds',lag/fs,'segments',segments,'analysisBandHz',band, ...
    'note','Relative electrical recording response; multipath and equipment are included.');
end
