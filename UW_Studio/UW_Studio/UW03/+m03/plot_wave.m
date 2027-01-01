function plot_wave(timeAxes,spectrumAxes,x,fs)
%PLOT_WAVE Plot diagnostics without playing audio.
n=numel(x); step=max(1,ceil(n/20000)); keep=1:step:n;
plot(timeAxes,(keep-1)/fs,x(keep),'Color',[.02 .45 .55]);
grid(timeAxes,'on'); xlabel(timeAxes,'Time (s)'); ylabel(timeAxes,'Amplitude');
title(timeAxes,sprintf('Waveform | %.3f s | %d Hz | peak %.4g',n/fs,fs,max(abs(x))));
m=min(n,131072); part=x(1:m);
w=.5-.5*cos(2*pi*(0:m-1)'/max(1,m-1));
nfft=2^nextpow2(m); a=abs(fft(part.*w,nfft));
f=(0:nfft/2)'*fs/nfft;
plot(spectrumAxes,f,20*log10(a(1:nfft/2+1)/max(max(a),eps)+eps),'Color',[.15 .3 .5]);
grid(spectrumAxes,'on'); xlabel(spectrumAxes,'Frequency (Hz)');
ylabel(spectrumAxes,'Relative magnitude (dB)'); title(spectrumAxes,'Spectrum');
xlim(spectrumAxes,[0 fs/2]); ylim(spectrumAxes,[-100 5]);
end
