function result = air_rx(samples,fs)
% B 端仅从外部麦克风录音盲定位。每 100 ms 语音对应一个独立数据包。
root = studio_setup;
c = air_profile;
assert(fs==c.fs && isvector(samples),'请用 48000 Hz 单声道录音。');
x = double(samples(:));
assert(numel(x)>=c.packet && all(isfinite(x)),'录音过短或损坏。');
sid = "AIR"+string(datetime('now','Format','yyyyMMdd_HHmmss_SSS'));
folder = fullfile(root,'air_runs','rx',sid);
mkdir(folder);
audiowrite(fullfile(folder,'raw.wav'),x,fs,'BitsPerSample',24);
energy = movsum(x.^2,[0 c.n-1],'Endpoints','discard');
corr = conv(x,flipud(c.template),'valid');
score = abs(corr)./(norm(c.template)*sqrt(max(energy,1e-10)));
% 在训练符号的峰值之前少量提前取窗，保留反射余量。
peaks = find(score>=0.16 & score==movmax(score,2*c.cp+1));
[~,rank] = sort(score(peaks),'descend');
starts = zeros(0,1);
for idx=peaks(rank).'
    if all(abs(starts-idx)>c.stride*0.65)
        starts(end+1,1)=idx; %#ok<AGROW>
    end
    if numel(starts)>=2*c.frames, break; end
end
starts = sort(starts);
F = struct('seq',{},'mode',{},'n',{},'crc',{},'payload',{},'start',{},'phase',{},'reason',{});
cfg = uw_config;
for idx=starts.'
    first = idx-64;
    last = first+(c.symbols-1)*(c.n+c.cp)+c.n-1;
    if first<1 || last>numel(x), continue; end
    indices = first+(0:c.n-1)' + (0:c.symbols-1)*(c.n+c.cp);
    spectra = fft(x(indices),[],1);
    z = spectra(c.bins+1,:);
    differential = z(:,2:end).*conj(z(:,1:end-1));
    reliability = sqrt(abs(z(:,2:end)).^2+abs(z(:,1:end-1)).^2+eps);
    soft = differential./reliability;
    pairs = zeros(numel(soft),2);
    pairs(c.order,:) = [real(soft(:)),imag(soft(:))].*c.scramble;
    bits = air_fec(pairs(1:1723,:),true);
    if nnz(bits(1:63)~=cfg.preambleBits)>3, continue; end
    seq = number(bits(72:87));
    if number(bits(64:71))~=1 || seq>=c.frames || number(bits(88:103))~=1600, continue; end
    good = uw05_crc(bits(64:end-16))==number(bits(end-15:end));
    reason = 'crc_fail';
    if good, reason = 'ok'; end
    F(end+1) = struct('seq',seq,'mode',1,'n',1600,'crc',good, ...
        'payload',bits(104:end-16),'start',idx,'phase',NaN,'reason',reason); %#ok<AGROW>
end
[pcm,T,stats] = uw05_audio(F,1,c.frames,800);
writetable(T,fullfile(folder,'frames.csv'));
wav = fullfile(folder,'recovered.wav');
audiowrite(wav,pcm,8000);
mode = "Air-DQPSK";
voiceShape = [c.frames 800];
save(fullfile(folder,'analysis.mat'),'mode','voiceShape','starts','stats','F');
result = struct('folder',folder,'sid',sid,'wav',wav,'stats',stats, ...
    'detected',numel(starts),'peak',max(score),'clipped',nnz(abs(x)>=0.999));
end

function v = number(bits)
v = 2.^(numel(bits)-1:-1:0)*double(bits(:));
end
