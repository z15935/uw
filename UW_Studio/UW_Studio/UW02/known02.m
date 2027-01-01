function known02()
base=fileparts(mfilename('fullpath'));
c=uw_config();
out=fullfile(base,'known'); if ~isfolder(out), mkdir(out); end
d=fullfile(base,'share04');
check = uw_crc(uw_bits(double('123456789'),8));
assert(isequal(check,uw_bits(hex2dec('29B1'),16)));
stream = RandStream('mt19937ar','Seed',20261230);
known = rand(stream,256,100)>0.5;
templates = struct('preambleWave',c.preambleWave,'preambleBits',c.preambleBits,...
    'FsWave',c.FsWave,'FsSpeech',c.FsSpeech,'fc',c.fc,'Rs',c.Rs,'sps',c.sps,'cfg',c);
save(fullfile(d,'preamble.mat'),'-struct','templates','-v7');
writematrix(double(c.preambleBits),fullfile(d,'preamble_bits.csv'));
good = cell(2,1);
modes = {'BPSK','QPSK'};
for m=1:2
    mode=modes{m};
    for bad=0:1
        f=uw_tx(known(:,1),mode,0,c,logical(bad));
        if bad, tag='bad'; else, tag='good'; good{m}=f.txWave; end
        name=fullfile(d,[mode '_' tag]);
        save([name '.mat'],'-struct','f','-v7');
        audiowrite([name '.wav'],f.txWave,c.FsWave,'BitsPerSample',24);
        [q,fq]=audioread([name '.wav']);
        r=uw_rx(q,c);
        assert(fq==c.FsWave && r.ok==f.expectedCRC && isequal(f.frameBits,r.frameBits));
        fprintf('%s %s samples=%d peak=%.5f rms=%.5f CRC=%d\n',mode,tag,numel(q),max(abs(q)),sqrt(mean(q.^2)),r.ok);
    end
    pack = uw02_stream(num2cell(known,1),mode,c);
    exportPack(pack,fullfile(out,[mode '_100']));
end
% 故意添加不对齐符号周期的首尾静默，供 04 做盲定位。
lead=round(0.1*c.FsWave)+7;
mix=templates;
mix.txWave=[zeros(lead,1);good{1};zeros(c.guard,1);good{2};zeros(lead,1)];
mix.frameStart=[lead+1;lead+numel(good{1})+c.guard+1];
mix.frameLength=cellfun(@numel,good);
mix.mode=modes;
save(fullfile(d,'mixed.mat'),'-struct','mix','-v7');
audiowrite(fullfile(d,'mixed.wav'),mix.txWave,c.FsWave,'BitsPerSample',24);
fprintf('mixed.wav: %d, %d (1-based)\n',mix.frameStart);
addpath(d);
check04 = read04(fullfile(d,'mixed.wav'),fullfile(out,'raw_demo.mat'));
assert(isequal(check04,mix.frameStart));
fprintf('All noiseless checks passed.\n');
end

function exportPack(pack,name)
save([name '.mat'],'-struct','pack','-v7');
audiowrite([name '.wav'],pack.txWave,pack.FsWave,'BitsPerSample',24);
assert(max(abs(pack.txWave))<1);
end
