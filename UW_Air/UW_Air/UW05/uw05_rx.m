function [F,starts] = uw05_rx(x,fs,starts,offsetHz,useFeedback)
if nargin<5, useFeedback=false; end
% UW02 v1 接收机。x 为原始单通道采样，starts 为 MATLAB 1 基帧首。
% 可省略 starts 自动定位。offsetHz 为尚未补偿的频偏（正值表示载频偏高）。
P=load(fullfile(fileparts(mfilename('fullpath')),'data','share04','preamble.mat'));
assert(isvector(x) && fs==P.FsWave,'Expected mono 48000 Hz');
x=double(x(:)); h=P.cfg.rrc(:); L=numel(h); s=P.sps;
if nargin<3 || isempty(starts)
    % 归一化相关，只在当前无噪声联调条件下使用 0.88 阈值。
    p=P.preambleWave(:); n=numel(p);
    assert(numel(x)>=n,'Recording too short');
    energy=conv(x.^2,ones(n,1),'valid');
    score=abs(conv(x,flipud(p),'valid'))./sqrt(max(eps,energy)*sum(p.^2));
    cand=find(score>.88 & score>=[0;score(1:end-1)] & score>=[score(2:end);0]);
    starts=zeros(0,1);
    for k=cand(:)'
        if isempty(starts) || k-starts(end)>=n
            starts(end+1,1)=k;
        elseif score(k)>score(starts(end))
            starts(end)=k;
        end
    end
end
starts=starts(:);
if nargin<4, offsetHz=0; end
if isscalar(offsetHz),offsetHz=repmat(offsetHz,size(starts));end
assert(numel(offsetHz)==numel(starts) && all(starts>=1 & starts==fix(starts)),'Invalid sync input');
proto=struct('start',0,'mode',NaN,'seq',NaN,'n',0,'phase',NaN,'crc',false,...
    'reason','short_header','payload',[],'bits',[],'symbols',[],'samples',0);
F=repmat(proto,numel(starts),1);
for k=1:numel(starts)
    i=starts(k); F(k).start=i;
    % 最长为 1600 bit 的 BPSK 语音帧。先读固定头，按头确定余下符号数。
    r=x(i:min(end,i+(103+1600+16-1)*s+L-1));
    if numel(r)<102*s+L,continue,end
    t=(0:numel(r)-1)'/fs;
    z=conv(2*r.*exp(-2i*pi*(P.fc+offsetHz(k))*t),conj(flipud(h)));
    z=z(L:s:numel(r));
    gain=mean(z(1:63).*(1-2*double(P.preambleBits(:))));
    F(k).phase=angle(gain);
    if abs(gain)<1e-9,F(k).reason='no_carrier';continue,end
    z=z/gain;
    if useFeedback
        z = cancelEcho(z,1-2*double(P.preambleBits(:)));
    end
    b=real(z(1:103))<0;
    if nnz(b(1:63)~=P.preambleBits(:))>6,F(k).reason='preamble';continue,end
    mode=integerMSB(b(64:71)); seq=integerMSB(b(72:87)); n=integerMSB(b(88:103));
    F(k).mode=mode; F(k).seq=seq; F(k).n=n;
    if mode>1 || n<2 || n>1600 || mod(n,2),F(k).reason='header';continue,end
    M=103+(n+16)/(1+mode);
    F(k).samples=(M-1)*s+L;
    if numel(z)<M,F(k).reason='truncated';continue,end
    d=z(104:M); F(k).symbols=d;
    if mode==0, body=real(d)<0;
    else, body=reshape([real(d)<0,imag(d)<0].',[],1); end
    F(k).payload=body(1:n); F(k).bits=[b;body];
    F(k).crc=uw05_crc([b(64:end);body(1:n)])==integerMSB(body(n+1:end));
    if F(k).crc,F(k).reason='ok';else,F(k).reason='crc_fail';end
end
end
function v=integerMSB(b)
v=2.^(numel(b)-1:-1:0)*double(b(:));
end

function y=cancelEcho(z,p)
% 用前导估计符号间干扰，按已判决的过去符号逐个抵消回波。
memory=8;
X=zeros(numel(p),memory+1);
for lag=0:memory
    X(lag+1:end,lag+1)=p(1:end-lag);
end
h=X\z(1:numel(p));
y=z;
if abs(h(1))<0.1, return; end
decided=zeros(size(z));
decided(1:numel(p))=p;
y(1:numel(p))=(z(1:numel(p))-X(:,2:end)*h(2:end))/h(1);
for k=numel(p)+1:numel(z)
    y(k)=(z(k)-h(2:end).'*decided(k-1:-1:k-memory))/h(1);
    decided(k)=1-2*(real(y(k))<0);
    if k>103 && real(y(71))<0
        decided(k)=(decided(k)+1i*(1-2*(imag(y(k))<0)))/sqrt(2);
    end
end
end
