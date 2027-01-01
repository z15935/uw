function [frames,score,filteredWave] = uw04_sync(rawWave,FsWave,P,threshold)
% 04 离线同步。P = load('UW02_to_04/share04/preamble.mat')。
% frameStart 是原始录音的 1 基下标。waveform 保留带通载波，未补偿频偏。
if nargin < 4
    threshold = 0.65;
end
validateattributes(threshold,{'numeric'},{'scalar','>',0,'<=',1});
validateattributes(rawWave,{'numeric'},{'vector','real','finite','nonempty'});
assert(FsWave == P.FsWave,'采样率不匹配，请使用波形采样率。');
x = double(rawWave(:));
frames = struct('frameStart',{},'timeSec',{},'FsWave',{},'peak',{}, ...
    'freqOffsetHz',{},'frequencyCompensated',{},'firstDecision',{}, ...
    'sps',{},'waveform',{});

% 正交下变频后用对称 FIR 低通，same 截取抵消滤波延时。
% 截止频率留出过渡带和频偏余量，回调制后获得实带通波形。
oscillator = exp(2i*pi*P.fc*(0:numel(x)-1)'/FsWave);
half = 60;
k = (-half:half)';
cutoff = P.Rs*(1+P.cfg.beta)/2 + 900;
h = sin(2*pi*cutoff*k/FsWave)./(pi*k);
h(half+1) = 2*cutoff/FsWave;
h = h.*(0.54+0.46*cos(pi*k/half));
baseband = conv(2*x.*conj(oscillator),h/sum(h),'same');
filteredWave = real(baseband.*oscillator);

% 从 02 的带通前导恢复复包络，未知载波相位由相关幅度消除。
L = numel(P.preambleWave);
score = zeros(max(0,numel(x)-L+1),1);
if isempty(score)
    return
end
t = (0:L-1)'/FsWave;
reference = conv(2*P.preambleWave(:).*exp(-2i*pi*P.fc*t),h/sum(h),'same');
energy = movsum(abs(baseband).^2,[0,L-1],'Endpoints','discard');
scale = norm(reference)*sqrt(max(energy,eps));
coarse = zeros(size(score));
step = 25;
for offset = -100:step:100
    template = reference.*exp(2i*pi*offset*t);
    response = abs(conv(baseband,flipud(conj(template)),'valid'))./scale;
    better = response > score;
    score(better) = response(better);
    coarse(better) = offset;
end

% 每个前导长度内只保留最强峰。valid 相关下标直接对应原录音。
peaks = find(score >= threshold & score > [-Inf; score(1:end-1)] ...
    & score >= [score(2:end); -Inf]);
[~,order] = sort(score(peaks),'descend');
starts = zeros(0,1);
for idx = peaks(order).'
    if all(abs(starts-idx) >= L)
        starts(end+1,1) = idx; %#ok<AGROW>
    end
end
starts = sort(starts);
for n = 1:numel(starts)
    idx = starts(n);
    product = baseband(idx:idx+L-1).*conj(reference);
    objective = @(f) -abs(sum(product.*exp(-2i*pi*f*t)));
    offset = fminbnd(objective,coarse(idx)-step,coarse(idx)+step);
    % 截到下一前导之前，尾部可含静默。05 按帧头裁出有效长度。
    last = numel(x);
    if n < numel(starts)
        last = starts(n+1)-1;
    end
    frames(n).frameStart = idx;
    frames(n).timeSec = (idx-1)/FsWave;
    frames(n).FsWave = FsWave;
    frames(n).peak = score(idx);
    frames(n).freqOffsetHz = offset;
    frames(n).frequencyCompensated = false;
    % 采用整数样点初始定时。05 完整匹配卷积后从第 121 点判决。
    frames(n).firstDecision = numel(P.cfg.rrc);
    frames(n).sps = P.sps;
    frames(n).waveform = filteredWave(idx:last);
end
end
