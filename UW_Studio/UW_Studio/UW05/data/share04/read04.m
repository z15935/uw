function [starts,rawWave,FsWave,score] = read04(file,saveAs)
% 第 4 人可单独运行。原样保存读入波形，再用前导做离线相关。
% read04 或 read04('QPSK_good.mat') 或 read04('mixed.wav','raw.mat')
here=fileparts(mfilename('fullpath'));
if ~isfile(fullfile(here,'preamble.mat')), here=fullfile(here,'share04'); end
if nargin<1, file=fullfile(here,'mixed.wav'); end
if nargin<2, saveAs=fullfile(here,['raw_' datestr(now,'yyyymmdd_HHMMSSFFF') '.mat']); end
if ~isfile(file), file=fullfile(here,file); end
P=load(fullfile(here,'preamble.mat'));
[~,~,ext]=fileparts(file);
if strcmpi(ext,'.mat')
    S=load(file,'txWave','FsWave');
    rawWave=S.txWave; FsWave=S.FsWave;
else
    [rawWave,FsWave]=audioread(file);
end
FsSpeech=P.FsSpeech;
sourceFile=file;
save(saveAs,'rawWave','FsWave','FsSpeech','sourceFile','-v7');
assert(FsWave==P.FsWave,'Sample rate mismatch: use FsWave for sync');
assert(isvector(rawWave),'Select one hydrophone channel after saving the raw recording.');
x=double(rawWave(:)); p=P.preambleWave(:);
assert(numel(x)>=numel(p),'Recording shorter than template');
% valid 的第 i 项直接对应原波形 i 点，无须再减模板长度。
v=conv(x,flipud(p),'valid');
e=conv(x.^2,ones(size(p)),'valid');
score=abs(v)./sqrt(max(e,eps)*sum(p.^2));
% 仅适用于给定无噪声样例，实测须另行标定阈值、频偏和定时。
ix=find(score>0.88 & score>=[0;score(1:end-1)] & score>=[score(2:end);0]);
starts=zeros(0,1);
for k=ix(:)'
    if isempty(starts) || k-starts(end)>=numel(p)
        starts(end+1,1)=k;
    elseif score(k)>score(starts(end))
        starts(end)=k;
    end
end
fprintf('FsWave=%d, FsSpeech=%d. Saved %s\n',FsWave,FsSpeech,saveAs);
disp('Frame starts (MATLAB 1-based):'); disp(starts(:).');
end