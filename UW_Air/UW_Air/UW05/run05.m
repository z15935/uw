function run05
% 运行接收端，输出 results。仅使用带通波形、协议模板和预期会话长度。
root=fileparts(mfilename('fullpath')); out=fullfile(root,'results');
if ~isfolder(out),mkdir(out);end
for modID=0:1
    names={'BPSK','QPSK'}; name=names{modID+1};
    [r,fs]=audioread(fullfile(root,'data','speech',[name '_speech.wav']));
    [F,starts]=uw05_rx(r,fs);
    [x,T,stats]=uw05_audio(F,modID,46,469);
    stats.duration_s=numel(r)/fs;stats.effective_bps=stats.valid_bits/stats.duration_s;
    stats.audio_s=numel(x)/8000;stats.detected=numel(starts);
    stats.crc_pass=nnz([F.crc]);stats.peak=max(abs(x));
    assert(stats.peak<=1,'Audio overload');
    dest=fullfile(out,name); session=['UW05_' name];
    audiowrite([dest '_recovered.wav'],x,8000,'BitsPerSample',16);
    writetable(T,[dest '_frames.csv']);
    writetable(struct2table(stats),[dest '_stats.csv']);
    save([dest '_rx.mat'],'F','starts','stats','-v7');
    f=fopen([dest '_audio.jsonl'],'w');
    for j=1:height(T)
        e=struct('session_id',session,'type','audio','seq',T.seq(j),...
        'start_ms',T.t0_ms(j),'end_ms',T.t1_ms(j),'file',[name '_recovered.wav'],...
        'sample_rate',8000,'offset_samples',T.seq(j)*800,'samples',T.bits(j)/2,...
        'concealed',~T.valid(j),'status',T.status{j});
        fprintf(f,'%s\n',jsonencode(e));
    end
    fclose(f);
    fprintf('%s  CRC %d/%d  loss %.2f%%  %.2f bit/s  %d audio samples\n',...
        name,stats.unique_ok,stats.expected,100*stats.loss_rate,stats.effective_bps,numel(x));
end
end
