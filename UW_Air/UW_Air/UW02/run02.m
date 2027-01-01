function report=run02(input,out,purpose)
% run02('part01_frames.mat','sessions/take01')
% run02(struct('x',pcm,'fs',8000),'sessions/take02')
base=fileparts(mfilename('fullpath'));
if nargin==0
    report=struct();
    for a={'original','spectral'}
        tag=a{1};
        report.(tag)=run02(fullfile(base,'input',['UW01_' tag '_to02_8k_pcm.mat']),...
            fullfile(base,'sessions',tag),'speech');
    end
    known02();
    return
end
if nargin<2 || isempty(out), out=fullfile(base,'sessions',char(datetime('now','Format','yyyyMMdd_HHmmss_SSS'))); end
if nargin<3, purpose='speech'; end
[x,info,side]=uw02_input(input,purpose);
c=uw_config(); B=c.speechBlock;
N=ceil(numel(x)/B); assert(N<=65536);
last=numel(x)-(N-1)*B;
if ~isfolder(out), mkdir(out); end
ref=fullfile(out,'reference'); if ~isfolder(ref), mkdir(ref); end
audiowrite(fullfile(ref,'input_8k.wav'),x,c.FsSpeech,'BitsPerSample',24);
save(fullfile(ref,'source.mat'),'x','info','side','-v7');
blocks=cell(N,1);
for k=1:N
    blocks{k}=uw_adpcm('encode',x((k-1)*B+1:min(k*B,end)));
end
report=info; report.FsSpeech=c.FsSpeech; report.FsWave=c.FsWave;
report.frameCount=N; report.lastSamples=last; report.totalSamples=numel(x);
report.fc=c.fc; report.Rs=c.Rs; report.sps=c.sps;
report.guardSamples=c.guard; report.codec='UW02-ADPCM2-v1';
report.protocol='UW02-v1'; report.audioSeconds=numel(x)/c.FsSpeech;
report.matlab=version('-release');
for id=0:1
    modes={'BPSK','QPSK'}; mode=modes{id+1};
    pack=uw02_stream(blocks,mode,c);
    name=[mode '_' char(purpose)];
    w=pack.txWave;
    a=struct('mode',mode,'modeId',id,'frameCount',N,'lastSamples',last,...
        'waveSamples',numel(w),'waveSeconds',numel(w)/c.FsWave,'peak',max(abs(w)),...
        'payloadBps',2*numel(x)*c.FsWave/numel(w),'file',[name '.wav']);
    report.(mode)=a;
    % No truth labels in the transmitted files. Both aliases are for read_wave/read04.
    t=struct('x',w,'fs',c.FsWave,'txWave',w,'FsWave',c.FsWave,'FsSpeech',c.FsSpeech,...
        'fc',c.fc,'Rs',c.Rs,'sps',c.sps,'cfg',c,'meta',a,'mode',mode,...
        'frameCount',N,'lastSamples',last);
    save(fullfile(out,[name '.mat']),'-struct','t','-v7');
    audiowrite(fullfile(out,a.file),w,c.FsWave,'BitsPerSample',24);
    truth=struct('frameIds',pack.seq,'knownBits',{pack.payloadBits},'frameBits',{pack.frameBits},...
        'frameStart',pack.frameStart,'frameLength',pack.frameLength);
    save(fullfile(ref,[mode '_bits.mat']),'-struct','truth','-v7');
    tab=table(pack.seq,pack.frameStart,pack.frameLength,cellfun(@numel,blocks)/2,...
        'VariableNames',{'seq','start_1based','wave_samples','valid_samples'});
    writetable(tab,fullfile(ref,[mode '_starts.csv']));
    [q,fs]=audioread(fullfile(out,a.file)); assert(fs==c.FsWave);
    y=cell(N,1);
    for k=1:N
        ix=pack.frameStart(k)+(0:pack.frameLength(k)-1);
        r=uw_rx(q(ix),c);
        assert(r.ok && isequal(r.frameBits,pack.frameBits{k}) && r.seq==k-1);
        y{k}=uw_adpcm('decode',r.payloadBits);
    end
    decoded=vertcat(y{:}); assert(numel(decoded)==numel(x));
    if id==0, prev=decoded; else, assert(isequal(prev,decoded)); end
    audiowrite(fullfile(ref,[mode '_decoded02.wav']),decoded,c.FsSpeech,'BitsPerSample',24);
    fprintf('%s: %d frames, last=%d, %.6fs, peak %.6f, CRC OK\n',mode,N,last,a.waveSeconds,a.peak);
    fields={'matlab_version';'mode';'waveform_sample_rate';'voice_sample_rate';'carrier';...
        'symbol_rate';'samples_per_symbol';'pulse_shape';'rolloff';'peak_amplitude';...
        'preamble';'frame_format_version';'crc_definition';'guard_interval';'voice_codec';...
        'music_codec';'waveform_file';'reference_bits_file';'frameCount';'lastSamples'};
    values={report.matlab;mode;c.FsWave;c.FsSpeech;c.fc;c.Rs;c.sps;'RRC';c.beta;a.peak;...
        '63 BPSK symbols';report.protocol;'CCITT-FALSE 1021 FFFF MSB';...
        c.guard/c.FsWave*1000;'UW02 ADPCM2 16000 bps';'same codec, original only, unverified';...
        [name '.mat'];['reference/' mode '_bits.mat'];N;last};
    units={'-';'-';'Hz';'Hz';'Hz';'Bd';'sample/symbol';'-';'-';'normalized';'-';'-';'-';'ms';'-';'-';'-';'-';'frames';'samples'};
    writecell([{'field','value','unit'};fields values units],fullfile(out,[mode '_parameters.csv']));
end
fid=fopen(fullfile(out,'session.json'),'w','n','UTF-8'); assert(fid>=0);
cleanup=onCleanup(@()fclose(fid));
fprintf(fid,'%s\n',jsonencode(report,'PrettyPrint',true));
fprintf('Session written to %s\n',out);
end
