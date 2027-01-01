function pack = uw02_stream(payloads,mode,c)
N=numel(payloads);
wave=cell(N,1); bits=cell(N,1); len=zeros(N,1);
for k=1:N
    f=uw_tx(payloads{k},mode,k-1,c);
    r=uw_rx(f.txWave,c);
    assert(r.ok && isequal(f.frameBits,r.frameBits) && r.seq==k-1);
    bits{k}=f.frameBits;
    len(k)=numel(f.txWave);
    wave{k}=[f.txWave;zeros(c.guard*(k<N),1)];
end
pack=struct('txWave',vertcat(wave{:}),'FsWave',c.FsWave,'FsSpeech',c.FsSpeech,...
    'fc',c.fc,'Rs',c.Rs,'sps',c.sps,'cfg',c,'mode',mode,...
    'preambleBits',c.preambleBits,'preambleWave',c.preambleWave,...
    'frameStart',1+[0;cumsum(len(1:end-1)+c.guard)],'frameLength',len,...
    'seq',(0:N-1)','frameBits',{bits},'payloadBits',{payloads(:)});
end
