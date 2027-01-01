function [x,T,stats]=uw05_audio(F,mode,frameCount,lastSamples)
% 调用方提供预期帧数和尾帧样本数，才能识别整段末尾漏检。
assert(frameCount>=1 && frameCount<=65536 && lastSamples>=1 && lastSamples<=800);
seq=(0:frameCount-1)'; n=800*ones(frameCount,1); n(end)=lastSamples;
start_1based=nan(frameCount,1); phase_rad=start_1based;
status=repmat({'missing'},frameCount,1); valid=false(frameCount,1);
duplicates=zeros(frameCount,1); prev=[]; x=zeros(sum(n),1);
for j=1:frameCount
    cand=find([F.seq]==j-1 & [F.mode]==mode);
    ok=cand([F(cand).crc] & [F(cand).n]==2*n(j));
    if ~isempty(ok)
        k=ok(1); valid(j)=true; status{j}='ok'; duplicates(j)=numel(ok)-1;
        block=uw05_adpcm(F(k).payload); prev=block;
    else
        if ~isempty(cand)
            k=cand(1);status{j}=F(k).reason;
            if F(k).crc,status{j}='length_mismatch';end
        else,k=[];end
        % 仅第一帧丢失时对上个有效块做一次衰减重放，连丢则静音。
        block=zeros(n(j),1);
        if ~isempty(prev)
            block=prev(1:n(j)).*linspace(.65,0,n(j))';prev=[];
        end
    end
    if ~isempty(k),start_1based(j)=F(k).start;phase_rad(j)=F(k).phase;end
    x((j-1)*800+(1:n(j)))=block;
end
t0_ms=seq*100; t1_ms=t0_ms+n/8; bits=2*n;
T=table(seq,start_1based,bits,phase_rad,valid,status,duplicates,t0_ms,t1_ms);
stats=struct('expected',frameCount,'unique_ok',sum(valid),'lost',sum(~valid),...
 'loss_rate',mean(~valid),'duplicates',sum(duplicates),'valid_bits',sum(bits(valid)));
end
