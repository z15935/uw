function [F,recovered] = decode_frames(rx,fs,frames,P)
% 先常规判决。CRC 失败时用已知前导估计短信道，正则化逆滤波后复核。
starts = [frames.frameStart]';
offsets = [frames.freqOffsetHz]';
recovered = false(numel(starts),1);
if isempty(starts)
    F = struct('seq',{},'mode',{},'n',{},'crc',{},'payload',{});
    return
end
F = uw05_rx(rx,fs,starts,offsets);
failed = find(~[F.crc]);
if isempty(failed), return; end
p = P.preambleWave(:);
% 96 个延迟样点对应 48 kHz 下 2 ms，未知输入只使用训练段。
L = 96;
X = zeros(numel(p),L+1);
for k=0:L
    X(k+1:end,k+1) = p(1:end-k);
end
reg = 0.005*sum(p.^2);
estimator = (X'*X+reg*eye(L+1))\X';
for i=failed(:)'
    idx = starts(i);
    last = min(numel(rx),idx+21000-1);
    if i<numel(starts), last = min(last,starts(i+1)-1); end
    segment = rx(idx:last);
    if numel(segment)<numel(p), continue; end
    if abs(offsets(i))<3
        feedback = uw05_rx(segment,fs,1,0,true);
        if feedback.crc
            feedback.start = idx;
            F(i) = feedback;
            recovered(i) = true;
            continue
        end
    end
    h = estimator*segment(1:numel(p));
    nfft = 2^nextpow2(numel(segment)+2*L);
    H = fft(h,nfft);
    power = abs(H).^2;
    if max(power)<eps, continue; end
    equalized = real(ifft(fft(segment,nfft).*conj(H)./(power+0.012*max(power))));
    candidate = uw05_rx(equalized(1:numel(segment)),fs,1,offsets(i));
    % 静止信道下前导多径可引入小频偏估计偏差，另验零频偏假设。
    if ~candidate.crc && abs(offsets(i))<3
        candidate = uw05_rx(equalized(1:numel(segment)),fs,1,0);
    end
    if candidate.crc
        candidate.start = idx;
        F(i) = candidate;
        recovered(i) = true;
    end
end
end
