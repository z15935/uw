function output = run_uw04(sourceFile,threshold)
% run_uw04 批量检测 02 样例。run_uw04('录音.wav') 处理自己的单声道文件。
root = fileparts(fileparts(mfilename('fullpath')));
share = fullfile(root,'UW05','data','share04');
P = load(fullfile(share,'preamble.mat'));
if nargin < 2
    threshold = 0.65;
end
batch = nargin == 0;
if batch
    names = {'mixed','BPSK_good','BPSK_bad','QPSK_good','QPSK_bad'};
    files = fullfile(share,strcat(names,'.wav'));
else
    files = {char(sourceFile)};
end
output = fullfile(root,'UW04_results',char(datetime('now','Format','yyyyMMdd_HHmmss_SSS')));
mkdir(output);
rows = table();
for j = 1:numel(files)
    sourceFile = files{j};
    [~,name,ext] = fileparts(sourceFile);
    if strcmpi(ext,'.mat')
        S = load(sourceFile);
        FsWave = S.FsWave;
        if isfield(S,'rawWave')
            rawWave = S.rawWave;
        else
            rawWave = S.txWave;
        end
    else
        [rawWave,FsWave] = audioread(sourceFile);
    end
    FsSpeech = P.FsSpeech;
    prefix = fullfile(output,name);
    save([prefix '_raw.mat'],'rawWave','FsWave','FsSpeech','sourceFile');
    [frames,score] = uw04_sync(rawWave,FsWave,P,threshold);
    cfg = P.cfg;
    save([prefix '_to05.mat'],'frames','FsWave','FsSpeech','cfg','threshold','sourceFile');
    starts = reshape([frames.frameStart],[],1);
    fprintf('%s: %d frame(s), starts %s\n',name,numel(starts),mat2str(starts.'));
    if ~isempty(starts)
        file = repmat(string(name),numel(starts),1);
        results = table(file,starts,[frames.timeSec]',[frames.peak]',[frames.freqOffsetHz]', ...
            'VariableNames',{'file','frameStart','timeSec','peak','freqOffsetHz'});
        rows = [rows; results]; %#ok<AGROW>
    end
    fig = figure('Visible','off','Color','w','Position',[100 100 1050 540]);
    cleanup = onCleanup(@() close(fig));
    tiledlayout(2,1);
    nexttile;
    plot(rawWave);
    ylabel('Amplitude');
    title(name,'Interpreter','none');
    grid on;
    nexttile;
    plot(score);
    hold on;
    yline(threshold,'--','Threshold');
    plot(starts,score(starts),'ro');
    for idx = starts.'
        text(idx,score(idx),sprintf('  %d',idx),'VerticalAlignment','top');
    end
    xlabel('Original sample index (1-based)');
    ylabel('Normalized correlation');
    ylim([0,1.1]);
    grid on;
    exportgraphics(fig,[prefix '_sync.png'],'Resolution',150);
    clear cleanup
    % 盲检完成后才读取标准答案。坏帧的前导也应当通过。
    if batch
        expected = 1;
        if strcmp(name,'mixed')
            truth = load(fullfile(share,'mixed.mat'),'frameStart');
            expected = truth.frameStart(:);
        end
        assert(isequal(starts,expected),'%s 的帧起点不符合交接答案。',name);
    end
end
if ~isempty(rows)
    writetable(rows,fullfile(output,'sync_summary.csv'));
end
fprintf('Output: %s\n',output);
end
