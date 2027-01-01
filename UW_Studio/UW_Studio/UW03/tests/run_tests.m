function report = run_tests
%RUN_TESTS Nonmusical fixtures only. No speaker, microphone, or hardware output.
root=fileparts(fileparts(mfilename('fullpath'))); addpath(root);
out=fullfile(root,'results','selftest'); if ~isfolder(out), mkdir(out); end
c=m03.defaults; passed=0;
fprintf('Member03 tests | %s\n',version);

% Reproducible channel, RNG isolation, correct delay tail and attenuation.
rng(49); x=.1*randn(6000,1); before=rng;
[y,~,h]=m03.channel(x,12000,c.channel); after=rng;
[y2,~,~]=m03.channel(x,12000,c.channel);
assert(isequal(y,y2) && isequal(before,after));
assert(numel(y)==numel(x)+numel(h)-1);
p=c.channel; p.delaysMs=0; p.gains=1; p.snrDb=Inf; p.attenuationDb=20;
yy=m03.channel(x,12000,p); assert(max(abs(yy-.1*x))<1e-12);
p.delaysMs=[0 0 2]; p.gains=[1 .5 .3];
[~,~,hh]=m03.channel(x,12000,p); assert(hh(1)==1.5);
passed=passed+4;

% Exact MAT preserves amplitude; scaled WAV is explicitly identified.
paths=m03.save_wave(fullfile(out,'amplitude_roundtrip'),[0;2;-1.5],12000,struct('test',true));
[restored,fs,meta]=m03.read_wave(paths.mat);
assert(isequal(restored,[0;2;-1.5]) && fs==12000 && meta.upstream.previewDivisor>1);
assert(max(abs(audioread(paths.wav)))<=1);
passed=passed+1;

% M03W serialization and offset-based reassembly: out of order and duplicate.
samples=linspace(-.4,.4,1025)'; total=ceil(numel(samples)/256);
packets=cell(total,1);
for k=1:total
    first=(k-1)*256+1; last=min(k*256,numel(samples));
    packet=struct('session',101,'index',k,'count',total,'fs',48000, ...
        'totalSamples',numel(samples),'offset',first-1);
    bytes=m03.encode_packet(samples(first:last),packet);
    packets{k}=m03.decode_packet(bytes);
    if k==1
        bad=bytes; bad(end)=bitxor(bad(end),uint8(1));
        assertError(@()m03.decode_packet(bad),'m03:PacketCRC');
    end
end
s=[];
for k=[total 2 1 3 4], [s,~]=m03.ingest_packet(s,packets{k}); end
[s,status]=m03.ingest_packet(s,packets{2});
assert(s.complete && strcmp(status,'duplicate') && max(abs(s.x-samples))<2e-8);
partial=[];
for k=2:total, [partial,~]=m03.ingest_packet(partial,packets{k}); end
assert(~partial.complete && any(isnan(partial.x)));
passed=passed+3;

% Network and physical-output gates must reject before opening any device.
assertError(@()m03.udp_send(samples,48000,c),'m03:PoolNetworkDisabled');
assertError(@()m03.udp_receive(c),'m03:PoolNetworkDisabled');
assertError(@()m03.play_wave(samples,48000,c.device),'m03:DeviceUnconfirmed');
passed=passed+3;

% Nonmusical sweep response detects added delay and attenuation.
[probe,~]=m03.make_sweep(16000,1000,5000,2,.05);
rx=[zeros(123,1);.3*probe];
sweep=m03.analyze_sweep(probe,rx,16000,[1200 4800]);
assert(sweep.delaySamples==123);
assert(abs(median(sweep.gainDb(sweep.valid))-20*log10(.3))<.15);
passed=passed+2;

% Fingerprint test fixtures are aperiodic engineering noise, never songs.
library=fullfile(out,'technical_noise_library');
queries=fullfile(out,'technical_noise_queries');
if ~isfolder(library), mkdir(library); end
if ~isfolder(queries), mkdir(queries); end
fs=11025; source=cell(10,1);
for k=1:10
    rng(700+k,'twister');
    source{k}=.12*filter([1 -.35 .18],1,randn(12*fs,1));
    audiowrite(fullfile(library,sprintf('technical_noise_%02d.wav',k)),source{k},fs,'BitsPerSample',24);
end
db=m03.build_library(library,fullfile(out,'technical_noise_db.mat'),c.fingerprint);
files=strings(13,1); expected=strings(13,1);
for k=1:10
    first=round((1.21+.103*k)*fs)+1;
    rng(900+k,'twister'); query=.55*source{k}(first:first+6*fs-1);
    query=query+.004*randn(size(query));
    file=fullfile(queries,sprintf('known_%02d.wav',k)); audiowrite(file,query,fs,'BitsPerSample',24);
    files(k)=file; expected(k)=sprintf('technical_noise_%02d',k);
end
for k=1:3
    rng(1400+k,'twister'); query=.12*randn(6*fs,1);
    file=fullfile(queries,sprintf('unknown_%02d.wav',k)); audiowrite(file,query,fs,'BitsPerSample',24);
    files(k+10)=file; expected(k+10)="";
end
manifest=table(files,expected,'VariableNames',{'file','expectedTitle'});
writetable(manifest,fullfile(out,'technical_noise_manifest.csv'));
music=m03.evaluate_music(db,fullfile(out,'technical_noise_manifest.csv'),out,c.matcher);
assert(music.knownAccuracy==1 && music.unknownFalseAccepts==0, ...
    'm03:FingerprintRegression','Inspect technical-noise trial results.');
silence=m03.match_audio(db,zeros(4*fs,1),fs,c.matcher);
assert(~silence.recognized);
event=m03.recognize_recovered(db,source{1}(2*fs:8*fs-1),fs,'segment_007',20,c.matcher);
assert(event.result.recognized && strcmp(event.segmentId,'segment_007') && event.endSeconds==26);
passed=passed+3;

% Resampling supports non-matching audio rates without Signal Processing Toolbox.
up=m03.resample_audio(source{2},fs,16000);
query=up(32001:128000);
resampledResult=m03.match_audio(db,query,16000,c.matcher);
assert(resampledResult.recognized && resampledResult.trackId==2);
passed=passed+1;

% UI smoke test verifies all five tabs, then exports screenshots; no HTTP calls.
fig=run_member03; cleanup=onCleanup(@()delete(fig));
drawnow; data=fig.UserData; assert(numel(data.tabs.Children)==5);
% Exercise user-facing signal generation and channel simulation callbacks.
button=findall(fig,'Text','生成扫频（不播放）');
feval(button.ButtonPushedFcn,button,[]);
button=findall(fig,'Text','对当前发送波形仿真');
feval(button.ButtonPushedFcn,button,[]);
button=findall(fig,'Text','保存04输入及仿真参数');
feval(button.ButtonPushedFcn,button,[]);
assert(isfile(fullfile(data.session,'member04_channel_input.mat')));
passed=passed+1;
try
    for page=1:5
        data.tabs.SelectedTab=data.tabs.Children(page); drawnow;
        exportapp(fig,fullfile(out,sprintf('workbench_tab%d.png',page)));
    end
    data.tabs.SelectedTab=data.tabs.Children(1); drawnow;
    exportapp(fig,fullfile(out,'workbench_startup.png'));
catch problem
    warning('m03:Screenshot','UI exists, screenshot failed: %s',problem.message);
end
passed=passed+1;
report=struct('passedAssertions',passed,'matlabVersion',version,'testedAt', ...
    char(datetime('now','Format','yyyy-MM-dd''T''HH:mm:ss')),'technicalNoiseTrials',music, ...
    'scope','No music, no device output. Technical noise does not validate real song accuracy.', ...
    'physicalUnderwaterTested',false,'actualMusicTested',false);
m03.write_json(fullfile(out,'test_report.json'),report);
fprintf('PASS: %d grouped assertions.\n',passed);
end
function assertError(action,identifier)
try
    action(); error('m03:ExpectedError','Expected %s.',identifier);
catch problem
    assert(strcmp(problem.identifier,identifier),'Unexpected error: %s | %s',problem.identifier,problem.message);
end
end
