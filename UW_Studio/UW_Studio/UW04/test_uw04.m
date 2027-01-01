function test_uw04
% 用 02 的混合波形测试相位、频偏和噪声，再用已知帧核对符号定时。
share = fullfile(fileparts(fileparts(mfilename('fullpath'))),'UW05','data','share04');
P = load(fullfile(share,'preamble.mat'));
[x,fs] = audioread(fullfile(share,'mixed.wav'));
original = rng;
restore = onCleanup(@() rng(original));
rng(4);
assert(isempty(uw04_sync(randn(size(x)),fs,P)));
assert(isempty(uw04_sync(zeros(size(x)),fs,P)));
assert(isempty(uw04_sync(x(1:100),fs,P)));

% 解析信号移频，额外加入 1.2 rad 初相与标准差 0.015 的噪声。
N = numel(x);
z = fft(x);
z(2:ceil(N/2)) = 2*z(2:ceil(N/2));
z(floor(N/2)+2:end) = 0;
time = (0:N-1)'/fs;
for offset = [-73,42]
    shifted = real(ifft(z).*exp(1i*(1.2+2*pi*offset*time)));
    y = shifted + 0.015*randn(size(x));
    frames = uw04_sync(y,fs,P);
    assert(isequal([frames.frameStart],[4808 11817]));
    errors = abs([frames.freqOffsetHz]-offset);
    fprintf('Offset %+d Hz, maximum error %.3f Hz\n',offset,max(errors));
    assert(all(errors < 2));
end

% 仅用无噪声已知帧检查交给 05 的实带通片段与抽样位置。
for name = ["BPSK_good","BPSK_bad","QPSK_good","QPSK_bad"]
    S = load(fullfile(share,name+".mat"));
    frame = uw04_sync(S.txWave,fs,P);
    assert(isscalar(frame) && frame.frameStart == 1);
    t = (0:numel(frame.waveform)-1)'/fs;
    mixed = 2*frame.waveform.*exp(-2i*pi*P.fc*t);
    matched = conv(mixed,P.cfg.rrc(:));
    symbols = matched(frame.firstDecision:frame.sps:numel(mixed));
    header = real(symbols(1:103)) < 0;
    data = symbols(104:end);
    if startsWith(name,"QPSK")
        bits = reshape([real(data).';imag(data).'],[],1) < 0;
    else
        bits = real(data) < 0;
    end
    assert(isequal([header;bits],logical(S.frameBits(:))));
    fprintf('%s: %d transmitted bits matched.\n',name,numel(S.frameBits));
end
end
