function output = run_uw04_speech
% 02 语音样例离线验收。只从波形和共用前导获得帧位置、长度和比特。
root = fileparts(fileparts(mfilename('fullpath')));
source = fullfile(root,'UW05','data','speech');
P = load(fullfile(root,'UW05','data','share04','preamble.mat'));
cfg = P.cfg;
FsSpeech = P.FsSpeech;
threshold = 0.65;
output = fullfile(root,'UW04_results',['speech_' char(datetime('now','Format','yyyyMMdd_HHmmss_SSS'))]);
mkdir(output);
modes = ["BPSK","QPSK"];
reports = cell(2,1);
streams = cell(2,1);
for m = 1:2
    mode = modes(m);
    sourceFile = fullfile(source,mode+"_speech.wav");
    [rawWave,FsWave] = audioread(sourceFile);
    prefix = fullfile(output,mode);
    save(prefix+"_raw.mat",'rawWave','FsWave','FsSpeech','sourceFile');
    [frames,score] = uw04_sync(rawWave,FsWave,P,threshold);
    count = numel(frames);
    assert(count>0,'未检出前导，请检查模板和采样率。');
    payloads = cell(count,1);
    for n = 1:count
        [seq,bits,crcOK,len,modeId] = checkFrame(frames(n),P);
        assert(modeId == m-1,'帧头模式与文件名不符。');
        frames(n).seq = seq;
        frames(n).mode = mode;
        frames(n).payloadLengthBits = numel(bits);
        frames(n).crcOK = crcOK;
        frames(n).waveform = frames(n).waveform(1:len);
        payloads{n} = bits;
    end
    streams{m} = vertcat(payloads{:});
    starts = [frames.frameStart]';
    lengths = arrayfun(@(f) numel(f.waveform),frames(:));
    reports{m} = table(repmat(mode,count,1),[frames.seq]',starts,lengths, ...
        [frames.payloadLengthBits]',[frames.peak]',[frames.freqOffsetHz]',[frames.crcOK]', ...
        'VariableNames',{'mode','seq','start_1based','length_samples','payload_bits','peak','freqOffsetHz','crcOK'});
    save(prefix+"_speech_to05.mat",'frames','cfg','FsWave','FsSpeech','threshold','sourceFile');
    fprintf('%s: %d frames, CRC %d, min peak %.5f, %d payload bits\n', ...
        mode,count,sum([frames.crcOK]),min([frames.peak]),numel(streams{m}));
    plotSync(rawWave,score,starts,FsWave,mode,threshold,prefix+"_sync.png");
end

% 两组都处理完才读参考表。用模式与序号对齐，漏检和多检分别保留。
actual = vertcat(reports{:});
truth = readtable(fullfile(source,'reference','frame_starts.csv'),'TextType','string');
truth = renamevars(truth,{'start_1based','length_samples','payload_bits'}, ...
    {'expectedStart','expectedLength','expectedBits'});
report = outerjoin(actual,truth,'Keys',{'mode','seq'},'MergeKeys',true);
report.errorSamples = report.start_1based-report.expectedStart;
report.pass = report.errorSamples==0 & report.length_samples==report.expectedLength ...
    & report.payload_bits==report.expectedBits & report.crcOK==1;
writetable(report,fullfile(output,'speech_check.csv'));
assert(height(report)==height(truth) && all(report.pass),'存在错帧或漏检，请查看 speech_check.csv。');
assert(isequal(streams{1},streams{2}),'两种模式的语音载荷不一致。');
fprintf('PASS: %d frames, identical payloads. Output: %s\n',height(report),output);
end

function [seq,payload,crcOK,len,modeId] = checkFrame(F,P)
% 独立联调自检，只验证 05 接口之前的波形是否可正确判决。
t = (0:numel(F.waveform)-1)'/P.FsWave;
bb = 2*F.waveform.*exp(-2i*pi*(P.fc+F.freqOffsetHz)*t);
matched = conv(bb,P.cfg.rrc(:));
symbols = matched(F.firstDecision:F.sps:numel(bb));
assert(numel(symbols)>=103,'帧头不完整。');
known = 1-2*double(P.preambleBits(:));
phase = angle(known'*symbols(1:63));
symbols = symbols*exp(-1i*phase);
header = real(symbols(64:103))<0;
modeId = bitsToNumber(header(1:8));
seq = bitsToNumber(header(9:24));
N = bitsToNumber(header(25:40));
assert(modeId<=1 && N>0 && mod(N,2)==0,'无效帧头。');
M = 103+(N+16)/(1+modeId);
len = (M-1)*F.sps + numel(P.cfg.rrc);
assert(len<=numel(bb),'第 %d 帧波形不完整。',seq);
data = symbols(104:M);
if modeId==1
    data = reshape([real(data).';imag(data).'],[],1);
end
bits = real(data)<0;
payload = bits(1:N);
crc = uint16(65535);
for bit = [header;payload].'
    feedback = xor(bitget(crc,16),bit);
    crc = bitshift(crc,1);
    if feedback
        crc = bitxor(crc,uint16(4129));
    end
end
crcOK = double(crc)==bitsToNumber(bits(N+1:end));
end

function value = bitsToNumber(bits)
value = 2.^(numel(bits)-1:-1:0)*double(bits(:));
end

function plotSync(x,score,starts,fs,mode,threshold,path)
fig = figure('Visible','off','Color','w','Position',[100 100 1100 640]);
cleanup = onCleanup(@() close(fig));
tiledlayout(3,1);
nexttile;
plot((0:numel(x)-1)/fs,x);
xlim([0 numel(x)/fs]);
ylabel('Amplitude');
title(sprintf('%s speech   |   %d detected frames',mode,numel(starts)));
nexttile;
plot((0:numel(score)-1)/fs,score);
hold on;
plot((starts-1)/fs,score(starts),'ro','MarkerSize',4);
yline(threshold,'--','Threshold');
xlim([0 numel(x)/fs]);
ylim([0 1.1]);
ylabel('Correlation');
xlabel('Time (s)');
nexttile;
plot(starts,score(starts),'o');
grid on;
xlabel('Frame start (sample, 1-based)');
ylabel('Peak score');
title('Detected preamble peaks');
exportgraphics(fig,path,'Resolution',140);
end
