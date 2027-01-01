function [x,fs,meta] = read_wave(file)
%READ_WAVE Accept canonical, UW02 transmitter, or UW04 raw-recording MAT.
[~,~,ext] = fileparts(file);
meta = struct('source',char(file),'downmixed',false);
if strcmpi(ext,'.mat')
    info=whos('-file',file); names={info.name};
    if all(ismember({'x','fs'},names))
        waveformName='x'; rateName='fs'; meta.schema='m03_x_fs';
    elseif all(ismember({'txWave','FsWave'},names))
        waveformName='txWave'; rateName='FsWave'; meta.schema='UW02_txWave_FsWave';
    elseif all(ismember({'rawWave','FsWave'},names))
        waveformName='rawWave'; rateName='FsWave'; meta.schema='UW04_rawWave_FsWave';
    else
        error('m03:WaveContract', ...
            'MAT requires x/fs, txWave/FsWave, or rawWave/FsWave.');
    end
    selected=intersect(names,{waveformName,rateName,'meta','cfg','FsSpeech','fc','Rs','sps','mode'});
    s=load(file,selected{:}); x=s.(waveformName); fs=s.(rateName);
    if isfield(s,'meta'), meta.upstream = s.meta; end
    if isfield(s,'cfg'), meta.protocolParameters=s.cfg; end
    for key={'FsSpeech','fc','Rs','sps','mode'}
        if isfield(s,key{1}), meta.(key{1})=s.(key{1}); end
    end
else
    meta.schema='audio_file';
    [x,fs] = audioread(file);
    if size(x,2)>1
        x = mean(x,2); meta.downmixed = true;
    end
end
x = m03.validate_wave(x,fs);
meta.samples = numel(x); meta.sampleRate = fs;
meta.peak = max(abs(x));
end
