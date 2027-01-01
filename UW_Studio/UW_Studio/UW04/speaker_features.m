function feature = speaker_features(samples, Fs)
% Extract a fixed-length MFCC summary from a short, single-speaker clip.
% An empty result means too little active audio was found.
validateattributes(samples, {'double', 'single'}, {'real', '2d', 'finite'});
validateattributes(Fs, {'numeric'}, {'real', 'finite', 'scalar', '>=', 8000});
feature = [];
if isempty(samples)
    return
end

mono = mean(double(samples), 2);
frameLength = round(0.025*Fs);
hop = round(0.010*Fs);
starts = 1:hop:(numel(mono)-frameLength+1);
if numel(starts) < 30
    return
end

frames = mono((0:frameLength-1)' + starts);
frames = frames - mean(frames,1);
level = sqrt(mean(frames.^2,1));
active = level > max(0.001, 0.08*max(level));
if nnz(active) < 30
    return
end

window = 0.5 - 0.5*cos(2*pi*(0:frameLength-1)'/(frameLength-1));
fftLength = 2^nextpow2(frameLength);
spectrum = abs(fft(window.*frames(:,active), fftLength)).^2 / fftLength;
freq = (0:fftLength/2)*Fs/fftLength;
spectrum = spectrum(1:numel(freq),:);

bandCount = 26;
melBounds = linspace(2595*log10(1+100/700), 2595*log10(1+3700/700), bandCount+2);
edges = 700*(10.^(melBounds/2595)-1);
bank = zeros(bandCount,numel(freq));
for band = 1:bandCount
    rise = (freq-edges(band))/(edges(band+1)-edges(band));
    fall = (edges(band+2)-freq)/(edges(band+2)-edges(band+1));
    bank(band,:) = max(0,min(rise,fall));
end
bank = bank ./ sum(bank,2);
logEnergies = log(max(bank*spectrum, 1e-12));

% Omit the zeroth coefficient to make the summary less sensitive to gain.
cosines = cos(pi/bandCount * (1:13)' * ((0:bandCount-1)+0.5));
cepstra = sqrt(2/bandCount) * cosines * logEnergies;
summary = [mean(cepstra,2); std(cepstra,0,2)];
if norm(summary) > eps
    feature = summary / norm(summary);
end
end
