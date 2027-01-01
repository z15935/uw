function [stats,out] = pool_rx(file,mode,durationSec,voiceShape,threshold)
% 单次独立录音。voiceShape 为空时核对 100 帧，否则传 [期望总帧数 尾帧点数]。
arguments
    file (1,1) string
    mode (1,1) string {mustBeMember(mode,["BPSK","QPSK"])}
    durationSec (1,1) double {mustBePositive,mustBeFinite}
    voiceShape double = []
    threshold (1,1) double = 0.65
end
root = fileparts(mfilename('fullpath'));
addpath(fullfile(root,'UW02'),fullfile(root,'UW04'),fullfile(root,'UW05'));
[rx,fs] = audioread(file);
assert(fs==48000 && size(rx,2)==1,'请提供 48 kHz 单声道接收 WAV。');
out = fullfile(root,'captures',char(datetime('now','Format','yyyyMMdd_HHmmss_SSS')));
mkdir(out);
copyfile(file,fullfile(out,'raw.wav'));
P = load(fullfile(root,'UW02','share04','preamble.mat'));
[frames,score] = uw04_sync(rx,fs,P,threshold);
starts = [frames.frameStart]';
offset = [frames.freqOffsetHz]';
[F,recovered] = decode_frames(rx,fs,frames,P);
id = double(mode=="QPSK");
if isempty(voiceShape)
    truth = load(fullfile(root,'UW02','known',mode+"_100.mat"),'payloadBits');
    ok = false(numel(F),1);
    for i=1:numel(F)
        f = F(i);
        if f.crc && f.mode==id && f.seq>=0 && f.seq<100
            ok(i) = isequal(f.payload(:),truth.payloadBits{f.seq+1}(:));
        end
    end
    stats = pool02(mode,[F.seq],ok,durationSec);
else
    validateattributes(voiceShape,{'double'},{'positive','integer','numel',2});
    [pcm,T,stats] = uw05_audio(F,id,voiceShape(1),voiceShape(2));
    stats.Goodput_bps = stats.valid_bits/durationSec;
    audiowrite(fullfile(out,'recovered.wav'),pcm,P.FsSpeech);
    writetable(T,fullfile(out,'frames.csv'));
end
stats.Detected = numel(starts);
stats.EqualizedCRC = nnz(recovered);
stats.NearFullScale = nnz(abs(rx)>=0.999);
save(fullfile(out,'analysis.mat'),'stats','F','starts','offset','durationSec','mode','voiceShape','threshold','file');
fig = figure('Visible','off');
cleanup = onCleanup(@()close(fig));
plot(score);
hold on;
plot(starts,score(starts),'ro');
yline(threshold,'--');
xlabel('Original sample (1-based)');
ylabel('Correlation');
exportgraphics(fig,fullfile(out,'sync.png'));
disp(stats);
end
