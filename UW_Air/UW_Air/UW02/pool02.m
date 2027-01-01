function stats = pool02(mode,seqRx,crcOK,durationSec)
% 对一次 100 帧实验统计；一个模式、一个距离、一次计时单独调用。
% seqRx 和 crcOK 为 05 返回的帧号和通过标志。漏检的帧不填。
% 按接收模式先筛选。时间包括帧间静默，按实际测试记录传入。
mode=upper(char(mode));
assert(any(strcmp(mode,{'BPSK','QPSK'})));
s=load(fullfile(fileparts(mfilename('fullpath')),'known',[mode '_100.mat']));
assert(isscalar(durationSec) && isfinite(durationSec) && durationSec>0);
seqRx=seqRx(:); crcOK=crcOK(:);
assert(numel(seqRx)==numel(crcOK) && all(crcOK==1 | crcOK==0));
seen=ismember(s.seq,seqRx(logical(crcOK)));
stats.Sent=numel(s.seq);
stats.Passed=nnz(seen);
stats.MissingOrBad=s.seq(~seen);
stats.FrameLoss=1-stats.Passed/stats.Sent;
stats.Goodput_bps=sum(cellfun(@numel,s.payloadBits(seen)))/durationSec;
end
