function [wave,fs,folder] = air_tx(samples,rate,processing)
% A 端，录音 → 01 前处理 → 02 载荷和帧 → 空气声道。
if nargin<3, processing='original'; end
root = studio_setup;
c = air_profile;
fs = c.fs;
folder = fullfile(root,'air_runs','tx',char(datetime('now','Format','yyyyMMdd_HHmmss_SSS')));
mkdir(folder);
x = uw02src.resample_audio(mean(double(samples),2),rate,16000);
x = x/max(1,max(abs(x)));
assert(numel(x)>=8000 && max(abs(x))>0.0005,'录音过短或接近静音，请检查麦克风。');
x = x(1:min(end,64000));
x(end+1:64000,1) = 0;
part01_capture_demo(4,folder,char(processing),x);
voice = uw02_input(fullfile(folder,'part01_frames.mat'),'speech');
assert(numel(voice)==32000);
cfg = uw_config;
wave = zeros(c.frames*c.stride,1);
for k=1:c.frames
    bits = uw_adpcm('encode',voice((k-1)*800+(1:800)));
    frame = uw_tx(bits,'QPSK',k-1,cfg,false);
    code = air_fec(frame.frameBits,false);
    code(end+1:numel(c.order),:) = 0;
    pairs = (1-2*code(c.order,:)).*c.scramble;
    delta = reshape(complex(pairs(:,1),pairs(:,2))/sqrt(2),numel(c.bins),[]);
    spectrum = zeros(c.n,c.symbols);
    spectrum(c.bins+1,:) = cumprod([c.reference,delta],2);
    time = real(ifft(spectrum,[],1));
    packet = [time(end-c.cp+1:end,:); time];
    wave((k-1)*c.stride+(1:c.packet)) = packet(:);
end
wave = 0.65*wave/max(abs(wave));
audiowrite(fullfile(folder,'air_tx.wav'),wave,fs,'BitsPerSample',24);
end
