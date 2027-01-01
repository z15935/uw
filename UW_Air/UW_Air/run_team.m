function [summary,out] = run_team(inputFile,selection)
% 无参数复测两份 01 采集和合成语音。也可传 01 MAT 或单声道 8/16 kHz WAV。
root = fileparts(mfilename('fullpath'));
oldPath = path;
cleanup = onCleanup(@() path(oldPath));
for i=1:5
    addpath(fullfile(root,sprintf('UW%02d',i)));
end
assert(strcmpi(which('uw05_adpcm'),fullfile(root,'UW05','uw05_adpcm.m')), ...
    '请在整合工程根目录运行，其他版本的 05 解码器正在抢占路径。');
if nargin==0
    capture = fullfile(root,'UW01','运行结果');
    files = {fullfile(capture,'原声模式','part01_frames.mat'), ...
        fullfile(capture,'谱减模式','part01_frames.mat'), ...
        fullfile(root,'UW05','data','speech','input_8k.wav')};
    labels = ["original","spectral","speech"];
else
    files = {inputFile};
    labels = "custom";
end
if nargin<2
    out = fullfile(root,'results',char(datetime('now','Format','yyyyMMdd_HHmmss_SSS')));
    mkdir(out);
    ids = 0:1;
    channels = ["direct","single","multi"];
    purpose = 'speech';
else
    out = selection.out;
    ids = double(selection.mode=="QPSK");
    channels = selection.channel;
    purpose = char(selection.purpose);
end
P = load(fullfile(root,'UW02','share04','preamble.mat'));
summary = table();
modes = ["BPSK","QPSK"];
for i=1:numel(files)
    tag = labels(i);
    folder = fullfile(out,tag);
    meta = run02(files{i},char(folder),purpose);
    for id=ids
        mode = modes(id+1);
        [tx,fs] = audioread(fullfile(folder,mode+"_"+purpose+".wav"));
        for channel = channels
            p = struct('snrDb',25,'attenuationDb',2,'delaysMs',3,'gains',1,'seed',20261230+id);
            if channel=="direct"
                p.snrDb = Inf;
                p.attenuationDb = 0;
                p.delaysMs = 0;
            elseif channel=="multi"
                p.attenuationDb = 6;
                p.delaysMs = [0 .5 1.5];
                p.gains = [1 .65 .35];
            end
            if nargin>=2 && channel=="custom"
                p = selection.params;
            end
            [rx,info] = m03.channel(tx,fs,p);
            [frames,score] = uw04_sync(rx,fs,P);
            starts = [frames.frameStart]';
            offsets = [frames.freqOffsetHz]';
            [F,recovered] = decode_frames(rx,fs,frames,P);
            [pcm,T,stats] = uw05_audio(F,id,meta.frameCount,meta.lastSamples);
            stem = fullfile(folder,mode+"_"+channel);
            audiowrite(stem+"_rx.wav",rx,fs,'BitsPerSample',24);
            audiowrite(stem+"_recovered.wav",pcm,meta.FsSpeech);
            writetable(T,stem+"_frames.csv");
            peaks = score(starts);
            if nargin>=2
                save(stem+"_correlation.mat",'score','starts','fs');
            end
            save(stem+"_sync.mat",'starts','offsets','peaks','info','recovered');
            row = table(tag,mode,channel,meta.formatOnly,meta.frameCount,numel(starts), ...
                stats.unique_ok,stats.lost,stats.valid_bits*fs/numel(rx), ...
                'VariableNames',{'source','mode','channel','formatOnly','expected','detected','crcOK','lost','payloadBps'});
            row.equalizedCRC = nnz(recovered);
            summary = [summary;row]; %#ok<AGROW>
            writetable(summary,fullfile(out,'summary.csv'));
        end
    end
end
disp(summary);
end
